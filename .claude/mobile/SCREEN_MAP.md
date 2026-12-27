# Mobile reference map: screens, API, scope (read this before any `fl*` prompt)

This file is shared context for the Flutter prompts (`.claude/commands/fl*.md`). It reconciles three sources that do not fully agree: the screen images (`docs/design/screens/`), the Phase 1 spec (`docs/PROJECT_SPEC.md` sections 3 and 9) and the real API (`docs/openapi.json`). When they disagree, **the API and spec win; the design is never "made to work" with fake data.**

## 1. Rules that apply to every mobile prompt
1. **Phase 1, plus the Phase 2 features that are switched on.** Build what the spec lists and the backend supports. Anything else in a design is **omitted** (not disabled, not faked, not "coming soon"). A Phase 2 feature (invites, settlements v2, payment handles, reminders, notifications, account deletion) exists in the app only after the prompt that builds it adds the feature to `enabledFeatures` in `mobile/test/guards/scope_guard_test.dart` (same commit as its screens); until then the guard fails on its words, icons and routes. Elements omitted for good (guest mode, contacts, cover photos, ...) are never enabled. **Standalone release (STANDALONE_SPEC 15):** receipt scan, export/import (backup), My share, recap, pool, calculator and voice entry are unlocked one by one by their own prompts through feature keys in the same guard; in `QESMA_MODE=local` the server-only features are hidden per mode (SA4). Section 4 lists what is hidden.
   - **Roles (FL10):** `GroupDto.yourRole` / `GroupSummaryDto.yourRole` (OWNER, ADMIN, MEMBER) feed `Permissions` (`lib/core/permissions`). It only shows or hides controls; the server decides and every call still handles `403 FORBIDDEN` (the app then re-reads the group, so the role and buttons catch up) and `404`. Unknown role = MEMBER. Expense and payment edit/delete buttons are not hidden by role because the API does not say who created them (open item for B13/B19).
   - **Several phones (FL10):** no sockets or timers. Pull-to-refresh on every list, and a refetch of what is on screen when the app returns from the background (at most every 15 s).
2. **No money arithmetic in Dart** beyond what the spec explicitly allows (and, in the standalone release, beyond `packages/qesma_engine`, `core/money` and `lib/local/service/`, which are the only places allowed, ADR-011). Allowed: summing amounts the user typed (payer "remaining" indicator, exact-share "remaining" indicator) and counting. Everything else (splits, rounding, service, tax, totals, balances, suggested transfers, "equal" prefills, "half"/percent shortcuts) comes from the backend: `POST /groups/{gid}/expenses/preview` and `GET /groups/{gid}/balances`. To prefill "equal" amounts, call preview with the EQUAL split and copy `members[].owedMinor`.
3. **Money is `int` piasters.** Never `double`/`num`/`Decimal` for amounts. Parse user input ("1,000.50", Arabic-Indic digits) with string logic into piasters; format with Western digits (0-9) and the suffix `ج.م` (Decision A3). Maximum amount 10^12 piasters.
4. **Percentages are integer basis points** (`bps`): parse "12" -> 1200, "12.5" -> 1250 by string logic (max 2 decimals, 0..100.00).
5. **The API client is generated** from `docs/openapi.json` (`docs/mobile-client.md`); never hand-write or edit API models. If the contract is wrong, fix the backend and regenerate.
6. **Idempotency:** every create (`POST` expenses, settlements) carries a UUID `Idempotency-Key` generated once per user action and reused for retries of the same request body; a changed body gets a new key. Groups and members have no key (Decision A24): disable the button while in flight and re-read the list after an ambiguous failure.
7. **Optimistic concurrency:** edits and deletes of expenses and group edits send `If-Match: "<version>"` taken from the last read; `409 VERSION_CONFLICT` -> conflict dialog -> reload.
8. **Arabic first, full RTL**, ARB files (ar primary, en secondary), Android first, online only in server mode (clear error + retry when offline); local mode is offline by design.
9. **Never log** tokens, emails, names or titles. Tokens live in secure storage only.

## 2. Screen files: naming warning
The two files below are **swapped** relative to `docs/design/STITCH_PROTOTYPE_LINKING.md`. Open by content, not by number:
- `P7-01-Itemized restaurant.png` shows the **expense details** page (read-only view of a saved restaurant bill).
- `P8-01-Expense-Details.png` shows the **itemized bill editor** (items, service/tax toggles, per-person breakdown, save).
Do not rename the files without telling the owner; the prompts below use the real file names.

## 3. Screen -> prompt -> endpoints

| Screen file | What it shows | Prompt | Endpoints | Build (Phase 1) | Omit |
|:--|:--|:--|:--|:--|:--|
| `P1-01-splash.png` | Splash | fl2 | `GET /me` (session restore) | logo, restore session | - |
| `P1-02-Welcome.png` | Onboarding value props + "start" | fl2 | - | static welcome, terms/privacy links (placeholder URLs until legal pages exist) | - |
| `P1-03-Sign-in.png` | Google sign-in | fl2 | `POST /auth/google` | Google button, loading, errors by code | "explore as a guest" (no guest mode) |
| `P11-04-Session-Expired.png` | Session-expired dialog | fl2 | `POST /auth/refresh` | dialog + Google sign-in again | "continue as guest" |
| `P2-01-Group-List.png` | Groups list | fl3 | `GET /groups` | cards: name, type chip, last activity (`lastExpenseAt`), total spent, member count, "you are owed/owe" from `yourNetMinor` (after B9); FAB new group; empty state | cross-group header numbers unless all groups share one currency (then only "net" = sum of `yourNetMinor`); "monthly spend", "11 friends", quick settings, bell, cover photos, member avatar stacks, "ready to settle / pay now" chips, bottom tabs "Activity" and "Expenses" (Phase 2/3) |
| `P2-02-Create-Group.png` | Create group | fl3 | `POST /groups` | name (max 60), type chips (TRIP/HOUSING/OUTING/OTHER), currency shown fixed EGP | cover photo, "add members from contacts" (no contacts access in Phase 1), name counter says /40: backend limit is 60 |
| `P2-03-Edit-Group.png`, `P2-03-Validate-Group.png` | Edit group, validation state | fl3 | `GET/PATCH/DELETE /groups/{gid}`, members | rename, type, delete group (blocked dialog on `GROUP_NOT_EMPTY`), created date | photo, "admin" role label, "toggle status" card |
| `P3-01-Group-Home & Expenses-Tab.png` | Group home, Expenses tab | fl3 (shell), fl4 (list) | `GET /groups/{gid}`, `GET .../expenses` | header (name, type, member count, total spent), tabs (Expenses/Balances/Members), list grouped by date, title, total, "your share", payer text, split-type chip, participant count, filters (date range, member), FAB | location text under the date, category icons, "settlement status" and "approx. share per person" in the header (cost per head lives on the budget screen, sa20, not the header), promo tip card |
| `P4-Add-Member.png` | Add member sheet (+ duplicate error) | fl3 | `POST /groups/{gid}/members` | name (max 40), `DUPLICATE_MEMBER_NAME` inline | colour picker (no backend field) |
| (no file) | Avatars (SA22, both modes): picker sheet (grid, "no avatar" first, ring + check for the selected one, spoken description per picture), `AvatarField` on add/edit member, local name screen and edit profile; on create group a tap on a member chip | sa22 | `avatarKey` on `POST/PATCH .../members`, `PATCH /me` (`clearAvatarKey` to remove) | picture wherever a member is shown, initial without a key or for an unknown key; a linked member has no picker ("you" is sent to the profile) | photos, uploads; join screen and join requests keep initials (their data has no key) |
| (no file) | Members tab, member options, rename, delete confirm/blocked | fl3 | `PATCH/DELETE .../members/{mid}` | derive from DESIGN.md + the add-member sheet | member photos, roles |
| `P5-01-Add Expense.png` | Add expense (equal / selected / exact) | fl5 | `POST .../expenses/preview`, `POST/PUT .../expenses` | title (max 100), amount, date, paid-by summary, split tabs (all, selected, exact amounts), per-member amounts from preview, "remaining" banner | receipt photo, emoji in the title field, per-member notes ("shared in the trip") |
| `P6-01-Paid by.png` | Multi-payer sheet | fl5 | preview | payers with amounts, running "remaining", `payersTotalMatches`, "split among selected payers" (use preview) | "main payer / participant" captions that are not data |
| `P8-01-Expense-Details.png` (**itemized editor**) | Restaurant bill editor | fl6, sa16 | preview, `POST/PUT .../expenses` | SA16: "by item / by person" switch; compact item cards (name, quantity stepper, unit price, ⋮ menu with duplicate, split units between people and delete with undo; inline chips for 5 members or fewer, otherwise a summary chip and the member picker sheet with search above 8); one discount row, service and tax rows, each with a switch and a `% | ج.م` toggle; tax base chips only with service and tax both on; adjustment with the automatic-adjustment note (printed total within 100 piasters, A174); per-person breakdown rows that expand to items, discount, service and tax; totals; payers match banner; Save always enabled on this tab, shows the count of missing fields and scrolls to the first; required marks | item icons/emoji and descriptions (the receipt scan is SA12, local mode only); per-item discounts (one discount for the whole bill, A171); units assigned per person inside one item (A172: the menu splits it into one item per person); any money math in widgets (the line shows the typed "3 × 15.25", the numbers are the preview's) |
| `P7-01-Itemized restaurant.png` (**expense details**) | Expense details | fl4 | `GET .../expenses/{eid}`, `GET .../revisions`, `DELETE` | payers, items with `×qty` and assignees as "names +N" that expand, subtotal/discount/service/tax (as a rate or an amount)/adjustment, per-person breakdown, "edited (version N)" badge, history, edit, delete with confirm | payment method per payer, item icons, "delete permanently" wording (it is a soft delete: say "delete") |
| `P9-01-Balance-Tab.png` | Balances tab | fl7 | `GET .../balances`, `GET .../settlements` | nets with sign + colour + text, "you" badge (after B9), suggested transfers with "Record payment", settlement history with delete, "N transfers needed" / "all settled" from the transfers count | per-member activity captions ("paid for the hotel"), undo snackbar (no restore endpoint) |
| `P9-02-Pay.png` | Record payment sheet | fl7 | `POST .../settlements` | from, to, amount (prefilled from the transfer), date, note (max 200) | payment-method chips, "half amount" shortcut, "immediate effect" panel (client arithmetic) |
| `P10-01-Profile-Hub.png` | Profile hub | fl8 | `GET /me`, `GET /groups` | name, email, group count, language, terms/privacy, app version, sign out | role badge, "account settings"/"alerts" rows, default-currency row, avatar |
| `P10-02-Edit-Profile.png` | Edit profile | fl8 | `PATCH /me` | display name (max 60, required) | photo, phone, "preview states" helper |
| `P10-03-Account-Settings.png` | Account settings | fl8 | - | connected Google email (read only), sign out | InstaPay/wallet handles live on their own screen (FL14, from the Account tab), not here; export (out of scope), active devices, sign out everywhere, **delete account** (required before public release, not in the Phase 1 backend: record as an open item) |
| `P11-01-No-Internet.png`, `P11-02-Generic-Error.png`, `P11-03-Loading-pattern.png` | Offline, generic error, skeleton | fl1, fl8 | - | shared widgets used everywhere | - |
| `P11-05-Coach-Marks.png` | 3-step first-run tour | fl8 (optional, last) | - | only if time allows | - |
| `P12-01-Invite-Sheet.png` | Invite sheet: code, link, share, expiry, approval toggle, revoke | fl11 | `createInvite`, `listInvites`, `revokeInvite` | code in a large copyable box (XXXX-XXXX), link, system share sheet, copy, expiry 1/7/30 days, approval toggle, revoke with confirm, list of active invites; Owner/Admin only (`canManageInvites`) | the sample code `DHB-4821` (the real code is longer and random) |
| `P12-02-Join Screen.png` | Join: who are you? + edge-case preview panel | fl11 | `getInvitePreview`, `joinGroup` | group name, inviter, member count, radio cards of **unclaimed names only**, "I am a new member", join; states expired / revoked / waiting for approval / already a member; code entry fallback and the App Link `/join/<code>` | **balance chips on the member cards** (a person who has not joined must not see the group's money), the "edge cases" panel (design-only), photos |
| `P12-03-Member-Tab-Update.png` | Members tab v2: connected / name only, role chips, options sheet | fl12 | `listJoinRequests`, `approveJoinRequest`, `rejectJoinRequest`, `unlinkMember` (+ B12 endpoints) | badges from `hasAccount`, role chips from `role`, options per role, join-requests inbox, leave, transfer ownership | photos, activity captions |
| `P13-01-Transfer.png`, `P13-02-Receiver-View.png`, `P13-03-Status Chips.png`, `P13-03-Disputed-Settlement.png` (two files share the number: open by content) | Two-sided settlement: pay card with handles, receiver confirm, status chips, disputed detail | fl13 | B13 + B14 endpoints (built in FL13: `confirmSettlement`, `disputeSettlement`, `cancelSettlement`, `listSettlements(status)`, `transfers[].receiverHandles`) | transfer card with the receiver's handles and the "the app does not move money" note, "I paid", receiver "received / not received", chips (pending amber, confirmed green, disputed red, cancelled), disputed detail with confirm / cancel by role | the **attached transfer screenshot**, the **transaction number**, photos, bank-verified labels (no backend data) |
| `P13-04-Remind.png`, `P13-05-Profile-Payment.png` | Remind button, payment details in the profile | fl14 | B14 + B16 endpoints (built in FL14: `getPaymentHandles`, `updatePaymentHandles`, `remindTransfer`, `transfers[].canRemindAt`, `Problem.nextAllowedAt`) | InstaPay and wallet fields with the privacy note, "Remind" disabled from the server's next-allowed time | the design's friends-preview card, "fast and free" and "ready to pay" chips, verified tick, "cash / bank" tag and tip card (not in the spec); the disabled Remind state, the ghost caption and the remove confirmation have no design (built from existing components) |
| `P14-02-Group-Activity.png`, `P14-03-Notification-Settings.png` | Activity feed, notification settings | fl15 | B15 + B16 endpoints (not in the contract yet) | timeline from event types (one ARB template per type), notification center, per-group mute, global switch | avatar photos; there is **no screenshot of the notification center list** (derive it) |
| (no file) | Pool & treasurer: Pool section in Edit group, pool card on the group home, Pool screen (`/groups/:gid/pool`), deposit sheet, "Paid from the pool" switch in the expense form, one note on the Balances tab | sa10 | `PATCH /groups/{gid}` (`treasurerMemberId`), `POST .../settlements` (`kind=POOL_DEPOSIT`), `POST/PUT .../expenses` (`paidFromPool`), `GroupDto.poolBalanceMinor`; deposited/spent from the local read-model | meter shown as sent (negative = "the treasurer covered X" in words + icon), deposits newest first with cancelled ones tagged; treasurer locked after the first deposit or pool expense (A137) | clearing the treasurer (A167), self-deposit (A138) |
| (no file) | Khorouga calculator (حاسبة البنزين والمشوار): two-row menu on the expenses FAB (local mode), calculator screen (`/groups/:gid/calculator`) with Fuel and Shared ride tabs, edit-price dialog | sa11 | none: local facade `lib/local/calculator/` (engine `ride/`), saved prices in `fuel_prices`; "Create the expense" opens `expenses/new` with an `ExpenseDraft` (EXACT, FUEL/TRANSPORT) | live result from the facade, field errors under each field, a leg without riders named in words (A141); create disabled until there is a result | maps, distance lookup, fetched fuel prices (A142) |
| (no file) | Shares split (بالحصص): fifth row in the split-method sheet, units stepper per person, optional billing period with "present from–to" per person, "Default share" on the member options sheet, units/days on details and history | sa19 | `POST .../expenses/preview`, `POST/PUT .../expenses` (`splitType=SHARES`, `shareParticipants`, `periodFrom/To`), `PATCH .../members/{mid}` (`defaultShareUnits`) | owed amounts, units and presence ranges from the preview only; **no day count is shown** (decision 1, A198); the billing period is chosen in a range picker when its switch is turned on, cancelling keeps it off, no default range is computed (decision 2); "full period" is the default presence and the presence picker is bounded to the period (decision 3); field errors by `VALIDATION_ERROR` path (`shareParticipants[i].shareUnits/presentFrom/presentTo`, `periodFrom/To`) under the matching row or the period, in our words (decision 4); works in both modes; the split label is "بالحصص" | percent splits (out of the release), presence derived from join/leave dates (A186), any owed or day math in widgets |
| (no file) | Trip budget (A199: exclusive with the pool; create-group radio nothing/pool/budget): Budget section in Edit group (hidden while a treasurer is set), budget card on the group home (only when set), budget screen (`/groups/:gid/budget`) | sa20 | `PATCH /groups/{gid}` (`budgetMinor`, `tripStartDate`, `tripEndDate`); figures from the local `BudgetSummaryRepository` (engine `TripBudget`, local mode only; built in SA20: `ModeFeatures.budget`, compact home card, full breakdown on the screen, today = Africa/Cairo date from `cairoTodayProvider`) | spent of budget, capped bar + bps text, remaining or "over budget by X" in words + icon, per-day list, daily average, per day left, cost per head labelled "تقريبًا"; labelled apart from the pool meter | counting deposits as spending, a budget per category, alerts/notifications |
| `P15-01-Item-Split-Quantity-1.png`, `P15-02-Item-Split-Quantity-3.png`, `P15-03-Item-Split-Slices-Quantity-2.png` | Item split picker: equal / by quantity / by slices (`docs/design/ITEM_SPLIT_PICKER.md`) | sa25 | preview, `POST/PUT .../expenses` (BSA5 fields) | by slices: size chips, pizza drawing, stepper per person, "Done" only when every slice is given (A213); by quantity only when the quantity is 2 or more, by slices only when it is 1 | the "Leftover" frame of P15-01 (A213), the "نصيب كل واحد من الصنف" box (A215), and slices on a quantity above 1 (P15-03 and the third segment of P15-02, A219) |
| (no file) | Conflict screen, delete account | fl16 | B17 endpoints (not in the contract yet) | latest vs yours with re-apply / discard; delete account with consequences and a typed confirmation | - |

## 3b. FL12 members tab: what P12-03 shows and the app omits
The design shows a balance on each member card, a "send reminder" row and a member photo/crown: omitted (balances come from the balances tab, reminders are FL14, no photos). The options sheet lists only what `memberActionsFor` (pure, tested as the whole viewer x target matrix) allows; the server stays the authority.

## 4. Missing designs (derive from `docs/design/DESIGN.md`, the nearest screen and the ux-copy skill; list them in each plan)
Empty states, loading skeletons per screen, delete-group confirm/blocked, delete-member confirm/blocked, delete-expense confirm, edit-conflict dialog, expense history sheet, members tab, all-settled balances, dark theme (light only in Phase 1).

Phase 2 (no screenshot exists): the notification center list (only `P14-02`/`P14-03` exist, there is no `P14-01`), the member options sheet per role, join-requests inbox, leave group, transfer ownership, the version-conflict screen, delete account, the code-entry fallback of the join flow.

## 5. Backend limits the UI must respect
Group name 60 code points · member name 40 · expense title 100 · item name 100 · settlement note 200 · display name 60 · up to 100 payers/participants/shares/items and 100 assignees per item · amounts 1..10^12 piasters (adjustment ±10^12) · `expenseDate` / `settledOn` 2000-01-01..2100-12-31 · page size max 100 (default 20) · request body max 64 KB · invite code 8 characters from `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (typed as XXXX-XXXX, case/dash/Arabic digits accepted), invite expiry 1..30 days (default 7), max uses 1..1000, join name 40 · `/api/v1/invites/**` 30 requests/minute/IP and 10 lookups that find nothing per 15 minutes per user (`RATE_LIMITED`) · auth endpoints 10 requests/minute/IP · access token 15 minutes, refresh token 30 days (rotates on every refresh; **reusing an old refresh token ends the whole session**) · idempotency keys kept 24 hours.

## 6. Endpoints (40 in `docs/openapi.json`: the 24 below, 7 password-auth, 9 invitations)
| Operation | Success | Notes |
|:--|:--|:--|
| `POST /auth/google` `{idToken}` | 200 `AuthResponse` | rate limited; 503 `AUTH_PROVIDER_UNAVAILABLE` |
| `POST /auth/refresh` `{refreshToken}` | 200 `TokenResponse` | single-flight in the client; persist the new token before retrying anything |
| `POST /auth/logout` `{refreshToken}` | 204 | best effort |
| `GET /me`, `PATCH /me` `{displayName}` | 200 `UserDto` | |
| `GET /groups?page&size`, `POST /groups` | 200 `PageResponseGroupSummaryDto` / **201** `GroupDto` | create: no key |
| `GET /groups/{gid}`, `PATCH` (If-Match), `DELETE` | 200 `GroupDto` (+`ETag`) / 204 | 409 `GROUP_NOT_EMPTY` |
| `POST /groups/{gid}/members`, `PATCH .../{mid}`, `DELETE .../{mid}` | **201** `MemberDto` / 200 / 204 | 409 `DUPLICATE_MEMBER_NAME`, `MEMBER_HAS_TRANSACTIONS` |
| `GET /groups/{gid}/expenses?page&size&fromDate&toDate&memberId` | 200 `PageResponseExpenseView` | newest first |
| `POST /groups/{gid}/expenses/preview` `ExpenseCommand` | 200 `ExpensePreview` | no key, nothing saved; payers may be empty |
| `POST /groups/{gid}/expenses` (Idempotency-Key) | 201 `ExpenseView` (+`ETag`, `Idempotency-Replayed`) | |
| `GET/PUT/DELETE /groups/{gid}/expenses/{eid}` (PUT/DELETE: If-Match) | 200 / 200 / **204** | edit sends the explicit participant list |
| `GET /groups/{gid}/expenses/{eid}/revisions` | 200 `ExpenseRevisionView[]` | oldest first |
| `GET /groups/{gid}/balances` | 200 `BalanceView` | positive net = is owed |
| `GET/POST /groups/{gid}/settlements` (POST: Idempotency-Key), `DELETE .../{sid}` | 200 / 201 / **204** | |

Operation ids (the method names of the generated client, fixed in `OpenApiConfig.OPERATION_IDS` and checked by `ApiContractCoverageIT`): `signInWithGoogle`, `refreshSession`, `signOut`, `getMe`, `updateMe`, `listGroups`, `createGroup`, `getGroup`, `updateGroup`, `deleteGroup`, `addMember`, `renameMember`, `deleteMember`, `listExpenses`, `createExpense`, `previewExpense`, `getExpense`, `updateExpense`, `deleteExpense`, `listExpenseRevisions`, `getBalances`, `listSettlements`, `createSettlement`, `deleteSettlement`.

> Since B9 the OpenAPI declares the real success statuses (201 for creates, 204 for deletes); regenerate the client after B9 (`docs/mobile-client.md`).

Phase 2 so far (B10 roles, B11 invitations), method names of the generated client:

| Operation | Success | Notes |
|:--|:--|:--|
| `createInvite` `POST /groups/{gid}/invites` (Idempotency-Key) | **201** `InviteView` | Owner/Admin; `{expiresInDays?, maxUses?, requiresApproval?}`; the response carries `code` and `link` |
| `listInvites`, `revokeInvite` | 200 page / **204** | Owner/Admin; revoking again is not an error |
| `getInvitePreview` `GET /invites/{code}` | 200 `InvitePreview` | any signed-in person; 404 unknown, **410** expired/used up/revoked; no balances |
| `joinGroup` `POST /invites/{code}/join` (Idempotency-Key) | **201** `JoinView` JOINED or **202** PENDING_APPROVAL | body: exactly one of `claimMemberId` / `newMemberName` |
| `listJoinRequests`, `approveJoinRequest`, `rejectJoinRequest` | 200 | Owner/Admin; repeating a decision is fine, the opposite one is 409 `VERSION_CONFLICT` |
| `unlinkMember` `POST /groups/{gid}/members/{mid}/unlink` | **204** | Owner/Admin; keeps the member and its history |

Member lifecycle (B12, built in FL12): `renameMember` also takes `role` and `status` (PATCH), `leaveGroup` `POST /groups/{gid}/leave` (204), `transferOwnership` `POST /groups/{gid}/transfer-ownership` (204). Since B13 `deleteSettlement` is gone from the contract; FL13 replaced the delete-payment UI with `cancelSettlement` (per role, in the settlement detail). Settlement actions (confirm / dispute / cancel) take no body and no key (state-idempotent, A88); a create is PENDING or CONFIRMED by the server's rule (A85), the app never sends a status. Omitted in FL13 for good: attached screenshot, transaction number, photos, verified labels, the success-total card, `canRemindAt` / Remind (FL14).

Still to come with their backend prompts: settlement v2 UI (FL13) (B13), payment handles (B14), activity and notifications (B15), prefs and remind (B16), conflict body and account deletion (B17).

## 7. Error code -> UX
| Code | Meaning | UX |
|:--|:--|:--|
| `VALIDATION_ERROR` (422/400/413/428) | bad input | inline under the field when it can be attributed, else a short generic message; 428/413 are client bugs: generic + log `requestId` |
| `PAYERS_TOTAL_MISMATCH` | payers do not add up | red banner on the payers sheet, save disabled |
| `SPLIT_TOTAL_MISMATCH` | exact shares do not add up | banner on the split section |
| `MEMBER_NOT_IN_GROUP` | stale members | reload the group, keep the form |
| `IDEMPOTENCY_KEY_REUSED` | client bug | new key once, retry once, else generic |
| `DUPLICATE_MEMBER_NAME` | name taken | inline in the add/rename sheet |
| `MEMBER_HAS_TRANSACTIONS` | cannot delete | blocked dialog |
| `GROUP_NOT_EMPTY` | cannot delete group | blocked dialog |
| `OWNER_MEMBER_PROTECTED` | the group creator's own member cannot be deleted (B9) | do not offer delete for the member with `isYou`; if it happens, a short explanatory dialog (rename is allowed) |
| `VERSION_CONFLICT` | edited elsewhere | conflict dialog: reload latest, keep the user's input, let them re-apply |
| `NOT_FOUND` | gone or not yours | "no longer available", go back, refresh |
| `UNAUTHORIZED` | token problem | refresh flow; if it fails: session-expired dialog |
| `RATE_LIMITED` | too many sign-ins | wait message |
| `AUTH_PROVIDER_UNAVAILABLE` | Google keys unreachable | "try again in a moment" |
| `INTERNAL_ERROR` | server bug | generic error with the `requestId` |
| `FORBIDDEN` (403, B10) | a member whose role lacks the permission | short message "your role does not allow that" (`errorForbidden`); the app re-reads the group so the role and buttons catch up (FL10) |
| `INVITE_EXPIRED` (410, B11) | expired or used up | join screen state "this invite has expired": ask an admin for a new invite (FL11) |
| `INVITE_REVOKED` (410, B11) | revoked by an admin | join screen state "this invite was cancelled" (FL11) |
| `ALREADY_MEMBER` (409, B11) | already a member of this group | join screen state: open the group (found by name in the refreshed list) (FL11) |
| `MEMBER_ALREADY_CLAIMED` (409, B11) | somebody else claimed that member | notice, list re-read, typed name kept (FL11) |
| `MEMBER_INACTIVE` (422, B12) | a member who left was used in a change | notice "this member has left", group re-read (FL12) |
| `OWNER_MUST_TRANSFER` (409, B12) | the owner tried to leave | dialog "transfer ownership first", then the transfer picker (FL12) |
| (not in the contract yet) `INVALID_STATE_TRANSITION` 409 (B13), `REMIND_RATE_LIMITED` 429 (B16) | | added with their prompts |

## 7. Hidden in local mode (SA4, `QESMA_MODE=local`)
One table decides: `mobile/lib/core/features_for_mode.dart` (`ModeFeatures`); `Permissions` is built from it, so role-based checks follow. Hidden means absent from the widget tree and the route table, never disabled. Server mode is unchanged. Proof: `test/features/mode/local_mode_hidden_test.dart` (ar/en, text scale 1.0 and 2.0) and `test/guards/mode_guard_test.dart`.

| Area | Hidden in local mode | What the person sees instead |
|:--|:--|:--|
| Sign-in | splash retry, welcome -> sign-in, Google / username / register screens, password change, session-expired dialog, token storage | welcome -> "اسمك إيه؟" (name, 1-60, `PATCH /me` creates the profile) -> groups list |
| Account | sign out, account settings, delete account, email / username / "connected Google account" lines | name, edit name, language, appearance, own payment details, terms, privacy, version; local mode adds the Backup section (export, restore) and the groups-list reminder banner (SA5) |
| Invites and join | invite button / sheet, "have an invite code?" (groups list and empty state), `/join`, `/join/<code>` (ignored: lands on the groups list), join requests banner and screen | nothing |
| Members | role chips (owner / admin), linked / name-only badges, role actions, unlink, mark left / reactivate, leave group, transfer ownership | members with add, rename, delete (ghosts); the "you" tag |
| Settlements | confirm, dispute, pending / disputed chips, receiver card and "payments waiting" banner, outcome hint, receiver payment details block | "I paid / I received" saves a confirmed payment at once; cancel stays (a "cancelled" mark only) |
| Reminders | server Remind button and its rate-limit texts | reminder tones by WhatsApp (SA9) |
| Notifications | notification center, activity feed, settings, push | nothing |

**SA12 (receipt scan, local mode):** the expenses FAB menu gets a third row "Scan receipt" and the itemized editor a "Scan receipt" button (hidden when Firebase is not ready or after repeated permission errors). One-time consent screen (full screen, from the first scan or from the profile switch "Receipt scanning"), camera/gallery sheet, reading dialog, failure sheet (own message per failure + "Type manually"), and the result opens the add form as an **unsaved itemized bill** (nobody assigned; notices for unreadable amounts; match / mismatch banner against the printed total from the editor's own preview). No new route.
