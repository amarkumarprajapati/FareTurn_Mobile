import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Handles local notifications, including the 20-minute unpaid bus fee reminder.
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const int _paymentReminderId = 2001;
  static const String _channelId = 'bus_connect_payment_reminders';
  static const String _channelName = 'Payment Reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(settings: initSettings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  /// Schedules a local notification 20 minutes from now if the member has not
  /// completed today's ₹20 bus fee payment.
  Future<void> schedulePaymentReminder({
    Duration delay = const Duration(minutes: 20),
  }) async {
    await init();
    final scheduledAt = tz.TZDateTime.now(tz.local).add(delay);

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Reminds passengers to pay the ₹20 daily bus fee.',
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();

    await _plugin.zonedSchedule(
      id: _paymentReminderId,
      title: 'Bus Fee Payment Reminder',
      body: 'You have not paid today\'s ₹20 bus fee. Please pay the payment.',
      scheduledDate: scheduledAt,
      notificationDetails: const NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  /// Cancels the pending payment reminder once payment is verified.
  Future<void> cancelPaymentReminder() async {
    if (!_initialized) return;
    await _plugin.cancel(id: _paymentReminderId);
  }

  /// Shows an immediate notification when the member is marked PRESENT.
  Future<void> showAttendanceMarkedNotification() async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Attendance confirmation notifications.',
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();

    await _plugin.show(
      id: 2002,
      title: 'Attendance Marked',
      body: 'You reached within 10m of the bus and are marked as PRESENT.',
      notificationDetails: const NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      ),
    );
  }
}
