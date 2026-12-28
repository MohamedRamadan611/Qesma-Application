# ADR-013: Local notifications for "not settled" reminders

Status: **Accepted** (owner, 2026-12-07) · Date: 2026-12-05 · Extends ADR-012.

## Context
STANDALONE_SPEC 22: reminders on one phone with no server. The platform needs scheduled local notifications.

## Decision
| Package | Exact version | Published | Licence | Added by |
|---|---|---|---|---|
| `flutter_local_notifications` | 23.0.4 | 2026-11-23 | BSD-3-Clause | SA23 |
| `timezone` | 0.11.2 | 2026-10-12 | BSD-2-Clause | SA23 |

Versions and dates from the pub.dev API on 2026-12-05; the plugin needs Dart `^3.12`, Flutter `>=3.44` (pinned toolchain fits). `timezone` is required by the plugin's scheduling API; the app schedules absolute instants (UTC), so no timezone-name plugin is added.

## Android changes (plugin README, read 2026-12-05)
- `compileSdk` **37** (Flutter 3.47.9 defaults to 36): set it explicitly.
- Android Gradle plugin: the README advises at least **9.1.1**; the project has 9.1.0.
- Core library desugaring (`com.android.tools:desugar_jdk_libs:2.1.4`).
- Permissions: `POST_NOTIFICATIONS` and `VIBRATE` (declared by the plugin), `RECEIVE_BOOT_COMPLETED` (app). **No exact-alarm permission.**
- Two receivers in the manifest (`ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`). No extra ProGuard rules from v19 on.

## Alternatives rejected
- In-app banner only: does not reach a user who does not open the app.
- Push (FCM): needs a server.
- `workmanager`: not needed, because data changes only while the app is open.
- Native alarm code through a platform channel: more code to own than the plugin.

## Consequences
- `tool/check_release_artifact.sh` allows exactly INTERNET, POST_NOTIFICATIONS, VIBRATE, RECEIVE_BOOT_COMPLETED, ACCESS_NETWORK_STATE and `com.google.android.providers.gsf.permission.READ_GSERVICES`.
- The last two are not for reminders: libraries of the receipt scan (ADR-012) merge them in (`firebase-auth`, `recaptcha`, per the manifest merger report of 2026-12-07). The owner allowed them (2026-12-07) instead of stripping them, so scanning is not put at risk.
- Privacy policy and store listing mention reminders; no data leaves the phone.
- Delivery is best effort (A206). The toolchain bump is checked with a release build (receipt scan and drift included).

Avatars (STANDALONE_SPEC 21) add no dependency.
