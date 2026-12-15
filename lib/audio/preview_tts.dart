import 'package:flutter_tts/flutter_tts.dart';

/// The phone's own engine, used only for the comparison row in the voice sheet.
class PreviewTts {
  PreviewTts._();
  static final PreviewTts instance = PreviewTts._();
  final FlutterTts _tts = FlutterTts();
  bool _configured = false;

  Future<bool> arabicAvailable() async {
    try {
      final result = await _tts.isLanguageAvailable('ar');
      return result == true || result == 1;
    } catch (_) {
      return false;
    }
  }

  Future<void> speak(String text, String lang) async {
    if (!_configured) {
      _configured = true;
      await _tts.setSpeechRate(0.85);
      await _tts.setPitch(0.95);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
    }
    await _tts.setLanguage(lang == 'ar' ? 'ar-EG' : 'en-US');
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> stop() async {
    if (!_configured) return;
    try {
      await _tts.stop().timeout(const Duration(milliseconds: 750));
    } catch (_) {
      // Device-sample cleanup must not block selecting a story voice.
    }
  }
}
