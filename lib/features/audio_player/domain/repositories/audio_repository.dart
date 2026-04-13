import '../entities/song.dart';

abstract class AudioRepository {
  /// Fetches audio files from the device via the native Method Channel.
  Future<List<Song>> getLocalSongs();

  /// Fetches tracks from the Jamendo V3 API.
  Future<List<Song>> getRemoteTracks({int limit = 50, String? query});
}
