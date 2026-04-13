import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart' show Color;
import 'package:just_audio/just_audio.dart';

import '../domain/entities/repeat_mode.dart';
import '../domain/entities/song.dart';

/// Initialises and returns the singleton [SungsSpotAudioHandler].
/// Must be called once in [main] before [runApp].
Future<SungsSpotAudioHandler> initAudioService() {
  return AudioService.init(
    builder: () => SungsSpotAudioHandler._internal(),
    config: AudioServiceConfig(
      androidNotificationChannelId:   'com.example.sungs_spot.channel.audio',
      androidNotificationChannelName: 'Sungs Spot',
      androidNotificationOngoing:     true,
      androidStopForegroundOnPause:   false,
      androidNotificationIcon:        'mipmap/ic_launcher',
      notificationColor:              Color(0xFF1DB954),
    ),
  );
}

/// Bridges [just_audio]'s [AudioPlayer] with the [audio_service] background
/// system (Android notification, iOS lock-screen controls, headset buttons).
class SungsSpotAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  List<Song>        _queue  = [];

  // Subscription to the playback-event stream — kept so we can cancel it
  // before calling stop(), preventing the "addStream conflict" crash.
  StreamSubscription<PlaybackState>? _playbackEventSub;

  SungsSpotAudioHandler._internal() {
    _bridgeStreams();
  }

  // ── Stream bridging ──────────────────────────────────────────────────────
  void _bridgeStreams() {
    // Use a plain subscription instead of .pipe() so we can cancel it later.
    _playbackEventSub = _player.playbackEventStream
        .map(_toPlaybackState)
        .listen(playbackState.add);

    _player.sequenceStateStream.listen((state) {
      if (state == null) return;
      final seq = state.effectiveSequence;
      if (seq.isEmpty) return;
      queue.add(seq.map((s) => s.tag as MediaItem).toList());
      mediaItem.add(seq[state.currentIndex].tag as MediaItem);
    });
  }

  PlaybackState _toPlaybackState(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        _player.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.stop,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: {
        ProcessingState.idle:      AudioProcessingState.idle,
        ProcessingState.loading:   AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready:     AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing:          _player.playing,
      updatePosition:   _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed:            _player.speed,
      queueIndex:       event.currentIndex,
    );
  }

  // ── Public API ───────────────────────────────────────────────────────────

  /// Loads [songQueue] and immediately starts playing [startSong].
  Future<void> playFromSong(Song startSong, List<Song> songQueue) async {
    _queue = List.unmodifiable(songQueue);
    final startIndex =
        songQueue.indexOf(startSong).clamp(0, songQueue.length - 1);

    final sources =
        ConcatenatingAudioSource(children: songQueue.map(_toSource).toList());
    await _player.setAudioSource(sources, initialIndex: startIndex);
    await _player.play();
  }

  AudioSource _toSource(Song s) {
    final uri = s.source == SongSource.local
        ? Uri.file(s.audioUrl)
        : Uri.parse(s.audioUrl);
    return AudioSource.uri(
      uri,
      tag: MediaItem(
        id:       s.id,
        title:    s.title,
        artist:   s.artist,
        album:    s.album,
        duration: s.duration,
        artUri:   (s.albumArtUri?.startsWith('http') ?? false)
            ? Uri.parse(s.albumArtUri!)
            : null,
      ),
    );
  }

  Future<void> setShuffleEnabled(bool enabled) async {
    await _player.setShuffleModeEnabled(enabled);
    if (enabled) await _player.shuffle();
  }

  Future<void> updateRepeatMode(RepeatMode mode) async {
    final loopMode = switch (mode) {
      RepeatMode.off => LoopMode.off,
      RepeatMode.all => LoopMode.all,
      RepeatMode.one => LoopMode.one,
    };
    await _player.setLoopMode(loopMode);
  }

  List<Song>  get currentQueue => _queue;
  AudioPlayer get player       => _player;

  // ── BaseAudioHandler overrides ───────────────────────────────────────────
  @override Future<void> play()             => _player.play();
  @override Future<void> pause()            => _player.pause();
  @override Future<void> seek(Duration pos) => _player.seek(pos);
  @override Future<void> skipToNext()       => _player.seekToNext();
  @override Future<void> skipToPrevious()   => _player.seekToPrevious();

  @override
  Future<void> skipToQueueItem(int index) async {
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  @override
  Future<void> stop() async {
    // Cancel the playback-event subscription FIRST so the stream pipe is
    // detached before anything writes to playbackState. Both _player.stop()
    // and super.stop() call playbackState.add(); without cancelling first
    // they race with the still-active subscription and throw:
    // "Bad state: You cannot add items while items are being added from addStream"
    await _playbackEventSub?.cancel();
    _playbackEventSub = null;
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
    await super.onTaskRemoved();
  }
}
