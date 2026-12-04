import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';
import 'package:fx_quiz_legends/features/auth/onboarding_screen.dart';
import 'package:fx_quiz_legends/features/friends/friends_screen.dart';
import 'package:fx_quiz_legends/features/home/home_screen.dart';
import 'package:fx_quiz_legends/features/learn/learn_screen.dart';
import 'package:fx_quiz_legends/features/play/game_screen.dart';
import 'package:fx_quiz_legends/features/play/play_hub.dart';
import 'package:fx_quiz_legends/features/play/results_screen.dart';
import 'package:fx_quiz_legends/features/play/rooms_screen.dart';
import 'package:fx_quiz_legends/features/play/tournaments_screen.dart';
import 'package:fx_quiz_legends/features/profile/achievements_screen.dart';
import 'package:fx_quiz_legends/features/profile/mastery_screen.dart';
import 'package:fx_quiz_legends/features/profile/profile_screen.dart';
import 'package:fx_quiz_legends/features/profile/timeline_screen.dart';
import 'package:fx_quiz_legends/features/ranked/leaderboards_screen.dart';
import 'package:fx_quiz_legends/features/ranked/ranked_screen.dart';
import 'package:fx_quiz_legends/features/settings/settings_screen.dart';
import 'package:fx_quiz_legends/features/shop/premium_screen.dart';
import 'package:fx_quiz_legends/features/shop/shop_screen.dart';

final GlobalKey<NavigatorState> fxRootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

/// All routes with real screens. No dead routes, no placeholders.
final GoRouter fxRouter = GoRouter(
  navigatorKey: fxRootNavigatorKey,
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          _FxNavShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/play',
              builder: (context, state) => const PlayHubScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/ranked',
              builder: (context, state) => const RankedScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/friends',
              builder: (context, state) => const FriendsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/onboarding',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/play/setup',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => ModeSetupScreen(
        mode: state.extra as GameMode? ?? GameMode.classic,
      ),
    ),
    GoRoute(
      path: '/play/daily',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const GameScreen(
        config: GameConfig(mode: GameMode.daily),
      ),
    ),
    GoRoute(
      path: '/game',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => GameScreen(
        config: state.extra as GameConfig? ??
            const GameConfig(mode: GameMode.classic),
      ),
    ),
    GoRoute(
      path: '/results',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) {
        final result = state.extra as GameResult?;
        if (result == null) return const PlayHubScreen();
        return ResultsScreen(result: result);
      },
    ),
    GoRoute(
      path: '/leaderboards',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const LeaderboardsScreen(),
    ),
    GoRoute(
      path: '/shop',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const ShopScreen(),
    ),
    GoRoute(
      path: '/premium',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const PremiumScreen(),
    ),
    GoRoute(
      path: '/settings',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/achievements',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const AchievementsScreen(),
    ),
    GoRoute(
      path: '/mastery',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const MasteryScreen(),
    ),
    GoRoute(
      path: '/timeline',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const TimelineScreen(),
    ),
    GoRoute(
      path: '/learn',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const LearnScreen(),
    ),
    GoRoute(
      path: '/rooms',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const RoomsScreen(),
    ),
    GoRoute(
      path: '/tournaments',
      parentNavigatorKey: fxRootNavigatorKey,
      builder: (context, state) => const TournamentsScreen(),
    ),
  ],
  errorBuilder: (context, state) => FxScaffold(
    title: 'FX Quiz - Legends',
    showBack: true,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Page not found: ${state.uri.path}'),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => context.go('/'),
            child: const Text('Back to Home'),
          ),
        ],
      ),
    ),
  ),
);

/// Coordinates Android system back across the 5 primary tabs:
/// - Non-home tabs return to the previously visited tab (or Home).
/// - Home tab prompts with the exit confirmation dialog before exiting.
class _FxNavShell extends StatefulWidget {
  const _FxNavShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<_FxNavShell> createState() => _FxNavShellState();
}

class _FxNavShellState extends State<_FxNavShell> {
  final List<int> _tabHistory = <int>[0];
  int _lastIndex = 0;
  bool _poppingTab = false;
  bool _exitDialogOpen = false;

  void _syncTabHistory() {
    final current = widget.navigationShell.currentIndex;
    if (current == _lastIndex) return;
    if (_poppingTab) {
      _poppingTab = false;
      _lastIndex = current;
      return;
    }
    if (current == 0) {
      _tabHistory
        ..clear()
        ..add(0);
    } else {
      _tabHistory.remove(current);
      _tabHistory.add(current);
    }
    _lastIndex = current;
  }

  @override
  void didUpdateWidget(covariant _FxNavShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTabHistory();
  }

  Future<void> _handleBack() async {
    final current = widget.navigationShell.currentIndex;
    if (current != 0) {
      while (_tabHistory.isNotEmpty && _tabHistory.last == current) {
        _tabHistory.removeLast();
      }
      final target = _tabHistory.isNotEmpty ? _tabHistory.last : 0;
      _poppingTab = true;
      widget.navigationShell.goBranch(target);
      return;
    }
    if (_exitDialogOpen || !mounted) return;
    _exitDialogOpen = true;
    try {
      final shouldExit = await confirmExitAppDialog(context);
      if (shouldExit && mounted) {
        await SystemNavigator.pop();
      }
    } finally {
      _exitDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    _syncTabHistory();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: widget.navigationShell,
    );
  }
}
