import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A painted scene, composed for one story.
///
/// Every story is a room at night: a wall, a window onto that story's
/// outside, a wooden table, a lamp, and one or two things left on the table.
/// The story id picks the view through the window, the weather, where the
/// lamp stands and what was left behind, so no two stories share a picture
/// and a story always looks the same when it is opened again.
///
/// Drawn with canvas calls only: nothing is fetched, licensed or random at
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

  int pick(int salt, int count) =>
      (unit(salt) * count).floor().clamp(0, count - 1);

  bool chance(int salt, double p) => unit(salt) < p;

  /// The six nights, all of them dark, none of them the same.
  static const nights = <List<Color>>[
    [Color(0xFF0B1524), Color(0xFF16283C), Color(0xFF3A5674)], // blue hour
    [Color(0xFF120E1D), Color(0xFF2C1D36), Color(0xFF6A4046)], // dusk amber
    [Color(0xFF070C15), Color(0xFF0E1826), Color(0xFF1E2D40)], // deep night
    [Color(0xFF071417), Color(0xFF10303A), Color(0xFF2E5A64)], // moonlit teal
    [Color(0xFF0B1016), Color(0xFF1A2430), Color(0xFF3B4652)], // storm
    [Color(0xFF0A0E16), Color(0xFF1A1A22), Color(0xFF3A2A28)], // lamp night
  ];

  List<Color> get night => nights[pick(1, nights.length)];

  /// The room's own wall, a shade of the night outside.
  Color get wallTop => Color.lerp(night[0], const Color(0xFF05080E), .35)!;
  Color get wallBottom => Color.lerp(night[1], const Color(0xFF05080E), .45)!;

  int get moon => pick(2, 4);
  double get moonX => .10 + .80 * unit(3);
  double get moonY => .12 + .26 * unit(4);
  double get moonR => 6 + 6 * unit(5);

  int get stars => 16 + pick(6, 26);
  int get clouds => pick(7, 3);

  /// Which side the lamp stands on: -1 left, +1 right.
  double get lampSide => unit(8) < .5 ? -1 : 1;
  double get lampHeight => .30 + .16 * unit(9);

  /// Which side the window is on, and how wide.
  bool get windowLeft => unit(10) < .5;
  double get windowWidth => .34 + .08 * unit(11);
  double get windowX => windowLeft ? .04 + .04 * unit(9) : .92 - windowWidth;
  double get windowTop => .10 + .07 * unit(12);

  bool get rain => theme == 'rain' ? unit(13) < .8 : unit(13) < .18;
  bool get mist => unit(14) < .4;

  /// Which outside this story looks onto. The theme decides the family, the
  /// seed decides which of its three views.
  int get view => pick(15, 3);

  /// What was left on the table.
  int get prop => pick(16, 4);
  bool get secondProp => chance(17, .45);
  bool get picture => chance(18, .55);
  bool get plant => chance(19, .6);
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
            CustomPaint(painter: _RoomPainter(composition)),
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

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.c);

  final SceneComposition c;

  static const double _w = 400;
  static const double _h = 225;
  static const double _tableTop = 168;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _w, size.height / _h);
    _wall(canvas);
    _window(canvas);
    _picture(canvas);
    _table(canvas);
    _lampLight(canvas);
    _lamp(canvas);
    _props(canvas);
    _grain(canvas);
    _vignette(canvas);
    canvas.restore();
  }

  // ----------------------------------------------------------------- wall --
  void _wall(Canvas canvas) {
    const all = Rect.fromLTWH(0, 0, _w, _h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.wallTop, c.wallBottom],
        ).createShader(all),
    );
    // The wall is not flat: a slow wash of colour, darker in the corners.
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(c.lampSide * .6, -.2),
          radius: 1.1,
          colors: [
            c.night[1].withValues(alpha: .28),
            const Color(0x00000000),
            const Color(0x55000000),
          ],
          stops: const [0.0, .55, 1.0],
        ).createShader(all),
    );
    // The lamp's light on the wall: soft, warm, and falling off with distance.
    final lampX = c.lampSide < 0 ? 40.0 : _w - 40;
    final pool = Rect.fromCircle(
        center: Offset(lampX, _tableTop - 60), radius: 130);
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFB870).withValues(alpha: .16),
          const Color(0xFFFFB870).withValues(alpha: .06),
          const Color(0xFFFFB870).withValues(alpha: 0),
        ], stops: const [0.0, .45, 1.0])
            .createShader(pool),
    );
    // Old plaster: a few soft strokes, so the wall has a surface.
    for (var i = 0; i < 14; i++) {
      final y = c.unit(60 + i) * _tableTop;
      canvas.drawLine(
        Offset(0, y),
        Offset(_w, y + (c.unit(80 + i) - .5) * 10),
        Paint()
          ..color = (c.unit(90 + i) > .5 ? Colors.white : Colors.black)
              .withValues(alpha: .018)
          ..strokeWidth = 2 + 6 * c.unit(100 + i)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  // --------------------------------------------------------------- window --
  void _window(Canvas canvas) {
    final w = c.windowWidth * _w;
    final x = c.windowX * _w;
    final top = c.windowTop * _h;
    final rect = Rect.fromLTWH(x, top, w, _tableTop - top - 8);
    final frame = rect.inflate(5);

    // The reveal: the wall is thick, so the opening has a lit inner edge.
    canvas.drawRect(frame, Paint()..color = const Color(0xFF16100B));
    canvas.drawRect(rect, Paint()..color = c.night[0]);

    canvas.save();
    canvas.clipRect(rect);
    _outside(canvas, rect);
    _glass(canvas, rect);
    canvas.restore();

    // The wooden frame, and the mullions that make it a window.
    final wood = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF4A3524),
          const Color(0xFF2B1D13),
          const Color(0xFF3A2819),
        ],
      ).createShader(frame);
    canvas.drawRect(Rect.fromLTWH(frame.left, frame.top, frame.width, 6), wood);
    canvas.drawRect(
        Rect.fromLTWH(frame.left, frame.bottom - 6, frame.width, 6), wood);
    canvas.drawRect(Rect.fromLTWH(frame.left, frame.top, 6, frame.height), wood);
    canvas.drawRect(
        Rect.fromLTWH(frame.right - 6, frame.top, 6, frame.height), wood);
    canvas.drawRect(Rect.fromLTWH(rect.center.dx - 2.5, rect.top, 5, rect.height), wood);
    canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top + rect.height * .46, rect.width, 5),
        wood);
    // A curtain on the wall side of the window, gathered in folds.
    final curtainLeft = c.windowLeft;
    final cx0 = curtainLeft ? frame.left - 16 : frame.right - 4;
    final curtain = Rect.fromLTWH(cx0, frame.top - 6, 20, _tableTop - frame.top + 6);
    canvas.drawRect(
      curtain,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF3A2A33),
            const Color(0xFF22171F),
            const Color(0xFF31222A),
          ],
        ).createShader(curtain),
    );
    for (var i = 0; i < 4; i++) {
      final fx = curtain.left + 3 + i * 4.6;
      canvas.drawLine(
        Offset(fx, curtain.top),
        Offset(fx + (c.unit(120 + i) - .5) * 3, curtain.bottom),
        Paint()
          ..color = const Color(0xFF000000).withValues(alpha: .18)
          ..strokeWidth = 1.6,
      );
    }

    // The sill, catching the room's light on its top edge.
    canvas.drawRect(
      Rect.fromLTWH(frame.left - 6, frame.bottom, frame.width + 12, 7),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF6B4E33), const Color(0xFF2A1C12)],
        ).createShader(
            Rect.fromLTWH(frame.left - 6, frame.bottom, frame.width + 12, 7)),
    );
  }

  void _outside(Canvas canvas, Rect rect) {
    // The sky through the glass.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: c.night,
          stops: const [0.0, .62, 1.0],
        ).createShader(rect),
    );

    // Stars, thinning toward the horizon.
    final star = Paint();
    for (var i = 0; i < c.stars; i++) {
      final sx = rect.left + c.unit(100 + i) * rect.width;
      final sy = rect.top + c.unit(200 + i) * rect.height * .55;
      star.color = const Color(0xFFFFE9C8)
          .withValues(alpha: .14 + .44 * c.unit(300 + i));
      canvas.drawCircle(Offset(sx, sy), .5 + .9 * c.unit(400 + i), star);
    }

    _moon(canvas, rect);
    _clouds(canvas, rect);

    switch (c.theme) {
      case 'desert':
        _dunes(canvas, rect);
      case 'sea':
        _sea(canvas, rect);
      case 'rain':
      case 'home':
        _street(canvas, rect);
      case 'travel':
        _rail(canvas, rect);
      default:
        _hills(canvas, rect);
    }
  }

  void _moon(Canvas canvas, Rect rect) {
    if (c.moon == 0) return;
    final center = Offset(
      rect.left + c.moonX * rect.width,
      rect.top + c.moonY * rect.height,
    );
    final r = c.moonR;
    canvas.drawCircle(
      center,
      r * 6,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFD9A0).withValues(alpha: .22),
          const Color(0xFFFFD9A0).withValues(alpha: .06),
          const Color(0xFFFFD9A0).withValues(alpha: 0),
        ], stops: const [0.0, .4, 1.0])
            .createShader(Rect.fromCircle(center: center, radius: r * 6)),
    );
    if (c.moon == 1) {
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFF6E2B8));
      canvas.drawCircle(center.translate(r * .54, -r * .24), r * .94,
          Paint()..color = c.night[1]);
    } else {
      canvas.drawCircle(center, r, Paint()..color = const Color(0xFFF7E7C4));
      canvas.drawCircle(center.translate(-r * .3, r * .2), r * .17,
          Paint()..color = const Color(0xFFE3CFA6).withValues(alpha: .8));
      canvas.drawCircle(center.translate(r * .22, -r * .28), r * .11,
          Paint()..color = const Color(0xFFE3CFA6).withValues(alpha: .7));
    }
  }

  void _clouds(Canvas canvas, Rect rect) {
    for (var i = 0; i < c.clouds; i++) {
      final center = Offset(
        rect.left + c.unit(500 + i) * rect.width,
        rect.top + (.10 + .34 * c.unit(600 + i)) * rect.height,
      );
      final cloud = Rect.fromCenter(
          center: center,
          width: rect.width * (.5 + .5 * c.unit(700 + i)),
          height: rect.height * (.10 + .07 * c.unit(800 + i)));
      canvas.drawOval(
        cloud,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFF9FB4CC).withValues(alpha: .13),
            const Color(0xFF9FB4CC).withValues(alpha: 0),
          ]).createShader(cloud),
      );
    }
  }

  Color get _far => Color.lerp(c.night[2], const Color(0xFF070D18), .42)!;
  Color get _near => const Color(0xFF05090F);

  void _dunes(Canvas canvas, Rect rect) {
    final horizon = rect.top + rect.height * .58;
    for (var layer = 0; layer < 2 + c.view; layer++) {
      final base = horizon + layer * rect.height * .10;
      final amp = rect.height * (.13 - layer * .02);
      final path = Path()..moveTo(rect.left, rect.bottom);
      path.lineTo(rect.left, base);
      for (var x = rect.left; x <= rect.right; x += 8) {
        final t = (x - rect.left) / rect.width;
        path.lineTo(
            x,
            base -
                amp *
                    (.5 +
                        .5 *
                            math.sin(t * (2.4 + layer * .7) +
                                layer * 2.1 +
                                c.unit(20 + layer) * 6)));
      }
      path
        ..lineTo(rect.right, rect.bottom)
        ..close();
      final color = Color.lerp(_far, _near, layer / (2 + c.view));
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color!, Color.lerp(color, Colors.black, .4)!],
          ).createShader(Rect.fromLTWH(rect.left, base - amp, rect.width,
              rect.bottom - base + amp)),
      );
      // Moonlight on the crest of each ridge.
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFC48A).withValues(alpha: .12 - .03 * layer)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  void _sea(Canvas canvas, Rect rect) {
    final horizon = rect.top + rect.height * .56;
    canvas.drawRect(
      Rect.fromLTWH(rect.left, horizon, rect.width, rect.bottom - horizon),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(c.night[2], const Color(0xFF05090F), .5)!,
            _near
          ],
        ).createShader(
            Rect.fromLTWH(rect.left, horizon, rect.width, rect.bottom - horizon)),
    );
    final roadX = rect.left + (c.moon == 0 ? .5 : c.moonX) * rect.width;
    for (var i = 0; i < 14; i++) {
      final y = horizon + 4 + i * (rect.bottom - horizon) / 15;
      final spread = 6 + i * 3.2;
      canvas.drawLine(
        Offset(roadX + (c.unit(30 + i) - .5) * 10, y),
        Offset(roadX + (c.unit(30 + i) - .5) * 10 + spread * 2, y),
        Paint()
          ..color = const Color(0xFFFFE2B4).withValues(alpha: .18 - i * .01)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < 10; i++) {
      final y = horizon + c.unit(60 + i) * (rect.bottom - horizon);
      final x = rect.left + c.unit(80 + i) * rect.width;
      final spread = 8 + 22 * c.unit(90 + i);
      canvas.drawLine(
        Offset(x - spread, y),
        Offset(x + spread, y),
        Paint()
          ..color = const Color(0xFFB9CBE0).withValues(alpha: .08)
          ..strokeWidth = 1.2,
      );
    }
  }

  void _street(Canvas canvas, Rect rect) {
    final horizon = rect.top + rect.height * .62;
    // Two rows of rooftops, the far one washed by the sky, the near one dark.
    for (var layer = 0; layer < 2 + (c.view == 2 ? 1 : 0); layer++) {
      final color = Color.lerp(_far, _near, layer * .45)!;
      var x = rect.left - 6;
      var i = 0;
      while (x < rect.right + 10) {
        final w = rect.width * (.10 + .10 * c.unit(200 + layer * 30 + i));
        final top = horizon -
            rect.height * (.06 + .14 * c.unit(300 + layer * 30 + i)) -
            layer * 6;
        canvas.drawRect(
            Rect.fromLTWH(x, top, w, rect.bottom - top), Paint()..color = color);
        // A roof line, a parapet, a chimney.
        canvas.drawRect(Rect.fromLTWH(x, top - 2, w, 2.5),
            Paint()..color = Color.lerp(color, Colors.white, .06)!);
        if (c.unit(400 + layer * 30 + i) > .45) {
          canvas.drawRect(
            Rect.fromLTWH(x + w * .28, top + 9, 3.4, 4.6),
            Paint()..color = const Color(0xFFFFC27A).withValues(alpha: .85),
          );
        }
        if (c.unit(450 + layer * 30 + i) > .6) {
          canvas.drawRect(
            Rect.fromLTWH(x + w * .55, top + 17, 3, 4),
            Paint()..color = const Color(0xFFFFB86B).withValues(alpha: .6),
          );
        }
        if (c.unit(500 + layer * 30 + i) > .82) {
          // A minaret, tall and thin, on some streets.
          final mx = x + w * .62;
          canvas.drawRect(
              Rect.fromLTWH(mx, top - 30, 4, 34), Paint()..color = color);
          canvas.drawCircle(Offset(mx + 2, top - 32), 3.4,
              Paint()..color = color);
        }
        x += w + 2 + 6 * c.unit(600 + layer * 30 + i);
        i++;
      }
    }
    // A palm, sometimes, and the lit street below.
    if (c.unit(700) > .45) {
      final px = rect.left + rect.width * (.2 + .6 * c.unit(701));
      final base = horizon + rect.height * .12;
      canvas.drawRect(Rect.fromLTWH(px, base - 26, 2.2, 26),
          Paint()..color = const Color(0xFF0A1119));
      for (var f = 0; f < 6; f++) {
        final a = -math.pi / 2 + (f - 2.5) * .42;
        canvas.drawLine(
          Offset(px + 1, base - 26),
          Offset(px + 1 + math.cos(a) * 13, base - 26 + math.sin(a) * 13),
          Paint()
            ..color = const Color(0xFF0A1119)
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(rect.left, horizon + rect.height * .16, rect.width,
          rect.bottom - horizon),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1420), _near],
        ).createShader(Rect.fromLTWH(rect.left, horizon, rect.width,
            rect.bottom - horizon)),
    );
  }

  void _rail(Canvas canvas, Rect rect) {
    final horizon = rect.top + rect.height * .60;
    canvas.drawRect(
      Rect.fromLTWH(rect.left, horizon, rect.width, rect.bottom - horizon),
      Paint()..color = Color.lerp(c.night[2], const Color(0xFF05090F), .62)!,
    );
    final vanish = Offset(rect.left + rect.width * (.35 + .3 * c.unit(11)),
        horizon);
    for (final off in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(vanish.dx + off * 4, vanish.dy)
          ..lineTo(vanish.dx + off * rect.width * .5, rect.bottom),
        Paint()
          ..color = const Color(0xFF1B2330)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    for (var i = 1; i < 7; i++) {
      final t = i / 7;
      final y = vanish.dy + (rect.bottom - vanish.dy) * t * t;
      final half = 4 + rect.width * .5 * t * t;
      canvas.drawLine(
        Offset(vanish.dx - half, y),
        Offset(vanish.dx + half, y),
        Paint()
          ..color = const Color(0xFF101720)
          ..strokeWidth = 1 + 2.5 * t,
      );
    }
    for (var i = 0; i < 3 + c.view * 2; i++) {
      final t = .16 + i * .16;
      final px = vanish.dx + (i.isEven ? -1 : 1) * (10 + rect.width * .5 * t * t);
      final py = vanish.dy + (rect.bottom - vanish.dy) * t * t * .6;
      final h = rect.height * (.24 - .13 * t);
      canvas.drawRect(
          Rect.fromLTWH(px, py - h, 1.8, h), Paint()..color = const Color(0xFF080D14));
      canvas.drawLine(
        Offset(px - 5, py - h + 4),
        Offset(px + 7, py - h + 4),
        Paint()
          ..color = const Color(0xFF080D14)
          ..strokeWidth = 1.3,
      );
    }
  }

  void _hills(Canvas canvas, Rect rect) {
    final horizon = rect.top + rect.height * .60;
    for (var layer = 0; layer < 2 + (c.view == 2 ? 1 : 0); layer++) {
      final base = horizon + layer * rect.height * .12;
      final path = Path()..moveTo(rect.left, rect.bottom);
      path.lineTo(rect.left, base);
      for (var x = rect.left; x <= rect.right; x += 8) {
        final t = (x - rect.left) / rect.width;
        path.lineTo(
            x,
            base -
                rect.height *
                    (.09 - layer * .02) *
                    (.5 +
                        .5 *
                            math.sin(t * (3 + layer) +
                                layer +
                                c.unit(21 + layer) * 5)));
      }
      path
        ..lineTo(rect.right, rect.bottom)
        ..close();
      final color = Color.lerp(_far, _near, layer * .4)!;
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFFC48A).withValues(alpha: .09)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  /// Weather on the glass: rain running down, or the fog of a warm room.
  void _glass(Canvas canvas, Rect rect) {
    if (c.rain) {
      final paint = Paint()
        ..color = const Color(0xFFC9DCEC).withValues(alpha: .26)
        ..strokeWidth = .9;
      for (var i = 0; i < 60; i++) {
        final x = rect.left + c.unit(800 + i) * rect.width;
        final y = rect.top + c.unit(900 + i) * rect.height;
        final len = 5 + 11 * c.unit(1000 + i);
        canvas.drawLine(Offset(x, y), Offset(x - 1.6, y + len), paint);
      }
      // Beads of water sitting on the glass.
      for (var i = 0; i < 22; i++) {
        canvas.drawCircle(
          Offset(rect.left + c.unit(1100 + i) * rect.width,
              rect.top + c.unit(1200 + i) * rect.height),
          .8 + 1.2 * c.unit(1300 + i),
          Paint()..color = const Color(0xFFE8F2FA).withValues(alpha: .22),
        );
      }
    }
    if (c.mist) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFAFC4D8).withValues(alpha: 0),
              const Color(0xFFAFC4D8).withValues(alpha: .10),
              const Color(0xFFAFC4D8).withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    // The room reflected faintly in the glass.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF7A8FA6).withValues(alpha: .05),
            const Color(0x00000000),
            const Color(0xFFFFC48A).withValues(alpha: .04),
          ],
        ).createShader(rect),
    );
  }

  // -------------------------------------------------------------- picture --
  void _picture(Canvas canvas) {
    if (!c.picture) return;
    // On the free stretch of wall: the window takes one side, the picture
    // the other, so they never sit on top of each other.
    final windowRight = (c.windowX + c.windowWidth) * _w;
    final x = windowRight < _w * .55 ? _w * .70 : _w * .08;
    final y = _h * (.12 + .05 * c.unit(20));
    final frame = Rect.fromLTWH(x, y, 34, 44);
    canvas.drawRect(
      frame.inflate(3),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF6B4E33), const Color(0xFF2A1C12)],
        ).createShader(frame.inflate(3)),
    );
    canvas.drawRect(frame, Paint()..color = const Color(0xFF111A26));
    canvas.drawCircle(frame.center.translate(0, 4), 7,
        Paint()..color = const Color(0xFFFFC48A).withValues(alpha: .10));
    canvas.drawRect(Rect.fromLTWH(frame.left, frame.bottom - 12, frame.width, 12),
        Paint()..color = const Color(0xFF0C131C));
  }

  // ---------------------------------------------------------------- table --
  void _table(Canvas canvas) {
    final rect = Rect.fromLTWH(0, _tableTop, _w, _h - _tableTop);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF3A2417), const Color(0xFF120A06)],
        ).createShader(rect),
    );
    // The front edge of the table, catching a line of light.
    canvas.drawRect(
      Rect.fromLTWH(0, _tableTop, _w, 2.4),
      Paint()
        ..shader = LinearGradient(colors: [
          const Color(0xFF8A6242).withValues(alpha: .5),
          const Color(0xFF8A6242).withValues(alpha: .12),
        ]).createShader(Rect.fromLTWH(0, _tableTop, _w, 2.4)),
    );
    // The lamp's sheen on the wood, and the soft reflection it leaves.
    final sheenX = c.lampSide < 0 ? 54.0 : _w - 54;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(sheenX, _tableTop + 12), width: 190, height: 34),
      Paint()
        ..color = const Color(0xFFFFB870).withValues(alpha: .12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Grain, long and slow.
    for (var i = 0; i < 9; i++) {
      final y = _tableTop + 6 + i * 6.0;
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(_w * .3, y + (c.unit(30 + i) - .5) * 5, _w * .7,
              y - (c.unit(40 + i) - .5) * 5, _w, y),
        Paint()
          ..color = const Color(0xFF000000).withValues(alpha: .10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
    }
  }

  // ------------------------------------------------------------ the lamp ---
  void _lampLight(Canvas canvas) {
    // The pool of light the lamp throws on the table, and up the wall.
    final center = Offset(
      c.lampSide < 0 ? 54 : _w - 54,
      _tableTop - 4,
    );
    canvas.drawCircle(
      center,
      78,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC07A).withValues(alpha: .22),
          const Color(0xFFFFC07A).withValues(alpha: .08),
          const Color(0xFFFFC07A).withValues(alpha: 0),
        ], stops: const [0.0, .45, 1.0])
            .createShader(Rect.fromCircle(center: center, radius: 78)),
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(center.dx, _tableTop + 16), width: 150, height: 40),
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC07A).withValues(alpha: .26),
          const Color(0xFFFFC07A).withValues(alpha: 0),
        ]).createShader(Rect.fromCenter(
            center: Offset(center.dx, _tableTop + 16), width: 150, height: 40)),
    );
  }

  void _lamp(Canvas canvas) {
    final baseX = c.lampSide < 0 ? 40.0 : _w - 40;
    final shadeY = _tableTop - 46 - 18 * c.lampHeight;
    final brass = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFD8AE6B),
          const Color(0xFF8A6535),
          const Color(0xFF5A3F20),
        ],
      ).createShader(Rect.fromLTWH(baseX - 20, shadeY - 20, 40, 70));

    // The stand and its base.
    canvas.drawRect(
      Rect.fromLTWH(baseX - 1.6, shadeY + 8, 3.2, _tableTop - shadeY - 10),
      brass,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(baseX, _tableTop - 2), width: 26, height: 8),
      brass,
    );
    // The shade: a cone, lit from inside at the bottom edge.
    final shade = Path()
      ..moveTo(baseX - 17, shadeY + 10)
      ..lineTo(baseX + 17, shadeY + 10)
      ..lineTo(baseX + 9, shadeY - 9)
      ..lineTo(baseX - 9, shadeY - 9)
      ..close();
    canvas.drawPath(shade, brass);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(baseX, shadeY + 10), width: 34, height: 9),
      Paint()..color = const Color(0xFFFFD9A0),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(baseX, shadeY + 10), width: 30, height: 7),
      Paint()..color = const Color(0xFFFFF0CF),
    );
    canvas.drawCircle(
      Offset(baseX, shadeY + 9),
      26,
      Paint()
        ..color = const Color(0xFFFFD79B).withValues(alpha: .5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    // The light leaving the shade.
    canvas.drawPath(
      Path()
        ..moveTo(baseX - 15, shadeY + 11)
        ..lineTo(baseX + 15, shadeY + 11)
        ..lineTo(baseX + 46, _tableTop + 6)
        ..lineTo(baseX - 46, _tableTop + 6)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFC07A).withValues(alpha: .22),
            const Color(0xFFFFC07A).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(baseX - 46, shadeY, 92, _tableTop - shadeY)),
    );
  }

  // --------------------------------------------------------------- props ---
  void _props(Canvas canvas) {
    final side = -c.lampSide; // opposite the lamp, so the table is balanced
    final x = side < 0 ? 96.0 : _w - 96;
    final y = _tableTop + 18;
    switch (c.prop) {
      case 0:
        _cup(canvas, Offset(x, y));
      case 1:
        _book(canvas, Offset(x, y + 2));
      case 2:
        _cup(canvas, Offset(x, y));
        _book(canvas, Offset(x + side * 30, y + 3));
      default:
        _teapot(canvas, Offset(x, y));
    }
    if (c.plant) _plant(canvas, Offset(side < 0 ? 14.0 : _w - 14, _tableTop + 2));
  }

  void _cup(Canvas canvas, Offset at) {
    final body = Path()
      ..moveTo(at.dx - 7, at.dy - 12)
      ..lineTo(at.dx + 7, at.dy - 12)
      ..lineTo(at.dx + 5, at.dy + 2)
      ..lineTo(at.dx - 5, at.dy + 2)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFE7DFCE));
    // The pattern band, the way a tea glass is painted.
    canvas.drawRect(
      Rect.fromLTWH(at.dx - 6.6, at.dy - 7, 13.2, 3),
      Paint()..color = const Color(0xFF3E5C7A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at.dx, at.dy - 12), width: 14, height: 4),
      Paint()..color = const Color(0xFFF3EEDF),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at.dx, at.dy - 12), width: 10.5, height: 2.6),
      Paint()..color = const Color(0xFF5A3B22),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at.dx, at.dy + 2), width: 10, height: 3),
      Paint()..color = const Color(0x55000000),
    );
  }

  void _book(Canvas canvas, Offset at) {
    canvas.drawRect(
      Rect.fromLTWH(at.dx - 15, at.dy - 5, 30, 6),
      Paint()..color = const Color(0xFF6E3B33),
    );
    canvas.drawRect(
      Rect.fromLTWH(at.dx - 15, at.dy - 6.5, 30, 2),
      Paint()..color = const Color(0xFFE3D6B8),
    );
    canvas.drawRect(
      Rect.fromLTWH(at.dx - 15, at.dy + 1, 30, 2.5),
      Paint()..color = const Color(0xFF2A1712),
    );
  }

  void _teapot(Canvas canvas, Offset at) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at.dx, at.dy - 6), width: 22, height: 18),
      Paint()..color = const Color(0xFFB9AE97),
    );
    canvas.drawRect(
      Rect.fromLTWH(at.dx + 8, at.dy - 10, 8, 3),
      Paint()..color = const Color(0xFFB9AE97),
    );
    canvas.drawCircle(Offset(at.dx, at.dy - 16), 2.6,
        Paint()..color = const Color(0xFF8E836F));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(at.dx, at.dy + 2), width: 18, height: 4),
      Paint()..color = const Color(0x55000000),
    );
  }

  void _plant(Canvas canvas, Offset at) {
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 7, at.dy - 12)
        ..lineTo(at.dx + 7, at.dy - 12)
        ..lineTo(at.dx + 5, at.dy)
        ..lineTo(at.dx - 5, at.dy)
        ..close(),
      Paint()..color = const Color(0xFF4A3626),
    );
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + (i - 2) * .38;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 12)
          ..quadraticBezierTo(
            at.dx + math.cos(a) * 10,
            at.dy - 18 + math.sin(a) * 8,
            at.dx + math.cos(a) * 17,
            at.dy - 24 + math.sin(a) * 10,
          ),
        Paint()
          ..color = const Color(0xFF1E3A2A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// A little grain over everything, so the flat shapes read as paint.
  void _grain(Canvas canvas) {
    final paint = Paint();
    for (var i = 0; i < 420; i++) {
      final x = c.unit(2000 + i) * _w;
      final y = c.unit(3000 + i) * _h;
      paint.color = (c.unit(4000 + i) > .5 ? Colors.white : Colors.black)
          .withValues(alpha: .035);
      canvas.drawCircle(Offset(x, y), .6 + .8 * c.unit(5000 + i), paint);
    }
  }

  void _vignette(Canvas canvas) {
    const all = Rect.fromLTWH(0, 0, _w, _h);
    canvas.drawRect(
      all,
      Paint()
        ..shader = const RadialGradient(
          radius: .85,
          colors: [Color(0x00000000), Color(0x00000000), Color(0x7705090E)],
          stops: [0.0, .5, 1.0],
        ).createShader(all),
    );
  }

  @override
  bool shouldRepaint(_RoomPainter old) =>
      old.c.seed != c.seed || old.c.theme != c.theme;
}
