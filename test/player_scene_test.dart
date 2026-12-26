import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/app/theme.dart';
import 'package:hekayat/features/player/player_screen.dart';
import 'package:hekayat/features/player/story_scene.dart';
import 'package:hekayat/main.dart';
import 'package:hekayat/models/story.dart';

void main() {
  const story = Story(
      id: 'en-01',
      lang: 'en',
      theme: 'rain',
      title: 'The First Drops',
      minutes: 3,
      words: 23,
      paragraphs: [
        'The rain traced small lines on the window. From the quiet room, she looked down at the last warm light across the street.',
      ]);
  test('every story composes its own room, and keeps it', () {
    final ids = ['ar-01', 'ar-02', 'ar-03', 'ar-04', 'ar-05', 'en-01'];
    String key(SceneComposition c) => '${c.seed}/${c.pick(1, 6)}/${c.moon}/'
        '${c.stars}/${c.clouds}/${c.view}/${c.lampSide > 0}/'
        '${c.windowLeft}/${c.prop}';
    final keys = ids.map((id) => key(SceneComposition.of(id, 'rain'))).toSet();
    expect(keys.length, ids.length);
    expect(key(SceneComposition.of('ar-02', 'rain')),
        key(SceneComposition.of('ar-02', 'rain')));
    for (final id in ids) {
      final c = SceneComposition.of(id, 'desert');
      expect(c.moon, inInclusiveRange(0, 3));
      expect(c.stars, inInclusiveRange(16, 42));
      expect(c.clouds, inInclusiveRange(0, 2));
      expect(c.view, inInclusiveRange(0, 2));
      expect(c.windowWidth, inInclusiveRange(.3, .5));
      expect(c.prop, inInclusiveRange(0, 3));
      expect(c.night.length, 3);
    }
    // The theme still decides what kind of place it looks onto.
    expect(SceneComposition.of('ar-01', 'sea').theme, 'sea');
    expect(SceneComposition.of('ar-01', 'travel').theme, 'travel');
  });

  testWidgets('timing note follows Arabic story text even with English UI',
      (tester) async {
    AppSettings.instance.setLang('en');
    await tester.pumpWidget(const MaterialApp(
        home: PlayerScreen(
      startPlayback: false,
      story: Story(
          id: 'ar-test',
          lang: 'ar',
          theme: 'rain',
          title: 'المطر',
          minutes: 2,
          words: 4,
          paragraphs: ['المطر بينزل على الشباك.']),
    )));
    expect(find.text('توقيت تلوين الكلام تقريبي'), findsOneWidget);
    expect(find.text('Word timing is approximate'), findsNothing);
    expect(
        tester
            .widget<Text>(find.text('توقيت تلوين الكلام تقريبي'))
            .textDirection,
        TextDirection.rtl);
  });

  testWidgets(
      'phone player shows the scene, separate reading area and scene-sound switch',
      (tester) async {
    final render = Platform.environment['HAMS_RENDER_PLAYER'];
    if (render != null) {
      for (final font in [
        ('PreviewFont', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'),
        (
          'MaterialIcons',
          '/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
        ),
      ]) {
        final file = File(font.$2);
        if (file.existsSync()) {
          final loader = FontLoader(font.$1);
          loader.addFont(
              Future.value(ByteData.sublistView(file.readAsBytesSync())));
          await loader.load();
        }
      }
    }
    final key = GlobalKey();
    BuildContext? preloadingContext;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppSettings.instance.setLang('en');
    final theme = AppTheme.build();
    for (final width in [320.0, 390.0]) {
      tester.view.physicalSize = Size(width, width < 390 ? 568 : 744);
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: render != null
                ? theme.copyWith(
                    textTheme: theme.textTheme.apply(fontFamily: 'PreviewFont'))
                : theme,
            home: Builder(builder: (context) {
              preloadingContext = context;
              return const PlayerScreen(story: story, startPlayback: false);
            }),
          )));
      await tester.pump(const Duration(milliseconds: 55));
      // The narrator is a painted image now: decode it before the capture, or
      // the frame is photographed before the picture arrives.
      if (render != null) {
        await tester.runAsync(() async {
          for (final asset in [
            'assets/storyteller/narrator-man.webp',
            'assets/storyteller/narrator-woman.webp',
          ]) {
            await precacheImage(AssetImage(asset), preloadingContext!);
          }
        });
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(StoryScene), findsOneWidget);
      expect(find.byTooltip('Scene sounds'), findsOneWidget);
      expect(find.textContaining('last warm light', findRichText: true),
          findsOneWidget);
      expect(tester.takeException(), isNull);
      if (render != null && width == 390) {
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 1.25);
          final bytes =
              (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File(render).writeAsBytes(bytes.buffer.asUint8List());
        });
      }
    }
  });
}
