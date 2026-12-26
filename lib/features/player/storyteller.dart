import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'narration_timeline.dart';
import 'storyteller_performance.dart';

/// How the storyteller wears their hair. The short cut is the man; the three
/// others are the women, kept in the same colour and the same drawing so it
/// stays the same storyteller.
enum StorytellerHair { short, bob, long, bun }

/// The figure who sits behind the table and tells the story.
///
/// Drawn with [Canvas] calls only: no images, no fonts, no network, so it
/// stays sharp at any size and costs nothing to ship. What the body does comes
/// from [StorytellerPerformance]; this file only decides how it looks.
///
/// The eyes rest closed and open to soft crescents while speaking, so a paused
/// screen reads as someone resting rather than someone staring. The body is
/// cropped at the table and a hand comes up from behind it to gesture, so the
/// figure reads as seated there.
class Storyteller extends StatefulWidget {
  const Storyteller({
    super.key,
    required this.talking,
    this.frame,
    this.size,
    this.feminine = false,
    this.hair,
  });

  /// True while the narration is playing.
  final bool talking;
  final NarrationFrame? frame;

  /// The narrator is a woman, so the figure is one. Same face, same warmth,
  /// same clothes: a softer jaw and a woman's hair, nothing else restyled.
  final bool feminine;

  /// Overrides the hair for a look review. Defaults from [feminine].
  final StorytellerHair? hair;

  /// Side of the square drawing area. Null fills the space it is given.
  final double? size;

  @override
  State<Storyteller> createState() => _StorytellerState();
}

class _StorytellerState extends State<Storyteller>
    with SingleTickerProviderStateMixin {
  /// Seconds since the figure appeared. The drawing listens to this and
  /// repaints, so the widget tree is not rebuilt every frame.
  final ValueNotifier<double> _clock = ValueNotifier(0);
  late final Ticker _ticker;
  int _paragraph = 0;
  double _paragraphStart = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _clock.value = elapsed.inMicroseconds / 1000000;
    })..start();
  }

  @override
  void didUpdateWidget(Storyteller old) {
    super.didUpdateWidget(old);
    final paragraph = widget.frame?.paragraph;
    if (!old.talking && widget.talking) {
      // Playback started: the first gesture belongs to this moment.
      _paragraph = paragraph ?? _paragraph;
      _paragraphStart = _clock.value;
    } else if (paragraph != null && paragraph != _paragraph) {
      _paragraph = paragraph;
      _paragraphStart = _clock.value;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = _FigurePainter(
      clock: _clock,
      talking: widget.talking,
      frame: widget.talking ? widget.frame : null,
      paragraph: _paragraph,
      paragraphStart: _paragraphStart,
      hair: widget.hair ?? (widget.feminine ? StorytellerHair.bob : StorytellerHair.short),
    );
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(painter: painter),
      ),
    );
  }
}

class _Palette {
  static const skinTop = Color(0xFFDDB094);
  static const skinBottom = Color(0xFFC08F72);
  static const skinMid = Color(0xFFD2A183);
  static const hairLight = Color(0xFF4A342B);
  static const hairDark = Color(0xFF33221C);
  static const clothTop = Color(0xFF9A6152);
  static const clothBottom = Color(0xFF7A4A3E);
  static const clothSeam = Color(0xFF6B4038);
  static const neck = Color(0xFFC08E70);
  static const feature = Color(0xFF4A3228);
  static const brow = Color(0xFF6B4A3C);
  static const nose = Color(0xFFA9765C);
  static const mouth = Color(0xFF7C4A3D);
  static const mouthOpen = Color(0xFF6E3C32);
  static const mouthOpenLight = Color(0xFF8A4E42);
  static const rim = Color(0xFFFFC48A);
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.clock,
    required this.talking,
    required this.frame,
    required this.paragraph,
    required this.paragraphStart,
    required this.hair,
  }) : super(repaint: clock);

  final ValueListenable<double> clock;
  final bool talking;
  final NarrationFrame? frame;
  final int paragraph;
  final double paragraphStart;
  final StorytellerHair hair;

  bool get feminine => hair != StorytellerHair.short;

  /// Where the table hides the rest of the body, in drawing units.
  static const double tableLine = 226;

  /// The head is drawn once, in the coordinates it was designed in, then
  /// scaled into the figure.
  static const Offset headCenter = Offset(120, 92);
  static const double headWidth = .60;
  static const double headHeight = .66;

  /// The top of the neck, where the head turns from.
  static const Offset neckTop = Offset(120, 126);

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.value;
    final pose = StorytellerPerformance.pose(
      clock: now,
      talking: talking,
      frame: frame,
      paragraph: paragraph,
      sinceParagraph: now - paragraphStart,
    );

    canvas.save();
    canvas.scale(size.width / 240.0);

    _glow(canvas, pose);

    // The whole body leans and shifts weight from the base of the figure.
    canvas.save();
    canvas.translate(120, 240);
    canvas.rotate(pose.sway * .012 + pose.lean * .030);
    canvas.translate(-120, -240);

    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(0, 0, 240, tableLine));
    if (hair == StorytellerHair.long) _hairBack(canvas, pose);
    _neck(canvas);
    _torso(canvas, pose);
    _hand(canvas, pose);
    _head(canvas, pose);
    canvas.restore();

    canvas.restore();
    canvas.restore();
  }

  // --------------------------------------------------------------- body ----

  void _neck(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(feminine ? 110 : 108, 112)
        ..lineTo(feminine ? 130 : 132, 112)
        ..lineTo(feminine ? 133 : 134, 144)
        ..quadraticBezierTo(120, feminine ? 150 : 152, feminine ? 107 : 106, 144)
        ..close(),
      Paint()..color = _Palette.neck,
    );
    // The jaw's shadow keeps the head from floating off the neck.
    canvas.drawPath(
      Path()
        ..moveTo(106, 112)
        ..quadraticBezierTo(120, 134, 134, 112)
        ..close(),
      Paint()..color = const Color(0x33000000),
    );
  }

  void _torso(Canvas canvas, StorytellerPose pose) {
    final breath = 1.6 * pose.breathe;
    // A gesture lifts the shoulder that leads it: a shrug, not a wave.
    final left = breath + 6.0 * pose.gesture * (pose.gestureSide < 0 ? 1 : 0);
    final right = breath + 6.0 * pose.gesture * (pose.gestureSide > 0 ? 1 : 0);
    final cloth = Path()
      ..moveTo(66, 250)
      ..cubicTo(58, 212, 52, 188, 55, 172 - left)
      ..cubicTo(58, 157 - left, 74, 147 - left, 92, 143 - left)
      ..cubicTo(102, 141 - left, 108, 140 - left, 112, 140 - left)
      ..lineTo(128, 140 - right)
      ..cubicTo(132, 140 - right, 138, 141 - right, 148, 143 - right)
      ..cubicTo(166, 147 - right, 182, 157 - right, 185, 172 - right)
      ..cubicTo(188, 188, 182, 212, 174, 250)
      ..close();
    canvas.drawPath(
      cloth,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.clothTop, _Palette.clothBottom],
        ).createShader(const Rect.fromLTWH(55, 140, 130, 110)),
    );

    // The garment's edge runs along the shoulders, so the chest is not a
    // single flat shape.
    canvas.drawPath(
      Path()
        ..moveTo(58, 170 - left)
        ..cubicTo(62, 155 - left, 76, 146 - left, 93, 142 - left)
        ..cubicTo(102, 140 - left, 108, 139 - left, 112, 139 - left)
        ..lineTo(128, 139 - right)
        ..cubicTo(132, 139 - right, 138, 140 - right, 147, 142 - right)
        ..cubicTo(164, 146 - right, 178, 155 - right, 182, 170 - right),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // The collar opening, then the fold where the cloth crosses over.
    canvas.drawPath(
      Path()
        ..moveTo(108, 142 - left)
        ..quadraticBezierTo(120, 157 - breath, 132, 142 - right),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(120, 165 - breath)
        ..cubicTo(136, 176, 150, 194, 158, 214),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // The inner edge of each arm, so the chest is not one flat slab.
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(120 + side * 34, 174)
          ..cubicTo(120 + side * 38, 190, 120 + side * 40, 204,
              120 + side * 40, 222),
        Paint()
          ..color = _Palette.clothSeam.withValues(alpha: .30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // The lamp sits on the right of every scene, so that shoulder catches
    // a little of it.
    canvas.drawPath(
      Path()
        ..moveTo(170, 151 - right)
        ..cubicTo(180, 168, 184, 194, 182, 232)
        ..lineTo(166, 232)
        ..cubicTo(166, 196, 160, 174, 148, 161 - right)
        ..close(),
      Paint()..color = _Palette.rim.withValues(alpha: .10),
    );
  }

  /// The arm that tells the story.
  ///
  /// Built the way an arm is built: a shoulder that does not move, an upper
  /// arm to the elbow, a forearm to the wrist, and the hand on the end of it.
  /// Each joint is driven on its own, the shoulder leading and the hand
  /// arriving last, and the hand always follows the line of the forearm
  /// instead of turning on its own. The elbow stays below and outside the
  /// wrist, which is the limit a real elbow has.
  void _hand(Canvas canvas, StorytellerPose pose) {
    final side = pose.handSide.isNegative ? -1.0 : 1.0;
    final handLift = pose.handLift.clamp(0.0, 1.0);
    final elbowLift = pose.elbowLift.clamp(0.0, 1.0);
    final rest = pose.restHand.clamp(0.0, 1.0);

    // The shoulder is a fixed point on the body.
    final shoulder = Offset(120 + side * 34, 172);
    // The elbow drops and tucks as the arm comes up; it does not swing.
    final elbow = Offset(
      120 + side * (50 - 4 * elbowLift),
      207 - 7 * elbowLift - 1.6 * rest,
    );
    // The wrist travels out and up, then in, so the hand does not cut the
    // corner the way a straight interpolation would.
    final restWrist = Offset(120 + side * 52, 214 - 1.6 * rest);
    final upWrist = Offset(120 + side * 42, 178);
    final swing = Offset(120 + side * 66, 197);
    final wrist = _quad(restWrist, swing, upWrist, handLift);

    // Upper arm, then forearm, drawn as limbs with a joint between them.
    _limb(canvas, shoulder, elbow, 19, 16);
    canvas.drawCircle(elbow, 8.4, Paint()..color = _Palette.clothBottom);
    _limb(canvas, elbow, wrist, 16, 12.5);
    // The lamp finds the outer edge of the whole arm.
    canvas.drawPath(
      Path()
        ..moveTo(shoulder.dx + side * 7, shoulder.dy + 2)
        ..quadraticBezierTo(elbow.dx + side * 8, elbow.dy, wrist.dx + side * 6,
            wrist.dy),
      Paint()
        ..color = _Palette.clothTop.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );

    // The hand continues the forearm: its angle comes from the forearm, not
    // from the clock, so the wrist bends the way a wrist bends.
    final line = wrist - elbow;
    final angle = math.atan2(line.dy, line.dx);

    canvas.save();
    canvas.translate(wrist.dx, wrist.dy);
    canvas.rotate(angle - math.pi / 2 + pose.wrist * .16);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, -4), width: 22, height: 11),
          const Radius.circular(5)),
      Paint()..color = _Palette.clothSeam,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 7), width: 21, height: 24),
      Paint()..color = _Palette.skinMid,
    );
    // Fingers shorten toward the little finger, and the middle one reaches
    // furthest, the way a relaxed hand actually sits.
    for (final finger in [
      (x: -6.6, y: 19.6, h: 10.4),
      (x: -2.2, y: 21.4, h: 12.6),
      (x: 2.2, y: 21.0, h: 12.2),
      (x: 6.6, y: 19.2, h: 10.0),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(finger.x, finger.y),
                width: 4.7,
                height: finger.h),
            const Radius.circular(2.35)),
        Paint()..color = _Palette.skinTop,
      );
    }
    // The thumb comes off the side of the palm, nearer the wrist.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(-side * 9.6, 4.0), width: 6.4, height: 11),
          const Radius.circular(3.2)),
      Paint()..color = _Palette.skinMid,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(4, 4), width: 7, height: 12),
      Paint()..color = _Palette.rim.withValues(alpha: .14),
    );
    canvas.restore();
  }

  /// A tapered limb between two joints, round at both ends.
  void _limb(Canvas canvas, Offset from, Offset to, double w0, double w1) {
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < .01) return;
    final nx = -dy / len;
    final ny = dx / len;
    canvas.drawPath(
      Path()
        ..moveTo(from.dx + nx * w0 / 2, from.dy + ny * w0 / 2)
        ..lineTo(to.dx + nx * w1 / 2, to.dy + ny * w1 / 2)
        ..lineTo(to.dx - nx * w1 / 2, to.dy - ny * w1 / 2)
        ..lineTo(from.dx - nx * w0 / 2, from.dy - ny * w0 / 2)
        ..close(),
      Paint()..color = _Palette.clothBottom,
    );
    canvas.drawCircle(from, w0 / 2, Paint()..color = _Palette.clothBottom);
    canvas.drawCircle(to, w1 / 2, Paint()..color = _Palette.clothBottom);
  }

  Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return Offset(
      u * u * a.dx + 2 * u * t * b.dx + t * t * c.dx,
      u * u * a.dy + 2 * u * t * b.dy + t * t * c.dy,
    );
  }

  /// Hair that falls behind the shoulders, drawn before the sweater so it is
  /// behind it rather than lying on the chest.
  void _hairBack(Canvas canvas, StorytellerPose pose) {
    final lean = pose.headTurn * 1.5;
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(120 + lean + side * 30, 112)
          ..cubicTo(120 + lean + side * 56, 126, 120 + lean + side * 60, 158,
              120 + lean + side * 54, 196)
          ..cubicTo(120 + lean + side * 46, 200, 120 + lean + side * 34, 198,
              120 + lean + side * 32, 190)
          ..cubicTo(120 + lean + side * 38, 158, 120 + lean + side * 38, 130,
              120 + lean + side * 26, 118)
          ..close(),
        Paint()..color = _Palette.hairDark,
      );
    }
  }

  // --------------------------------------------------------------- head ----

  void _head(Canvas canvas, StorytellerPose pose) {
    canvas.save();
    // Turn and nod about the top of the neck, then draw the head at the size
    // and place the figure needs.
    canvas.translate(neckTop.dx, neckTop.dy);
    canvas.rotate(pose.headTilt * .17 + pose.headTurn * .05);
    canvas.translate(-neckTop.dx, -neckTop.dy);
    canvas.translate(pose.headTurn * 4.0, pose.nod * 3.6);
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.scale(headWidth, headHeight);
    canvas.translate(-120, -102);

    // The mass of hair behind the head. It is what makes the silhouette read
    // before any detail does, so it is drawn first and never over the face.
    switch (hair) {
      case StorytellerHair.short:
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(120, 100), width: 106, height: 118),
          Paint()..color = _Palette.hairDark,
        );
      case StorytellerHair.bob:
        canvas.drawPath(
          Path()
            ..moveTo(120, 40)
            ..cubicTo(168, 40, 178, 78, 176, 118)
            ..cubicTo(174, 140, 170, 152, 164, 160)
            ..lineTo(150, 156)
            ..cubicTo(158, 138, 160, 116, 156, 96)
            ..cubicTo(146, 78, 132, 72, 120, 72)
            ..cubicTo(108, 72, 94, 78, 84, 96)
            ..cubicTo(80, 116, 82, 138, 90, 156)
            ..lineTo(76, 160)
            ..cubicTo(70, 152, 66, 140, 64, 118)
            ..cubicTo(62, 78, 72, 40, 120, 40)
            ..close(),
          Paint()..color = _Palette.hairDark,
        );
      case StorytellerHair.long:
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(120, 94), width: 99, height: 106),
          Paint()..color = _Palette.hairDark,
        );
      case StorytellerHair.bun:
        canvas.drawCircle(
            const Offset(120, 38), 26, Paint()..color = _Palette.hairDark);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(120, 98), width: 104, height: 112),
          Paint()..color = _Palette.hairDark,
        );
    }

    // ears
    for (final x in [77.0, 163.0]) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x, 107),
            width: feminine ? 10 : 12,
            height: feminine ? 15 : 18),
        Paint()..color = _Palette.skinBottom,
      );
    }

    // The face: a little narrower through the jaw for the woman, and the
    // same warm skin either way.
    canvas.drawOval(
      Rect.fromCenter(
          center: const Offset(120, 102),
          width: feminine ? 86 : 92,
          height: feminine ? 98 : 100),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.skinTop, _Palette.skinMid, _Palette.skinBottom],
          stops: [0.0, 0.6, 1.0],
        ).createShader(const Rect.fromLTWH(74, 52, 92, 100)),
    );

    // The hairline: the shape of the hair over the forehead is the cue that
    // reads first at a small size, so it is drawn after the face.
    switch (hair) {
      case StorytellerHair.short:
        canvas.drawPath(
          Path()
            ..moveTo(72, 106)
            ..cubicTo(68, 62, 90, 40, 120, 40)
            ..cubicTo(150, 40, 172, 62, 168, 106)
            ..cubicTo(166, 92, 162, 80, 152, 74)
            ..cubicTo(140, 67, 128, 68, 120, 69)
            ..cubicTo(108, 70, 96, 73, 88, 80)
            ..cubicTo(80, 87, 75, 96, 72, 106)
            ..close(),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_Palette.hairLight, _Palette.hairDark],
            ).createShader(const Rect.fromLTWH(68, 40, 104, 66)),
        );
        for (final lock in [
          Path()
            ..moveTo(72, 104)
            ..cubicTo(68, 112, 68, 124, 72, 134)
            ..cubicTo(70, 122, 72, 110, 76, 102)
            ..close(),
          Path()
            ..moveTo(168, 104)
            ..cubicTo(172, 112, 172, 124, 168, 134)
            ..cubicTo(170, 122, 168, 110, 164, 102)
            ..close(),
        ]) {
          canvas.drawPath(lock, Paint()..color = _Palette.hairDark);
        }
      case StorytellerHair.bob:
        // A soft fringe, parted a little off centre, stopping well above the
        // brows: the face stays open.
        canvas.drawPath(
          Path()
            ..moveTo(74, 100)
            ..cubicTo(72, 66, 92, 46, 122, 46)
            ..cubicTo(150, 46, 170, 64, 166, 100)
            ..cubicTo(160, 82, 146, 70, 128, 68)
            ..cubicTo(112, 66, 96, 74, 88, 86)
            ..cubicTo(82, 92, 78, 96, 74, 100)
            ..close(),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_Palette.hairLight, _Palette.hairDark],
            ).createShader(const Rect.fromLTWH(68, 44, 104, 60)),
        );
      case StorytellerHair.long:
        // Hair swept back from an open forehead: the hairline sits high and
        // the sides of the face stay clear, so it cannot read as a beard.
        canvas.drawPath(
          Path()
            ..moveTo(78, 92)
            ..cubicTo(74, 58, 94, 42, 121, 42)
            ..cubicTo(150, 42, 168, 60, 164, 92)
            ..cubicTo(156, 74, 140, 64, 120, 64)
            ..cubicTo(102, 64, 88, 74, 78, 92)
            ..close(),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_Palette.hairLight, _Palette.hairDark],
            ).createShader(const Rect.fromLTWH(68, 44, 104, 60)),
        );
      case StorytellerHair.bun:
        canvas.drawPath(
          Path()
            ..moveTo(76, 96)
            ..cubicTo(76, 62, 96, 46, 120, 46)
            ..cubicTo(146, 46, 166, 62, 164, 96)
            ..cubicTo(154, 78, 140, 70, 120, 70)
            ..cubicTo(100, 70, 88, 78, 76, 96)
            ..close(),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_Palette.hairLight, _Palette.hairDark],
            ).createShader(const Rect.fromLTWH(74, 44, 92, 56)),
        );
    }

    // A turn moves the face further than the head: a turn, not a slide.
    canvas.save();
    canvas.translate(pose.headTurn * 5.0, 0);
    _face(canvas, pose);
    canvas.restore();

    // Small cues that carry gender at this size: a stud at the ear and the
    // colour that comes into the cheeks.
    if (feminine) {
      final earringX = hair == StorytellerHair.bob ? 77.0 : 79.0;
      canvas.drawCircle(Offset(earringX, 114),
          1.9, Paint()..color = _Palette.rim.withValues(alpha: .8));
      for (final side in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(120 + side * 22, 118), width: 17, height: 11),
          Paint()..color = const Color(0xFFC4695A).withValues(alpha: .16),
        );
      }
    }

    canvas.restore();
  }

  void _face(Canvas canvas, StorytellerPose pose) {
    final open = pose.eyes;
    final browY = 88 - pose.browLift * 5.0;

    final browPaint = Paint()
      ..color = _Palette.brow.withValues(alpha: .35 + .06 * open)
      ..style = PaintingStyle.stroke
      ..strokeWidth = feminine ? 2.0 : 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(96, browY)
        ..quadraticBezierTo(104, browY - 4 - 2 * open, 112, browY - open),
      browPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(128, browY - open)
        ..quadraticBezierTo(136, browY - 4 - 2 * open, 144, browY),
      browPaint,
    );

    // Resting: a soft line. Awake: it opens into an almond, and a blink
    // closes it again without ever showing a wide eye.
    for (final dx in [-11.0, 11.0]) {
      final cx = 120 + dx;
      final lid = 101 + 2.2 * (1 - open);
      canvas.drawPath(
        Path()
          ..moveTo(cx - 7.5, lid)
          ..quadraticBezierTo(cx, lid - 5.4 * open - .8, cx + 7.5, lid)
          ..quadraticBezierTo(cx, lid + 3.0 * open + .8, cx - 7.5, lid)
          ..close(),
        Paint()..color = _Palette.feature,
      );
    }

    canvas.drawPath(
      Path()
        ..moveTo(120, 112)
        ..quadraticBezierTo(123, 116, 120, 118),
      Paint()
        ..color = _Palette.nose.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    if (pose.mouthOpen < .08) {
      canvas.drawPath(
        Path()
          ..moveTo(feminine ? 111 : 112, 130)
          ..quadraticBezierTo(120, feminine ? 135 : 134, feminine ? 129 : 128,
              130),
        Paint()
          ..color = _Palette.mouth
          ..style = PaintingStyle.stroke
          ..strokeWidth = feminine ? 2.9 : 2.6
          ..strokeCap = StrokeCap.round,
      );
      if (feminine) {
        canvas.drawPath(
          Path()
            ..moveTo(116, 133.4)
            ..quadraticBezierTo(120, 135.6, 124, 133.4),
          Paint()
            ..color = _Palette.mouthOpenLight.withValues(alpha: .35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    final ry = .7 + 6.0 * pose.mouthOpen;
    final rx = 3.6 + 5.4 * pose.mouthWidth;
    final center = Offset(120, 131);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
      Paint()..color = _Palette.mouthOpen,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(0, -ry * .4),
        width: rx * 1.2,
        height: ry * .5,
      ),
      Paint()..color = _Palette.mouthOpenLight.withValues(alpha: .5),
    );
  }

  // --------------------------------------------------------------- glow ----

  void _glow(Canvas canvas, StorytellerPose pose) {
    final alpha = .13 + .05 * pose.breathe + .05 * pose.mouthOpen;
    const center = Offset(120, 88);
    canvas.drawCircle(
      center,
      84,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _Palette.rim.withValues(alpha: alpha),
            _Palette.rim.withValues(alpha: alpha * .35),
            _Palette.rim.withValues(alpha: 0),
          ],
          stops: const [0.0, .7, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: 84)),
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.talking != talking ||
      old.frame != frame ||
      old.paragraph != paragraph ||
      old.paragraphStart != paragraphStart ||
      old.hair != hair ||
      old.clock != clock;
}
