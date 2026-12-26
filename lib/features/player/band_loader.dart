import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The quiet mark that holds the narrator's place while the painting decodes.
///
/// Not a progress bar and not a spinner: three small warm lamp-glints that
/// brighten in turn, so the band reads as working while the face is on its
/// way. The same slow warm light as the start screen, sized to the band.
class BandLoader extends StatefulWidget {
  const BandLoader({super.key});

  @override
  State<BandLoader> createState() => _BandLoaderState();
}

class _BandLoaderState extends State<BandLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 64,
        height: 24,
        child: AnimatedBuilder(
          animation: _breath,
          builder: (context, _) => CustomPaint(
            painter: _GlintPainter(_breath.value),
          ),
        ),
      ),
    );
  }
}

class _GlintPainter extends CustomPainter {
  const _GlintPainter(this.t);

  /// 0 to 1 over one slow breath.
  final double t;

  static const _glints = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final spacing = size.width / (_glints + 1);
    for (var i = 0; i < _glints; i++) {
      // The light passes from one glint to the next instead of all three
      // blinking together: a wave, not a heartbeat.
      final phase = (t - i / _glints) % 1.0;
      final swell = .5 - .5 * math.cos(phase * 2 * math.pi);
      final at = Offset(centre.dx + (i - 1) * spacing, centre.dy);
      final halo = 11.0 + 5.0 * swell;
      canvas.drawCircle(
        at,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Palette.accent.withValues(alpha: .07 + .13 * swell),
              Palette.accent.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: at, radius: halo)),
      );
      canvas.drawCircle(
        at,
        2.3 + .9 * swell,
        Paint()..color = Palette.accent.withValues(alpha: .32 + .55 * swell),
      );
    }
  }

  @override
  bool shouldRepaint(_GlintPainter old) => old.t != t;
}
