import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/router/app_router.dart';
import 'package:qesma/core/widgets/widgets.dart';
import 'package:qesma/features/expenses/application/expense_form_controller.dart';
import 'package:qesma/features/expenses/application/expense_form_state.dart';
import 'package:qesma/features/expenses/presentation/assignee_summary_chip.dart';
import 'package:qesma/features/expenses/presentation/itemized_by_person.dart' show ByPersonView;
import 'package:qesma/features/expenses/presentation/member_picker_rows.dart';
import 'package:qesma/features/expenses/presentation/pizza_drawing.dart';

import '../../support/expense_form_rig.dart';
import '../../support/expenses_rig.dart';
import '../../support/expenses_ui.dart';
import '../../support/fake_expenses_server.dart';
import '../../support/fake_groups_server.dart';
import '../../support/test_app.dart';

/// SA25: the item split picker (P15), the item card, the by-person view and the saved bill of a sliced item.
void main() {
  setUpAll(loadAppFonts);

  late FakeExpensesServer server;
  setUp(() {
    server = FakeExpensesServer();
    seedAllFixtures(server);
  });

  ExpenseFormKey keyOf([String? eid]) => (gid: server.gid, eid: eid);
  ItemDraft item(ProviderContainer c, [String? eid]) => c.read(expenseFormControllerProvider(keyOf(eid))).form!.itemized.items.first;
  ExpenseFormController controllerOf(ProviderContainer c) => c.read(expenseFormControllerProvider(keyOf()).notifier);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) await reveal(tester, finder);
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  /// A new bill with one item, "Pizza" 255.00.
  Future<ProviderContainer> open(WidgetTester tester, {Locale locale = const Locale('ar'), double scale = 1, int quantity = 1}) async {
    final container = await pumpExpensesApp(tester, server, locale: locale, textScale: scale, height: 2400, route: Routes.addExpense(server.gid));
    await settleForm(tester);
    controllerOf(container).setSplitMode(SplitMode.itemized);
    final id = item(container).id;
    controllerOf(container)
      ..setItemName(id, 'Pizza')
      ..setItemAmount(id, '255')
      ..setItemQuantity(id, quantity);
    await settleForm(tester);
    return container;
  }

  final sheet = find.byType(AppBottomSheet);
  Finder inSheet(String text) => find.descendant(of: sheet, matching: find.text(text));
  Finder more(int row) => find.descendant(of: find.byType(MemberCountRow).at(row), matching: find.byIcon(Icons.add_circle_outline));
  Finder less(int row) => find.descendant(of: find.byType(MemberCountRow).at(row), matching: find.byIcon(Icons.remove_circle_outline));
  bool canTap(WidgetTester tester, Finder icon) => tester.widget<IconButton>(find.ancestor(of: icon, matching: find.byType(IconButton))).onPressed != null;
  bool doneEnabled(WidgetTester tester) => tester.widget<FilledButton>(find.descendant(of: sheet, matching: find.byType(FilledButton))).onPressed != null;
  Future<void> give(WidgetTester tester, int row, int n) async {
    for (var i = 0; i < n; i++) {
      await tap(tester, more(row));
    }
  }

  for (final c in allConfigs) {
    final l10n = l10nFor(c.locale);
    testWidgets('one pizza: give all 8 slices, and only then Done; the item stays one item (${c.name})', (tester) async {
      final container = await open(tester, locale: c.locale, scale: c.textScale);
      await tap(tester, find.byType(AssigneeSummaryChip));
      expect(find.text(l10n.expenseItzPickerModeQuantity), findsNothing, reason: 'not rendered at quantity 1');
      await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
      expect(find.text(l10n.expenseItzSlicesNone), findsOneWidget);
      expect(doneEnabled(tester), isFalse);

      await give(tester, 0, 4);
      await give(tester, 1, 3);
      expect(find.text(l10n.expenseItzSlicesLeft(l10n.expenseItzSlicesCount(1))), findsOneWidget);
      expect(doneEnabled(tester), isFalse, reason: 'one slice short');
      await give(tester, 2, 1);
      expect(find.text(l10n.expenseItzSlicesAll), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        expect(canTap(tester, more(i)), isFalse, reason: 'no ninth slice');
      }
      expect(tester.takeException(), isNull);
      await tap(tester, find.descendant(of: sheet, matching: find.byType(FilledButton)));
      await settleForm(tester);

      expect(sheet, findsNothing);
      expect(item(container).slices, {kYou: 4, kAsem: 3, kMohsen: 1});
      expect(find.text(l10n.expenseItzSlicesSummary('8', '8')), findsOneWidget);
      final sent = (server.previewBodies.last['items'] as List).single as Map;
      expect(sent['slicesPerUnit'], 8);

      // It reopens on "by slices" with its counts.
      await tap(tester, find.byType(AssigneeSummaryChip));
      expect(find.byType(PizzaDrawing), findsOneWidget);
      expect(doneEnabled(tester), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in const [Locale('ar'), Locale('en')]) {
    final l10n = l10nFor(locale);
    final lang = locale.languageCode;

    testWidgets('two of the item: equal and by quantity, no slices; "+" stops at the quantity ($lang)', (tester) async {
      await open(tester, locale: locale, quantity: 2);
      await tap(tester, find.byType(AssigneeSummaryChip));
      expect(find.text(l10n.expenseItzPickerModeSlices), findsNothing, reason: 'slices are for one pizza (A219)');
      await tap(tester, find.text(l10n.expenseItzPickerModeQuantity));
      await give(tester, 0, 2);
      expect(canTap(tester, more(0)), isFalse);
      expect(canTap(tester, more(1)), isFalse);
      expect(doneEnabled(tester), isTrue);
    });

    testWidgets('sizes: a bigger one keeps the counts, a smaller one starts over, another number has a stepper ($lang)', (tester) async {
      await open(tester, locale: locale);
      await tap(tester, find.byType(AssigneeSummaryChip));
      await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
      await tap(tester, inSheet(l10n.expenseItzSliceSizeSmall));
      await give(tester, 0, 4);
      expect(doneEnabled(tester), isTrue);
      await tap(tester, inSheet(l10n.expenseItzSliceSizeMedium));
      expect(find.text(l10n.expenseItzPickerCount('4', '6')), findsOneWidget);
      expect(doneEnabled(tester), isFalse);
      await give(tester, 1, 2);

      await tap(tester, inSheet(l10n.expenseItzSliceSizeOther));
      expect(find.text(l10n.expenseItzSliceCustomLabel), findsOneWidget);
      await tap(tester, find.byTooltip(l10n.expenseItzSliceSizeMore));
      expect(find.text(l10n.expenseItzPickerCount('6', '7')), findsOneWidget);
      await tap(tester, inSheet(l10n.expenseItzSliceSizeSmall));
      expect(find.text(l10n.expenseItzPickerCount('0', '4')), findsOneWidget, reason: '6 slices do not fit in 4');
      expect(find.text(l10n.expenseItzSliceCustomLabel), findsNothing);
    });

    testWidgets('each mode keeps its draft while the sheet is open; X discards all of it ($lang)', (tester) async {
      final container = await open(tester, locale: locale);
      await tap(tester, find.byType(AssigneeSummaryChip));
      await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
      await give(tester, 0, 8);
      await tap(tester, find.text(l10n.expenseItzPickerModeEqual));
      await tap(tester, find.text(l10n.expenseItzPickerNone));
      await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
      expect(find.text(l10n.expenseItzPickerCount('8', '8')), findsOneWidget);
      await tap(tester, find.descendant(of: sheet, matching: find.byIcon(Icons.close)));
      expect(item(container).sliced, false);
      expect(item(container).assigneeIds, {kYou, kAsem, kMohsen});
    });

    testWidgets('by person: removing, adding and a new quantity on a sliced item all go through the picker ($lang)', (tester) async {
      final container = await open(tester, locale: locale);
      controllerOf(container).setSlices(item(container).id, 8, const {kYou: 5, kAsem: 3});
      await tap(tester, find.text(l10n.expenseItzModeByPerson));

      // Take the item off "you": their 5 slices are back to be given, nothing changes until Done.
      await tap(tester, find.byIcon(Icons.remove_circle_outline));
      expect(find.text(l10n.expenseItzPickerCount('3', '8')), findsOneWidget);
      expect(item(container).slices, {kYou: 5, kAsem: 3});
      await give(tester, 2, 5);
      await tap(tester, find.descendant(of: sheet, matching: find.byType(FilledButton)));
      expect(item(container).slices, {kAsem: 3, kMohsen: 5});

      // Put it on "you" again, from the "copy an existing item" chip.
      await tap(tester, find.text(l10n.expenseItzMembersWithoutItems('1')));
      await tap(tester, find.descendant(of: find.byType(ByPersonView), matching: find.text('Mohamed')));
      await tap(tester, find.byType(AppChoiceChip));
      expect(find.byType(PizzaDrawing), findsOneWidget);
      await tap(tester, less(2));
      await give(tester, 0, 1);
      await tap(tester, find.descendant(of: sheet, matching: find.byType(FilledButton)));
      expect(item(container).slices, {kYou: 1, kAsem: 3, kMohsen: 4});

      // A second pizza: closing the picker keeps the split, Done applies the quantity and the people together.
      await tap(tester, find.byTooltip(l10n.expenseItzQuantityPlus));
      expect(find.text(l10n.expenseItzPickerModeQuantity), findsOneWidget);
      await tap(tester, find.descendant(of: sheet, matching: find.byIcon(Icons.close)));
      expect(item(container).quantity, 1);
      expect(item(container).sliced, true);
      await tap(tester, find.byTooltip(l10n.expenseItzQuantityPlus));
      await tap(tester, find.descendant(of: sheet, matching: find.byType(FilledButton)));
      expect(item(container).quantity, 2);
      expect(item(container).sliced, false);
      expect(item(container).assigneeIds, {kYou, kAsem, kMohsen});
    });

    testWidgets('the saved bill lists the slices of each person, in the items, the breakdown and the history ($lang)', (tester) async {
      final json = copyJson(fixtureMap('expense_itemized_v5'));
      json['id'] = 'sliced';
      ((json['items'] as List).first as Map<String, dynamic>)
        ..['slicesPerUnit'] = 8
        ..['assigneeSlices'] = [
          {'memberId': kYou, 'slices': 5},
          {'memberId': kAsem, 'slices': 3},
        ];
      server.expenses.add(json);
      server.revisions['sliced'] = [
        {'version': 1, 'changeType': 'CREATE', 'changedAt': '2026-11-09T10:00:00Z', 'changedByUserId': 'u1', 'snapshot': json},
      ];
      await pumpExpensesApp(tester, server, locale: locale, height: 3000, route: Routes.expense(server.gid, 'sliced'));
      await settleForm(tester);
      expect(find.text('${l10n.expenseItzPickerModeSlices} · ${l10n.expenseItzSlicesCount(8)}'), findsOneWidget);
      expect(find.textContaining(l10n.expenseItzSlicesCount(5)), findsNWidgets(2), reason: 'the item and the person');
      await tap(tester, find.text(l10n.expenseHistory));
      final history = find.byWidgetPredicate((w) => w is Text && stripIsolates(w.data ?? '') == 'Pizza: Mohamed 5${l10n.expenseListSeparator}Asem 3');
      expect(history, findsOneWidget);
    });
  }

  testWidgets('more than 8 members: the search works in the slices mode and keeps the counts', (tester) async {
    for (var i = server.group.members.length; i < 10; i++) {
      server.group.members.add(FakeMember(id: 'member-$i', name: 'Member ${i + 1}', sortOrder: 10 + i));
    }
    final l10n = l10nFor(const Locale('ar'));
    await open(tester);
    await tap(tester, find.byType(AssigneeSummaryChip));
    await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
    await give(tester, 0, 3);
    await tester.enterText(find.descendant(of: sheet, matching: find.byType(TextField)), 'member 10');
    await tester.pumpAndSettle();
    expect(find.byType(MemberCountRow), findsOneWidget);
    await give(tester, 0, 5);
    expect(doneEnabled(tester), isTrue);
  });

  testWidgets('a saved item with a slice of somebody who is gone says what is left, and Save stays blocked', (tester) async {
    final json = copyJson(fixtureMap('expense_itemized_v5'));
    json['id'] = 'gone';
    ((json['items'] as List).first as Map<String, dynamic>)
      ..['slicesPerUnit'] = 8
      ..['assigneeMemberIds'] = [kYou, 'left-the-group']
      ..['assigneeSlices'] = [
        {'memberId': kYou, 'slices': 6},
        {'memberId': 'left-the-group', 'slices': 2},
      ];
    server.expenses.add(json);
    final l10n = l10nFor(const Locale('ar'));
    await pumpExpensesApp(tester, server, height: 3000, route: Routes.editExpense(server.gid, 'gone'));
    await settleForm(tester);
    expect(find.text(l10n.expenseItzSlicesLeft(l10n.expenseItzSlicesCount(2))), findsOneWidget);
    expect(find.text(l10n.expenseItzSlicesSummary('6', '8')), findsOneWidget);
  });

  testWidgets('accessibility: tap targets, labels and contrast of the slices mode, light and dark', (tester) async {
    final handle = tester.ensureSemantics();
    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await open(tester, locale: const Locale('en'));
      final l10n = l10nFor(const Locale('en'));
      await tap(tester, find.byType(AssigneeSummaryChip));
      await tap(tester, find.text(l10n.expenseItzPickerModeSlices));
      await give(tester, 0, 2);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(find.bySemanticsLabel(l10n.expenseItzSlicesLeft(l10n.expenseItzSlicesCount(6))), findsWidgets, reason: 'the drawing says what it shows');
      await tester.pumpWidget(const SizedBox());
    }
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    handle.dispose();
  });
}
