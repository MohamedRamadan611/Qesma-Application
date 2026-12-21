# Mobile release guide (iOS): TestFlight and the App Store

Status: iOS preparation (owner request, 2026-12-13; Decision Log A210). Companion to `docs/mobile-release.md` (Android).
**Scope:** the iOS build ships the **standalone app** (`QESMA_MODE=local`): no account, no sign-in, no server. Server mode on iOS is
not prepared (see "Not prepared" at the end).

Everything Apple-side needs a **Mac with Xcode** and an **Apple Developer Program** membership. The repository part (the `mobile/ios`
project, Info.plist, privacy manifest, App Attest entitlement, iOS code paths, icon) is done and committed; it was generated and tested
on Linux, so **the first build on a Mac is the first real iOS compile** (step 3 below lists what to check).

## 0. What is already in the repository
| Item | Where | Notes |
|---|---|---|
| Xcode project | `mobile/ios/` (made by `flutter create --platforms=ios`) | Bundle id `app.qassemha.app` (`ios/Flutter/Qesma.xcconfig`), iPhone only, iOS 15.0+ |
| App name under the icon | `Info.plist` `CFBundleDisplayName` + `ar.lproj`/`en.lproj/InfoPlist.strings` | قسّمها on Arabic phones, Qassemha otherwise |
| Permission texts (Arabic + English) | `Info.plist` + `InfoPlist.strings` | Camera and photo library (receipt scan only) |
| Export compliance | `Info.plist` `ITSAppUsesNonExemptEncryption = false` | The app uses only HTTPS (exempt); no question on every upload |
| Privacy manifest | `mobile/ios/Runner/PrivacyInfo.xcprivacy` | No tracking; photos sent for App Functionality; required-reason APIs |
| App Attest entitlement | `mobile/ios/Runner/Runner.entitlements` (production) | Used by Firebase App Check on real devices |
| Firebase config, optional | `mobile/ios/Runner/GoogleService-Info.plist` (you add it) | Without it the app runs and receipt scanning hides itself, like Android |
| App icon 1024 px + all sizes | `Runner/Assets.xcassets/AppIcon.appiconset` | Rendered from the Android vector, opaque (Apple rejects alpha) |
| iOS code paths | `firebase_bootstrap.dart`, `local_reminder_scheduler.dart` | App Attest provider; notification permission asked only from the reminder switch |
| Force update | `remoteconfig.template.json` condition `ios` | iOS `update_url` empty (never blocks) until the App Store id exists |

## 1. Accounts and one-time setup (owner)
1. **Apple Developer Program**: enrol at developer.apple.com/programs (individual or organisation; an organisation needs a D-U-N-S number and
   shows the company as seller). The fee is **US$99 a year** at the time of writing: check the current price before paying. Enrolment can take 1–2 days.
2. **Bundle identifier**: Certificates, Identifiers & Profiles → Identifiers → **+** → App IDs → App → Explicit `app.qassemha.app`.
   Tick the capability **App Attest**. Nothing else (no push, no Sign in with Apple, no Associated Domains in local mode).
3. **App Store Connect** → Apps → **+** New App: platform iOS, name **Qassemha** (or "قسّمها - Qassemha"; the name must be unique on the store),
   primary language **Arabic**, bundle id `app.qassemha.app`, SKU e.g. `qassemha-ios`, full access.
4. **Firebase** (receipt scanning and force update): Firebase console → the same project as Android → Add app → **iOS**, bundle id `app.qassemha.app`,
   App Store id (add later). Download **`GoogleService-Info.plist`** into `mobile/ios/Runner/` (not a secret, like `google-services.json`; commit it).
   The build copies it into the app when present (Run Script phase "Copy Firebase config"); no Xcode click is needed.
5. **App Check for iOS**: Firebase console → App Check → Apps → the iOS app → register **App Attest** (and **DeviceCheck** as fallback; it needs a
   DeviceCheck private key from Apple Developer → Keys). Keep enforcement on for Firebase AI Logic as for Android.
   For a simulator or a debug run, the app prints an App Check debug token in the Xcode console: register it in Firebase → App Check → Manage debug tokens.
6. **Remote Config**: once the app has an App Store id, set the `ios` conditional value of `update_url` to `https://apps.apple.com/app/id<App Store id>`
   and publish (`firebase deploy --only remoteconfig`). Raise the `ios` value of `min_build_number` only after that build is live on the App Store.

## 2. Mac prerequisites
- macOS with the **Xcode version Apple currently requires for uploads** (Apple raises the minimum SDK every spring: check
  developer.apple.com/news/upcoming-requirements). Open Xcode once, accept the licence, install the iOS platform.
- Flutter **3.47.9** (pinned, ADR-006), then `flutter doctor` must tick Xcode. **No CocoaPods**: every iOS plugin in the app is a Swift package
  (Flutter's Swift Package Manager integration, `ios/Flutter/ephemeral/Packages`). If a future plugin has no `Package.swift`, Flutter falls
  back to CocoaPods and creates a `Podfile`: then install CocoaPods and commit `Podfile` and `Podfile.lock`.
- Xcode → Settings → Accounts: sign in with the Apple ID of the developer account.

## 2b. Testing for free first (no paid membership)
A free Apple ID gives a **Personal Team** in Xcode: you can install the app on **your own iPhone by cable** and run it in the **iOS
Simulator**. You **cannot** use TestFlight, send the app to other people, or publish without the paid membership. Limits: the install
stops opening after **7 days** (connect the phone and run again), at most 3 such apps on the phone, and no App Attest.

1. Mac with Xcode and Flutter (section 2). Xcode → Settings → Accounts → **+** → Apple ID (any free Apple ID).
2. Copy `mobile/ios/Flutter/Local.xcconfig.example` to `mobile/ios/Flutter/Local.xcconfig` (git-ignored) and put your Personal Team
   id in `DEVELOPMENT_TEAM`. It also switches the bundle id to `app.qassemha.app.dev` and drops the App Attest entitlement, which a
   personal team cannot sign. (Do not register `app.qassemha.app` under the personal team: a bundle id belongs to one team only, and the
   paid account needs it later.)
3. **Simulator** (nothing to sign): `open -a Simulator`, then in `mobile/`: `flutter run --dart-define=QESMA_MODE=local`.
4. **Your iPhone**: connect it by cable, unlock it, tap *Trust*. Turn on **Developer Mode** (Settings → Privacy & Security → Developer Mode,
   restart). Then `flutter run --release --dart-define=QESMA_MODE=local -d <iphone>`. Use `--release`: a debug build only opens while the
   cable session runs. The first time, the phone refuses to open the app: Settings → General → VPN & Device Management → your Apple ID → **Trust**.
5. What works: everything in local mode (groups, expenses, balances, backup, share, reminders). **Receipt scanning is hidden** in this build,
   because `GoogleService-Info.plist` is registered for `app.qassemha.app` only. To try the scan too, add a second iOS app in Firebase with
   bundle id `app.qassemha.app.dev`, use its plist, and build with `--dart-define=QESMA_APPCHECK_DEBUG_TOKEN=<uuid>` registered as an App
   Check debug token (revoke it afterwards).
6. When you join the paid program: delete `Local.xcconfig`, then follow section 3. Nothing in the committed project changes.

No Mac: you need one for both paths (Xcode runs only on macOS). Options are borrowing a Mac or renting a cloud Mac by the hour.
The CI job (`.github/workflows/ios.yml`) only proves that the project compiles; it cannot put the app on a phone.

## 3. First build on the Mac (do once, then commit what changes)
```bash
cd mobile
flutter pub get --enforce-lockfile        # exact pins (ADR-006): never let pub upgrade transitive packages here
flutter build ios --config-only --dart-define=QESMA_MODE=local   # writes Generated.xcconfig and the plugin package
open ios/Runner.xcworkspace               # the .xcworkspace, not the .xcodeproj
```
In Xcode → Runner target → **Signing & Capabilities**: tick *Automatically manage signing*, choose your **Team**. Xcode fills
`DEVELOPMENT_TEAM` in `project.pbxproj`: commit that line (a team id is not a secret). Check that **App Attest** shows under capabilities.
The bundle id and entitlements come from `ios/Flutter/Qesma.xcconfig` (`QESMA_BUNDLE_ID`, `QESMA_ENTITLEMENTS`); edit them there, not in
the Xcode fields. Make sure no `ios/Flutter/Local.xcconfig` is left over from free testing (section 2b).

Run on a real iPhone (`flutter run --dart-define=QESMA_MODE=local -d <iphone>`) and go through the device checklist (section 6) before uploading.
The minimum iOS version is 15.0 (`IPHONEOS_DEPLOYMENT_TARGET` in `project.pbxproj`, Flutter's default; Firebase needs 15+). Raise it only
if a plugin requires it, and write why in this file. Xcode resolves the Swift packages (Firebase included) on the first build: it needs network
and takes a few minutes.

## 4. Build and upload to TestFlight
Bump the version in `mobile/pubspec.yaml` first: the build number (after `+`) must be higher than any build already uploaded **for iOS**
(Android and iOS numbers are independent, but keeping them equal is simplest).
```bash
cd mobile
flutter build ipa --release \
  --dart-define=QESMA_MODE=local \
  --dart-define=APP_VERSION=<x.y.z+n>          # same as pubspec.yaml
```
The output is `build/ios/ipa/*.ipa`. Upload it with **Transporter** (free Mac app) or `xcrun altool`, or open
`build/ios/archive/Runner.xcarchive` in Xcode → Organizer → **Distribute App → App Store Connect → Upload**.
Never pass `QESMA_APPCHECK_DEBUG_TOKEN` to a TestFlight or App Store build (it is the Android side-loading escape hatch only).

After about 10–30 minutes the build appears in App Store Connect → **TestFlight** (status "Processing", then "Ready to Submit" or "Missing Compliance";
the Info.plist key answers compliance automatically).

### TestFlight testers
| Kind | Who | Limit | Review |
|---|---|---|---|
| **Internal** | People added in App Store Connect → Users and Access (any role) | up to 100 | **None**: they can install as soon as the build is processed |
| **External** | Anyone, by email or a **public link** | up to 10,000 | The first build of each version goes through **Beta App Review** (usually under a day) |

1. TestFlight → **Test Information**: beta description, feedback email (Qassemha.App@gmail.com), privacy policy URL, and the review notes (section 7).
2. Internal: TestFlight → Internal Testing → **+** group → add users → add the build.
3. External: External Testing → **+** group → add the build → submit for Beta App Review → after approval, add emails or enable the public link.
4. Testers install the **TestFlight** app from the App Store and open the invite. Builds expire after **90 days**.
5. Testers send screenshots and feedback from TestFlight itself; read them in App Store Connect → TestFlight → Feedback.

## 5. App Store submission checklist
Everything below is in App Store Connect unless noted. Prepare the texts in Arabic (primary) and English.

**App information**
- [ ] Name (≤ 30 chars), subtitle (≤ 30), category **Finance** (secondary: Utilities), content rights (no third-party content).
- [ ] **Age rating** questionnaire: answer honestly ("no" to gambling, no user-generated content shared publicly, no unrestricted web
      access), then set the age rating override to **18+** (A211): the Gemini API terms forbid apps likely to be used by people under 18.
- [ ] **Privacy policy URL** (required): the Google Sites page already linked in the app (`LegalLinks`). Republish it from `docs/legal/privacy.md` first (section 8).
- [ ] **Support URL** (required): a page with a contact (the same site + Qassemha.App@gmail.com is enough).

**App Privacy ("nutrition label")** — must match the app and `PrivacyInfo.xcprivacy`:
- [ ] Data collected: **Photos or Videos** → used for **App Functionality**, **not linked** to the user, **not used for tracking**.
      Reason: the receipt photo goes to Google (Firebase AI Logic); data a third-party SDK receives counts as collected.
- [ ] Check Firebase's own App Store privacy guidance for `firebase_app_check` and `firebase_remote_config`
      (firebase.google.com/docs/ios/app-store-data-collection) and add what it lists (typically device/diagnostic data for App Functionality, not linked).
- [ ] Everything else (names, expenses, payment handles) stays on the phone and is **not** "collected" in Apple's sense.
- [ ] Tracking: **No**. No App Tracking Transparency prompt is needed.

**Version page**
- [ ] **Screenshots**: iPhone **6.9"** (1320 × 2868 or 1290 × 2796 portrait), 1–10 per language. Apple scales them down for smaller iPhones.
      No iPad screenshots are needed because the app is iPhone only. Use real app screens (Arabic first); no Android status bar or frames.
- [ ] Promotional text, description, keywords (≤ 100 chars), what's new.
- [ ] Copyright line, e.g. `2026 Qassemha`.
- [ ] Build: choose the TestFlight build. Price: Free. Availability: **Egypt only** (A211). Never the EEA, UK or Switzerland while the
      scan uses Gemini's free tier (the Gemini terms allow only paid services there); staying out of the EU also means no DSA trader status.
- [ ] **App Review Information**: contact name, phone, email; **sign-in required: No**; the notes in section 7.
- [ ] Release: manual (recommended for the first version) or automatic after approval.

## 6. Device checklist before uploading (real iPhone)
1. Fresh install → onboarding in Arabic, RTL everywhere, the app name under the icon is قسّمها (Arabic phone) / Qassemha (English phone).
2. Create a group, members, an equal / exact / itemized / shares expense, a payment; balances and settle-up are right.
3. **Receipt scan**: consent screen → camera permission prompt shows the Arabic text → photo → items filled. Deny camera → the app explains and
   you can still type. Pick from the photo library works. Without `GoogleService-Info.plist` the scan entry points are hidden.
4. **Reminders**: turn on settle-up reminders → the iOS permission prompt appears **only then** (not at launch). Deny → the switch explains.
   A scheduled reminder arrives and tapping it opens the right group.
5. **Backup**: export → the iOS share sheet opens with the JSON file (Save to Files works). Restore → pick that file in Files → data back.
6. Trip recap image and WhatsApp reminder share through the share sheet.
7. Dark mode, the largest Dynamic Type size, rotate the phone (portrait and landscape are allowed, as on Android), background → foreground keeps state.
8. Airplane mode: everything except the receipt scan works; the scan shows its offline message.
9. Delete the app and reinstall: the data is gone (unless restored from an iCloud device backup), and the app starts cleanly.

## 7. Notes for App Review (paste into "Notes")
> Qassemha records shared group expenses (who paid what and who owes whom) and suggests the fewest transfers to settle up.
> It does not hold, send or process money and has no payments, purchases or ads. Payment handles (InstaPay address, wallet number)
> are text the user types to show friends; the app never opens a payment.
> No account or sign-in is needed: all the user's data stays on the device.
> Optional receipt scanning: after an in-app consent screen that names Google Gemini, a receipt photo is sent to Google's Gemini model
> through Firebase AI Logic to read item names and prices; the user reviews every value. At launch the app asks Firebase Remote Config
> whether an update is required (technical data only, no user data). Nothing else leaves the device.
> To test: open the app → create a group → add two members → add an expense (try "Restaurant bill" and the camera icon to scan a receipt).

## 8. Apple rules that apply to this app, and how it meets them
| Guideline | Rule | Qassemha |
|---|---|---|
| 2.1 App completeness | No crashes, no placeholder content, all features reachable by the reviewer | Device checklist (section 6); review notes explain the scan |
| 2.3 Accurate metadata | Screenshots and text show the real app | Use iPhone screenshots of the current build |
| 2.5.1 Public APIs | No private APIs | Flutter + official plugins only |
| 3.1 Payments | Digital goods must use In-App Purchase | Free, nothing sold. Phase 3 paywall needs IAP on iOS (`PROJECT_PHASES.md`) |
| 4.2 Minimum functionality | More than a website wrapper | Native offline app |
| 4.8 Login services | Third-party login needs an equivalent privacy login option (e.g. Sign in with Apple) | **No login in local mode**: does not apply. Server mode with Google sign-in would need it |
| 5.1.1 Data collection | Privacy policy, purpose strings, ask only when needed | Policy linked in app and store; camera/photos asked at scan time; notifications at the reminder switch |
| 5.1.1(v) Account deletion | Apps with accounts must offer in-app deletion | No accounts in local mode |
| 5.1.2(i) Third-party AI | Tell users and get permission before personal data goes to a third-party AI | Existing consent screen names Google Gemini; can be turned off in Profile |
| 5.1.2 Tracking / ATT | Ask before tracking | No tracking, no IDFA, no ATT prompt |
| Privacy manifest | `PrivacyInfo.xcprivacy` with required-reason APIs | `Runner/PrivacyInfo.xcprivacy`; plugins ship their own |
| Export compliance | Declare encryption | `ITSAppUsesNonExemptEncryption = false` (HTTPS only) |

**Privacy policy:** `docs/legal/privacy.md` has the iOS sentence (iCloud / computer backups may include the app's database) and the update
check (Firebase Remote Config at launch, 2026-12-21), in Arabic and English. **Republish the Google Sites page** from it before submitting: on
2026-12-21 the live page was still the 30 November version (no reminders, no iCloud, no update check). Then check the Play Data safety form too.

## 9. Not prepared (needs its own decision first)
- **Server mode on iOS** (Google sign-in): needs an iOS OAuth client in Google Cloud, `GIDClientID` and the reversed-client-id URL scheme in
  `Info.plist`, **Sign in with Apple** (guideline 4.8) and in-app account deletion (5.1.1(v), open item 1 of `mobile-release.md`).
- **Invite Universal Links** (`https://qassemha.app/join/<code>`): Associated Domains entitlement plus `apple-app-site-association` on the
  server. Server mode only.
- **iPad layout**: the app is iPhone only (`TARGETED_DEVICE_FAMILY = 1`); it still runs on iPads in iPhone compatibility mode.
  Supporting iPad means iPad screenshots and a share-sheet anchor (`sharePositionOrigin`) for every share call.
- **CI signing** (fastlane match or App Store Connect API key in GitHub secrets): uploads are manual from a Mac for now.
  CI compiles the iOS app without signing when iOS-relevant files change, or by hand (`.github/workflows/ios.yml`, macOS runner).
