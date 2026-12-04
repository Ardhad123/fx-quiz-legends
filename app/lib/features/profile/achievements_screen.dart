import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Achievements + missions, with real progress from local stats.
/// Locked achievements show what is still needed — no fake unlocks.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final unlocked = p.unlockedAchievements.length;
    return FxScaffold(
      title: 'Achievements',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.emoji_events),
                title: Text('$unlocked of ${kAchievements.length} unlocked'),
                subtitle: Text(
                    'Each unlock also awards its coin reward to your ledger.'),
              ),
            ),
            const SizedBox(height: 8),
            for (final def in kAchievements) _tile(p, def),
            const SectionHeader(title: 'Missions'),
            _missionTile(
                'Play 3 matches today',
                '${p.history.where(_isToday).length} / 3',
                p.history.where(_isToday).length >= 3),
            _missionTile('Answer 20 questions correctly',
                '${p.correctAnswers} correct in total', p.correctAnswers >= 20),
            _missionTile(
                'Complete the Daily Challenge',
                state.dailyDoneToday ? 'Done today' : 'Not done yet today',
                state.dailyDoneToday),
            _missionTile('Reach a 5-answer streak',
                'Best streak: ${p.bestStreak} / 5', p.bestStreak >= 5),
            _missionTile('Win a ranked, private or team match',
                '${p.wins} wins', p.wins >= 1),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _tile(Profile p, AchievementDef def) {
    final done = p.unlockedAchievements.contains(def.id);
    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.emoji_events : Icons.lock_outline,
          color: done ? Colors.amber : Colors.grey,
        ),
        title: Text(def.name),
        subtitle: Text(def.description),
        trailing:
            Text(done ? '+${def.coinReward} coins' : '${def.coinReward} coins'),
      ),
    );
  }

  Widget _missionTile(String title, String progress, bool done) {
    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.check_circle : Icons.circle_outlined,
          color: done ? Colors.green : Colors.grey,
        ),
        title: Text(title),
        subtitle: Text(progress),
        trailing: done
            ? const Text('Done', style: TextStyle(color: Colors.green))
            : null,
      ),
    );
  }

  bool _isToday(MatchRecord m) {
    final now = DateTime.now();
    return m.at.year == now.year &&
        m.at.month == now.month &&
        m.at.day == now.day;
  }
}
