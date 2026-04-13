import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/song.dart';
import '../../domain/usecases/get_local_songs.dart';
import '../../domain/usecases/get_remote_tracks.dart';

part 'library_state.dart';

/// Cubit responsible for loading the song library (local + remote) and
/// handling search queries against the JioSaavn API.
class LibraryCubit extends Cubit<LibraryState> {
  final GetLocalSongs   _getLocalSongs;
  final GetRemoteTracks _getRemoteTracks;

  LibraryCubit({
    required GetLocalSongs   getLocalSongs,
    required GetRemoteTracks getRemoteTracks,
  })  : _getLocalSongs   = getLocalSongs,
        _getRemoteTracks = getRemoteTracks,
        super(LibraryInitial());

  /// Fetches both local and remote catalogues in parallel.
  Future<void> loadLibrary() async {
    emit(LibraryLoading());
    try {
      final results = await Future.wait([
        _getLocalSongs(),
        _getRemoteTracks(),
      ]);
      emit(LibraryLoaded(localSongs: results[0], remoteSongs: results[1]));
    } catch (e) {
      emit(LibraryError('Failed to load library: $e'));
    }
  }

  /// Queries Jamendo for [query] and updates [LibraryLoaded.searchResults].
  Future<void> searchRemote(String query) async {
    if (state is! LibraryLoaded) return;
    final cur = state as LibraryLoaded;

    if (query.trim().isEmpty) {
      emit(cur.copyWith(searchResults: [], searchQuery: ''));
      return;
    }

    emit(cur.copyWith(isSearching: true, searchQuery: query));
    try {
      final results = await _getRemoteTracks(query: query);
      if (state is LibraryLoaded) {
        final latest = state as LibraryLoaded;
        emit(latest.copyWith(searchResults: results, isSearching: false));
      }
    } catch (_) {
      if (state is LibraryLoaded) {
        emit((state as LibraryLoaded).copyWith(isSearching: false));
      }
    }
  }

  /// Re-scans local storage (call after granting storage permission).
  Future<void> refreshLocal() async {
    if (state is! LibraryLoaded) return;
    final cur = state as LibraryLoaded;
    try {
      final local = await _getLocalSongs();
      emit(cur.copyWith(localSongs: local));
    } catch (_) {}
  }
}
