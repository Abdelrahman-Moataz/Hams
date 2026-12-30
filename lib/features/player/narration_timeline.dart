import 'dart:math' as math;

import 'package:characters/characters.dart';

/// A text-based estimate, not timing extracted from the audio.
class NarrationTimeline {
  NarrationTimeline(List<String> text) {
    for (final paragraph in text) {
      final parts = <NarrationPart>[];
      final start = _total;
      for (final match in _pieces.allMatches(paragraph)) {
        final value = match[0]!;
        final word = _word.hasMatch(value);
        final glyphs = word ? value.characters.toList() : const <String>[];
        final weight = word ? glyphs.length.toDouble() : _pauseWeight(value);
        final part = NarrationPart(value, glyphs, _total, _total + weight);
        _total = part.end;
        parts.add(part);
        if (weight > 0) _cues.add((paragraphs.length, parts.length - 1, part));
      }
      // Lift the brows toward a question mark, then let the pause settle them.
      var left = 0;
      for (final part in parts.reversed) {
        if (_sentenceEnd.hasMatch(part.text) && !part.isWord) {
          left = part.text.contains(RegExp(r'[?؟]')) ? 2 : 0;
        } else if (part.isWord && left > 0) {
          part.question = left == 2 ? 1 : .55;
          left--;
        }
      }
      paragraphs.add(parts);
      _paragraphEnds.add((_total, start));
    }
  }

  static final _pieces = RegExp(
    r"[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}\p{N}]+)*|[.!?؟…]+|\s+|[^\p{L}\p{M}\p{N}\s]",
    unicode: true,
  );
  static final _word = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static final _sentenceEnd = RegExp(r'[.!?؟…]');

  static double _pauseWeight(String text) {
    if (_sentenceEnd.hasMatch(text)) return 5.5;
    if (text.contains(RegExp(r'[,،;؛:—–]'))) return 2.75;
    return 0;
  }

  final paragraphs = <List<NarrationPart>>[];
  final _paragraphEnds = <(double, double)>[];
  final _cues = <(int, int, NarrationPart)>[];
  double _total = 0;

  /// Used only for the old paragraph-level estimate when audio duration is unknown.
  int fallbackParagraph(Duration position, Duration estimate) {
    if (estimate <= Duration.zero || _paragraphEnds.isEmpty || _total <= 0) {
      return 0;
    }
    if (position >= estimate) return 0;
    final stamp = _units(position, estimate);
    final index = _paragraphEnds.indexWhere((p) => p.$1 > stamp && p.$1 > p.$2);
    return index < 0 ? _paragraphEnds.length - 1 : index;
  }

  double _units(Duration position, Duration duration) =>
      duration.inMicroseconds <= 0
          ? 0
          : (position.inMicroseconds / duration.inMicroseconds)
                  .clamp(0.0, 1.0) *
              _total;

  NarrationFrame? at(Duration position, Duration duration) {
    if (duration <= Duration.zero || _cues.isEmpty) return null;
    final point = _units(position, duration);
    if (!point.isFinite) return null;
    if (point >= _total) {
      return NarrationFrame(_cues.last.$1, null, 0, 0, 0, 0, 0);
    }
    var lo = 0;
    var hi = _cues.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (_cues[mid].$3.end <= point) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    // A rounding step at the very end of the story can land past the last cue;
    // the story is finished there, not broken.
    if (lo >= _cues.length) {
      return NarrationFrame(_cues.last.$1, null, 0, 0, 0, 0, 0);
    }
    final (paragraph, index, cue) = _cues[lo];
    if (!cue.isWord) return NarrationFrame(paragraph, null, 0, 0, 0, 0, 0);
    var wordProgress = (point - cue.start) / (cue.end - cue.start);
    if (!wordProgress.isFinite) wordProgress = 0;
    final at = wordProgress * cue.glyphs.length;
    if (!at.isFinite) return NarrationFrame(paragraph, index, 0, 0, 0, 0, 0);
    final glyph = at.floor().clamp(0, cue.glyphs.length - 1);
    final a = _shape(cue.glyphs[glyph]);
    final b = _shape(cue.glyphs[math.min(glyph + 1, cue.glyphs.length - 1)]);
    // Move toward the next letter near the end of this letter's time slice.
    final blend = _ease(((at - glyph - .55) / .45).clamp(0.0, 1.0));
    final seconds = duration.inMicroseconds / 1000000;
    final wordSeconds = (cue.end - cue.start) / _total * seconds;
    final edge = math.min(.22, .075 / wordSeconds);
    final fade =
        math.min(1.0, math.min(wordProgress, 1.0 - wordProgress) / edge);
    return NarrationFrame(
        paragraph,
        index,
        _ease(fade),
        a.$1 + (b.$1 - a.$1) * blend,
        a.$2 + (b.$2 - a.$2) * blend,
        1,
        cue.question * (.65 + .35 * wordProgress),
        blend > .5 ? b.$3 : a.$3);
  }

  static double _ease(double t) => t * t * (3 - 2 * t);

  /// Mouth opening, mouth width, and which of the five mouth shapes it is:
  /// 0 closed, 1 rounded, 2 wide, 3 narrow, 4 between shapes.
  static (double, double, int) _shape(String glyph) {
    final lower = glyph.toLowerCase();
    if (lower.contains(RegExp(r'[bmpبمڤپ]'))) return (.02, .58, 0);
    if (lower.contains(RegExp(r'[ouwوؤُ]'))) return (.58, .43, 1);
    if (lower.contains(RegExp(r'[aاأإآعَ]'))) return (.92, .67, 2);
    if (lower.contains(RegExp(r'[eiyيىئِ]'))) return (.46, .89, 3);
    if (lower.contains(RegExp(r'[fvف]'))) return (.13, .67, 3);
    return (.29, .7, 4); // Many Arabic short vowels are not written.
  }
}

class NarrationPart {
  NarrationPart(this.text, this.glyphs, this.start, this.end);
  final String text;
  final List<String> glyphs;
  final double start, end;
  double question = 0;
  bool get isWord => glyphs.isNotEmpty;
}

class NarrationFrame {
  const NarrationFrame(this.paragraph, this.part, this.highlight,
      this.mouthOpen, this.mouthWidth, this.eyeOpen, this.browLift,
      [this.viseme = 4]);
  final int paragraph;
  final int? part;
  final double highlight, mouthOpen, mouthWidth, eyeOpen, browLift;

  /// 0 closed, 1 rounded, 2 wide, 3 narrow, 4 between shapes.
  final int viseme;
}
