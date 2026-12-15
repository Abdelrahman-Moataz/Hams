class S {
  final String lang;
  const S(this.lang);

  bool get isAr => lang == 'ar';

  String t(String ar, String en) => isAr ? ar : en;

  String get appName => t('همس', 'Hams');
  String get themes => t('الحكايات', 'Stories');
  String get continueListening => t('كمل اللي بدأته', 'Continue');
  String get voiceLabel => t('الصوت', 'Voice');
  String get settings => t('الإعدادات', 'Settings');
  String get minutes => t('دقائق', 'min');
  String get storiesCount => t('حكايات', 'stories');
  String get deviceVoice => t('صوت الموبايل', 'Device voice');
  String get deviceOnlyComparison => t('ده للمقارنة بس. الحكايات بتتقرا بالأصوات المولّدة.', 'For comparison only. Stories play in the generated voices.');
  String get voicesAreGenerated => t('كل الأصوات دي مولّدة من نص، مش تسجيلات لبني آدم.', 'Every voice here is generated from text, not a human recording.');
  String get previewOnly => t('معاينة بس', 'Preview only');
  String get previewOnlyWhy => t('الصوت ده عنده معاينة بس. الأربعين حكاية كاملة بصوت كريم لحد ما نضيف الباقي.', 'This voice has a preview only. All forty stories are complete in Karim until the rest are added.');
  String get voiceNotReady => t('الصوت ده مفيهوش الحكاية دي. جرب صوت كريم.', 'This voice does not have this story yet. Try Karim.');
  String get noArabicEngine => t('الموبايل ده مفيهوش صوت عربي', 'No Arabic voice on this phone');
  String get download => t('تحميل', 'Download');
  String get downloaded => t('محمّل', 'Downloaded');
  String get firstPlayDownload => t('يتحمّل أول مرة', 'Downloads on first play');
  String get downloadFailed => t('مش قادر ينزّل الحكاية. جرب تاني.', 'Could not download the story. Try again.');
  String get noIndex => t('التطبيق مش لاقي قايمة الحكايات. اتأكد من النت وجرب تاني.', 'The app cannot find its story list. Check your connection and try again.');
  String get httpFailed => t('السيرفر رفض التحميل. جرب تاني بعد شوية.', 'The server refused the download. Try again in a moment.');
  String get checksumFailed => t('الملف نزل ناقص. جرب تاني.', 'The file arrived incomplete. Try again.');
  String get networkFailed => t('النت قطع أثناء التحميل. جرب تاني.', 'The connection dropped during the download. Try again.');
  String get previewFailed => t('مش قادر يشغّل المعاينة دلوقتي.', 'Could not play the preview right now.');
  String get retryDownload => t('نزّل تاني', 'Download again');
  String get retry => t('جرب تاني', 'Try again');
  String get readText => t('اقرا الكلام', 'Read the text');
  String get play => t('شغّل', 'Play');
  String get pause => t('وقف', 'Pause');
  String get sleepTimer => t('مؤقت النوم', 'Sleep timer');
  String get off => t('مقفول', 'Off');
  String get endOfStory => t('آخر الحكاية', 'End of story');
  String get clearDownloads => t('امسح التحميلات', 'Clear downloads');
  String get language => t('اللغة', 'Language');
  String get defaultVoice => t('الصوت الافتراضي', 'Default voice');
  String get loading => t('لحظة…', 'One moment…');
  String get downloadSize => t('اللي متحمّل', 'Downloaded');
}
