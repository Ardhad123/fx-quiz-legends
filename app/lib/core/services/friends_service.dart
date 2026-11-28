import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:fx_quiz_legends/core/game/scoring.dart';

/// A player profile read from Firestore (`users/{fxUid}`).
/// Never carries an email — users docs hold no email or secrets.
class OnlinePlayer {
  const OnlinePlayer({
    required this.fxUid,
    required this.displayName,
    required this.level,
    required this.rating,
    required this.online,
    this.lastSeen,
  });

  factory OnlinePlayer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final xp = (data['xp'] as num?)?.toInt() ?? 0;
    final storedLevel = (data['level'] as num?)?.toInt();
    final lastSeenRaw = data['lastSeen'];
    DateTime? lastSeen;
    if (lastSeenRaw is Timestamp) {
      lastSeen = lastSeenRaw.toDate();
    } else if (lastSeenRaw is String) {
      lastSeen = DateTime.tryParse(lastSeenRaw);
    }
    return OnlinePlayer(
      fxUid: doc.id,
      displayName: (data['displayName'] as String?)?.trim().isEmpty == true
          ? doc.id
          : (data['displayName'] as String?) ?? doc.id,
      level: storedLevel ?? Scoring.levelForXp(xp),
      rating: (data['rating'] as num?)?.toInt() ?? 1000,
      online: data['online'] as bool? ?? false,
      lastSeen: lastSeen,
    );
  }

  final String fxUid;
  final String displayName;
  final int level;
  final int rating;
  final bool online;
  final DateTime? lastSeen;

  /// Online only when the profile says so AND it was seen recently.
  bool get isOnlineNow {
    if (!online || lastSeen == null) return false;
    return DateTime.now().difference(lastSeen!).inMinutes < 5;
  }

  String get presenceLabel {
    if (isOnlineNow) return 'Online now';
    if (lastSeen == null) return 'Offline';
    return 'Last seen ${formatLastSeen(lastSeen!)}';
  }
}

/// A friend with live presence, resolved from their `users` doc.
class OnlineFriend extends OnlinePlayer {
  const OnlineFriend({
    required super.fxUid,
    required super.displayName,
    required super.level,
    required super.rating,
    required super.online,
    super.lastSeen,
    this.since,
  });

  final DateTime? since;
}

/// One friend-request document from `users/{fxUid}/friendRequests/{docId}`.
class FriendRequest {
  const FriendRequest({
    required this.fromFxUid,
    required this.fromName,
    required this.toFxUid,
    required this.status,
    this.fromUid,
    this.createdAt,
  });

  factory FriendRequest.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final createdRaw = data['createdAt'];
    DateTime? createdAt;
    if (createdRaw is Timestamp) {
      createdAt = createdRaw.toDate();
    } else if (createdRaw is String) {
      createdAt = DateTime.tryParse(createdRaw);
    }
    return FriendRequest(
      fromFxUid: (data['fromFxUid'] as String?) ?? doc.id,
      fromName: (data['fromName'] as String?) ?? doc.id,
      toFxUid: (data['toFxUid'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'pending',
      fromUid: data['fromUid'] as String?,
      createdAt: createdAt,
    );
  }

  /// FX UID of the player who sent the request.
  final String fromFxUid;
  final String fromName;
  final String toFxUid;

  /// pending | accepted | declined.
  final String status;
  final String? fromUid;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isDeclined => status == 'declined';
}

/// One row of the global leaderboard (`users` ordered by rating).
class GlobalLeaderboardEntry {
  const GlobalLeaderboardEntry({
    required this.fxUid,
    required this.displayName,
    required this.level,
    required this.rating,
  });

  factory GlobalLeaderboardEntry.fromPlayer(OnlinePlayer p) =>
      GlobalLeaderboardEntry(
        fxUid: p.fxUid,
        displayName: p.displayName,
        level: p.level,
        rating: p.rating,
      );

  final String fxUid;
  final String displayName;
  final int level;
  final int rating;
}

String formatLastSeen(DateTime lastSeen) {
  final diff = DateTime.now().difference(lastSeen);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

/// Online friends + global leaderboard over Firestore.
///
/// Works strictly within the deployed `firestore.rules`:
/// - A player reads/writes only their OWN `friends` / `friendRequests`
///   subcollections, EXCEPT anyone signed in may CREATE a
///   `friendRequests` doc in someone else's profile when
///   `fromUid == auth.uid` and `toFxUid` is that profile's FX UID.
/// - So a request is sent by writing into the recipient's subcollection
///   AND a mirror into the sender's own subcollection. Accepting is
///   done by writing into your OWN friends subcollection and creating a
///   reciprocal `accepted` request doc in the sender's subcollection
///   (allowed by the create exception). Nobody ever writes into another
///   player's `friends` subcollection.
///
/// Every call is guarded: Firebase not initialised or signed out yields
/// the [signedOutMessage] (or an empty stream), and any Firestore error
/// is returned as a short message string — never thrown, never a crash.
class FriendsService {
  FriendsService._();

  static final FriendsService instance = FriendsService._();

  static const String signedOutMessage = 'Sign in to use online friends.';
  static const String unavailableMessage =
      'Online friends are not available right now. Try again later.';

  bool get isAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String? get _authUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  bool get isSignedIn => isAvailable && _authUid != null;

  FirebaseFirestore? get _db {
    if (!isAvailable) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  CollectionReference<Map<String, dynamic>> _users(FirebaseFirestore db) =>
      db.collection('users');

  DocumentReference<Map<String, dynamic>> _requestsDoc(
    FirebaseFirestore db,
    String ownerFxUid,
    String docId,
  ) =>
      _users(db).doc(ownerFxUid).collection('friendRequests').doc(docId);

  static String _shortError(Object e) {
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Not allowed. Make sure you are signed in.';
        case 'unavailable':
        case 'deadline-exceeded':
          return 'No connection. Check your internet and try again.';
        case 'not-found':
          return 'That player could not be found.';
        default:
          return e.message ?? 'Something went wrong. Try again.';
      }
    }
    return 'Something went wrong. Try again.';
  }

  /// Direct lookup by FX UID — no enumeration of users.
  /// Returns the player, or an error message when not found / offline.
  Future<({OnlinePlayer? player, String? error})> searchByFxUid(
    String fxUid,
  ) async {
    final uid = fxUid.trim().toUpperCase();
    final db = _db;
    if (db == null || !isSignedIn) {
      return (player: null, error: signedOutMessage);
    }
    try {
      final doc = await _users(db).doc(uid).get();
      if (!doc.exists) {
        return (player: null, error: 'No player found with that FX UID.');
      }
      return (player: OnlinePlayer.fromDoc(doc), error: null);
    } catch (e) {
      return (player: null, error: _shortError(e));
    }
  }

  /// Sends a friend request. Writes into the recipient's subcollection
  /// (create exception) plus a mirror into the sender's own.
  /// Returns null on success, or a short error message.
  ///
  /// Alias [sendFriendRequest] is the name AppState.addFriend and
  /// FriendsScreen use; both do the same FX UID lookup + request.
  Future<String?> sendFriendRequest({
    required String myFxUid,
    required String myName,
    required String toFxUid,
  }) =>
      sendRequest(myFxUid: myFxUid, myName: myName, toFxUid: toFxUid);

  /// Sends a friend request. Writes into the recipient's subcollection
  /// (create exception) plus a mirror into the sender's own.
  /// Returns null on success, or a short error message.
  Future<String?> sendRequest({
    required String myFxUid,
    required String myName,
    required String toFxUid,
  }) async {
    final target = toFxUid.trim().toUpperCase();
    final db = _db;
    final authUid = _authUid;
    if (db == null || authUid == null) return signedOutMessage;
    if (target == myFxUid) return 'That is your own FX UID.';
    try {
      final targetDoc = await _users(db).doc(target).get();
      if (!targetDoc.exists) {
        return 'No player found with that FX UID.';
      }
      final alreadyFriend =
          await _users(db).doc(myFxUid).collection('friends').doc(target).get();
      if (alreadyFriend.exists) return 'You are already friends.';
      final mirror = await _requestsDoc(db, myFxUid, target).get();
      final mirrorData = mirror.data();
      if (mirror.exists && mirrorData?['status'] == 'pending') {
        return 'Friend request already sent.';
      }
      final now = FieldValue.serverTimestamp();
      await _requestsDoc(db, target, myFxUid).set({
        'fromUid': authUid,
        'fromFxUid': myFxUid,
        'fromName': myName,
        'toFxUid': target,
        'status': 'pending',
        'createdAt': now,
      });
      await _requestsDoc(db, myFxUid, target).set({
        'fromUid': authUid,
        'fromFxUid': myFxUid,
        'fromName': myName,
        'toFxUid': target,
        'status': 'pending',
        'createdAt': now,
      });
      return null;
    } catch (e) {
      return _shortError(e);
    }
  }

  /// Accepts an incoming request: adds the sender to MY friends
  /// subcollection, marks MY copy accepted, and creates the reciprocal
  /// `accepted` doc in the sender's subcollection so they can complete
  /// their side (see [syncReciprocal]).
  Future<String?> acceptRequest({
    required String myFxUid,
    required String myName,
    required FriendRequest request,
  }) async {
    final db = _db;
    final authUid = _authUid;
    if (db == null || authUid == null) return signedOutMessage;
    try {
      await _users(db)
          .doc(myFxUid)
          .collection('friends')
          .doc(request.fromFxUid)
          .set({
        'friendFxUid': request.fromFxUid,
        'since': FieldValue.serverTimestamp(),
      });
      await _requestsDoc(db, myFxUid, request.fromFxUid).set({
        'fromUid': request.fromUid,
        'fromFxUid': request.fromFxUid,
        'fromName': request.fromName,
        'toFxUid': myFxUid,
        'status': 'accepted',
        'createdAt': request.createdAt != null
            ? Timestamp.fromDate(request.createdAt!)
            : FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await _requestsDoc(db, request.fromFxUid, myFxUid).set({
        'fromUid': authUid,
        'fromFxUid': myFxUid,
        'fromName': myName,
        'toFxUid': request.fromFxUid,
        'status': 'accepted',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return _shortError(e);
    }
  }

  /// Declines an incoming request: marks MY copy declined and (best
  /// effort) creates a reciprocal `declined` doc so the sender's
  /// outgoing mirror can be updated too.
  Future<String?> declineRequest({
    required String myFxUid,
    required String myName,
    required FriendRequest request,
  }) async {
    final db = _db;
    final authUid = _authUid;
    if (db == null || authUid == null) return signedOutMessage;
    try {
      await _requestsDoc(db, myFxUid, request.fromFxUid).set(
        {'status': 'declined'},
        SetOptions(merge: true),
      );
      try {
        await _requestsDoc(db, request.fromFxUid, myFxUid).set({
          'fromUid': authUid,
          'fromFxUid': myFxUid,
          'fromName': myName,
          'toFxUid': request.fromFxUid,
          'status': 'declined',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // Best effort only — the decline itself already succeeded.
      }
      return null;
    } catch (e) {
      return _shortError(e);
    }
  }

  /// Completes the sender side of an accepted/declined request, from a
  /// reciprocal doc written into MY subcollection by the other player
  /// (see [watchReciprocals]). Accepted: adds them to MY friends and
  /// marks MY outgoing mirror accepted. Declined: marks MY mirror
  /// declined. Returns null on success, or a short error message.
  Future<String?> syncReciprocal({
    required String myFxUid,
    required FriendRequest reciprocal,
  }) async {
    final db = _db;
    if (db == null || _authUid == null) return signedOutMessage;
    try {
      if (reciprocal.isAccepted) {
        await _users(db)
            .doc(myFxUid)
            .collection('friends')
            .doc(reciprocal.fromFxUid)
            .set({
          'friendFxUid': reciprocal.fromFxUid,
          'since': FieldValue.serverTimestamp(),
        });
        await _requestsDoc(db, myFxUid, reciprocal.fromFxUid).set(
          {'status': 'accepted'},
          SetOptions(merge: true),
        );
      } else if (reciprocal.isDeclined) {
        await _requestsDoc(db, myFxUid, reciprocal.fromFxUid).set(
          {'status': 'declined'},
          SetOptions(merge: true),
        );
      }
      return null;
    } catch (e) {
      return _shortError(e);
    }
  }

  /// Removes a friend — deletes only from MY friends subcollection.
  Future<String?> removeFriend({
    required String myFxUid,
    required String friendFxUid,
  }) async {
    final db = _db;
    if (db == null || _authUid == null) return signedOutMessage;
    try {
      await _users(db)
          .doc(myFxUid)
          .collection('friends')
          .doc(friendFxUid)
          .delete();
      return null;
    } catch (e) {
      return _shortError(e);
    }
  }

  Stream<List<FriendRequest>> _requestsStream(
    String myFxUid,
    bool Function(FriendRequest) where,
  ) {
    final db = _db;
    if (db == null || !isSignedIn) return Stream.value(const []);
    return _users(db)
        .doc(myFxUid)
        .collection('friendRequests')
        .snapshots()
        .map((snap) => snap.docs
            .map(FriendRequest.fromDoc)
            .where(where)
            .toList(growable: false))
        .handleError((Object _) {});
  }

  /// Incoming pending requests sent by other players.
  Stream<List<FriendRequest>> watchIncomingRequests(String myFxUid) =>
      _requestsStream(
        myFxUid,
        (r) => r.isPending && r.fromFxUid != myFxUid,
      );

  /// My outgoing requests (mirrors I created), any status.
  Stream<List<FriendRequest>> watchOutgoingRequests(String myFxUid) =>
      _requestsStream(myFxUid, (r) => r.fromFxUid == myFxUid);

  /// Accepted/declined docs written into MY subcollection by the other
  /// player — the signal for [syncReciprocal].
  Stream<List<FriendRequest>> watchReciprocals(String myFxUid) =>
      _requestsStream(
        myFxUid,
        (r) => !r.isPending && r.fromFxUid != myFxUid,
      );

  /// My online friends, each resolved to their `users` doc for
  /// display name, level, rating and presence. Online first, then by
  /// rating. Emits an empty list when signed out or on error.
  Stream<List<OnlineFriend>> watchFriends(String myFxUid) {
    final db = _db;
    if (db == null || !isSignedIn) return Stream.value(const []);
    return _users(db)
        .doc(myFxUid)
        .collection('friends')
        .snapshots()
        .asyncMap((snap) async {
          final friends = <OnlineFriend>[];
          for (final doc in snap.docs) {
            try {
              final data = doc.data();
              final friendFxUid =
                  (data['friendFxUid'] as String?) ?? doc.id;
              final profileDoc = await _users(db).doc(friendFxUid).get();
              if (!profileDoc.exists) continue;
              final player = OnlinePlayer.fromDoc(profileDoc);
              final sinceRaw = data['since'];
              DateTime? since;
              if (sinceRaw is Timestamp) since = sinceRaw.toDate();
              friends.add(OnlineFriend(
                fxUid: player.fxUid,
                displayName: player.displayName,
                level: player.level,
                rating: player.rating,
                online: player.online,
                lastSeen: player.lastSeen,
                since: since,
              ));
            } catch (_) {
              // One unreadable friend must not break the whole list.
              continue;
            }
          }
          friends.sort((a, b) {
            if (a.isOnlineNow != b.isOnlineNow) {
              return a.isOnlineNow ? -1 : 1;
            }
            return b.rating.compareTo(a.rating);
          });
          return friends;
        })
        .handleError((Object _) {});
  }

  /// Global leaderboard: top 100 players by rating. Emits an empty
  /// list when signed out or on error — never fake rows.
  Stream<List<GlobalLeaderboardEntry>> watchGlobalLeaderboard() {
    final db = _db;
    if (db == null || !isSignedIn) return Stream.value(const []);
    return _users(db)
        .orderBy('rating', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) =>
                GlobalLeaderboardEntry.fromPlayer(OnlinePlayer.fromDoc(d)))
            .toList(growable: false))
        .handleError((Object _) {});
  }
}
