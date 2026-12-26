import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/content_repository.dart';
import '../models/story.dart';
import 'audio_repository.dart';
import 'ambient_mixer.dart';
import 'sleep_timer.dart';
import 'playback_backend.dart';

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final PlayerService instance = PlayerService._();

  final AudioPlayer player = createVoicePlayer();
  final SleepTimer sleep = SleepTimer();
  final AmbientMixer ambience = AmbientMixer();
  StreamSubscription<double>? _gainSub;
  StreamSubscription<AudioInterruptionEvent>? _interruptions;
  bool _interrupted = false;

  Story? story;
  String? voiceId;
  bool loading = false;
  bool downloading = false;
  double downloadProgress = 0;
  String? error;
  AudioFailure? failure;

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  Duration position = Duration.zero;

  /// How often a position tick is allowed to rebuild the screen.
  static const _positionNotifyGap = Duration(milliseconds: 80);
  DateTime _lastPositionNotify = DateTime.fromMillisecondsSinceEpoch(0);
  Duration duration = Duration.zero;
  bool _restored = false;

  void init() {
    if (_restored) return;
    _restored = true;
    addListener(_syncAmbience);
    ambience.addListener(notifyListeners);
    _gainSub = player.volumeStream.listen((_) => _syncAmbience());
    if (!kIsWeb) unawaited(_watchInterruptions());
    _stateSub = player.playerStateStream.listen((_) => notifyListeners());
    _posSub = player
        .createPositionStream(
      minPeriod: const Duration(milliseconds: 24),
      maxPeriod: const Duration(milliseconds: 48),
    )
        .listen((p) {
      position = p;
      // The player screen rebuilds its whole subtree on this notification -
      // the scene, the figure, the paragraph with a span per word, the slider.
      // At the stream's own rate that is 20 to 40 full rebuilds a second, and
      // that is what stuttered. The position is still stored on every tick;
      // only the notification is coalesced, and 12 a second is more than the
      // text and the slider can show.
      final now = DateTime.now();
      if (now.difference(_lastPositionNotify) < _positionNotifyGap) return;
      _lastPositionNotify = now;
      notifyListeners();
    });
    player.durationStream.listen((d) {
      duration = d ?? Duration.zero;
      notifyListeners();
    });
  }

  Future<void> _watchInterruptions() async {
    try {
      final session = await AudioSession.instance;
      _interruptions = session.interruptionEventStream.listen((event) {
        _interrupted = event.begin;
        _syncAmbience();
      });
    } catch (e) {
      debugPrint('Hams could not watch audio interruptions: $e');
    }
  }

  void _syncAmbience() {
    ambience.update(
      theme: story?.theme,
      narrating: isNarrating && !loading && !_interrupted && error == null,
      narrationGain: player.volume,
    );
  }

  bool get isPlaying =>
      player.playing && player.processingState != ProcessingState.completed;
  bool get isNarrating =>
      player.playing && player.processingState == ProcessingState.ready;

  Future<void> playStory(
    Story s,
    String voice, {
    double? resumeFraction,
    bool autoplay = true,
  }) async {
    if (kIsWeb) {
      await prepareWebStory(s, voice, resumeFraction: resumeFraction);
      return;
    }
    if (loading) return;
    loading = true;
    downloading = false;
    downloadProgress = 0;
    error = null;
    failure = null;
    notifyListeners();

    try {
      if (player.playing) await player.pause();
      await ContentRepository.instance.ensureIndex();
      final cached = await AudioRepository.instance.existing(s, voice);
      late final dynamic file;
      if (cached != null) {
        file = cached;
      } else {
        downloading = true;
        notifyListeners();
        file = await AudioRepository.instance.ensureLocal(
          s,
          voice,
          onProgress: (p) {
            downloadProgress = p;
            notifyListeners();
          },
        );
        downloading = false;
      }

      story = s;
      voiceId = voice;
      position = Duration.zero;
      duration = Duration.zero;

      final loaded = await player.setAudioSource(
        AudioSource.file(
          file.path,
          tag: MediaItem(
            id: s.clipName(voice),
            title: s.title,
            artist: 'همس',
          ),
        ),
      );

      final prefs = await SharedPreferences.getInstance();
      final total = await _clipLength(loaded);
      final start = clipStart(
        resumeFraction,
        total,
        savedMs: prefs.getInt('pos:${s.clipName(voice)}') ?? 0,
      );
      if (start != null) await player.seek(start);
      if (autoplay) await resume();
    } on AudioUnavailable catch (e) {
      error = e.message;
      failure = e.kind;
    } catch (e) {
      error = e.toString();
      failure = AudioFailure.playback;
    } finally {
      loading = false;
      downloading = false;
      notifyListeners();
    }
  }

  Future<void> prepareWebStory(Story s, String voice,
      {double? resumeFraction}) async {
    error = null;
    failure = null;
    story = s;
    voiceId = voice;
    position = Duration.zero;
    duration = Duration.zero;
    final clip = ContentRepository.instance.clipFor('${s.clipName(voice)}.m4a');
    if (clip == null || !browserSupportsClips) {
      await player.pause();
      failure = clip == null ? AudioFailure.noClip : AudioFailure.unsupported;
      error = 'No playable browser audio for ${s.clipName(voice)}';
    } else {
      final loaded = await player.setAudioSource(
          AudioSource.uri(Uri.parse(clip.url)),
          preload: true);
      try {
        final prefs = await SharedPreferences.getInstance();
        final total = await _clipLength(loaded);
        final start = clipStart(
          resumeFraction,
          total,
          savedMs: prefs.getInt('pos:${s.clipName(voice)}') ?? 0,
        );
        if (start != null) await player.seek(start);
      } catch (_) {/* Playback is still available without browser storage. */}
    }
    notifyListeners();
  }

  /// How long the clip that was just loaded is, in milliseconds.
  ///
  /// setAudioSource returns the length, but not every platform fills it in by
  /// then. A length of zero used to mean "no seek", which is how changing the
  /// narrator restarted the story from the top.
  Future<int> _clipLength(Duration? loaded) async {
    final known = loaded?.inMilliseconds ?? player.duration?.inMilliseconds ?? 0;
    if (known > 0) return known;
    try {
      final d = await player.durationStream
          .firstWhere((d) => (d?.inMilliseconds ?? 0) > 0)
          .timeout(const Duration(seconds: 2));
      return d?.inMilliseconds ?? 0;
    } catch (_) {
      return player.duration?.inMilliseconds ?? 0;
    }
  }

  Future<void> startWebVoice() {
    if (player.audioSource == null || error != null) return Future.value();
    unlockAmbienceFromTap();
    unawaited(player.setVolume(1));
    return player.play().catchError((Object e) {
      error = e.toString();
      failure = AudioFailure.playback;
      notifyListeners();
    });
  }

  Future<void> switchVoice(Story s, String voice, {bool? autoplay}) async {
    if (loading) return;
    final sameStory = story?.id == s.id;
    if (sameStory && voiceId == voice && error == null) return;
    // The player is the source of truth, but its position and length can be
    // empty for a moment after a pause; the values the streams last reported
    // are the fallback, so a switch is never treated as "at the start".
    final atEnd = player.processingState == ProcessingState.completed;
    final at = player.position > Duration.zero ? player.position : position;
    final length = player.duration ??
        (duration > Duration.zero ? duration : null);
    final progress =
        sameStory ? relativeVoicePosition(at, length, atEnd: atEnd) : null;
    final shouldPlay = autoplay ??
        (!sameStory ||
            player.playing ||
            player.processingState == ProcessingState.completed);
    await playStory(s, voice, resumeFraction: progress, autoplay: shouldPlay);
  }

  Future<void> resume() async {
    if (kIsWeb) {
      await startWebVoice();
      return;
    }
    if (player.audioSource == null || loading && story == null) return;
    if (player.processingState == ProcessingState.completed) {
      await player.pause();
      await player.seek(Duration.zero);
    } else if (player.playing) {
      return;
    }
    await player.setVolume(0);
    unawaited(player.play().catchError((Object e) {
      error = e.toString();
      failure = AudioFailure.playback;
      notifyListeners();
    }));
    unawaited(_fadeIn());
  }

  Future<void> pauseForPreview() async {
    if (!player.playing) return;
    await player.pause();
    await _savePosition();
  }

  Future<void> _fadeIn() async {
    for (var i = 0; i <= 15; i++) {
      await player.setVolume(i / 15);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!player.playing) return;
    }
  }

  Future<void> pause() async {
    for (var i = 15; i >= 0; i--) {
      await player.setVolume(i / 15);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await player.pause();
    await player.setVolume(1.0);
    await _savePosition();
  }

  Future<void> toggle() async {
    if (loading || error != null) return;
    if (kIsWeb) {
      if (isPlaying) {
        await player.pause();
        await _savePosition();
      } else {
        await startWebVoice();
      }
      return;
    }
    if (player.playing && player.processingState != ProcessingState.completed) {
      await pause();
    } else {
      if (player.processingState == ProcessingState.completed &&
          player.playing) {
        await player.pause();
      }
      await resume();
    }
  }

  Future<void> seekTo(Duration d) async {
    await player.seek(d);
    await _savePosition();
  }

  Future<void> _savePosition() async {
    final s = story;
    final v = voiceId;
    if (s == null || v == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('pos:${s.clipName(v)}', player.position.inMilliseconds);
    await prefs.setString('last:story', s.id);
    await prefs.setString('last:voice', v);
  }

  Future<(String?, String?)> lastPlayed() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString('last:story'), prefs.getString('last:voice'));
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _gainSub?.cancel();
    _interruptions?.cancel();
    ambience.removeListener(notifyListeners);
    removeListener(_syncAmbience);
    ambience.dispose();
    player.dispose();
    super.dispose();
  }

  void startSleepTimer(Duration d) {
    sleep.start(d, player);
    notifyListeners();
  }

  void cancelSleepTimer() {
    sleep.cancel(player);
    notifyListeners();
  }
}

/// Preserve the approximate place across different readings, not the timestamp.
/// Where the clip that is about to play should start.
///
/// [fraction] is how far into the story the listener already was, when the
/// narrator changed; [savedMs] is the position this clip itself was left at.
/// Null means: start from the beginning.
Duration? clipStart(double? fraction, int totalMs, {int savedMs = 0}) {
  if (totalMs <= 0) return null;
  if (fraction != null) {
    final target = (fraction.clamp(0.0, .999) * totalMs).round();
    return target > 0 ? Duration(milliseconds: target) : null;
  }
  if (savedMs <= 0 || savedMs >= totalMs - 5000) return null;
  return Duration(milliseconds: savedMs);
}

double relativeVoicePosition(Duration position, Duration? duration,
    {bool atEnd = false}) {
  if (atEnd || duration == null || duration <= Duration.zero) return 0;
  return (position.inMicroseconds / duration.inMicroseconds).clamp(0.0, .999);
}
