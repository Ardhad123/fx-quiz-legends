import 'dart:math';

/// Pure scoring / XP / level / rating maths. No Flutter, no I/O —
/// fully unit-testable (see test/scoring_test.dart).
class Scoring {
  /// Points for one answer. Base 100, up to +50 time bonus for fast
  /// answers, +10 per current streak (capped at +50), then the
  /// difficulty multiplier. Wrong / timed-out answers score 0.
  /// [confidenceMultiplier] is 1.0 / 1.5 / 2.0 in Confidence Challenge,
  /// [mysteryMultiplier] 3.0 / 2.0 / 1.0 by clues revealed. No wagering:
  /// a wrong answer never subtracts points.
  static int pointsForAnswer({
    required bool correct,
    required double secondsRemaining,
    required double secondsTotal,
    required int streakBefore,
    required DifficultyMultiplier difficulty,
    double confidenceMultiplier = 1.0,
    double mysteryMultiplier = 1.0,
  }) {
    if (!correct) return 0;
    final timeBonus = (secondsRemaining / secondsTotal).clamp(0.0, 1.0) * 50;
    final streakBonus = min(streakBefore, 5) * 10;
    final raw = (100 + timeBonus + streakBonus) *
        difficulty.multiplier *
        confidenceMultiplier *
        mysteryMultiplier;
    return raw.round();
  }

  /// XP earned from a finished match: 1 XP per 10 points, +10 for
  /// completing, +15 for a perfect score (PRD §11 provisional values).
  static int xpForMatch({required int score, required bool perfect}) {
    var xp = score ~/ 10 + 10;
    if (perfect) xp += 15;
    return xp;
  }

  /// Coins earned: 5 per correct answer + 20 for a win.
  static int coinsForMatch({required int correct, required bool won}) {
    return correct * 5 + (won ? 20 : 0);
  }

  /// XP needed to go from level [level] to level+1:
  /// ceil(100 * L^1.35) (PRD §11 provisional formula).
  static int xpRequiredForLevel(int level) {
    return (100 * pow(level, 1.35)).ceil();
  }

  /// Level derived from lifetime XP (level 1 starts at 0 XP).
  static int levelForXp(int totalXp) {
    var level = 1;
    var remaining = totalXp;
    while (remaining >= xpRequiredForLevel(level)) {
      remaining -= xpRequiredForLevel(level);
      level++;
    }
    return level;
  }

  /// XP already banked inside the current level.
  static int xpIntoCurrentLevel(int totalXp) {
    var level = 1;
    var remaining = totalXp;
    while (remaining >= xpRequiredForLevel(level)) {
      remaining -= xpRequiredForLevel(level);
      level++;
    }
    return remaining;
  }

  /// Rating change for a ranked match: +/- up to 32 by score share.
  static int ratingDelta({required int myScore, required int oppScore}) {
    if (myScore == oppScore) return 0;
    final diff = (myScore - oppScore).abs();
    final magnitude = 8 + (diff ~/ 25).clamp(0, 24);
    return myScore > oppScore ? magnitude : -magnitude;
  }

  /// Bronze → Legend ladder from the local rating (starts at 1000).
  static String rankForRating(int rating) {
    if (rating >= 1850) return 'Legend';
    if (rating >= 1700) return 'Master';
    if (rating >= 1550) return 'Diamond';
    if (rating >= 1400) return 'Platinum';
    if (rating >= 1250) return 'Gold';
    if (rating >= 1100) return 'Silver';
    return 'Bronze';
  }
}

/// Difficulty multiplier without importing the Question model
/// (keeps this file dependency-free for tests).
class DifficultyMultiplier {
  const DifficultyMultiplier(this.multiplier);
  final double multiplier;

  static const easy = DifficultyMultiplier(1.0);
  static const medium = DifficultyMultiplier(1.25);
  static const hard = DifficultyMultiplier(1.5);
  static const expert = DifficultyMultiplier(2.0);
}
