import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/game/scoring.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/services/firestore_match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/core/services/sound_service.dart';
import 'package:fx_quiz_legends/core/services/tournament_session.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';
import 'package:fx_quiz_legends/features/play/results_screen.dart';
import 'package:fx_quiz_legends/theme/theme.dart';

class AnswerLog {
  AnswerLog({
    required this.question,
    required this.selectedIndex,
    required this.correct,
    required this.points,
  });
  final Question question;
  final int selectedIndex; // -1 = timed out / no answer
  final bool correct;
  final int points;
}

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, required this.config});
  final GameConfig config;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  List<Question> _questions = [];
  bool _loading = true;
  String? _loadError;
  int _index = 0;
  int _score = 0;
  int _correct = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _wrong = 0;
  int _lives = 3;
  int _bossHp = 100;
  int _secondsLeft = 10;
  Timer? _timer;
  int? _selected;
  bool _answered = false;
  bool _finishing = false;
  bool _quitDialogOpen = false;
  double _confidence = 1.5; // default Medium
  int _cluesRevealed = 0;
  final List<AnswerLog> _log = [];
  final List<String> _missed = [];
  DateTime? _questionStartedAt;

  // Online room state (only used when _cfg.isOnline is true).
  final _sync = FirestoreMatchSyncService.instance;
  StreamSubscription<List<RoomAnswer>>? _answersSub;
  Map<String, int> _liveScores = {};
  final Map<String, String> _liveNames = {};

  // Team Battle 5v5 (online): fxUid -> 'A' | 'B' from the room's
  // players array, and live totals per team from the answers stream.
  Map<String, String> _liveTeams = {};
  Map<String, int> _liveTeamScores = {};
  bool _isTeamRoom = false;

  GameConfig get _cfg => widget.config;
  Question get _q => _questions[_index];
  int get _secondsTotal => _cfg.mode.secondsPerQuestion;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = await QuestionRepository.load();
      List<Question> qs;
      if (_cfg.isOnline) {
        // Online room: play the host's synced question set, in order.
        final code = _cfg.onlineRoomCode;
        if (code == null) {
          throw const RoomException('No room code for this online match.');
        }
        final room = await _sync.getRoom(code);
        if (room == null || room.questionIds.isEmpty) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _loadError = 'This room is no longer available.';
          });
          return;
        }
        qs = room.questionIds.map(repo.byId).whereType<Question>().toList();
        if (qs.isEmpty) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _loadError = 'The room has no questions to play.';
          });
          return;
        }
        for (final p in room.players) {
          _liveNames[p.fxUid] = p.name;
          if (p.hasTeam) _liveTeams[p.fxUid] = p.team;
        }
        _isTeamRoom = room.isTeamRoom;
        // Live mini-scoreboard from the room's answers stream.
        _answersSub = _sync.watchAnswers(code).listen((answers) {
          if (!mounted) return;
          setState(() {
            _liveScores = FirestoreMatchSyncService.scoresFromAnswers(answers);
            if (_isTeamRoom) {
              _liveTeamScores =
                  FirestoreMatchSyncService.scoresByTeam(answers, room.players);
            }
            for (final a in answers) {
              if (a.displayName.isNotEmpty) {
                _liveNames[a.fxUid] = a.displayName;
              }
            }
          });
        }, onError: (_) {});
      } else if (_cfg.mode == GameMode.daily) {
        qs = repo.dailySelection(DateTime.now());
      } else if (_cfg.mode == GameMode.boss) {
        qs = repo.randomSelection(
          category: 'Horror & Mystery',
          count: _cfg.questionCount,
        );
      } else if (_cfg.mode == GameMode.learn) {
        // Revision set: bookmarked + missed first, then random.
        final state = ref.read(appStateProvider);
        final ids = {
          ...state.profile.bookmarks,
          ...state.profile.missedQuestionIds
        };
        final revision = ids.map(repo.byId).whereType<Question>().toList();
        revision.shuffle();
        final rest = repo.randomSelection(count: 10);
        qs = [...revision, ...rest.where((q) => !revision.contains(q))]
            .take(10)
            .toList();
      } else {
        qs = repo.randomSelection(
          category: _cfg.category == 'All' ? null : _cfg.category,
          difficulty: _cfg.difficulty,
          count: _cfg.questionCount,
        );
      }
      if (!mounted) return;
      setState(() {
        _questions = qs;
        _loading = false;
        _secondsLeft = _secondsTotal;
      });
      _startQuestion();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load questions: $e';
      });
    }
  }

  void _startQuestion() {
    _timer?.cancel();
    _questionStartedAt = DateTime.now();
    setState(() {
      _secondsLeft = _secondsTotal;
      _selected = null;
      _answered = false;
      _confidence = 1.5;
      _cluesRevealed = 0;
    });
    if (_secondsTotal <= 0) return; // Learn Mode: no timer.
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_answered) {
        t.cancel();
        return;
      }
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 3 && _secondsLeft > 0) {
        unawaited(SoundService.instance.playTick());
      }
      if (_secondsLeft <= 0) {
        t.cancel();
        _answer(-1);
      }
    });
  }

  double get _mysteryMultiplier => _cluesRevealed <= 1
      ? 3.0
      : _cluesRevealed == 2
          ? 2.0
          : 1.0;

  void _answer(int selectedIndex) {
    if (_answered || _finishing) return;
    _timer?.cancel();
    final correct = selectedIndex == _q.correctIndex;
    final elapsed = _questionStartedAt == null
        ? 0.0
        : DateTime.now().difference(_questionStartedAt!).inMilliseconds / 1000;
    final remaining = (_secondsTotal - elapsed)
        .clamp(0.0, _secondsTotal.toDouble())
        .toDouble();
    final points = Scoring.pointsForAnswer(
      correct: correct,
      secondsRemaining:
          _secondsTotal == 0 ? _secondsTotal.toDouble() : remaining,
      secondsTotal: _secondsTotal == 0 ? 1 : _secondsTotal.toDouble(),
      streakBefore: _streak,
      difficulty: _cfg.difficultyMultiplier,
      confidenceMultiplier:
          _cfg.mode == GameMode.confidence ? _confidence : 1.0,
      mysteryMultiplier:
          _cfg.mode == GameMode.mystery ? _mysteryMultiplier : 1.0,
    );
    setState(() {
      _answered = true;
      _selected = selectedIndex;
      if (correct) {
        _score += points;
        _correct += 1;
        _streak += 1;
        if (_streak > _bestStreak) _bestStreak = _streak;
        if (_cfg.mode == GameMode.boss) _bossHp = max(0, _bossHp - 12);
      } else {
        _wrong += 1;
        _streak = 0;
        _lives -= 1;
        _missed.add(_q.id);
      }
    });
    unawaited(correct
        ? SoundService.instance.playCorrect()
        : SoundService.instance.playWrong());
    _log.add(AnswerLog(
      question: _q,
      selectedIndex: selectedIndex,
      correct: correct,
      points: points,
    ));
    if (_cfg.isOnline) {
      // Online room: submit this scored answer to Firestore as your
      // own `{authUid}_{questionIndex}` doc (best effort — a failed
      // submit must never block local play).
      final code = _cfg.onlineRoomCode;
      if (code != null) {
        final profile = ref.read(appStateProvider).profile;
        unawaited(_sync
            .submitOnlineAnswer(
              code: code,
              questionIndex: _index,
              questionId: _q.id,
              answerIndex: selectedIndex,
              correct: correct,
              points: points,
              fxUid: profile.fxUid,
            )
            .catchError((_) {}));
      }
    }
    if (_cfg.mode == GameMode.learn) return; // Wait for Next button.
    Future.delayed(const Duration(milliseconds: 1000), _next);
  }

  void _next() {
    if (!mounted || _finishing) return;
    final bossDefeated = _cfg.mode == GameMode.boss && _bossHp <= 0;
    final outOfLives = (_cfg.mode == GameMode.endless ||
            _cfg.mode == GameMode.survival ||
            _cfg.mode == GameMode.boss) &&
        (_wrong >= 3 || _lives <= 0);
    if (bossDefeated || outOfLives || _index + 1 >= _questions.length) {
      _finish();
      return;
    }
    setState(() => _index += 1);
    _startQuestion();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _timer?.cancel();
    final state = ref.read(appStateProvider);
    final total = _log.length;
    final perfect = total > 0 && _correct == total;
    final rng = Random();

    // --- Local bot / team simulation (clearly labelled bots) ---
    // Skipped for online rooms: opponents are real players, scored
    // from the room's answers stream (see below).
    String? opponentName;
    int? opponentScore;
    int? teamScore;
    int? oppTeamScore;
    var won = _correct * 2 >= total; // solo modes: 50%+ counts as a win
    if (!_cfg.isOnline &&
        (_cfg.mode == GameMode.ranked ||
            _cfg.mode == GameMode.private ||
            _cfg.mode == GameMode.tournament)) {
      opponentName =
          _cfg.vsBotName ?? kLocalBots[rng.nextInt(kLocalBots.length)].name;
      final botCorrect = 4 + rng.nextInt(5); // 4..8 of 10
      opponentScore = botCorrect * 120 + rng.nextInt(80);
      won = _score > opponentScore;
    }
    // Local team simulation ONLY for offline team play. Online team
    // rooms are scored from the real answers stream below — the
    // local-bot branch must never run for them.
    if (_cfg.mode == GameMode.team && !_cfg.isOnline) {
      final mates = List.generate(4, (_) => 350 + rng.nextInt(350));
      final opps = List.generate(5, (_) => 350 + rng.nextInt(350));
      teamScore = _score + mates.fold<int>(0, (a, b) => a + b);
      oppTeamScore = opps.fold<int>(0, (a, b) => a + b);
      won = teamScore > oppTeamScore;
    }
    if (_cfg.mode == GameMode.boss) {
      won = _bossHp <= 0;
    }
    if (_cfg.mode == GameMode.endless || _cfg.mode == GameMode.survival) {
      won = _correct >= 5;
    }
    // --- Online room results: final scores from the answers stream.
    Map<String, int>? onlineScores;
    Map<String, String>? onlineNames;
    Map<String, int>? onlineTeamScores;
    Map<String, String>? onlineTeamByFxUid;
    if (_cfg.isOnline) {
      final code = _cfg.onlineRoomCode;
      final myFxUid = state.profile.fxUid;
      if (code != null) {
        MatchState? room;
        try {
          room = await _sync.getRoom(code);
        } catch (_) {
          room = null;
        }
        try {
          final answers = await _sync.fetchAnswers(code);
          onlineScores = FirestoreMatchSyncService.scoresFromAnswers(answers);
          onlineNames = {
            for (final a in answers)
              if (a.displayName.isNotEmpty) a.fxUid: a.displayName,
          };
          // Online Team Battle 5v5: team totals from the same answers
          // stream, using the room's fxUid -> team mapping. Your team
          // wins on the higher total (a tie counts as a win).
          if (room != null && room.isTeamRoom) {
            onlineTeamScores =
                FirestoreMatchSyncService.scoresByTeam(answers, room.players);
            onlineTeamByFxUid = {
              for (final p in room.players)
                if (p.hasTeam) p.fxUid: p.team,
            };
            final myTeam = room.teamOf(myFxUid);
            if (myTeam == 'A' || myTeam == 'B') {
              teamScore = onlineTeamScores[myTeam] ?? 0;
              oppTeamScore = onlineTeamScores[myTeam == 'A' ? 'B' : 'A'] ?? 0;
              won = teamScore >= oppTeamScore;
            }
          }
        } catch (_) {
          onlineScores = null;
        }
        onlineScores ??= <String, int>{};
        onlineScores.putIfAbsent(myFxUid, () => _score);
        onlineNames ??= <String, String>{};
        onlineNames.putIfAbsent(myFxUid, () => state.profile.displayName);
        if (onlineScores.isNotEmpty && !(room != null && room.isTeamRoom)) {
          // Top score (a tie at the top counts as a win). Team rooms
          // decide by team total instead (set above).
          final top = onlineScores.values.reduce(max);
          won = _score >= top;
        }
        // The host marks the room finished (best effort only).
        try {
          if (room != null && room.hostUid == _sync.authUid) {
            await _sync.finishMatch(code);
          }
        } catch (_) {}
      }
    }
    final ratingDelta = _cfg.mode == GameMode.ranked
        ? Scoring.ratingDelta(myScore: _score, oppScore: opponentScore ?? 0)
        : 0;

    final isDailyReward = _cfg.mode == GameMode.daily && !state.dailyDoneToday;
    if (isDailyReward) await state.claimDaily();
    final unlocked = await state.recordMatch(
      mode: _cfg.mode.label,
      category: _cfg.category,
      score: _score,
      correct: _correct,
      total: total,
      won: won,
      perfect: perfect,
      bestStreak: _bestStreak,
      missedQuestionIds: _missed,
      ratingDelta: ratingDelta,
      isDaily: isDailyReward,
    );
    String? tournamentOutcome;
    if (_cfg.mode == GameMode.tournament) {
      final playedRound = TournamentSession.instance.roundLabel;
      final champion = TournamentSession.instance.resolveRound(playerWon: won);
      tournamentOutcome = champion
          ? 'You are the Tournament Champion!'
          : won
              ? 'You advanced to the ${TournamentSession.instance.roundLabel}.'
              : 'You were eliminated in the $playedRound.';
    }
    if (!mounted) return;
    unawaited(won
        ? SoundService.instance.playWin()
        : SoundService.instance.playLose());
    final result = GameResult(
      mode: _cfg.mode,
      category: _cfg.category,
      score: _score,
      correct: _correct,
      total: total,
      bestStreak: _bestStreak,
      xpEarned: Scoring.xpForMatch(score: _score, perfect: perfect) +
          (isDailyReward ? 50 : 0),
      coinsEarned: Scoring.coinsForMatch(correct: _correct, won: won) +
          (isDailyReward ? 50 : 0),
      won: won,
      perfect: perfect,
      ratingDelta: ratingDelta,
      opponentName: opponentName,
      opponentScore: opponentScore,
      teamScore: teamScore,
      oppTeamScore: oppTeamScore,
      dailyReward: isDailyReward,
      newlyUnlocked: unlocked,
      tournamentOutcome: tournamentOutcome,
      onlineScores: onlineScores,
      onlineNames: onlineNames,
      onlineRoomCode: _cfg.isOnline ? _cfg.onlineRoomCode : null,
      onlineTeamScores: onlineTeamScores,
      onlineTeamByFxUid: onlineTeamByFxUid,
      log: List.of(_log),
    );
    context.pushReplacement('/results', extra: result);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _answersSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const FxScaffold(
        title: 'Loading…',
        showBack: true,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null || _questions.isEmpty) {
      return FxScaffold(
        title: _cfg.mode.label,
        showBack: true,
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'No questions available',
          message: _loadError ??
              'No questions match this category and difficulty. Try another combination.',
          actionLabel: 'Back to Play',
          onAction: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/play');
            }
          },
        ),
      );
    }
    final progress = (_index + (_answered ? 1 : 0)) / _questions.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmQuit(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_cfg.mode.label),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => _confirmQuit(context),
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B0B0D), Color(0xFF1A0508), Color(0xFF0B0B0D)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.white12,
                    color: FxTheme.crimson,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Q ${_index + 1}/${_questions.length}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('Score: $_score',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (_cfg.mode == GameMode.endless ||
                          _cfg.mode == GameMode.survival ||
                          _cfg.mode == GameMode.boss)
                        Text('Lives: $_lives/3',
                            style: const TextStyle(color: FxTheme.crimson)),
                      if (_secondsTotal > 0)
                        Text('Time: $_secondsLeft s',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color:
                                  _secondsLeft <= 3 ? Colors.red : Colors.white,
                            )),
                    ],
                  ),
                  if (_cfg.isOnline && _liveScores.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _onlineScoreboard(),
                  ],
                  if (_cfg.mode == GameMode.boss) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('Boss HP  '),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: _bossHp / 100,
                            backgroundColor: Colors.white12,
                            color: Colors.red,
                            minHeight: 10,
                          ),
                        ),
                        Text('  $_bossHp%'),
                      ],
                    ),
                  ],
                  if (_cfg.mode == GameMode.mystery) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Clues revealed: $_cluesRevealed/3 — answer now for x${_mysteryMultiplier.toStringAsFixed(0)} points',
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    if (_cluesRevealed < 3 && !_answered)
                      OutlinedButton(
                        onPressed: () => setState(() => _cluesRevealed += 1),
                        child: const Text('Reveal next clue'),
                      ),
                    for (var i = 0; i < _cluesRevealed; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Clue ${i + 1}: ${_q.clues[i]}',
                            style: const TextStyle(color: Colors.amber)),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(label: Text(_q.category)),
                              const SizedBox(width: 8),
                              Chip(label: Text(_q.difficulty.label)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _q.question,
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_cfg.mode == GameMode.confidence && !_answered) ...[
                    const Text('How confident are you?',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _confidenceChip('Low · x1', 1.0),
                        const SizedBox(width: 8),
                        _confidenceChip('Medium · x1.5', 1.5),
                        const SizedBox(width: 8),
                        _confidenceChip('High · x2', 2.0),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'No wagering: a wrong answer scores 0, it never takes points away.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ..._q.options.asMap().entries.map((entry) {
                    final i = entry.key;
                    final text = entry.value;
                    Color? bg;
                    if (_answered) {
                      if (i == _q.correctIndex) bg = Colors.green.shade800;
                      if (i == _selected && i != _q.correctIndex) {
                        bg = Colors.red.shade800;
                      }
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AnswerFeedback(
                        state: !_answered
                            ? null
                            : i == _q.correctIndex
                                ? true
                                : i == _selected
                                    ? false
                                    : null,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: bg ?? FxTheme.surface,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                vertical: 16, horizontal: 16),
                            alignment: Alignment.centerLeft,
                          ),
                          onPressed: _answered ? null : () => _answer(i),
                          child:
                              Text(text, style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                    );
                  }),
                  if (_answered && _cfg.mode == GameMode.learn) ...[
                    Card(
                      color: Colors.white10,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selected == _q.correctIndex
                                  ? 'Correct!'
                                  : _selected == -1
                                      ? 'No answer given. Correct answer: ${_q.correctAnswer}'
                                      : 'Not quite. Correct answer: ${_q.correctAnswer}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Text(_q.explanation),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            await ref
                                .read(appStateProvider)
                                .toggleBookmark(_q.id);
                            if (mounted) setState(() {});
                          },
                          icon: Icon(
                            ref.watch(appStateProvider).isBookmarked(_q.id)
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                          label: Text(
                            ref.watch(appStateProvider).isBookmarked(_q.id)
                                ? 'Bookmarked'
                                : 'Bookmark',
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: _next,
                          child: Text(
                            _index + 1 >= _questions.length
                                ? 'See results'
                                : 'Next question',
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_answered && _cfg.mode != GameMode.learn)
                    Center(
                      child: Text(
                        _selected == _q.correctIndex
                            ? 'Correct! +${_log.last.points} pts'
                            : _selected == -1
                                ? 'Time up! Answer: ${_q.correctAnswer}'
                                : 'Wrong. Answer: ${_q.correctAnswer}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (_cfg.mode == GameMode.daily &&
                      ref.watch(appStateProvider).dailyDoneToday)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Daily Challenge already completed today — you can still play, but the bonus reward is once per day.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _onlineScoreboard() {
    final myFxUid = ref.read(appStateProvider).profile.fxUid;
    final entries = _liveScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Card(
      color: Colors.white10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                const Text('Live scores:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                for (final e in entries)
                  Text(
                    '${_liveNames[e.key] ?? e.key}${e.key == myFxUid ? ' (you)' : ''}: ${e.value}',
                    style: TextStyle(
                      fontWeight: e.key == myFxUid
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: e.key == myFxUid ? Colors.amber : Colors.white,
                    ),
                  ),
              ],
            ),
            if (_isTeamRoom && _liveTeamScores.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Team A: ${_liveTeamScores['A'] ?? 0}  ·  Team B: ${_liveTeamScores['B'] ?? 0}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _confidenceChip(String label, double value) {
    final selected = _confidence == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: FxTheme.crimson,
      onSelected: (_) => setState(() {
        _confidence = value;
      }),
    );
  }

  Future<void> _confirmQuit(BuildContext context) async {
    if (_quitDialogOpen || !mounted) return;
    _quitDialogOpen = true;
    final bool? quit;
    try {
      quit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Quit this match?'),
          content: const Text('Your progress in this match will not be saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep playing'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Quit'),
            ),
          ],
        ),
      );
    } finally {
      _quitDialogOpen = false;
    }
    if (quit == true && context.mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/play');
      }
    }
  }
}
