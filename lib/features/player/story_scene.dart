import 'dart:math' as math;

import 'package:flutter/material.dart';

const sceneAssets = {
  'rain': 'assets/scenes/rain.webp',
  'sea': 'assets/scenes/sea.webp',
  'desert': 'assets/scenes/desert.webp',
  'home': 'assets/scenes/home.webp',
  'travel': 'assets/scenes/travel.webp',
  'kids': 'assets/scenes/kids.webp',
};

/// A different frame of the same painting for every story.
///
/// The themes carry the mood, but four stories share a theme, and the same
/// picture behind all four is what makes the screen feel like it never
/// changed. Each story now takes its own part of the painting: a different
/// crop, a different warmth, its own lamp glow and its own few stars, all
/// derived from the story id so a story looks the same every time it is
/// opened. Nothing here is random at runtime.
class SceneVariation {
  const SceneVariation(this.seed);

  factory SceneVariation.of(String key) => SceneVariation(_hash(key));

  final int seed;

  static int _hash(String value) {
    var h = 2166136261;
    for (final unit in value.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0x7fffffff;
    }
    return h == 0 ? 1 : h;
  }

  /// A stable 0..1 for a given salt.
  double unit(int salt) {
    final x = math.sin((seed % 100000) * .00037 + salt * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// Which part of the painting this story is framed on.
  Alignment get alignment =>
      Alignment(-.75 + 1.5 * unit(1), -.45 + .9 * unit(2));

  /// Slightly closer or further, so the crop is not the only difference.
  double get zoom => 1.06 + .16 * unit(3);

  /// A little warmer or a little cooler, never enough to change the mood.
  ColorFilter get grade {
    final warm = .5 + .5 * unit(4);
    final bright = .94 + .10 * unit(5);
    return ColorFilter.matrix(<double>[
      bright * (.97 + .07 * warm), 0, 0, 0, 4 * warm,
      0, bright, 0, 0, 0,
      0, 0, bright * (1.03 - .07 * warm), 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  /// Where the story's lamp sits, as a fraction of the painting.
  Offset get glow => Offset(.15 + .70 * unit(6), .18 + .45 * unit(7));

  double get glowStrength => .12 + .12 * unit(8);

  int get stars => 3 + (unit(9) * 6).floor();

  double get cloudY => .10 + .22 * unit(10);
}

/// A single still behind the storyteller. Controls and text remain on the
/// original dark surface, not over the painting.
class StoryScene extends StatelessWidget {
  const StoryScene({
    super.key,
    required this.theme,
    required this.child,
    this.story,
  });

  final String theme;

  /// The story being told. Its id decides which frame of the painting shows,
  /// so two stories in the same theme do not share a backdrop.
  final String? story;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final asset = sceneAssets[theme];
    if (asset == null) return child;
    final variation = SceneVariation.of(story ?? theme);
    return LayoutBuilder(builder: (context, constraints) {
      final height = (constraints.maxWidth * 9 / 16).clamp(108.0, 164.0);
      return SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0xFF101925)),
            ColorFiltered(
              colorFilter: variation.grade,
              child: Transform.scale(
                scale: variation.zoom,
                alignment: variation.alignment,
                child: Image.asset(asset,
                    fit: BoxFit.cover,
                    alignment: variation.alignment,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
            CustomPaint(painter: _SceneAir(variation)),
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

/// The air over the painting: the story's lamp, its few stars, one soft
/// cloud. Kept faint, because this sits behind a person telling a bedtime
/// story.
class _SceneAir extends CustomPainter {
  _SceneAir(this.variation);

  final SceneVariation variation;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Offset(
      variation.glow.dx * size.width,
      variation.glow.dy * size.height,
    );
    final radius = size.width * .42;
    canvas.drawCircle(
      glow,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC48A).withValues(alpha: variation.glowStrength),
          const Color(0xFFFFC48A).withValues(alpha: variation.glowStrength * .35),
          const Color(0xFFFFC48A).withValues(alpha: 0),
        ], stops: const [0.0, .55, 1.0])
            .createShader(Rect.fromCircle(center: glow, radius: radius)),
    );

    final starPaint = Paint()..color = const Color(0xFFFFE9C8);
    for (var i = 0; i < variation.stars; i++) {
      final x = variation.unit(20 + i) * size.width;
      final y = variation.unit(40 + i) * size.height * .55;
      final r = .6 + 1.0 * variation.unit(60 + i);
      canvas.drawCircle(Offset(x, y),
          r, starPaint..color = const Color(0xFFFFE9C8).withValues(
              alpha: .18 + .42 * variation.unit(80 + i)));
    }

    // One thin cloud, low over the horizon.
    final cloud = Rect.fromCenter(
      center: Offset(size.width * (.2 + .6 * variation.unit(11)),
          size.height * variation.cloudY),
      width: size.width * (.45 + .3 * variation.unit(12)),
      height: size.height * .16,
    );
    canvas.drawOval(
      cloud,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFF9FB4CC).withValues(alpha: .10),
          const Color(0xFF9FB4CC).withValues(alpha: 0),
        ]).createShader(cloud),
    );
  }

  @override
  bool shouldRepaint(_SceneAir old) => old.variation.seed != variation.seed;
}
