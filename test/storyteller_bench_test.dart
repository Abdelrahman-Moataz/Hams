import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/story_scene.dart';
import 'package:hekayat/features/player/storyteller.dart';

/// Measures what one frame of the storyteller costs to paint, and what a
/// repaint of the room behind it costs, so the stutter is a number and not a
/// guess. Run with:
///   HAMS_BENCH=1 flutter test test/storyteller_bench_test.dart
void main() {
  final on = Platform.environment['HAMS_BENCH'] != null;

  testWidgets('paint cost of the figure and the room', (tester) async {
    if (!on) return;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(390, 164);

    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: StoryScene(
          theme: 'rain',
          story: 'ar-01',
          child: Storyteller(
            talking: true,
            frame: const NarrationFrame(0, 0, 1, .6, .5, 1, 0),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    // 60 frames of the figure repainting on its own clock.
    final watch = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    watch.stop();
    // ignore: avoid_print
    print('BENCH figure 60 frames: ${watch.elapsedMilliseconds} ms '
        '(${(watch.elapsedMicroseconds / 60 / 1000).toStringAsFixed(2)} ms/frame)');

    // The whole scene rebuilt and repainted, the way a position update does.
    final watch2 = Stopwatch()..start();
    for (var i = 0; i < 30; i++) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: StoryScene(
            theme: 'rain',
            story: 'ar-01',
            child: Storyteller(
              talking: true,
              frame: NarrationFrame(0, 0, 1, .6, i / 30, 1, 0),
            ),
          ),
        ),
      ));
      await tester.pump();
    }
    watch2.stop();
    // ignore: avoid_print
    print('BENCH scene rebuild 30 frames: ${watch2.elapsedMilliseconds} ms '
        '(${(watch2.elapsedMicroseconds / 30 / 1000).toStringAsFixed(2)} ms/frame)');
  });
}
