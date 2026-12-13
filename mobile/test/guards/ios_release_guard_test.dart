import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A210: the iOS project keeps what App Review and the release guide (docs/ios-release.md) rely on. These are text
/// checks of the committed files; the real proof is a build on a Mac.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('bundle id, iPhone only and the App Attest entitlement are set for every Runner configuration', () {
    final pbx = read('ios/Runner.xcodeproj/project.pbxproj');
    expect(RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = app\.qassemha\.app;').allMatches(pbx).length, 3);
    expect(RegExp(r'CODE_SIGN_ENTITLEMENTS = Runner/Runner\.entitlements;').allMatches(pbx).length, 3);
    expect(pbx, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2"')), reason: 'iPad needs share anchors and iPad screenshots first');
    expect(pbx, contains('PrivacyInfo.xcprivacy in Resources'));
    expect(pbx, contains('InfoPlist.strings in Resources'));
    expect(read('ios/Runner/Runner.entitlements'), contains('<key>com.apple.developer.devicecheck.appattest-environment</key>'));
  });

  test('Info.plist: no cleartext exception, exempt encryption, no tracking prompt, Arabic and English localizations', () {
    final plist = read('ios/Runner/Info.plist');
    expect(plist, isNot(contains('NSAppTransportSecurity')), reason: 'release builds talk https only');
    expect(plist, isNot(contains('NSUserTrackingUsageDescription')), reason: 'the app does not track');
    expect(plist, contains('<key>ITSAppUsesNonExemptEncryption</key>\n\t<false/>'));
    expect(plist, contains('<string>ar</string>'));
  });

  test('every permission the app can trigger has an Arabic and an English purpose string', () {
    const keys = ['NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription', 'CFBundleDisplayName'];
    final plist = read('ios/Runner/Info.plist');
    for (final lang in ['ar', 'en']) {
      final strings = read('ios/Runner/$lang.lproj/InfoPlist.strings');
      for (final key in keys) {
        expect(strings, contains('"$key" = "'), reason: '$lang.lproj misses $key');
        expect(plist, contains('<key>$key</key>'), reason: 'Info.plist misses $key');
      }
    }
    expect(read('ios/Runner/ar.lproj/InfoPlist.strings'), contains('"CFBundleDisplayName" = "قسّمها";'));
  });

  test('the privacy manifest declares no tracking and the receipt photo, matching the App Store answers', () {
    final manifest = read('ios/Runner/PrivacyInfo.xcprivacy');
    expect(manifest, contains('<key>NSPrivacyTracking</key>\n\t<false/>'));
    expect(manifest, contains('NSPrivacyCollectedDataTypePhotosorVideos'));
  });

  test('notification permission is never asked when the plugin starts (only from the reminder switch)', () {
    final scheduler = read('lib/features/reminders/application/local_reminder_scheduler.dart');
    for (final flag in ['requestAlertPermission: false', 'requestSoundPermission: false', 'requestBadgePermission: false']) {
      expect(scheduler, contains(flag));
    }
  });
}
