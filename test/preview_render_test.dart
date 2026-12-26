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

  Widget figure(
    GlobalKey key, {
    StorytellerHair hair = StorytellerHair.short,
    required bool talking,
    double size = 164,
  }) {
    return RepaintBoundary(
      key: key,
      child: ColoredBox(
        color: const Color(0xFF101925),
        child: SizedBox.square(
          dimension: size,
          child: Storyteller(
            talking: talking,
            hair: hair,
            frame: talking ? speaking() : null,
          ),
        ),
      ),
    );
  }

  testWidgets('three women and the man, at the size the player draws',
      (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(720, 360);
    final key = GlobalKey();
    const hairs = [StorytellerHair.short, StorytellerHair.bun];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: const Color(0xFF0D1017),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final hair in hairs)
                figure(GlobalKey(), hair: hair, talking: true, size: 164),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final hair in hairs)
                figure(GlobalKey(), hair: hair, talking: true, size: 108),
            ]),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'figures', ratio: 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('five mouth shapes', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(820, 170);
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: const Color(0xFF101925),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final v in [0, 1, 2, 3, 4])
              SizedBox.square(
                dimension: 164,
                child: Storyteller(
                  talking: true,
                  frame: NarrationFrame(0, 0, 1,
                      v == 0 ? .02 : (v == 1 ? .58 : (v == 2 ? .92 : .46)),
                      v == 1 ? .43 : (v == 3 ? .89 : .67), 1, 0, v),
                ),
              ),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 900));
    await capture(tester, key, 'mouths', ratio: 3);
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

  testWidgets('three rain stories, painting size', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1460, 290);
    final key = GlobalKey();
    const ids = ['ar-01', 'ar-02', 'ar-03'];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF0D1017),
        child: RepaintBoundary(
          key: key,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final id in ids)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SizedBox(
                    width: 480,
                    child: StoryScene(
                      theme: 'rain',
                      story: id,
                      child: Storyteller(
                        talking: true,
                        frame: speaking(),
                        hair: StorytellerHair.bun,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'three-rain', ratio: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('six stories, six places', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(800, 690);
    final key = GlobalKey();
    const stories = [
      ('ar-01', 'rain'),
      ('ar-05', 'sea'),
      ('ar-09', 'desert'),
      ('ar-13', 'home'),
      ('ar-17', 'travel'),
      ('ar-21', 'kids'),
    ];
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF0D1017),
        child: RepaintBoundary(
          key: key,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final story in stories)
                SizedBox(
                  width: 384,
                  child: StoryScene(
                    theme: story.$2,
                    story: story.$1,
                    child: Storyteller(
                      talking: true,
                      frame: speaking(),
                      hair: StorytellerHair.bun,
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'stories');
    expect(tester.takeException(), isNull);
  });

  testWidgets('one theme, four stories', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(800, 460);
    final key = GlobalKey();
    const ids = ['ar-01', 'ar-02', 'ar-03', 'ar-04'];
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
                      hair: StorytellerHair.bun,
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1600));
    await capture(tester, key, 'scenes-rain');
    expect(tester.takeException(), isNull);
  });
}
