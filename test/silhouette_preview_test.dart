import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/story_scene.dart';
import 'package:hekayat/features/player/storyteller_silhouette.dart';

/// Three ways of seeing a narrator with no face, at the size the player draws
/// them. HAMS_PREVIEW_DIR=/tmp/preview flutter test test/silhouette_preview_test.dart
void main() {
  final dir = Platform.environment['HAMS_PREVIEW_DIR'];
  if (dir == null) {
    test('silhouette preview skipped', () {}, skip: 'set HAMS_PREVIEW_DIR');
    return;
  }

  NarrationFrame speaking() => NarrationFrame(0, 0, 1, .72, .55, 1, 0);

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  }

  testWidgets('the narrator without a face, three views', (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1400);
    final keys = [GlobalKey(), GlobalKey(), GlobalKey()];
    const views = [
      StorytellerView.back,
      StorytellerView.side,
      StorytellerView.far,
    ];
    await tester.pumpWidget(MaterialApp(
      home: ColoredBox(
        color: const Color(0xFF0D1017),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: RepaintBoundary(
                  key: keys[i],
                  child: SizedBox(
                    width: 390,
                    child: StoryScene(
                      theme: 'rain',
                      story: 'the-first-drops',
                      child: StorytellerSilhouette(
                        talking: true,
                        frame: speaking(),
                        feminine: i == 1,
                        view: views[i],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 2400));
    for (var i = 0; i < 3; i++) {
      await capture(tester, keys[i], 'silhouette-$i');
    }
  });
}
