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
class RoomPlayer {
  const RoomPlayer({
    required this.fxUid,
    required this.name,
    this.score = 0,
    this.ready = false,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> j) => RoomPlayer(
        fxUid: j['fxUid']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Player',
        score: (j['score'] as num?)?.toInt() ?? 0,
        ready: j['ready'] as bool? ?? false,
      );

  final String fxUid;
  final String name;
  final int score;
  final bool ready;

  Map<String, dynamic> toJson() => {
        'fxUid': fxUid,
        'name': name,
        'score': score,
        'ready': ready,
      };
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
    );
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
  final bool exists;

  bool get isLobby => status == 'lobby';
  bool get isPlaying => status == 'playing';
  bool get isFinished => status == 'finished';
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
