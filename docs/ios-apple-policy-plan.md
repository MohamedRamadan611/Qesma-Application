# Apple policy plan (iOS standalone app)

Status: 2026-12-21, owner decision A211 (Egypt only, 18+). Full release steps: `docs/ios-release.md`. Tick each box when done.
Re-read Apple's App Review Guidelines on the day you submit: they change.

## Step 1 — Repository (done 2026-12-21)
- [x] `docs/legal/privacy.md`: new "Update check" section (Firebase Remote Config at launch), Arabic and English, dated 21 December 2026.
- [x] `docs/ios-release.md`: age rating 18+, availability Egypt only, review notes mention the update check, privacy-page warning.
- [x] Decision Log A211 in `docs/PROJECT_SPEC.md`.
- [x] `test/guards/ios_release_guard_test.dart` passes on Windows checkouts (CRLF).
- [ ] Run the **iOS build** workflow to prove the project compiles: open a pull request from `release/flutter-standalone-iOS` to `main` (the Run workflow button appears only once `ios.yml` is on `main`).

## Step 2 — Public pages (owner, needed by Apple and by Google Play today)
- [x] Republish the Google Sites privacy page from `docs/legal/privacy.md` (live: 21 December 2026 version).
- [ ] Google Play Console → App content → **Data safety**: add what Firebase's Play guidance lists for Remote Config and App Check (firebase.google.com/docs/android/play-data-disclosure), so the form matches the policy.
- [ ] Create a **support page** on the same Google Sites from `docs/legal/support.md`.

## Step 3 — Apple Developer account (owner, can run in parallel with step 2)
- [ ] Enroll in the Apple Developer Program ($99/year). Individual: your legal name shows as the seller. Organization: needs a D-U-N-S number.
- [ ] Accept the Program License Agreement. A free app needs no tax or banking forms.
- [ ] Identifiers → App ID `app.qassemha.app` with **App Attest** only.

## Step 4 — Firebase (owner; without it the scan stays hidden, which Apple accepts)
- [ ] Add the iOS app (`app.qassemha.app`) to the Firebase project; put `GoogleService-Info.plist` in `mobile/ios/Runner/` and commit it.
- [ ] App Check → iOS app → register App Attest (+ DeviceCheck fallback).
- [ ] `firebase deploy --only remoteconfig` so iPhones get an empty `update_url` (never the Play link).

## Step 5 — App Store Connect forms (owner)
| Form | Answer |
|---|---|
| App Privacy | Photos or Videos: App Functionality, not linked, no tracking. Add what Firebase's guide lists for App Check and Remote Config (firebase.google.com/docs/ios/app-store-data-collection). Tracking: No. |
| Age rating | Answer honestly, then override to **18+**. |
| Availability | **Egypt only**. Price: Free. |
| Encryption | Already answered in `Info.plist` (exempt). |
| Content rights | No third-party content. |
| URLs | Privacy policy and support page from step 2. |
| Review notes | `docs/ios-release.md` section 7; sign-in required: No. |
| Metadata | iPhone 6.9" screenshots only, Arabic first; no Android bar, no "Google Play" text; description matches the app; check the name is free. |

## Step 6 — Build, test, submit (owner, on a Mac)
- [ ] Xcode 26 or later; sign; run the device checklist (`docs/ios-release.md` section 6) on a real iPhone.
- [ ] Upload to TestFlight, test, then submit for review.
- [ ] After approval: set the iOS `update_url` to `https://apps.apple.com/app/id<id>` in Remote Config.

## Not in this plan (needs a new decision)
- Other countries, a lower age rating, iPad, server mode with sign-in (Sign in with Apple + account deletion).
