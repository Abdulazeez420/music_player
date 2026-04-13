import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../bloc/audio_player_bloc.dart';
import '../cubit/library_cubit.dart';
import '../../domain/entities/song.dart';
import '../widgets/song_widgets.dart';
import 'now_playing_page.dart';

/// Requests the appropriate audio/storage permission for this Android version.
/// Returns true if access was granted; false otherwise.
///
/// - Android 13+ → READ_MEDIA_AUDIO
/// - Android 12 and below → READ_EXTERNAL_STORAGE (declared with maxSdkVersion=32)
Future<bool> _requestMediaPermission(BuildContext context) async {
  // Try the modern permission first (Android 13+).
  var status = await Permission.audio.request();
  if (status.isGranted || status.isLimited) return true;

  // Fallback to storage permission for older Android.
  status = await Permission.storage.request();
  if (status.isGranted || status.isLimited) return true;

  // Check if permanently denied → prompt user to open settings.
  final audioPermanent   = await Permission.audio.isPermanentlyDenied;
  final storagePermanent = await Permission.storage.isPermanentlyDenied;
  if ((audioPermanent || storagePermanent) && context.mounted) {
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Permission required',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'Storage permission is permanently denied. '
          'Please enable it in app settings.',
          style: TextStyle(color: AppColors.onSurfaceMid),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.onSurfaceMid)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open settings',
                style: TextStyle(color: AppColors.neonGreen)),
          ),
        ],
      ),
    );
    if (open == true) openAppSettings();
  }
  return false;
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation:       0,
        title: const Text('Your Library', style: AppTextStyles.titleLarge),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.onSurfaceMid),
            tooltip: 'Re-scan local files',
            onPressed: () async {
              final granted = await _requestMediaPermission(context);
              if (granted && context.mounted) {
                context.read<LibraryCubit>().refreshLocal();
              } else if (!granted && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Storage permission required to scan music.'),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          if (state is LibraryLoading || state is LibraryInitial) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.neonGreen),
            );
          }

          if (state is LibraryError) {
            return Center(
              child: Text(state.message, style: AppTextStyles.bodyMedium),
            );
          }

          if (state is LibraryLoaded) {
            if (state.localSongs.isEmpty) {
              return _PermissionPrompt();
            }
            return _SongList(songs: state.localSongs);
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _SongList extends StatelessWidget {
  final List<Song> songs;
  const _SongList({required this.songs});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics:     const BouncingScrollPhysics(),
      itemCount:   songs.length,
      itemBuilder: (context, i) {
        final song = songs[i];
        return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
          buildWhen: (p, c) =>
              (c is AudioPlayerReady && c.currentSong.id == song.id) ||
              (p is AudioPlayerReady && p.currentSong.id == song.id),
          builder: (ctx, ps) {
            final playing = ps is AudioPlayerReady &&
                ps.currentSong.id == song.id &&
                ps.isPlaying;
            return SongListTile(
              song:      song,
              isPlaying: playing,
              onTap: () {
                context.read<AudioPlayerBloc>().add(
                      PlaySongEvent(song: song, queue: songs),
                    );
                Navigator.of(context).push(NowPlayingPage.route(song));
              },
            );
          },
        );
      },
    );
  }
}

class _PermissionPrompt extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.folder_open_rounded,
                size: 64, color: AppColors.onSurfaceDim),
            const SizedBox(height: 16),
            const Text(
              'Your local music library is empty.',
              style: AppTextStyles.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Grant access to your media files so we can scan your MP3 collection.',
              style: AppTextStyles.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.neonGreen,
                foregroundColor: Colors.black,
                padding:         const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 14),
                shape: const StadiumBorder(),
              ),
              onPressed: () async {
                final granted = await _requestMediaPermission(context);
                if (granted) {
                  if (context.mounted) {
                    // Full reload so we start from LibraryInitial if needed.
                    context.read<LibraryCubit>().refreshLocal();
                  }
                }
              },
              icon:  const Icon(Icons.storage_rounded),
              label: const Text('Allow Access'),
            ),
          ],
        ),
      ),
    );
  }
}
