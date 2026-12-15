import 'package:just_audio/just_audio.dart';

AudioPlayer createVoicePlayer() => AudioPlayer();
AudioPlayer createAmbiencePlayer() => AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
void unlockAmbienceFromTap() {}
bool get browserSupportsClips => true;

void openWebPath(String relativePath) {}
