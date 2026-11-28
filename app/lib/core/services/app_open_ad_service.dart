import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob App Open ads (see ADMOB.md for the account IDs).
///
/// Behaviour: preloads one App Open ad at startup and shows it when the
/// app returns to the foreground, at most once a minute — and, when
/// [initialize] is called with `showOnFirstLoad: true`, also shows it
/// as soon as the first ad finishes loading on launch (so the ad
/// appears over the first screen, before sign-in). If ads fail to
/// load (offline, no fill, unsupported platform) the app simply carries
/// on without them — ads never block play.
///
/// Debug builds use Google's official test ad unit so no real impressions
/// are generated while developing; release builds use the real unit.
class AppOpenAdService {
  static const String _releaseUnitId =
      'ca-app-pub-4252845026531841/2340536846';
  static const String _testUnitId = 'ca-app-pub-3940256099942544/3419835294';

  /// Release App Open unit id (v0.4.0). Exposed for tests only.
  static String get releaseUnitId => _releaseUnitId;

  static String get unitId => kReleaseMode ? _releaseUnitId : _testUnitId;

  AppOpenAd? _ad;
  DateTime? _lastShownAt;
  bool _isShowing = false;
  bool _showOnFirstLoad = false;
  bool _shownOnFirstLoad = false;

  /// Initialise the Mobile Ads SDK and preload the first ad. Android/iOS
  /// only; safe to call on other platforms (no-op).
  ///
  /// When [showOnFirstLoad] is true, the first ad is shown immediately
  /// once it finishes loading (one time per launch). That show is
  /// exempt from the 1-minute resume cooldown only because
  /// [_lastShownAt] is still null at that point — the cooldown still
  /// applies to every later resume show.
  Future<void> initialize({bool showOnFirstLoad = false}) async {
    _showOnFirstLoad = showOnFirstLoad;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await MobileAds.instance.initialize();
      await load();
    } catch (_) {
      // Ads unavailable — the app works without them.
    }
  }

  Future<void> load() async {
    if (_ad != null) return;
    try {
      await AppOpenAd.load(
        adUnitId: unitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: _onAdLoaded,
          onAdFailedToLoad: (_) => _ad = null,
        ),
      );
    } catch (_) {
      _ad = null;
    }
  }

  void _onAdLoaded(AppOpenAd ad) {
    _ad = ad;
    if (_showOnFirstLoad && !_shownOnFirstLoad) {
      _shownOnFirstLoad = true;
      try {
        unawaited(showIfAvailable());
      } catch (_) {
        // First-launch show failed — the app carries on without ads.
      }
    }
  }

  /// Show the preloaded ad if one is ready and the cooldown has passed.
  Future<void> showIfAvailable() async {
    if (_isShowing || _ad == null) return;
    if (_lastShownAt != null &&
        DateTime.now().difference(_lastShownAt!) <
            const Duration(minutes: 1)) {
      return;
    }
    _isShowing = true;
    final ad = _ad!;
    _ad = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _isShowing = false;
        _lastShownAt = DateTime.now();
        unawaited(load());
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _isShowing = false;
        unawaited(load());
      },
    );
    try {
      await ad.show();
    } catch (_) {
      _isShowing = false;
      unawaited(load());
    }
  }
}
