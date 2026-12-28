---
description: "SA23 — Local 'not settled' reminders: planner, drift schema 14, notification adapter, settings, permission card, Android setup"
---

Read AGENTS.md, mobile/AGENTS.md, docs/STANDALONE_SPEC.md sections 15 and 22, ADR-013 (must be Accepted), A203-A206 (Grep), `lib/local/service/` (archive_service as the model, group_service `isSettled`, ledger), `lib/local/db/`, `lib/local/backup/`, `core/features_for_mode.dart`, `core/router/app_router.dart`, `main.dart`, the group home tabs, `android/`, `tool/check_release_artifact.sh`, `docs/legal/privacy.md`, `test/guards/`. Prerequisite: SA22 merged. Skills (max 4): think-before-coding, test-driven-development, migration-safety, ux-copy.

Step 0 (plan, wait for approval): read the pinned package's own docs/sources for its API; planner, service, adapter interface, resync triggers, tap routing, permission card, copy.
Tests first: the planner cases of 22.9; migration 13 -> 14; service selection through the local DB; resync with a fake adapter; backup mute round trip; settings and permission card widgets ar/en at 2.0; mode guard (hidden in server mode).
Implement: exact pins, schema 14, pure planner, `reminder_service.dart`, adapter, `ModeFeatures.settleReminders`, UI, Android changes of ADR-013, release-check permission list, manifest comment, privacy text, guard key.
Owner device checks (NOT VERIFIED until done): permission flow, delivery, reboot, tap routing, silence after settling, release build on Android 13+.
Done when analyze, tests and a release build pass. Then Stop protocol; do NOT start SA13.
