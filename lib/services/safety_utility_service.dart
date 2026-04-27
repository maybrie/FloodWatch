import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'notification_service.dart';

class EmergencyChecklistService {
  EmergencyChecklistService._();

  static const String _checklistStorageKey = 'floodwatch_go_bag_checklist';
  static const String _reminderStorageKey = 'floodwatch_go_bag_reminders';
  static const String _settingsTable = 'user_safety_settings';

  static const List<ChecklistItem> defaultItems = <ChecklistItem>[
    ChecklistItem(id: 'water', label: 'Drinking water (3-day supply)'),
    ChecklistItem(id: 'food', label: 'Non-perishable food'),
    ChecklistItem(id: 'first_aid', label: 'First-aid / medical kit'),
    ChecklistItem(id: 'flashlight', label: 'Flashlight and extra batteries'),
    ChecklistItem(id: 'radio', label: 'Battery-powered radio'),
    ChecklistItem(id: 'powerbank', label: 'Power bank and phone charger'),
    ChecklistItem(id: 'whistle', label: 'Whistle and emergency contacts list'),
    ChecklistItem(id: 'docs', label: 'Waterproof copies of important documents'),
    ChecklistItem(id: 'cash', label: 'Emergency cash and coins'),
    ChecklistItem(id: 'hygiene', label: 'Masks, soap, and hygiene essentials'),
  ];

  static int reminderIdForUser(String username) {
    return username.hashCode & 0x7fffffff;
  }

  static SupabaseClient? get _supabaseClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, bool>> loadState(String username) async {
    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        final Map<String, dynamic>? row = await client
            .from(_settingsTable)
            .select('checklist_json')
            .eq('username', username)
            .maybeSingle();

        if (row != null) {
          final dynamic checklistRaw = row['checklist_json'];
          if (checklistRaw is Map<String, dynamic>) {
            final Map<String, bool> result = _blankState();
            for (final ChecklistItem item in defaultItems) {
              result[item.id] = checklistRaw[item.id] == true;
            }
            await _saveStateToLocal(username, result);
            return result;
          }
        }
      } catch (_) {
        // Fallback to local cache when cloud is unavailable.
      }
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_checklistStorageKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return _blankState();
    }

    final Object? userState = decoded[username];
    if (userState is! Map<String, dynamic>) {
      return _blankState();
    }

    final Map<String, bool> result = _blankState();
    for (final ChecklistItem item in defaultItems) {
      result[item.id] = userState[item.id] == true;
    }
    return result;
  }

  static Future<void> saveState(String username, Map<String, bool> state) async {
    final Map<String, bool> normalized = _blankState();
    for (final ChecklistItem item in defaultItems) {
      normalized[item.id] = state[item.id] == true;
    }

    await _saveStateToLocal(username, normalized);

    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        await client.from(_settingsTable).upsert(
          <String, dynamic>{
            'username': username,
            'checklist_json': normalized,
            'updated_at': DateTime.now().toIso8601String(),
          },
          onConflict: 'username',
        );
      } catch (_) {
        // Keep local save behavior when cloud sync is unavailable.
      }
    }
  }

  static Future<void> _saveStateToLocal(String username, Map<String, bool> state) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_checklistStorageKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    final Map<String, dynamic> data =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

    data[username] = state;
    await prefs.setString(_checklistStorageKey, jsonEncode(data));
  }

  static Future<bool> loadReminderEnabled(String username) async {
    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        final Map<String, dynamic>? row = await client
            .from(_settingsTable)
            .select('reminder_enabled')
            .eq('username', username)
            .maybeSingle();
        if (row != null && row['reminder_enabled'] is bool) {
          final bool enabled = row['reminder_enabled'] == true;
          await _saveReminderToLocal(username, enabled);
          return enabled;
        }
      } catch (_) {
        // Fallback to local cache when cloud is unavailable.
      }
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_reminderStorageKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return false;
    }
    return decoded[username] == true;
  }

  static Future<void> setReminderEnabled(
    String username,
    bool enabled,
  ) async {
    await _saveReminderToLocal(username, enabled);

    final SupabaseClient? client = _supabaseClient;
    if (client != null) {
      try {
        await client.from(_settingsTable).upsert(
          <String, dynamic>{
            'username': username,
            'reminder_enabled': enabled,
            'updated_at': DateTime.now().toIso8601String(),
          },
          onConflict: 'username',
        );
      } catch (_) {
        // Keep local save behavior when cloud sync is unavailable.
      }
    }

    final int notificationId = reminderIdForUser(username);
    if (enabled) {
      await NotificationService.scheduleTyphoonSeasonReminder(
        notificationId: notificationId,
      );
    } else {
      await NotificationService.cancelTyphoonSeasonReminder(
        notificationId: notificationId,
      );
    }
  }

  static Future<void> _saveReminderToLocal(String username, bool enabled) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString(_reminderStorageKey) ?? '{}';
    final Object? decoded = jsonDecode(raw);
    final Map<String, dynamic> data =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};

    data[username] = enabled;
    await prefs.setString(_reminderStorageKey, jsonEncode(data));
  }

  static int countDone(Map<String, bool> state) {
    int count = 0;
    for (final ChecklistItem item in defaultItems) {
      if (state[item.id] == true) {
        count++;
      }
    }
    return count;
  }

  static Map<String, bool> _blankState() {
    return <String, bool>{
      for (final ChecklistItem item in defaultItems) item.id: false,
    };
  }
}

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.label,
  });

  final String id;
  final String label;
}
