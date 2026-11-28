import 'package:flutter_test/flutter_test.dart';

import 'package:fx_quiz_legends/core/services/match_sync_service.dart';

RoomPlayer _player(String fxUid, String team) =>
    RoomPlayer(fxUid: fxUid, name: fxUid, team: team);

RoomAnswer _answer(String fxUid, int points, {String kind = 'answer'}) =>
    RoomAnswer(
      docId: 'doc-$fxUid-$points',
      uid: 'uid-$fxUid',
      fxUid: fxUid,
      points: points,
      correct: points > 0,
      kind: kind,
    );

void main() {
  group('scoresByTeam', () {
    test('aggregates answers from two teams correctly', () {
      final players = [
        _player('FX-AAAA1111', 'A'),
        _player('FX-AAAA2222', 'A'),
        _player('FX-BBBB1111', 'B'),
        _player('FX-BBBB2222', 'B'),
      ];
      final answers = [
        _answer('FX-AAAA1111', 100),
        _answer('FX-AAAA1111', 150),
        _answer('FX-AAAA2222', 50),
        _answer('FX-BBBB1111', 200),
        _answer('FX-BBBB2222', 0),
        _answer('FX-BBBB2222', 120),
      ];
      final scores = scoresByTeam(answers, players);
      expect(scores['A'], 300);
      expect(scores['B'], 320);
    });

    test('ignores join markers and players with no team', () {
      final players = [
        _player('FX-AAAA1111', 'A'),
        _player('FX-XXXX9999', ''), // private-room player, no team
      ];
      final answers = [
        _answer('FX-AAAA1111', 100),
        _answer('FX-XXXX9999', 500),
        _answer('FX-AAAA1111', 0, kind: 'join'),
      ];
      final scores = scoresByTeam(answers, players);
      expect(scores['A'], 100);
      expect(scores['B'], 0);
    });

    test('empty answers score 0-0', () {
      final players = [_player('FX-AAAA1111', 'A')];
      expect(scoresByTeam([], players), {'A': 0, 'B': 0});
    });
  });

  group('nextTeamForJoin', () {
    test('first joiner goes to Team A, then alternates to 5v5', () {
      final players = <RoomPlayer>[];
      final assigned = <String>[];
      for (var i = 0; i < 10; i++) {
        final team = nextTeamForJoin(players);
        assigned.add(team);
        players.add(_player('FX-PLAYER$i', team));
      }
      expect(assigned, [
        'A', 'B', 'A', 'B', 'A',
        'B', 'A', 'B', 'A', 'B',
      ]);
      expect(players.where((p) => p.team == 'A').length, 5);
      expect(players.where((p) => p.team == 'B').length, 5);
    });

    test('joiner goes to the smaller team', () {
      final players = [
        _player('FX-AAAA1111', 'A'),
        _player('FX-AAAA2222', 'A'),
        _player('FX-BBBB1111', 'B'),
      ];
      expect(nextTeamForJoin(players), 'B');
    });
  });

  group('MatchState team rooms', () {
    test('fromRoomDoc parses teams, mode and helpers', () {
      final state = MatchState.fromRoomDoc('ABC123', {
        'status': 'lobby',
        'hostFxUid': 'FX-HOST1111',
        'hostUid': 'uid-host',
        'mode': 'Team Battle 5v5',
        'category': 'All',
        'maxPlayers': 10,
        'players': [
          {'fxUid': 'FX-HOST1111', 'name': 'Host', 'team': 'A'},
          {'fxUid': 'FX-GUEST11', 'name': 'Guest', 'team': 'B'},
        ],
        'currentQuestion': 0,
        'questionIds': <String>[],
      });
      expect(state.isTeamRoom, isTrue);
      expect(state.maxPlayers, 10);
      expect(state.playersInTeam('A').length, 1);
      expect(state.playersInTeam('B').length, 1);
      expect(state.teamOf('FX-GUEST11'), 'B');
      expect(state.teamOf('FX-UNKNOWN1'), '');
    });

    test('private rooms are not team rooms', () {
      final state = MatchState.fromRoomDoc('ABC123', {
        'status': 'lobby',
        'mode': 'Private Room',
        'maxPlayers': 10,
        'players': [
          {'fxUid': 'FX-HOST1111', 'name': 'Host'},
        ],
      });
      expect(state.isTeamRoom, isFalse);
      expect(state.teamOf('FX-HOST1111'), '');
    });

    test('RoomPlayer round-trips its team through JSON', () {
      const player = RoomPlayer(fxUid: 'FX-AAAA1111', name: 'A', team: 'B');
      final restored = RoomPlayer.fromJson(player.toJson());
      expect(restored.team, 'B');
      expect(restored.copyWith(team: 'A').team, 'A');
    });
  });
}
