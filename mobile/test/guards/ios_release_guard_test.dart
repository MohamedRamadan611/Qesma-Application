import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A210: the iOS project keeps what App Review and the release guide (docs/ios-release.md) rely on. These are text
/// checks of the committed files; the real proof is a build on a Mac.
void main() {
  // Windows checkouts (core.autocrlf) turn LF into CRLF; the checks below are written with \n.
  String read(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('bundle id, iPhone only and the App Attest entitlement are set for every Runner configuration', () {
    final pbx = read('ios/Runner.xcodeproj/project.pbxproj');
    expect(RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = "\$\(QESMA_BUNDLE_ID\)";').allMatches(pbx).length, 3);
    expect(RegExp(r'CODE_SIGN_ENTITLEMENTS = "\$\(QESMA_ENTITLEMENTS\)";').allMatches(pbx).length, 3);
    final identity = read('ios/Flutter/Qesma.xcconfig');
    expect(identity, contains('QESMA_BUNDLE_ID = app.qassemha.app\n'));
    expect(identity, contains('QESMA_ENTITLEMENTS = Runner/Runner.entitlements\n'));
    for (final config in ['Debug', 'Release']) {
      final xc = read('ios/Flutter/$config.xcconfig');
      // The local override comes last so it can win, and is optional (#include?) so CI and the Mac build need no file.
      expect(xc.indexOf('#include "Qesma.xcconfig"'), lessThan(xc.indexOf('#include? "Local.xcconfig"')), reason: config);
    }
    expect(read('ios/.gitignore'), contains('Flutter/Local.xcconfig'));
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

  test('the app delegate hands notification taps to the plugin', () {
    expect(read('ios/Runner/AppDelegate.swift'), contains('UNUserNotificationCenter.current().delegate = self'));
  });

  test('notification permission is never asked when the plugin starts (only from the reminder switch)', () {
    final scheduler = read('lib/features/reminders/application/local_reminder_scheduler.dart');
    for (final flag in ['requestAlertPermission: false', 'requestSoundPermission: false', 'requestBadgePermission: false']) {
      expect(scheduler, contains(flag));
    }
  });
}
