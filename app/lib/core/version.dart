import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// App version label, e.g. "v0.3.1+4".
///
/// The fallback is the version this build was cut from (keep it in sync
/// with pubspec.yaml); [load] replaces it with the real installed
/// package info on the device. Widgets should listen to
/// [labelNotifier] so the label updates once the platform value lands.
class AppVersion {
  AppVersion._();

  static const String fallbackLabel = 'v0.3.1+4';

  static final ValueNotifier<String> labelNotifier =
      ValueNotifier<String>(fallbackLabel);

  static String get label => labelNotifier.value;

  static Future<void> load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      labelNotifier.value = 'v${info.version}+${info.buildNumber}';
    } catch (_) {
      // Tests / unsupported platforms keep the compiled-in fallback.
    }
  }
}
