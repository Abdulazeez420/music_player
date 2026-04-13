import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../bloc/audio_player_bloc.dart';
import '../pages/now_playing_page.dart';
import 'song_widgets.dart';

/// Persistent mini-player that lives above the [BottomNavigationBar].
/// Tapping it pushes the full [NowPlayingPage].
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      buildWhen: (prev, curr) =>
          prev.runtimeType != curr.runtimeType ||
          (curr is AudioPlayerReady &&
              (prev is! AudioPlayerReady ||
                  prev.currentSong.id !=
                      curr.currentSong.id ||
                  (prev).isPlaying != curr.isPlaying ||
                  (prev).progress  != curr.progress)),
      builder: (context, state) {
        if (state is! AudioPlayerReady) return const SizedBox.shrink();
        return _MiniPlayerContent(state: state);
      },
    );
  }
}

class _MiniPlayerContent extends StatelessWidget {
  final AudioPlayerReady state;
  const _MiniPlayerContent({required this.state});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        NowPlayingPage.route(state.currentSong),
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            margin:  const EdgeInsets.fromLTRB(8, 0, 8, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color:        AppColors.glassOverlay,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.glassBorder, width: 0.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    // Album art with Hero tag
                    Hero(
                      tag: 'albumArt-${state.currentSong.id}',
                      child: AlbumArtWidget(
                        song:         state.currentSong,
                        size:         44,
                        borderRadius: 6,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Title / Artist
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.currentSong.title,
                            maxLines:  1,
                            overflow:  TextOverflow.ellipsis,
                            style: const TextStyle(
                              color:      AppColors.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize:   14,
                            ),
                          ),
                          Text(
                            state.currentSong.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color:   AppColors.onSurfaceMid,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Prev
                    IconButton(
                      iconSize: 22,
                      padding:  EdgeInsets.zero,
                      icon: const Icon(
                        Icons.skip_previous_rounded,
                        color: AppColors.onSurfaceMid,
                      ),
                      onPressed: () =>
                          context.read<AudioPlayerBloc>().add(SkipToPreviousEvent()),
                    ),
                    // Play / Pause
                    Container(
                      width:  38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.neonGreen,
                        shape: BoxShape.circle,
                      ),
                      child: state.isBuffering || state.isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color:       Colors.black,
                              ),
                            )
                          : IconButton(
                              iconSize: 20,
                              padding:  EdgeInsets.zero,
                              icon: Icon(
                                state.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.black,
                              ),
                              onPressed: () {
                                final bloc = context.read<AudioPlayerBloc>();
                                if (state.isPlaying) {
                                  bloc.add(PausePlaybackEvent());
                                } else {
                                  bloc.add(ResumePlaybackEvent());
                                }
                              },
                            ),
                    ),
                    // Next
                    IconButton(
                      iconSize: 22,
                      padding:  EdgeInsets.zero,
                      icon: const Icon(
                        Icons.skip_next_rounded,
                        color: AppColors.onSurfaceMid,
                      ),
                      onPressed: () =>
                          context.read<AudioPlayerBloc>().add(SkipToNextEvent()),
                    ),
                    // Close / dismiss
                    IconButton(
                      iconSize: 18,
                      padding:  EdgeInsets.zero,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.onSurfaceDim,
                      ),
                      tooltip: 'Close player',
                      onPressed: () =>
                          context.read<AudioPlayerBloc>().add(StopPlaybackEvent()),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Thin progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value:            state.progress,
                    backgroundColor:  AppColors.divider,
                    valueColor: const AlwaysStoppedAnimation(AppColors.neonGreen),
                    minHeight:        2.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
