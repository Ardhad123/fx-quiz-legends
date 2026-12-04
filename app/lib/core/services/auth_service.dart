import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:fx_quiz_legends/core/game/scoring.dart';
import 'package:fx_quiz_legends/core/models/fx_uid.dart';
import 'package:fx_quiz_legends/core/models/profile.dart';

/// Result of a successful Google sign-in (or a restored session).
class AuthSession {
  const AuthSession({
    required this.firebaseUid,
    required this.fxUid,
    this.displayName,
    this.photoUrl,
  });

  /// Firebase Auth uid.
  final String firebaseUid;

  /// Claimed FX UID (the `users/{fxUid}` doc id). Null when the user is
  /// signed in to Firebase but has no users doc yet — the next sign-in
  /// claims one.
  final String? fxUid;

  /// Display name from the Google/Firebase account, if any.
  final String? displayName;

  /// Photo URL from the Google/Firebase account, if any.
  final String? photoUrl;
}

/// Google sign-in + Firebase Auth + FX UID claim.
///
/// Owns no UI. Every Firestore call is best-effort where the caller
/// allows it: [signInWithGoogle] throws on failure so the caller can
/// show the error, while presence updates swallow errors (offline =
/// local-only, the game keeps working).
///
/// Works within `firestore.rules` (repo root): a `users/{fxUid}` doc may
/// be created only with `uid == request.auth.uid` and `fxUid == doc id`,
/// and updated only by its owner. No rule changes are needed.
class AuthService with WidgetsBindingObserver {
  AuthService() {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // No binding yet (e.g. plain unit test) — presence on resume
      // simply does not run; sign-in/out still work.
    }
  }

  /// True once `Firebase.initializeApp` has run (see main.dart).
  /// False on unsupported platforms (Linux/macOS/Windows/iOS until
  /// configured) — the app then stays local-only.
  ///
  /// Read live on every access, never cached: `Firebase.apps` is
  /// empty until the first `initializeApp` call populates it (the
  /// native provider's app only appears after that call), and main()
  /// constructs this service (inside AppState.load) before
  /// initialising Firebase — caching the value in the constructor
  /// froze it to false forever, which silently disabled Google
  /// sign-in, session restore and presence.
  bool get isFirebaseAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// The FX UID whose presence this service is currently tracking,
  /// set on sign-in / session restore, cleared on sign-out.
  String? _trackedFxUid;

  bool _googleInitialized = false;
  Future<void>? _googleInitFuture;

  Future<void> _ensureGoogleInitialized() {
    if (_googleInitialized) return Future<void>.value();
    final inFlight = _googleInitFuture;
    if (inFlight != null) return inFlight;
    final future = GoogleSignIn.instance.initialize().then((_) {
      _googleInitialized = true;
    }).catchError((Object error, StackTrace stack) {
      _googleInitFuture = null;
      Error.throwWithStackTrace(error, stack);
    });
    _googleInitFuture = future;
    return future;
  }

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  /// True when a Firebase user is signed in. Guarded: false when
  /// Firebase is unavailable instead of throwing.
  bool get isSignedIn {
    if (!isFirebaseAvailable) return false;
    try {
      return _auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  String? get firebaseUid {
    if (!isFirebaseAvailable) return null;
    try {
      return _auth.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  /// Display name from the signed-in Firebase/Google account, if any.
  String? get googleDisplayName {
    if (!isFirebaseAvailable) return null;
    try {
      return _auth.currentUser?.displayName;
    } catch (_) {
      return null;
    }
  }

  /// Photo URL from the signed-in Firebase/Google account, if any.
  String? get googlePhotoUrl {
    if (!isFirebaseAvailable) return null;
    try {
      return _auth.currentUser?.photoURL;
    } catch (_) {
      return null;
    }
  }

  /// Restores a previously signed-in Firebase session (Auth persists
  /// across restarts). Returns null when nobody is signed in.
  /// Best-effort: any failure returns null and the app stays local-only.
  Future<AuthSession?> restoreSession({
    required String localFxUid,
  }) async {
    if (!isFirebaseAvailable) return null;
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      String? claimedFxUid;
      // Fast path: the local FX UID doc is ours.
      try {
        final snap = await _firestore.collection('users').doc(localFxUid).get();
        if (snap.exists && snap.data()?['uid'] == user.uid) {
          claimedFxUid = localFxUid;
        }
      } catch (_) {
        // Offline / unavailable — fall through to the query attempt.
      }
      // Otherwise find the doc this Auth uid owns (e.g. the local
      // profile was reset after an earlier sign-in on this device).
      claimedFxUid ??= await _findFxUidForAuthUid(user.uid);
      _trackedFxUid = claimedFxUid;
      if (claimedFxUid != null) {
        unawaited(markOnline(claimedFxUid));
      }
      return AuthSession(
        firebaseUid: user.uid,
        fxUid: claimedFxUid,
        displayName: user.displayName,
        photoUrl: user.photoURL,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> _findFxUidForAuthUid(String authUid) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('uid', isEqualTo: authUid)
          .limit(1)
          .get();
      if (query.docs.isEmpty) return null;
      return query.docs.first.id;
    } catch (_) {
      return null;
    }
  }

  /// Interactive Google sign-in, then Firebase sign-in with the
  /// Google credential, then FX UID claim in Firestore.
  ///
  /// Returns null when the user cancels the Google account picker
  /// (not an error — the caller shows nothing). Throws otherwise.
  /// [localProfile] supplies the FX UID to try to claim first and the
  /// stats migrated into the new `users/{fxUid}` doc.
  Future<AuthSession?> signInWithGoogle({
    required Profile localProfile,
  }) async {
    if (!isFirebaseAvailable) {
      throw StateError(
        'Firebase is not available on this platform — the app is '
        'running local-only.',
      );
    }
    await _ensureGoogleInitialized();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw StateError(
        'Google sign-in is not supported on this platform.',
      );
    }
    GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Google sign-in returned no ID token.');
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user;
    if (user == null) {
      throw StateError('Firebase sign-in did not return a user.');
    }
    final googleName = account.displayName ?? user.displayName;
    final googlePhotoUrl = account.photoUrl ?? user.photoURL;
    // Reuse an existing Firestore profile for this Auth UID if one already
    // exists (e.g., after signing out, clearing local storage, or switching
    // devices) instead of creating a duplicate users/{fxUid} document.
    final existingFxUid = await _findFxUidForAuthUid(user.uid);
    final claimedFxUid = existingFxUid != null
        ? await _refreshExistingUserDoc(
            fxUid: existingFxUid,
            googleName: googleName,
            googlePhotoUrl: googlePhotoUrl,
            localProfile: localProfile,
          )
        : await _claimFxUid(
            authUid: user.uid,
            preferredFxUid: localProfile.fxUid,
            googleName: googleName,
            googlePhotoUrl: googlePhotoUrl,
            localProfile: localProfile,
          );
    _trackedFxUid = claimedFxUid;
    unawaited(markOnline(claimedFxUid));
    return AuthSession(
      firebaseUid: user.uid,
      fxUid: claimedFxUid,
      displayName: googleName,
      photoUrl: googlePhotoUrl,
    );
  }

  Future<String> _refreshExistingUserDoc({
    required String fxUid,
    required String? googleName,
    required String? googlePhotoUrl,
    required Profile localProfile,
  }) async {
    try {
      final ref = _firestore.collection('users').doc(fxUid);
      final snap = await ref.get();
      final existingName =
          (snap.data()?['displayName'] as String?)?.trim() ?? '';
      final fallbackName = googleName?.trim().isNotEmpty == true
          ? googleName!.trim()
          : localProfile.displayName;
      final updates = <String, Object?>{
        'photoUrl': googlePhotoUrl,
        'online': true,
        'lastSeen': FieldValue.serverTimestamp(),
      };
      if (existingName.isEmpty || existingName == 'Player') {
        updates['displayName'] = fallbackName;
      }
      await ref.update(updates);
    } catch (_) {
      // Best-effort refresh — existing profile remains intact.
    }
    return fxUid;
  }

  /// Claims a `users/{fxUid}` doc for [authUid] in a transaction.
  /// Tries [preferredFxUid] (the local profile's UID) first; if that
  /// doc is already owned by another Auth uid, generates fresh
  /// candidates until one is free. Returns the claimed FX UID.
  Future<String> _claimFxUid({
    required String authUid,
    required String preferredFxUid,
    required String? googleName,
    required String? googlePhotoUrl,
    required Profile localProfile,
  }) async {
    var candidate = preferredFxUid;
    for (var attempt = 0; attempt < 5; attempt++) {
      final ref = _firestore.collection('users').doc(candidate);
      final claimed = await _firestore.runTransaction<bool>((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) {
          // Create — allowed by the rules when uid == auth.uid and
          // the doc id equals fxUid. Migrates the local profile.
          tx.set(
              ref,
              _userDocData(
                authUid: authUid,
                fxUid: candidate,
                displayName: googleName?.trim().isNotEmpty == true
                    ? googleName!.trim()
                    : localProfile.displayName,
                photoUrl: googlePhotoUrl,
                profile: localProfile,
                isNew: true,
              ));
          return true;
        }
        if (snap.data()?['uid'] == authUid) {
          // Already ours (re-sign-in): preserve existing custom name
          // and stored stats; refresh photo/presence.
          final existingName =
              (snap.data()?['displayName'] as String?)?.trim() ?? '';
          final updates = <String, Object?>{
            'photoUrl': googlePhotoUrl,
            'online': true,
            'lastSeen': FieldValue.serverTimestamp(),
          };
          if (existingName.isEmpty || existingName == 'Player') {
            updates['displayName'] = googleName?.trim().isNotEmpty == true
                ? googleName!.trim()
                : localProfile.displayName;
          }
          tx.update(ref, updates);
          return true;
        }
        return false; // Taken by another Auth uid — try a new UID.
      });
      if (claimed) return candidate;
      candidate = _generateFxUid();
    }
    throw StateError(
      'Could not claim a free FX UID after several tries. '
      'Please try signing in again.',
    );
  }

  Map<String, Object?> _userDocData({
    required String authUid,
    required String fxUid,
    required String displayName,
    required String? photoUrl,
    required Profile profile,
    required bool isNew,
  }) {
    final data = <String, Object?>{
      'uid': authUid,
      'fxUid': fxUid,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'xp': profile.xp,
      'coins': profile.coins,
      'rating': profile.rating,
      'level': Scoring.levelForXp(profile.xp),
      'equippedAvatar': profile.equippedAvatar,
      'equippedFrame': profile.equippedFrame,
      'equippedTitle': profile.equippedTitle,
      'online': true,
      'lastSeen': FieldValue.serverTimestamp(),
    };
    if (isNew) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }
    return data;
  }

  /// Generates a fresh FX UID: `FX-` + 8 chars, uppercase alphanumeric
  /// excluding ambiguous 0 O 1 I L (DECISIONS.md §1, same alphabet as
  /// Profile.generateLocalFxUid; validated by [FxUid.isValid]).
  static String _generateFxUid([Random? random]) {
    const chars = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
    final r = random ?? Random.secure();
    final body = List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
    final uid = 'FX-$body';
    assert(FxUid.isValid(uid));
    return uid;
  }

  /// Signs out: marks the user offline in Firestore first (best
  /// effort), then signs out of Firebase and Google. Never throws —
  /// sign-out must always leave the app in a usable local-only state.
  Future<void> signOut() async {
    final fxUid = _trackedFxUid;
    if (fxUid != null) {
      await markOffline(fxUid);
    }
    _trackedFxUid = null;
    try {
      if (isFirebaseAvailable) await _auth.signOut();
    } catch (_) {
      // Local-only fallback: the Firebase session may already be gone.
    }
    try {
      await _ensureGoogleInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Google session may never have started on this platform.
    }
  }

  /// Presence heartbeat: online + lastSeen now. Best effort —
  /// swallows all errors (offline = local-only).
  Future<void> markOnline(String fxUid) async {
    if (!isFirebaseAvailable) return;
    try {
      await _firestore.collection('users').doc(fxUid).update({
        'online': true,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Offline or doc not owned by us — stay local-only.
    }
  }

  /// Presence: mark offline. Best effort, swallows all errors.
  Future<void> markOffline(String fxUid) async {
    if (!isFirebaseAvailable) return;
    try {
      await _firestore.collection('users').doc(fxUid).update({
        'online': false,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Offline — nothing to update.
    }
  }

  /// App resumed: refresh presence for the tracked FX UID.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fxUid = _trackedFxUid;
    if (state == AppLifecycleState.resumed && fxUid != null) {
      unawaited(markOnline(fxUid));
    }
  }

  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {
      // Observer was never added.
    }
  }
}
