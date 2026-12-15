import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'narration_timeline.dart';

/// Which drawing of the storyteller to show.
///
/// [warm] is the illustrated one: skin, hair, a garment. [minimal] is the
/// abstract one: warm shapes and a halo ring, no hair or garment detail.
/// Flip [kStorytellerVariant] to switch the whole app; nothing else changes.
enum StorytellerVariant { warm, minimal }

/// The variant currently shipped.
const StorytellerVariant kStorytellerVariant = StorytellerVariant.warm;

/// A calm figure that sits with the story and moves its mouth while the
/// narration plays.
///
/// Everything is drawn with [Canvas] calls: no images, no fonts, no network.
/// The eyes rest closed and open to soft crescents only while speaking, so a
/// paused screen reads as someone asleep rather than someone staring.
class Storyteller extends StatefulWidget {
  const Storyteller({
    super.key,
    required this.talking,
    this.frame,
    this.size = 104,
    this.variant = kStorytellerVariant,
  });

  /// True while the narration is playing.
  final bool talking;
  final NarrationFrame? frame;

  /// Width and height of the square drawing area.
  final double size;

  final StorytellerVariant variant;

  @override
  State<Storyteller> createState() => _StorytellerState();
}

class _StorytellerState extends State<Storyteller>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value * 2 * math.pi;
          return CustomPaint(
            painter: _FigurePainter(
              t: t,
              talking: widget.talking,
              frame: widget.talking ? widget.frame : null,
              variant: widget.variant,
            ),
          );
        },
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

  // minimal variant
  static const faceLight = Color(0xFFE4C6A6);
  static const faceMid = Color(0xFFD2AF8D);
  static const shoulderMin = Color(0xFF8A6448);
  static const neckMin = Color(0xFFD8B795);
  static const featureMin = Color(0xFF6B4A38);
  static const mouthMin = Color(0xFF8A5A46);
  static const mouthMinOpen = Color(0xFF7A4A3A);
  static const haloRing = Color(0xFFC9A227);
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.t,
    required this.talking,
    required this.frame,
    required this.variant,
  });

  final double t;
  final bool talking;
  final NarrationFrame? frame;
  double get open => !talking ? 0 : frame?.eyeOpen ?? 1;
  double get browLift => frame?.browLift ?? 0;
  final StorytellerVariant variant;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 240.0;
    canvas.save();
    canvas.scale(s);

    // A very slow sway around the base of the figure. Under a degree, so it
    // reads as breathing rather than movement.
    final sway = math.sin(t) * 0.008;
    canvas.translate(120, 240);
    canvas.rotate(sway);
    canvas.translate(-120, -240);

    final pulse = 0.94 + 0.06 * math.sin(t * 1.3);

    if (variant == StorytellerVariant.warm) {
      _paintWarm(canvas, pulse);
    } else {
      _paintMinimal(canvas, pulse);
    }

    canvas.restore();
  }

  // ---------------------------------------------------------------- warm ----

  void _paintWarm(Canvas canvas, double pulse) {
    _glow(canvas, 104, 98, const Color(0xFFFFC48A), 0.20 * pulse);

    // shoulders and collar
    final cloth = Path()
      ..moveTo(40, 240)
      ..cubicTo(44, 206, 68, 188, 94, 181)
      ..lineTo(120, 200)
      ..lineTo(146, 181)
      ..cubicTo(172, 188, 196, 206, 200, 240)
      ..close();
    canvas.drawPath(
      cloth,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.clothTop, _Palette.clothBottom],
        ).createShader(const Rect.fromLTWH(40, 181, 160, 59)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(94, 181)
        ..lineTo(120, 202)
        ..lineTo(146, 181),
      Paint()
        ..color = _Palette.clothSeam.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // neck
    canvas.drawPath(
      Path()
        ..moveTo(108, 128)
        ..lineTo(132, 128)
        ..lineTo(132, 172)
        ..quadraticBezierTo(120, 180, 108, 172)
        ..close(),
      Paint()..color = _Palette.neck,
    );

    // head
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 102), width: 92, height: 100),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.skinTop, _Palette.skinMid, _Palette.skinBottom],
          stops: [0.0, 0.6, 1.0],
        ).createShader(const Rect.fromLTWH(74, 52, 92, 100)),
    );

    // hair
    final hair = Path()
      ..moveTo(72, 106)
      ..cubicTo(68, 62, 90, 40, 120, 40)
      ..cubicTo(150, 40, 172, 62, 168, 106)
      ..cubicTo(166, 92, 162, 80, 152, 74)
      ..cubicTo(140, 67, 128, 68, 120, 69)
      ..cubicTo(108, 70, 96, 73, 88, 80)
      ..cubicTo(80, 87, 75, 96, 72, 106)
      ..close();
    canvas.drawPath(
      hair,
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
        ..cubicTo(68, 110, 68, 120, 71, 128)
        ..cubicTo(70, 118, 72, 108, 76, 102)
        ..close(),
      Path()
        ..moveTo(168, 104)
        ..cubicTo(172, 110, 172, 120, 169, 128)
        ..cubicTo(170, 118, 168, 108, 164, 102)
        ..close(),
    ]) {
      canvas.drawPath(lock, Paint()..color = _Palette.hairDark);
    }
    // a quiet sheen so the hair does not read as a cap
    canvas.drawPath(
      Path()
        ..moveTo(92, 62)
        ..cubicTo(102, 52, 118, 48, 130, 51)
        ..cubicTo(116, 53, 102, 58, 94, 66)
        ..close(),
      Paint()..color = _Palette.hairLight.withValues(alpha: 0.45),
    );

    _face(canvas,
        feature: _Palette.feature,
        brow: _Palette.brow,
        nose: _Palette.nose,
        mouth: _Palette.mouth,
        mouthOpen: _Palette.mouthOpen,
        mouthLight: _Palette.mouthOpenLight,
        browY: 88);
  }

  // ------------------------------------------------------------- minimal ----

  void _paintMinimal(Canvas canvas, double pulse) {
    _glow(canvas, 104, 100, const Color(0xFFF2C79A), 0.16 * pulse);
    canvas.drawCircle(
      const Offset(120, 104),
      86,
      Paint()
        ..color = _Palette.haloRing.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // neck, then shoulders
    canvas.drawRect(
      const Rect.fromLTWH(108, 146, 24, 46),
      Paint()..color = _Palette.neckMin,
    );
    canvas.drawPath(
      Path()
        ..moveTo(24, 240)
        ..cubicTo(32, 206, 66, 188, 120, 188)
        ..cubicTo(174, 188, 208, 206, 216, 240)
        ..close(),
      Paint()..color = _Palette.shoulderMin,
    );

    canvas.drawCircle(
      const Offset(120, 104),
      48,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Palette.faceLight, _Palette.faceMid],
        ).createShader(const Rect.fromLTWH(72, 56, 96, 96)),
    );

    _face(canvas,
        feature: _Palette.featureMin,
        brow: _Palette.brow,
        nose: _Palette.nose,
        mouth: _Palette.mouthMin,
        mouthOpen: _Palette.mouthMinOpen,
        mouthLight: _Palette.mouthMinOpen,
        browY: 88,
        showBrows: false,
        eyeY: 103,
        mouthY: 133);
  }

  // -------------------------------------------------------------- shared ----

  /// The sampled cue shapes the face; without timing use the original motion.
  void _face(
    Canvas canvas, {
    required Color feature,
    required Color brow,
    required Color nose,
    required Color mouth,
    required Color mouthOpen,
    required Color mouthLight,
    required double browY,
    bool showBrows = true,
    double eyeY = 101,
    double mouthY = 130,
  }) {
    final eyePaint = Paint()
      ..color = feature
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    if (showBrows) {
      browY -= browLift * 5.0;
      final browPaint = Paint()
        ..color = brow.withValues(alpha: 0.35 + 0.06 * open)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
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
    }

    // resting: a soft downward curve (closed, content).
    // speaking: the curve lifts into a crescent. Interpolated by [open].
    for (final dx in [-11.0, 11.0]) {
      final cx = 120 + dx;
      final dip = 5.0 - 12.0 * open; // +5 down when closed, -7 up when speaking
      canvas.drawPath(
        Path()
          ..moveTo(cx - 7, eyeY + (open > 0.5 ? 2 : 0))
          ..quadraticBezierTo(
              cx, eyeY + dip, cx + 7, eyeY + (open > 0.5 ? 2 : 0)),
        eyePaint,
      );
    }

    // nose
    canvas.drawPath(
      Path()
        ..moveTo(120, eyeY + 11)
        ..quadraticBezierTo(123, eyeY + 15, 120, eyeY + 17),
      Paint()
        ..color = nose.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    if (open < 0.5) {
      // calm, slightly content: a small upward curve
      canvas.drawPath(
        Path()
          ..moveTo(111, mouthY)
          ..quadraticBezierTo(120, mouthY + 4, 129, mouthY),
        Paint()
          ..color = mouth
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // The oscillator is only a fallback when the player has no duration.
    final shape = frame;
    final wave = shape == null
        ? .65 * math.sin(t * 3) + .35 * math.sin(t * 5 + .4)
        : 0.0;
    final ry = shape == null ? 5.0 + 3.6 * wave : .65 + 8.0 * shape.mouthOpen;
    final rx = shape == null ? 7.6 + .7 * wave : 4.0 + 6.0 * shape.mouthWidth;
    final center = Offset(120, mouthY + 2);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
      Paint()..color = mouthOpen,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(0, -ry * 0.35),
        width: rx * 1.3,
        height: ry * 0.55,
      ),
      Paint()..color = mouthLight.withValues(alpha: 0.55),
    );
  }

  void _glow(Canvas canvas, double cx, double cy, Color color, double alpha) {
    canvas.drawCircle(
      Offset(cx, cy),
      98,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.3),
            color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.7, 1.0],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: 98)),
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.t != t ||
      old.talking != talking ||
      old.variant != variant ||
      old.frame != frame;
}
