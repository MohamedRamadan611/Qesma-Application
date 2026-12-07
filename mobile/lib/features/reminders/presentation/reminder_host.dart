import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/router/app_router.dart';
import '../../../local/backend/local_log.dart';
import '../../../local/db/local_database_provider.dart';
import '../../../local/insights/reminder_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/auth_state.dart';
import '../application/reminder_copy.dart';
import '../application/reminder_scheduler.dart';

const Duration reminderResyncDelay = Duration(seconds: 2);
final _uuid = RegExp(r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$');

/// Sits above the whole app (STANDALONE_SPEC 22.6, 22.7): schedules again on start, resume, a language change and after
/// any database write, and opens what a tapped reminder points at.
class ReminderHost extends ConsumerStatefulWidget {
  const ReminderHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderHost> createState() => _ReminderHostState();
}

class _ReminderHostState extends ConsumerState<ReminderHost> with WidgetsBindingObserver {
  ReminderScheduler? _scheduler;
  StreamSubscription<void>? _writes;
  Timer? _debounce;
  Future<void> _queue = Future.value();

  /// A tap waiting for the profile to be restored (before that the router would send it to the splash screen).
  String? _tapped;

  @override
  void initState() {
    super.initState();
    _scheduler = ref.read(reminderSchedulerProvider);
    if (_scheduler == null) return;
    WidgetsBinding.instance.addObserver(this);
    _writes = ref.read(localDatabaseProvider).tableUpdates().listen((_) {
      _debounce?.cancel();
      _debounce = Timer(reminderResyncDelay, _resync);
    });
    _start();
  }

  @override
  void dispose() {
    _writes?.cancel();
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final launched = await _scheduler!.start(_open);
      if (!mounted) return;
      if (launched != null) _open(launched);
      _resync();
    } catch (e) {
      debugReminderFailure('start', e);
    }
  }

  /// Runs are chained: two never cancel and schedule at the same time.
  void _resync() {
    _debounce?.cancel();
    _debounce = null;
    _queue = _queue.then((_) async {
      if (!mounted) return;
      try {
        final l10n = lookupAppLocalizations(ref.read(localeProvider));
        final plan = await ref.read(reminderServiceProvider).plan(DateTime.now());
        await _scheduler!.replaceAll([for (final r in plan) reminderNotice(l10n, r)], channelName: l10n.settleRemindersTitle);
      } catch (e) {
        debugReminderFailure('resync', e);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(remindersAllowedProvider);
      _resync();
    } else if (state == AppLifecycleState.paused && _debounce != null) {
      _resync(); // do not leave a settled group scheduled if the app is closed right after
    }
  }

  void _open(String payload) {
    _tapped = payload;
    _flush();
  }

  void _flush() {
    final payload = _tapped;
    if (payload == null || !mounted || ref.read(authControllerProvider) is! AuthSignedIn) return;
    _tapped = null;
    // After this frame, so the router has applied the sign-in redirect first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(routerProvider);
      // Looks at the top route without popping it.
      Route<Object?>? top;
      router.routerDelegate.navigatorKey.currentState?.popUntil((route) {
        top = route;
        return true;
      });
      // Unsaved input, or an open sheet or dialog: the tap only brings the app forward.
      if (top is PopupRoute || top?.popDisposition == RoutePopDisposition.doNotPop) return;
      router.go(_uuid.hasMatch(payload) ? '${Routes.group(payload)}?tab=balances' : Routes.home);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    if (_scheduler != null) {
      ref.listen(authControllerProvider, (_, _) => _flush());
      ref.listen(localeProvider, (_, _) => _resync());
    }
    return widget.child;
  }
}
