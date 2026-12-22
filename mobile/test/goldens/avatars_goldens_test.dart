import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/l10n/generated/app_localizations.dart';
import 'package:qesma/core/widgets/widgets.dart';

import '../features/groups/groups_screens_test.dart' show pumpGroupsApp, tapText;
import '../support/fake_groups_server.dart';
import '../support/test_app.dart';

/// Goldens of SA22: the avatar picker (Arabic, light and dark) and the members tab with avatars.
/// Update with `flutter test --update-goldens test/goldens/avatars_goldens_test.dart`.
class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  static const double tolerance = 0.005;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent <= tolerance) return true;
    final error = await generateFailureOutput(result, golden, basedir);
    throw FlutterError(error);
  }
}

/// Asset pictures decode outside the fake clock: load every one on screen before the picture is taken.
Future<void> _loadImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate().toList()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
}

Future<void> _openMembers(WidgetTester tester, Brightness brightness) async {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final server = FakeGroupsServer()..meAvatar = 'person_05';
  final g = server.seed(name: 'رحلة دهب');
  g.members.first.name = 'محمد';
  g.members.addAll([
    FakeMember(id: 'g1-sara', name: 'سارة', sortOrder: 2)..avatarKey = 'person_02',
    FakeMember(id: 'g1-omar', name: 'عمر', sortOrder: 3)..avatarKey = 'person_19',
    FakeMember(id: 'g1-hana', name: 'هناء', sortOrder: 4),
  ]);
  await pumpGroupsApp(tester, server, height: 900);
  await tapText(tester, 'رحلة دهب');
  await tapText(tester, lookupAppLocalizations(const Locale('ar')).groupTabMembers);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    final current = goldenFileComparator as LocalFileComparator;
    goldenFileComparator = _TolerantComparator(current.basedir.resolve('avatars_goldens_test.dart'));
  });

  testWidgets('members tab with pictures and an initial (ar)', (tester) async {
    await _openMembers(tester, Brightness.light);
    await _loadImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('members_avatars_ar.png'));
  });

  for (final brightness in Brightness.values) {
    testWidgets('picker (ar, ${brightness.name})', (tester) async {
      await _openMembers(tester, brightness);
      await tapText(tester, lookupAppLocalizations(const Locale('ar')).membersAdd);
      await tester.tap(find.byType(AvatarField));
      await tester.pumpAndSettle();
      await _loadImages(tester);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('avatar_picker_${brightness.name}_ar.png'));
    });
  }
}
