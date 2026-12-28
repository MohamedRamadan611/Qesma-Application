# Mobile client handoff (Dart / dio)

The contract is **`docs/openapi.json`** (OpenAPI 3.0.1). It is produced by the backend itself (test `OpenApiExportIT`), so it cannot drift from the code: CI fails if the committed file differs from what the app generates. No Flutter or Dart code is generated or committed by the backend.

## 1. Generate the client

Verified with `openapitools/openapi-generator-cli:v7.8.0` (the generation itself ran without errors; `build_runner` was **not** run because there is no Flutter project yet).

```bash
# from the repository root
docker run --rm -v "${PWD}:/local" openapitools/openapi-generator-cli:v7.8.0 generate \
  -i /local/docs/openapi.json \
  -g dart-dio \
  -o /local/mobile/packages/qesma_api \
  --additional-properties=pubName=qesma_api,pubVersion=1.0.0,serializationLibrary=built_value

cd mobile/packages/qesma_api
dart pub get
dart run build_runner build     # built_value serializers
```

Check the file first (this is also a CI job):

```bash
docker run --rm -v "${PWD}:/local" openapitools/openapi-generator-cli:v7.8.0 validate -i /local/docs/openapi.json
```

`mobile/tool/generate_api.sh` runs all of the above (and refreshes `mobile/openapi.sha256`). The generated paths already include `/api/v1`, so the app's `API_BASE_URL` is the server origin only.

The generator names the HTTP-GET helper `callGet` (a Dart reserved word); that warning is harmless.

## 2. Regenerate after a backend change

```bash
cd backend
./mvnw -o verify -Dit.test=OpenApiExportIT -Dtest=NoSuchTest -Dsurefire.failIfNoSpecifiedTests=false -Dopenapi.write=true
```
Commit the updated `docs/openapi.json`, then re-run the client generation above.

## 2b. Operation names

Every operation has an explicit, stable `operationId` (the Dart method name): `signInWithGoogle`, `refreshSession`, `signOut`, `getMe`, `updateMe`, `listGroups`, `createGroup`, `getGroup`, `updateGroup`, `deleteGroup`, `addMember`, `renameMember`, `deleteMember`, `listExpenses`, `createExpense`, `previewExpense`, `getExpense`, `updateExpense`, `deleteExpense`, `listExpenseRevisions`, `getBalances`, `listSettlements`, `createSettlement`, `confirmSettlement`, `disputeSettlement`, `cancelSettlement` (B13: `deleteSettlement` was removed, regenerate the client; FL13 replaces the delete-payment UI with cancel) They live in one table (`OpenApiConfig.OPERATION_IDS`); a new endpoint without an entry fails the OpenAPI export, and `ApiContractCoverageIT` checks they are unique and well formed. Renaming one is a breaking change for the generated client.

B10/B11 added nine operations (the contract has 40): `createInvite`, `listInvites`, `revokeInvite`, `getInvitePreview`, `joinGroup`, `listJoinRequests`, `approveJoinRequest`, `rejectJoinRequest`, `unlinkMember`. The generated client in `mobile/packages/qesma_api` was regenerated for them in FL10 (`mobile/openapi.sha256` matches).

## 3. Rules a client must follow

| Topic | Rule |
|:--|:--|
| Base URL | `https://<your domain>/api/v1` (the document uses relative paths). |
| Auth | `POST /auth/google` with the Google ID token → `accessToken` (15 min), `refreshToken` (30 days). Send `Authorization: Bearer <accessToken>`. |
| Refresh | `POST /auth/refresh` returns a NEW refresh token every time; store it and drop the old one. Using an old refresh token again ends the whole session (reuse detection): never retry a refresh with a token you already used. |
| Money | Every field ending in `Minor` is an **integer in piasters** (1 EGP = 100), `int64` in the schema (maximum 10^12, which is also safe in JavaScript numbers). Never use `double`. Percentages are integer basis points (`bps`, 1200 = 12.00%). |
| Calculations | The backend is authoritative. Do not compute splits or balances on the device: call `POST /groups/{gid}/expenses/preview` while the user edits (no key needed, nothing saved) and `GET /groups/{gid}/balances`. |
| Creating things | `POST` expenses and settlements need `Idempotency-Key` (a UUID you generate once per user action). If the request times out or fails to reach you, retry with **the same key and the same body**: the first answer is returned (`Idempotency-Replayed: true`) and nothing is duplicated. A different body with the same key is `422 IDEMPOTENCY_KEY_REUSED`. Keys last 24 hours. A replay returns the answer as it was at creation: re-read the expense afterwards. |
| Editing | `PUT`/`PATCH`/`DELETE` of expenses and `PATCH` of groups need `If-Match: "<version>"` taken from the `ETag` of your last read. `409 VERSION_CONFLICT` means someone changed it: re-read, merge, retry. `428` means the header was missing. Send the explicit participant list when editing (members who joined later are never added silently). |
| Errors | `application/problem+json` with a stable `code` (see the `Problem` schema for the full list) and a `requestId`: show your own localized text per `code`, never the English `title`. Quote `requestId` in bug reports. |
| Not found | Another user's data answers `404 NOT_FOUND`, identical to a missing id. There is no 403. |
| Paging | List endpoints take `page` (0-based) and `size` (max 100) and return `{items, page, size, totalElements, totalPages}`. |
| Rate limit | Auth endpoints answer `429 RATE_LIMITED` after 10 requests/minute per IP. |

## 4. Development data and login without Google

Run the backend with the profiles `local,fake-auth,seed` (see `backend/README.md`). It creates the Dahab trip from `docs/STITCH_PROMPTS.md` (5 members, 3 expenses, the documented balances). Sign in by sending this fake ID token to `POST /auth/google`:

```
fake:dahab:mohamed@example.com:محمد
```

`fake-auth` is refused together with the `prod` profile.

## B11 (invitations) contract changes
New operations (regenerate the client): `createInvite`, `listInvites`, `revokeInvite` (group-scoped, Owner/Admin), `getInvitePreview` (`GET /invites/{code}`), `joinGroup` (`POST /invites/{code}/join`: **201 JOINED or 202 PENDING_APPROVAL**, so the generated method must accept both), `listJoinRequests`, `approveJoinRequest`, `rejectJoinRequest`, `unlinkMember`. New error codes: `INVITE_EXPIRED` (410), `INVITE_REVOKED` (410), `ALREADY_MEMBER` (409), `MEMBER_ALREADY_CLAIMED` (409); `403 FORBIDDEN` also appears on the group-scoped invite operations. The invite code has no separate link token: the link is `https://<host>/join/<code>`.

## B12 (member lifecycle) contract changes
B17 adds `deleteMe` (`DELETE /me {confirm, password?}`, 204; `409 OWNER_MUST_TRANSFER` with `Problem.groups`) and a `VersionConflictProblem` schema (the 409 of a stale `If-Match` on `updateExpense`, `deleteExpense`, `updateGroup` carries `currentVersion` and `current`); regenerate the client with `mobile/tool/generate_api.sh`.

The contract now has 42 operations. New operations (regenerate the client with `mobile/tool/generate_api.sh`): `leaveGroup` (`POST /groups/{gid}/leave`, 204) and `transferOwnership` (`POST /groups/{gid}/transfer-ownership {toMemberId}`, 204). Changed: `renameMember` (`PATCH /groups/{gid}/members/{mid}`, the operation id is kept for compatibility) now takes `{displayName?, role?, status?}` (at least one; `UpdateMemberRequest.displayName` is no longer required, so the generated model changes). New error codes: `MEMBER_INACTIVE` (422: a member who left used in a new expense, preview or settlement) and `OWNER_MUST_TRANSFER` (409). `MemberDto.status` is `ACTIVE` or `LEFT`; members who left are still listed in `GroupDto.members` and in balances. Clients must not offer them as payers, participants, assignees or settlement parties.

## FL12 (regeneration)
The client was regenerated in FL12 from the committed contract (44 operations). It already holds the B13 settlement changes (`confirmSettlement`, `disputeSettlement`, `cancelSettlement`; `deleteSettlement` is gone; `SettlementView` and `TransferView` have new required fields). FL12 only keeps the app compiling: the balances repository calls `cancelSettlement` where it called `deleteSettlement`, and the FL7 fixtures carry the new fields. FL13 (done) regenerated it again for B14 (46 operations: `getPaymentHandles`, `updatePaymentHandles`, and `TransferView.receiverHandles`) and built the two-sided settlement UI.

## BSA2 (itemized bill v2) contract changes
No new operations. `createExpense`, `updateExpense` and `previewExpense` accept, for ITEMIZED bills only (STANDALONE_SPEC 18, A171–A177; regenerated with `mobile/tool/generate_api.sh`):
- `ItemInput`: `amountMinor` (legacy, quantity 1) **or** `unitAmountMinor` with an optional `quantity` 1..999, never both. `ItemInput.amountMinor` is therefore **no longer required** in the generated model.
- `discount` (new `DiscountInput`): `{bps}` (1..9,999) **or** `{amountMinor}` (≥ 1, less than the subtotal).
- `ServiceInput`/`TaxInput`: `{bps}` **or** `{amountMinor}`; `tax.base` still chooses the base (amount form: the allocation weights only). `bps` is no longer required.
- Breaking a rule (both forms, neither, a quantity out of range, a discount ≥ the subtotal) is 422 `VALIDATION_ERROR`.

Responses:
- `ItemView` gains `quantity` and `unitAmountMinor` (always present; `amountMinor` = quantity × unit).
- `Charges.discount` (new `DiscountCharge {bps?, amountMinor}`) is null without a discount. `ServiceCharge.bps`, `TaxCharge.bps` and `DiscountCharge.bps` are **nullable**: null means the charge was given as an amount.
- `ShareView.discountMinor` and `ExpensePreview.discountMinor` (0 for ITEMIZED without a discount, null for EQUAL/EXACT). `subtotalMinor` is still the item sum before the discount; owed = items − discount + service + tax + adjustment.
- Revisions written before BSA2 read back with quantity 1, unit = amount and no discount.

The app compiles against the regenerated client with no UI change: the bill card hides the rate tag when `bps` is null, the edit prefill leaves the percent field empty for an amount-form charge, and the local backend fills `quantity = 1`, `unitAmountMinor = amountMinor` and `discountMinor = 0`. The editor (SA16) and the local engine/backend (SA15) add the new inputs.

## BSA3 (fair-share SHARES split and trip budget) contract changes
No new operations (STANDALONE_SPEC 19, 20.1; A185–A197; regenerated with `mobile/tool/generate_api.sh`).

Requests:
- `createExpense`, `updateExpense`, `previewExpense`: `splitType` may be `SHARES`, with `shareParticipants[]` (new `ShareParticipantInput {memberId, shareUnits, presentFrom?, presentTo?}`, units 1..100) and an optional `periodFrom`/`periodTo` (both or neither, inclusive, at most 366 days, independent of `expenseDate`). Presence needs a period and must lie inside it; each bound defaults to the period bound. `participantMemberIds`, `shares` and itemized fields are rejected on SHARES, and the SHARES fields on any other type (422 `VALIDATION_ERROR`, the message names the field, e.g. `shareParticipants[1].shareUnits`).
- `updateGroup` (`UpdateGroupRequest`): `budgetMinor` (1..10^12), `tripStartDate`, `tripEndDate`, each optional; absent/null = no change; `clearBudget` / `clearTripStartDate` / `clearTripEndDate` = true clears; a value with its clear flag is 422; end ≥ start on the resulting state.
- `updateMember` (`UpdateMemberRequest`): `defaultShareUnits` (1..100) and `clearDefaultShareUnits`; same permission as a rename. It only prefills the SHARES editor: no stored expense changes.

Responses (all new fields nullable):
- `ShareView.shareUnits`, `presentFrom`, `presentTo` (SHARES only; presence is normalized: both bounds with a period, null without). `ExpenseView.periodFrom/periodTo` and `ExpensePreview.periodFrom/periodTo`.
- `MemberDto.defaultShareUnits`; `GroupDto.budgetMinor`, `tripStartDate`, `tripEndDate`. The budget **figures** (spent, per day, cost per head) are computed by the app, never sent by the server (A191).
- Revisions written before BSA3 read back with the new fields null.

The app compiles against the regenerated client with no UI change: `SplitType` gains `shares` (label only, not offered by the form), and the Edit button of a SHARES expense is disabled until the editor exists (SA19) rather than reopening it as EQUAL. The Dart engine and local backend runners skip V21–V28 (`SA18: SHARES parity`) until SA18 ports them.

## BSA5 (item split by slices) contract changes
No new operations (STANDALONE_SPEC 23; A212–A217; regenerated with `mobile/tool/generate_api.sh`).
- `ItemInput`: optional `slicesPerUnit` (2..16) with `assigneeSlices[]` (new `AssigneeSlicesInput {memberId, slices}`, whole slices ≥ 1), both or neither. `assigneeMemberIds` stays required and names the same members. The slices must add up to `slicesPerUnit × quantity` (a legacy `amountMinor` line is quantity 1). Breaking a rule is 422 `VALIDATION_ERROR`.
- `ItemView`: `slicesPerUnit` and `assigneeSlices[]` (new `AssigneeSlicesView`, in member sort order), both null when the item is split equally and on revisions written before BSA5.

The app compiles against the regenerated client with no UI change. The local backend serves both fields since SA24 (drift schema 15); no screen sends them yet. Until SA25 the bill editor rebuilds its items without slices, so saving an edit of a sliced bill (from the server or a restored backup) turns it into an equal split.
