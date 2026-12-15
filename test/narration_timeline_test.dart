import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/features/player/narration_timeline.dart';

void main() {
  test(
      'Arabic text, marks and spaces round-trip without changing reading order',
      () {
    const original = 'هَلْ سَمِعْت، يا بابا؟  No, I didn’t!';
    final timeline = NarrationTimeline([original]);
    final parts = timeline.paragraphs.single;
    expect(parts.map((p) => p.text).join(), original);
    expect(parts.first.glyphs, ['هَ', 'لْ']);
    expect(parts.singleWhere((p) => p.text == 'بابا').question, 1);
    expect(parts.singleWhere((p) => p.text == 'didn’t').isWord, isTrue);
  });

  test('words are weighted by length and both comma and stop get a rest', () {
    final timeline = NarrationTimeline(['a, moon.', 'بَاب']);
    const duration = Duration(milliseconds: 16250); // 1 + 2.75 + 4 + 5.5 + 3
    NarrationFrame frame(int ms) =>
        timeline.at(Duration(milliseconds: ms), duration)!;
    expect(frame(0).highlight, 0);
    expect(frame(100).highlight, 1);
    expect(frame(1100).part, isNull);
    expect(frame(1100).eyeOpen, 0);
    expect(frame(4100).part, 3);
    expect(frame(8000).part, isNull);
    expect(frame(13750).paragraph, 1);
    expect(frame(13750).mouthOpen, lessThan(.1)); // closed b
    expect(frame(14500).mouthOpen, greaterThan(.8)); // open alif
    expect(frame(16250).part, isNull);
    expect(frame(17000).eyeOpen, 0);
  });

  test('missing duration, empty text, seeking back, and question cues', () {
    final timeline = NarrationTimeline(['Why now?!', '', 'Rest.']);
    expect(timeline.at(Duration.zero, Duration.zero), isNull);
    expect(
        NarrationTimeline(['', ' '])
            .at(Duration.zero, const Duration(seconds: 1)),
        isNull);
    const duration = Duration(seconds: 21);
    final question = timeline.at(const Duration(seconds: 5), duration)!;
    expect(question.browLift, greaterThan(.5));
    final rest = timeline.at(const Duration(seconds: 14), duration)!;
    expect(rest.paragraph, 2);
    expect(rest.browLift, 0);
    expect(timeline.at(const Duration(seconds: 1), duration)!.paragraph, 0);
    expect(
        timeline.fallbackParagraph(const Duration(seconds: 21), duration), 0);
  });
}
