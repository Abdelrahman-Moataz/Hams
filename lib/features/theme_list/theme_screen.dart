import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../app/web_routes.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/audio_repository.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../../models/story.dart';
import '../player/player_screen.dart';
import '../reader/reader_screen.dart';

class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key, required this.theme});
  final StoryTheme theme;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final lang = AppSettings.instance.lang;
        final s = S(lang);
        final stories = ContentRepository.instance.storiesIn(lang, theme.key);
        return Scaffold(
          appBar: AppBar(title: Text(theme.name(lang))),
          body: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            itemCount: stories.length,
            separatorBuilder: (_, __) =>
                const Divider(color: Palette.line, height: 1, thickness: 1),
            itemBuilder: (context, i) {
              final story = stories[i];
              return _StoryRow(story: story, s: s);
            },
          ),
        );
      },
    );
  }
}

class _StoryRow extends StatefulWidget {
  const _StoryRow({required this.story, required this.s});
  final Story story;
  final S s;

  @override
  State<_StoryRow> createState() => _StoryRowState();
}

class _StoryRowState extends State<_StoryRow> {
  bool _downloaded = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final f = await AudioRepository.instance
          .existing(widget.story, AppSettings.instance.voiceId);
      if (mounted) setState(() => _downloaded = f != null);
    } catch (e) {
      // The download mark is a nicety; a storage read that fails must not take
      // the story list down with it.
      debugPrint('Hams could not read the download mark: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    return InkWell(
      onTap: () => kIsWeb
          ? Navigator.of(context).pushNamed(HamsWebRoutes.storyPath(story))
          : Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => PlayerScreen(story: story)),
            ),
      onLongPress: () => kIsWeb
          ? Navigator.of(context).pushNamed(HamsWebRoutes.readerPath(story))
          : Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ReaderScreen(story: story)),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Expanded(
              child: Text(story.title,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            const SizedBox(width: 12),
            if (_downloaded)
              const Icon(Icons.download_done,
                  size: 14, color: Palette.textMuted)
            else
              Text('${story.minutes} ${widget.s.minutes}',
                  style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
