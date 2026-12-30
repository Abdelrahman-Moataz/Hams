import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:audio_service/audio_service.dart';
import 'app/strings.dart';
import 'app/theme.dart';
import 'app/web_routes.dart';
import 'audio/audio_repository.dart';
import 'audio/hams_audio_handler.dart';
import 'audio/player_service.dart';
import 'data/content_repository.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    try {
      await AudioService.init(
        builder: () => HamsAudioHandler(PlayerService.instance),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.hekayat.audio',
          androidNotificationChannelName: 'همس',
          androidNotificationOngoing: true,
          androidNotificationIcon: 'drawable/hams_notification',
        ),
      );
    } catch (e) {
      // The lock-screen controls are a convenience. An audio service that will
      // not start must not take the app down with it: the stories still play.
      debugPrint('Hams could not start the audio service: $e');
    }
  }
  PlayerService.instance.init();
  try {
    await PlayerService.instance.ambience.restore();
  } catch (e) {
    debugPrint('Hams could not restore the scene sounds: $e');
  }
  try {
    await ContentRepository.instance.load();
  } catch (e) {
    debugPrint('Hams could not read the story list: $e');
  }
  try {
    await AudioRepository.instance.load();
  } catch (e) {
    debugPrint('Hams could not prepare the audio folder: $e');
  }
  // Refresh in the background: the bundled index already works offline, and a
  // slow network must never hold up the first screen.
  unawaited(ContentRepository.instance.refreshRemote());
  runApp(const HamsApp());
}

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();
  String lang = 'ar';
  String voiceId = 'karim';

  void setLang(String v) {
    lang = v;
    notifyListeners();
  }

  void setVoice(String v) {
    voiceId = v;
    notifyListeners();
  }

  S get s => S(lang);
}

class HamsApp extends StatelessWidget {
  const HamsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final settings = AppSettings.instance;
        final isAr = settings.lang == 'ar';
        return MaterialApp(
          title: 'همس',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(),
          locale: Locale(settings.lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          onGenerateRoute: kIsWeb ? HamsWebRoutes.generate : null,
          onGenerateInitialRoutes: kIsWeb ? HamsWebRoutes.initial : null,
          home: kIsWeb ? null : const HomeScreen(),
        );
      },
    );
  }
}
