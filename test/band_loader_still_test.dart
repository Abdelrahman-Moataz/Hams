import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/band_loader.dart';
import 'package:hekayat/features/player/story_scene.dart';

/// Renders the band loader where the narrator will be, at phone width.
void main() {
  final dir = Platform.environment['HAMS_LOADER_DIR'];
  if (dir == null) {
    test('band loader still skipped', () {}, skip: 'set HAMS_LOADER_DIR');
    return;
  }
  testWidgets('the loader in the empty band', (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 320);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: const Color(0xFF14110F),
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: RepaintBoundary(
              key: key,
              child: const SizedBox(
                width: 390,
                height: 219,
                child: StoryScene(
                  theme: 'rain',
                  story: 'the-first-drops',
                  child: BandLoader(),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    Future<void> capture(String path) async {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.25);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File(path).writeAsBytes(bytes.buffer.asUint8List());
      });
    }

    // Six moments across one 1.8 s breath, so the motion can be judged.
    for (var i = 0; i < 6; i++) {
      await capture('$dir/band-loader-$i.png');
      await tester.pump(const Duration(milliseconds: 300));
    }
  });
}
