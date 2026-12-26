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
  static const mouthOpen = Color(0xFF8A4B3B);
  static const mouthOpenLight = Color(0xFFB06A55);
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
  static const Offset headCenter = Offset(120, 84);
  static const double headWidth = .46;
  static const double headHeight = .56;

  /// The top of the neck, where the head turns from.
  static const Offset neckTop = Offset(120, 112);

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
    final w = feminine ? 8.6 : 9.4;
    // A neck is a column, not a wedge: parallel sides, then the trapezius.
    canvas.drawPath(
      Path()
        ..moveTo(120 - w, 112)
        ..lineTo(120 + w, 112)
        ..lineTo(120 + w + 1, 140)
        ..lineTo(120 - w - 1, 140)
        ..close(),
      Paint()..color = _Palette.neck,
    );
    // The jaw's shadow keeps the head from floating off the neck.
    canvas.drawPath(
      Path()
        ..moveTo(120 - w, 112)
        ..quadraticBezierTo(120, 130, 120 + w, 112)
        ..close(),
      Paint()..color = const Color(0x33000000),
    );
    // Sternocleidomastoid: two soft lines, the reason a neck reads as a neck.
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(120 + side * (w - 2), 118)
          ..quadraticBezierTo(120 + side * (w + 1), 128, 120 + side * 11, 138),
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
      ..moveTo(74, 250)
      ..cubicTo(69, 216, 69, 178, 64, 156 - leftLift)
      ..cubicTo(72, 143 - leftLift, 88, 137 - leftLift, 104, 136 - leftLift)
      ..cubicTo(114, 135 - breath, 126, 135 - breath, 136, 136 - rightLift)
      ..cubicTo(152, 137 - rightLift, 168, 143 - rightLift, 176, 156 - rightLift)
      ..cubicTo(171, 178, 171, 216, 166, 250)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.clothTop, _Palette.clothBottom],
        ).createShader(const Rect.fromLTWH(58, 134, 124, 116)),
    );

    // The shoulder joints, and the shadow under each one: this is what makes
    // the arms read as arms hanging beside a chest.
    for (final side in [-1.0, 1.0]) {
      final lift = side < 0 ? leftLift : rightLift;
      final joint = Offset(120 + side * 56, 158 - lift);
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
          ..moveTo(120 + side * 44, 174)
          ..cubicTo(120 + side * 48, 196, 120 + side * 50, 222,
              120 + side * 50, 250),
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
          ..moveTo(120 + side * 11, 141 - lift)
          ..quadraticBezierTo(
              120 + side * 32, 142 - lift, 120 + side * 50, 153 - lift),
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
        ..moveTo(106, 141 - leftLift)
        ..quadraticBezierTo(120, 155 - breath, 134, 141 - rightLift),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(120, 158 - breath)
        ..cubicTo(134, 172, 146, 196, 152, 220),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: .20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // The lamp sits to one side of every scene, so that shoulder catches it.
    canvas.drawPath(
      Path()
        ..moveTo(176, 162 - rightLift)
        ..cubicTo(188, 180, 190, 206, 188, 240)
        ..lineTo(172, 240)
        ..cubicTo(172, 202, 164, 176, 156, 162 - rightLift)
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

    // The arm that is not telling the story rests on the table: a shoulder,
    // an elbow, and a hand lying at the edge. Without it the figure reads as
    // a lump with one arm, which is what it looked like.
    final other = -side;
    final otherShoulder = Offset(120 + other * 44, 158);
    final otherElbow = Offset(120 + other * 52, 197 - 1.6 * rest);
    final otherWrist = Offset(120 + other * 54, 209 - 1.6 * rest);
    _limb(canvas, otherShoulder, otherElbow, 19.5, 16);
    canvas.drawCircle(otherElbow, 8.4, Paint()..color = _Palette.clothBottom);
    _limb(canvas, otherElbow, otherWrist, 16, 13);
    canvas.drawPath(
      Path()
        ..moveTo(otherShoulder.dx + other * 7, otherShoulder.dy + 2)
        ..quadraticBezierTo(otherElbow.dx + other * 8, otherElbow.dy,
            otherWrist.dx + other * 6, otherWrist.dy),
      Paint()
        ..color = _Palette.clothTop.withValues(alpha: .40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round,
    );
    // The resting hand: the back of it on the cloth, fingers together and
    // turned a little toward the body, with a shadow where it meets the table.
    final restHand = Offset(otherWrist.dx + other * 1.5, otherWrist.dy + 8);
    canvas.drawOval(
      Rect.fromCenter(center: restHand.translate(0, 3), width: 20, height: 9),
      Paint()..color = const Color(0x33000000),
    );
    canvas.drawOval(
      Rect.fromCenter(center: restHand, width: 17, height: 12),
      Paint()..color = _Palette.skinMid,
    );
    for (var i = 0; i < 3; i++) {
      final fx = restHand.dx + other * (1.0 + i * 3.4) - 3.4;
      canvas.drawLine(
        Offset(fx, restHand.dy + 3.5),
        Offset(fx + other * 1.2, restHand.dy + 6.5),
        Paint()
          ..color = _Palette.skinBottom
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    // The shoulder is a fixed point on the body.
    final shoulder = Offset(120 + side * 44, 158);
    // The elbow drops and tucks as the arm comes up; it does not swing.
    final elbow = Offset(
      120 + side * (53 - 4 * elbowLift),
      194 - 7 * elbowLift - 1.6 * rest,
    );
    // The wrist travels out and up, then in, so the hand does not cut the
    // corner the way a straight interpolation would.
    final restWrist = Offset(120 + side * 55, 204 - 1.6 * rest);
    final upWrist = Offset(120 + side * 66, 158);
    final swing = Offset(120 + side * 74, 190);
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
        // The same rule as the woman's: hair covers the crown and comes down
        // to the ear, and below the ear the jaw is skin. A mass drawn as an
        // oval round the head puts hair on the jaw, which reads as a beard.
        canvas.drawPath(
          Path()
            ..moveTo(78, 112)
            ..cubicTo(66, 94, 66, 58, 84, 42)
            ..cubicTo(98, 30, 142, 30, 156, 42)
            ..cubicTo(174, 58, 174, 94, 162, 112)
            ..cubicTo(160, 90, 148, 76, 132, 72)
            ..cubicTo(126, 70, 114, 70, 108, 72)
            ..cubicTo(92, 76, 80, 90, 78, 112)
            ..close(),
          Paint()..color = _Palette.hairDark,
        );
      case StorytellerHair.bun:
        // The bun sits on the crown and at the back, where a bun sits.
        canvas.drawCircle(
            const Offset(120, 32), 26, Paint()..color = _Palette.hairDark);
        // The hair covers the crown and comes down the sides as far as the
        // ear, then stops. Below the ear it is skin all the way round the jaw:
        // hair that carries on down the cheek is a beard, and that is what
        // this figure had.
        canvas.drawPath(
          Path()
            ..moveTo(78, 114)
            ..cubicTo(66, 96, 64, 60, 84, 44)
            ..cubicTo(98, 32, 142, 32, 156, 44)
            ..cubicTo(176, 60, 174, 96, 162, 114)
            ..cubicTo(158, 92, 146, 78, 132, 74)
            ..cubicTo(126, 72, 114, 72, 108, 74)
            ..cubicTo(94, 78, 82, 92, 78, 114)
            ..close(),
          Paint()..color = _Palette.hairDark,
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

    // The lamp is on one side of every room, so it is on one side of the face
    // too: warm light down the near cheek, a soft shadow on the far one, and
    // roundness in the cheeks, so the face is a face and not a flat mask.
    canvas.save();
    canvas.clipPath(Path()
      ..addOval(Rect.fromCenter(
          center: const Offset(120, 102),
          width: feminine ? 86 : 92,
          height: feminine ? 98 : 100)));
    canvas.drawCircle(
      const Offset(152, 94),
      54,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x3CFFC48A), Color(0x00FFC48A)],
        ).createShader(const Rect.fromLTWH(98, 40, 108, 108)),
    );
    canvas.drawCircle(
      const Offset(94, 118),
      34,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x26000000), Color(0x00000000)],
        ).createShader(const Rect.fromLTWH(60, 84, 68, 68)),
    );
    for (final cx in [106.0, 134.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, 117), width: 20, height: 12),
        Paint()..color = const Color(0xFFC4695A)
            .withValues(alpha: feminine ? .12 : .06),
      );
    }
    canvas.restore();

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
            ..cubicTo(69, 110, 69, 116, 72, 120)
            ..cubicTo(71, 114, 72, 108, 76, 102)
            ..close(),
          Path()
            ..moveTo(168, 104)
            ..cubicTo(171, 110, 171, 116, 168, 120)
            ..cubicTo(169, 114, 168, 108, 164, 102)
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

    // The ears are drawn last, over the hair, so they are ears and not a
    // dark shape at the edge of the face.
    for (final x in [77.0, 163.0]) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(x, 106),
            width: feminine ? 10 : 12,
            height: feminine ? 16 : 19),
        Paint()..color = _Palette.skinBottom,
      );
      canvas.drawPath(
        Path()
          ..moveTo(x + (x < 120 ? 2.6 : -2.6), 100)
          ..quadraticBezierTo(x + (x < 120 ? 4.4 : -4.4), 106,
              x + (x < 120 ? 2.6 : -2.6), 112),
        Paint()
          ..color = _Palette.skinBottom.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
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
    final browY = 91 - pose.browLift * 3.6;

    final browPaint = Paint()
      ..color = _Palette.brow.withValues(alpha: .35 + .06 * open)
      ..style = PaintingStyle.stroke
      ..strokeWidth = feminine ? 2.0 : 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(96, browY)
        ..quadraticBezierTo(104, browY - 2.2 - 1.4 * open, 112, browY - open * .8),
      browPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(128, browY - open * .8)
        ..quadraticBezierTo(136, browY - 2.2 - 1.4 * open, 144, browY),
      browPaint,
    );

    // An eye, not a hole. The opening is small, the white is warm rather than
    // white, the iris is smaller than the opening and sits to one side as if
    // it is looking at something, and the lamp is a small light inside it.
    // Above it a lid line, which is what tells the eye it can close.
    for (final dx in [-11.0, 11.0]) {
      final cx = 120 + dx;
      final lid = 101 + 1.6 * (1 - open);
      final h = 1.0 + 4.4 * open;
      const w = 7.2;
      final opening = Path()
        ..moveTo(cx - w, lid)
        ..quadraticBezierTo(cx, lid - h * 1.15, cx + w, lid)
        ..quadraticBezierTo(cx, lid + h * .80, cx - w, lid)
        ..close();
      canvas.save();
      canvas.clipPath(opening);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, lid), width: w * 2.4, height: h * 4),
        Paint()..color = const Color(0xFFEFDCCC),
      );
      final iris = math.min(h * .92, 2.9);
      canvas.drawCircle(Offset(cx + 1.1, lid - h * .06), iris,
          Paint()..color = const Color(0xFF4E3327));
      canvas.drawCircle(Offset(cx + 2.0, lid - h * .34), iris * .34,
          Paint()..color = const Color(0xFFFFE8C6).withValues(alpha: .95));
      canvas.restore();
      canvas.drawPath(
        opening,
        Paint()
          ..color = _Palette.feature.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx - w, lid)
          ..quadraticBezierTo(cx, lid - h * 1.35, cx + w, lid),
        Paint()
          ..color = _Palette.feature.withValues(alpha: .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round,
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

    // The mouth is drawn a little larger than life: at the size the player
    // gives the figure the face is about thirty pixels, and a mouth to scale
    // would be three of them, too small to show which sound is being made.
    canvas.save();
    canvas.translate(120, 131);
    canvas.scale(1.45, 1.30);
    canvas.translate(-120, -131);

    if (shape == 0 || pose.mouthOpen < .06) {
      // Lips together, with the lower lip catching a little light.
      canvas.drawPath(
        Path()
          ..moveTo(112.4, 129.4)
          ..quadraticBezierTo(120, 133.8, 127.6, 129.4),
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
      canvas.restore();
      return;
    }

    switch (shape) {
      case 1:
        // Rounded: a small purse, taller than it is wide.
        final r = 1.9 + 1.7 * pose.mouthOpen;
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
        final h = 1.7 + 3.0 * pose.mouthOpen;
        final w = 8.4 + 3.0 * pose.mouthWidth;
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
        final h = 1.3 + 1.8 * pose.mouthOpen;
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
        final ry = .6 + 3.2 * pose.mouthOpen;
        final rx = 3.2 + 3.4 * pose.mouthWidth;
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
    canvas.restore();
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
