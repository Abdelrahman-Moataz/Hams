import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../app/web_routes.dart';
import '../../audio/playback_backend.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/player_service.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../player/player_screen.dart';
import '../settings/settings_screen.dart';
import '../theme_list/theme_screen.dart';
import '../voices/voices_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _lastStoryId;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<void> _loadLast() async {
    final (storyId, _) = await PlayerService.instance.lastPlayed();
    if (mounted) setState(() => _lastStoryId = storyId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final settings = AppSettings.instance;
        final s = S(settings.lang);
        final content = ContentRepository.instance;
        final lastStory =
            _lastStoryId == null ? null : content.storyById(_lastStoryId!);
        final narrator = content.narratorById(settings.voiceId);

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.appName,
                          style: Theme.of(context).textTheme.headlineSmall),
                    ),
                    IconButton(
                      onPressed: () => kIsWeb
                          ? Navigator.of(context).pushNamed('/settings')
                          : Navigator.of(context).push(
                              PageRouteBuilder(
                                transitionDuration: AppTheme.fade,
                                pageBuilder: (_, __, ___) =>
                                    const SettingsScreen(),
                                transitionsBuilder: (_, anim, __, child) =>
                                    FadeTransition(opacity: anim, child: child),
                              ),
                            ),
                      icon: const Icon(Icons.tune,
                          color: Palette.textSecondary, size: 20),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                      s.t('مجاني، من غير إعلانات ومن غير تسجيل.',
                          'Free. No ads. No signup.'),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Palette.textSecondary)),
                ),
                if (kIsWeb)
                  Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                          onPressed: () => openWebPath('stories/'),
                          child: Text(s.t('صفحات الحكايات والمشاركة',
                              'Story pages and sharing')))),
                const SizedBox(height: 24),
                if (lastStory != null) ...[
                  _ContinueRow(
                    title: lastStory.title,
                    onTap: () => kIsWeb
                        ? Navigator.of(context)
                            .pushNamed(HamsWebRoutes.storyPath(lastStory))
                        : Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => PlayerScreen(story: lastStory)),
                          ),
                  ),
                  const SizedBox(height: 28),
                ],
                for (final theme in content.themes) ...[
                  _ThemeRow(
                    name: theme.name(settings.lang),
                    count: content.storiesIn(settings.lang, theme.key).length,
                    onTap: () => kIsWeb
                        ? Navigator.of(context)
                            .pushNamed(HamsWebRoutes.themePath(theme))
                        : Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => ThemeScreen(theme: theme)),
                          ),
                  ),
                  const SizedBox(height: 2),
                ],
                const SizedBox(height: 28),
                InkWell(
                  onTap: () => showVoicesSheet(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: const BoxDecoration(
                      border: Border(
                          top: BorderSide(color: Palette.line, width: 1)),
                    ),
                    child: Row(
                      children: [
                        Text('${s.voiceLabel}: ',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: Palette.textSecondary)),
                        Text(
                          narrator?.name(settings.lang) ?? settings.voiceId,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const Spacer(),
                        const Icon(Icons.chevron_left,
                            size: 18, color: Palette.textSecondary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ContinueRow extends StatelessWidget {
  const _ContinueRow({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Palette.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.play_arrow_rounded,
                color: Palette.accent, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(S(AppSettings.instance.lang).continueListening,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeRow extends StatelessWidget {
  const _ThemeRow(
      {required this.name, required this.count, required this.onTap});
  final String name;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S(AppSettings.instance.lang);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Palette.line, width: 1)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(name, style: Theme.of(context).textTheme.titleMedium),
            ),
            Text('$count ${s.storiesCount}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Palette.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_left, size: 18, color: Palette.textSecondary),
          ],
        ),
      ),
    );
  }
}
