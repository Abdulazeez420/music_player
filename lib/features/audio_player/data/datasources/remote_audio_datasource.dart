import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../models/song_model.dart';

abstract class RemoteAudioDataSource {
  Future<List<SongModel>> getRemoteTracks({int limit = 50, String? query});
}

/// Fetches tracks from the JioSaavn open-source API (saavn.dev).
///
/// - When [query] is provided, calls [/api/search/songs].
/// - When [query] is null/empty, calls [/api/modules] and returns the
///   trending songs section for Hindi + English.
class RemoteAudioDataSourceImpl implements RemoteAudioDataSource {
  final Dio _dio;
  RemoteAudioDataSourceImpl({required Dio dio}) : _dio = dio;

  @override
  Future<List<SongModel>> getRemoteTracks({
    int limit = 50,
    String? query,
  }) async {
    if (query != null && query.trim().isNotEmpty) {
      return _search(query.trim(), limit);
    }
    return _trending(limit);
  }

  // ── Search ───────────────────────────────────────────────────────────────
  Future<List<SongModel>> _search(String query, int limit) async {
    final response = await _dio.get(
      '${ApiConstants.jiosaavnBaseUrl}${ApiConstants.jiosaavnSearchPath}',
      queryParameters: {
        'query': query,
        'page':  1,
        'limit': limit,
      },
    );
    final data   = (response.data as Map<String, dynamic>)['data'];
    final results = (data as Map<String, dynamic>?)?['results'] as List<dynamic>? ?? [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(SongModel.fromJioSaavn)
        .toList();
  }

  // ── Trending (popular search fallback) ─────────────────────────────────
  // /api/modules is unreliable; use a well-known query instead.
  Future<List<SongModel>> _trending(int limit) =>
      _search('tamil hits', limit);
}
