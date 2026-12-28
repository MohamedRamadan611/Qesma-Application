import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/widgets/member_avatar.dart';
import 'package:qesma/features/expenses/application/expense_command_builder.dart';
import 'package:qesma/features/expenses/application/expense_form_controller.dart';
import 'package:qesma/features/expenses/application/expense_form_prefill.dart';
import 'package:qesma/features/expenses/application/expense_form_state.dart';
import 'package:qesma/features/expenses/presentation/pizza_drawing.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../support/expense_form_rig.dart';
import '../../support/fake_expenses_server.dart';

/// SA25: an item split by slices (A212-A215, one pizza only: A219) in the form's state, controller, request and prefill.
const List<String> _members = [kYou, kAsem, kMohsen];

const ItemDraft _pizza = ItemDraft(id: 'p', name: 'Pizza', amountText: '255', slicesPerUnit: 8, slices: {kMohsen: 1, kYou: 4, kAsem: 3}, touched: true);

ExpenseFormState _bill(List<ItemDraft> items) => ExpenseFormState(
      title: 'Lunch',
      amountText: '',
      date: Date(2026, 10, 18),
      singlePayerId: kYou,
      splitMode: SplitMode.itemized,
      serverTotalMinor: 25500,
      itemized: ItemizedDraft(items: items),
    );

Map<String, dynamic> _firstItem(ExpenseCommand command) =>
    (((jsonDecode(jsonEncode(commandJson(command))) as Map)['items'] as List).first as Map).cast<String, dynamic>();

void main() {
  group('ItemDraft', () {
    test('the assignees of a sliced item are exactly the people with slices', () {
      expect(_pizza.assigneeIds, {kYou, kAsem, kMohsen});
      expect(_pizza.validFor(_members), isTrue);
      expect(_pizza.slicesLeft(_members), 0);
    });

    test('every slice must be given: one short is missing people, and it is counted once', () {
      final short = _pizza.withSlices(8, const {kYou: 4, kAsem: 3});
      expect(short.slicesLeft(_members), 1);
      expect(short.validFor(_members), isFalse);
      expect(short.missingCount(_members), 1);
      expect(_bill([short]).itemizedIssues(_members).map((i) => i.kind), contains(IssueKind.itemSlices));
      expect(_bill([_pizza.withSlices(8, const {})]).itemizedIssues(_members).map((i) => i.kind), contains(IssueKind.itemMembers));
    });

    test('a member who is gone loses their slices, so the item is flagged', () {
      const now = [kYou, kAsem];
      expect(_pizza.slicesAmong(now), {kYou: 4, kAsem: 3});
      expect(_pizza.slicesLeft(now), 1);
      expect(_pizza.validFor(now), isFalse);
      expect(buildItemizedCommand(_bill([_pizza]), memberIds: now), isNull);
    });

    test('copies: a duplicate keeps the slices, choosing people equally ends them', () {
      final copy = _pizza.withId('q');
      expect(copy.slicesPerUnit, 8);
      expect(copy.slices, _pizza.slices);
      expect(_pizza.copyWith(name: 'Big pizza').slices, _pizza.slices);
      final equal = _pizza.copyWith(assigneeIds: {kYou});
      expect(equal.slicesPerUnit, null);
      expect(equal.slices, <String, int>{});
      expect(equal.assigneeIds, {kYou});
      expect(_pizza.withId('r', assigneeIds: {kAsem}).sliced, isFalse);
    });

    test('sameAs sees a different size and different counts', () {
      expect(_pizza.sameAs(_pizza.withSlices(8, const {kYou: 4, kAsem: 3, kMohsen: 1})), isTrue);
      expect(_pizza.sameAs(_pizza.withSlices(8, const {kYou: 3, kAsem: 4, kMohsen: 1})), isFalse);
      expect(_pizza.sameAs(_pizza.withSlices(6, _pizza.slices)), isFalse);
      expect(_pizza.sameAs(_pizza.copyWith(assigneeIds: _pizza.assigneeIds)), isFalse, reason: 'same people, but equally');
    });
  });

  group('the request', () {
    test('a sliced item sends its size and the counts in member order', () {
      final item = _firstItem(buildItemizedCommand(_bill([_pizza]), memberIds: _members)!);
      expect(item, {
        'name': 'Pizza',
        'amountMinor': 25500,
        'assigneeMemberIds': _members,
        'slicesPerUnit': 8,
        'assigneeSlices': [
          {'memberId': kYou, 'slices': 4},
          {'memberId': kAsem, 'slices': 3},
          {'memberId': kMohsen, 'slices': 1},
        ],
      });
    });

    test('an item that is not sliced sends exactly what it sent before', () {
      const plain = ItemDraft(id: 'a', name: 'Pizza', amountText: '255', assigneeIds: {kYou, kAsem});
      expect(_firstItem(buildItemizedCommand(_bill([plain]), memberIds: _members)!), {
        'name': 'Pizza',
        'amountMinor': 25500,
        'assigneeMemberIds': [kYou, kAsem],
      });
    });
  });

  group('a saved bill', () {
    ExpenseView saved({int quantity = 1, List<int> slices = const [4, 3, 1]}) {
      final json = copyJson(fixtureMap('expense_itemized_v5'));
      ((json['items'] as List).first as Map<String, dynamic>)
        ..['quantity'] = quantity
        ..['assigneeMemberIds'] = _members
        ..['slicesPerUnit'] = 8
        ..['assigneeSlices'] = [
          for (var i = 0; i < 3; i++) {'memberId': _members[i], 'slices': slices[i]},
        ];
      return expenseFrom(json);
    }

    ItemDraft first(ExpenseView e) => formFromExpense(e, memberIds: _members, fallbackPayerId: kYou).itemized.items.first;

    test('opens with its size and counts, and its unsliced items open as before', () {
      final form = formFromExpense(saved(), memberIds: _members, fallbackPayerId: kYou);
      expect(form.itemized.items.first.slicesPerUnit, 8);
      expect(form.itemized.items.first.slices, {kYou: 4, kAsem: 3, kMohsen: 1});
      expect(form.itemized.items[1].sliced, isFalse);
    });

    test('slices on two pizzas (allowed by the contract, never offered here) open with nobody chosen, not a changed split', () {
      final item = first(saved(quantity: 2, slices: const [8, 6, 2]));
      expect(item.quantity, 2);
      expect(item.sliced, false);
      expect(item.assigneeIds, <String>{});
      expect(item.validFor(_members), isFalse);
    });
  });

  group('the controller', () {
    late FakeExpensesServer server;
    late ExpenseFormController form;
    late String id;

    ItemDraft item() => form.form!.itemized.items.first;

    setUp(() async {
      server = FakeExpensesServer();
      final container = await formContainer(server);
      addTearDown(container.dispose);
      form = formController(container, server);
      form.startCreate();
      form.setSplitMode(SplitMode.itemized);
      id = item().id;
      form
        ..setItemName(id, 'Pizza')
        ..setItemAmount(id, '255')
        ..setSlices(id, 8, const {kYou: 5, kAsem: 3, kMohsen: 0});
    });

    test('setting slices keeps only people who had some; choosing equal clears them', () {
      expect(item().slicesPerUnit, 8);
      expect(item().slices, {kYou: 5, kAsem: 3});
      form.setAssignees(id, {kYou, kMohsen});
      expect(item().sliced, false);
      expect(item().assigneeIds, {kYou, kMohsen});
    });

    test('raising the quantity ends the split and asks again; a step that changes nothing keeps it', () {
      form.stepItemQuantity(id, -1);
      expect(item().slices, {kYou: 5, kAsem: 3});
      form.stepItemQuantity(id, 1);
      expect(item().quantity, 2);
      expect(item().sliced, false);
      expect(item().assigneeIds, <String>{});
      form.setSlices(id, 8, const {kYou: 8});
      expect(item().sliced, isFalse, reason: 'slices are for one pizza (A219)');
    });

    test('duplicate copies the size and the counts', () {
      form.duplicateItem(id);
      final copy = form.form!.itemized.items[1];
      expect(copy.slicesPerUnit, 8);
      expect(copy.slices, {kYou: 5, kAsem: 3});
      form.setSlices(copy.id, 6, const {kMohsen: 6});
      expect(item().slices, {kYou: 5, kAsem: 3}, reason: 'each pizza has its own split');
    });

    test('splitting by units gives items that are not sliced', () {
      form.splitItemUnits(id, const {kYou: 1, kAsem: 1});
      expect(form.form!.itemized.items.map((i) => (i.sliced, i.assigneeIds.single)), [(false, kYou), (false, kAsem)]);
    });

    test('a tick never changes a sliced item', () {
      form
        ..toggleAssignee(id, kYou)
        ..toggleAssigneeForPerson(kMohsen, id)
        ..setPersonOnAllItems(kMohsen, on: true)
        ..setPersonOnAllItems(kYou, on: false);
      expect(item().slices, {kYou: 5, kAsem: 3});
    });
  });

  test('initials for a slice: two words, one word, Arabic letters kept apart, nothing to show', () {
    expect(avatarInitials('Mohamed Ramadan').replaceAll('\u200c', ''), 'MR');
    expect(avatarInitials(' abdullah '), 'Ab');
    expect(avatarInitials('محمد رمضان'), 'م\u200cر');
    expect(avatarInitials('A'), 'A');
    expect(avatarInitials('  '), '?');
  });

  test('people whose names or colours clash are still told apart in the drawing', () {
    MemberDto member(String id, String name) => MemberDto((b) => b
      ..id = id
      ..displayName = name
      ..isYou = false
      ..hasAccount = false
      ..createdAt = DateTime.utc(2026)
      ..sortOrder = 0
      ..role = 'MEMBER'
      ..status = 'ACTIVE');
    // These ids are the captured group's; two of them share an avatar tint.
    final people = [member(kYou, 'Mohamed'), member(kAsem, 'Asem'), member(kMohsen, 'Mohsen')];
    expect(avatarTintIndex(kYou), avatarTintIndex(kMohsen));
    final tints = sliceTints(people, 6);
    expect(tints.values.toSet(), hasLength(3));
    expect(tints[kYou], avatarTintIndex(kYou), reason: 'the first one keeps their own colour');
    expect(sliceInitials(people).values.map((t) => t.replaceAll('\u200c', '')), ['Mo', 'As', 'Mh']);
    final many = [for (var i = 0; i < 9; i++) member('m$i', 'Member')];
    expect(sliceTints(many, 6), hasLength(9), reason: 'more people than colours: they share again');
  });
}
