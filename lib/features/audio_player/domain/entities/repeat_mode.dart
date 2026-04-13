/// Whether and how to repeat tracks in the current queue.
enum RepeatMode {
  /// No repeat — stop after the queue ends.
  off,

  /// Repeat the entire queue indefinitely.
  all,

  /// Repeat only the currently-playing track.
  one,
}
