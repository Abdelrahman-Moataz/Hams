import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'narration_timeline.dart';
import 'storyteller_performance.dart';

/// How the storyteller wears their hair. The short cut is the man; the bun
/// is the woman, kept in the same colour and the same drawing so it stays
/// the same storyteller.
enum StorytellerHair { short, bun }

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
      hair: widget.hair ??
          (widget.feminine ? StorytellerHair.bun : StorytellerHair.short),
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
    final w = feminine ? 9.6 : 10.4;
    // A neck is a column, not a wedge: parallel sides, then the trapezius.
    canvas.drawPath(
      Path()
        ..moveTo(120 - w, 108)
        ..lineTo(120 + w, 108)
        ..lineTo(120 + w + 1, 148)
        ..lineTo(120 - w - 1, 148)
        ..close(),
      Paint()..color = _Palette.neck,
    );
    // The jaw's shadow keeps the head from floating off the neck.
    canvas.drawPath(
      Path()
        ..moveTo(120 - w, 108)
        ..quadraticBezierTo(120, 132, 120 + w, 108)
        ..close(),
      Paint()..color = const Color(0x33000000),
    );
    // Sternocleidomastoid: two soft lines, the reason a neck reads as a neck.
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(120 + side * (w - 2), 114)
          ..quadraticBezierTo(120 + side * (w + 1), 132, 120 + side * 13, 146),
        Paint()
          ..color = const Color(0x22000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  void _torso(Canvas canvas, StorytellerPose pose) {
    final breath = 1.4 * pose.breathe;
    final lead = pose.gesture * 5.5;
    final leftLift = breath + (pose.gestureSide < 0 ? lead : 0);
    final rightLift = breath + (pose.gestureSide > 0 ? lead : 0);

    // One silhouette, from shoulder to shoulder and down both arms: the
    // shoulders sit a head below the chin and a little under two head-widths
    // apart, and the arms are the sides of the body rather than slabs beside
    // it. The chest is separated from them by shadow, not by a gap.
    final body = Path()
      ..moveTo(64, 250)
      ..cubicTo(57, 214, 57, 182, 63, 169 - leftLift)
      ..cubicTo(71, 157 - leftLift, 86, 151 - leftLift, 103, 150 - leftLift)
      ..cubicTo(112, 149 - breath, 128, 149 - breath, 137, 150 - rightLift)
      ..cubicTo(154, 151 - rightLift, 169, 157 - rightLift, 177, 169 - rightLift)
      ..cubicTo(183, 182, 183, 214, 176, 250)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.clothTop, _Palette.clothBottom],
        ).createShader(const Rect.fromLTWH(50, 148, 140, 102)),
    );

    // The shoulder joints, and the shadow under each one: this is what makes
    // the arms read as arms hanging beside a chest.
    for (final side in [-1.0, 1.0]) {
      final lift = side < 0 ? leftLift : rightLift;
      final joint = Offset(120 + side * 48, 172 - lift);
      canvas.drawArc(
        Rect.fromCircle(center: joint, radius: 15),
        side < 0 ? -0.25 : 3.39,
        1.5,
        false,
        Paint()
          ..color = _Palette.clothSeam.withValues(alpha: .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
      );
      // The inner edge of the arm, from the armpit down.
      canvas.drawPath(
        Path()
          ..moveTo(120 + side * 34, 186)
          ..cubicTo(120 + side * 38, 206, 120 + side * 40, 228,
              120 + side * 40, 250),
        Paint()
          ..color = _Palette.clothSeam.withValues(alpha: .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // The trapezius, from the base of the neck out to each shoulder.
    for (final side in [-1.0, 1.0]) {
      final lift = side < 0 ? leftLift : rightLift;
      canvas.drawPath(
        Path()
          ..moveTo(120 + side * 11, 151 - lift)
          ..quadraticBezierTo(
              120 + side * 30, 152 - lift, 120 + side * 44, 163 - lift),
        Paint()
          ..color = _Palette.clothSeam.withValues(alpha: .40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // A crew neck, and the fold of the cloth below it.
    canvas.drawPath(
      Path()
        ..moveTo(106, 151 - leftLift)
        ..quadraticBezierTo(120, 165 - breath, 134, 151 - rightLift),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(120, 168 - breath)
        ..cubicTo(132, 180, 142, 200, 148, 220),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // The lamp sits to one side of every scene, so that shoulder catches it.
    canvas.drawPath(
      Path()
        ..moveTo(168, 172 - rightLift)
        ..cubicTo(178, 188, 180, 210, 178, 240)
        ..lineTo(164, 240)
        ..cubicTo(164, 208, 158, 184, 148, 172 - rightLift)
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

    // The cuff.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, -5), width: 23, height: 11),
          const Radius.circular(5)),
      Paint()..color = _Palette.clothSeam,
    );

    // The palm: wider at the knuckles than at the wrist, which is what a palm
    // is. Everything below is measured from the wrist at the origin.
    final palm = Path()
      ..moveTo(-8.5, -1)
      ..lineTo(8.5, -1)
      ..cubicTo(11.5, 5, 11.5, 12, 10, 16)
      ..lineTo(-10, 16)
      ..cubicTo(-11.5, 12, -11.5, 5, -8.5, -1)
      ..close();
    canvas.drawPath(palm, Paint()..color = _Palette.skinMid);

    // Four fingers, two joints each, curling as the hand relaxes.
    final curl = pose.fingerCurl.clamp(0.0, 1.0);
    const knuckles = [-6.9, -2.3, 2.3, 6.9];
    const lengths = [
      [6.6, 5.2],
      [7.6, 6.0],
      [7.3, 5.8],
      [6.2, 4.9],
    ];
    for (var i = 0; i < 4; i++) {
      final spread = (i - 1.5) * .10;
      _finger(
        canvas,
        Offset(knuckles[i], 15.0),
        spread,
        lengths[i],
        curl,
        width: i == 3 ? 4.0 : 4.4,
      );
    }

    // The thumb leaves the side of the palm, lower down and at a wider angle.
    _finger(
      canvas,
      Offset(-side * 9.4, 7.0),
      -side * (1.05 - .25 * curl),
      const [7.4, 5.6],
      curl * .7,
      width: 5.2,
      thumb: true,
    );

    // The lamp on the back of the hand.
    canvas.drawPath(
      palm,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x22FFC48A), Color(0x00FFC48A)],
        ).createShader(const Rect.fromLTWH(-11, -1, 22, 17)),
    );
    canvas.restore();
  }

  /// One finger: two segments and a knuckle, curling toward the palm.
  void _finger(Canvas canvas, Offset from, double spread, List<double> lengths,
      double curl,
      {required double width, bool thumb = false}) {
    var at = from;
    var angle = spread;
    for (var segment = 0; segment < lengths.length; segment++) {
      // The first joint bends most, the second less: a finger curls from the
      // knuckle out, not evenly.
      angle += curl * (segment == 0 ? .75 : .55) * (thumb ? .7 : 1.0);
      final length = lengths[segment];
      final to = Offset(
        at.dx + math.sin(angle) * length,
        at.dy + math.cos(angle) * length,
      );
      final w = width - segment * .6;
      canvas.drawLine(
        at,
        to,
        Paint()
          ..color = segment == 0 ? _Palette.skinMid : _Palette.skinTop
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
      at = to;
    }
    // The knuckle itself, so the joints are visible and not a smooth tube.
    canvas.drawCircle(from, width / 2.2,
        Paint()..color = _Palette.skinTop.withValues(alpha: .9));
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
      const earringX = 79.0;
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

    // The mouth follows the sounds, not one open-and-shut: a closed lip for
    // m and b, a small round mouth for o and u, a wide one for a, a shallow
    // wide one for e and i. The shape comes from the letter being spoken.
    final shape = frame?.viseme ?? 4;
    final lip = Paint()
      ..color = _Palette.mouth
      ..style = PaintingStyle.stroke
      ..strokeWidth = feminine ? 2.4 : 2.2
      ..strokeCap = StrokeCap.round;

    if (shape == 0 || pose.mouthOpen < .06) {
      // Lips together, with the lower lip catching a little light.
      canvas.drawPath(
        Path()
          ..moveTo(112, 130)
          ..quadraticBezierTo(120, 132.4, 128, 130),
        lip,
      );
      canvas.drawPath(
        Path()
          ..moveTo(114, 133)
          ..quadraticBezierTo(120, 134.6, 126, 133),
        Paint()
          ..color = _Palette.mouthOpenLight.withValues(alpha: .30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    switch (shape) {
      case 1:
        // Rounded: a small purse, taller than it is wide.
        final r = 2.2 + 2.6 * pose.mouthOpen;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(120, 131), width: r * 1.7, height: r * 2.1),
          Paint()..color = _Palette.mouthOpen,
        );
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(120, 130.4), width: r * 1.7, height: r * 2.1),
          Paint()
            ..color = _Palette.mouth
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      case 2:
        // Wide: the open a, with the dark inside and a hint of the tongue.
        final h = 2.4 + 5.6 * pose.mouthOpen;
        final w = 9.5 + 4.5 * pose.mouthWidth;
        final rect = Rect.fromCenter(
            center: const Offset(120, 131), width: w, height: h);
        canvas.drawOval(rect, Paint()..color = _Palette.mouthOpen);
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(120, 131 + h * .22),
              width: w * .55,
              height: h * .38),
          Paint()..color = _Palette.mouthOpenLight.withValues(alpha: .55),
        );
        canvas.drawOval(
          rect,
          Paint()
            ..color = _Palette.mouth
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      case 3:
        // Narrow and wide: the e and i shapes, with the teeth just showing.
        final h = 1.6 + 2.6 * pose.mouthOpen;
        final w = 10.5 + 3.0 * pose.mouthWidth;
        final rect = Rect.fromCenter(
            center: const Offset(120, 130.6), width: w, height: h);
        canvas.drawOval(rect, Paint()..color = _Palette.mouthOpen);
        canvas.drawRect(
          Rect.fromLTWH(120 - w * .34, 130.6 - h / 2, w * .68, 1.2),
          Paint()..color = const Color(0xFFE8D9C6).withValues(alpha: .75),
        );
        canvas.drawOval(
          rect,
          Paint()
            ..color = _Palette.mouth
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      default:
        // Between shapes: the general open mouth.
        final ry = .7 + 6.0 * pose.mouthOpen;
        final rx = 3.6 + 5.4 * pose.mouthWidth;
        final rect = Rect.fromCenter(
            center: const Offset(120, 131), width: rx * 2, height: ry * 2);
        canvas.drawOval(rect, Paint()..color = _Palette.mouthOpen);
        canvas.drawOval(
          Rect.fromCenter(
            center: const Offset(120, 131 - 2.4),
            width: rx * 1.2,
            height: ry * .5,
          ),
          Paint()..color = _Palette.mouthOpenLight.withValues(alpha: .5),
        );
        canvas.drawOval(
          rect,
          Paint()
            ..color = _Palette.mouth
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
    }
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
