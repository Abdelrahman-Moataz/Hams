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
      await prepareWebStory(s, voice);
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

      await player.setAudioSource(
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
      final total = player.duration?.inMilliseconds ?? 0;
      final saved = resumeFraction == null
          ? prefs.getInt('pos:${s.clipName(voice)}') ?? 0
          : (resumeFraction * total).round();
      if (saved > 0 && saved < total - (resumeFraction == null ? 5000 : 0)) {
        await player.seek(Duration(milliseconds: saved));
      }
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

  Future<void> prepareWebStory(Story s, String voice) async {
    error = null;
    failure = null;
    story = s;
    voiceId = voice;
    position = Duration.zero;
    duration = Duration.zero;
    final clip = ContentRepository.instance.clipFor('${s.clipName(voice)}.ogg');
    if (clip == null || !browserSupportsClips) {
      await player.pause();
      failure = clip == null ? AudioFailure.noClip : AudioFailure.unsupported;
      error = 'No playable browser audio for ${s.clipName(voice)}';
    } else {
      await player.setAudioSource(AudioSource.uri(Uri.parse(clip.url)),
          preload: false);
      try {
        final prefs = await SharedPreferences.getInstance();
        final from = prefs.getInt('pos:${s.clipName(voice)}') ?? 0;
        if (story?.id == s.id &&
            voiceId == voice &&
            from > 0 &&
            !player.playing) {
          await player.seek(Duration(milliseconds: from));
        }
      } catch (_) {/* Playback is still available without browser storage. */}
    }
    notifyListeners();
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
    final progress = sameStory
        ? relativeVoicePosition(player.position, player.duration,
            atEnd: player.processingState == ProcessingState.completed)
        : null;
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
double relativeVoicePosition(Duration position, Duration? duration,
    {bool atEnd = false}) {
  if (atEnd || duration == null || duration <= Duration.zero) return 0;
  return (position.inMicroseconds / duration.inMicroseconds).clamp(0.0, .999);
}
