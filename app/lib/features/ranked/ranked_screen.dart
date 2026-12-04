import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/game/scoring.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Ranked Arena (local): rating + Bronze→Legend ladder, matches
/// against a local bot near your rating. Wins gain rating, losses
/// lose it. Labelled local throughout.
class RankedScreen extends ConsumerWidget {
  const RankedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final ranked = p.history.where((m) => m.mode == 'Ranked Arena').toList();
    final wins = ranked.where((m) => m.won).length;
    final ladder = [
      ('Bronze', 0),
      ('Silver', 1100),
      ('Gold', 1250),
      ('Platinum', 1400),
      ('Diamond', 1550),
      ('Master', 1700),
      ('Legend', 1850),
    ];
    return FxScaffold(
      title: 'Ranked Arena',
      bottomNavIndex: 2,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('Your rating',
                        style: TextStyle(color: Colors.grey)),
                    Text('${p.rating}',
                        style: const TextStyle(
                            fontSize: 44, fontWeight: FontWeight.bold)),
                    Text(state.rankName,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber)),
                    const SizedBox(height: 8),
                    Text(
                        'Ranked record (local): $wins wins / ${ranked.length - wins} losses in ${ranked.length} matches'),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        final near = kLocalBots
                            .where((b) => (b.rating - p.rating).abs() <= 300)
                            .toList();
                        final pool = near.isEmpty ? kLocalBots : near;
                        final bot = pool[Random().nextInt(pool.length)];
                        context.push('/game',
                            extra: GameConfig(
                              mode: GameMode.ranked,
                              vsBotName: bot.name,
                            ));
                      },
                      child: const Text('Find ranked match (local bot)'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ranked matches here are against clearly-labelled local bots on this device. Online matchmaking needs the server.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Ladder — Bronze to Legend'),
            for (final (name, min) in ladder)
              Card(
                color: Scoring.rankForRating(p.rating) == name
                    ? Colors.red.shade900
                    : null,
                child: ListTile(
                  leading: const Icon(Icons.emoji_events),
                  title: Text(name),
                  subtitle: Text('Rating $min+'),
                  trailing: p.rating >= min
                      ? const Icon(Icons.check, color: Colors.green)
                      : Text('${min - p.rating} to go'),
                ),
              ),
            const SectionHeader(title: 'Recent ranked matches'),
            if (ranked.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'No ranked matches yet. Your ranked history will appear here.'),
                ),
              )
            else
              for (final m in ranked.take(10))
                Card(
                  child: ListTile(
                    title: Text(
                        '${m.correct}/${m.total} correct · ${m.score} pts'),
                    subtitle: Text(
                        '${m.at.day}/${m.at.month}/${m.at.year} · ${m.category}'),
                    trailing: Text(m.won ? 'Won' : 'Lost'),
                  ),
                ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.push('/leaderboards'),
              child: const Text('View local leaderboard'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
