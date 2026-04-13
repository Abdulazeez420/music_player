import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'features/audio_player/audio_handler/sungs_spot_audio_handler.dart';
import 'features/audio_player/data/datasources/local_audio_datasource.dart';
import 'features/audio_player/data/datasources/remote_audio_datasource.dart';
import 'features/audio_player/data/repositories/audio_repository_impl.dart';
import 'features/audio_player/domain/repositories/audio_repository.dart';
import 'features/audio_player/domain/usecases/get_local_songs.dart';
import 'features/audio_player/domain/usecases/get_remote_tracks.dart';
import 'features/audio_player/presentation/bloc/audio_player_bloc.dart';
import 'features/audio_player/presentation/cubit/library_cubit.dart';

final sl = GetIt.instance;

/// Registers all dependencies.
/// [audioHandler] must be obtained before calling this function
/// (from [initAudioService]).
void configureDependencies(SungsSpotAudioHandler audioHandler) {
  // ── External ─────────────────────────────────────────────────────────────
  sl.registerLazySingleton<Dio>(
    () => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout:    const Duration(seconds: 10),
    )),
  );

  // ── Audio handler (already initialised) ─────────────────────────────────
  sl.registerSingleton<SungsSpotAudioHandler>(audioHandler);

  // ── Data sources ─────────────────────────────────────────────────────────
  sl.registerLazySingleton<LocalAudioDataSource>(
    () => LocalAudioDataSourceImpl(),
  );
  sl.registerLazySingleton<RemoteAudioDataSource>(
    () => RemoteAudioDataSourceImpl(dio: sl()),
  );

  // ── Repository ───────────────────────────────────────────────────────────
  sl.registerLazySingleton<AudioRepository>(
    () => AudioRepositoryImpl(
      localDataSource:  sl(),
      remoteDataSource: sl(),
    ),
  );

  // ── Use cases ─────────────────────────────────────────────────────────────
  sl.registerLazySingleton(() => GetLocalSongs(sl()));
  sl.registerLazySingleton(() => GetRemoteTracks(sl()));

  // ── BLoC / Cubit (factories so each tree can have a fresh instance) ───────
  sl.registerFactory(
    () => AudioPlayerBloc(audioHandler: sl()),
  );
  sl.registerFactory(
    () => LibraryCubit(
      getLocalSongs:   sl(),
      getRemoteTracks: sl(),
    ),
  );
}
