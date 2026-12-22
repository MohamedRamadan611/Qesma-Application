import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One notification, ready to show.
final class ReminderNotice {
  const ReminderNotice({required this.at, required this.title, required this.body, required this.payload});

  /// Device local time.
  final DateTime at;
  final String title;
  final String body;

  /// The group a tap opens, or empty for the groups list.
  final String payload;

  /// One notification per day, so the id is the day: planning again finds the same one.
  int get id => DateTime.utc(at.year, at.month, at.day).difference(DateTime.utc(2020)).inDays;
}

/// The phone's notification scheduler (ADR-013), behind an interface so tests need no platform.
abstract interface class ReminderScheduler {
  /// [onTap] gets the payload of a tapped notification. Returns the payload of the tap that launched the app, if one did.
  Future<String?> start(void Function(String payload) onTap);

  /// Whether the phone lets the app show notifications.
  Future<bool> allowed();

  /// Asks for the OS permission; returns whether it is granted.
  Future<bool> request();

  /// Makes the scheduled reminders match [notices]. One that is already due but not yet shown (inexact alarm) is left
  /// to arrive; what is already in the notification tray stays.
  Future<void> replaceAll(List<ReminderNotice> notices, {required String channelName});
}

/// The scheduled ids that no longer belong: their day left the plan, or they now point elsewhere. [pending] is id to
/// payload.
List<int> staleReminderIds(Map<int, String> pending, List<ReminderNotice> notices) {
  final wanted = {for (final n in notices) n.id: n.payload};
  return [
    for (final e in pending.entries)
      if (wanted[e.key] != e.value) e.key,
  ];
}

/// Null unless `main.dart` provides one (local mode on a phone): then nothing is scheduled and nothing is asked.
final reminderSchedulerProvider = Provider<ReminderScheduler?>((ref) => null);

/// The OS permission as of the last look; invalidate after asking and on resume. True without a scheduler.
final remindersAllowedProvider = FutureProvider.autoDispose<bool>((ref) async => await ref.watch(reminderSchedulerProvider)?.allowed() ?? true);
