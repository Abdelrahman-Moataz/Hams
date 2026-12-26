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
  test('five known themes map to distinct bundled pictures', () {
    expect(
        sceneAssets.keys.toSet(), {'rain', 'sea', 'desert', 'home', 'travel', 'kids'});
    expect(sceneAssets.values.toSet().length, 6);
    for (final path in sceneAssets.values) {
      expect(File(path).lengthSync(), inExclusiveRange(0, 100000));
    }
  });

  test('each story frames the painting differently, and always the same', () {
    final stories = ['ar-01', 'ar-02', 'ar-03', 'ar-04'];
    final frames = stories.map(SceneVariation.of).toList();
    String key(SceneVariation v) =>
        '${v.alignment.x.toStringAsFixed(3)}/'
        '${v.alignment.y.toStringAsFixed(3)}/'
        '${v.zoom.toStringAsFixed(3)}/'
        '${v.glow.dx.toStringAsFixed(3)}';
    expect(frames.map(key).toSet().length, stories.length);
    // Reopening a story shows the same frame it had before.
    expect(key(SceneVariation.of('ar-02')), key(frames[1]));
    // Two languages of the same story still differ, and no frame is a
    // different painting: the theme still supplies the picture.
    expect(key(SceneVariation.of('en-01')), isNot(key(frames.first)));
    for (final v in frames) {
      expect(v.zoom, inInclusiveRange(1.05, 1.25));
      expect(v.alignment.x.abs(), lessThanOrEqualTo(1));
      expect(v.alignment.y.abs(), lessThanOrEqualTo(1));
      expect(v.stars, inInclusiveRange(3, 9));
    }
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
      await tester.runAsync(() =>
          precacheImage(AssetImage(sceneAssets['rain']!), preloadingContext!));
      await tester.pump(const Duration(milliseconds: 55));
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
