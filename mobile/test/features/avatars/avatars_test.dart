import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/app.dart';
import 'package:qesma/core/l10n/generated/app_localizations.dart';
import 'package:qesma/core/l10n/locale_controller.dart';
import 'package:qesma/core/router/app_router.dart';
import 'package:qesma/core/widgets/widgets.dart';
import 'package:qesma/features/groups/presentation/member_names_input.dart';
import 'package:qesma/local/backend/local_backend_overrides.dart';
import 'package:qesma/local/db/local_database.dart';

import '../../support/fake_groups_server.dart';
import '../../support/test_app.dart';
import '../groups/groups_screens_test.dart' show pumpGroupsApp, tapText;

/// SA22: avatars (STANDALONE_SPEC 21): assets, fallback, the picker and every place that chooses one.
Finder _option(String? key) => find.byKey(ValueKey('avatar-option-${key ?? 'none'}'));

/// Opens the picker through [opener] and chooses [key] (null = "no avatar").
Future<void> _choose(WidgetTester tester, Finder opener, String? key) async {
  await tester.ensureVisible(opener);
  await tester.pumpAndSettle();
  await tester.tap(opener);
  await tester.pumpAndSettle();
  await tester.ensureVisible(_option(key));
  await tester.pumpAndSettle();
  await tester.tap(_option(key));
  await tester.pumpAndSettle();
}

Future<void> _openMembers(WidgetTester tester, FakeGroupsServer server, AppLocalizations l10n, Locale locale) async {
  await pumpGroupsApp(tester, server, locale: locale, textScale: 2.0);
  await tapText(tester, 'Siwa');
  await tapText(tester, l10n.groupTabMembers);
}

Future<void> _openOptions(WidgetTester tester, AppLocalizations l10n, String name) async {
  final button = find.byTooltip(l10n.membersOptions(name));
  await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tapText(tester, l10n.membersRename);
}

Future<void> _tapSave(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('every key has a bundled 256 px picture with transparent corners', (tester) async {
    expect(avatarKeys, hasLength(20));
    await tester.runAsync(() async {
      for (final key in avatarKeys) {
        final data = await rootBundle.load(avatarAsset(key)!);
        final image = (await (await ui.instantiateImageCodec(data.buffer.asUint8List())).getNextFrame()).image;
        expect((image.width, image.height), (256, 256), reason: key);
        final pixels = (await image.toByteData())!;
        for (final (x, y) in [(0, 0), (255, 0), (0, 255), (255, 255)]) {
          expect(pixels.getUint8((y * 256 + x) * 4 + 3), 0, reason: '$key corner $x,$y');
        }
        expect(pixels.getUint8((128 * 256 + 128) * 4 + 3), 255, reason: '$key centre');
      }
    });
  });

  testWidgets('a known key shows the picture; no key or an unknown one shows the initial', (tester) async {
    expect(avatarAsset('person_21'), isNull);
    expect(avatarAsset(null), isNull);
    await pumpApp(
      tester,
      const Column(children: [
        MemberAvatar(memberId: 'a', name: 'محمد', avatarKey: 'person_05'),
        MemberAvatar(memberId: 'b', name: 'عاصم', avatarKey: 'person_99'),
        MemberAvatar(memberId: 'c', name: 'سارة', avatarKey: null),
      ]),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('ع'), findsOneWidget);
    expect(find.text('س'), findsOneWidget);
    expect(find.text('م'), findsNothing);
  });

  for (final c in allConfigs.where((c) => c.textScale == 2.0)) {
    final l10n = lookupAppLocalizations(c.locale);

    testWidgets('picker (${c.name}): "no avatar" first, selection in semantics, choosing and dismissing', (tester) async {
      final handle = tester.ensureSemantics();
      String? chosen = 'person_03';
      var changes = 0;
      await pumpApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => AvatarField(
            memberId: 'a',
            name: 'Omar',
            avatarKey: chosen,
            onChanged: (key) => setState(() {
              chosen = key;
              changes++;
            }),
          ),
        ),
        locale: c.locale,
        textScale: c.textScale,
      );
      await tester.tap(find.byType(AvatarField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final key in <String?>[null, ...avatarKeys]) {
        expect(_option(key), findsOneWidget);
      }
      expect(tester.getSemantics(_option('person_03')), isSemantics(isButton: true, isSelected: true, label: avatarLabel(l10n, 'person_03')));
      expect(tester.getSemantics(_option(null)), isSemantics(isSelected: false, label: l10n.avatarNone));
      expect({for (final key in avatarKeys) avatarLabel(l10n, key)}, hasLength(20), reason: 'every picture has its own label');

      await tester.tap(find.byTooltip(l10n.commonClose));
      await tester.pumpAndSettle();
      expect(changes, 0, reason: 'dismissing changes nothing');

      await _choose(tester, find.byType(AvatarField), 'person_07');
      expect(chosen, 'person_07');
      await _choose(tester, find.byType(AvatarField), null);
      expect(chosen, isNull);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('add and edit member (${c.name}): only what changed is sent', (tester) async {
      final server = FakeGroupsServer();
      final g = server.seed(name: 'Siwa');
      await _openMembers(tester, server, l10n, c.locale);

      await tapText(tester, l10n.membersAdd);
      await tester.enterText(find.byType(TextField).last, 'Omar');
      await tester.pumpAndSettle();
      await _choose(tester, find.byType(AvatarField), 'person_05');
      await _tapSave(tester, l10n.memberSave);
      expect(server.memberPosts.single, {'displayName': 'Omar', 'avatarKey': 'person_05'});

      await _openOptions(tester, l10n, 'Omar');
      await _choose(tester, find.byType(AvatarField), 'person_08');
      await _tapSave(tester, l10n.memberSave);
      expect(server.memberPatches.last, {'avatarKey': 'person_08'});

      await _openOptions(tester, l10n, 'Omar');
      await _choose(tester, find.byType(AvatarField), null);
      await _tapSave(tester, l10n.memberSave);
      expect(server.memberPatches.last, {'clearAvatarKey': true});

      await _openOptions(tester, l10n, 'Omar');
      await _tapSave(tester, l10n.memberSave);
      expect(server.memberPatches, hasLength(2), reason: 'nothing changed, nothing sent');
      expect(g.members.last.avatarKey, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a linked member has no picker; "you" is sent to the profile (${c.name})', (tester) async {
      final server = FakeGroupsServer();
      final g = server.seed(name: 'Siwa');
      g.members.add(FakeMember(id: 'g1-sara', name: 'Sara', sortOrder: 2, linked: true));
      await _openMembers(tester, server, l10n, c.locale);

      await _openOptions(tester, l10n, 'Sara');
      expect(find.byType(AvatarField), findsNothing);
      expect(find.text(l10n.avatarFromTheirAccount), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.commonClose));
      await tester.pumpAndSettle();

      await _openOptions(tester, l10n, 'Me');
      expect(find.byType(AvatarField), findsNothing);
      await tapText(tester, l10n.avatarYoursInProfile);
      expect(find.text(l10n.profileEditTitle), findsOneWidget);

      // An avatar-only change enables Save and is sent with the name (A207).
      await _choose(tester, find.byType(AvatarField), 'person_12');
      await _tapSave(tester, l10n.profileSave);
      expect(server.meUpdates.single, {'displayName': 'Test User', 'avatarKey': 'person_12'});
      expect(find.text(l10n.profileEditTitle), findsNothing);
      expect(find.byType(Image), findsWidgets, reason: 'the group was re-read: "you" shows the profile picture');
      expect(tester.takeException(), isNull);
    });

    testWidgets('create group (${c.name}): the avatar is chosen while adding, or later on the chip', (tester) async {
      final server = FakeGroupsServer();
      server.seed(name: 'Siwa');
      await pumpGroupsApp(tester, server, locale: c.locale, textScale: c.textScale);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Dahab');
      final nameField = find.descendant(of: find.byType(MemberNamesInput), matching: find.byType(TextField));
      for (final name in ['Omar', 'Mona', 'Ali']) {
        await tester.ensureVisible(nameField);
        await tester.enterText(nameField, name);
        if (name == 'Mona') await _choose(tester, find.byKey(const ValueKey('new-member-avatar')), 'person_04');
        await _tapSave(tester, l10n.groupMembersAddButton);
      }
      expect(find.text(l10n.avatarHintChips), findsOneWidget);
      await _choose(tester, find.widgetWithText(InputChip, 'Omar'), 'person_15');
      await _tapSave(tester, l10n.groupCreateButton);
      expect(server.memberPosts, [
        {'displayName': 'Omar', 'avatarKey': 'person_15'},
        {'displayName': 'Mona', 'avatarKey': 'person_04'},
        {'displayName': 'Ali'},
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('local first run (${c.name}): the chosen avatar is saved with the profile', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 800);
      tester.platformDispatcher.textScaleFactorTestValue = c.textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = LocalDatabase.inMemory();
      addTearDown(db.close);
      final container = ProviderContainer(overrides: localModeOverrides(db));
      addTearDown(container.dispose);
      container.read(localeProvider.notifier).set(c.locale);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const QesmaApp()));
      await tester.pumpAndSettle();
      await tapText(tester, l10n.welcomeStart);

      await tester.enterText(find.byType(TextField).first, 'Mona');
      await tester.pumpAndSettle();
      await _choose(tester, find.byType(AvatarField), 'person_02');
      await _tapSave(tester, l10n.onboardingContinue);

      expect((await tester.runAsync(db.profileDao.find))!.avatarKey, 'person_02');
      container.read(routerProvider).go(Routes.account);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
