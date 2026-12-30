import 'dart:async';
import 'package:just_audio/just_audio.dart';

/// Counts down, then fades the player to silence over the last thirty seconds.
class SleepTimer {
  Timer? _ticker;
  Duration? _remaining;
  bool _fading = false;

  Duration? get remaining => _remaining;
  bool get isActive => _ticker != null;
  bool get isFading => _fading;

  void start(Duration total, AudioPlayer player, {void Function()? onFinished}) {
    cancel(player, restoreVolume: false);
    _remaining = total;
    _fading = false;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) async {
      final left = _remaining;
      if (left == null) return;
      final next = left - const Duration(seconds: 1);
      _remaining = next;

      if (next <= const Duration(seconds: 30) && !_fading) {
        _fading = true;
        _fadeOut(player);
      }
      if (next <= Duration.zero) {
        t.cancel();
        _ticker = null;
        _remaining = null;
        // The player can be gone by the time the countdown ends - the app was
        // closed, or its audio stack stopped answering. Ending quietly is the
        // whole point of a sleep timer.
        try {
          await player.pause();
          await player.setVolume(1.0);
        } catch (_) {/* nothing left to fade */}
        _fading = false;
        onFinished?.call();
      }
    });
  }

  Future<void> _fadeOut(AudioPlayer player) async {
    const steps = 30;
    for (var i = steps; i >= 0; i--) {
      if (_ticker == null) return;
      try {
        await player.setVolume(i / steps);
      } catch (_) {
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_ticker == null) return;
    }
  }

  void cancel(AudioPlayer player, {bool restoreVolume = true}) {
    _ticker?.cancel();
    _ticker = null;
    _remaining = null;
    _fading = false;
    if (restoreVolume) {
      try {
        player.setVolume(1.0);
      } catch (_) {/* the player may already be disposed */}
    }
  }

  String label(bool isAr) {
    if (_remaining == null) return isAr ? 'مقفول' : 'Off';
    final m = _remaining!.inMinutes;
    final s = _remaining!.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
