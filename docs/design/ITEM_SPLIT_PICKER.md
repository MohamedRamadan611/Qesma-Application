# Item split picker: بالتساوي / بالكمية / بالشرايح (P15)

**Status: design handoff, not yet a spec.** The owner approved the three modes and the rule for showing بالكمية (2026-12-26). Points marked **OPEN** need the owner's answer and a Decision Log entry before any money code is written (AGENTS.md).

Interactive design (private to the owner): https://claude.ai/artifact/Vk1Xii9C9EQiMD94z6HGZd
Pictures: `screens/P15-01-Item-Split-Quantity-1.png`, `screens/P15-02-Item-Split-Quantity-3.png`, `screens/P15-03-Item-Split-Slices-Quantity-2.png`.

It extends the existing sheet in `mobile/lib/features/expenses/presentation/member_picker_sheet.dart`, opened from "مين شارك؟" on the item card.

## 1. Which modes show

| Item quantity | Segments, in reading order (RTL) |
|---|---|
| 1 | بالتساوي · بالشرايح |
| 2 or more | بالتساوي · بالكمية · بالشرايح |

- The segmented control is now always visible for a group with 2+ members (today it appears only when quantity > 1). With one member there is no control, as today.
- بالكمية is **not rendered** at quantity 1; it is not shown disabled.
- A new item opens on بالتساوي. An item saved with slices reopens on بالشرايح with its counts.
- Each mode keeps its own draft while the sheet is open. X or dismissing the sheet discards everything; only "تم" applies.

## 2. The three modes

| | بالتساوي | بالكمية | بالشرايح (new) |
|---|---|---|---|
| Body | الكل / لا أحد, count, checkbox rows | Quantity line, مسح الكل, status, stepper rows | Size chips, pizza drawing, count, مسح الكل, status, stepper rows |
| Limit | none | sum ≤ quantity | sum ≤ slices per unit × quantity |
| "تم" enabled | always, as today | only when sum == quantity | when sum ≥ 1 |
| "تم" result | assignees on the item | item is **replaced by one item per person** (A172, `splitItemUnits`, unchanged) | item stays **one item**, with slices per person |

"+" is disabled for everyone when the limit is reached, so an over-assigned state cannot be entered.

### Slices details
- **Sizes:** كبيرة 8, وسط 6, صغيرة 4, عدد تاني (stepper, 2 to 16 per unit). Default كبيرة. **OPEN:** the 2–16 range.
- **Quantity > 1:** the size is per unit. 2 large pizzas = 16 slices.
- **Smaller size chosen:** if more slices are already given than the new total, all counts reset to 0.
- **Leftover slices (OPEN, assumed):** allowed. Their cost is shared by the people who ate, in proportion to their slices.
- **Half slices (OPEN, assumed):** not supported; whole numbers only.

### Pizza drawing
- One circle per unit: 176 dp for 1; 112 dp for 2; 72 dp for 3; 84 dp in a 2×2 grid for 4. Above 4 units, no drawing, only the count.
- Slices fill clockwise from the top, grouped by member in list order. Unassigned slices use `skeleton`-like `hairline`.
- Slice colour = the foreground of the member's `avatarTints` pair. Two members can share a tint, so with 1 or 2 units each slice also carries short initials.
- It is a picture, not a control: steppers are the only input. It has one semantic label (the status text).

## 3. The item card after "تم"
- **Slices:** small pizza icon, "بالشرايح · 8 من 8", then "Mohamed 3، Abdullah 2، …".
- **Quantity changed later on the card:** the size stays. If the given slices no longer fit, counts reset and the item shows its "missing people" error.
- **Duplicate** copies the size and the counts.
- **By-person view:** adding or removing a person on a sliced item opens this sheet on بالشرايح instead of toggling, because a toggle has no slice count.
- **"نصيب كل واحد من الصنف" box: OPEN.** The preview has no per-item shares today and the client must not calculate money. Either add per-item shares to the preview, or leave the box out and use the existing per-person breakdown.

## 4. Strings

| Use | Arabic | English |
|---|---|---|
| Modes | بالتساوي / بالكمية / بالشرايح | Equal / By quantity / By slices |
| Sizes | كبيرة / وسط / صغيرة / عدد تاني | Large / Medium / Small / Other |
| Custom size | الواحدة كام شريحة؟ | How many slices in each? |
| Nothing given | حدّد كل واحد أكل كام شريحة. | Set how many slices each person had. |
| All given | كل الشرايح اتوزّعت. | All slices are assigned. |
| Leftover | فاضل {slices}. تمن الباقي هيتقسم على اللي أكلوا، كل واحد بنسبة شرايحه. | {slices} left. Their cost is shared by the people who ate, in proportion to their slices. |
| Quantity unfinished | وزّعت {x} من {n}. لازم توزّع الكمية كلها. | Assigned {x} of {n}. Assign all of them. |
| Quantity finished | كل الكمية موزّعة. هيتحوّل لصنف لكل شخص. | All assigned. This becomes one item per person. |

- The current label "حسب الكمية" (`expenseItzPickerModeQuantity`) becomes "بالكمية".
- Slice counts use ICU plurals: شريحة واحدة, شريحتين, 3–10 شرايح, 11+ شريحة.

## 5. Look and accessibility
- Use theme tokens only (`primary`, `primaryContainer`, `warningContainer`, `successContainer`, …), so light mode works. The mockup shows dark mode.
- Touch targets are at least 48 dp (`kMinTouch`). The mockup's 44 px steppers must be 48 dp in the app.
- Status is always an icon plus words, never colour alone, in a live region.
- At text scale above 1.3 the size chips wrap to two rows and the count goes under the drawing. The body scrolls; "تم" stays fixed.
- Member search above 8 members applies to all three modes.

## 6. Calculation (proposal for the spec)
Only step 1 of the itemized algorithm (STANDALONE_SPEC 18.2) changes: a sliced line is allocated by LRM with weights = slices per person, instead of weight 1 each. Discount, service, tax, delivery and adjustment are untouched, and items without slices compute exactly as before.

| Case (members in `sort_order`) | Expected |
|---|---|
| 255.00, size 8, slices 3/2/2/1 | 95.63 / 63.75 / 63.75 / 31.87 |
| 255.00, size 8, slices 3/2/2/0 (one left) | 109.28 / 72.86 / 72.86 / 0 |
| 2 × 255.00, size 8, slices 6/4/4/2 | 191.25 / 127.50 / 127.50 / 63.75 |
| Slices sum 0, or above size × quantity | `VALIDATION_ERROR` |

Proposed data: `slicesPerUnit` on the item (absent = not sliced) and a slice count per assignee.

## 7. Build order
1. Spec section, Decision Log entries and shared test vectors.
2. Java contract and engine, `openapi.json`, regenerated Dart client (contract first, A175).
3. Dart engine, local schema 15 with migration, validator, backup, revision snapshots, request hash (only when sliced).
4. This sheet, the item card, the by-person view and strings.

**UI tests:** segments at quantity 1 and 2; quantity 2 → 1; "تم" rules per mode; "+" stops at the limit; X discards; reset on a smaller size; reopening a sliced item; duplicate; more than 8 members; text scale 2.0.
