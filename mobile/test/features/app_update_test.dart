import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/l10n/generated/app_localizations.dart';
import 'package:qesma/features/app_update/application/force_update.dart';
import 'package:qesma/features/app_update/presentation/force_update_screen.dart';

void main() {
  rules();
  testWidgets('force update screen shows the action and calls onUpdate', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      home: ForceUpdateScreen(onUpdate: () => taps++),
    ));
    await tester.tap(find.byType(FilledButton));
    expect(taps, 1);
  });
}

void rules() {
  group('updateUrlFor', () {
    test('older build is sent to the link', () => expect(updateUrlFor(installed: 2, min: 3, url: 'u'), 'u'));
    test('equal or newer build runs', () {
      expect(updateUrlFor(installed: 3, min: 3, url: 'u'), isNull);
      expect(updateUrlFor(installed: 4, min: 3, url: 'u'), isNull);
    });
    test('default min 0 never blocks', () => expect(updateUrlFor(installed: 1, min: 0, url: 'u'), isNull));
    test('no link means no block', () => expect(updateUrlFor(installed: 1, min: 9, url: ''), isNull));
  });
}
