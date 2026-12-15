import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/audio_repository.dart';
import '../../audio/preview_tts.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../../models/narrator.dart';

Future<void> showVoicesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Palette.surface,
    isScrollControlled: true,
    builder: (_) => const _VoicesSheet(),
  );
}

class _VoicesSheet extends StatefulWidget {
  const _VoicesSheet();

  @override
  State<_VoicesSheet> createState() => _VoicesSheetState();
}

class _VoicesSheetState extends State<_VoicesSheet> {
  final AudioPlayer _preview = AudioPlayer();
  String? _playingId;
  bool _arabicEngineMissing = false;

  @override
  void dispose() {
    _preview.dispose();
    PreviewTts.instance.stop();
    super.dispose();
  }

  Future<void> _playRecorded(Narrator n) async {
    final lang = AppSettings.instance.lang;
    setState(() => _playingId = n.id);
    try {
      final file = await AudioRepository.instance.ensureLocalByName('preview-${n.id}-$lang.ogg');
      await _preview.setFilePath(file.path);
      await _preview.play();
      await _preview.stop();
    } catch (_) {
      if (mounted) {
        setState(() => _playingId = null);
        _say(S(lang).previewFailed);
      }
      return;
    }
    if (mounted) setState(() => _playingId = null);
  }

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Palette.surfaceRaised),
    );
  }

  Future<void> _playDevice(Narrator n) async {
    final lang = AppSettings.instance.lang;
    final text = ContentRepository.instance.previewFor(lang);
    final available = lang != 'ar' || await PreviewTts.instance.arabicAvailable();
    if (!available) {
      setState(() => _arabicEngineMissing = true);
      return;
    }
    setState(() {
      _playingId = n.id;
      _arabicEngineMissing = false;
    });
    await PreviewTts.instance.speak(text, lang);
    if (mounted) setState(() => _playingId = null);
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final lang = settings.lang;
    final s = S(lang);
    final narrators = ContentRepository.instance.narrators;

    return SafeArea(
      child: Padding(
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
                style: const TextStyle(color: Palette.textMuted, fontSize: 12, height: 1.5)),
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
                  settings.setVoice(n.id);
                  Navigator.of(context).pop();
                },
              ),
            if (_arabicEngineMissing)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(s.noArabicEngine,
                    style: const TextStyle(color: Palette.textSecondary, fontSize: 13)),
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
            ? (narrator.gender == 'female' ? s.t('امرأة', 'Woman') : s.t('رجل', 'Man'))
            : '${narrator.gender == 'female' ? s.t('امرأة', 'Woman') : s.t('رجل', 'Man')} · ${s.previewOnly}';
    return InkWell(
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconButton(
              onPressed: onPlay,
              icon: Icon(
                playing ? Icons.stop_circle_outlined : Icons.play_circle_outline,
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
                  Text(subtitle, style: const TextStyle(color: Palette.textMuted, fontSize: 12)),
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
