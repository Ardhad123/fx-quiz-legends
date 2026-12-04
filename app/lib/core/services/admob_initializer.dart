import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Central idempotent Mobile Ads SDK initializer shared by App Open,
/// Rewarded, and Banner ad components so `MobileAds.instance.initialize()`
/// is only invoked once per app session on supported platforms.
class AdMobInitializer {
  AdMobInitializer._();

  static Future<void>? _initFuture;
  static bool _initialized = false;

  static bool get isSupportedPlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> ensureInitialized() {
    if (!isSupportedPlatform || _initialized) {
      return Future<void>.value();
    }
    final inFlight = _initFuture;
    if (inFlight != null) return inFlight;
    final future = MobileAds.instance.initialize().then((_) {
      _initialized = true;
    }).catchError((Object error, StackTrace stack) {
      _initFuture = null;
      Error.throwWithStackTrace(error, stack);
    });
    _initFuture = future;
    return future;
  }
}
