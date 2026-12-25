import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/audio/player_service.dart';
import 'package:hekayat/data/content_repository.dart';
import 'package:hekayat/models/narrator.dart';
import 'package:hekayat/models/story.dart';

void main() {
  final data = jsonDecode(File('assets/data/index.json').readAsStringSync())
      as Map<String, dynamic>;
  final clips = (data['clips'] as List).cast<Map<String, dynamic>>();
  final names = clips.map((c) => c['path'] as String).toSet();

  test('all six exact voice IDs resolve their own story and preview keys', () {
    final voices = (data['voices'] as List)
        .map((n) => Narrator.fromJson(n as Map<String, dynamic>))
        .where((n) => !n.isDevice)
        .toList();
    expect(voices.map((n) => n.id).toSet(),
        {'karim', 'youssef', 'adam', 'salma', 'nour', 'mariam'});
    final resolved = <String>{};
    for (final voice in voices) {
      expect(voice.hasFullSet, isTrue);
      for (final lang in ['ar', 'en']) {
        final canonical = voice.previewClipName(lang);
        final preview = names.contains(canonical)
            ? canonical
            : voice.previewClipName(lang, legacy: true);
        expect(resolved.add(preview), isTrue);
        final entries = (data['languages'] as Map)[lang] as List;
        for (final entry in entries) {
          final story = Story.fromJson(entry as Map<String, dynamic>);
          expect(resolved.add('${story.clipName(voice.id)}.m4a'), isTrue);
        }
      }
    }
    expect(resolved, names);
    expect(resolved.length, 300);
  });

  test(
      'newer remote data cannot remove a voice, have duplicate keys or remove all clips',
      () {
    expect(preservesClipCoverage(names, clips), isTrue);
    expect(
        preservesClipCoverage(
            names,
            clips
                .where((x) => !(x['path'] as String).contains('-adam-'))
                .toList()),
        isFalse);
    expect(preservesClipCoverage(names, [...clips, clips.first]), isFalse);
    expect(preservesClipCoverage(names, []), isFalse);
  });

  test('a narrator change starts the new clip at the same point in the story',
      () {
    // Halfway through a 4 minute clip is 2 minutes into the new one.
    expect(clipStart(.5, 240000), const Duration(minutes: 2));
    expect(clipStart(.25, 240000), const Duration(minutes: 1));
    // The very end means the top, not a seek past the last second.
    expect(clipStart(1, 240000), const Duration(milliseconds: 239760));
    // No fraction: this clip's own saved position, and a finished clip starts over.
    expect(clipStart(null, 240000, savedMs: 42000),
        const Duration(seconds: 42));
    expect(clipStart(null, 240000, savedMs: 0), isNull);
    expect(clipStart(null, 240000, savedMs: 239000), isNull);
    expect(clipStart(.4, 240000, savedMs: 42000), const Duration(seconds: 96));
    // A clip whose length is not known yet cannot be seeked into; the caller
    // waits for the length instead of starting over.
    expect(clipStart(.5, 0), isNull);
  });

  test(
      'switch keeps relative story position rather than the old clip timestamp',
      () {
    final fraction = relativeVoicePosition(
        const Duration(minutes: 1), const Duration(minutes: 5));
    expect(fraction, .2);
    expect((fraction * const Duration(minutes: 4).inSeconds).round(), 48);
    expect(relativeVoicePosition(const Duration(seconds: 42), null), 0);
    expect(
        relativeVoicePosition(
            const Duration(minutes: 5), const Duration(minutes: 5),
            atEnd: true),
        0);
  });
}
