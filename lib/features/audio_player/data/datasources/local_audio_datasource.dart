import 'package:flutter/services.dart';

import '../../../../core/constants/api_constants.dart';
import '../models/song_model.dart';

abstract class LocalAudioDataSource {
  Future<List<SongModel>> getLocalSongs();
}

class LocalAudioDataSourceImpl implements LocalAudioDataSource {
  static const _channel = MethodChannel(ApiConstants.methodChannelName);

  @override
  Future<List<SongModel>> getLocalSongs() async {
    final List<dynamic> result = await _channel.invokeMethod<List<dynamic>>(
          ApiConstants.getLocalSongsMethod,
        ) ??
        [];

    return result
        .whereType<Map<dynamic, dynamic>>()
        .map(SongModel.fromLocal)
        .toList();
  }
}
