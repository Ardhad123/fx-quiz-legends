import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/services/app_open_ad_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/router/router.dart';
import 'package:fx_quiz_legends/theme/theme.dart';

/// Root widget. Applies the user's text-scale setting app-wide, and
/// shows an AdMob App Open ad when the app returns to the foreground
/// (see AppOpenAdService — ads never block play and are skipped when
/// unavailable).
class FxQuizLegendsApp extends ConsumerStatefulWidget {
  const FxQuizLegendsApp({super.key});

  @override
  ConsumerState<FxQuizLegendsApp> createState() => _FxQuizLegendsAppState();
}

class _FxQuizLegendsAppState extends ConsumerState<FxQuizLegendsApp> {
  final AppOpenAdService _ads = AppOpenAdService();
  late final AppLifecycleListener _lifecycleListener;
  Timer? _adInitTimer;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: _ads.showIfAvailable,
    );
    // Ads initialise only after the first frame is on screen (plus a
    // short settle delay): the Mobile Ads SDK's native initialisation
    // must never run during app launch — on some devices it crashes
    // the process before the first frame, which looks like an instant
    // crash on launch. Ads are non-essential; if init fails, the app
    // simply plays without ads.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _adInitTimer = Timer(
        const Duration(seconds: 2),
        // showOnFirstLoad: the first App Open ad shows as soon as it
        // loads on launch, over the welcome screen — before sign-in.
        () => _ads.initialize(showOnFirstLoad: true),
      );
    });
  }

  @override
  void dispose() {
    _adInitTimer?.cancel();
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final textScale = state.profile.settings.textScale;
    return MaterialApp.router(
      title: 'FX Quiz - Legends',
      theme: FxTheme.dark(),
      darkTheme: FxTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: fxRouter,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
