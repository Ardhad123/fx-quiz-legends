/// Abstraction for multiplayer state sync (DECISIONS.md §3).
/// Phase 0/3 implementation: Firestore. If the Phase 3 load test fails,
/// swap this implementation for Realtime Database / WebSocket on
/// Cloud Run — callers do not change.
abstract class MatchSyncService {
  Stream<MatchState> watchMatch(String matchId);
  Future<void> submitAnswer({
    required String matchId,
    required String playerId,
    required String questionId,
    required int answerIndex,
  });
}

/// Minimal state shape for Phase 0. Expanded in Phase 3.
class MatchState {
  const MatchState({required this.matchId, required this.status});
  final String matchId;
  final String status;
}
