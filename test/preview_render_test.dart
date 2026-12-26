import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/story_scene.dart';
import 'package:hekayat/features/player/storyteller.dart';

/// Writes preview stills for a look review. Run with:
///   HAMS_PREVIEW_DIR=/tmp/preview flutter test test/preview_render_test.dart
/// Nothing is asserted here beyond "it drew".
void main() {
  final dir = Platform.environment['HAMS_PREVIEW_DIR'];
  if (dir == null) {
    test('preview render skipped', () {}, skip: 'set HAMS_PREVIEW_DIR');
    return;
  }

  NarrationFrame speaking() =>
      NarrationFrame(0, 0, 1, .72, .55, 1, 0);

  Future<void> capture(WidgetTester tester, GlobalKey key, String name,
      {double ratio = 2}) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: ratio);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  }

  Widget figure(GlobalKey key, {required bool feminine, required bool talking}) {
    return RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: const Color(0xFF101925),
        child: SizedBox.square(
          dimension: 240,
          child: Storyteller(
            talking: talking,
            feminine: feminine,
            frame: talking ? speaking() : null,
          ),
        ),
      ),
    );
  }

  testWidgets('four figures', (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(960, 240);
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          figure(GlobalKey(), feminine: false, talking: true),
          figure(GlobalKey(), feminine: true, talking: true),
          figure(GlobalKey(), feminine: false, talking: false),
          figure(GlobalKey(), feminine: true, talking: false),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'figures');
    expect(tester.takeException(), isNull);
  });

  testWidgets('one phrase, six moments', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(240, 240);
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: const Color(0xFF101925),
          child: SizedBox.square(
            dimension: 240,
            child: Storyteller(talking: true, frame: speaking()),
          ),
        ),
      ),
    ));
    // Six moments of the same phrase: the hand comes up, holds, settles.
    var index = 0;
    for (final step in [200, 420, 420, 460, 600, 900]) {
      await tester.pump(Duration(milliseconds: step));
      await capture(tester, key, 'phrase-$index');
      index++;
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('same theme, four stories', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(800, 460);
    final key = GlobalKey();
    final ids = ['ar-01', 'ar-02', 'ar-03', 'ar-04'];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF0D1017),
        child: RepaintBoundary(
          key: key,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final id in ids)
                SizedBox(
                  width: 384,
                  child: StoryScene(
                    theme: 'rain',
                    story: id,
                    child: Storyteller(
                      talking: true,
                      frame: speaking(),
                      feminine: true,
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      for (final path in sceneAssets.values) {
        await precacheImage(AssetImage(path), key.currentContext!);
      }
    });
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'scenes-rain');
    expect(tester.takeException(), isNull);
  });
}
