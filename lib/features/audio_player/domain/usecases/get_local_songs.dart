import '../entities/song.dart';
import '../repositories/audio_repository.dart';

class GetLocalSongs {
  final AudioRepository _repository;
  GetLocalSongs(this._repository);

  Future<List<Song>> call() => _repository.getLocalSongs();
}
