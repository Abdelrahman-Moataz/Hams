import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import 'player_service.dart';

/// The lock screen and notification control the narration, never the sampler.
/// Using audio_service directly allows a second player for isolated previews.
class HamsAudioHandler extends BaseAudioHandler with SeekHandler {
  HamsAudioHandler(this.service) {
    service.player.playbackEventStream.listen(_publish);
    service.player.playerStateStream
        .listen((_) => _publish(service.player.playbackEvent));
  }

  final PlayerService service;

  void _publish(PlaybackEvent event) {
    final player = service.player;
    final playing = service.isPlaying;
    final source = player.sequenceState?.currentSource;
    final tag = source?.tag;
    if (tag is MediaItem &&
        (mediaItem.value?.id != tag.id ||
            mediaItem.value?.duration != event.duration)) {
      mediaItem.add(tag.copyWith(duration: event.duration));
    }
    playbackState.add(playbackState.value.copyWith(
      controls: [
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.stop
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1],
      processingState: switch (player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: playing,
      updatePosition: player.position,
      bufferedPosition: event.bufferedPosition,
      speed: player.speed,
    ));
  }

  @override
  Future<void> play() => service.resume();

  @override
  Future<void> pause() => service.pause();

  @override
  Future<void> seek(Duration position) => service.seekTo(position);

  @override
  Future<void> stop() async {
    await service.pauseForPreview();
    await service.player.stop();
    await super.stop();
  }
}
