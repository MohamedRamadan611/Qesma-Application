---
description: "BSA5 — Java contract for splitting an item by slices: slicesPerUnit and assigneeSlices; migration, OpenAPI, shared fixtures V29–V33, Dart engine parity, regenerated client"
---

Read AGENTS.md, backend/AGENTS.md, docs/STANDALONE_SPEC.md section 23 (rules and vectors V29–V33) and 18.2, Decision Log entries A212–A215 in docs/PROJECT_SPEC.md (and A13, A166, A172, A175, A196; use Grep, read only those rows), `fixtures/README.md`, `fixtures/engine/V11*.json` and `V16*.json`, the latest Flyway migration in `backend/src/main/resources/db/migration/` (V24 at the time of writing) and the item tables in V6 and V21, `ItemizedCalculator`, `Lrm`, `FixtureTest`, `EnginePropertyTest`, `ExpenseCommand`/`ExpenseView`/`ExpenseValidator`/`ExpenseCalculator`/`ExpenseService` (including `upgradeSnapshot`), `RequestHasher` and `RequestHasherTest`, `ExpenseItem`, `ExpenseItemAssignee`, `OpenApiConfig`, `ItemizedExpensesIT`, `ApiContractCoverageIT`; for the Dart part `mobile/packages/qesma_engine/lib/src/itemized_calculator.dart`, its `test/fixture_test.dart` and `mobile/test/local/backend/engine_vectors_test.dart`. Prerequisite: SA23 merged (Docker running). Skills (max 4): think-before-coding, data-modeling-discipline, migration-safety, api-doc-generator. Engine work follows the Pure Engine rule: no Spring/JPA/IO in `engine`.

Why: people who share a pizza eat different numbers of slices. SA24 and SA25 need the contract first (A175), as with BSA2 and BSA3. No new endpoint and no UI change.

Step 0 (plan, wait for approval): the six-step design, recording in the Decision Log only what A212–A215 leave open:
1. **Engine:** `Item` gains an optional `slicesPerUnit` and a slice count per assignee; only step 1 of 18.2 changes (LRM weights = slices). The engine itself rejects every rule of 23.1 with `VALIDATION_ERROR`, so V32 and V33 assert through it. Keep the existing `Item` constructors working.
2. **Request and response:** `slicesPerUnit` + `assigneeSlices[{memberId, slices}]` on the item input and on `ItemView`; `assigneeMemberIds` stays required and names the same members. An assignee outside the group stays `MEMBER_NOT_IN_GROUP`.
3. **Schema:** one forward-only Flyway migration (next free number): `expense_items.slices_per_unit` NULL CHECK 2..16, `expense_item_assignees.slices` NULL CHECK ≥ 1. Nullable columns, no backfill. State which rules are not CHECKs (A196 precedent).
4. **Revisions:** snapshots carry the fields; older snapshots read back as null and are never rewritten.
5. **Idempotency:** the hash includes the fields only when present, with `assigneeSlices` sorted by member id.
6. **Authorization:** unchanged.

Tests first (money): add V29–V33 to `fixtures/engine/` and describe the new input keys in `fixtures/README.md`; make `FixtureTest` run them. Then: boundaries (size 2 / 16 / 1 / 17, sum one below and one above, quantity 999, legacy `amountMinor` line with slices); property tests (Σ owed == total; the same count for everyone equals the equal split; a sliced item next to discount, tax, delivery and adjustment); a migration test (old rows read back not sliced, balances identical); `ItemizedExpensesIT` create / preview / edit (sliced → equal and back) / revision / replay; the `VALIDATION_ERROR` matrix; hash unchanged for unsliced requests and equal for a different `assigneeSlices` order; OpenAPI coverage.

Implement the Java side, then in the **same** change:
- **Dart engine:** port the same rule to `qesma_engine`. Its `fixture_test.dart` loads every file in `fixtures/engine`, so it must pass V1–V33 here (parity rule in `fixtures/README.md`).
- **Local backend test:** `engine_vectors_test.dart` also loads every vector, but the local backend learns slices only in SA24. Skip exactly V29–V33 there, with the reason "SA24", and change nothing else in `mobile/lib/local/`.
- **Client:** regenerate `docs/openapi.json` and the Dart client (`mobile/tool/generate_api.sh`), update `mobile/openapi.sha256`, and keep the app compiling with the optional fields.

Constraints: integer money only; no float/double; never store computed shares; do not widen scope silently. Done when `./mvnw clean verify` passes (or the Windows-lock fallback from CLAUDE.md, stated), `dart test` in `qesma_engine` passes, and `flutter analyze` plus `flutter test` are green apart from the five named skips. Then Stop protocol, name the skips in the summary; do NOT start SA24.
