import 'package:flutter/material.dart';

const sceneAssets = {
  'rain': 'assets/scenes/rain.webp',
  'sea': 'assets/scenes/sea.webp',
  'desert': 'assets/scenes/desert.webp',
  'home': 'assets/scenes/home.webp',
  'travel': 'assets/scenes/travel.webp',
  'kids': 'assets/scenes/kids.webp',
};

/// A single still behind the storyteller. Controls and text remain on the
/// original dark surface, not over the painting.
class StoryScene extends StatelessWidget {
  const StoryScene({super.key, required this.theme, required this.child});
  final String theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final asset = sceneAssets[theme];
    if (asset == null) return child;
    return LayoutBuilder(builder: (context, constraints) {
      final height = (constraints.maxWidth * 9 / 16).clamp(108.0, 164.0);
      return SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0xFF101925)),
            Image.asset(asset,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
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
