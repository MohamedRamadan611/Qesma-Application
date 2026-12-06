---
description: "SA21 — Avatars in the standalone backend: drift schema 13, local services and router, backup"
---

Read AGENTS.md, mobile/AGENTS.md, docs/STANDALONE_SPEC.md sections 6 and 21, A201, A202 (Grep), `lib/local/db/` (schema.drift, local_database.dart migrations, members_dao, profile dao), `lib/local/service/` (member_service, profile_service, group_service, views), `lib/local/backend/router.dart`, `lib/local/backup/`, `test/local/`. Prerequisite: BSA4 merged. Skills (max 4): think-before-coding, data-modeling-discipline, migration-safety, testing-with-discernment.

Step 0 (plan, wait for approval).
Tests first: migration 12 -> 13; set/clear/validate on member and profile; linked member derives the profile key and rejects PATCH; conformance with the Java behaviour; export/import round trip; an old backup still imports.
Implement: schema 13 (`members.avatar_key`, `local_profile.avatar_key`, CHECKs), `drift_schemas/local/drift_schema_v13.json`, DAOs, services, views, router, backup exporter/validator. No UI.
Done when analyze and tests pass. Then Stop protocol; do NOT start SA22.
