import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static const String _channelId = 'floodwatch_season_reminders';
  static const String _channelName = 'Floodwatch Reminders';
  static const String _channelDescription =
      'Seasonal reminders to prepare emergency flood kits.';
    static const String _alertChannelId = 'floodwatch_authority_alerts';
    static const String _alertChannelName = 'Floodwatch Authority Alerts';
    static const String _alertChannelDescription =
      'Real-time flood alerts and updates from authorities.';

  static Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    tz.initializeTimeZones();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: DarwinInitializationSettings(),
    );

    await _plugin.initialize(settings);

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _isInitialized = true;
  }

  static Future<void> scheduleTyphoonSeasonReminder({
    required int notificationId,
  }) async {
    await initialize();

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled =
        tz.TZDateTime(tz.local, now.year, 5, 20, 9, 0);
    if (scheduled.isBefore(now)) {
      scheduled = tz.TZDateTime(tz.local, now.year + 1, 5, 20, 9, 0);
    }

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      notificationId,
      'Typhoon season is near',
      'Review your emergency checklist and update your go bag today.',
      scheduled,
      details,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: 'seasonal_go_bag_reminder',
    );
  }

  static Future<void> cancelTyphoonSeasonReminder({
    required int notificationId,
  }) async {
    await initialize();
    await _plugin.cancel(notificationId);
  }

  static Future<void> showAuthorityAlert({
    required String title,
    required String body,
    required String payload,
  }) async {
    await initialize();

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        _alertChannelId,
        _alertChannelName,
        channelDescription: _alertChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    final int id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _plugin.show(id, title, body, details, payload: payload);
  }
}
