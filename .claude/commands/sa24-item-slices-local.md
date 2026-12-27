---
description: "SA24 — Item split by slices in the standalone backend: drift schema 15, local validator/calculator/preview, revisions, request hash, backup"
---

Read AGENTS.md, mobile/AGENTS.md, docs/STANDALONE_SPEC.md sections 3, 5, 6 and 23, Decision Log entries A212–A215 (and A162, A166, A196 for backup, hash and schema precedent; use Grep, read only those rows), the BSA5 migration and its changes in `ExpenseValidator` and `RequestHasher` (the reference for messages and rules), `lib/local/db/` (`schema.drift`, `local_database.dart` at schema 14, steps, `drift_schemas/`, `daos/expenses_dao.dart`), `lib/local/service/` (`commands.dart`, `expense_validator.dart`, `expense_calculator.dart`, `expense_service.dart`, `views.dart` including `upgradeExpenseJsonText`), `lib/local/backup/` (`backup_format.dart`, `backup_exporter.dart`, `backup_importer.dart`, `backup_validator.dart`), `test/local/`. Prerequisite: BSA5 merged (the Dart engine already passes V29–V33). Skills (max 4): think-before-coding, data-modeling-discipline, migration-safety, testing-with-discernment. Local-backend rules apply: no UI skills, no UI change.

Why: the standalone app has no server, so the local backend must serve the BSA5 contract from SQLite before the SA25 picker can use it.

Step 0 (plan, wait for approval): the six-step design with:
1. **Drift schema 15**, `from14To15`: `expense_items.slices_per_unit` and `expense_item_assignees.slices`, nullable, with the BSA5 CHECKs; no table rebuild unless SQLite needs one; snapshot `drift_schema_v15.json`.
2. **Input, validator and calculator:** same rules and outcomes as Java; create, update and preview use the same code path.
3. **Views and revisions:** both fields null when not sliced; `assigneeSlices` in member `sortOrder`; old revisions and stored replays read back unchanged.
4. **Request hash:** the Java rule (only when present, sorted by member id).
5. **Backup:** `schemaVersion` 15, `backupFormatVersion` unchanged; the fields are optional on import. The importer rejects a file whose slices break 23.1: a size without counts, counts without a size, or a wrong sum (`BackupError.invalid`).

Tests first (money): remove the V29–V33 skips from `engine_vectors_test.dart` and make them pass over the local HTTP contract; the `VALIDATION_ERROR` matrix matches Java; round trip create / preview / edit (sliced → equal and back) / revision / replay; hash unchanged for an unsliced request; migration 14 → 15 on a seeded database (rows unchanged, nets identical); backup export/import with a sliced item, import of a schema 14 file, and rejection of each broken shape; deleting a member who has slices still answers 409.

Constraints: integer money only; no `double`/`num` in `lib/local/`; no computed share stored; no new dependency; Java is not touched. Done when `flutter test test/local` passes, then the full `flutter test` once and `flutter analyze`. Then Stop protocol; do NOT start SA25.
