---
description: "SA25 — Item split picker UI (P15): equal / by quantity / by slices, pizza drawing, item card, by-person view, read-only details"
---

Read AGENTS.md, mobile/AGENTS.md, `.claude/mobile/SCREEN_MAP.md` (rows P15, P8-01, P7-01), docs/design/ITEM_SPLIT_PICKER.md (whole file: it is the UI spec, strings included), docs/STANDALONE_SPEC.md 18.5 and 23, Decision Log entries A172, A181, A212–A215 (Grep), and open the three `docs/design/screens/P15-*.png` pictures. Then read, in `lib/features/expenses/`: `presentation/member_picker_sheet.dart`, `itemized_items_card.dart`, `itemized_by_person.dart`, `assignee_summary_chip.dart`, `expense_blocks.dart`, `shares_editor.dart` (it also opens the picker), `application/expense_form_state.dart`, `expense_form_controller.dart`, `expense_command_builder.dart`, `expense_form_prefill.dart`; `lib/core/widgets/member_avatar.dart`; and the existing `itemized_*` tests and goldens. Prerequisite: SA24 merged. Skills (max 4): ui-ux-pro-max, design-system, ux-copy, accessibility-review. Note: Python is not installed on this machine, so the ui-ux-pro-max search script cannot run; use the rules in the skill text.

Why: "who shared this item?" can only be answered equally or by whole units today. The pictures show two things that are **not built**: the "Leftover" frame (every slice must be given, A213) and the "نصيب كل واحد من الصنف" box (A215).

Step 0 (plan, wait for approval, with an ASCII layout of the slices mode at quantity 1 and 2):
1. **State:** `ItemDraft` gains the size and the slices per member. A sliced item's assignees are exactly the members with slices, so the two can never disagree. Update `copyWith`, `withId`, `sameAs`, `validFor` and `missingCount`.
2. **Controller rules:**
   - set slices, and choosing equal clears them;
   - a quantity change keeps the size and clears the counts;
   - duplicate copies size and counts;
   - `splitItemUnits` must produce **unsliced** items (it uses `withId` like duplicate does);
   - `toggleAssignee` and `setPersonOnAllItems` must never leave a sliced item with wrong counts.
3. **Builder and prefill:** send the BSA5 fields only when sliced; a saved sliced item reopens on بالشرايح; slices of a member who is no longer active are dropped and the item is flagged.
4. **Picker:** segments, limits and "Done" rules of design sections 1 and 2, with one draft per mode. "+" is disabled at the limit in **both** counting modes (by quantity allows over-assigning today). The shares editor's picker stays people-only, with no segments.
5. **Pizza drawing:** one small `CustomPainter` (design section 2), theme tokens only, one semantic label; above 4 units there is no drawing.
6. **Item card, by-person view and validation:** design section 3. In the by-person view, adding or removing a person on a sliced item opens the picker on بالشرايح.
7. **Read-only details and history:** show the slices per person as saved, never a calculated amount.
8. **Strings:** ar and en with ICU plurals; delete the strings this change makes unused.

Implement per the approved plan; reuse `_UnitRow`, `StatusBanner`, `AppChoiceChip` and `MemberSearchField`. Split `member_picker_sheet.dart` into files rather than growing it.

Tests:
- **Controller and builder:** every rule in points 1–3, JSON with and without slices, and an unsliced bill sending exactly the same body as before.
- **Widgets, ar and en:** the UI test list at the end of the design file, plus: "Done" disabled one slice short; a bigger size keeps the counts; the shares editor shows no segments; by-person add and remove on a sliced item.
- **Goldens:** slices at quantity 1 and 2, light and dark, and the item card.
- **Contrast:** initials on slice colours and the slice next to the sheet background, both palettes, in `contrast_test.dart`.
- **Integration:** extend `test/integration/expense_itemized_flow_test.dart` with create, reopen and edit of a sliced item.

Constraints: no money math in the UI (slice counts are counts, not money); SCREEN_MAP rules; touch targets ≥ 48 dp; no new dependency; old drafts and bills still open and save. Done when `flutter analyze` and `flutter test` pass, the status line of mobile/AGENTS.md is updated, and a short device checklist is written for the owner (one pizza, two pizzas, custom size, changing the quantity after splitting, text scale 2.0, TalkBack). Then Stop protocol.
