import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_info.dart';

const String _previewUrl = String.fromEnvironment('FORCE_UPDATE_URL');

/// The link to open when an update is required, or null when the app may run. `main` overrides it with
/// [checkForceUpdate]; a build made with `--dart-define=FORCE_UPDATE_URL=<link>` shows the screen to preview it.
final forceUpdateUrlProvider = Provider<String?>((ref) => _previewUrl.isEmpty ? null : _previewUrl);

/// Compares the installed build number (the number after `+` in pubspec `version`) with the Remote Config key
/// `min_build_number`. Returns the `update_url` when the build is older, else null. To force an update: raise
/// `min_build_number` in the Firebase console (or `firebase deploy --only remoteconfig`) once the new build is live.
///
/// Fails open: no network, Firebase not started, a missing key or any error means null, so an outage never locks
/// users out of their own data.
Future<String?> checkForceUpdate() async {
  try {
    if (Firebase.apps.isEmpty) return null;
    final rc = FirebaseRemoteConfig.instance;
    await rc.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 4),
      minimumFetchInterval: const Duration(hours: 1),
    ));
    await rc.fetchAndActivate();
    return updateUrlFor(installed: AppInfo.buildNumber, min: rc.getInt('min_build_number'), url: rc.getString('update_url'));
  } catch (_) {
    return null;
  }
}

/// The link to open, or null when the installed build is new enough or there is nowhere to send the user.
String? updateUrlFor({required int installed, required int min, required String url}) =>
    min > installed && url.isNotEmpty ? url : null;
