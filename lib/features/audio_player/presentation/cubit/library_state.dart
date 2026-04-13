part of 'library_cubit.dart';

abstract class LibraryState extends Equatable {
  const LibraryState();
  @override
  List<Object?> get props => [];
}

class LibraryInitial extends LibraryState {}

class LibraryLoading extends LibraryState {}

class LibraryLoaded extends LibraryState {
  final List<Song> localSongs;
  final List<Song> remoteSongs;
  final List<Song> searchResults;
  final bool       isSearching;
  final String     searchQuery;

  const LibraryLoaded({
    required this.localSongs,
    required this.remoteSongs,
    this.searchResults = const [],
    this.isSearching   = false,
    this.searchQuery   = '',
  });

  LibraryLoaded copyWith({
    List<Song>? localSongs,
    List<Song>? remoteSongs,
    List<Song>? searchResults,
    bool?       isSearching,
    String?     searchQuery,
  }) =>
      LibraryLoaded(
        localSongs:    localSongs    ?? this.localSongs,
        remoteSongs:   remoteSongs   ?? this.remoteSongs,
        searchResults: searchResults ?? this.searchResults,
        isSearching:   isSearching   ?? this.isSearching,
        searchQuery:   searchQuery   ?? this.searchQuery,
      );

  @override
  List<Object?> get props =>
      [localSongs, remoteSongs, searchResults, isSearching, searchQuery];
}

class LibraryError extends LibraryState {
  final String message;
  const LibraryError(this.message);
  @override
  List<Object?> get props => [message];
}
