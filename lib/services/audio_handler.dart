import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../controllers/playback_controller.dart';

class MusicAudioHandler extends BaseAudioHandler with SeekHandler {
  MusicAudioHandler(this._pc) {
    debugPrint('[mm] MusicAudioHandler is active');
    final p = _pc.player;
    p.playbackEventStream.listen((_) => refreshState());
    p.playingStream.listen((_) => refreshState());
    p.durationStream.listen((d) {
      final item = mediaItem.value;
      if (item != null && d != null && item.duration != d) {
        mediaItem.add(item.copyWith(duration: d));
      }
    });
    refreshState();
  }

  final PlaybackController _pc;
  bool _isStopping = false;

  int _clicks = 0;
  Timer? _clickTimer;

  static const _appChannel = MethodChannel('my_music/app');

  static const _closeControl = MediaControl(
    androidIcon: 'drawable/ic_notif_close',
    label: 'Close',
    action: MediaAction.stop,
  );

  static const _processing = {
    ProcessingState.idle: AudioProcessingState.idle,
    ProcessingState.loading: AudioProcessingState.loading,
    ProcessingState.buffering: AudioProcessingState.buffering,
    ProcessingState.ready: AudioProcessingState.ready,
    ProcessingState.completed: AudioProcessingState.completed,
  };

  void refreshState() {
    final p = _pc.player;
    final playing = p.playing || _pc.loading;

    if (_isStopping) {
      if (!playing) return;
      _isStopping = false;
    }

    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        if (!playing) _closeControl,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.skipToPrevious,
        MediaAction.skipToNext,
        MediaAction.stop,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _pc.loading
          ? AudioProcessingState.loading
          : _processing[p.processingState]!,
      playing: playing,
      updatePosition: p.position,
      bufferedPosition: p.bufferedPosition,
      speed: p.speed,
    ));
  }

  @override
  Future<void> play() async => _pc.resume();

  @override
  Future<void> pause() async => _pc.pausePlayback();

  @override
  Future<void> seek(Duration position) => _pc.seekTo(position);

  @override
  Future<void> skipToNext() => _pc.next();

  @override
  Future<void> skipToPrevious() => _pc.previous();

  /// Earphone / earbud button: 1 click = play/pause, 2 = next, 3 = previous.
  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    debugPrint('[mm] headset button: $button');
    if (button != MediaButton.media) {
      return super.click(button);
    }
    _clicks++;
    _clickTimer?.cancel();
    _clickTimer = Timer(const Duration(milliseconds: 450), () {
      final n = _clicks;
      _clicks = 0;
      if (n == 1) {
        if (_pc.player.playing) {
          pause();
        } else {
          play();
        }
      } else if (n == 2) {
        skipToNext();
      } else {
        skipToPrevious();
      }
    });
  }

  @override
  Future<void> onTaskRemoved() async {
    debugPrint('[mm] Recent Apps task removed');
    await super.onTaskRemoved();
  }

  @override
  Future<void> stop() async {
    if (_isStopping) return;
    debugPrint('[mm] notification close pressed');
    _isStopping = true;
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.idle,
      playing: false,
    ));
    await super.stop();
    await _pc.stopForNotification();
    try {
      await _appChannel.invokeMethod<void>('closeApp');
    } catch (_) {}
  }
}