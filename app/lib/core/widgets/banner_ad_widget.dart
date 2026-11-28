import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob banner ad shown at the bottom of the Home screen (see ADMOB.md).
///
/// Uses an anchored adaptive size for the current orientation. A banner
/// that fails to load renders nothing ([SizedBox.shrink]) — it never
/// leaves a gap and never crashes the app. Ads never block play: if the
/// SDK is unavailable or the load fails, Home simply shows without a
/// banner.
///
/// The widget initialises the Mobile Ads SDK itself if needed
/// ([MobileAds.instance.initialize] is idempotent) so the banner can
/// load even if the App Open service has not initialised yet. This
/// still happens after the first frame, never during app launch.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key});

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  // Google's official test banner unit.
  static const String _testUnitId = 'ca-app-pub-3940256099942544/6300978111';

  /// ⚠️ TEMPORARY — MUST BE REPLACED with the real banner unit ID from
  /// the AdMob account before the banner earns real revenue. No real
  /// banner unit was ever supplied by the user, so release builds
  /// currently serve Google's TEST banner unit (same as debug).
  static const String _releaseUnitId = _testUnitId;

  static String get unitId => kReleaseMode ? _releaseUnitId : _testUnitId;

  BannerAd? _ad;
  AnchoredAdaptiveBannerAdSize? _size;
  bool _loaded = false;
  bool _loadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadStarted) {
      _loadStarted = true;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await MobileAds.instance.initialize();
      if (!mounted) return;
      final width = MediaQuery.of(context).size.width.truncate();
      // getCurrentOrientationAnchoredAdaptiveBannerAdSize is deprecated
      // in google_mobile_ads 8.0.0; getLargeAnchoredAdaptiveBannerAdSize
      // is its non-deprecated replacement (same anchored adaptive size).
      final size =
          await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
      if (size == null || !mounted) return;
      final ad = BannerAd(
        size: size,
        adUnitId: unitId,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _loaded = false;
                if (_ad == ad) _ad = null;
              });
            }
          },
        ),
      );
      _size = size;
      _ad = ad;
      await ad.load();
    } catch (_) {
      _ad = null;
      if (mounted) setState(() => _loaded = false);
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;
    if (!_loaded || ad == null || size == null) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: size.width.toDouble(),
      height: size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
