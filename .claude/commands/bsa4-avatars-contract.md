---
description: "BSA4 — Java contract for member avatars: avatarKey on members and users; migration V24, OpenAPI, regenerated Dart client"
---

Read AGENTS.md, backend/AGENTS.md, docs/STANDALONE_SPEC.md section 21, Decision Log A201, A202 (Grep), `MemberController`, `MemberService`, `Member`, `GroupDtos`, the `/me` controller, DTOs and user entity, the latest migration (V23), the idempotency hash of member create, `ApiContractCoverageIT`. Prerequisite: Docker running. Skills (max 4): think-before-coding, data-modeling-discipline, migration-safety, api-doc-generator.

Step 0 (plan, wait for approval): six-step design. Settle the idempotency hash (include `avatarKey` only when present, as A166).
Tests first: migration (existing rows unchanged); create/update/clear member avatar; both fields -> 422; bad format -> 422; linked member PATCH -> 422 and its view shows the user's key; PATCH /me set and clear; replay; authorization unchanged; OpenAPI coverage.
Implement: `V24__avatars.sql` (nullable `avatar_key` with format CHECK on members and users), entities, DTOs, services, account deletion clears the key, regenerate `docs/openapi.json` and the client (`mobile/tool/generate_api.sh`), update `mobile/openapi.sha256`, keep the app compiling (no UI).
Done when `./mvnw clean verify` (or the CLAUDE.md fallback), `flutter analyze` and `flutter test` are green. Then Stop protocol; do NOT start SA21.
