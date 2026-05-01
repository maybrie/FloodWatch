import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FloodLevelOption {
  const FloodLevelOption({
    required this.value,
    required this.label,
    required this.description,
  });

  final String value;
  final String label;
  final String description;
}

class FloodLevels {
  static const FloodLevelOption green = FloodLevelOption(
    value: 'green',
    label: 'Level 1: Green',
    description: 'Gutter level / half knee. Passable to all types of vehicles.',
  );

  static const FloodLevelOption yellow = FloodLevelOption(
    value: 'yellow',
    label: 'Level 2: Yellow',
    description: 'Half tire level / knee level. Not passable to light vehicles.',
  );

  static const FloodLevelOption red = FloodLevelOption(
    value: 'red',
    label: 'Level 3: Red',
    description: 'Tire / waist / chest level. Not passable to all vehicles.',
  );

  static const List<FloodLevelOption> options = <FloodLevelOption>[green, yellow, red];

  static FloodLevelOption byValue(String? value) {
    final String normalized = (value ?? '').trim().toLowerCase();
    for (final FloodLevelOption option in options) {
      if (option.value == normalized) {
        return option;
      }
    }

    if (normalized.contains('red')) {
      return red;
    }
    if (normalized.contains('yellow')) {
      return yellow;
    }
    return green;
  }
}

class ReportEntry {
  const ReportEntry({
    required this.id,
    required this.username,
    required this.name,
    required this.address,
    required this.level,
    this.imagePath,
    this.imageBase64,
    required this.createdAt,
  });

  final String id;
  final String username;
  final String name;
  final String address;
  final String level;
  final String? imagePath;
  final String? imageBase64;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'username': username,
        'name': name,
        'address': address,
        'level': level,
        'imagePath': imagePath,
        'imageBase64': imageBase64,
        'createdAt': createdAt.toIso8601String(),
      };

  static ReportEntry fromJson(Map<String, dynamic> json) {
    final DateTime fallbackTime = DateTime.now();
    final String createdAtRaw = _asString(json['createdAt']);
    final String level = _asString(json['level'], fallback: 'Green');
    return ReportEntry(
      id: _asString(json['id'], fallback: fallbackTime.microsecondsSinceEpoch.toString()),
      username: _asString(json['username']),
      name: _asString(json['name']),
      address: _asString(json['address']),
      level: FloodLevels.byValue(level).value,
      imagePath: _asNullableString(json['imagePath']),
      imageBase64: _asNullableString(json['imageBase64']),
      createdAt: _parseCreatedAtUtc(createdAtRaw, fallbackTime),
    );
  }

  static DateTime _parseCreatedAtUtc(String raw, DateTime fallback) {
    if (raw.trim().isEmpty) {
      return fallback.toUtc();
    }

    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return fallback.toUtc();
    }

    final bool hasExplicitOffset = raw.endsWith('Z') || RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(raw);
    if (parsed.isUtc || hasExplicitOffset) {
      return parsed.toUtc();
    }

    // Treat timezone-less database values as UTC wall time.
    return DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    );
  }

  static String _asString(dynamic value, {String fallback = ''}) {
    if (value is String) {
      return value;
    }
    return fallback;
  }

  static String? _asNullableString(dynamic value) {
    if (value is String) {
      return value;
    }
    return null;
  }

  ReportEntry copyWith({
    String? id,
    String? username,
    String? name,
    String? address,
    String? level,
    String? imagePath,
    String? imageBase64,
    DateTime? createdAt,
  }) {
    return ReportEntry(
      id: id ?? this.id,
      username: username ?? this.username,
      name: name ?? this.name,
      address: address ?? this.address,
      level: level ?? this.level,
      imagePath: imagePath ?? this.imagePath,
      imageBase64: imageBase64 ?? this.imageBase64,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class ReportRepository {
  static const String _reportsKey = 'floodwatch_reports_v2';
  static const String _legacyReportsKey = 'floodReports';
  static const String _reportsTable = 'flood_reports';

  static SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<List<ReportEntry>> loadAll() async {
    final List<ReportEntry>? cloudReports = await _loadAllFromCloud();
    if (cloudReports != null) {
      await _saveAllToLocal(cloudReports);
      return cloudReports;
    }

    final List<ReportEntry> localReports = await _loadAllFromLocal();
    await _syncAllToCloud(localReports);
    return localReports;
  }

  static Future<List<ReportEntry>> _loadAllFromLocal() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> rawV2 = prefs.getStringList(_reportsKey) ?? <String>[];
    if (rawV2.isNotEmpty) {
      return _decodeEntries(rawV2);
    }

    final List<String> rawLegacy = prefs.getStringList(_legacyReportsKey) ?? <String>[];
    if (rawLegacy.isEmpty) {
      return <ReportEntry>[];
    }

    // Migrate from the legacy structure used by the previous screen.
    final List<ReportEntry> migrated = _decodeEntries(rawLegacy);
    await _saveAllToLocal(migrated);
    return migrated;
  }

  static List<ReportEntry> _decodeEntries(List<String> rawItems) {
    final List<ReportEntry> parsed = <ReportEntry>[];
    for (final String item in rawItems) {
      try {
        final dynamic decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          parsed.add(ReportEntry.fromJson(decoded));
        }
      } catch (_) {
        // Ignore malformed rows to keep the feed running.
      }
    }
    return parsed;
  }

  static Future<void> saveAll(List<ReportEntry> reports) async {
    await _saveAllToLocal(reports);
    await _syncAllToCloud(reports);
  }

  static Future<void> _saveAllToLocal(List<ReportEntry> reports) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> serialized = reports
        .map((ReportEntry report) => jsonEncode(report.toJson()))
        .toList();
    await prefs.setStringList(_reportsKey, serialized);
  }

  static Future<List<ReportEntry>> loadForUser(String username) async {
    final List<ReportEntry> all = await loadAll();
    return all.where((ReportEntry r) => r.username == username).toList();
  }

  static Future<void> upsert(ReportEntry updated) async {
    final List<ReportEntry> all = await _loadAllFromLocal();
    final int foundIndex = all.indexWhere((ReportEntry item) => item.id == updated.id);
    if (foundIndex >= 0) {
      all[foundIndex] = updated;
    } else {
      all.add(updated);
    }
    await _saveAllToLocal(all);
    await _upsertToCloud(updated);
  }

  static Future<void> deleteById(String id) async {
    final List<ReportEntry> all = await _loadAllFromLocal();
    all.removeWhere((ReportEntry report) => report.id == id);
    await _saveAllToLocal(all);
    await _deleteFromCloud(id);
  }

  static Future<List<ReportEntry>?> _loadAllFromCloud() async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return null;
    }

    try {
      // Limit to reports from the last 7 days and max 200 records to reduce bandwidth
      final DateTime sevenDaysAgo = DateTime.now().toUtc().subtract(const Duration(days: 7));
      
      final List<dynamic> rows = await client
          .from(_reportsTable)
          .select('id, username, name, address, level, image_path, image_base64, created_at')
          .gte('created_at', sevenDaysAgo.toIso8601String())
          .order('created_at', ascending: false)
          .limit(200);

      final List<ReportEntry> reports = <ReportEntry>[];
      for (final dynamic row in rows) {
        if (row is! Map<String, dynamic>) {
          continue;
        }
        reports.add(
          ReportEntry(
            id: (row['id'] ?? '').toString(),
            username: (row['username'] ?? '').toString(),
            name: (row['name'] ?? '').toString(),
            address: (row['address'] ?? '').toString(),
            level: FloodLevels.byValue((row['level'] ?? '').toString()).value,
            imagePath: (row['image_path'] ?? '').toString().isEmpty
                ? null
                : (row['image_path'] ?? '').toString(),
            imageBase64: (row['image_base64'] ?? '').toString().isEmpty
                ? null
                : (row['image_base64'] ?? '').toString(),
            createdAt: ReportEntry._parseCreatedAtUtc(
              (row['created_at'] ?? '').toString(),
              DateTime.now(),
            ),
          ),
        );
      }
      return reports;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _syncAllToCloud(List<ReportEntry> reports) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null || reports.isEmpty) {
      return;
    }

    try {
      final List<Map<String, dynamic>> rows = reports
          .map(
            (ReportEntry entry) => <String, dynamic>{
              'id': entry.id,
              'username': entry.username,
              'name': entry.name,
              'address': entry.address,
              'level': entry.level,
              'image_path': entry.imagePath,
              'image_base64': entry.imageBase64,
              'created_at': entry.createdAt.toUtc().toIso8601String(),
            },
          )
          .toList();

      await client.from(_reportsTable).upsert(rows, onConflict: 'id');
    } catch (_) {
      // Keep local data if cloud sync is unavailable.
    }
  }

  static Future<void> _upsertToCloud(ReportEntry entry) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.from(_reportsTable).upsert(
        <String, dynamic>{
          'id': entry.id,
          'username': entry.username,
          'name': entry.name,
          'address': entry.address,
          'level': entry.level,
          'image_path': entry.imagePath,
          'image_base64': entry.imageBase64,
          'created_at': entry.createdAt.toUtc().toIso8601String(),
        },
        onConflict: 'id',
      );
    } catch (_) {
      // Keep local data if cloud sync is unavailable.
    }
  }

  static Future<void> _deleteFromCloud(String id) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      return;
    }

    try {
      await client.from(_reportsTable).delete().eq('id', id);
    } catch (_) {
      // Keep local delete behavior if cloud sync is unavailable.
    }
  }

  static Future<ReporterStats> statsForUser(String username) async {
    final List<ReportEntry> reports = await loadForUser(username);
    if (reports.isEmpty) {
      return const ReporterStats(
        totalReports: 0,
        distinctDays: 0,
        streakDays: 0,
        redAlerts: 0,
      );
    }

    final Set<String> dates = reports
        .map((ReportEntry entry) =>
            '${entry.createdAt.year}-${entry.createdAt.month}-${entry.createdAt.day}')
        .toSet();

    final int redAlerts = reports
        .where((ReportEntry item) => item.level.toLowerCase().contains('red'))
        .length;

    final Set<DateTime> normalizedDates = reports
        .map((ReportEntry r) => DateTime(r.createdAt.year, r.createdAt.month, r.createdAt.day))
        .toSet();
    final List<DateTime> sorted = normalizedDates.toList()..sort((DateTime a, DateTime b) => b.compareTo(a));

    int streak = 1;
    for (int i = 1; i < sorted.length; i++) {
      final int gap = sorted[i - 1].difference(sorted[i]).inDays;
      if (gap == 1) {
        streak++;
      } else {
        break;
      }
    }

    return ReporterStats(
      totalReports: reports.length,
      distinctDays: dates.length,
      streakDays: streak,
      redAlerts: redAlerts,
    );
  }
}

class ReporterStats {
  const ReporterStats({
    required this.totalReports,
    required this.distinctDays,
    required this.streakDays,
    required this.redAlerts,
  });

  final int totalReports;
  final int distinctDays;
  final int streakDays;
  final int redAlerts;
}

class ReporterBadge {
  const ReporterBadge({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

class BadgeEngine {
  static List<ReporterBadge> badgesForStats(ReporterStats stats) {
    final List<ReporterBadge> badges = <ReporterBadge>[];

    if (stats.totalReports >= 3) {
      badges.add(
        const ReporterBadge(
          title: 'Active Reporter',
          description: 'Submitted at least 3 flood reports.',
        ),
      );
    }
    if (stats.totalReports >= 10) {
      badges.add(
        const ReporterBadge(
          title: 'Community Hero',
          description: 'Submitted 10 or more reports to help the community.',
        ),
      );
    }
    if (stats.streakDays >= 3) {
      badges.add(
        const ReporterBadge(
          title: 'Consistency Star',
          description: 'Reported for 3 consecutive days.',
        ),
      );
    }
    if (stats.redAlerts >= 2) {
      badges.add(
        const ReporterBadge(
          title: 'Critical Watcher',
          description: 'Submitted multiple critical red-alert reports.',
        ),
      );
    }

    if (badges.isEmpty) {
      badges.add(
        const ReporterBadge(
          title: 'Rising Contributor',
          description: 'Submit more reports to unlock badges.',
        ),
      );
    }

    return badges;
  }
}
