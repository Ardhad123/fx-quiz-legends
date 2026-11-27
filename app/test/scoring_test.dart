import 'package:flutter_test/flutter_test.dart';

import 'package:fx_quiz_legends/core/game/scoring.dart';

void main() {
  group('pointsForAnswer', () {
    test('wrong answer scores 0 and never subtracts', () {
      expect(
        Scoring.pointsForAnswer(
          correct: false,
          secondsRemaining: 9,
          secondsTotal: 10,
          streakBefore: 5,
          difficulty: DifficultyMultiplier.expert,
          confidenceMultiplier: 2.0,
        ),
        0,
      );
    });

    test('fast correct easy answer beats slow one', () {
      final fast = Scoring.pointsForAnswer(
        correct: true,
        secondsRemaining: 9,
        secondsTotal: 10,
        streakBefore: 0,
        difficulty: DifficultyMultiplier.easy,
      );
      final slow = Scoring.pointsForAnswer(
        correct: true,
        secondsRemaining: 1,
        secondsTotal: 10,
        streakBefore: 0,
        difficulty: DifficultyMultiplier.easy,
      );
      expect(fast, greaterThan(slow));
      expect(fast, 145); // 100 + 45 time bonus
      expect(slow, 105); // 100 + 5 time bonus
    });

    test('expert multiplier doubles the base', () {
      final easy = Scoring.pointsForAnswer(
        correct: true,
        secondsRemaining: 0,
        secondsTotal: 10,
        streakBefore: 0,
        difficulty: DifficultyMultiplier.easy,
      );
      final expert = Scoring.pointsForAnswer(
        correct: true,
        secondsRemaining: 0,
        secondsTotal: 10,
        streakBefore: 0,
        difficulty: DifficultyMultiplier.expert,
      );
      expect(easy, 100);
      expect(expert, 200);
    });

    test('streak bonus caps at 5 streaks', () {
      final capped = Scoring.pointsForAnswer(
        correct: true,
        secondsRemaining: 0,
        secondsTotal: 10,
        streakBefore: 9,
        difficulty: DifficultyMultiplier.easy,
      );
      expect(capped, 150); // 100 + 50 streak cap
    });
  });

  group('XP and levels', () {
    test('xpForMatch adds completion and perfect bonuses', () {
      expect(Scoring.xpForMatch(score: 1000, perfect: false), 110);
      expect(Scoring.xpForMatch(score: 1000, perfect: true), 125);
    });

    test('level 1 needs 100 XP, level grows with XP', () {
      expect(Scoring.xpRequiredForLevel(1), 100);
      expect(Scoring.levelForXp(0), 1);
      expect(Scoring.levelForXp(99), 1);
      expect(Scoring.levelForXp(100), 2);
      expect(Scoring.levelForXp(1000), greaterThan(2));
    });

    test('coins: 5 per correct plus 20 for a win', () {
      expect(Scoring.coinsForMatch(correct: 8, won: true), 60);
      expect(Scoring.coinsForMatch(correct: 8, won: false), 40);
    });
  });

  group('ranked rating', () {
    test('win gains rating, loss loses it, draw is 0', () {
      expect(Scoring.ratingDelta(myScore: 900, oppScore: 500), greaterThan(0));
      expect(Scoring.ratingDelta(myScore: 500, oppScore: 900), lessThan(0));
      expect(Scoring.ratingDelta(myScore: 700, oppScore: 700), 0);
    });

    test('rank ladder Bronze to Legend', () {
      expect(Scoring.rankForRating(1000), 'Bronze');
      expect(Scoring.rankForRating(1100), 'Silver');
      expect(Scoring.rankForRating(1250), 'Gold');
      expect(Scoring.rankForRating(1400), 'Platinum');
      expect(Scoring.rankForRating(1550), 'Diamond');
      expect(Scoring.rankForRating(1700), 'Master');
      expect(Scoring.rankForRating(1850), 'Legend');
      expect(Scoring.rankForRating(3000), 'Legend');
    });
  });
}
