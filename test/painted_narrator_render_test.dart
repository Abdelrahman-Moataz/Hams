import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/painted_narrator.dart';
import 'package:hekayat/features/player/story_scene.dart';

/// Renders the painted narrator band exactly as the player shows it.
///
/// HAMS_STILL_DIR=/tmp/preview/painted   writes one still per gender
/// HAMS_FRAMES_DIR=/tmp/preview/frames   writes a numbered frame sequence
/// HAMS_FRAMES_SECONDS=16 HAMS_FRAMES_FPS=12 HAMS_FRAMES_FROM=6.0
/// HAMS_FRAME_MOUTH=0.7                  one still at a fixed mouth opening
void main() {
  /// The real first story, so the mouth keeps the pace it keeps in the app.
  final story = () {
    final data =
        jsonDecode(File('assets/data/stories.json').readAsStringSync()) as Map;
    final stories = (data['languages'] as Map)['ar'] as List;
    final found = stories.firstWhere((s) => (s as Map)['id'] == 'ar-01');
    return found as Map;
  }();

  Future<void> pumpBand(
    WidgetTester tester, {
    required bool feminine,
    required Duration position,
    required Duration duration,
    required NarrationTimeline timeline,
    required double width,
    bool playing = false,
    double? mouth,
    double? blink,
    Key? key,
  }) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF14110F),
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: width,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: StoryScene(
                  theme: story['theme'] as String,
                  story: story['id'] as String,
                  child: PaintedNarrator(
                    feminine: feminine,
                    clipId: 'ar-karim-01',
                    timeline: timeline,
                    duration: duration,
                    position: position,
                    playing: playing,
                    debugMouthOpen: mouth,
                    debugBlink: blink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
  }

  testWidgets('painted narrator stills and frames', (tester) async {
    final debugDir = Platform.environment['HAMS_DEBUG_DIR'];
    final blinkDir = Platform.environment['HAMS_BLINK_DIR'];
    final stillDir = Platform.environment['HAMS_STILL_DIR'];
    final framesDir = Platform.environment['HAMS_FRAMES_DIR'];
    if (stillDir == null &&
        framesDir == null &&
        debugDir == null &&
        blinkDir == null) {
      return;
    }

    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final timeline =
        NarrationTimeline((story['paragraphs'] as List).cast<String>());
    final duration = const Duration(milliseconds: 188280);
    final key = GlobalKey();
    final width = 390.0;

    Future<void> capture(String path) async {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.25);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File(path).writeAsBytes(bytes.buffer.asUint8List());
      });
    }

    // The image decodes asynchronously; let it land before the first capture.
    await tester
        .runAsync(() => Future.delayed(const Duration(milliseconds: 200)));

    if (debugDir != null) {
      Directory(debugDir).createSync(recursive: true);
      for (final feminine in [false, true]) {
        for (final state in [
          ('closed', 0.0, 0.0),
          ('half', 0.5, 0.0),
          ('open', 1.0, 0.0),
          ('blink', 0.0, 1.0),
        ]) {
          await pumpBand(tester,
              feminine: feminine,
              position: const Duration(seconds: 9),
              duration: duration,
              timeline: timeline,
              width: width,
              mouth: state.$2,
              blink: state.$3,
              key: key);
          await tester.runAsync(
              () => Future.delayed(const Duration(milliseconds: 120)));
          await tester.pump(const Duration(milliseconds: 16));
          await capture(
              '$debugDir/${feminine ? 'woman' : 'man'}-${state.$1}.png');
        }
      }
    }

    if (blinkDir != null) {
      Directory(blinkDir).createSync(recursive: true);
      // Build once and let the painting decode, or the first still is blank.
      await pumpBand(tester,
          feminine: false,
          position: const Duration(seconds: 9),
          duration: duration,
          timeline: timeline,
          width: width,
          mouth: 0.0,
          blink: 0.0,
          key: key);
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 1500)));
      await tester.pump(const Duration(milliseconds: 16));
      // Two passes: the painting only lands in the painter after a few pumps,
      // so the first pass warms the state and the second one is captured.
      for (var pass = 0; pass < 2; pass++) {
        for (final feminine in [false, true]) {
          for (var i = 0; i <= 8; i++) {
            final v = i / 8;
            await pumpBand(tester,
                feminine: feminine,
                position: const Duration(seconds: 9),
                duration: duration,
                timeline: timeline,
                width: width,
                mouth: 0.0,
                blink: v,
                key: key);
            await tester.runAsync(
                () => Future.delayed(const Duration(milliseconds: 400)));
            await tester.pump(const Duration(milliseconds: 16));
            await capture(
                '$blinkDir/${feminine ? 'woman' : 'man'}-blink-$i.png');
          }
        }
      }
    }

    if (stillDir != null) {
      Directory(stillDir).createSync(recursive: true);
      for (final feminine in [false, true]) {
        await pumpBand(tester,
            feminine: feminine,
            position: const Duration(seconds: 9),
            duration: duration,
            timeline: timeline,
            width: width,
            key: key);
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
        await tester.pump(const Duration(milliseconds: 16));
        await capture('$stillDir/${feminine ? 'woman' : 'man'}.png');
      }
    }

    if (framesDir != null) {
      Directory(framesDir).createSync(recursive: true);
      final fps = int.parse(Platform.environment['HAMS_FRAMES_FPS'] ?? '12');
      final seconds =
          double.parse(Platform.environment['HAMS_FRAMES_SECONDS'] ?? '16');
      final from =
          double.parse(Platform.environment['HAMS_FRAMES_FROM'] ?? '0');
      final total = (seconds * fps).round();
      // Let the painting decode before the first frame, or frame 0 is blank.
      await pumpBand(tester,
          feminine: false,
          position: Duration(milliseconds: (from * 1000).round()),
          duration: duration,
          timeline: timeline,
          width: width,
          key: key);
      await tester
          .runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < total; i++) {
        final at = Duration(milliseconds: ((from + i / fps) * 1000).round());
        await pumpBand(tester,
            feminine: false,
            position: at,
            duration: duration,
            timeline: timeline,
            width: width,
            key: key);
        await capture('$framesDir/frame-${i.toString().padLeft(3, '0')}.png');
      }
    }
  });
}
