import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/storyteller.dart';

/// Renders the two faces big, side by side, for a look review.
///   HAMS_PREVIEW_DIR=/tmp/preview flutter test test/face_probe_test.dart
void main() {
  final dir = Platform.environment['HAMS_PREVIEW_DIR'];
  if (dir == null) {
    test('face probe skipped', () {}, skip: 'set HAMS_PREVIEW_DIR');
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

  Widget figure(GlobalKey key, StorytellerHair hair) => RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: const Color(0xFF101925),
          child: SizedBox.square(
            dimension: 240,
            child: Storyteller(
              talking: true,
              hair: hair,
              frame: speaking(),
            ),
          ),
        ),
      );

  testWidgets('the two faces at four times the player size', (tester) async {
    Directory(dir).createSync(recursive: true);
    tester.view.devicePixelRatio = 1;
    final man = GlobalKey();
    final woman = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          figure(man, StorytellerHair.short),
          figure(woman, StorytellerHair.bun),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
    await capture(tester, man, 'face-man');
    await capture(tester, woman, 'face-woman');
    await tester.pump(const Duration(milliseconds: 1400));
    await capture(tester, man, 'face-man-turn');
    await capture(tester, woman, 'face-woman-turn');
  });
}
