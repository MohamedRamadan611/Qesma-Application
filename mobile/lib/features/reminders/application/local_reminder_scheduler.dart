import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../local/backend/local_log.dart';
import 'reminder_scheduler.dart';

/// flutter_local_notifications (ADR-013). Inexact alarms only, so no exact-alarm permission. Times are sent as absolute
/// UTC instants, so no timezone database is loaded. On iOS (A210) the system permission prompt is shown only from
/// [request] (the reminder switch), never at start.
final class LocalReminderScheduler implements ReminderScheduler {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  @override
  Future<String?> start(void Function(String payload) onTap) async {
    await _plugin.initialize(
      // The drawable is kept from resource shrinking by res/raw/keep.xml.
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_reminder'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => onTap(response.payload ?? ''),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp ?? false ? launch?.notificationResponse?.payload : null;
  }

  @override
  Future<bool> allowed() async {
    final android = _android;
    if (android != null) return await android.areNotificationsEnabled() ?? false;
    return (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<bool> request() async {
    try {
      final android = _android;
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
    } on PlatformException catch (e) {
      debugReminderFailure('request', e); // e.g. a second tap while the system dialog is open
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<ReminderNotice> notices, {required String channelName}) async {
    // Nothing still wanted is cancelled, so a failure part way leaves the earlier schedule in place.
    final pending = {for (final p in await _plugin.pendingNotificationRequests()) p.id: p.payload ?? ''};
    for (final id in staleReminderIds(pending, notices)) {
      await _plugin.cancel(id: id);
    }
    final details = NotificationDetails(
      android: AndroidNotificationDetails('settle_reminders', channelName),
      iOS: const DarwinNotificationDetails(),
    );
    for (final n in notices) {
      if (!n.at.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: n.id,
        scheduledDate: tz.TZDateTime.from(n.at, tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: n.title,
        body: n.body,
        payload: n.payload,
      );
    }
  }
}
