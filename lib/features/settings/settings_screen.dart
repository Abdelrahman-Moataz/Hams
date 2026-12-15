import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../audio/audio_repository.dart';
import '../../data/content_repository.dart';
import '../../main.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _count = 0;
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final count = await AudioRepository.instance.downloadedCount();
    final bytes = await AudioRepository.instance.downloadedBytes();
    if (mounted) {
      setState(() {
        _count = count;
        _bytes = bytes;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final settings = AppSettings.instance;
        final s = S(settings.lang);
        final narrators = ContentRepository.instance.recordedNarrators
            .where((n) => n.hasFullSet)
            .toList();
        return Scaffold(
          appBar: AppBar(title: Text(s.settings)),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            children: [
              _SectionTitle(s.language),
              Row(
                children: [
                  _Choice(
                    label: 'العربية',
                    selected: settings.lang == 'ar',
                    onTap: () => settings.setLang('ar'),
                  ),
                  const SizedBox(width: 10),
                  _Choice(
                    label: 'English',
                    selected: settings.lang == 'en',
                    onTap: () => settings.setLang('en'),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              _SectionTitle(s.defaultVoice),
              for (final n in narrators)
                RadioListTile<String>(
                  value: n.id,
                  groupValue: settings.voiceId,
                  onChanged: (v) {
                    if (v != null) settings.setVoice(v);
                  },
                  title: Text(n.name(settings.lang),
                      style: const TextStyle(
                          color: Palette.textPrimary, fontSize: 16)),
                  activeColor: Palette.accent,
                  contentPadding: EdgeInsets.zero,
                ),
              if (!kIsWeb) ...[
                const SizedBox(height: 20),
                _SectionTitle(s.downloadSize),
                Text(
                  '$_count · ${(_bytes / 1048576).toStringAsFixed(1)} MB',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () async {
                    await AudioRepository.instance.clear();
                    await _refresh();
                  },
                  child: Text(s.clearDownloads,
                      style: const TextStyle(color: Palette.accent)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? Palette.accent : Palette.line),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: selected ? Palette.accent : Palette.textSecondary,
              fontSize: 14),
        ),
      ),
    );
  }
}
