import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Career Timeline: real milestones from local history — account
/// creation, first match, level ups, achievements, best score.
class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final items = <({DateTime at, String title, String detail})>[];
    items.add((
      at: p.createdAt,
      title: 'Account created',
      detail: 'FX UID ${p.fxUid} issued on this device.',
    ));
    for (final m in p.history) {
      items.add((
        at: m.at,
        title: '${m.mode} — ${m.score} pts',
        detail:
            '${m.correct}/${m.total} correct in ${m.category} · +${m.xpEarned} XP, +${m.coinsEarned} coins${m.won ? ' · Won' : ''}',
      ));
    }
    for (final id in p.unlockedAchievements) {
      final def = kAchievements.firstWhere((a) => a.id == id);
      items.add((
        at: p.createdAt,
        title: 'Achievement: ${def.name}',
        detail: def.description,
      ));
    }
    items.sort((a, b) => b.at.compareTo(a.at));
    final best = p.history.isEmpty
        ? null
        : p.history.reduce((a, b) => a.score >= b.score ? a : b);
    return FxScaffold(
      title: 'Career Timeline',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Level ${state.level} · ${state.rankName}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    Text(
                        '${p.matchesPlayed} matches · ${p.correctAnswers} correct answers · '
                        '${(p.accuracy * 100).round()}% accuracy · best streak ${p.bestStreak}'),
                    if (best != null)
                      Text(
                          'Personal best: ${best.score} pts in ${best.mode} (${best.correct}/${best.total})'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (items.length <= 1)
              const EmptyState(
                icon: Icons.timeline,
                title: 'Your story starts here',
                message:
                    'Only your account creation is on the timeline so far. Play matches and unlock achievements to fill it in.',
              )
            else
              for (final item in items)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.circle, size: 12),
                    title: Text(item.title),
                    subtitle: Text(item.detail),
                    trailing: Text(
                      '${item.at.day}/${item.at.month}/${item.at.year}',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
