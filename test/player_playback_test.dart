import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/app/strings.dart';
import 'package:hekayat/audio/audio_repository.dart';
import 'package:hekayat/audio/player_service.dart';
import 'package:hekayat/features/player/narration_timeline.dart';
import 'package:hekayat/features/player/player_screen.dart';
import 'package:hekayat/main.dart';
import 'package:hekayat/models/story.dart';

/// What opening a story does when the phone will not give it a player.
///
/// The reported crash is on the way into playback: the story list renders, a
/// story is tapped, and the app is gone. These tests hold the two promises the
/// fix makes - the player screen stays up, and the screen says what went wrong
/// instead of the app ending.
const _story = Story(
  id: 'ar-99',
  lang: 'ar',
  theme: 'rain',
  title: 'حكاية الاختبار',
  minutes: 2,
  words: 6,
  paragraphs: ['قعدت تحت الشجرة.'],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppSettings.instance.setLang('ar');
  });

  // First, before any widget test drives the shared player service: a story
  // with no audio behind it is reported, not thrown.
  test('a missing clip is reported as a message, not thrown', () async {
    final service = PlayerService.instance;
    await service.playStory(_story, 'karim');

    expect(service.loading, isFalse, reason: 'playStory must finish');
    expect(service.error, isNotNull, reason: 'failure was ${service.failure}');
    expect(service.failure, AudioFailure.noClip);
    expect(service.downloading, isFalse);
    // A story that did not open must not be left on the screen as if it had.
    expect(service.story, isNull);
    expect(service.duration, Duration.zero);
  });

  testWidgets('opening a story keeps the player screen up when the audio '
      'will not start', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: PlayerScreen(story: _story),
    ));

    // The screen is painted before the player is touched at all.
    expect(find.text(_story.title), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    // Let the play attempt run for a while. The loader and the narration run
    // on their own clocks, so this is a few frames, not a settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Whatever the audio path did, the screen is still there and usable.
    expect(find.text(_story.title), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a story whose audio is missing shows the message and the '
      'retry, not a dead screen', (tester) async {
    // The state the service lands in when a clip is not there: the same fields
    // playStory sets before it notifies the screen.
    final service = PlayerService.instance;
    service.error = 'no clip for ar-karim-99.m4a';
    service.failure = AudioFailure.noClip;

    await tester.pumpWidget(const MaterialApp(
      home: PlayerScreen(story: _story, startPlayback: false),
    ));
    await tester.pump();

    const s = S('ar');
    expect(find.text(s.noIndex), findsOneWidget);
    expect(find.text(s.retryDownload), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the highlight survives a clip of unknown length', () {
    final timeline = NarrationTimeline(_story.paragraphs);
    expect(timeline.at(Duration.zero, Duration.zero), isNull);
    expect(timeline.at(const Duration(seconds: 1), Duration.zero), isNull);
    // The very end of the story is a frame, not an out-of-range cue.
    const length = Duration(seconds: 90);
    expect(timeline.at(length, length), isNotNull);
    expect(timeline.at(const Duration(hours: 2), length), isNotNull);
  });
}
