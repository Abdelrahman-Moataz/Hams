class Story {
  final String id;
  final String lang;
  final String theme;
  final String title;
  final int minutes;
  final int words;
  final List<String> paragraphs;

  const Story({
    required this.id,
    required this.lang,
    required this.theme,
    required this.title,
    required this.minutes,
    required this.words,
    required this.paragraphs,
  });

  factory Story.fromJson(Map<String, dynamic> j) => Story(
        id: j['id'] as String,
        lang: j['lang'] as String,
        theme: j['theme'] as String,
        title: j['title'] as String,
        minutes: (j['minutes'] as num).toInt(),
        words: (j['words'] as num?)?.toInt() ?? 0,
        paragraphs: (j['paragraphs'] as List<dynamic>).cast<String>(),
      );

  String get text => paragraphs.join('\n\n');
  int get index => int.tryParse(id.split('-').last) ?? 0;
  String clipName(String voiceId) => '$lang-$voiceId-${index.toString().padLeft(2, '0')}';
}

class StoryTheme {
  final String key;
  final String nameAr;
  final String nameEn;
  const StoryTheme({required this.key, required this.nameAr, required this.nameEn});

  String name(String lang) => lang == 'ar' ? nameAr : nameEn;
}
