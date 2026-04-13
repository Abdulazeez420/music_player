part of 'audio_player_bloc.dart';

// ── States ────────────────────────────────────────────────────────────────

abstract class AudioPlayerState extends Equatable {
  const AudioPlayerState();
  @override
  List<Object?> get props => [];
}

class AudioPlayerInitial extends AudioPlayerState {}

class AudioPlayerReady extends AudioPlayerState {
  final Song       currentSong;
  final List<Song> queue;
  final int        currentIndex;
  final bool       isPlaying;
  final bool       isShuffled;
  final RepeatMode repeatMode;
  final bool       isBuffering;
  final bool       isLoading;
  final Duration   position;
  final Duration   duration;

  const AudioPlayerReady({
    required this.currentSong,
    required this.queue,
    required this.currentIndex,
    required this.isPlaying,
    this.isShuffled  = false,
    this.repeatMode  = RepeatMode.off,
    this.isBuffering = false,
    this.isLoading   = false,
    this.position    = Duration.zero,
    this.duration    = Duration.zero,
  });

  AudioPlayerReady copyWith({
    Song?       currentSong,
    List<Song>? queue,
    int?        currentIndex,
    bool?       isPlaying,
    bool?       isShuffled,
    RepeatMode? repeatMode,
    bool?       isBuffering,
    bool?       isLoading,
    Duration?   position,
    Duration?   duration,
  }) =>
      AudioPlayerReady(
        currentSong:  currentSong  ?? this.currentSong,
        queue:        queue        ?? this.queue,
        currentIndex: currentIndex ?? this.currentIndex,
        isPlaying:    isPlaying    ?? this.isPlaying,
        isShuffled:   isShuffled   ?? this.isShuffled,
        repeatMode:   repeatMode   ?? this.repeatMode,
        isBuffering:  isBuffering  ?? this.isBuffering,
        isLoading:    isLoading    ?? this.isLoading,
        position:     position     ?? this.position,
        duration:     duration     ?? this.duration,
      );

  double get progress =>
      duration.inMilliseconds > 0
          ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
          : 0.0;

  @override
  List<Object?> get props => [
        currentSong.id,
        currentIndex,
        isPlaying,
        isShuffled,
        repeatMode,
        isBuffering,
        isLoading,
        position,
        duration,
      ];
}

class AudioPlayerError extends AudioPlayerState {
  final String message;
  const AudioPlayerError(this.message);
  @override
  List<Object?> get props => [message];
}
