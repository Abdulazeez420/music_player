import '../entities/song.dart';
import '../repositories/audio_repository.dart';

class GetRemoteTracks {
  final AudioRepository _repository;
  GetRemoteTracks(this._repository);

  Future<List<Song>> call({int limit = 50, String? query}) =>
      _repository.getRemoteTracks(limit: limit, query: query);
}
