import '../../domain/entities/song.dart';
import '../../domain/repositories/audio_repository.dart';
import '../datasources/local_audio_datasource.dart';
import '../datasources/remote_audio_datasource.dart';

class AudioRepositoryImpl implements AudioRepository {
  final LocalAudioDataSource  _local;
  final RemoteAudioDataSource _remote;

  AudioRepositoryImpl({
    required LocalAudioDataSource  localDataSource,
    required RemoteAudioDataSource remoteDataSource,
  })  : _local  = localDataSource,
        _remote = remoteDataSource;

  @override
  Future<List<Song>> getLocalSongs() => _local.getLocalSongs();

  @override
  Future<List<Song>> getRemoteTracks({int limit = 50, String? query}) =>
      _remote.getRemoteTracks(limit: limit, query: query);
}
