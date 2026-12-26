import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/story_scene.dart';

/// Renders the room with nothing in it, for compositing a painted narrator.
void main() {
  final dir = Platform.environment['HAMS_PREVIEW_DIR'];
  if (dir == null) {
    test('empty band skipped', () {}, skip: 'set HAMS_PREVIEW_DIR');
    return;
  }
  testWidgets('the room with no figure', (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 400);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: ColoredBox(
        color: const Color(0xFF0D1017),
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
                child: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$dir/band-empty.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  });
}
