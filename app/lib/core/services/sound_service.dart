import 'package:audioplayers/audioplayers.dart';

/// Sound effects for FX Quiz Legends v0.2.0.
///
/// Singleton wrapping [AudioPlayer]. Every play call is guarded so audio
/// can never crash the app (unsupported platform, missing asset, no audio
/// device — all degrade to silence).
///
/// The mute toggle lives in Settings (`profile.settings.sound`). The
/// Settings toggle and app start both call [syncFromSettings] / set
/// [enabled] — see [SoundService.enabled].
class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  /// Set from `profile.settings.sound`. When false every play is a no-op.
  /// Defaults to true (matches the profile default) until synced.
  static bool enabled = true;

  /// Called by the Settings toggle and at app start (main.dart) to keep
  /// the player in sync with the persisted setting.
  static void syncFromSettings(bool soundOn) {
    enabled = soundOn;
  }

  final AudioPlayer _player = AudioPlayer();
  bool _preloaded = false;

  /// Preload the bundled sounds so the first tap has no delay.
  /// Safe to call repeatedly; failures are swallowed.
  Future<void> preload() async {
    if (_preloaded) return;
    _preloaded = true;
    try {
      await _player.setSource(AssetSource('sounds/tap.wav'));
    } catch (_) {
      // Audio is best-effort: never let it break the game.
    }
  }

  Future<void> _play(String asset) async {
    if (!enabled) return;
    try {
      await _player.play(AssetSource(asset));
    } catch (_) {
      // Swallow: a missing codec/asset must never crash the app.
    }
  }

  Future<void> playTap() => _play('sounds/tap.wav');

  Future<void> playCorrect() => _play('sounds/correct.wav');

  Future<void> playWrong() => _play('sounds/wrong.wav');

  Future<void> playTick() => _play('sounds/tick.wav');

  Future<void> playWin() => _play('sounds/win.wav');

  Future<void> playLose() => _play('sounds/lose.wav');

  /// Release the underlying player. Called on app shutdown if needed.
  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (_) {}
  }
}
