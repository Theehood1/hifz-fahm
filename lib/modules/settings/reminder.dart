import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final _plugin = FlutterLocalNotificationsPlugin();

// Repeats about every 24 hours from the moment it is switched on.
Future<bool> setReminder(bool on) async {
  try {
    await _plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    await _plugin.cancel(1);
    if (!on) return true;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (await android?.requestNotificationsPermission() == false) return false;
    await _plugin.periodicallyShow(
      1,
      'Hifz & Fahm',
      'Time for your ayahs and reviews.',
      RepeatInterval.daily,
      const NotificationDetails(android: AndroidNotificationDetails('daily', 'Daily reminder')),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  } catch (_) {
    return false;
  }
}
