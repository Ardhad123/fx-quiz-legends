import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';

/// In-memory local tournament bracket (16 players, single elimination).
/// The player is one slot; the other 15 are clearly-labelled local bots.
/// Other bots' matches are decided by a seeded random draw when a round
/// is played. This is a local simulation only — there is no online
/// tournament in this build.
class TournamentSession extends ChangeNotifier {
  TournamentSession._();
  static final TournamentSession instance = TournamentSession._();

  List<String> players = [];
  List<String> roundWinners = [];
  int round =
      1; // 1 = Round of 16, 2 = Quarter-final, 3 = Semi-final, 4 = Final
  String? champion;
  String? playerName;
  bool started = false;

  String get roundLabel => switch (round) {
        1 => 'Round of 16',
        2 => 'Quarter-final',
        3 => 'Semi-final',
        _ => 'Final',
      };

  int get playersInRound => switch (round) {
        1 => 16,
        2 => 8,
        3 => 4,
        _ => 2,
      };

  void start(String playerDisplayName) {
    final bots = kLocalBots.map((b) => '${b.name} (Bot)').toList();
    final extraBots = [
      'QuizBot Ash (Bot)',
      'QuizBot Ivy (Bot)',
      'QuizBot Max (Bot)',
      'QuizBot Zoe (Bot)',
      'QuizBot Kai (Bot)',
      'QuizBot Eve (Bot)',
      'QuizBot Leo (Bot)',
      'QuizBot Ana (Bot)',
      'QuizBot Sam (Bot)',
    ];
    final all = <String>[playerDisplayName, ...bots, ...extraBots];
    all.shuffle(Random());
    players = all;
    roundWinners = [];
    round = 1;
    champion = null;
    playerName = playerDisplayName;
    started = true;
    notifyListeners();
  }

  /// Called after the player finishes their match in this round.
  /// [playerWon] decides whether the player advances; the other
  /// pairings in the round are drawn randomly. Returns true if the
  /// player is champion.
  bool resolveRound({required bool playerWon}) {
    if (!started) return false;
    final rng = Random();
    final current = round == 1 ? players : roundWinners;
    final winners = <String>[];
    for (var i = 0; i < current.length; i += 2) {
      final a = current[i];
      final b = current[i + 1];
      if (a == playerName || b == playerName) {
        winners.add(playerWon ? playerName! : (a == playerName ? b : a));
      } else {
        winners.add(rng.nextBool() ? a : b);
      }
    }
    roundWinners = winners;
    if (round == 4) {
      champion = winners.first;
      notifyListeners();
      return champion == playerName;
    }
    round++;
    notifyListeners();
    return false;
  }

  void reset() {
    players = [];
    roundWinners = [];
    round = 1;
    champion = null;
    started = false;
    notifyListeners();
  }

  List<String> get currentPairings => round == 1 ? players : roundWinners;
}
