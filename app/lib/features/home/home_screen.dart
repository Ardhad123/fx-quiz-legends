import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/version.dart';
import 'package:fx_quiz_legends/core/widgets/banner_ad_widget.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Home dashboard: level/XP progress, Daily Challenge card, missions
/// preview, recent matches. All numbers are real local data.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _questionCount = 0;

  @override
  void initState() {
    super.initState();
    QuestionRepository.load().then((repo) {
      if (mounted) setState(() => _questionCount = repo.totalCount);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(appStateProvider).onboarded) {
        context.go('/onboarding');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final xpProgress = state.xpForNextLevel == 0
        ? 0.0
        : state.xpIntoLevel / state.xpForNextLevel;
    final missions = _missions(state);
    final recent = p.history.take(3).toList();
    return FxScaffold(
      title: 'FX Quiz - Legends',
      bottomNavIndex: 0,
      actions: [
        IconButton(
          icon: const Icon(Icons.settings),
          onPressed: () => context.push('/settings'),
        ),
      ],
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.red.shade900,
                            child: Text(
                              p.displayName.isEmpty
                                  ? '?'
                                  : p.displayName[0].toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.displayName,
                                    style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold)),
                                Text(p.fxUid,
                                    style: const TextStyle(color: Colors.grey)),
                                Text(
                                    '${shopItemTitle(p.equippedTitle)} · Level ${state.level} · ${state.rankName}',
                                    style: const TextStyle(color: Colors.grey)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('${p.coins} coins',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text('${p.xp} XP',
                                  style: const TextStyle(color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: xpProgress,
                        backgroundColor: Colors.white12,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${state.xpIntoLevel} / ${state.xpForNextLevel} XP to level ${state.level + 1}',
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  StatChip(
                      label: 'Matches',
                      value: '${p.matchesPlayed}',
                      icon: Icons.play_arrow),
                  StatChip(
                      label: 'Accuracy',
                      value: '${(p.accuracy * 100).round()}%',
                      icon: Icons.track_changes),
                  StatChip(
                      label: 'Best streak',
                      value: '${p.bestStreak}',
                      icon: Icons.local_fire_department),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_month),
                  title: const Text('Daily Challenge'),
                  subtitle: Text(state.dailyDoneToday
                      ? 'Completed today — come back tomorrow.'
                      : '10 questions, once-per-day bonus: +50 XP, +50 coins.'),
                  trailing: ElevatedButton(
                    onPressed: () => context.push('/play/daily'),
                    child: Text(state.dailyDoneToday ? 'Replay' : 'Play'),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.quiz),
                  title: Text('Question bank: $_questionCount questions'),
                  subtitle: const Text(
                      '10 categories, 30 questions each. The 50,000-question target is a goal, not the current count.'),
                  trailing: TextButton(
                    onPressed: () => context.go('/play'),
                    child: const Text('Play'),
                  ),
                ),
              ),
            ),
            const SectionHeader(
              title: 'Missions',
            ),
            for (final m in missions)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      m.done ? Icons.check_circle : Icons.circle_outlined,
                      color: m.done ? Colors.green : Colors.grey,
                    ),
                    title: Text(m.title),
                    subtitle: Text(m.progress),
                    trailing: m.done
                        ? const Text('Done',
                            style: TextStyle(color: Colors.green))
                        : null,
                  ),
                ),
              ),
            const SectionHeader(title: 'Recent matches'),
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                        'No matches yet. Play your first match from the Play tab.'),
                  ),
                ),
              )
            else
              for (final match in recent)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Card(
                    child: ListTile(
                      leading: Icon(
                        match.won ? Icons.emoji_events : Icons.quiz,
                        color: match.won ? Colors.amber : Colors.grey,
                      ),
                      title: Text('${match.mode} · ${match.category}'),
                      subtitle: Text(
                          '${match.correct}/${match.total} correct · ${match.score} pts'),
                      trailing: Text('+${match.xpEarned} XP'),
                    ),
                  ),
                ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: BannerAdWidget(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ValueListenableBuilder<String>(
                valueListenable: AppVersion.labelNotifier,
                builder: (context, version, _) {
                  return Text(
                    '$version · ${p.fxUid} · ${state.firebaseAvailable ? 'Online' : 'Offline'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _Mission {
  const _Mission(
      {required this.title, required this.progress, required this.done});
  final String title;
  final String progress;
  final bool done;
}

List<_Mission> _missions(AppState state) {
  final p = state.profile;
  return [
    _Mission(
      title: 'Play 3 matches today',
      progress:
          '${p.history.where((m) => _isToday(m.at)).length} / 3 played today',
      done: p.history.where((m) => _isToday(m.at)).length >= 3,
    ),
    _Mission(
      title: 'Answer 20 questions correctly',
      progress: '${p.correctAnswers} correct in total',
      done: p.correctAnswers >= 20,
    ),
    _Mission(
      title: 'Complete the Daily Challenge',
      progress: state.dailyDoneToday ? 'Done today' : 'Not done yet today',
      done: state.dailyDoneToday,
    ),
    _Mission(
      title: 'Reach a 5-answer streak',
      progress: 'Best streak: ${p.bestStreak} / 5',
      done: p.bestStreak >= 5,
    ),
  ];
}

bool _isToday(DateTime d) {
  final now = DateTime.now();
  return d.year == now.year && d.month == now.month && d.day == now.day;
}

String shopItemTitle(String id) {
  return switch (id) {
    'title_scholar' => 'Scholar',
    'title_mastermind' => 'Mastermind',
    'title_legend' => 'Legend',
    _ => 'Rookie',
  };
}
