import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A painted scene, composed for one story.
///
/// Every story gets its own picture: the sky, the moon, the stars, the
/// clouds, the horizon and the light are all chosen from a fixed set of
/// painted elements by a seed taken from the story id, so two stories never
/// share a backdrop and a story always looks the same when it is opened
/// again. Nothing is fetched, nothing is licensed, nothing is random at
/// runtime.
class SceneComposition {
  SceneComposition.of(String story, this.theme) : seed = _hash(story);

  final int seed;
  final String theme;

  static int _hash(String value) {
    var h = 2166136261;
    for (final unit in value.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0x7fffffff;
    }
    return h == 0 ? 1 : h;
  }

  double unit(int salt) {
    final x = math.sin((seed % 100000) * .00037 + salt * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  int pick(int salt, int count) => (unit(salt) * count).floor().clamp(0, count - 1);

  /// The six skies, all of them night, none of them the same night.
  static const skies = <List<Color>>[
    [Color(0xFF08111F), Color(0xFF13243A), Color(0xFF33506E)], // blue hour
    [Color(0xFF120E1D), Color(0xFF2E1E38), Color(0xFF6A4046)], // dusk amber
    [Color(0xFF060B14), Color(0xFF0D1726), Color(0xFF1C2A3D)], // deep night
    [Color(0xFF071417), Color(0xFF102C35), Color(0xFF2A5560)], // moonlit teal
    [Color(0xFF0B1016), Color(0xFF1A2430), Color(0xFF39434E)], // storm
    [Color(0xFF0A0E16), Color(0xFF1A1A22), Color(0xFF3A2A28)], // lamp night
  ];

  List<Color> get sky => skies[pick(1, skies.length)];

  /// 0 none, 1 crescent, 2 full, 3 low and large.
  int get moon => pick(2, 4);
  double get moonX => .12 + .76 * unit(3);
  double get moonY => .10 + .30 * unit(4);
  double get moonR => 7 + 6 * unit(5);

  int get stars => 14 + pick(6, 30);
  int get clouds => pick(7, 3);

  /// Which side the story's lamp burns on: -1 left, +1 right.
  double get lightSide => unit(8) < .5 ? -1 : 1;
  double get lightY => .55 + .18 * unit(9);
  double get lightStrength => .10 + .10 * unit(10);

  /// Which painted horizon this story sits on. Each theme has three, so the
  /// four stories that share a theme never share a horizon.
  int get horizon => pick(11, 3);

  bool get rain => theme == 'rain' && unit(12) < .75;
  bool get mist => unit(13) < .35;

  double get horizonY => .52 + .08 * unit(14);
}

/// A single still behind the storyteller, painted for this story.
class StoryScene extends StatelessWidget {
  const StoryScene({
    super.key,
    required this.theme,
    required this.child,
    this.story,
  });

  final String theme;
  final String? story;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final composition = SceneComposition.of(story ?? theme, theme);
    return LayoutBuilder(builder: (context, constraints) {
      final height = (constraints.maxWidth * 9 / 16).clamp(108.0, 164.0);
      return SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0xFF101925)),
            CustomPaint(painter: _ScenePainter(composition)),
            const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x000D1017), Color(0x440D1017)],
            ))),
            // The figure is drawn to the height of the painting and sits on
            // the table, so its hands land on the surface rather than in air.
            Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox.square(dimension: height, child: child),
            ),
          ]),
        ),
      );
    });
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.c);

  final SceneComposition c;

  static const double _w = 400;
  static const double _h = 225;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _w, size.height / _h);
    _sky(canvas);
    _stars(canvas);
    _moon(canvas);
    _clouds(canvas);
    _horizon(canvas);
    _lamp(canvas);
    _air(canvas);
    _depth(canvas);
    canvas.restore();
  }

  // ------------------------------------------------------------------ sky --
  void _sky(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _w, _h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: c.sky,
          stops: const [0.0, .58, 1.0],
        ).createShader(const Rect.fromLTWH(0, 0, _w, _h)),
    );
  }

  void _stars(Canvas canvas) {
    final paint = Paint();
    for (var i = 0; i < c.stars; i++) {
      final x = c.unit(100 + i) * _w;
      final y = c.unit(200 + i) * _h * .62;
      final r = .5 + 1.0 * c.unit(300 + i);
      paint.color = const Color(0xFFFFE9C8)
          .withValues(alpha: .16 + .46 * c.unit(400 + i));
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _moon(Canvas canvas) {
    if (c.moon == 0) return;
    final center = Offset(c.moonX * _w, c.moonY * _h);
    final r = c.moonR;
    // The halo first, so the moon sits in the air rather than on it.
    canvas.drawCircle(
      center,
      r * 5.5,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFD9A0).withValues(alpha: .16),
          const Color(0xFFFFD9A0).withValues(alpha: .05),
          const Color(0xFFFFD9A0).withValues(alpha: 0),
        ], stops: const [0.0, .45, 1.0])
            .createShader(Rect.fromCircle(center: center, radius: r * 5.5)),
    );
    if (c.moon == 1) {
      // A crescent: the disc, then the sky eating into it.
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFF6E2B8));
      canvas.drawCircle(
        center.translate(r * .52, -r * .22),
        r * .92,
        Paint()..color = c.sky[1],
      );
    } else {
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFF7E7C4));
      canvas.drawCircle(
        center.translate(-r * .3, r * .2),
        r * .18,
        Paint()..color = const Color(0xFFE6D2AA).withValues(alpha: .7),
      );
      canvas.drawCircle(
        center.translate(r * .25, -r * .3),
        r * .12,
        Paint()..color = const Color(0xFFE6D2AA).withValues(alpha: .6),
      );
    }
  }

  void _clouds(Canvas canvas) {
    for (var i = 0; i < c.clouds; i++) {
      final y = (c.horizonY - .06 - .10 * c.unit(500 + i)) * _h;
      final width = (120 + 150 * c.unit(600 + i));
      final center = Offset(c.unit(700 + i) * _w, y);
      final rect = Rect.fromCenter(center: center, width: width, height: 22);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFF9FB4CC).withValues(alpha: .10),
            const Color(0xFF9FB4CC).withValues(alpha: 0),
          ]).createShader(rect),
      );
    }
  }

  // -------------------------------------------------------------- horizon --
  void _horizon(Canvas canvas) {
    switch (c.theme) {
      case 'desert':
        _dunes(canvas);
      case 'sea':
        _sea(canvas);
      case 'rain':
        _rooftops(canvas, rain: true);
      case 'home':
        _rooftops(canvas, rain: false);
      case 'travel':
        _rails(canvas);
      default:
        _hills(canvas);
    }
  }

  Color get _far => Color.lerp(c.sky[2], const Color(0xFF0A1220), .45)!;
  Color get _midColor => Color.lerp(c.sky[2], const Color(0xFF060B12), .68)!;
  Color get _nearColor => const Color(0xFF070A10);

  void _dunes(Canvas canvas) {
    final y = c.horizonY * _h;
    // Two to four ridges, each nearer and darker, each crest at its own
    // height: this is what makes one desert story different from the next.
    final ridges = 2 + c.horizon;
    for (var layer = 0; layer < ridges; layer++) {
      final base = y + layer * 12;
      final amp = 22.0 - layer * 3;
      final path = Path()..moveTo(0, _h);
      path.lineTo(0, base);
      for (var x = 0.0; x <= _w; x += 20) {
        final t = x / _w;
        final crest = base -
            amp * (0.5 + 0.5 * math.sin(t * (2.2 + layer * .8) + layer * 2 + c.unit(20 + layer) * 6));
        path.lineTo(x, crest);
      }
      path
        ..lineTo(_w, _h)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              [_far, _midColor, _nearColor][layer],
              Color.lerp([_far, _midColor, _nearColor][layer], Colors.black, .35)!,
            ],
          ).createShader(Rect.fromLTWH(0, base - amp, _w, _h - base + amp)),
      );
      // The moon finds the crest: a thin warm line, no outline.
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFC48A).withValues(alpha: .10 - .025 * layer)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  void _sea(Canvas canvas) {
    final y = c.horizonY * _h;
    canvas.drawRect(
      Rect.fromLTWH(0, y, _w, _h - y),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(c.sky[2], const Color(0xFF060B12), .55)!, _nearColor],
        ).createShader(Rect.fromLTWH(0, y, _w, _h - y)),
    );
    // The moon's road on the water, and a few long swells.
    final moonOnWater = c.moon == 0 ? .5 : c.moonX;
    for (var i = 0; i < 12; i++) {
      final ly = y + 6 + i * 7.0;
      final spread = 10 + i * 6.0;
      final cx = moonOnWater * _w + (c.unit(30 + i) - .5) * 14;
      canvas.drawLine(
        Offset(cx - spread, ly),
        Offset(cx + spread, ly),
        Paint()
          ..color = const Color(0xFFFFE2B4).withValues(alpha: .16 - i * .01)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < 9; i++) {
      final ly = y + 10 + c.unit(60 + i) * (_h - y - 12);
      final cx = c.unit(80 + i) * _w;
      final spread = 14 + 26 * c.unit(90 + i);
      canvas.drawLine(
        Offset(cx - spread, ly),
        Offset(cx + spread, ly),
        Paint()
          ..color = const Color(0xFFB9CBE0).withValues(alpha: .07)
          ..strokeWidth = 1.4,
      );
    }
  }

  void _rooftops(Canvas canvas, {required bool rain}) {
    final y = c.horizonY * _h;
    // Far skyline, then a nearer row, then the roof the storyteller sits on.
    final rows = c.horizon == 2 ? 3 : 2;
    for (var layer = 0; layer < rows; layer++) {
      final color = layer == 0
          ? _far
          : (layer == 1 ? _midColor : Color.lerp(_midColor, _nearColor, .5)!);
      var x = -10.0;
      var seedIndex = 0;
      while (x < _w + 20) {
        final w = 34 + 46 * c.unit(200 + layer * 40 + seedIndex);
        final top = y - (layer == 0 ? 26 : 14) -
            44 * c.unit(300 + layer * 40 + seedIndex);
        canvas.drawRect(Rect.fromLTWH(x, top, w, _h - top), Paint()..color = color);
        // A lit window here and there, warm and small.
        if (c.unit(400 + layer * 40 + seedIndex) > .55) {
          canvas.drawRect(
            Rect.fromLTWH(x + w * .3, top + 12, 4.5, 6),
            Paint()..color = const Color(0xFFFFC27A).withValues(alpha: .55),
          );
        }
        if (c.unit(500 + layer * 40 + seedIndex) > .78) {
          // A minaret, on some streets.
          canvas.drawRect(
            Rect.fromLTWH(x + w * .55, top - 22, 6, 26),
            Paint()..color = color,
          );
        }
        x += w + 4 + 10 * c.unit(600 + layer * 40 + seedIndex);
        seedIndex++;
      }
    }
    // The roof edge in front, which the figure sits behind.
    canvas.drawRect(
      Rect.fromLTWH(0, _h - 26, _w, 26),
      Paint()..color = _nearColor,
    );
    if (rain) {
      // A window frame at the edges, as if watched from inside.
      final frame = Paint()..color = const Color(0xFF05080D).withValues(alpha: .9);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 16, _h), frame);
      canvas.drawRect(const Rect.fromLTWH(_w - 16, 0, 16, _h), frame);
      canvas.drawRect(const Rect.fromLTWH(0, 0, _w, 10), frame);
    }
  }

  void _rails(Canvas canvas) {
    final y = c.horizonY * _h;
    // The field, then the line running to the horizon.
    canvas.drawRect(
      Rect.fromLTWH(0, y, _w, _h - y),
      Paint()..color = _midColor,
    );
    final vanish = Offset(_w * (.4 + .2 * c.unit(11)), y);
    for (final off in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(vanish.dx + off * 6, vanish.dy)
          ..lineTo(vanish.dx + off * 120, _h),
        Paint()
          ..color = const Color(0xFF1B2330)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }
    // Sleepers, closer together as they recede.
    for (var i = 1; i < 9; i++) {
      final t = i / 9;
      final yy = vanish.dy + (y + (_h - y)) * t * t;
      final half = 6 + 110 * t * t;
      canvas.drawLine(
        Offset(vanish.dx - half, yy),
        Offset(vanish.dx + half, yy),
        Paint()
          ..color = const Color(0xFF101720)
          ..strokeWidth = 1 + 3 * t,
      );
    }
    // Telegraph poles along the line, each shorter than the last.
    for (var i = 0; i < 3 + c.horizon * 2; i++) {
      final t = .18 + i * .18;
      final px = vanish.dx + (i.isEven ? -1 : 1) * (30 + 120 * t * t);
      final py = vanish.dy + 40 * t * t + 6;
      final h = 44 - 22 * t;
      canvas.drawRect(
        Rect.fromLTWH(px, py - h, 2.6, h),
        Paint()..color = const Color(0xFF0B1119),
      );
      canvas.drawLine(
        Offset(px - 7, py - h + 5),
        Offset(px + 9, py - h + 5),
        Paint()
          ..color = const Color(0xFF0B1119)
          ..strokeWidth = 1.6,
      );
    }
  }

  void _hills(Canvas canvas) {
    final y = c.horizonY * _h;
    for (var layer = 0; layer < 2 + (c.horizon == 2 ? 1 : 0); layer++) {
      final base = y + layer * 18;
      final path = Path()..moveTo(0, _h);
      path.lineTo(0, base);
      for (var x = 0.0; x <= _w; x += 16) {
        final t = x / _w;
        path.lineTo(
            x,
            base -
                (16 - layer * 5) *
                    (0.5 +
                        0.5 *
                            math.sin(t * (3 + layer) + layer + c.unit(21 + layer) * 5)));
      }
      path
        ..lineTo(_w, _h)
        ..close();
      canvas.drawPath(path,
          Paint()..color = layer == 0 ? _far : _midColor);
    }
  }

  void _lamp(Canvas canvas) {
    final center = Offset(
      c.lightSide < 0 ? 30 : _w - 30,
      c.lightY * _h,
    );
    canvas.drawCircle(
      center,
      96,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC48A).withValues(alpha: c.lightStrength),
          const Color(0xFFFFC48A).withValues(alpha: c.lightStrength * .3),
          const Color(0xFFFFC48A).withValues(alpha: 0),
        ], stops: const [0.0, .55, 1.0])
            .createShader(Rect.fromCircle(center: center, radius: 96)),
    );
  }

  void _air(Canvas canvas) {
    if (c.rain) {
      final paint = Paint()
        ..color = const Color(0xFFC9DCEC).withValues(alpha: .18)
        ..strokeWidth = 1.1;
      for (var i = 0; i < 40; i++) {
        final x = c.unit(800 + i) * (_w + 40) - 20;
        final y = c.unit(900 + i) * _h;
        final len = 6 + 8 * c.unit(1000 + i);
        canvas.drawLine(Offset(x, y), Offset(x - 2.5, y + len), paint);
      }
    }
    if (c.mist) {
      final rect = Rect.fromLTWH(0, c.horizonY * _h - 16, _w, 34);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFAFC4D8).withValues(alpha: 0),
              const Color(0xFFAFC4D8).withValues(alpha: .07),
              const Color(0xFFAFC4D8).withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
  }

  /// Air between the horizon and the eye, then the dark at the edges. Without
  /// these two the layers look cut out rather than painted one behind the
  /// other.
  void _depth(Canvas canvas) {
    final y = c.horizonY * _h;
    final haze = Rect.fromLTWH(0, y - 30, _w, 70);
    canvas.drawRect(
      haze,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFAFC4D8).withValues(alpha: 0),
            const Color(0xFFAFC4D8).withValues(alpha: .06),
            const Color(0xFFAFC4D8).withValues(alpha: 0),
          ],
        ).createShader(haze),
    );
    const all = Rect.fromLTWH(0, 0, _w, _h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = const RadialGradient(
          radius: .82,
          colors: [Color(0x00000000), Color(0x00000000), Color(0x66060A10)],
          stops: [0.0, .55, 1.0],
        ).createShader(all),
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.c.seed != c.seed || old.c.theme != c.theme;
}
