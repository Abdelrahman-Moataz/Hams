import 'package:flutter/material.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/player_service.dart';
import '../../data/content_repository.dart';
import '../../main.dart';
import '../../models/story.dart';
import '../reader/reader_screen.dart';
import '../voices/voices_sheet.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.story});
  final Story story;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _service = PlayerService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
        final duration = _service.duration.inMilliseconds == 0
            ? Duration(minutes: widget.story.minutes)
            : _service.duration;
        final position = _service.position > duration ? duration : _service.position;

        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.15),
                radius: 1.1,
                colors: [Color(0xFF1C1917), Color(0xFF0E0C0B)],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.expand_more, color: Palette.textSecondary),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => ReaderScreen(story: widget.story)),
                          ),
                          icon: const Icon(Icons.subject, color: Palette.textSecondary, size: 20),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      widget.story.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.t(
                        _themeName(widget.story.theme, true),
                        _themeName(widget.story.theme, false),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      voice,
                      style: const TextStyle(color: Palette.textMuted, fontSize: 12, letterSpacing: 0.8),
                    ),
                    const Spacer(),
                    if (_service.downloading)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: LinearProgressIndicator(
                          value: _service.downloadProgress,
                          minHeight: 2,
                          backgroundColor: Palette.line,
                          valueColor: const AlwaysStoppedAnimation(Palette.accent),
                        ),
                      ),
                    if (_service.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          (_service.error ?? '').contains('no clip')
                              ? s.voiceNotReady
                              : s.downloadFailed,
                          style: const TextStyle(color: Palette.textSecondary, fontSize: 13),
                        ),
                      ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: Palette.accent,
                        inactiveTrackColor: Palette.accentDim,
                        thumbColor: Palette.accent,
                      ),
                      child: Slider(
                        value: position.inMilliseconds
                            .clamp(0, duration.inMilliseconds)
                            .toDouble(),
                        max: duration.inMilliseconds.toDouble().clamp(1, double.infinity),
                        onChanged: (v) => _service.seekTo(Duration(milliseconds: v.round())),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_fmt(position), style: Theme.of(context).textTheme.bodySmall),
                        Text(_fmt(duration - position),
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RoundButton(
                          icon: Icons.bedtime_outlined,
                          label: _service.sleep.isActive ? _service.sleep.label(lang == 'ar') : s.sleepTimer,
                          onTap: () => _pickSleepTimer(context, s),
                        ),
                        GestureDetector(
                          onTap: _service.toggle,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Palette.accent, width: 1.2),
                            ),
                            child: Icon(
                              _service.isPlaying ? Icons.pause : Icons.play_arrow_rounded,
                              color: Palette.accent,
                              size: 34,
                            ),
                          ),
                        ),
                        _RoundButton(
                          icon: Icons.graphic_eq,
                          label: s.voiceLabel,
                          onTap: () => showVoicesSheet(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _themeName(String key, bool ar) {
    for (final t in ContentRepository.instance.themes) {
      if (t.key == key) return ar ? t.nameAr : t.nameEn;
    }
    return key;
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
              title: Text(s.off, style: const TextStyle(color: Palette.textPrimary)),
              onTap: () {
                _service.cancelSleepTimer();
                Navigator.pop(context);
              },
            ),
            for (final minutes in [15, 30, 45, 60])
              ListTile(
                title: Text('$minutes', style: const TextStyle(color: Palette.textPrimary)),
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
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
              style: const TextStyle(color: Palette.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
