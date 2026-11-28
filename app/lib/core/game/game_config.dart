import 'package:fx_quiz_legends/core/game/scoring.dart';
import 'package:fx_quiz_legends/core/models/question.dart';

/// One configuration object drives the single GameScreen for every
/// mode, so scoring/timer/results stay consistent.
enum GameMode {
  classic,
  blitz,
  endless,
  survival,
  daily,
  learn,
  boss,
  confidence,
  mystery,
  ranked,
  private,
  team,
  tournament,
}

extension GameModeInfo on GameMode {
  String get label => switch (this) {
        GameMode.classic => 'Classic',
        GameMode.blitz => 'Blitz',
        GameMode.endless => 'Endless',
        GameMode.survival => 'Survival',
        GameMode.daily => 'Daily Challenge',
        GameMode.learn => 'Learn Mode',
        GameMode.boss => 'Boss Battle',
        GameMode.confidence => 'Confidence Challenge',
        GameMode.mystery => 'Mystery Challenge',
        GameMode.ranked => 'Ranked Arena',
        GameMode.private => 'Private Room',
        GameMode.team => 'Team Battle 5v5',
        GameMode.tournament => 'Tournament',
      };

  String get description => switch (this) {
        GameMode.classic =>
          '10 questions, 10 seconds each. Pick a category and difficulty.',
        GameMode.blitz =>
          'Fast-fire: 10 questions, only 5 seconds each. Same scoring, half the time.',
        GameMode.endless =>
          'Keep answering until you get 3 wrong. How far can you go?',
        GameMode.survival =>
          'You have 3 lives. Each wrong answer costs a life. Survive as long as you can.',
        GameMode.daily =>
          'One 10-question set per day, same for every player on this device. Complete it once for a bonus reward.',
        GameMode.learn =>
          'No timer pressure. See the explanation after every answer, bookmark questions, and revise what you missed.',
        GameMode.boss =>
          'Face the Horror & Mystery boss. Every correct answer damages the boss — defeat it before it defeats you (3 wrong answers).',
        GameMode.confidence =>
          'Before each answer, pick your confidence: Low (x1), Medium (x1.5) or High (x2). No wagering — a wrong answer scores 0, it never takes points away.',
        GameMode.mystery =>
          'Clues are revealed one at a time. Answer after 1 clue for x3 points, after 2 clues for x2, after 3 clues for x1.',
        GameMode.ranked =>
          '10 questions against a local bot opponent. Win to gain rating, lose to drop it. Bronze to Legend ladder.',
        GameMode.private =>
          'Play a private room match. Pass-and-play with a friend on this device, or face a clearly-labelled local bot.',
        GameMode.team =>
          'Team Battle 5v5 — online rooms play 5v5 with real players, your answers count for your team. Offline play is simulated locally with bots.',
        GameMode.tournament =>
          'Single-elimination bracket of 16. Beat local bot opponents round by round to become champion.',
      };

  /// Seconds per question (0 = no timer, Learn Mode).
  int get secondsPerQuestion => switch (this) {
        GameMode.blitz => 5,
        GameMode.learn => 0,
        _ => 10,
      };

  bool get isCompetitive => switch (this) {
        GameMode.ranked ||
        GameMode.private ||
        GameMode.team ||
        GameMode.tournament =>
          true,
        _ => false,
      };
}

class GameConfig {
  const GameConfig({
    required this.mode,
    this.category = 'All',
    this.difficulty = Difficulty.random,
    this.roomCode,
    this.vsBotName,
    this.passAndPlay = false,
    this.isOnline = false,
    this.matchId,
  });

  final GameMode mode;
  final String category;
  final Difficulty difficulty;
  final String? roomCode;
  final String? vsBotName;
  final bool passAndPlay;

  /// Online private room: true only for a Firestore-synced room
  /// match. Offline modes must leave this false — every online code
  /// path in GameScreen/ResultsScreen is gated on it.
  final bool isOnline;

  /// Online room code (= the Firestore room doc id). Defaults to
  /// [roomCode] when not given.
  final String? matchId;

  /// The room code for an online match, if any.
  String? get onlineRoomCode => matchId ?? roomCode;

  int get questionCount => switch (mode) {
        GameMode.endless || GameMode.survival => 30,
        _ => 10,
      };

  DifficultyMultiplier get difficultyMultiplier => switch (difficulty) {
        Difficulty.easy => DifficultyMultiplier.easy,
        Difficulty.medium => DifficultyMultiplier.medium,
        Difficulty.hard => DifficultyMultiplier.hard,
        Difficulty.expert => DifficultyMultiplier.expert,
        Difficulty.random => DifficultyMultiplier.medium,
      };
}
