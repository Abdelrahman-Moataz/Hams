import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/story.dart';
import '../models/narrator.dart';

class ClipInfo {
  final String path;
  final String url;
  final int bytes;
  final String sha256;
  final int? durationMs;
  const ClipInfo({
    required this.path,
    required this.url,
    required this.bytes,
    required this.sha256,
    this.durationMs,
  });
}

/// Stories, voices and the clip index. Loads the copy bundled in the APK first,
/// then replaces it with the remote index when that one is newer, so a new
/// story or voice needs no app update.
class ContentRepository {
  ContentRepository._();
  static final ContentRepository instance = ContentRepository._();

  static const remoteIndexUrl =
      'https://raw.githubusercontent.com/Abdelrahman-Moataz/Hams/main/content/index.json';

  Map<String, List<Story>> _stories = {};
  List<StoryTheme> _themes = [];
  List<Narrator> _narrators = [];
  Map<String, String> _preview = {};
  Map<String, ClipInfo> _clips = {};
  int _version = 0;
  bool _loaded = false;
  bool _remoteApplied = false;

  bool get isLoaded => _loaded;
  bool get remoteApplied => _remoteApplied;
  List<StoryTheme> get themes => _themes;
  List<Narrator> get narrators => _narrators;
  List<Narrator> get recordedNarrators =>
      _narrators.where((n) => !n.isDevice).toList();
  List<Story> storiesFor(String lang) => _stories[lang] ?? const [];
  List<Story> storiesIn(String lang, String theme) =>
      storiesFor(lang).where((s) => s.theme == theme).toList();
  Map<String, ClipInfo> get clips => _clips;
  bool get hasClips => _clips.isNotEmpty;

  /// Makes sure the clip index is present before a play attempt.
  /// The bundled copy normally covers it; the remote one is the fallback.
  Future<void> ensureIndex() async {
    if (_clips.isNotEmpty) return;
    await refreshRemote();
  }

  ClipInfo? clipFor(String name) => _clips[name];

  String previewClipName(Narrator voice, String language) {
    final current = voice.previewClipName(language);
    return _clips.containsKey(current)
        ? current
        : voice.previewClipName(language, legacy: true);
  }

  String previewFor(String lang) => _preview[lang] ?? '';

  Narrator? narratorById(String id) {
    for (final n in _narrators) {
      if (n.id == id) return n;
    }
    return null;
  }

  Story? storyById(String id) {
    for (final list in _stories.values) {
      for (final s in list) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  Future<void> load() async {
    if (_loaded) return;
    // The bundled index is the offline floor: stories, themes, voices and the
    // clip rows, so a first launch with no network still knows what to fetch.
    try {
      final idx = await rootBundle.loadString('assets/data/index.json');
      final data = jsonDecode(idx) as Map<String, dynamic>;
      _apply(data, data, data);
      _loaded = true;
      return;
    } catch (_) {
      // Fall through to the older split assets if the index is missing.
    }
    final raw = await rootBundle.loadString('assets/data/stories.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final vraw = await rootBundle.loadString('assets/data/voices.json');
    final vdata = jsonDecode(vraw) as Map<String, dynamic>;
    final mraw = await rootBundle.loadString('assets/data/manifest.json');
    final mdata = jsonDecode(mraw) as Map<String, dynamic>;
    _apply(data, vdata, mdata);
    _loaded = true;
  }

  /// Pulls the remote index when it is newer than what is in memory.
  Future<void> refreshRemote(
      {Duration timeout = const Duration(seconds: 6)}) async {
    try {
      final cached = kIsWeb ? null : await _cachedIndexFile();
      Map<String, dynamic>? index;
      try {
        final resp = await http.get(Uri.parse(remoteIndexUrl)).timeout(timeout);
        if (resp.statusCode == 200) {
          index =
              jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        }
      } catch (_) {
        index = null;
      }
      if (index == null && cached != null && await cached.exists()) {
        index = jsonDecode(await cached.readAsString()) as Map<String, dynamic>;
      }
      if (index == null) return;
      final v = (index['version'] as num?)?.toInt() ?? 0;
      if (v <= _version ||
          !preservesClipCoverage(_clips.keys, index['clips'])) {
        return;
      }
      _apply(index, index, index);
      _remoteApplied = true;
      await cached?.writeAsString(jsonEncode(index));
    } catch (_) {
      // Offline is normal. The bundled copy stands.
    }
  }

  Future<File> _cachedIndexFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File('${docs.path}/index.json');
  }

  void _apply(Map<String, dynamic> stories, Map<String, dynamic> voices,
      Map<String, dynamic> clips) {
    final langs = stories['languages'] as Map<String, dynamic>?;
    if (langs != null) {
      _stories = langs.map((key, value) => MapEntry(
            key,
            (value as List<dynamic>)
                .map((e) => Story.fromJson(e as Map<String, dynamic>))
                .toList(),
          ));
    }
    final themes = stories['themes'] as Map<String, dynamic>?;
    if (themes != null) {
      _themes = themes.entries.map((e) {
        final v = e.value as Map<String, dynamic>;
        return StoryTheme(
          key: e.key,
          nameAr: (v['ar'] as String?) ?? e.key,
          nameEn: (v['en'] as String?) ?? e.key,
        );
      }).toList();
    }
    final preview = stories['preview'] as Map<String, dynamic>?;
    if (preview != null) {
      _preview = preview.map((k, v) => MapEntry(k, v as String));
    }
    final voicesList = voices['voices'] as List<dynamic>?;
    if (voicesList != null) {
      _narrators = voicesList
          .map((e) => Narrator.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final clipList = clips['clips'] as List<dynamic>?;
    if (clipList != null && clipList.isNotEmpty) {
      _clips = {
        for (final c in clipList)
          (c as Map<String, dynamic>)['path'] as String: ClipInfo(
            path: c['path'] as String,
            url: c['url'] as String,
            bytes: (c['bytes'] as num?)?.toInt() ?? 0,
            sha256: (c['sha256'] as String?) ?? '',
            durationMs: (c['duration_ms'] as num?)?.toInt(),
          ),
      };
    }
    final v = (stories['version'] as num?)?.toInt();
    if (v != null) _version = v;
  }
}

/// A remote update can add coverage but cannot erase known downloadable rows.
bool preservesClipCoverage(Iterable<String> current, Object? incoming) {
  if (incoming is! List || incoming.isEmpty) return false;
  final paths = <String>{};
  for (final row in incoming) {
    if (row is! Map ||
        row['path'] is! String ||
        row['url'] is! String ||
        row['bytes'] is! num ||
        row['sha256'] is! String ||
        (row['path'] as String).isEmpty ||
        (row['url'] as String).isEmpty ||
        (row['bytes'] as num) <= 0 ||
        (row['sha256'] as String).length != 64) {
      return false;
    }
    if (!paths.add(row['path'] as String)) return false;
  }
  return paths.containsAll(current);
}
