import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// A drawn storyteller that moves its mouth while the voice plays.
///
/// It is deliberately not lip-sync: there is no audio analysis on the device,
/// so the mouth follows a layered oscillator that reads as speech at a glance.
/// Cheap, no assets, no download, and it stops dead the moment audio stops.
class Storyteller extends StatefulWidget {
  const Storyteller({super.key, required this.talking, this.size = 118});

  final bool talking;
  final double size;

  @override
  State<Storyteller> createState() => _StorytellerState();
}

class _StorytellerState extends State<Storyteller> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * 12.0; // seconds since start
          return CustomPaint(
            painter: _FacePainter(t: t, talking: widget.talking),
          );
        },
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter({required this.t, required this.talking});

  final double t;
  final bool talking;

  double get _talk {
    if (!talking) return 0.0;
    // Three incommensurate layers so the rhythm never repeats audibly.
    final v = 0.55 * math.sin(t * 2 * math.pi * 3.1) +
        0.30 * math.sin(t * 2 * math.pi * 6.7 + 1.3) +
        0.15 * math.sin(t * 2 * math.pi * 11.3 + 0.4);
    return ((v + 1) / 2).clamp(0.0, 1.0);
  }

  double get _blink {
    // A blink every 4.7 seconds, 140 ms long.
    final phase = (t % 4.7) / 4.7;
    if (phase > 0.97) {
      final k = (phase - 0.97) / 0.03;
      return (math.sin(k * math.pi)).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h / 2);

    // Warm halo behind the head.
    final halo = Paint()
      ..shader = RadialGradient(
        colors: [Palette.accentDim.withValues(alpha: 0.28), Colors.transparent],
      ).createShader(Rect.fromCircle(center: c, radius: w * 0.5));
    canvas.drawCircle(c, w * 0.5, halo);

    // Gentle sway, like someone talking with their head, not nodding.
    final sway = math.sin(t * 2 * math.pi * 0.23) * w * 0.012;
    final head = c.translate(sway, math.sin(t * 2 * math.pi * 0.31) * h * 0.008);
    final r = w * 0.30;

    final headPaint = Paint()..color = Palette.surfaceRaised;
    final line = Paint()
      ..color = Palette.accentDim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(head, r, headPaint);
    canvas.drawCircle(head, r, line);

    // Shoulders: two soft arcs so it reads as a figure, not a smiley.
    final shoulder = Path()
      ..moveTo(head.dx - r * 1.5, h * 0.97)
      ..quadraticBezierTo(head.dx, h * 0.66, head.dx + r * 1.5, h * 0.97);
    canvas.drawPath(shoulder, line);

    // Eyes.
    final eyeY = head.dy - r * 0.18;
    final eyeDx = r * 0.42;
    final eyePaint = Paint()..color = Palette.textSecondary;
    final eyeH = (r * 0.11) * (1 - _blink) + 0.8;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(head.dx - eyeDx, eyeY), width: r * 0.30, height: eyeH),
      eyePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(head.dx + eyeDx, eyeY), width: r * 0.30, height: eyeH),
      eyePaint,
    );

    // Brows lift a little with the voice.
    final browPaint = Paint()
      ..color = Palette.textMuted.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final lift = r * 0.05 * _talk;
    for (final dx in [-eyeDx, eyeDx]) {
      final brow = Path()
        ..moveTo(head.dx + dx - r * 0.15, eyeY - r * 0.34 - lift)
        ..quadraticBezierTo(
          head.dx + dx,
          eyeY - r * 0.42 - lift,
          head.dx + dx + r * 0.15,
          eyeY - r * 0.34 - lift,
        );
      canvas.drawPath(brow, browPaint);
    }

    // Mouth: opens with the talk value, closed and still when paused.
    final mouthH = r * (0.06 + 0.34 * _talk);
    final mouth = Rect.fromCenter(
      center: Offset(head.dx, head.dy + r * 0.34),
      width: r * 0.52,
      height: mouthH,
    );
    canvas.drawOval(mouth, Paint()..color = Palette.textMuted.withValues(alpha: 0.55));
    canvas.drawOval(mouth, line);
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.t != t || old.talking != talking;
}
