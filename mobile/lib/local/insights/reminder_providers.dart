import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/local_database_provider.dart';
import '../service/local_context.dart';
import '../service/reminder_service.dart';

final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService(LocalContext(ref.watch(localDatabaseProvider))));

/// The global switch (A205).
final remindersEnabledProvider = FutureProvider.autoDispose<bool>((ref) => ref.watch(reminderServiceProvider).enabled());

/// Whether one group is muted (A205).
final groupRemindersMutedProvider = FutureProvider.autoDispose.family<bool, String>((ref, gid) => ref.watch(reminderServiceProvider).muted(gid));
