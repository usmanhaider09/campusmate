import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum ReminderResult {
  scheduled,
  notRequested,
  permissionDenied,
  unsupported,
  failed,
}

/// Schedules reminders as local notifications on this device.
/// Every call is wrapped so a notification problem can never stop an
/// assignment from being saved.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (_ready || !_supported) return;

    try {
      tzdata.initializeTimeZones();

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );

      _ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  /// Asks the user for permission (Android 13+ and iOS). True if allowed.
  Future<bool> requestPermission() async {
    if (!_ready) return false;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

        return (await android?.requestNotificationsPermission()) ?? false;
      }

      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      return (await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          )) ??
          false;
    } catch (e) {
      debugPrint('Notification permission failed: $e');
      return false;
    }
  }

  /// True / false on Android. Null where this cannot be checked.
  Future<bool?> notificationsEnabled() async {
    if (!_ready || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }

    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      return await android?.areNotificationsEnabled();
    } catch (e) {
      debugPrint('Checking notification permission failed: $e');
      return null;
    }
  }

  Future<ReminderResult> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    if (!_supported) return ReminderResult.unsupported;

    if (!_ready) await init();
    if (!_ready) return ReminderResult.failed;

    if (!when.isAfter(DateTime.now())) {
      return ReminderResult.notRequested;
    }

    final allowed = await requestPermission();
    if (!allowed) return ReminderResult.permissionDenied;

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        // An absolute moment in time, so no local time zone setup is needed.
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'assignment_reminders',
            'Assignment reminders',
            channelDescription: 'Reminders before assignment deadlines',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

      return ReminderResult.scheduled;
    } catch (e) {
      debugPrint('Scheduling reminder failed: $e');
      return ReminderResult.failed;
    }
  }

  /// Whether reminders can be shown right now, without asking the user.
  /// Where this cannot be checked (iOS) it says yes.
  Future<bool> canNotify() async {
    if (!_supported) return false;

    if (!_ready) await init();
    if (!_ready) return false;

    final enabled = await notificationsEnabled();
    return enabled ?? true;
  }

  /// Like [scheduleReminder], but never asks for permission. Used to keep
  /// the reminders of teacher assignments up to date in the background.
  Future<ReminderResult> scheduleQuiet({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    if (!_supported) return ReminderResult.unsupported;

    if (!_ready) await init();
    if (!_ready) return ReminderResult.failed;

    if (!when.isAfter(DateTime.now())) {
      return ReminderResult.notRequested;
    }

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'official_deadlines',
            'Teacher assignments',
            channelDescription: 'Reminders before your teachers\' deadlines',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

      return ReminderResult.scheduled;
    } catch (e) {
      debugPrint('Scheduling official reminder failed: $e');
      return ReminderResult.failed;
    }
  }

  Future<void> cancel(int id) async {
    if (!_ready) return;

    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('Cancelling reminder failed: $e');
    }
  }
}
