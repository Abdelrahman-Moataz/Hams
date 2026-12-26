import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/storyteller.dart';
import 'package:hekayat/features/player/storyteller_performance.dart';

NarrationFrame frame({
  double mouthOpen = .6,
  double mouthWidth = .5,
  double eyeOpen = 1,
  double browLift = 0,
  int paragraph = 0,
}) =>
    NarrationFrame(paragraph, 0, 1, mouthOpen, mouthWidth, eyeOpen, browLift);

StorytellerPose poseAt(
  double clock, {
  bool talking = true,
  NarrationFrame? frame,
  int paragraph = 0,
  double sinceParagraph = 1.5,
}) =>
    StorytellerPerformance.pose(
      clock: clock,
      talking: talking,
      frame: frame,
      paragraph: paragraph,
      sinceParagraph: sinceParagraph,
    );

void main() {
  group('what the body does', () {
    test('resting: eyes closed, no gesture, still breathing', () {
      final pose = poseAt(.4, talking: false);
      expect(pose.eyes, 0);
      expect(pose.gesture, 0);
      expect(pose.mouthOpen, 0);
      expect(pose.breathe, inInclusiveRange(0, 1));
      expect(pose.sway.abs(), lessThan(1));
    });

    test('speaking follows the timeline for the mouth and the eyes', () {
      final pose = poseAt(1.0, frame: frame(mouthOpen: .7, mouthWidth: .8));
      expect(pose.eyes, greaterThan(.9));
      expect(pose.mouthOpen, .7);
      expect(pose.mouthWidth, .8);
    });

    test('the eyes blink about once every four seconds', () {
      // The blink sits at the top of each period: closed there, open after.
      expect(poseAt(4.365, frame: frame()).eyes, lessThan(.25));
      expect(poseAt(1.0, frame: frame()).eyes, greaterThan(.9));
      expect(poseAt(8.665, frame: frame()).eyes, lessThan(.25));
    });

    test('a phrase begins with a gesture and settles again', () {
      expect(poseAt(1.0, sinceParagraph: .1).gesture, 0);
      expect(poseAt(1.0, sinceParagraph: 1.6).gesture, greaterThan(.4));
      expect(poseAt(1.0, sinceParagraph: 5.2).gesture, lessThan(.05));
    });

    test('the gesture changes shoulders from one phrase to the next', () {
      final first = poseAt(1.0, paragraph: 0, sinceParagraph: 1.6);
      final second = poseAt(1.0, paragraph: 0, sinceParagraph: 6.6 + 1.6);
      expect(first.gesture, greaterThan(.3));
      expect(second.gesture, greaterThan(.3));
      expect(first.gestureSide, isNot(second.gestureSide));
    });

    test('the arm rises joint by joint: shoulder, then elbow, then hand', () {
      expect(poseAt(1.0, talking: false).handLift, 0);
      expect(poseAt(1.0, talking: false).elbowLift, 0);

      // A moment into the rise the elbow is further along than the hand:
      // the arm folds first and the hand arrives last.
      final rising = poseAt(1.0, sinceParagraph: 1.0);
      expect(rising.gesture, greaterThan(.5));
      expect(rising.elbowLift, greaterThan(rising.handLift));
      expect(rising.handLift, greaterThan(0));

      // Held: all three are up.
      final held = poseAt(1.0, sinceParagraph: 1.6);
      expect(held.gesture, greaterThan(.3));
      expect(held.elbowLift, greaterThan(.3));
      expect(held.handLift, greaterThan(.3));

      // Between phrases the arm is down again.
      expect(poseAt(1.0, sinceParagraph: 5.2).handLift, lessThan(.05));
      expect(poseAt(1.0, sinceParagraph: 5.2).elbowLift, lessThan(.05));
    });

    test('the wrist only turns while the hand is up', () {
      expect(poseAt(1.0, sinceParagraph: 5.2).wrist, 0);
      expect(poseAt(1.0, sinceParagraph: 1.6).wrist.abs(), lessThanOrEqualTo(.5));
      expect(poseAt(1.0, talking: false).wrist, 0);
    });

    test('a question lifts the brows and the chin', () {
      final plain = poseAt(1.0, frame: frame());
      final asking = poseAt(1.0, frame: frame(browLift: 1));
      expect(asking.browLift, 1);
      expect(asking.browLift, greaterThan(plain.browLift));
      expect(asking.nod, lessThan(plain.nod));
      expect(asking.headTilt, lessThan(plain.headTilt));
    });

    test('the same moment always gives the same pose', () {
      final a = poseAt(2.4, frame: frame(), paragraph: 3, sinceParagraph: 1.2);
      final b = poseAt(2.4, frame: frame(), paragraph: 3, sinceParagraph: 1.2);
      expect(a.toString(), b.toString());
    });

    test('nothing leaves its range over a long telling', () {
      for (var clock = 0.0; clock < 30; clock += .37) {
        for (final paragraph in [0, 1, 2, 3]) {
          final pose = poseAt(clock,
              frame: frame(browLift: (clock % 3) < 1 ? 1 : 0),
              paragraph: paragraph,
              sinceParagraph: clock % 7);
          expect(pose.breathe, inInclusiveRange(0, 1));
          expect(pose.eyes, inInclusiveRange(0, 1));
          expect(pose.mouthOpen, inInclusiveRange(0, 1));
          expect(pose.mouthWidth, inInclusiveRange(0, 1));
          expect(pose.gesture, inInclusiveRange(0, 1));
          expect(pose.gestureSide.abs(), 1);
          expect(pose.sway.abs(), lessThanOrEqualTo(1));
          expect(pose.lean.abs(), lessThanOrEqualTo(1));
          expect(pose.headTurn.abs(), lessThanOrEqualTo(1));
          expect(pose.nod.abs(), lessThanOrEqualTo(1));
          expect(pose.handLift, inInclusiveRange(0, 1));
          expect(pose.elbowLift, inInclusiveRange(0, 1));
          expect(pose.handSide.abs(), 1);
          expect(pose.wrist.abs(), lessThanOrEqualTo(.5));
          expect(pose.restHand, inInclusiveRange(0, 1));
        }
      }
    });
  });

  group('the drawing', () {
    Widget host(GlobalKey key,
        {required bool talking, NarrationFrame? frame, bool feminine = false}) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.square(
              dimension: 180,
              child: Storyteller(
                  talking: talking, frame: frame, feminine: feminine),
            ),
          ),
        ),
      );
    }

    Future<List<int>> shot(WidgetTester tester, GlobalKey key) async {
      late List<int> bytes;
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        bytes = data!.buffer.asUint8List();
      });
      return bytes;
    }

    int differing(List<int> a, List<int> b) {
      var count = 0;
      for (var i = 0; i < a.length; i += 4) {
        if ((a[i] - b[i]).abs() > 6 ||
            (a[i + 1] - b[i + 1]).abs() > 6 ||
            (a[i + 2] - b[i + 2]).abs() > 6) {
          count++;
        }
      }
      return count;
    }

    testWidgets('the figure keeps moving on its own', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(host(key, talking: true, frame: frame()));
      final first = await shot(tester, key);
      await tester.pump(const Duration(milliseconds: 1400));
      final later = await shot(tester, key);
      expect(differing(first, later), greaterThan(200));

      await tester.pump(const Duration(milliseconds: 400));
      final again = await shot(tester, key);
      expect(differing(later, again), greaterThan(50));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a woman narrator draws a woman, the same storyteller',
        (tester) async {
      final man = GlobalKey();
      await tester.pumpWidget(host(man, talking: true, frame: frame()));
      await tester.pump(const Duration(milliseconds: 600));
      final masculine = await shot(tester, man);

      final woman = GlobalKey();
      await tester
          .pumpWidget(host(woman, talking: true, frame: frame(), feminine: true));
      await tester.pump(const Duration(milliseconds: 600));
      final feminine = await shot(tester, woman);

      // The hair and the jaw change; the face and the clothes stay the same,
      // so the difference is real but not a different character.
      expect(differing(masculine, feminine), greaterThan(600));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the telling hand moves on its own between phrases',
        (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(host(key, talking: true, frame: frame()));
      await tester.pump(const Duration(milliseconds: 1600));
      final raised = await shot(tester, key);
      await tester.pump(const Duration(milliseconds: 400));
      final later = await shot(tester, key);
      expect(differing(raised, later), greaterThan(20));
    });

    testWidgets('a new paragraph moves it, and resting closes the eyes',
        (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(host(key, talking: true, frame: frame()));
      await tester.pump(const Duration(milliseconds: 800));
      final speaking = await shot(tester, key);

      await tester
          .pumpWidget(host(key, talking: true, frame: frame(paragraph: 1)));
      await tester.pump(const Duration(milliseconds: 900));
      final secondParagraph = await shot(tester, key);
      expect(differing(speaking, secondParagraph), greaterThan(100));

      await tester.pumpWidget(host(key, talking: false));
      await tester.pump(const Duration(milliseconds: 300));
      final resting = await shot(tester, key);
      expect(differing(secondParagraph, resting), greaterThan(100));
      expect(tester.takeException(), isNull);
    });
  });
}
