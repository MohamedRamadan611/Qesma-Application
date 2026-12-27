import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/router/app_router.dart';
import 'package:qesma/core/widgets/widgets.dart';
import 'package:qesma/features/expenses/application/expense_form_controller.dart';
import 'package:qesma/features/expenses/application/expense_form_state.dart';
import 'package:qesma/features/expenses/presentation/assignee_summary_chip.dart';
import 'package:qesma/features/expenses/presentation/itemized_items_card.dart' show ItemCard;

import '../support/expense_form_rig.dart';
import '../support/expenses_rig.dart';
import '../support/expenses_ui.dart';
import '../support/fake_expenses_server.dart';
import '../support/fake_groups_server.dart';
import '../support/test_app.dart';

/// Goldens of the item split picker (SA25, P15) and the item card of a sliced item, Arabic, 360 wide, light and dark.
/// Update with `flutter test --update-goldens test/goldens` and review the PNG.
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

void main() {
  setUpAll(() async {
    await loadAppFonts();
    final current = goldenFileComparator as LocalFileComparator;
    goldenFileComparator = _TolerantComparator(current.basedir.resolve('item_split_goldens_test.dart'));
  });

  for (final brightness in Brightness.values) {
    Future<void> openBill(WidgetTester tester, {required int quantity, Map<String, int>? slices}) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final server = FakeExpensesServer();
      seedAllFixtures(server);
      server.group.members.add(FakeMember(id: 'member-3', name: 'Mody', sortOrder: 13));
      final container = await pumpExpensesApp(tester, server, height: 1000, route: Routes.addExpense(server.gid));
      await settleForm(tester);
      final key = (gid: server.gid, eid: null);
      final form = container.read(expenseFormControllerProvider(key).notifier)..setSplitMode(SplitMode.itemized);
      final id = container.read(expenseFormControllerProvider(key)).form!.itemized.items.single.id;
      form
        ..setItemName(id, 'Pizza')
        ..setItemAmount(id, '255')
        ..setItemQuantity(id, quantity);
      if (slices != null) form.setSlices(id, 8, slices);
      await settleForm(tester);
      await reveal(tester, find.byType(AssigneeSummaryChip));
      await tester.ensureVisible(find.byType(AssigneeSummaryChip));
      await tester.pumpAndSettle();
    }

    final name = brightness.name;

    testWidgets('picker: one pizza, a slice left ($name)', (tester) async {
      await openBill(tester, quantity: 1, slices: {kYou: 3, kAsem: 2, kMohsen: 2, 'member-3': 1});
      await tester.tap(find.byType(AssigneeSummaryChip));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AppBottomSheet), matching: find.byIcon(Icons.remove_circle_outline)).last);
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('item_split_slices_${name}_ar.png'));
    });

    testWidgets('picker: two of the item, by quantity and no slices ($name)', (tester) async {
      await openBill(tester, quantity: 2);
      await tester.tap(find.byType(AssigneeSummaryChip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10nFor(const Locale('ar')).expenseItzPickerModeQuantity));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('item_split_quantity_${name}_ar.png'));
    });

    testWidgets('the item card of a sliced item ($name)', (tester) async {
      await openBill(tester, quantity: 1, slices: {kYou: 3, kAsem: 2, kMohsen: 2, 'member-3': 1});
      await expectLater(find.byType(ItemCard), matchesGoldenFile('item_split_card_${name}_ar.png'));
    });
  }
}
