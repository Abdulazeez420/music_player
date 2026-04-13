class DurationFormatter {
  DurationFormatter._();

  /// Formats a [Duration] as M:SS (e.g. "3:07") or H:MM:SS for long tracks.
  static String format(Duration duration) {
    final h  = duration.inHours;
    final m  = duration.inMinutes.remainder(60);
    final s  = duration.inSeconds.remainder(60);
    final ss = s.toString().padLeft(2, '0');

    if (h > 0) {
      final mm = m.toString().padLeft(2, '0');
      return '$h:$mm:$ss';
    }
    return '$m:$ss';
  }
}
