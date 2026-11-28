import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/services/firestore_match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/match_sync_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';
import 'package:fx_quiz_legends/features/play/game_screen.dart';

class GameResult {
  const GameResult({
    required this.mode,
    required this.category,
    required this.score,
    required this.correct,
    required this.total,
    required this.bestStreak,
    required this.xpEarned,
    required this.coinsEarned,
    required this.won,
    required this.perfect,
    required this.ratingDelta,
    this.opponentName,
    this.opponentScore,
    this.teamScore,
    this.oppTeamScore,
    this.dailyReward = false,
    this.newlyUnlocked = const [],
    this.tournamentOutcome,
    this.onlineScores,
    this.onlineNames,
    this.onlineRoomCode,
    this.onlineTeamScores,
    this.onlineTeamByFxUid,
    required this.log,
  });

  final GameMode mode;
  final String category;
  final int score;
  final int correct;
  final int total;
  final int bestStreak;
  final int xpEarned;
  final int coinsEarned;
  final bool won;
  final bool perfect;
  final int ratingDelta;
  final String? opponentName;
  final int? opponentScore;
  final int? teamScore;
  final int? oppTeamScore;
  final bool dailyReward;
  final List<String> newlyUnlocked;
  final String? tournamentOutcome;

  /// Online room results: final scores per FX UID, from the room's
  /// answers stream (all players, not just you). Null for offline
  /// matches.
  final Map<String, int>? onlineScores;
  final Map<String, String>? onlineNames;
  final String? onlineRoomCode;

  /// Online Team Battle 5v5: totals per team ('A' / 'B') and the
  /// fxUid -> team mapping, so the results screen can recompute live
  /// team totals as other players finish. Null for non-team matches.
  final Map<String, int>? onlineTeamScores;
  final Map<String, String>? onlineTeamByFxUid;
  final List<AnswerLog> log;

  double get accuracy => total == 0 ? 0 : correct / total;

  /// True for an online Team Battle 5v5 result (real players, real
  /// team totals) — as opposed to the offline local-bot simulation.
  bool get isOnlineTeam =>
      mode == GameMode.team && onlineRoomCode != null;
}

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key, required this.result});
  final GameResult result;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  StreamSubscription<List<RoomAnswer>>? _answersSub;
  Map<String, int> _liveScores = {};
  Map<String, String> _liveNames = {};
  Map<String, int> _liveTeamScores = {};

  Map<String, int> _teamScoresFrom(
      Map<String, int> scores, Map<String, String>? teamByFxUid) {
    if (teamByFxUid == null) return {'A': 0, 'B': 0};
    final totals = <String, int>{'A': 0, 'B': 0};
    for (final e in scores.entries) {
      switch (teamByFxUid[e.key]) {
        case 'A':
          totals['A'] = (totals['A'] ?? 0) + e.value;
        case 'B':
          totals['B'] = (totals['B'] ?? 0) + e.value;
      }
    }
    return totals;
  }

  @override
  void initState() {
    super.initState();
    _liveScores = Map.of(widget.result.onlineScores ?? {});
    _liveNames = Map.of(widget.result.onlineNames ?? {});
    _liveTeamScores = Map.of(widget.result.onlineTeamScores ?? {});
    final code = widget.result.onlineRoomCode;
    if (code != null) {
      // Keep the room scoreboard live: other players may still be
      // finishing when you land here.
      _answersSub = FirestoreMatchSyncService.instance
          .watchAnswers(code)
          .listen((answers) {
        if (!mounted) return;
        setState(() {
          _liveScores =
              FirestoreMatchSyncService.scoresFromAnswers(answers);
          for (final a in answers) {
            if (a.displayName.isNotEmpty) {
              _liveNames[a.fxUid] = a.displayName;
            }
          }
          if (widget.result.isOnlineTeam) {
            _liveTeamScores =
                _teamScoresFrom(_liveScores, widget.result.onlineTeamByFxUid);
          }
        });
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _answersSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final state = ref.watch(appStateProvider);
    final accuracyPct = (result.accuracy * 100).round();
    return FxScaffold(
      title: 'Results',
      showBack: false,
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
                    Text(
                      result.won ? 'You won!' : 'Match over',
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    if (result.perfect)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text('Perfect score — every answer correct!',
                            style: TextStyle(color: Colors.amber)),
                      ),
                    const SizedBox(height: 12),
                    CountUp(
                      value: result.score,
                      style: const TextStyle(
                          fontSize: 44, fontWeight: FontWeight.bold),
                    ),
                    Text('${result.mode.label} · ${result.category}'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        StatChip(
                            label: 'Correct',
                            value: '${result.correct}/${result.total}'),
                        StatChip(label: 'Accuracy', value: '$accuracyPct%'),
                        StatChip(
                            label: 'Best streak',
                            value: '${result.bestStreak}'),
                      ],
                    ),
                    Row(
                      children: [
                        StatChip(
                            label: 'XP earned', value: '+${result.xpEarned}'),
                        StatChip(
                            label: 'Coins earned',
                            value: '+${result.coinsEarned}'),
                        StatChip(label: 'Level', value: '${state.level}'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (result.onlineRoomCode != null) ...[
              const SizedBox(height: 12),
              _onlineResultsCard(state.profile.fxUid),
            ],
            if (result.opponentName != null) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.smart_toy),
                  title: Text('Opponent: ${result.opponentName} (local bot)'),
                  subtitle: Text(
                      'Your score ${result.score} vs bot ${result.opponentScore ?? 0}'),
                ),
              ),
            ],
            if (result.teamScore != null) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.groups),
                  // Online team games are real 5v5 — never labelled a
                  // simulation. Only the offline bot game is.
                  title: Text(result.isOnlineTeam
                      ? 'Team Battle 5v5'
                      : 'Team Battle 5v5 (local simulation)'),
                  subtitle: Text(
                      'Your team ${result.teamScore} vs opponents ${result.oppTeamScore ?? 0}'),
                ),
              ),
            ],
            if (result.ratingDelta != 0) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.emoji_events),
                  title: Text(
                      'Rating ${result.ratingDelta > 0 ? '+' : ''}${result.ratingDelta}'),
                  subtitle: Text(
                      'New rating ${state.profile.rating} · Rank: ${state.rankName}'),
                ),
              ),
            ],
            if (result.dailyReward) ...[
              const SizedBox(height: 12),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.calendar_month),
                  title: Text('Daily Challenge bonus claimed'),
                  subtitle: Text('+50 XP and +50 coins, once per day.'),
                ),
              ),
            ],
            if (result.tournamentOutcome != null) ...[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.emoji_events),
                  title: Text(result.tournamentOutcome!),
                ),
              ),
            ],
            if (result.newlyUnlocked.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Achievements unlocked',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      for (final id in result.newlyUnlocked)
                        Text(
                            '• ${kAchievements.firstWhere((a) => a.id == id).name}'),
                    ],
                  ),
                ),
              ),
            ],
            const SectionHeader(title: 'Answers & explanations'),
            for (final entry in result.log)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            entry.correct ? Icons.check_circle : Icons.cancel,
                            color: entry.correct ? Colors.green : Colors.red,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(entry.question.question,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          ),
                          Text('+${entry.points}'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.selectedIndex == -1
                            ? 'No answer given. Correct: ${entry.question.correctAnswer}'
                            : 'Your answer: ${entry.question.options[entry.selectedIndex]} · Correct: ${entry.question.correctAnswer}',
                      ),
                      const SizedBox(height: 6),
                      Text(entry.question.explanation,
                          style: const TextStyle(color: Colors.grey)),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            await ref
                                .read(appStateProvider)
                                .toggleBookmark(entry.question.id);
                          },
                          icon: Icon(
                            state.isBookmarked(entry.question.id)
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                          label: Text(state.isBookmarked(entry.question.id)
                              ? 'Bookmarked'
                              : 'Bookmark'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final text =
                          'I scored ${result.score} in ${result.mode.label} on FX Quiz - Legends! '
                          '${result.correct}/${result.total} correct. My FX UID: ${state.profile.fxUid}';
                      Share.share(text);
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Share result'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => context.go('/play'),
                    child: const Text('Play again'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('Back to Home'),
            ),
          ],
        ),
      ),
    );
  }

  /// All players' final scores for an online room, live from the
  /// answers stream. Your own row is highlighted.
  Widget _onlineResultsCard(String myFxUid) {
    final entries = _liveScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Online room results',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Scores update live as the other players finish.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            if (widget.result.isOnlineTeam) ...[
              const SizedBox(height: 8),
              Text(
                'Team A: ${_liveTeamScores['A'] ?? 0}  ·  Team B: ${_liveTeamScores['B'] ?? 0}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
            const SizedBox(height: 8),
            if (entries.isEmpty)
              const Text('No scores yet — waiting for players to finish.'),
            for (var i = 0; i < entries.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text('${i + 1}'),
                ),
                title: Text(
                  '${_liveNames[entries[i].key] ?? entries[i].key}'
                  '${entries[i].key == myFxUid ? ' (you)' : ''}',
                  style: TextStyle(
                    fontWeight: entries[i].key == myFxUid
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                subtitle: Text(entries[i].key),
                trailing: Text(
                  '${entries[i].value} pts',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
