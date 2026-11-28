/// Outcome of the Firebase initialisation attempt in main.dart.
///
/// Held in statics so any screen can show the real reason Firebase is
/// unavailable instead of a misleading generic "local-only" message.
/// Set once during startup; never changes afterwards.
class FirebaseInitStatus {
  FirebaseInitStatus._();

  /// True when Firebase initialised (or the native provider already had
  /// the default app — duplicate-app counts as success).
  static bool available = false;

  /// Human-readable reason init failed, or null when it succeeded.
  static String? error;

  /// Short code when the failure was a FirebaseException
  /// (e.g. 'duplicate-app' — which is success, not an error), null
  /// otherwise.
  static String? errorCode;
}
