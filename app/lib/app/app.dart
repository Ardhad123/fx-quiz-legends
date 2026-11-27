import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/services/app_open_ad_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/router/router.dart';
import 'package:fx_quiz_legends/theme/theme.dart';

/// Root widget. Applies the user's text-scale setting app-wide, and shows
/// an AdMob App Open ad when the app returns to the foreground (see
/// AppOpenAdService — ads never block play and are skipped when unavailable).
/// Firebase is intentionally NOT initialised in this local-first build
/// (no google-services files / account configured) — see pubspec note.
class FxQuizLegendsApp extends ConsumerStatefulWidget {
  const FxQuizLegendsApp({super.key});

  @override
  ConsumerState<FxQuizLegendsApp> createState() => _FxQuizLegendsAppState();
}

class _FxQuizLegendsAppState extends ConsumerState<FxQuizLegendsApp> {
  final AppOpenAdService _ads = AppOpenAdService();
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: _ads.showIfAvailable,
    );
    _ads.initialize();
  }

  @override
  void dispose() {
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
