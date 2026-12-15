import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/content_repository.dart';
import '../models/story.dart';
import 'audio_repository.dart';
import 'sleep_timer.dart';

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final PlayerService instance = PlayerService._();

  final AudioPlayer player = AudioPlayer();
  final SleepTimer sleep = SleepTimer();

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

  bool get isPlaying => player.playing;
  bool get isNarrating =>
      player.playing && player.processingState == ProcessingState.ready;

  Future<void> playStory(Story s, String voice) async {
    loading = true;
    downloading = false;
    downloadProgress = 0;
    error = null;
    failure = null;
    notifyListeners();

    try {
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
      final saved = prefs.getInt('pos:${s.clipName(voice)}') ?? 0;
      if (saved > 0 && saved < (player.duration?.inMilliseconds ?? 0) - 5000) {
        await player.seek(Duration(milliseconds: saved));
      }

      await player.setVolume(0);
      unawaited(player.play());
      _fadeIn();
    } on AudioUnavailable catch (e) {
      error = e.message;
      failure = e.kind;
    } catch (e) {
      error = e.toString();
      failure = AudioFailure.network;
    } finally {
      loading = false;
      downloading = false;
      notifyListeners();
    }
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
    if (player.playing) {
      await pause();
    } else {
      await player.setVolume(0);
      unawaited(player.play());
      _fadeIn();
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
