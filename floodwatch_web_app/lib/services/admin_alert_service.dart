import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notification_service.dart';

class AdminAlert {
  const AdminAlert({
    required this.id,
    required this.title,
    required this.detail,
    required this.severity,
    required this.timestamp,
    this.status = 'active',
    this.resolvedAt,
    this.notifiedAt,
  });

  final String id;
  final String title;
  final String detail;
  final String severity;
  final DateTime timestamp;
  final String status;
  final DateTime? resolvedAt;
  final DateTime? notifiedAt;

  bool get isResolved => status.toLowerCase() == 'resolved';
  bool get isVisibleToUsers => !isResolved && notifiedAt != null;

  AdminAlert copyWith({
    String? id,
    String? title,
    String? detail,
    String? severity,
    DateTime? timestamp,
    String? status,
    DateTime? resolvedAt,
    DateTime? notifiedAt,
  }) {
    return AdminAlert(
      id: id ?? this.id,
      title: title ?? this.title,
      detail: detail ?? this.detail,
      severity: severity ?? this.severity,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      notifiedAt: notifiedAt ?? this.notifiedAt,
    );
  }

  Map<String, dynamic> toDatabaseRow() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'detail': detail,
      'severity': severity,
      'status': status,
      'updated_at': timestamp.toIso8601String(),
      'resolved_at': resolvedAt?.toIso8601String(),
      'notified_at': notifiedAt?.toIso8601String(),
    };
  }

  static AdminAlert fromDatabaseRow(Map<String, dynamic> row) {
    final DateTime now = DateTime.now();
    final String updatedRaw = (row['updated_at'] ?? '').toString();
    final String resolvedRaw = (row['resolved_at'] ?? '').toString();
    final String notifiedRaw = (row['notified_at'] ?? '').toString();
    return AdminAlert(
      id: (row['id'] ?? '').toString(),
      title: (row['title'] ?? '').toString(),
      detail: (row['detail'] ?? '').toString(),
      severity: (row['severity'] ?? 'MODERATE').toString(),
      status: (row['status'] ?? 'active').toString(),
      timestamp: DateTime.tryParse(updatedRaw) ?? now,
      resolvedAt: DateTime.tryParse(resolvedRaw),
      notifiedAt: DateTime.tryParse(notifiedRaw),
    );
  }
}

class AdminAlertStats {
  const AdminAlertStats({
    required this.activeAlerts,
    required this.resolvedAlerts,
    required this.highRiskAreas,
  });

  final int activeAlerts;
  final int resolvedAlerts;
  final int highRiskAreas;
}

class AdminAlertService {
  AdminAlertService._();

  static const String _table = 'admin_alerts';
  static const String _localCacheKey = 'floodwatch_admin_alerts_cache_v1';

  static final ValueNotifier<List<AdminAlert>> alerts =
      ValueNotifier<List<AdminAlert>>(<AdminAlert>[]);

    static final ValueNotifier<List<AdminAlert>> visibleAlerts =
      ValueNotifier<List<AdminAlert>>(<AdminAlert>[]);

  static final ValueNotifier<AdminAlertStats> stats =
      ValueNotifier<AdminAlertStats>(
        const AdminAlertStats(
          activeAlerts: 0,
          resolvedAlerts: 0,
          highRiskAreas: 0,
        ),
      );

  static final StreamController<AdminAlert> _publishedController =
      StreamController<AdminAlert>.broadcast();

  static final List<AdminAlert> _allAlerts = <AdminAlert>[];
  static RealtimeChannel? _realtimeChannel;
  static bool _initialized = false;

  static Stream<AdminAlert> get publishedAlerts => _publishedController.stream;

  static SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static List<AdminAlert> defaultAlerts() {
    return <AdminAlert>[];
  }

  static Future<void> initialize([List<AdminAlert>? initialAlerts]) async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    final bool loadedFromDatabase = await _loadFromDatabase();
    if (!loadedFromDatabase) {
      final bool loadedFromLocal = await _loadFromLocal();
      if (loadedFromLocal) {
        return;
      }

      _allAlerts
        ..clear()
        ..addAll(initialAlerts ?? <AdminAlert>[]);
      _syncNotifiers();
      return;
    }

    // If cloud read succeeds but returns no rows, keep local cached active
    // alerts so they are not reset after rerun unless resolved explicitly.
    if (_allAlerts.isEmpty) {
      final bool loadedFromLocal = await _loadFromLocal();
      if (loadedFromLocal) {
        _attachRealtimeListener();
        return;
      }
    }

    await _removeLegacySeedAlerts();

    if (_allAlerts.isEmpty && initialAlerts != null && initialAlerts.isNotEmpty) {
      final List<AdminAlert> seeds = initialAlerts;
      _allAlerts
        ..clear()
        ..addAll(seeds);
      _syncNotifiers();
      await _saveToLocal();
      for (final AdminAlert alert in seeds) {
        await _upsertToDatabase(alert);
      }
    }

    _attachRealtimeListener();
  }

  static void seedInitialAlerts([List<AdminAlert>? initialAlerts]) {
    if (alerts.value.isNotEmpty) {
      return;
    }

    _allAlerts
      ..clear()
      ..addAll(initialAlerts ?? <AdminAlert>[]);
    _syncNotifiers();
    unawaited(_saveToLocal());
  }

  static Future<void> clearAllAlerts() async {
    _allAlerts.clear();
    _syncNotifiers();
    await _saveToLocal();

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.from(_table).delete().neq('id', '');
    } catch (_) {
      // Keep app functional even when table is unavailable.
    }
  }

  static Future<void> _removeLegacySeedAlerts() async {
    final List<AdminAlert> seedAlerts = _allAlerts
        .where((AdminAlert item) => item.id.startsWith('seed-'))
        .toList();
    if (seedAlerts.isEmpty) {
      return;
    }

    _allAlerts.removeWhere((AdminAlert item) => item.id.startsWith('seed-'));
    _syncNotifiers();
    await _saveToLocal();

    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    for (final AdminAlert seed in seedAlerts) {
      try {
        await client.from(_table).delete().eq('id', seed.id);
      } catch (_) {
        // Keep app functional even when table is unavailable.
      }
    }
  }

  static Future<void> publishAlert({
    required String title,
    required String detail,
    required String severity,
  }) async {
    final AdminAlert alert = AdminAlert(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      detail: detail,
      severity: severity,
      timestamp: DateTime.now(),
      status: 'active',
    );

    _allAlerts.removeWhere((AdminAlert item) => item.id == alert.id);
    _allAlerts.insert(0, alert);
    _syncNotifiers();
    await _saveToLocal();
    await _upsertToDatabase(alert);

    await NotificationService.showAuthorityAlert(
      title: title,
      body: detail,
      payload: 'authority_alert_${alert.id}',
    );
  }

  static Future<void> updateAlert({
    required String id,
    required String title,
    required String detail,
    required String severity,
  }) async {
    final int index = _allAlerts.indexWhere((AdminAlert item) => item.id == id);
    if (index < 0) {
      await publishAlert(title: title, detail: detail, severity: severity);
      return;
    }

    final AdminAlert updated = _allAlerts[index].copyWith(
      title: title,
      detail: detail,
      severity: severity,
      timestamp: DateTime.now(),
      status: 'active',
      resolvedAt: null,
      notifiedAt: _allAlerts[index].notifiedAt,
    );

    _allAlerts.removeAt(index);
    _allAlerts.insert(0, updated);
    _syncNotifiers();
    await _saveToLocal();
    await _upsertToDatabase(updated);
  }

  static Future<void> resolveAlert(String id) async {
    final int index = _allAlerts.indexWhere((AdminAlert item) => item.id == id);
    if (index < 0) {
      return;
    }

    final AdminAlert resolved = _allAlerts[index].copyWith(
      status: 'resolved',
      resolvedAt: DateTime.now(),
      timestamp: DateTime.now(),
      notifiedAt: _allAlerts[index].notifiedAt,
    );

    _allAlerts[index] = resolved;
    _syncNotifiers();
    await _saveToLocal();
    await _upsertToDatabase(resolved);
  }

  static Future<void> notifyAlert({
    required String title,
    required String detail,
    required String id,
  }) async {
    final int index = _allAlerts.indexWhere((AdminAlert item) => item.id == id);
    if (index >= 0) {
      final AdminAlert current = _allAlerts[index];
      final AdminAlert updated = current.copyWith(
        detail: detail,
        status: 'active',
        resolvedAt: null,
        timestamp: DateTime.now(),
        notifiedAt: DateTime.now(),
      );
      _allAlerts.removeAt(index);
      _allAlerts.insert(0, updated);
      _syncNotifiers();
      await _saveToLocal();
      await _upsertToDatabase(updated);
      _publishedController.add(updated);
    }

    await NotificationService.showAuthorityAlert(
      title: title,
      body: detail,
      payload: 'authority_alert_$id',
    );
  }

  static void _syncNotifiers() {
    final List<AdminAlert> sorted = List<AdminAlert>.from(
      _allAlerts,
    )..sort((AdminAlert a, AdminAlert b) => b.timestamp.compareTo(a.timestamp));

    final List<AdminAlert> active = sorted
        .where((AdminAlert item) => !item.isResolved)
        .toList();

    final List<AdminAlert> visible = active
      .where((AdminAlert item) => item.isVisibleToUsers)
      .toList();

    final int resolvedCount = sorted
        .where((AdminAlert item) => item.isResolved)
        .length;

    final int highRiskAreaCount = active
        .where(
          (AdminAlert item) =>
              item.severity.toLowerCase().contains('critical') ||
              item.severity.toLowerCase().contains('high'),
        )
        .map((AdminAlert item) => item.title.trim().toLowerCase())
        .where((String title) => title.isNotEmpty)
        .toSet()
        .length;

    alerts.value = active.take(30).toList();
    visibleAlerts.value = visible.take(30).toList();
    stats.value = AdminAlertStats(
      activeAlerts: active.length,
      resolvedAlerts: resolvedCount,
      highRiskAreas: highRiskAreaCount,
    );

    unawaited(_saveToLocal());
  }

  static Future<bool> _loadFromDatabase() async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return false;
    }

    try {
      final List<dynamic> rows = await client
          .from(_table)
          .select()
          .order('updated_at', ascending: false);

      final List<AdminAlert> loaded = rows
          .whereType<Map<String, dynamic>>()
          .map(AdminAlert.fromDatabaseRow)
          .toList();

      _allAlerts
        ..clear()
        ..addAll(loaded);
      _syncNotifiers();
      await _saveToLocal();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _loadFromLocal() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String raw = prefs.getString(_localCacheKey) ?? '';
      if (raw.trim().isEmpty) {
        return false;
      }

      final Object? decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return false;
      }

      final List<AdminAlert> loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(AdminAlert.fromDatabaseRow)
          .toList();

      _allAlerts
        ..clear()
        ..addAll(loaded);
      _syncNotifiers();
      return loaded.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _saveToLocal() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> rows = _allAlerts
          .map((AdminAlert item) => item.toDatabaseRow())
          .toList();
      await prefs.setString(_localCacheKey, jsonEncode(rows));
    } catch (_) {
      // Keep app functional even when local cache writes fail.
    }
  }

  static Future<void> _upsertToDatabase(AdminAlert alert) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.from(_table).upsert(alert.toDatabaseRow(), onConflict: 'id');
    } catch (_) {
      // Keep app functional even when table is unavailable.
    }
  }

  static void _attachRealtimeListener() {
    final SupabaseClient? client = _supabaseClient;
    if (client == null || _realtimeChannel != null) {
      return;
    }

    try {
      _realtimeChannel = client
          .channel('public:$_table')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: _table,
            callback: (PostgresChangePayload payload) async {
              await _loadFromDatabase();
            },
          )
          .subscribe();
    } catch (_) {
      _realtimeChannel = null;
    }
  }
}
