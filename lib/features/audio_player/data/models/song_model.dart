import 'dart:math' show Random;

import '../../../../core/constants/api_constants.dart';
import '../../domain/entities/song.dart';

/// Data-layer representation of [Song].
/// Adds factory constructors for the JioSaavn JSON payload
/// and the native Method Channel map.
class SongModel extends Song {
  const SongModel({
    required super.id,
    required super.title,
    required super.artist,
    required super.album,
    required super.duration,
    super.albumArtUri,
    required super.audioUrl,
    required super.source,
  });

  // ── JioSaavn /api/search/songs and /api/modules payload ─────────────────
  /// [json] is a single song object from the saavn.dev API.
  factory SongModel.fromJioSaavn(Map<String, dynamic> json) {
    // Pick the best available audio quality from the downloadUrl list.
    String audioUrl = '';
    final downloadUrls = json['downloadUrl'] as List<dynamic>?;
    if (downloadUrls != null && downloadUrls.isNotEmpty) {
      final preferred = downloadUrls.cast<Map<String, dynamic>>().firstWhere(
            (e) => e['quality'] == ApiConstants.preferredQuality,
            orElse: () => downloadUrls.cast<Map<String, dynamic>>().last,
          );
      audioUrl = (preferred['link'] as String?) ?? '';
    }

    // Pick the highest-resolution image from the image list.
    String? imageUrl;
    final images = json['image'] as List<dynamic>?;
    if (images != null && images.isNotEmpty) {
      imageUrl = (images.cast<Map<String, dynamic>>().last['link'] as String?);
    }

    // primaryArtists may be a String or a List depending on the endpoint.
    final rawArtists = json['primaryArtists'];
    String artist;
    if (rawArtists is List) {
      artist = (rawArtists.cast<Map<String, dynamic>>()
              .map((a) => a['name'] as String? ?? '')
              .join(', '))
          .trim();
      if (artist.isEmpty) artist = 'Unknown Artist';
    } else {
      artist = (rawArtists as String?)?.trim() ?? 'Unknown Artist';
      if (artist.isEmpty) artist = 'Unknown Artist';
    }

    final albumRaw = json['album'];
    final albumName = albumRaw is Map
        ? ((albumRaw as Map<String, dynamic>)['name'] as String?) ??
            'Unknown Album'
        : (albumRaw as String?) ?? 'Unknown Album';

    return SongModel(
      id:          json['id']?.toString() ?? _randomId(),
      title:       (json['name'] as String?)?.trim() ?? 'Unknown Title',
      artist:      artist,
      album:       albumName,
      duration:    Duration(
        seconds: int.tryParse(json['duration']?.toString() ?? '0') ?? 0,
      ),
      albumArtUri: imageUrl,
      audioUrl:    audioUrl,
      source:      SongSource.remote,
    );
  }

  // ── Native Method Channel map (Android / iOS) ────────────────────────────
  /// [map] keys: id, title, artist, album, duration (ms), path, albumArtBase64
  factory SongModel.fromLocal(Map<dynamic, dynamic> map) {
    return SongModel(
      id:          map['id']?.toString() ?? _randomId(),
      title:       (map['title']  as String?) ?? 'Unknown Title',
      artist:      (map['artist'] as String?) ?? 'Unknown Artist',
      album:       (map['album']  as String?) ?? 'Unknown Album',
      duration:    Duration(
        milliseconds: int.tryParse(map['duration']?.toString() ?? '0') ?? 0,
      ),
      // albumArtUri stores the base64 JPEG string returned by native code.
      albumArtUri: map['albumArtBase64'] as String?,
      audioUrl:    (map['path'] as String?) ?? '',
      source:      SongSource.local,
    );
  }
}

String _randomId() => Random().nextInt(0x7FFFFFFF).toRadixString(16);
