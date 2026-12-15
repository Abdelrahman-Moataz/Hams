import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/models/narrator.dart';
import 'package:hekayat/models/story.dart';

void main() {
  test('story parses and joins its paragraphs', () {
    final story = Story.fromJson({
      'id': 'ar-01',
      'lang': 'ar',
      'theme': 'rain',
      'title': 'مطر على السطوح',
      'minutes': 3,
      'words': 300,
      'paragraphs': ['أول فقرة', 'تاني فقرة'],
    });
    expect(story.id, 'ar-01');
    expect(story.index, 1);
    expect(story.text, 'أول فقرة\n\nتاني فقرة');
    expect(story.clipName('karim'), 'ar-karim-01');
  });

  test('a generated voice with a full set can narrate', () {
    final voice = Narrator.fromJson({
      'id': 'karim',
      'name_ar': 'كريم',
      'gender': 'male',
      'source': 'recorded',
      'kind': 'generated',
      'coverage': 'full',
    });
    expect(voice.isGenerated, isTrue);
    expect(voice.hasFullSet, isTrue);
    expect(voice.isDevice, isFalse);
  });

  test('a preview-only voice cannot narrate', () {
    final voice = Narrator.fromJson({
      'id': 'youssef',
      'name_ar': 'يوسف',
      'gender': 'male',
      'source': 'recorded',
      'kind': 'generated',
      'coverage': 'preview_only',
    });
    expect(voice.hasFullSet, isFalse);
  });

  test('the device row is never a narrator', () {
    final voice = Narrator.fromJson({
      'id': 'device',
      'name_ar': 'صوت الموبايل',
      'source': 'device_tts',
      'kind': 'device',
    });
    expect(voice.isDevice, isTrue);
    expect(voice.hasFullSet, isFalse);
  });
}
