import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'package:fx_quiz_legends/core/services/admob_initializer.dart';

/// AdMob Rewarded ads: watch an ad, earn 20 coins (see ADMOB.md).
///
/// The 20 coins are granted ONLY inside the SDK's verified
/// `onUserEarnedReward` callback — never on show, dismiss, or tap.
/// If the ad fails to load or show, no coins are granted and the app
/// just carries on.
///
/// Debug builds use Google's official test rewarded unit so no real
/// impressions are generated while developing; release builds use the
/// real unit.
class RewardedAdService {
  static const int rewardCoins = 20;

  static const String _releaseUnitId = 'ca-app-pub-4252845026531841/8255208503';
  static const String _testUnitId = 'ca-app-pub-3940256099942544/5224354917';

  /// Release rewarded unit id (v0.4.0). Exposed for tests only.
  static String get releaseUnitId => _releaseUnitId;

  static String get unitId => kReleaseMode ? _releaseUnitId : _testUnitId;

  RewardedAd? _ad;
  bool _isShowing = false;
  bool _isLoading = false;

  bool get isReady => _ad != null;
  bool get isShowing => _isShowing;

  /// Preload a rewarded ad. Android/iOS only; safe to call elsewhere.
  Future<void> initialize() async {
    if (!AdMobInitializer.isSupportedPlatform) {
      return;
    }
    try {
      await AdMobInitializer.ensureInitialized();
      await load();
    } catch (_) {
      // Ads unavailable — the app works without them.
    }
  }

  Future<void> load() async {
    if (_ad != null || _isLoading) return;
    _isLoading = true;
    try {
      await RewardedAd.load(
        adUnitId: unitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _ad = ad;
            _isLoading = false;
          },
          onAdFailedToLoad: (_) {
            _ad = null;
            _isLoading = false;
          },
        ),
      );
    } catch (_) {
      _ad = null;
      _isLoading = false;
    }
  }

  /// Show the preloaded ad. [onReward] runs only when the SDK confirms
  /// the verified reward — that is the only place coins are granted.
  /// Returns true if an ad was shown, false if none was ready.
  Future<bool> show({required Future<void> Function() onReward}) async {
    final ad = _ad;
    if (_isShowing || ad == null) return false;
    _isShowing = true;
    _ad = null;
    var rewarded = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _isShowing = false;
        unawaited(load());
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _isShowing = false;
        unawaited(load());
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (ad, reward) async {
          if (rewarded) return;
          rewarded = true;
          await onReward();
        },
      );
      return true;
    } catch (_) {
      _isShowing = false;
      unawaited(load());
      return false;
    }
  }
}
