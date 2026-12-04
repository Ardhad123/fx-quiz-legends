import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Category Mastery: per-category accuracy and mastery level from
/// real play. Mastery level = 1 + correct answers / 10 (cap 10).
class MasteryScreen extends ConsumerWidget {
  const MasteryScreen({super.key});

  static int masteryLevel(CategoryStat s) => (1 + s.correct ~/ 10).clamp(1, 10);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final stats = state.profile.categoryStats;
    final played = stats.entries.where((e) => e.value.answered > 0).toList();
    return FxScaffold(
      title: 'Category Mastery',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (played.isEmpty)
              const EmptyState(
                icon: Icons.school,
                title: 'No mastery yet',
                message:
                    'Play matches in any category and your accuracy and mastery level for that category will appear here.',
              )
            else
              for (final entry in played)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(entry.key,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            Text('Mastery Lv ${masteryLevel(entry.value)}',
                                style: const TextStyle(
                                    color: Colors.amber,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: entry.value.accuracy,
                          backgroundColor: Colors.white12,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${entry.value.correct}/${entry.value.answered} correct · '
                          '${(entry.value.accuracy * 100).round()}% accuracy · '
                          '${10 - (entry.value.correct % 10)} more correct to next level',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
            const SectionHeader(title: 'All categories'),
            for (final c in kCategories)
              Card(
                child: ListTile(
                  title: Text(c),
                  subtitle: Text(
                    stats[c] == null || stats[c]!.answered == 0
                        ? 'Not played yet'
                        : '${stats[c]!.correct}/${stats[c]!.answered} correct · ${(stats[c]!.accuracy * 100).round()}%',
                  ),
                  trailing: stats[c] == null || stats[c]!.answered == 0
                      ? null
                      : Text('Lv ${masteryLevel(stats[c]!)}'),
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
