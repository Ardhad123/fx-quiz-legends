import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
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

/// All routes with real screens. No dead routes, no placeholders.
final GoRouter fxRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/play',
      builder: (context, state) => const PlayHubScreen(),
    ),
    GoRoute(
      path: '/play/setup',
      builder: (context, state) => ModeSetupScreen(
        mode: state.extra as GameMode? ?? GameMode.classic,
      ),
    ),
    GoRoute(
      path: '/play/daily',
      builder: (context, state) => const GameScreen(
        config: GameConfig(mode: GameMode.daily),
      ),
    ),
    GoRoute(
      path: '/game',
      builder: (context, state) => GameScreen(
        config: state.extra as GameConfig? ??
            const GameConfig(mode: GameMode.classic),
      ),
    ),
    GoRoute(
      path: '/results',
      builder: (context, state) {
        final result = state.extra as GameResult?;
        if (result == null) return const PlayHubScreen();
        return ResultsScreen(result: result);
      },
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/friends',
      builder: (context, state) => const FriendsScreen(),
    ),
    GoRoute(
      path: '/ranked',
      builder: (context, state) => const RankedScreen(),
    ),
    GoRoute(
      path: '/leaderboards',
      builder: (context, state) => const LeaderboardsScreen(),
    ),
    GoRoute(
      path: '/shop',
      builder: (context, state) => const ShopScreen(),
    ),
    GoRoute(
      path: '/premium',
      builder: (context, state) => const PremiumScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/achievements',
      builder: (context, state) => const AchievementsScreen(),
    ),
    GoRoute(
      path: '/mastery',
      builder: (context, state) => const MasteryScreen(),
    ),
    GoRoute(
      path: '/timeline',
      builder: (context, state) => const TimelineScreen(),
    ),
    GoRoute(
      path: '/learn',
      builder: (context, state) => const LearnScreen(),
    ),
    GoRoute(
      path: '/rooms',
      builder: (context, state) => const RoomsScreen(),
    ),
    GoRoute(
      path: '/tournaments',
      builder: (context, state) => const TournamentsScreen(),
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: const Text('FX Quiz - Legends')),
    body: Center(
      child: Text('Page not found: ${state.uri.path}'),
    ),
  ),
);
