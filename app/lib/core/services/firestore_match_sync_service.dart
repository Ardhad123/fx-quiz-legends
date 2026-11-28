import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/services/match_sync_service.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/firebase_options.dart';

/// User-facing error from a room operation. [message] is short and
/// safe to show in a snackbar as-is.
class RoomException implements Exception {
  const RoomException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Firestore implementation of [MatchSyncService] for online private
/// rooms. Works strictly within the deployed firestore.rules:
///
/// * Room docs (`rooms/{code}`): only the host may create/update/
///   delete. A non-host player therefore NEVER writes the room doc.
/// * Join: the joiner writes a join-marker doc
///   `rooms/{code}/answers/{authUid}_join`
///   ({uid, fxUid, displayName, kind: 'join'}). The host listens to
///   the answers subcollection and adopts joiners into the room's
///   players array (a host-only update, allowed for the host).
/// * Answers: each player writes their own doc
///   `rooms/{code}/answers/{authUid}_{questionIndex}`
///   ({uid, fxUid, questionId, answerIndex, correct, points}).
///   Live scores are summed from the answers stream — never written
///   into the room doc by non-hosts.
/// * Room docs expire 2 hours after creation (expiresAt field).
class FirestoreMatchSyncService implements MatchSyncService {
  FirestoreMatchSyncService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _injectedFirestore = firestore,
        _injectedAuth = auth;

  /// Shared instance for screens. Cheap to construct; Firebase is
  /// only touched lazily inside each method, so building this before
  /// Firebase is initialised is safe.
  static final FirestoreMatchSyncService instance =
      FirestoreMatchSyncService();

  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuth? _injectedAuth;

  FirebaseFirestore get _db =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  static const String _rooms = 'rooms';
  static const String _answers = 'answers';

  /// Makes sure a Firebase app exists (main.dart does not initialise
  /// Firebase yet). Returns false when Firebase cannot be initialised
  /// on this platform — e.g. Linux, where firebase_core has no
  /// support and DefaultFirebaseOptions throws.
  Future<bool> ensureAvailable() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// True only when Firebase is usable AND a user is signed in.
  /// Never throws — safe to call from build methods.
  bool get isSignedIn {
    try {
      return Firebase.apps.isNotEmpty && _auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// The signed-in Firebase Auth uid, or null. Never throws.
  String? get authUid {
    try {
      return _auth.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Throws [RoomException] unless Firebase is available and a user
  /// is signed in. Returns the auth uid.
  Future<String> _requireUid() async {
    final ok = await ensureAvailable();
    if (!ok) {
      throw const RoomException(
          'Online rooms are unavailable on this device.');
    }
    final uid = authUid;
    if (uid == null) {
      throw const RoomException('Sign in with Google first.');
    }
    return uid;
  }

  String _newCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  CollectionReference<Map<String, dynamic>> get _roomsRef =>
      _db.collection(_rooms);

  DocumentReference<Map<String, dynamic>> _roomDoc(String code) =>
      _roomsRef.doc(code);

  CollectionReference<Map<String, dynamic>> _answersRef(String code) =>
      _roomDoc(code).collection(_answers);

  // ---- MatchSyncService (abstract) -----------------------------------

  @override
  Stream<MatchState> watchMatch(String matchId) => watchRoom(matchId);

  @override
  Future<void> submitAnswer({
    required String matchId,
    required String playerId,
    required String questionId,
    required int answerIndex,
  }) async {
    // Minimal Phase-0 contract: no correctness or points are known
    // here, so only the raw pick is stored (no correct/points fields,
    // so it never pollutes the scored totals). Online play uses
    // submitOnlineAnswer, which carries the scored result.
    final uid = await _requireUid();
    await _answersRef(matchId).doc('${uid}_$questionId').set(
      {
        'uid': uid,
        'fxUid': playerId,
        'questionId': questionId,
        'answerIndex': answerIndex,
        'kind': 'answer',
        'createdAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  // ---- Rooms ----------------------------------------------------------

  /// Live stream of one room doc. Emits a `not-found` state when the
  /// doc does not exist (never created, or the host closed it).
  Stream<MatchState> watchRoom(String code) async* {
    final ok = await ensureAvailable();
    if (!ok) {
      throw const RoomException(
          'Online rooms are unavailable on this device.');
    }
    yield* _roomDoc(code).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) {
        return MatchState.notFound(code);
      }
      return MatchState.fromRoomDoc(code, snap.data()!);
    });
  }

  /// One-shot read of a room doc. Returns null when it does not exist.
  Future<MatchState?> getRoom(String code) async {
    await _requireUid();
    final snap = await _roomDoc(code).get();
    if (!snap.exists || snap.data() == null) return null;
    return MatchState.fromRoomDoc(code, snap.data()!);
  }

  /// Creates a lobby room as host. Returns the 6-character code.
  /// The host is the first player in the room. For a Team Battle 5v5
  /// room pass [mode] 'Team Battle 5v5' (maxPlayers 10, teamSize 5);
  /// the host is assigned Team A. Private rooms keep mode
  /// 'Private Room' and no teams.
  Future<String> createRoom({
    required String hostFxUid,
    required String displayName,
    String category = 'All',
    int maxPlayers = 10,
    String mode = 'Private Room',
  }) async {
    final uid = await _requireUid();
    final code = _newCode();
    final now = DateTime.now();
    final isTeam = mode == 'Team Battle 5v5';
    final effectiveMax = isTeam ? 10 : maxPlayers;
    await _roomDoc(code).set({
      'code': code,
      'hostFxUid': hostFxUid,
      'hostUid': uid,
      'status': 'lobby',
      'mode': mode,
      'category': category,
      'maxPlayers': effectiveMax,
      'teamSize': isTeam ? 5 : null,
      'players': [
        RoomPlayer(
          fxUid: hostFxUid,
          name: displayName,
          ready: true,
          team: isTeam ? 'A' : '',
        ).toJson(),
      ],
      'currentQuestion': 0,
      'questionIds': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(now.add(const Duration(hours: 2))),
    });
    return code;
  }

  /// Joins a lobby by writing a join-marker doc. The host adopts the
  /// player into the room's players array from its join listener.
  /// Throws [RoomException] when the room does not exist, has already
  /// started, or is full.
  Future<void> joinRoom(
    String code, {
    required String fxUid,
    required String displayName,
  }) async {
    final uid = await _requireUid();
    final snap = await _roomDoc(code).get();
    if (!snap.exists || snap.data() == null) {
      throw const RoomException(
          'No room with that code. Check the code and try again.');
    }
    final data = snap.data()!;
    if (data['status']?.toString() != 'lobby') {
      throw const RoomException('That room has already started.');
    }
    final players = (data['players'] as List<dynamic>? ?? []);
    final maxPlayers = (data['maxPlayers'] as num?)?.toInt() ?? 10;
    final alreadyIn =
        players.any((p) => (p as Map)['fxUid']?.toString() == fxUid);
    if (!alreadyIn && players.length >= maxPlayers) {
      throw const RoomException('That room is full.');
    }
    await _answersRef(code).doc('${uid}_join').set(
      {
        'uid': uid,
        'fxUid': fxUid,
        'displayName': displayName,
        'kind': 'join',
        'createdAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Host only: assigns [team] ('A' | 'B') to [fxUid] in a team room.
  /// Rewrites the room's players array with that player's team set —
  /// a host-only room-doc write, allowed by firestore.rules (only the
  /// host may update a room doc), so no rules change is needed.
  /// No-op when the player is not in the room.
  Future<void> assignTeam(String code, String fxUid, String team) async {
    assert(team == 'A' || team == 'B');
    await _requireUid();
    final snap = await _roomDoc(code).get();
    if (!snap.exists || snap.data() == null) return;
    final room = MatchState.fromRoomDoc(code, snap.data()!);
    if (!room.isTeamRoom) return;
    var changed = false;
    final players = room.players.map((p) {
      if (p.fxUid == fxUid && p.team != team) {
        changed = true;
        return p.copyWith(team: team);
      }
      return p;
    }).toList();
    if (!changed) return;
    await _roomDoc(code).update({
      'players': players.map((p) => p.toJson()).toList(),
    });
  }

  /// Host only: adds a player (adopted from their join marker) to the
  /// room's players array.
  Future<void> addPlayerToRoom(String code, RoomPlayer player) async {
    await _requireUid();
    await _roomDoc(code).update({
      'players': FieldValue.arrayUnion([player.toJson()]),
    });
  }

  /// Host only: removes a player who left the lobby from the room's
  /// players array.
  Future<void> removePlayerFromRoom(
      String code, RoomPlayer player) async {
    await _requireUid();
    await _roomDoc(code).update({
      'players': FieldValue.arrayRemove([player.toJson()]),
    });
  }

  /// Host only: picks the match questions from the local question
  /// bank (same category/count as a normal private match), writes
  /// them to the room and flips it to 'playing'. Returns the ids.
  Future<List<String>> startMatch({
    required String code,
    required QuestionRepository repo,
    String category = 'All',
    Difficulty? difficulty,
    int count = 10,
  }) async {
    await _requireUid();
    final questions = repo.randomSelection(
      category: category == 'All' ? null : category,
      difficulty: difficulty,
      count: count,
    );
    final ids = questions.map((q) => q.id).toList();
    await _roomDoc(code).update({
      'questionIds': ids,
      'status': 'playing',
      'currentQuestion': 0,
    });
    return ids;
  }

  /// Host only: moves the room to the next question index.
  Future<void> advanceQuestion(String code, int nextIndex) async {
    await _requireUid();
    await _roomDoc(code).update({'currentQuestion': nextIndex});
  }

  /// Host only: marks the room finished.
  Future<void> finishMatch(String code) async {
    await _requireUid();
    await _roomDoc(code).update({'status': 'finished'});
  }

  /// Host only: deletes the room. Everyone listening sees the
  /// `not-found` state ("host left").
  Future<void> deleteRoom(String code) async {
    await _requireUid();
    await _roomDoc(code).delete();
  }

  /// A non-host player leaving the lobby: deletes their own join
  /// marker (allowed by the rules — it is their own doc). The host
  /// prunes them from the players array from its join listener.
  /// Never throws: leaving must always work.
  Future<void> leaveRoom(String code) async {
    try {
      final uid = authUid;
      if (uid == null) return;
      await _answersRef(code).doc('${uid}_join').delete();
    } catch (_) {
      // Best effort only.
    }
  }

  // ---- Answers ---------------------------------------------------------

  /// Live stream of submitted answers (kind == 'answer') for a room.
  Stream<List<RoomAnswer>> watchAnswers(String code) async* {
    final ok = await ensureAvailable();
    if (!ok) {
      throw const RoomException(
          'Online rooms are unavailable on this device.');
    }
    yield* _answersRef(code).snapshots().map((snap) => snap.docs
        .map((d) => RoomAnswer.fromDoc(d.id, d.data()))
        .where((a) => a.kind == 'answer')
        .toList());
  }

  /// Live stream of join markers (kind == 'join') for a room. The
  /// host listens to this to adopt players into the lobby.
  Stream<List<RoomAnswer>> watchJoins(String code) async* {
    final ok = await ensureAvailable();
    if (!ok) {
      throw const RoomException(
          'Online rooms are unavailable on this device.');
    }
    yield* _answersRef(code)
        .where('kind', isEqualTo: 'join')
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => RoomAnswer.fromDoc(d.id, d.data())).toList());
  }

  /// One-shot read of all submitted answers for a room.
  Future<List<RoomAnswer>> fetchAnswers(String code) async {
    await _requireUid();
    final snap = await _answersRef(code).get();
    return snap.docs
        .map((d) => RoomAnswer.fromDoc(d.id, d.data()))
        .where((a) => a.kind == 'answer')
        .toList();
  }

  /// Submits one scored answer as your own doc
  /// `{authUid}_{questionIndex}`. Safe to call again for the same
  /// question (merge write overwrites your own doc).
  Future<void> submitOnlineAnswer({
    required String code,
    required int questionIndex,
    required String questionId,
    required int answerIndex,
    required bool correct,
    required int points,
    required String fxUid,
  }) async {
    final uid = await _requireUid();
    await _answersRef(code).doc('${uid}_$questionIndex').set(
      {
        'uid': uid,
        'fxUid': fxUid,
        'questionId': questionId,
        'answerIndex': answerIndex,
        'correct': correct,
        'points': points,
        'kind': 'answer',
        'createdAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Sums points per FX UID from submitted answers.
  static Map<String, int> scoresFromAnswers(List<RoomAnswer> answers) {
    final scores = <String, int>{};
    for (final a in answers) {
      if (a.kind != 'answer') continue;
      scores[a.fxUid] = (scores[a.fxUid] ?? 0) + a.points;
    }
    return scores;
  }

  /// Sums points per team ('A' / 'B') from submitted answers, using
  /// the room's player list for the fxUid -> team mapping. Mirrors the
  /// pure top-level [scoresByTeam] in match_sync_service.dart (kept
  /// as a static here so room callers need only this class); answers
  /// from a player with no team are ignored.
  static Map<String, int> scoresByTeam(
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
}
