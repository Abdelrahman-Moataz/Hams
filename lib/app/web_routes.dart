import 'package:flutter/material.dart';

import '../data/content_repository.dart';
import '../features/home/home_screen.dart';
import '../features/player/player_screen.dart';
import '../features/reader/reader_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/theme_list/theme_screen.dart';
import '../models/story.dart';

/// Flutter's default web URL strategy keeps these routes after `#`, so a
/// shared story URL always requests the same static index document from Pages.
class HamsWebRoutes {
  static String storyPath(Story story) => '/story/${story.id}';
  static String readerPath(Story story) => '/read/${story.id}';
  static String themePath(StoryTheme theme) => '/theme/${theme.key}';

  static Widget? _view(String path) {
    final uri = Uri.tryParse(path);
    final parts = uri?.pathSegments ?? const <String>[];
    final content = ContentRepository.instance;
    if (parts.isEmpty) return const HomeScreen();
    if (parts.length == 1 && parts.first == 'settings')
      return const SettingsScreen();
    if (parts.length != 2) return null;
    final (section, value) = (parts[0], parts[1]);
    if (section == 'theme') {
      for (final t in content.themes) {
        if (t.key == value) return ThemeScreen(theme: t);
      }
    }
    if (section == 'story' || section == 'read') {
      final story = content.storyById(value);
      if (story == null) return null;
      final voice = content.narratorById(uri?.queryParameters['voice'] ?? '');
      final voiceId = voice != null && !voice.isDevice && voice.hasFullSet
          ? voice.id
          : null;
      return section == 'story'
          ? PlayerScreen(story: story, initialVoice: voiceId)
          : ReaderScreen(story: story);
    }
    return null;
  }

  static Route<dynamic> generate(RouteSettings settings) =>
      MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _view(settings.name ?? '/') ?? const HomeScreen(),
      );

  static List<Route<dynamic>> initial(String requested) => [
        generate(const RouteSettings(name: '/')),
        if (requested != '/' && _view(requested) != null)
          generate(RouteSettings(name: requested)),
      ];
}
