import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/audio/ambient_mixer.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Bed extends Fake implements AudioPlayer {
  @override
  bool playing = false;
  final levels = <double>[];
  final assets = <String>[];
  int starts = 0;
  int stops = 0;
  LoopMode? looping;
  Completer<Duration?>? loadGate;
  @override
  Future<Duration?> setAsset(String path,
      {String? package,
      bool preload = true,
      Duration? initialPosition,
      dynamic tag}) async {
    assets.add(path);
    return loadGate == null
        ? const Duration(seconds: 30)
        : await loadGate!.future;
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    looping = mode;
  }

  @override
  Future<void> setVolume(double volume) async {
    levels.add(volume);
  }

  @override
  Future<void> play() async {
    playing = true;
    starts++;
  }

  @override
  Future<void> stop() async {
    playing = false;
    stops++;
  }

  @override
  Future<void> dispose() async {
    playing = false;
  }
}

void main() {
  testWidgets('loop follows voice gain and stops on pause; off persists',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final bed = _Bed();
    final mix = AmbientMixer(player: bed);
    await mix.restore();
    expect(mix.enabled, true);
    mix.update(theme: 'rain', narrating: true, narrationGain: 1);
    await tester.pump();
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 70));
    }
    expect(bed.assets, ['assets/ambience/rain.ogg']);
    expect(bed.looping, LoopMode.one);
    expect(bed.starts, 1);
    expect(bed.levels.last, closeTo(.06, .0001));
    mix.update(theme: 'rain', narrating: true, narrationGain: .25);
    await tester.pump();
    expect(bed.levels.last, closeTo(.015, .0001));
    mix.update(theme: 'rain', narrating: false, narrationGain: .25);
    await tester.pump();
    expect(bed.playing, isFalse);
    await mix.setEnabled(false);
    mix.update(theme: 'sea', narrating: true, narrationGain: 1);
    await tester.pump();
    expect(bed.starts, 1);
    expect((await SharedPreferences.getInstance()).getBool('hams:scene_sounds'),
        isFalse);
    mix.dispose();
  });

  testWidgets('turning off scene sound fades out while narration continues',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final bed = _Bed();
    final mix = AmbientMixer(player: bed);
    mix.update(theme: 'home', narrating: true, narrationGain: 1);
    await tester.pump();
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 70));
    }
    expect(bed.playing, isTrue);
    expect(bed.levels.last, closeTo(.06, .0001));
    await mix.setEnabled(false);
    await tester.pump();
    expect(bed.playing, isTrue);
    expect(bed.levels.last, inExclusiveRange(0, .06));
    for (var i = 0; i < 9; i++) {
      await tester.pump(const Duration(milliseconds: 43));
    }
    expect(bed.levels.last, 0);
    expect(bed.playing, isFalse);
    mix.dispose();
  });

  testWidgets('an interruption during asset load cannot start stale ambience',
      (tester) async {
    final bed = _Bed()..loadGate = Completer<Duration?>();
    final mix = AmbientMixer(player: bed);
    mix.update(theme: 'travel', narrating: true, narrationGain: 1);
    await tester.pump();
    expect(bed.assets, ['assets/ambience/travel.ogg']);
    mix.update(theme: 'travel', narrating: false, narrationGain: 1);
    bed.loadGate!.complete(const Duration(seconds: 30));
    await tester.pump();
    expect(bed.starts, 0);
    mix.dispose();
  });
}
