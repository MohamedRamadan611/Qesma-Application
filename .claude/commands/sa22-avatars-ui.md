---
description: "SA22 — Avatars UI: 20 illustrations, avatar widget, picker, create group, members, onboarding and profile"
---

Read AGENTS.md, mobile/AGENTS.md, `.claude/mobile/SCREEN_MAP.md`, docs/STANDALONE_SPEC.md sections 15 and 21, `mobile/assets_src/avatars/`, `core/widgets/member_avatar.dart` and its callers (Grep `MemberAvatar(`), `features/groups/` (member_sheets, member_names_input, create_group_controller, members_tab, groups_repository), `features/auth/presentation/local_name_screen.dart`, `features/profile/presentation/edit_profile_screen.dart`, `test/guards/`. Prerequisite: SA21 merged. Skills (max 4): ui-ux-pro-max, accessibility-review, ux-copy, design-system.

Step 0 (plan, wait for approval): draw `person_07`..`person_20` in the style of the 6 approved sources (original work; mix of ages, genders, skin tones, more hijab styles, some children) and show a sheet at 40 px, light and dark, for owner approval; render 256 px transparent-corner PNGs into `assets/avatars/` (no new dependency); picker UX and labels.
Implement: `MemberAvatar` takes `avatarKey` (fallback initial), all callers, one picker sheet, create group (name + avatar per member, owner uses the profile), add/edit member, local name screen, edit profile; SCREEN_MAP rows for members; guard key `avatars`.
Tests: widget tests ar/en at text scale 2.0; unknown key shows the initial; every key has an asset; goldens.
Done when analyze and tests pass. Then Stop protocol; do NOT start SA23.
