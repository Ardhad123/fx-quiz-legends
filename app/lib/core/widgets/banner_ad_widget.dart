import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'package:fx_quiz_legends/core/services/admob_initializer.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';

/// AdMob banner ad shown at the bottom of the Home screen (see ADMOB.md).
///
/// Uses an anchored adaptive size for the current orientation. A banner
/// that fails to load renders nothing ([SizedBox.shrink]) — it never
/// leaves a gap and never crashes the app. Ads never block play: if the
/// SDK is unavailable or the load fails, Home simply shows without a
/// banner.
///
/// Reuses [AdMobInitializer.ensureInitialized] so the Mobile Ads SDK is
/// initialised centrally at most once, and always defers loading until
/// after the first frame.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key});

  static const String _testUnitId = 'ca-app-pub-3940256099942544/6300978111';
  static const String _releaseUnitId = 'ca-app-pub-4252845026531841/8897867021';

  /// Release banner unit id. Exposed for tests only.
  static String get releaseUnitId => _releaseUnitId;

  static String get unitId => kReleaseMode ? _releaseUnitId : _testUnitId;

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _ad;
  AnchoredAdaptiveBannerAdSize? _size;
  bool _loaded = false;
  bool _loading = false;
  bool _disposed = false;
  int? _lastWidth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!AdMobInitializer.isSupportedPlatform || _disposed) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width <= 0 || width == _lastWidth) return;
    _lastWidth = width;
    // Defer SDK init and ad loading until after the current frame so it
    // never runs during initial app startup or layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed) return;
      unawaited(_loadForWidth(width));
    });
  }

  Future<void> _loadForWidth(int width) async {
    if (_loading || _disposed || !AdMobInitializer.isSupportedPlatform) return;
    _loading = true;
    final previousAd = _ad;
    if (previousAd != null) {
      _ad = null;
      _size = null;
      if (mounted) setState(() => _loaded = false);
      await previousAd.dispose();
    }
    BannerAd? ad;
    try {
      await AdMobInitializer.ensureInitialized();
      if (!mounted || _disposed) {
        _loading = false;
        return;
      }
      final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
      if (size == null || !mounted || _disposed) {
        _loading = false;
        return;
      }
      ad = BannerAd(
        size: size,
        adUnitId: BannerAdWidget.unitId,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (loadedAd) {
            _loading = false;
            if (!mounted || _disposed || _ad != loadedAd) {
              loadedAd.dispose();
              return;
            }
            setState(() => _loaded = true);
          },
          onAdFailedToLoad: (failedAd, _) {
            _loading = false;
            failedAd.dispose();
            if (mounted && !_disposed) {
              setState(() {
                _loaded = false;
                if (_ad == failedAd) {
                  _ad = null;
                  _size = null;
                }
              });
            }
          },
        ),
      );
      _size = size;
      _ad = ad;
      await ad.load();
    } catch (_) {
      _loading = false;
      if (ad != null && _ad != ad) {
        await ad.dispose();
      } else {
        await _ad?.dispose();
        _ad = null;
      }
      _size = null;
      if (mounted && !_disposed) setState(() => _loaded = false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final ad = _ad;
    _ad = null;
    _size = null;
    ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;
    final Widget content;
    if (!_loaded || ad == null || size == null) {
      content = const SizedBox.shrink();
    } else {
      content = SafeArea(
        top: false,
        child: Center(
          child: SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ),
      );
    }
    return AnimatedSize(
      duration:
          FxMotion.reduced ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      child: content,
    );
  }
}
