class Narrator {
  final String id;
  final String nameAr;
  final String nameEn;
  final String gender;
  final String source;
  final String kind;
  final String coverage;
  final bool previewOnly;
  final String? labelAr;
  final String? labelEn;

  const Narrator({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.gender,
    required this.source,
    this.kind = 'generated',
    this.coverage = 'full',
    this.previewOnly = false,
    this.labelAr,
    this.labelEn,
  });

  bool get isDevice => source == 'device_tts';
  bool get isGenerated => kind == 'generated';
  bool get hasFullSet => !isDevice && coverage == 'full';
  String name(String lang) => lang == 'ar' ? nameAr : nameEn;
  String? label(String lang) => lang == 'ar' ? labelAr : labelEn;

  /// The existing Youssef previews have a legacy one-s asset name.
  String previewClipName(String lang, {bool legacy = false}) =>
      'preview-${legacy && id == 'youssef' ? 'yousef' : id}-$lang.m4a';

  factory Narrator.fromJson(Map<String, dynamic> j) => Narrator(
        id: j['id'] as String,
        nameAr: (j['name_ar'] as String?) ?? j['id'] as String,
        nameEn: (j['name_en'] as String?) ?? j['id'] as String,
        gender: (j['gender'] as String?) ?? '',
        source: (j['source'] as String?) ?? 'recorded',
        kind: (j['kind'] as String?) ??
            ((j['source'] == 'device_tts') ? 'device' : 'generated'),
        coverage: (j['coverage'] as String?) ?? 'full',
        previewOnly: (j['preview_only'] as bool?) ?? false,
        labelAr: j['label_ar'] as String?,
        labelEn: j['label_en'] as String?,
      );
}
