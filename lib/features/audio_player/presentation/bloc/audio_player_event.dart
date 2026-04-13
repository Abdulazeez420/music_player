part of 'audio_player_bloc.dart';

// ── Events ────────────────────────────────────────────────────────────────

abstract class AudioPlayerEvent extends Equatable {
  @override
  List<Object?> get props => [];
}

/// User tapped a song to play it (with an associated queue).
class PlaySongEvent extends AudioPlayerEvent {
  final Song       song;
  final List<Song> queue;
  PlaySongEvent({required this.song, required this.queue});
  @override
  List<Object?> get props => [song.id, queue.length];
}

class PausePlaybackEvent    extends AudioPlayerEvent {}
class ResumePlaybackEvent   extends AudioPlayerEvent {}
class SkipToNextEvent       extends AudioPlayerEvent {}
class SkipToPreviousEvent   extends AudioPlayerEvent {}
class ToggleShuffleEvent    extends AudioPlayerEvent {}
class ToggleRepeatEvent     extends AudioPlayerEvent {}
class StopPlaybackEvent     extends AudioPlayerEvent {}

class SeekToEvent extends AudioPlayerEvent {
  final Duration position;
  SeekToEvent(this.position);
  @override
  List<Object?> get props => [position];
}

// ── Internal events driven by player streams ─────────────────────────────

class _PositionUpdated extends AudioPlayerEvent {
  final Duration position;
  _PositionUpdated(this.position);
  @override
  List<Object?> get props => [position];
}

class _PlaybackStateChanged extends AudioPlayerEvent {
  final PlaybackState playbackState;
  _PlaybackStateChanged(this.playbackState);
  @override
  List<Object?> get props => [playbackState.playing, playbackState.processingState];
}

class _DurationChanged extends AudioPlayerEvent {
  final Duration? duration;
  _DurationChanged(this.duration);
  @override
  List<Object?> get props => [duration];
}

class _MediaItemChanged extends AudioPlayerEvent {
  final MediaItem? mediaItem;
  _MediaItemChanged(this.mediaItem);
  @override
  List<Object?> get props => [mediaItem?.id];
}
