import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'playback_backend.dart';

const ambientThemes = {'rain', 'sea', 'desert', 'home', 'travel'};

/// The loops are mastered to about -19 LUFS. A gain of .06 keeps them near
/// -43 LUFS at full narration volume, with further reduction during fades.
double ambienceGain(double narrationGain) =>
    .06 * narrationGain.clamp(0.0, 1.0);

/// One audio session is controlled by the narrator. This secondary player
/// follows the narrator and never asks for independent audio focus.
class AmbientMixer extends ChangeNotifier {
  AmbientMixer({AudioPlayer? player}) : _bed = player ?? createAmbiencePlayer();

  final AudioPlayer _bed;
  static const _setting = 'hams:scene_sounds';
  SharedPreferences? _prefs;
  bool enabled = true;
  bool get unavailable => _failedTheme != null && _failedTheme == _theme;
  String? _theme;
  String? _loadedTheme;
  String? _failedTheme;
  bool _narrating = false;
  bool _working = false;
  bool _dirty = false;
  bool _closed = false;
  double _voiceVolume = 0;
  double _level = 0;

  Future<void> restore() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      enabled = _prefs!.getBool(_setting) ?? true;
    } catch (e) {
      debugPrint('Could not read Hams scene-sound preference: $e');
    }
    notifyListeners();
    _schedule();
  }

  Future<void> setEnabled(bool value) async {
    if (enabled == value) return;
    enabled = value;
    if (value) _failedTheme = null;
    notifyListeners();
    _schedule();
    try {
      await (_prefs ??= await SharedPreferences.getInstance())
          .setBool(_setting, value);
    } catch (e) {
      debugPrint('Could not save Hams scene-sound preference: $e');
    }
  }

  void update(
      {String? theme, required bool narrating, required double narrationGain}) {
    final known = ambientThemes.contains(theme) ? theme : null;
    if (_theme == known &&
        _narrating == narrating &&
        _voiceVolume == narrationGain) {
      return;
    }
    _theme = known;
    _narrating = narrating;
    _voiceVolume = narrationGain;
    _schedule();
  }

  void _schedule() {
    if (_closed) return;
    _dirty = true;
    if (!_working) unawaited(_sync());
  }

  Future<void> _sync() async {
    _working = true;
    try {
      while (_dirty && !_closed) {
        _dirty = false;
        final theme = _theme;
        // Buffers, interruptions, end, source change and pause stop the bed
        // straight away. A user toggle while speaking takes a gentle fade.
        if (!_narrating || theme == null || theme == _failedTheme) {
          if (_bed.playing) await _bed.stop();
          _level = 0;
          continue;
        }
        if (!enabled) {
          if (_bed.playing) {
            if (_level > 0) {
              await _gain(math.max(0.0, _level - .009));
              await Future<void>.delayed(const Duration(milliseconds: 42));
              _dirty = true;
            } else {
              await _bed.stop();
            }
          }
          continue;
        }
        if (_loadedTheme != theme) {
          if (_bed.playing) await _bed.stop();
          await _gain(0);
          if (kIsWeb) {
            // Streamed from the site next to the narration clips. Release
            // assets and raw.githubusercontent serve audio as a download
            // (octet-stream, attachment, nosniff), which iOS will not play.
            await _bed.setAudioSource(AudioSource.uri(Uri.parse(
              'https://abdelrahman-moataz.github.io/Hams/audio/ambience/$theme.m4a',
            )));
          } else {
            await _bed.setAsset('assets/ambience/$theme.m4a');
          }
          await _bed.setLoopMode(LoopMode.one);
          _loadedTheme = theme;
        }
        if (_closed) break;
        if (!_narrating || !enabled || _theme != theme) {
          _dirty = true;
          continue;
        }
        if (!_bed.playing) {
          await _gain(0);
          unawaited(_bed.play().catchError((Object error) {
            _onError(theme, error);
          }));
        }
        final target = ambienceGain(_voiceVolume);
        final next = target > _level ? math.min(target, _level + .005) : target;
        if ((next - _level).abs() > .00001) await _gain(next);
        if ((target - _level).abs() > .00001) {
          await Future<void>.delayed(const Duration(milliseconds: 65));
          _dirty = true;
        }
      }
    } catch (e) {
      _onError(_theme, e);
      try {
        await _bed.stop();
      } catch (_) {/* narration is independent */}
      _loadedTheme = null;
      _level = 0;
      _dirty = false;
    } finally {
      _working = false;
      if (_dirty && !_closed) _schedule();
    }
  }

  Future<void> _gain(double value) async {
    await _bed.setVolume(value);
    _level = value;
  }

  void _onError(String? theme, Object error) {
    if (_closed) return;
    _failedTheme = theme;
    debugPrint('Hams scene sound unavailable: $error');
    notifyListeners();
    _schedule();
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(_bed.dispose());
    super.dispose();
  }
}
