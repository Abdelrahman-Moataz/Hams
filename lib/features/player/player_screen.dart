import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../app/web_routes.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/audio_repository.dart';
import '../../audio/player_service.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../../models/story.dart';
import '../reader/reader_screen.dart';
import '../voices/voices_sheet.dart';
import 'narration_timeline.dart';
import 'painted_narrator.dart';
import 'story_scene.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen(
      {super.key,
      required this.story,
      this.startPlayback = true,
      this.initialVoice});
  final Story story;
  final bool startPlayback;
  final String? initialVoice;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _service = PlayerService.instance;
  bool _showText = true;
  bool _started = false;
  late final _timeline = NarrationTimeline(widget.story.paragraphs);

  @override
  void initState() {
    super.initState();
    if (!widget.startPlayback) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      if (kIsWeb && widget.initialVoice != null) {
        AppSettings.instance.setVoice(widget.initialVoice!);
      }
      // Nothing above this line touches the player, and the call itself is
      // written to report a failure on the screen instead of throwing.
      _service.playStory(widget.story, AppSettings.instance.voiceId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_service, AppSettings.instance]),
      builder: (context, _) {
        final lang = AppSettings.instance.lang;
        final s = S(lang);
        final voice = AppSettings.instance.voiceId;
        final current = _service.story?.id == widget.story.id &&
            !_service.loading &&
            _service.error == null;
        final actualDuration = current ? _service.duration : Duration.zero;
        final duration = actualDuration > Duration.zero
            ? actualDuration
            : Duration(minutes: widget.story.minutes);
        final rawPosition = current ? _service.position : Duration.zero;
        final position = rawPosition > duration ? duration : rawPosition;
        final frame = _timeline.at(position, actualDuration);
        final index =
            frame?.paragraph ?? _timeline.fallbackParagraph(position, duration);
        final parts = _timeline.paragraphs.isEmpty
            ? const <NarrationPart>[]
            : _timeline.paragraphs[index];

        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.35),
                radius: 1.2,
                colors: [Color(0xFF1C1917), Color(0xFF0E0C0B)],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.expand_more,
                              color: Palette.textSecondary),
                        ),
                        const Spacer(),
                        Tooltip(
                          message: s.t('أصوات المشهد', 'Scene sounds'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const ExcludeSemantics(
                                  child: Icon(Icons.waves_rounded,
                                      size: 17, color: Palette.textSecondary)),
                              if (MediaQuery.sizeOf(context).width >= 390)
                                ExcludeSemantics(
                                    child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                      start: 4),
                                  child: Text(s.t('صوت المشهد', 'Ambience'),
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Palette.textSecondary)),
                                )),
                              Semantics(
                                label: s.t('أصوات المشهد', 'Scene sounds'),
                                child: Switch(
                                  value: _service.ambience.enabled,
                                  onChanged: _service.ambience.setEnabled,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                              width: 40, height: 40),
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _showText = !_showText),
                          icon: Icon(
                            _showText ? Icons.notes : Icons.notes_outlined,
                            color: _showText
                                ? Palette.accent
                                : Palette.textSecondary,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                              width: 40, height: 40),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => kIsWeb
                              ? Navigator.of(context).pushNamed(
                                  HamsWebRoutes.readerPath(widget.story))
                              : Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          ReaderScreen(story: widget.story)),
                                ),
                          icon: const Icon(Icons.menu_book_outlined,
                              color: Palette.textSecondary, size: 20),
                        ),
                        IconButton(
                          tooltip: s.t('شارك الحكاية', 'Share this story'),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                              width: 40, height: 40),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.share_outlined,
                              size: 19, color: Palette.textSecondary),
                          onPressed: () => _shareStory(s),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    StoryScene(
                      theme: widget.story.theme,
                      story: widget.story.id,
                      child: PaintedNarrator(
                        clipId: widget.story.clipName(voice),
                        // A woman telling gets a woman on the screen, a man a
                        // man.
                        feminine: ContentRepository.instance
                                .narratorById(voice)
                                ?.gender ==
                            'female',
                        timeline: _timeline,
                        duration: duration,
                        position: position,
                        playing: current && _service.isPlaying,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.story.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.t(
                        _themeName(widget.story.theme, true),
                        _themeName(widget.story.theme, false),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    if (_service.ambience.enabled &&
                        _service.ambience.unavailable)
                      Text(
                          s.t('صوت المشهد مش متاح دلوقتي',
                              'Scene sound is unavailable'),
                          style: const TextStyle(
                              color: Palette.textSecondary, fontSize: 11)),
                    if (_showText)
                      Text(
                        widget.story.lang == 'ar'
                            ? 'توقيت تلوين الكلام تقريبي'
                            : 'Word timing is approximate',
                        textDirection: widget.story.lang == 'ar'
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: const TextStyle(
                            color: Palette.textSecondary, fontSize: 11),
                      ),
                    Expanded(
                      child: _showText
                          ? AnimatedSwitcher(
                              duration: const Duration(milliseconds: 420),
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  ...previous,
                                  if (current != null) current
                                ],
                              ),
                              child: SingleChildScrollView(
                                key: ValueKey(index),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 6),
                                child: NarrationText(
                                  parts: parts,
                                  frame: frame,
                                  arabic: widget.story.lang == 'ar',
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (_service.downloading)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LinearProgressIndicator(
                          value: _service.downloadProgress,
                          minHeight: 2,
                          backgroundColor: Palette.line,
                          valueColor:
                              const AlwaysStoppedAnimation(Palette.accent),
                        ),
                      ),
                    if (_service.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          children: [
                            Text(
                              _failureText(s),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Palette.textSecondary,
                                  fontSize: 13,
                                  height: 1.6),
                            ),
                            TextButton(
                              onPressed: () => _service.playStory(
                                  widget.story, AppSettings.instance.voiceId),
                              child: Text(s.retryDownload,
                                  style: const TextStyle(
                                      color: Palette.accent, fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 4),
                        overlayShape:
                            const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: Palette.accent,
                        inactiveTrackColor: Palette.accentDim,
                        thumbColor: Palette.accent,
                      ),
                      child: Slider(
                        value: position.inMilliseconds
                            .clamp(0, duration.inMilliseconds)
                            .toDouble(),
                        max: duration.inMilliseconds
                            .toDouble()
                            .clamp(1, double.infinity),
                        onChanged: (v) =>
                            _service.seekTo(Duration(milliseconds: v.round())),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(position),
                            style: Theme.of(context).textTheme.bodySmall),
                        Text(_fmt(duration - position),
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RoundButton(
                          icon: Icons.bedtime_outlined,
                          label: _service.sleep.isActive
                              ? _service.sleep.label(lang == 'ar')
                              : s.sleepTimer,
                          onTap: () => _pickSleepTimer(context, s),
                        ),
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: Palette.accent, width: 1.2),
                          ),
                          child: IconButton(
                            tooltip: _service.isPlaying ? s.pause : s.play,
                            onPressed: _service.toggle,
                            icon: Icon(
                                _service.isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow_rounded,
                                color: Palette.accent,
                                size: 32),
                          ),
                        ),
                        _RoundButton(
                          icon: Icons.graphic_eq,
                          label: voice,
                          onTap: () => showVoicesSheet(context,
                              currentStory: widget.story),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareStory(S s) async {
    final path = 'stories/${widget.story.id}/';
    final base = kIsWeb
        ? Uri.base.resolve(path)
        : Uri.parse('https://abdelrahman-moataz.github.io/Hams/$path');
    final url = base.replace(queryParameters: {
      'voice': AppSettings.instance.voiceId,
    }).toString();

    if (!kIsWeb) {
      try {
        final box = context.findRenderObject() as RenderBox?;
        final result = await SharePlus.instance.share(ShareParams(
          text: url,
          subject: widget.story.title,
          sharePositionOrigin:
              box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ));
        if (result.status != ShareResultStatus.unavailable) return;
      } catch (_) {
        // fall through to the copy path below
      }
    }

    try {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('اللينك اتنسخ', 'Link copied'))));
    } catch (_) {
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
                title: Text(s.t('لينك الحكاية', 'Story link')),
                content: SelectableText(url, textDirection: TextDirection.ltr),
              ));
    }
  }

  String _themeName(String key, bool ar) {
    for (final t in ContentRepository.instance.themes) {
      if (t.key == key) return ar ? t.nameAr : t.nameEn;
    }
    return key;
  }

  String _failureText(S s) {
    switch (_service.failure) {
      case AudioFailure.noClip:
        return ContentRepository.instance.hasClips
            ? s.voiceNotReady
            : s.noIndex;
      case AudioFailure.unsupported:
        return s.t(
            'المتصفح ده مش بيدعم الصوت. على آيفون محتاج iOS 18.4 أو أحدث.',
            'This browser cannot play these clips. On iPhone, use iOS 18.4 or later.');
      case AudioFailure.playback:
        return s.playbackFailed;
      case AudioFailure.http:
        return s.httpFailed;
      case AudioFailure.checksum:
        return s.checksumFailed;
      case AudioFailure.network:
        return s.networkFailed;
      case null:
        return s.downloadFailed;
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }

  void _pickSleepTimer(BuildContext context, S s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(s.off,
                  style: const TextStyle(color: Palette.textPrimary)),
              onTap: () {
                _service.cancelSleepTimer();
                Navigator.pop(context);
              },
            ),
            for (final minutes in [15, 30, 45, 60])
              ListTile(
                title: Text('$minutes',
                    style: const TextStyle(color: Palette.textPrimary)),
                onTap: () {
                  _service.startSleepTimer(Duration(minutes: minutes));
                  Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// A single rich paragraph keeps line wrapping and bidi order stable as colors change.
class NarrationText extends StatelessWidget {
  const NarrationText(
      {super.key,
      required this.parts,
      required this.frame,
      required this.arabic});

  final List<NarrationPart> parts;
  final NarrationFrame? frame;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final sample = frame;
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i].text,
            style: sample == null || i != sample.part
                ? null
                : TextStyle(
                    color: Color.lerp(Palette.textSecondary, Palette.accent,
                        sample.highlight),
                  ),
          ),
      ]),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.start,
      style: TextStyle(
          color: Palette.textSecondary,
          fontSize: 16.5,
          height: arabic ? 1.95 : 1.8),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Icon(icon, color: Palette.textSecondary, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Palette.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
