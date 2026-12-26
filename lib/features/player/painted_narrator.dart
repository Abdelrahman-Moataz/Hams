import 'package:flutter/material.dart';

/// The narrator, painted.
///
/// A real illustration rather than a figure assembled from shapes: warm, lit
/// by the lamp, sitting at the table. The mouth and the eyes are animated on
/// top of it; the rest of the picture is still.
class PaintedNarrator extends StatelessWidget {
  const PaintedNarrator({super.key, required this.feminine});

  final bool feminine;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      feminine
          ? 'assets/storyteller/narrator-woman.webp'
          : 'assets/storyteller/narrator-man.webp',
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
  }
}
