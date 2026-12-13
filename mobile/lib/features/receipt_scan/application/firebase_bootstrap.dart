import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_receipt_reader.dart';
import 'receipt_reader.dart';

/// A fixed App Check debug token for closed testing (APKs shared by hand, not installed from Google Play, which
/// Play Integrity would refuse). Given at build time (`--dart-define=QESMA_APPCHECK_DEBUG_TOKEN=<uuid>`), registered
/// in the Firebase console, and revoked there when testing ends. Never committed; empty in the Play build.
const String _testingToken = String.fromEnvironment('QESMA_APPCHECK_DEBUG_TOKEN');

AndroidAppCheckProvider _androidProvider() {
  if (_testingToken.isNotEmpty) return const AndroidDebugProvider(debugToken: _testingToken);
  return kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider();
}

/// iOS (A210): App Attest, falling back to DeviceCheck on devices without it. TestFlight and App Store builds attest
/// for real, so the testing token is not needed there; debug runs (simulator included) use the debug provider and print
/// a token to register in the Firebase console.
AppleAppCheckProvider _appleProvider() {
  if (_testingToken.isNotEmpty) return const AppleDebugProvider(debugToken: _testingToken);
  return kDebugMode ? const AppleDebugProvider() : const AppleAppAttestWithDeviceCheckFallbackProvider();
}

/// Starts Firebase and App Check for the receipt scan (local mode only, called once from `main`). The Firebase config
/// comes from `google-services.json` on Android and `ios/Runner/GoogleService-Info.plist` on iOS (downloaded from the
/// console, not secrets, not edited by hand); there is no API key in the app. Debug builds use the App Check debug
/// provider, release builds Play Integrity (Android) or App Attest (iOS).
///
/// Returns null when the config is missing or anything fails: the app then runs without scanning (the entry points
/// and the profile row hide) and the user types manually. Nothing about the failure is logged or shown.
Future<ReceiptReader?> startReceiptReader() async {
  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(providerAndroid: _androidProvider(), providerApple: _appleProvider());
    return FirebaseReceiptReader();
  } catch (_) {
    return null;
  }
}
