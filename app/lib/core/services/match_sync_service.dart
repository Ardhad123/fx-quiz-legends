/// Abstraction for multiplayer state sync (DECISIONS.md §3).
/// Firestore implementation: [FirestoreMatchSyncService]
/// (lib/core/services/firestore_match_sync_service.dart).
/// If the Phase 3 load test fails, swap the implementation for
/// Realtime Database / WebSocket on Cloud Run — callers do not change.
///
/// Deployed Firestore rules shape this API (see firestore.rules):
/// room docs are host-only for writes, so a non-host player joins by
/// writing a join-marker doc in the room's answers subcollection and
/// the host adopts them into the room's players array. Each player
/// writes only their own answer docs, id `{authUid}_{questionIndex}`.
/// Live scores are computed from the answers stream, never written
/// into the room doc by non-hosts.

/// One player in a room lobby / match.
///
/// [team] is 'A' or 'B' in a Team Battle 5v5 room (host-assigned on
/// join, auto-balanced by join order — see [nextTeamForJoin]); '' for
/// private rooms, which have no teams.
class RoomPlayer {
  const RoomPlayer({
    required this.fxUid,
    required this.name,
    this.score = 0,
    this.ready = false,
    this.team = '',
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> j) => RoomPlayer(
        fxUid: j['fxUid']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Player',
        score: (j['score'] as num?)?.toInt() ?? 0,
        ready: j['ready'] as bool? ?? false,
        team: j['team']?.toString() ?? '',
      );

  final String fxUid;
  final String name;
  final int score;
  final bool ready;
  final String team;

  bool get isTeamA => team == 'A';
  bool get isTeamB => team == 'B';
  bool get hasTeam => team == 'A' || team == 'B';

  Map<String, dynamic> toJson() => {
        'fxUid': fxUid,
        'name': name,
        'score': score,
        'ready': ready,
        'team': team,
      };

  RoomPlayer copyWith({String? team, bool? ready, int? score}) => RoomPlayer(
        fxUid: fxUid,
        name: name,
        score: score ?? this.score,
        ready: ready ?? this.ready,
        team: team ?? this.team,
      );
}

/// Team assignment for a joiner, by join order: the team with fewer
/// players gets the joiner; a tie goes to Team A. Pure — unit-tested.
String nextTeamForJoin(List<RoomPlayer> players) {
  final a = players.where((p) => p.team == 'A').length;
  final b = players.where((p) => p.team == 'B').length;
  return a <= b ? 'A' : 'B';
}

/// Sums points per team ('A' / 'B') from submitted answers, using the
/// room's player list for the fxUid -> team mapping. Answers from a
/// player with no team (private rooms, or a stale entry) are ignored.
/// Pure — unit-tested.
Map<String, int> scoresByTeam(
  List<RoomAnswer> answers,
  List<RoomPlayer> players,
) {
  final teamOf = <String, String>{
    for (final p in players)
      if (p.hasTeam) p.fxUid: p.team,
  };
  final scores = <String, int>{'A': 0, 'B': 0};
  for (final a in answers) {
    if (a.kind != 'answer') continue;
    final team = teamOf[a.fxUid];
    if (team == null) continue;
    scores[team] = (scores[team] ?? 0) + a.points;
  }
  return scores;
}

/// One doc in `rooms/{code}/answers/{answerId}`.
/// `kind` is 'answer' for a submitted answer and 'join' for the
/// join-marker a non-host player writes so the host can adopt them
/// (doc id `{authUid}_join`).
class RoomAnswer {
  const RoomAnswer({
    required this.docId,
    required this.uid,
    required this.fxUid,
    this.displayName = '',
    this.questionId = '',
    this.answerIndex = -1,
    this.correct = false,
    this.points = 0,
    this.kind = 'answer',
  });

  factory RoomAnswer.fromDoc(
      String docId, Map<String, dynamic> data) {
    return RoomAnswer(
      docId: docId,
      uid: data['uid']?.toString() ?? '',
      fxUid: data['fxUid']?.toString() ?? '',
      displayName: data['displayName']?.toString() ?? '',
      questionId: data['questionId']?.toString() ?? '',
      answerIndex: (data['answerIndex'] as num?)?.toInt() ?? -1,
      correct: data['correct'] as bool? ?? false,
      points: (data['points'] as num?)?.toInt() ?? 0,
      kind: data['kind']?.toString() ?? 'answer',
    );
  }

  final String docId;
  final String uid;
  final String fxUid;
  final String displayName;
  final String questionId;
  final int answerIndex;
  final bool correct;
  final int points;
  final String kind;
}

/// State of one online room, from its Firestore doc.
class MatchState {
  const MatchState({
    required this.matchId,
    required this.status,
    this.hostFxUid = '',
    this.hostUid = '',
    this.mode = 'Private Room',
    this.category = 'All',
    this.maxPlayers = 10,
    this.players = const [],
    this.currentQuestion = 0,
    this.questionIds = const [],
    this.scores = const {},
    this.teamScores = const {'A': 0, 'B': 0},
    this.exists = true,
  });

  /// The room doc does not exist (never created, or the host closed
  /// it). Callers treat this as "room not found / host left".
  factory MatchState.notFound(String matchId) =>
      MatchState(matchId: matchId, status: 'not-found', exists: false);

  factory MatchState.fromRoomDoc(
      String code, Map<String, dynamic> data) {
    final rawPlayers = data['players'] as List<dynamic>? ?? [];
    final players = rawPlayers
        .whereType<Map>()
        .map((m) =>
            RoomPlayer.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final rawIds = data['questionIds'] as List<dynamic>? ?? [];
    return MatchState(
      matchId: code,
      status: data['status']?.toString() ?? 'lobby',
      hostFxUid: data['hostFxUid']?.toString() ?? '',
      hostUid: data['hostUid']?.toString() ?? '',
      mode: data['mode']?.toString() ?? 'Private Room',
      category: data['category']?.toString() ?? 'All',
      maxPlayers: (data['maxPlayers'] as num?)?.toInt() ?? 10,
      players: players,
      currentQuestion: (data['currentQuestion'] as num?)?.toInt() ?? 0,
      questionIds: rawIds.map((e) => e.toString()).toList(),
      scores: {
        for (final p in players) p.fxUid: p.score,
      },
      teamScores: _teamScoresFromDoc(data),
    );
  }

  /// Team totals stored on the room doc when the host writes them
  /// (currently computed live from the answers stream instead — see
  /// [scoresByTeam] — so a doc without them reads as 0/0).
  static Map<String, int> _teamScoresFromDoc(Map<String, dynamic> data) {
    final raw = data['teamScores'];
    if (raw is Map) {
      return {
        'A': (raw['A'] as num?)?.toInt() ?? 0,
        'B': (raw['B'] as num?)?.toInt() ?? 0,
      };
    }
    return const {'A': 0, 'B': 0};
  }

  final String matchId;
  final String status; // lobby | playing | finished | not-found
  final String hostFxUid;
  final String hostUid;
  final String mode;
  final String category;
  final int maxPlayers;
  final List<RoomPlayer> players;
  final int currentQuestion;
  final List<String> questionIds;
  final Map<String, int> scores;

  /// Team totals ('A' / 'B') as stored on the room doc, if any.
  /// Live totals are computed from the answers stream instead — see
  /// [scoresByTeam] — so prefer that during play.
  final Map<String, int> teamScores;
  final bool exists;

  bool get isLobby => status == 'lobby';
  bool get isPlaying => status == 'playing';
  bool get isFinished => status == 'finished';

  /// True for a Team Battle 5v5 room (mode 'Team Battle 5v5').
  bool get isTeamRoom => mode == 'Team Battle 5v5';

  /// Players on one team ('A' or 'B'), in join order.
  List<RoomPlayer> playersInTeam(String team) =>
      players.where((p) => p.team == team).toList(growable: false);

  /// The team ('A' / 'B') of [fxUid] in this room, or '' when the
  /// player has no team (private room / not in the room).
  String teamOf(String fxUid) {
    for (final p in players) {
      if (p.fxUid == fxUid) return p.team;
    }
    return '';
  }
}

abstract class MatchSyncService {
  Stream<MatchState> watchMatch(String matchId);
  Future<void> submitAnswer({
    required String matchId,
    required String playerId,
    required String questionId,
    required int answerIndex,
  });
}
