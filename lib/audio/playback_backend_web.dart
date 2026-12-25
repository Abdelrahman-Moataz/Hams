import 'dart:async';
import 'dart:js_interop';

import 'package:just_audio/just_audio.dart';
import 'package:web/web.dart' as web;

AudioPlayer createVoicePlayer() => _BrowserVoice();
AudioPlayer createAmbiencePlayer() => _BrowserAmbience();
AudioContextState? _shared;

class AudioContextState {
  AudioContextState() : context = web.AudioContext();
  final web.AudioContext context;
}

void unlockAmbienceFromTap() {
  try {
    final context = (_shared ??= AudioContextState()).context;
    if (context.state != 'running') {
      unawaited(
          context.resume().toDart.then<void>((_) {}).catchError((Object _) {}));
    }
  } catch (_) {
    // The independent narration player still works without Web Audio.
  }
}

bool get browserSupportsClips =>
    web.HTMLAudioElement().canPlayType('audio/mp4; codecs="mp4a.40.2"').isNotEmpty;

/// Direct media element playback preserves Safari's user gesture. Do not set a
/// CORS mode here: GitHub Release redirects allow media playback, not JS reads.
class _BrowserVoice extends AudioPlayer {
  _BrowserVoice()
      : super(handleInterruptions: false, handleAudioSessionActivation: false) {
    void on(String event, void Function() callback) {
      final listener = ((web.Event _) {
        callback();
      }).toJS;
      _el.addEventListener(event, listener);
      _listeners[event] = listener;
    }

    on('loadedmetadata', () {
      _durations.add(duration);
      _applyPendingSeek();
      _emit();
    });
    for (final e in [
      'canplay',
      'play',
      'playing',
      'waiting',
      'stalled',
      'seeking',
      'seeked'
    ]) {
      on(e, _emit);
    }
    on('pause', () {
      if (_el.paused) _finish();
      _emit();
    });
    on('ended', () {
      if (_el.ended) _finish();
      _emit();
    });
    on('error', () {
      if (_el.error != null)
        _finish(StateError('Browser media error ${_el.error!.code}'));
      _emit();
    });
  }

  final _el = web.HTMLAudioElement();
  final _listeners = <String, JSFunction>{};
  final _states = StreamController<PlayerState>.broadcast();
  final _durations = StreamController<Duration?>.broadcast();
  final _volumes = StreamController<double>.broadcast();
  AudioSource? _source;
  Completer<void>? _pendingPlay;
  void _finish([Object? error]) {
    final pending = _pendingPlay;
    _pendingPlay = null;
    if (pending == null || pending.isCompleted) return;
    if (error == null) {
      pending.complete();
    } else {
      pending.completeError(error);
    }
  }

  Duration? _pendingSeek;
  double _volume = 1;

  @override
  AudioSource? get audioSource => _source;
  @override
  Duration? get duration => _seconds(_el.duration);
  @override
  Duration get position =>
      _pendingSeek ?? _seconds(_el.currentTime) ?? Duration.zero;
  static Duration? _seconds(num x) =>
      x.isFinite ? Duration(microseconds: (x * 1000000).round()) : null;
  @override
  bool get playing => !_el.paused && !_el.ended;
  @override
  ProcessingState get processingState => _source == null || _el.error != null
      ? ProcessingState.idle
      : _el.ended
          ? ProcessingState.completed
          : _el.readyState >= 2
              ? ProcessingState.ready
              : playing
                  ? ProcessingState.buffering
                  : ProcessingState.loading;
  @override
  double get volume => _volume;
  @override
  Stream<PlayerState> get playerStateStream => _states.stream;
  @override
  Stream<Duration?> get durationStream => _durations.stream;
  @override
  Stream<double> get volumeStream => _volumes.stream;
  void _emit() {
    if (!_states.isClosed) _states.add(PlayerState(playing, processingState));
  }

  @override
  Stream<Duration> createPositionStream(
          {int steps = 800,
          Duration minPeriod = const Duration(milliseconds: 200),
          Duration maxPeriod = const Duration(milliseconds: 200)}) =>
      Stream<Duration>.periodic(maxPeriod, (_) => position).distinct();

  @override
  Future<Duration?> setAudioSource(AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    final uri = (source as UriAudioSource).uri;
    _finish();
    _el.pause();
    _source = source;
    _pendingSeek = initialPosition;
    _el.preload = preload ? 'metadata' : 'none';
    _el.src = uri.toString();
    _durations.add(null);
    _emit();
    return null;
  }

  @override
  Future<void> play() {
    if (_el.ended) _el.currentTime = 0;
    // Call synchronously, before returning a Future to application code.
    final current = _pendingPlay;
    if (current != null) return current.future;
    final pending = _pendingPlay = Completer<void>();
    try {
      unawaited(_el.play().toDart.then<void>((_) {}).catchError((Object e) {
        if (identical(_pendingPlay, pending)) _finish(e);
      }));
    } catch (e) {
      _finish(e);
    }
    _emit();
    return pending.future;
  }

  @override
  Future<void> pause() async {
    _el.pause();
    _finish();
    _emit();
  }

  @override
  Future<void> stop() async {
    await pause();
    if (duration != null) _el.currentTime = 0;
    _emit();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    _pendingSeek = position ?? Duration.zero;
    _applyPendingSeek();
    _emit();
  }

  void _applyPendingSeek() {
    final target = _pendingSeek;
    final total = duration;
    if (target == null || total == null) return;
    if (target < total) _el.currentTime = target.inMicroseconds / 1000000.0;
    _pendingSeek = null;
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0, 1);
    // iPhone may leave element volume under system/user control; the sleep
    // timer still explicitly pauses narration at zero time.
    try {
      _el.volume = _volume;
    } catch (_) {}
    if (!_volumes.isClosed) _volumes.add(_volume);
  }

  @override
  Future<void> dispose() async {
    await pause();
    for (final e in _listeners.entries) {
      _el.removeEventListener(e.key, e.value);
    }
    _el.removeAttribute('src');
    _el.load();
    unawaited(_states.close());
    unawaited(_durations.close());
    unawaited(_volumes.close());
    await super.dispose();
  }
}

/// iOS does not give HTML media elements reliable software-volume control.
/// Ambience is decoded from a CORS-enabled URL and capped by a real GainNode.
class _BrowserAmbience extends AudioPlayer {
  _BrowserAmbience()
      : super(handleInterruptions: false, handleAudioSessionActivation: false);
  web.AudioBuffer? _buffer;
  web.AudioBufferSourceNode? _loop;
  web.GainNode? _gain;
  double _volume = 0;
  @override
  bool get playing => _loop != null;
  @override
  Future<Duration?> setAudioSource(AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    final ctx = _shared?.context;
    if (ctx == null)
      throw StateError('Audio context has not been unlocked by a tap');
    final uri = (source as UriAudioSource).uri;
    final response = await web.window.fetch(uri.toString().toJS).toDart;
    if (!response.ok) throw StateError('Scene sound unavailable');
    _buffer =
        await ctx.decodeAudioData(await response.arrayBuffer().toDart).toDart;
    return Duration(microseconds: (_buffer!.duration * 1000000).round());
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<void> play() async {
    final ctx = _shared?.context;
    final buffer = _buffer;
    if (ctx == null || buffer == null || _loop != null) return;
    final gain = _gain ??= ctx.createGain()..connect(ctx.destination);
    gain.gain.value = _volume;
    final loop = ctx.createBufferSource()
      ..buffer = buffer
      ..loop = true;
    loop.connect(gain);
    loop.start();
    _loop = loop;
  }

  @override
  Future<void> stop() async {
    _loop?.stop();
    _loop?.disconnect();
    _loop = null;
  }

  @override
  Future<void> setVolume(double value) async {
    _volume = value.clamp(0, 1);
    _gain?.gain.value = _volume;
  }

  @override
  Future<void> dispose() async {
    await stop();
    _gain?.disconnect();
    await super.dispose();
  }
}

void openWebPath(String relativePath) {
  web.window.location.assign(Uri.base.resolve(relativePath).toString());
}
