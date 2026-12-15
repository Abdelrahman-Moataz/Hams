import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/audio_repository.dart';
import '../../audio/preview_tts.dart';
import '../../audio/player_service.dart';
import '../../audio/playback_backend.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../../models/narrator.dart';
import '../../models/story.dart';

Future<void> showVoicesSheet(BuildContext context,
    {Story? currentStory}) async {
  final service = PlayerService.instance;
  if (currentStory != null && service.loading) return;
  final settings = AppSettings.instance;
  AudioPlayer? openedPreview;
  AudioPlayer openPreview() => openedPreview ??= createVoicePlayer();
  Story? interrupted;
  Future<void> quietStory() async {
    if (service.isPlaying) {
      interrupted = service.story;
      await service.pauseForPreview();
    }
  }

  String? picked;
  try {
    picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Palette.surface,
      isScrollControlled: true,
      builder: (_) =>
          _VoicesSheet(openPreview: openPreview, quietStory: quietStory),
    );
    if (picked != null) settings.setVoice(picked);
  } finally {
    final preview = openedPreview;
    if (preview != null) {
      try {
        if (preview.playing) {
          await preview.stop().timeout(const Duration(milliseconds: 750));
        }
      } catch (_) {
        // Disposing the sample still frees its player if stop was interrupted.
      }
      unawaited(preview.dispose().catchError((Object error) {
        debugPrint('Could not dispose Hams sample player: $error');
      }));
    }
    await PreviewTts.instance.stop();
  }
  final shouldResume =
      interrupted != null && service.story?.id == interrupted!.id;
  if (picked != null &&
      currentStory != null &&
      (service.voiceId != picked ||
          service.story?.id != currentStory.id ||
          service.error != null)) {
    await service.switchVoice(currentStory, picked,
        autoplay: shouldResume ? true : null);
  } else if (shouldResume && !kIsWeb) {
    await service.resume();
  }
}

class _VoicesSheet extends StatefulWidget {
  const _VoicesSheet({required this.openPreview, required this.quietStory});
  final AudioPlayer Function() openPreview;
  final Future<void> Function() quietStory;

  @override
  State<_VoicesSheet> createState() => _VoicesSheetState();
}

class _VoicesSheetState extends State<_VoicesSheet> {
  String? _playingId;
  bool _arabicEngineMissing = false;
  int _previewRequest = 0;

  Future<void> _playRecorded(Narrator n) async {
    final lang = AppSettings.instance.lang;
    if (kIsWeb) {
      await _playBrowserSample(n, lang);
      return;
    }
    final request = ++_previewRequest;
    final stop = _playingId == n.id;
    setState(() => _playingId = stop ? null : n.id);
    try {
      final preview = widget.openPreview();
      await preview.stop();
      await PreviewTts.instance.stop();
      if (stop || !mounted || request != _previewRequest) return;
      final file = await AudioRepository.instance.ensureLocalByName(
          ContentRepository.instance.previewClipName(n, lang));
      if (!mounted || request != _previewRequest) return;
      await widget.quietStory();
      if (!mounted || request != _previewRequest) return;
      await preview.setFilePath(file.path);
      if (!mounted || request != _previewRequest) return;
      await preview.play();
    } catch (_) {
      if (mounted && request == _previewRequest) _say(S(lang).previewFailed);
    } finally {
      if (mounted && request == _previewRequest) {
        setState(() => _playingId = null);
      }
    }
  }

  Future<void> _playBrowserSample(Narrator voice, String lang) async {
    final request = ++_previewRequest;
    final preview = widget.openPreview();
    if (_playingId == voice.id) {
      unawaited(preview.pause());
      setState(() => _playingId = null);
      return;
    }
    final content = ContentRepository.instance;
    final clip = content.clipFor(content.previewClipName(voice, lang));
    if (clip == null || !browserSupportsClips) {
      _say(S(lang).previewFailed);
      return;
    }
    unawaited(widget.quietStory());
    setState(() => _playingId = voice.id);
    // No awaits before the call to the browser's play() on this tap.
    unawaited(preview.setAudioSource(AudioSource.uri(Uri.parse(clip.url)),
        preload: false));
    try {
      await preview.play();
    } catch (_) {
      if (mounted && request == _previewRequest) _say(S(lang).previewFailed);
    } finally {
      if (mounted && request == _previewRequest)
        setState(() => _playingId = null);
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Palette.surfaceRaised),
    );
  }

  Future<void> _playDevice(Narrator n) async {
    final lang = AppSettings.instance.lang;
    final text = ContentRepository.instance.previewFor(lang);
    final request = ++_previewRequest;
    final stop = _playingId == n.id;
    setState(() => _playingId = stop ? null : n.id);
    try {
      await widget.openPreview().stop();
      await PreviewTts.instance.stop();
      if (stop || !mounted || request != _previewRequest) return;
      final available =
          lang != 'ar' || await PreviewTts.instance.arabicAvailable();
      if (!mounted || request != _previewRequest) return;
      setState(() => _arabicEngineMissing = !available);
      if (!available) return;
      await widget.quietStory();
      if (!mounted || request != _previewRequest) return;
      await PreviewTts.instance.speak(text, lang);
    } catch (_) {
      if (mounted && request == _previewRequest) _say(S(lang).previewFailed);
    } finally {
      if (mounted && request == _previewRequest) {
        setState(() => _playingId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final lang = settings.lang;
    final s = S(lang);
    final narrators = kIsWeb
        ? ContentRepository.instance.recordedNarrators
        : ContentRepository.instance.narrators;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 3,
                decoration: BoxDecoration(
                  color: Palette.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(s.voiceLabel, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 6),
            Text(s.voicesAreGenerated,
                style: const TextStyle(
                    color: Palette.textMuted, fontSize: 12, height: 1.5)),
            const SizedBox(height: 8),
            Text(
                s.t('دوس على اسم الصوت عشان تختاره، أو على علامة التشغيل عشان تسمع عيّنة.',
                    'Tap a voice name to choose it, or tap play to hear a sample.'),
                style: const TextStyle(
                    color: Palette.textSecondary, fontSize: 12, height: 1.4)),
            const SizedBox(height: 10),
            for (final n in narrators)
              _VoiceRow(
                narrator: n,
                lang: lang,
                selected: !n.isDevice && settings.voiceId == n.id,
                playing: _playingId == n.id,
                onPlay: () => n.isDevice ? _playDevice(n) : _playRecorded(n),
                onSelect: () {
                  if (n.isDevice) {
                    _say(s.deviceOnlyComparison);
                    return;
                  }
                  if (!n.hasFullSet) {
                    _say(s.previewOnlyWhy);
                    return;
                  }
                  _previewRequest++;
                  Navigator.of(context).pop(n.id);
                },
              ),
            if (_arabicEngineMissing)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(s.noArabicEngine,
                    style: const TextStyle(
                        color: Palette.textSecondary, fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }
}

class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.narrator,
    required this.lang,
    required this.selected,
    required this.playing,
    required this.onPlay,
    required this.onSelect,
  });

  final Narrator narrator;
  final String lang;
  final bool selected;
  final bool playing;
  final VoidCallback onPlay;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final s = S(lang);
    final subtitle = narrator.isDevice
        ? (narrator.label(lang) ?? '')
        : narrator.hasFullSet
            ? (narrator.gender == 'female'
                ? s.t('امرأة', 'Woman')
                : s.t('رجل', 'Man'))
            : '${narrator.gender == 'female' ? s.t('امرأة', 'Woman') : s.t('رجل', 'Man')} · ${s.previewOnly}';
    return InkWell(
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconButton(
              onPressed: onPlay,
              tooltip: playing ? s.pause : s.playPreview,
              icon: Icon(
                playing
                    ? Icons.stop_circle_outlined
                    : Icons.play_circle_outline,
                color: Palette.textSecondary,
                size: 24,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    narrator.name(lang),
                    style: TextStyle(
                      color: selected ? Palette.accent : Palette.textPrimary,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: Palette.textMuted, fontSize: 12)),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.circle, size: 7, color: Palette.accent),
          ],
        ),
      ),
    );
  }
}
