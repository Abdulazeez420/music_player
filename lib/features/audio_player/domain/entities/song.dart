import 'package:equatable/equatable.dart';

/// Whether a [Song] came from the device's local storage or a remote stream.
enum SongSource { local, remote }

/// Core domain entity — shared by both the local and remote pipelines.
class Song extends Equatable {
  final String       id;
  final String       title;
  final String       artist;
  final String       album;
  final Duration     duration;

  /// For remote songs: an https:// image URL.
  /// For local songs : a base64-encoded JPEG string (no data-URI prefix), or null.
  final String?      albumArtUri;

  /// For remote songs: the mp3 stream https:// URL.
  /// For local songs : the absolute file path on disk.
  final String       audioUrl;

  final SongSource   source;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    this.albumArtUri,
    required this.audioUrl,
    required this.source,
  });

  @override
  List<Object?> get props => [id, audioUrl, source];
}
