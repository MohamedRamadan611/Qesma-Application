import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/app.dart';
import 'package:qesma/core/l10n/generated/app_localizations.dart';
import 'package:qesma/core/l10n/locale_controller.dart';
import 'package:qesma/core/router/app_router.dart';
import 'package:qesma/features/reminders/application/reminder_scheduler.dart';
import 'package:qesma/features/reminders/presentation/reminder_host.dart';
import 'package:qesma/local/backend/local_backend_overrides.dart';

import '../../local/backend/support/local_http.dart';
import '../../support/test_app.dart' show allConfigs, loadAppFonts;

class _FakeScheduler implements ReminderScheduler {
  _FakeScheduler({this.launched});

  final String? launched;
  bool granted = false;
  bool failing = false;
  int requests = 0;
  List<ReminderNotice> scheduled = const [];
  void Function(String payload)? tap;

  @override
  Future<String?> start(void Function(String payload) onTap) async {
    tap = onTap;
    return launched;
  }

  @override
  Future<bool> allowed() async => granted;

  @override
  Future<bool> request() async {
    requests++;
    return granted = true;
  }

  @override
  Future<void> replaceAll(List<ReminderNotice> notices, {required String channelName}) async {
    if (failing) throw StateError('no platform');
    scheduled = notices;
  }
}

/// SA23 UI (STANDALONE_SPEC 22.5-22.8) on the real local backend with a fake phone scheduler: resync, tap routing,
/// the permission card and both switches in ar/en at text scale 1.0 and 2.0 (any overflow fails the test).
void main() {
  setUpAll(loadAppFonts);

  late LocalHttp http;
  late String gid, you, ali;

  setUp(() async {
    http = await LocalHttp.open(profileName: 'Mona');
    // The app plans with the real time, so the ledger is written "now".
    http.now[0] = DateTime.now().toUtc().millisecondsSinceEpoch;
    final g = await http.group(name: 'Dahab');
    gid = g['id'] as String;
    you = g['yourMemberId'] as String;
    ali = await http.member(gid, 'Ali');
    expect((await http.expense(gid, equalBody(10000, [(id: you, amount: 10000)]))).statusCode, 201);
  });
  tearDown(() => http.close());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(reminderResyncDelay);
      await tester.pumpAndSettle();
    }
  }

  test('only reminders that left the plan or changed target are cancelled', () {
    ReminderNotice notice(int day, String payload) => ReminderNotice(at: DateTime(2026, 11, day, 20), title: '', body: '', payload: payload);
    final kept = notice(5, 'a'), moved = notice(7, ''), gone = notice(9, 'a');
    expect(staleReminderIds({kept.id: 'a', moved.id: 'a', gone.id: 'a'}, [kept, moved]), [moved.id, gone.id]);
    expect(notice(6, 'a').id, kept.id + 1);
  });

  for (final config in allConfigs) {
    Future<(AppLocalizations, ProviderContainer)> pump(WidgetTester tester, _FakeScheduler scheduler) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 900);
      tester.platformDispatcher.textScaleFactorTestValue = config.textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = ProviderContainer(overrides: [...localModeOverrides(http.db), reminderSchedulerProvider.overrideWithValue(scheduler)]);
      addTearDown(container.dispose);
      container.read(localeProvider.notifier).set(config.locale);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QesmaApp()));
      await settle(tester);
      return (AppLocalizations.of(tester.element(find.byType(Scaffold).first)), container);
    }

    Future<void> go(WidgetTester tester, ProviderContainer c, String location) async {
      c.read(routerProvider).go(location);
      await settle(tester);
    }

    String location(ProviderContainer c) => c.read(routerProvider).routeInformationProvider.value.uri.toString();

    testWidgets('schedules on start, again after a write, and goes silent once settled (${config.name})', (tester) async {
      final scheduler = _FakeScheduler();
      final (l10n, _) = await pump(tester, scheduler);
      expect(scheduler.scheduled, hasLength(5));
      expect(scheduler.scheduled.first.title, l10n.settleReminderTrip('Dahab'));
      expect(scheduler.scheduled.first.payload, gid);

      await tester.runAsync(() => http.settlement(gid, {'fromMemberId': ali, 'toMemberId': you, 'amountMinor': 5000, 'settledOn': '2026-11-17'}));
      await settle(tester);
      expect(scheduler.scheduled, isEmpty);
    });

    testWidgets('a tap that launched the app opens the group balances (${config.name})', (tester) async {
      final (_, c) = await pump(tester, _FakeScheduler(launched: gid));
      expect(location(c), '${Routes.group(gid)}?tab=balances');
    });

    testWidgets('a tap while open: one group opens its balances, several or junk open the list (${config.name})', (tester) async {
      final scheduler = _FakeScheduler();
      final (_, c) = await pump(tester, scheduler);
      await go(tester, c, Routes.account);
      scheduler.tap!(gid);
      await settle(tester);
      expect(location(c), '${Routes.group(gid)}?tab=balances');
      for (final payload in ['', '../account']) {
        scheduler.tap!(payload);
        await settle(tester);
        expect(location(c), Routes.home);
      }
    });

    testWidgets('permission card: shown for an open group, answered once (${config.name})', (tester) async {
      final scheduler = _FakeScheduler();
      final (l10n, c) = await pump(tester, scheduler);
      expect(find.text(l10n.settleRemindersAsk), findsNothing, reason: 'never at first launch');
      await go(tester, c, Routes.group(gid));
      expect(find.text(l10n.settleRemindersAsk), findsOneWidget);
      await tester.ensureVisible(find.text(l10n.settleRemindersAllow));
      await tester.tap(find.text(l10n.settleRemindersAllow));
      await settle(tester);
      expect(scheduler.requests, 1);
      expect(find.text(l10n.settleRemindersAsk), findsNothing);
    });

    testWidgets('a tap never throws away unsaved input (${config.name})', (tester) async {
      final scheduler = _FakeScheduler()..granted = true;
      final (_, c) = await pump(tester, scheduler);
      await go(tester, c, Routes.editProfile);
      await tester.enterText(find.byType(TextField).first, 'Mona Ali');
      await settle(tester);
      scheduler.tap!(gid);
      await settle(tester);
      expect(location(c), Routes.editProfile);
      expect(find.text('Mona Ali'), findsOneWidget);
    });

    testWidgets('"not now": the global switch reads off, and one tap asks the phone (${config.name})', (tester) async {
      final scheduler = _FakeScheduler();
      final (l10n, c) = await pump(tester, scheduler);
      await go(tester, c, Routes.group(gid));
      await tester.ensureVisible(find.text(l10n.settleRemindersLater));
      await tester.tap(find.text(l10n.settleRemindersLater));
      await settle(tester);
      expect(scheduler.requests, 0);

      await go(tester, c, Routes.account);
      final global = find.widgetWithText(SwitchListTile, l10n.settleRemindersTitle);
      await tester.dragUntilVisible(global, find.byType(ListView).first, const Offset(0, -200));
      await tester.ensureVisible(global);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(global).value, isFalse);
      await tester.tap(global);
      await settle(tester);
      expect(scheduler.requests, 1);
      expect(tester.widget<SwitchListTile>(global).value, isTrue);
    });

    testWidgets('a failed schedule is tried again; a language change and a pause schedule again (${config.name})', (tester) async {
      final scheduler = _FakeScheduler()..failing = true;
      final (_, c) = await pump(tester, scheduler);
      expect(scheduler.scheduled, isEmpty);

      scheduler.failing = false;
      final other = Locale(config.locale.languageCode == 'ar' ? 'en' : 'ar');
      c.read(localeProvider.notifier).set(other);
      await settle(tester);
      expect(scheduler.scheduled.first.title, lookupAppLocalizations(other).settleReminderTrip('Dahab'));

      // Closed before the debounce ran out: the pause itself schedules.
      await tester.runAsync(() => http.settlement(gid, {'fromMemberId': ali, 'toMemberId': you, 'amountMinor': 5000, 'settledOn': '2026-11-17'}));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 100));
      expect(scheduler.scheduled, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('the switches: global off and group mute stop the schedule (${config.name})', (tester) async {
      final scheduler = _FakeScheduler()..granted = true;
      final (l10n, c) = await pump(tester, scheduler);

      await go(tester, c, Routes.editGroup(gid));
      final mute = find.widgetWithText(SwitchListTile, l10n.settleRemindersGroupTitle);
      await tester.dragUntilVisible(mute, find.byType(ListView).first, const Offset(0, -200));
      await tester.ensureVisible(mute);
      await tester.pumpAndSettle();
      await tester.tap(mute);
      await settle(tester);
      expect(scheduler.scheduled, isEmpty);
      await tester.ensureVisible(mute);
      await tester.pumpAndSettle();
      await tester.tap(mute);
      await settle(tester);
      expect(scheduler.scheduled, hasLength(5));

      await go(tester, c, Routes.account);
      final global = find.widgetWithText(SwitchListTile, l10n.settleRemindersTitle);
      await tester.dragUntilVisible(global, find.byType(ListView).first, const Offset(0, -200));
      await tester.ensureVisible(global);
      await tester.pumpAndSettle();
      await tester.tap(global);
      await settle(tester);
      expect(scheduler.scheduled, isEmpty);

      // A phone that blocks reminders: the row says so.
      await tester.ensureVisible(global);
      await tester.pumpAndSettle();
      await tester.tap(global);
      await settle(tester);
      scheduler.granted = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(find.text(l10n.settleRemindersBlocked), findsOneWidget);
    });
  }
}
