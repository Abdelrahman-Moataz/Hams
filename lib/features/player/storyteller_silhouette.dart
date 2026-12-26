import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'narration_timeline.dart';
import 'storyteller_performance.dart';

/// How much of the narrator we see.
enum StorytellerView {
  /// Facing away from us: the back of the head, the shoulders, the lamp ahead.
  back,

  /// Turned a little toward the lamp, one shoulder nearer than the other.
  side,

  /// Further off in the room, the lamp doing more of the work.
  far,
}

/// The narrator as a silhouette in the lamplight.
///
/// No face: a person sitting at a table in a dark room, warm light along the
/// edge of them, the shoulders and the hand moving as they tell the story and
/// the head turning now and then. Everything a face would do at this size is
/// carried by the shape of the head, the set of the shoulders and the timing
/// of the body instead.
///
/// Drawn with canvas calls only, like the rest of the room.
class StorytellerSilhouette extends StatefulWidget {
  const StorytellerSilhouette({
    super.key,
    required this.talking,
    this.frame,
    this.feminine = false,
    this.view = StorytellerView.back,
    this.size,
  });

  final bool talking;
  final NarrationFrame? frame;
  final bool feminine;
  final StorytellerView view;
  final double? size;

  @override
  State<StorytellerSilhouette> createState() => _StorytellerSilhouetteState();
}

class _StorytellerSilhouetteState extends State<StorytellerSilhouette>
    with SingleTickerProviderStateMixin {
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
  void didUpdateWidget(StorytellerSilhouette old) {
    super.didUpdateWidget(old);
    final paragraph = widget.frame?.paragraph;
    if (!old.talking && widget.talking) {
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
    return CustomPaint(
      painter: _SilhouettePainter(
        clock: _clock,
        talking: widget.talking,
        frame: widget.talking ? widget.frame : null,
        paragraph: _paragraph,
        paragraphStart: _paragraphStart,
        feminine: widget.feminine,
        view: widget.view,
      ),
      size: widget.size == null
          ? Size.infinite
          : Size.square(widget.size!),
    );
  }
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter({
    required this.clock,
    required this.talking,
    required this.frame,
    required this.paragraph,
    required this.paragraphStart,
    required this.feminine,
    required this.view,
  }) : super(repaint: clock);

  final ValueNotifier<double> clock;
  final bool talking;
  final NarrationFrame? frame;
  final int paragraph;
  final double paragraphStart;
  final bool feminine;
  final StorytellerView view;

  /// The body, near enough black but warm, so it sits in the lamp rather than
  /// punching a hole in the room.
  static const _dark = Color(0xFF191110);

  /// The lamp, caught on the edge of a shoulder or a cheek.
  static const _rim = Color(0xFFE0A063);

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

    // Where the narrator sits in the frame, per view.
    var scale = 1.0;
    var dx = 0.0;
    var dy = 0.0;
    var tilt = 0.0;
    switch (view) {
      case StorytellerView.back:
        break;
      case StorytellerView.side:
        // Turned toward the window: the body at an angle, the head further.
        tilt = -.20;
        dx = 16;
        break;
      case StorytellerView.far:
        scale = .66;
        dx = -26;
        dy = 6;
        break;
    }
    canvas.translate(120 + dx, 240 + dy);
    canvas.scale(scale);
    canvas.rotate(tilt);
    canvas.translate(-120, -240);

    // The lamp behind them: what makes a silhouette a silhouette.
    final head = Offset(120, 84 - pose.nod * 2);
    canvas.drawCircle(
      head,
      118,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x38FFB169), Color(0x14FFA860), Color(0x00FFA860)],
          stops: [0, .55, 1],
        ).createShader(Rect.fromCircle(center: head, radius: 118)),
    );

    // Two passes of the same shapes: the warm one shifted toward the lamp,
    // then the dark one on top, which leaves light only along the edge.
    _figure(canvas, pose, Paint()..color = _rim.withValues(alpha: .75),
        const Offset(3.2, -2.0));
    _figure(canvas, pose, Paint()..color = _dark, Offset.zero);

    canvas.restore();
  }

  /// Everything the narrator is, drawn with one paint so it can be laid down
  /// twice: once as the edge of the light and once as the shape itself.
  void _figure(Canvas canvas, StorytellerPose pose, Paint paint, Offset shift) {
    canvas.save();
    canvas.translate(shift.dx, shift.dy);

    final breath = 1.1 * pose.breathe;
    final lead = pose.gesture * 4.5;
    final leftLift = breath + (pose.gestureSide < 0 ? lead : 0);
    final rightLift = breath + (pose.gestureSide > 0 ? lead : 0);
    final half = feminine ? 56.0 : 62.0;

    // The back of a person: shoulders, and the body going down to the table.
    canvas.drawPath(
      Path()
        ..moveTo(120 - half + 2, 254)
        ..cubicTo(120 - half - 6, 212, 120 - half - 6, 172,
            120 - half - 3, 152 - leftLift)
        ..cubicTo(120 - half + 6, 136 - leftLift, 120 - 28, 130 - leftLift,
            120 - 13, 129 - leftLift)
        ..cubicTo(120 - 5, 128 - breath, 120 + 5, 128 - breath,
            120 + 13, 129 - rightLift)
        ..cubicTo(120 + 28, 130 - rightLift, 120 + half - 8, 137 - rightLift,
            120 + half + 3, 152 - rightLift)
        ..cubicTo(120 + half + 6, 172, 120 + half + 2, 212,
            120 + half - 2, 254)
        ..close(),
      paint,
    );

    // The neck, then the head and its hair, turning together.
    canvas.drawRect(
      Rect.fromLTRB(120 - (feminine ? 10 : 11), 100,
          120 + (feminine ? 10 : 11), 134),
      paint,
    );

    canvas.save();
    canvas.translate(120, 122);
    canvas.rotate(pose.headTurn * .06 + pose.headTilt * .05);
    canvas.translate(-120, -122);
    canvas.translate(pose.headTurn * 3.4 + (view == StorytellerView.side ? 9 : 0),
        pose.nod * 2.6);

    // From behind the head is hair, all of it, so the shape is the hairstyle.
    if (feminine) {
      canvas.drawCircle(const Offset(120, 48), 13, paint);
      canvas.drawPath(
        Path()
          ..moveTo(97, 120)
          ..cubicTo(94, 78, 102, 54, 120, 54)
          ..cubicTo(138, 54, 146, 78, 143, 120)
          ..cubicTo(134, 126, 106, 126, 97, 120)
          ..close(),
        paint,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(98, 116)
          ..cubicTo(96, 76, 104, 54, 120, 54)
          ..cubicTo(136, 54, 144, 76, 142, 116)
          ..cubicTo(134, 122, 106, 122, 98, 116)
          ..close(),
        paint,
      );
    }
    canvas.restore();

    // The arm that tells the story, from the shoulder out.
    final side = pose.handSide.isNegative ? -1.0 : 1.0;
    final lift = pose.handLift.clamp(0.0, 1.0);
    final elbowLift = pose.elbowLift.clamp(0.0, 1.0);
    final shoulder = Offset(120 + side * (half - 6), 156);
    final elbow = Offset(120 + side * (half + 8), 196 - 6 * elbowLift);
    final restWrist = Offset(120 + side * (half + 16), 208);
    final upWrist = Offset(120 + side * (half + 24), 132);
    final swing = Offset(120 + side * (half + 34), 176);
    final wrist = _quad(restWrist, swing, upWrist, lift);

    final limb = Paint()
      ..color = paint.color
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(shoulder, elbow, limb..strokeWidth = 20);
    canvas.drawLine(elbow, wrist, limb..strokeWidth = 16);
    canvas.drawCircle(wrist, 7.4, paint);
    canvas.drawCircle(wrist.translate(side * 5, -5), 5.2, paint);

    // The other arm rests on the table.
    final other = -side;
    final otherShoulder = Offset(120 + other * (half - 6), 156);
    final otherElbow = Offset(120 + other * (half + 7), 198);
    final otherWrist = Offset(120 + other * (half + 14), 210);
    canvas.drawLine(otherShoulder, otherElbow, limb..strokeWidth = 20);
    canvas.drawLine(otherElbow, otherWrist, limb..strokeWidth = 15);
    canvas.drawCircle(otherWrist, 7, paint);

    canvas.restore();
  }

  Offset _quad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return Offset(
      u * u * a.dx + 2 * u * t * b.dx + t * t * c.dx,
      u * u * a.dy + 2 * u * t * b.dy + t * t * c.dy,
    );
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) =>
      old.feminine != feminine || old.view != view || old.talking != talking;
}
