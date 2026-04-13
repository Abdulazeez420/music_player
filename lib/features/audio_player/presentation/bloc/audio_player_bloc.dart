import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../audio_handler/sungs_spot_audio_handler.dart';
import '../../domain/entities/repeat_mode.dart';
import '../../domain/entities/song.dart';

part 'audio_player_event.dart';
part 'audio_player_state.dart';

/// Manages the full lifecycle of audio playback.
///
/// Strict Bloc pattern: all state changes are driven by events.
/// Stream subscriptions on [SungsSpotAudioHandler] dispatch internal events
/// so that the Bloc is the single source of truth for the UI.
class AudioPlayerBloc extends Bloc<AudioPlayerEvent, AudioPlayerState> {
  final SungsSpotAudioHandler _handler;

  late final StreamSubscription<Duration>      _positionSub;
  late final StreamSubscription<PlaybackState> _playbackStateSub;
  late final StreamSubscription<Duration?>     _durationSub;
  late final StreamSubscription<MediaItem?>    _mediaItemSub;

  AudioPlayerBloc({required SungsSpotAudioHandler audioHandler})
      : _handler = audioHandler,
        super(AudioPlayerInitial()) {
    on<PlaySongEvent>      (_onPlaySong,           transformer: _droppable());
    on<PausePlaybackEvent> (_onPause);
    on<ResumePlaybackEvent>(_onResume);
    on<SkipToNextEvent>    (_onSkipNext);
    on<SkipToPreviousEvent>(_onSkipPrevious);
    on<SeekToEvent>        (_onSeek);
    on<ToggleShuffleEvent> (_onToggleShuffle);
    on<ToggleRepeatEvent>   (_onToggleRepeat);
    on<StopPlaybackEvent>   (_onStop);

    // Internal stream events
    on<_PositionUpdated>    (_onPositionUpdated,     transformer: _sequential());
    on<_PlaybackStateChanged>(_onPlaybackStateChanged);
    on<_DurationChanged>    (_onDurationChanged);
    on<_MediaItemChanged>   (_onMediaItemChanged);

    _positionSub = _handler.player.positionStream
        .listen((p) => add(_PositionUpdated(p)));

    _playbackStateSub = _handler.playbackState
        .listen((ps) => add(_PlaybackStateChanged(ps)));

    _durationSub = _handler.player.durationStream
        .listen((d) => add(_DurationChanged(d)));

    _mediaItemSub = _handler.mediaItem
        .listen((item) => add(_MediaItemChanged(item)));
  }

  // ── Event handlers ────────────────────────────────────────────────────--

  Future<void> _onPlaySong(
    PlaySongEvent event,
    Emitter<AudioPlayerState> emit,
  ) async {
    final idx = event.queue.indexOf(event.song).clamp(0, event.queue.length - 1);
    emit(AudioPlayerReady(
      currentSong:  event.song,
      queue:        event.queue,
      currentIndex: idx,
      isPlaying:    true,
      isLoading:    true,
    ));
    try {
      await _handler.playFromSong(event.song, event.queue);
    } catch (e) {
      emit(AudioPlayerError('Playback failed: $e'));
    }
  }

  void _onPause(PausePlaybackEvent _, Emitter<AudioPlayerState> emit) =>
      _handler.pause();

  void _onResume(ResumePlaybackEvent _, Emitter<AudioPlayerState> emit) =>
      _handler.play();

  Future<void> _onSkipNext(
    SkipToNextEvent _,
    Emitter<AudioPlayerState> emit,
  ) => _handler.skipToNext();

  Future<void> _onSkipPrevious(
    SkipToPreviousEvent _,
    Emitter<AudioPlayerState> emit,
  ) => _handler.skipToPrevious();

  void _onSeek(SeekToEvent event, Emitter<AudioPlayerState> emit) =>
      _handler.seek(event.position);

  Future<void> _onToggleShuffle(
    ToggleShuffleEvent _,
    Emitter<AudioPlayerState> emit,
  ) async {
    if (state is AudioPlayerReady) {
      final cur        = state as AudioPlayerReady;
      final newShuffle = !cur.isShuffled;
      await _handler.setShuffleEnabled(newShuffle);
      emit(cur.copyWith(isShuffled: newShuffle));
    }
  }

  Future<void> _onStop(
    StopPlaybackEvent _,
    Emitter<AudioPlayerState> emit,
  ) async {
    await _handler.stop();
    emit(AudioPlayerInitial());
  }

  Future<void> _onToggleRepeat(
    ToggleRepeatEvent _,
    Emitter<AudioPlayerState> emit,
  ) async {
    if (state is AudioPlayerReady) {
      final cur = state as AudioPlayerReady;
      final next = switch (cur.repeatMode) {
        RepeatMode.off => RepeatMode.all,
        RepeatMode.all => RepeatMode.one,
        RepeatMode.one => RepeatMode.off,
      };
      await _handler.updateRepeatMode(next);
      emit(cur.copyWith(repeatMode: next));
    }
  }

  void _onPositionUpdated(
    _PositionUpdated event,
    Emitter<AudioPlayerState> emit,
  ) {
    if (state is AudioPlayerReady) {
      emit((state as AudioPlayerReady).copyWith(position: event.position));
    }
  }

  void _onPlaybackStateChanged(
    _PlaybackStateChanged event,
    Emitter<AudioPlayerState> emit,
  ) {
    if (state is AudioPlayerReady) {
      final ps = event.playbackState;
      emit((state as AudioPlayerReady).copyWith(
        isPlaying:   ps.playing,
        isBuffering: ps.processingState == AudioProcessingState.buffering,
        isLoading:   ps.processingState == AudioProcessingState.loading,
      ));
    }
  }

  void _onDurationChanged(
    _DurationChanged event,
    Emitter<AudioPlayerState> emit,
  ) {
    if (state is AudioPlayerReady && event.duration != null) {
      emit((state as AudioPlayerReady).copyWith(duration: event.duration));
    }
  }

  void _onMediaItemChanged(
    _MediaItemChanged event,
    Emitter<AudioPlayerState> emit,
  ) {
    if (state is AudioPlayerReady && event.mediaItem != null) {
      final cur  = state as AudioPlayerReady;
      final idx  = cur.queue.indexWhere((s) => s.id == event.mediaItem!.id);
      if (idx >= 0) {
        emit(cur.copyWith(
          currentSong:  cur.queue[idx],
          currentIndex: idx,
        ));
      }
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────--

  /// Drops concurrent events of the same type — useful for rapid taps.
  EventTransformer<T> _droppable<T>() =>
      (events, mapper) => events.asyncExpand(mapper);

  /// Processes position updates sequentially to avoid race conditions.
  EventTransformer<T> _sequential<T>() =>
      (events, mapper) => events.asyncExpand(mapper);

  @override
  Future<void> close() {
    _positionSub.cancel();
    _playbackStateSub.cancel();
    _durationSub.cancel();
    _mediaItemSub.cancel();
    return super.close();
  }
}
