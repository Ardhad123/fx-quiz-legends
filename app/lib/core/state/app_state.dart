import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fx_quiz_legends/core/firebase_status.dart';
import 'package:fx_quiz_legends/core/game/scoring.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/services/auth_service.dart';
import 'package:fx_quiz_legends/core/services/rewarded_ad_service.dart';
import 'package:fx_quiz_legends/core/version.dart';

/// Provided via override in main.dart after AppState.load().
final appStateProvider =
    ChangeNotifierProvider<AppState>((ref) => throw UnimplementedError());

/// App-wide state: the local profile, ledger, stats, friends, shop,
/// settings. Persisted as one JSON blob in SharedPreferences.
/// ChangeNotifier + Riverpod ChangeNotifierProvider (see main.dart).
class AppState extends ChangeNotifier {
  AppState._(this._prefs, this.profile) : authService = AuthService();

  static const String _profileKey = 'fx_profile_v1';
  static const String _onboardedKey = 'fx_onboarded_v1';

  final SharedPreferences _prefs;
  Profile profile;
  bool loaded = true;

  /// Google sign-in / Firebase Auth. Local behaviour is unchanged when
  /// signed out or offline: every Firestore call inside AuthService is
  /// guarded, so failures leave the local profile working.
  final AuthService authService;

  /// True when a Firebase user is signed in (persists across restarts).
  bool get isSignedIn => authService.isSignedIn;

  /// Firebase Auth uid of the signed-in user, or null when signed out.
  String? get firebaseUid => authService.firebaseUid;

  /// True when Firebase was initialised (Android/iOS/Web). False on
  /// unsupported platforms — the app is local-only there.
  bool get firebaseAvailable => authService.isFirebaseAvailable;

  /// Reason Firebase init failed, or null when Firebase is available.
  /// Read this instead of guessing: it carries the real startup error
  /// recorded in main.dart (see FirebaseInitStatus).
  String? get firebaseInitError => FirebaseInitStatus.error;

  /// Google account display name / photo, when signed in.
  String? get googleDisplayName => authService.googleDisplayName;
  String? get googlePhotoUrl => authService.googlePhotoUrl;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    Profile profile;
    if (raw == null) {
      profile = Profile.fresh(displayName: 'Player');
      final state = AppState._(prefs, profile);
      await state._save();
      await state._restoreAuthSession();
      return state;
    }
    try {
      profile = Profile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      profile = Profile.fresh(displayName: 'Player');
    }
    final state = AppState._(prefs, profile);
    // Daily login bonus: once per calendar day, +5..25 coins by streak.
    final today = DateTime.now();
    final last = profile.lastLoginDate;
    final isNewDay = last == null ||
        last.year != today.year ||
        last.month != today.month ||
        last.day != today.day;
    if (isNewDay) {
      profile.lastLoginDate = today;
      final bonus = 5 + profile.dailyStreak.clamp(0, 20);
      state._appendLedger(
        source: 'Daily login',
        xpDelta: 0,
        coinsDelta: bonus,
      );
      await state._save();
    }
    await state._restoreAuthSession();
    return state;
  }

  Future<void> _save() async {
    await _prefs.setString(_profileKey, profile.toJsonString());
    notifyListeners();
  }

  Future<void> save() => _save();

  bool get onboarded => _prefs.getBool(_onboardedKey) ?? false;
  Future<void> setOnboarded() async {
    await _prefs.setBool(_onboardedKey, true);
    notifyListeners();
  }

  void _appendLedger({
    required String source,
    required int xpDelta,
    required int coinsDelta,
  }) {
    profile.xp += xpDelta;
    profile.coins += coinsDelta;
    profile.ledger.add(LedgerEntry(
      id: 'L${DateTime.now().millisecondsSinceEpoch}${profile.ledger.length}',
      at: DateTime.now(),
      source: source,
      xpDelta: xpDelta,
      coinsDelta: coinsDelta,
      balanceAfterXp: profile.xp,
      balanceAfterCoins: profile.coins,
    ));
  }

  int get level => Scoring.levelForXp(profile.xp);
  int get xpIntoLevel => Scoring.xpIntoCurrentLevel(profile.xp);
  int get xpForNextLevel => Scoring.xpRequiredForLevel(level);
  String get rankName => Scoring.rankForRating(profile.rating);

  // ---- Match results -------------------------------------------------
  Future<List<String>> recordMatch({
    required String mode,
    required String category,
    required int score,
    required int correct,
    required int total,
    required bool won,
    required bool perfect,
    required int bestStreak,
    required List<String> missedQuestionIds,
    int ratingDelta = 0,
    bool isDaily = false,
  }) async {
    final xp =
        Scoring.xpForMatch(score: score, perfect: perfect) + (isDaily ? 50 : 0);
    final coins =
        Scoring.coinsForMatch(correct: correct, won: won) + (isDaily ? 50 : 0);
    _appendLedger(
      source: isDaily ? 'Daily Challenge: $mode' : 'Match: $mode',
      xpDelta: xp,
      coinsDelta: coins,
    );
    profile.matchesPlayed += 1;
    if (won) profile.wins += 1;
    profile.correctAnswers += correct;
    profile.totalAnswers += total;
    if (bestStreak > profile.bestStreak) profile.bestStreak = bestStreak;
    if (perfect) profile.perfectScores += 1;
    if (ratingDelta != 0) {
      profile.rating = max(0, profile.rating + ratingDelta);
    }
    final cat = profile.categoryStats.putIfAbsent(
      category,
      () => CategoryStat(),
    );
    cat.answered += total;
    cat.correct += correct;
    for (final id in missedQuestionIds) {
      if (!profile.missedQuestionIds.contains(id)) {
        profile.missedQuestionIds.add(id);
      }
    }
    profile.history.insert(
      0,
      MatchRecord(
        id: 'M${DateTime.now().millisecondsSinceEpoch}',
        at: DateTime.now(),
        mode: mode,
        category: category,
        score: score,
        correct: correct,
        total: total,
        xpEarned: xp,
        coinsEarned: coins,
        won: won,
      ),
    );
    if (profile.history.length > 100) {
      profile.history = profile.history.sublist(0, 100);
    }
    final newlyUnlocked = _checkAchievements();
    await _save();
    return newlyUnlocked;
  }

  /// Daily Challenge completion: once per day only. Returns false if
  /// already completed today.
  Future<bool> claimDaily() async {
    final today = DateTime.now();
    final last = profile.lastDailyDate;
    if (last != null &&
        last.year == today.year &&
        last.month == today.month &&
        last.day == today.day) {
      return false;
    }
    final yesterday = today.subtract(const Duration(days: 1));
    final consecutive = last != null &&
        last.year == yesterday.year &&
        last.month == yesterday.month &&
        last.day == yesterday.day;
    profile.dailyStreak = consecutive ? profile.dailyStreak + 1 : 1;
    profile.lastDailyDate = today;
    await _save();
    return true;
  }

  bool get dailyDoneToday {
    final today = DateTime.now();
    final last = profile.lastDailyDate;
    return last != null &&
        last.year == today.year &&
        last.month == today.month &&
        last.day == today.day;
  }

  List<String> _checkAchievements() {
    final unlocked = <String>[];
    bool meets(String id) {
      final p = profile;
      return switch (id) {
        'first_match' => p.matchesPlayed >= 1,
        'ten_matches' => p.matchesPlayed >= 10,
        'fifty_correct' => p.correctAnswers >= 50,
        'hundred_correct' => p.correctAnswers >= 100,
        'perfect' => p.perfectScores >= 1,
        'streak_5' => p.bestStreak >= 5,
        'daily_3' => p.dailyStreak >= 3,
        'first_win' => p.wins >= 1,
        'boss_slayer' => p.history.any((m) => m.mode == 'Boss Battle' && m.won),
        'bookworm' => p.bookmarks.length >= 10,
        'level_5' => level >= 5,
        'gold_rank' => p.rating >= 1250,
        _ => false,
      };
    }

    for (final def in kAchievements) {
      if (!profile.unlockedAchievements.contains(def.id) && meets(def.id)) {
        profile.unlockedAchievements.add(def.id);
        _appendLedger(
          source: 'Achievement: ${def.name}',
          xpDelta: 0,
          coinsDelta: def.coinReward,
        );
        unlocked.add(def.id);
      }
    }
    return unlocked;
  }

  // ---- Bookmarks / revision ------------------------------------------
  Future<void> toggleBookmark(String questionId) async {
    if (profile.bookmarks.contains(questionId)) {
      profile.bookmarks.remove(questionId);
    } else {
      profile.bookmarks.add(questionId);
    }
    _checkAchievements();
    await _save();
  }

  bool isBookmarked(String id) => profile.bookmarks.contains(id);

  Future<void> clearMissed(String questionId) async {
    profile.missedQuestionIds.remove(questionId);
    await _save();
  }

  // ---- Friends ---------------------------------------------------------
  /// Adds a friend by FX UID. Local-only: the entry is stored on this
  /// device. Returns an error string, or null on success.
  Future<String?> addFriend(String fxUid, {String? nickname}) async {
    final uid = fxUid.trim().toUpperCase();
    if (uid == profile.fxUid) return 'That is your own FX UID.';
    if (profile.friends.any((f) => f.fxUid == uid)) {
      return 'This FX UID is already in your friends list.';
    }
    profile.friends.add(FriendEntry(
      fxUid: uid,
      addedAt: DateTime.now(),
      nickname: nickname?.trim().isEmpty == true ? null : nickname?.trim(),
    ));
    await _save();
    return null;
  }

  Future<void> removeFriend(String fxUid) async {
    profile.friends.removeWhere((f) => f.fxUid == fxUid);
    await _save();
  }

  // ---- Shop ------------------------------------------------------------
  Future<String?> buyItem(ShopItem item) async {
    if (profile.ownedItems.contains(item.id)) {
      return 'You already own this item.';
    }
    if (profile.coins < item.priceCoins) {
      return 'Not enough coins — you have ${profile.coins}, this costs ${item.priceCoins}. Earn coins by playing.';
    }
    _appendLedger(
      source: 'Shop purchase: ${item.name}',
      xpDelta: 0,
      coinsDelta: -item.priceCoins,
    );
    profile.ownedItems.add(item.id);
    await _save();
    return null;
  }

  /// Rewarded ad payout: +20 coins. Granted ONLY from the AdMob SDK's
  /// verified reward callback (see RewardedAdService) — never on ad
  /// show, dismiss, or tap.
  Future<void> grantRewardedAdCoins() async {
    _appendLedger(
      source: 'Rewarded ad',
      xpDelta: 0,
      coinsDelta: RewardedAdService.rewardCoins,
    );
    await _save();
  }

  Future<void> equipItem(ShopItem item) async {
    if (!profile.ownedItems.contains(item.id)) return;
    switch (item.kind) {
      case 'avatar':
        profile.equippedAvatar = item.id;
      case 'frame':
        profile.equippedFrame = item.id;
      case 'title':
        profile.equippedTitle = item.id;
    }
    await _save();
  }

  Future<void> setDisplayName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    profile.displayName = clean.length > 20 ? clean.substring(0, 20) : clean;
    await _save();
    if (isSignedIn) await syncProfileToFirestore();
  }

  /// Best-effort sync of the local profile to the signed-in user's
  /// Firestore doc (`users/{profile.fxUid}`). Merges the display name,
  /// stats and equipped items; offline or unsigned-in simply means
  /// local-only. Never throws.
  Future<void> syncProfileToFirestore() async {
    if (!isSignedIn || !firebaseAvailable) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(profile.fxUid)
          .set(<String, Object?>{
        'displayName': profile.displayName,
        'xp': profile.xp,
        'coins': profile.coins,
        'rating': profile.rating,
        'level': Scoring.levelForXp(profile.xp),
        'equippedAvatar': profile.equippedAvatar,
        'equippedFrame': profile.equippedFrame,
        'equippedTitle': profile.equippedTitle,
        'lastSeen': FieldValue.serverTimestamp(),
      },
        SetOptions(merge: true),
      );
    } catch (_) {
      // Offline / unavailable — the local profile stays authoritative.
    }
  }

  // ---- Google sign-in (online) ---------------------------------------
  /// Best-effort restore of a previous Firebase session after startup.
  /// Adopts the claimed FX UID into the local profile when it differs
  /// (e.g. local storage was reset). Never throws — offline or
  /// unsigned-in simply means local-only.
  Future<void> _restoreAuthSession() async {
    try {
      final session =
          await authService.restoreSession(localFxUid: profile.fxUid);
      if (session == null) return;
      var changed = false;
      if (session.fxUid != null && session.fxUid != profile.fxUid) {
        profile = profile.withFxUid(session.fxUid!);
        changed = true;
      }
      if (profile.displayName == 'Player' &&
          session.displayName?.trim().isNotEmpty == true) {
        profile.displayName = session.displayName!.trim().length > 20
            ? session.displayName!.trim().substring(0, 20)
            : session.displayName!.trim();
        changed = true;
      }
      if (changed) await _save();
      notifyListeners();
    } catch (_) {
      // Local-only fallback.
    }
  }

  /// Interactive Google sign-in. Returns an error string to show the
  /// user, or null on success (and on user-cancelled sign-in, which is
  /// not an error). On success the local profile keeps its stats; the
  /// FX UID is updated only if the local one was already claimed by
  /// someone else. A Firestore failure leaves the local profile
  /// untouched and working.
  Future<String?> signInWithGoogle() async {
    if (!firebaseAvailable) {
      return 'Google sign-in is not available on this device — '
          'playing local-only.';
    }
    try {
      final session = await authService.signInWithGoogle(
        localProfile: profile,
      );
      if (session == null) return null; // User cancelled the picker.
      var changed = false;
      if (session.fxUid != null && session.fxUid != profile.fxUid) {
        profile = profile.withFxUid(session.fxUid!);
        changed = true;
      }
      if (profile.displayName == 'Player' &&
          session.displayName?.trim().isNotEmpty == true) {
        profile.displayName = session.displayName!.trim().length > 20
            ? session.displayName!.trim().substring(0, 20)
            : session.displayName!.trim();
        changed = true;
      }
      if (changed) await _save();
      notifyListeners();
      await syncProfileToFirestore();
      return null;
    } catch (e) {
      return _friendlyAuthError(e);
    }
  }

  String _friendlyAuthError(Object e) {
    final msg = e.toString();
    if (msg.contains('network') || msg.contains('Network')) {
      return 'No connection — check your internet and try again.';
    }
    if (msg.contains('SHA-1') || msg.contains('ApiException: 10')) {
      return 'Google sign-in is not set up for this build yet — '
          'the app SHA-1 still needs registering in Firebase.';
    }
    if (msg.contains('cancel')) return 'Sign-in cancelled.';
    return 'Sign-in failed. Please try again.';
  }

  /// Signs out of Google + Firebase (marks the user offline first)
  /// and returns to the local-only profile. Never throws.
  Future<void> signOut() async {
    await authService.signOut();
    notifyListeners();
  }

  /// Best-effort presence heartbeat for the current FX UID.
  /// Safe to call anytime; does nothing when signed out or offline.
  Future<void> refreshPresence() async {
    if (!isSignedIn) return;
    await authService.markOnline(profile.fxUid);
  }

  // ---- Account ---------------------------------------------------------
  Future<void> deleteLocalAccount() async {
    await _prefs.remove(_profileKey);
    await _prefs.remove(_onboardedKey);
    profile = Profile.fresh(displayName: 'Player');
    await _save();
  }

  String exportJson() {
    final data = profile.toJson();
    data['exportedAt'] = DateTime.now().toIso8601String();
    data['appVersion'] = AppVersion.label;
    data['note'] =
        'Local-only export. FX UID, stats, ledger and settings from this device.';
    return jsonEncode(data);
  }
}
