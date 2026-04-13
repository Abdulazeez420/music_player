import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../bloc/audio_player_bloc.dart';
import '../cubit/library_cubit.dart';
import '../../domain/entities/song.dart';
import '../widgets/song_widgets.dart';
import 'now_playing_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryCubit, LibraryState>(
      builder: (context, state) {
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildSliverAppBar(context),
            if (state is LibraryLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.neonGreen),
                ),
              )
            else if (state is LibraryError)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 48, color: AppColors.error),
                      const SizedBox(height: 12),
                      Text(state.message,
                          style: AppTextStyles.bodyMedium,
                          textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () =>
                            context.read<LibraryCubit>().loadLibrary(),
                        child: const Text('Retry',
                            style: TextStyle(color: AppColors.neonGreen)),
                      ),
                    ],
                  ),
                ),
              )
            else if (state is LibraryLoaded) ...[
              _buildRemoteSection(context, state),
              _buildLocalSection(context, state),
            ],
          ],
        );
      },
    );
  }

  // ── Sliver App Bar ───────────────────────────────────────────────────────
  SliverAppBar _buildSliverAppBar(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good Morning'
        : hour < 18
            ? 'Good Afternoon'
            : 'Good Evening';

    return SliverAppBar(
      expandedHeight:     260,
      floating:           false,
      pinned:             true,
      stretch:            true,
      backgroundColor:    Colors.transparent,
      elevation:          0,
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        titlePadding: const EdgeInsets.only(left: 18, bottom: 14),
        title: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Text(
              'Sungs Spot',
              style: AppTextStyles.titleLarge.copyWith(
                shadows: [
                  const Shadow(
                    blurRadius: 8,
                    color:      Colors.black54,
                    offset:     Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Base gradient – Spotify green → midnight
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end:   Alignment.bottomLeft,
                  colors: [
                    Color(0xFF1DB954),
                    Color(0xFF14813C),
                    Color(0xFF0A0A0A),
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
            // Glassmorphism fade at the bottom
            Positioned(
              bottom: 0, left: 0, right: 0,
              child: Container(
                height: 100,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin:  Alignment.topCenter,
                    end:    Alignment.bottomCenter,
                    colors: [Colors.transparent, AppColors.background],
                  ),
                ),
              ),
            ),
            // Greeting text
            Positioned(
              left: 20, top: 72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(greeting,
                      style: AppTextStyles.displayLarge.copyWith(
                        shadows: [
                          const Shadow(
                            blurRadius: 16,
                            color:      Colors.black38,
                          ),
                        ],
                      )),
                  const SizedBox(height: 4),
                  const Text(
                    'What do you want to hear?',
                    style: TextStyle(
                      color:    Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Remote Section ───────────────────────────────────────────────────────
  Widget _buildRemoteSection(BuildContext context, LibraryLoaded state) {
    if (state.remoteSongs.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text('Trending Tamil Hits', style: AppTextStyles.sectionHeader),
            ),
            SizedBox(
              height: 208,
              child: ListView.builder(
                scrollDirection:  Axis.horizontal,
                padding:          const EdgeInsets.symmetric(horizontal: 16),
                physics:          const BouncingScrollPhysics(),
                itemCount:        state.remoteSongs.length,
                itemBuilder: (context, i) {
                  final song = state.remoteSongs[i];
                  return Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: SongCard(
                      song:  song,
                      onTap: () => _play(context, song, state.remoteSongs),
                    ),
                  );
                },
              ),
            ),
            // Featured 2-column quick-play grid (first 4 remote songs)
            if (state.remoteSongs.length >= 4) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text('Quick Picks', style: AppTextStyles.sectionHeader),
              ),
              _QuickPickGrid(songs: state.remoteSongs.take(4).toList()),
            ],
          ],
        ),
      ),
    );
  }

  // ── Local Section ────────────────────────────────────────────────────────
  Widget _buildLocalSection(BuildContext context, LibraryLoaded state) {
    if (state.localSongs.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.music_off, size: 48, color: AppColors.onSurfaceDim),
              const SizedBox(height: 12),
              const Text(
                'No local songs found.\nGrant storage permission to scan your library.',
                style: AppTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.neonGreen,
                  foregroundColor: Colors.black,
                  shape: const StadiumBorder(),
                ),
                onPressed: () =>
                    context.read<LibraryCubit>().refreshLocal(),
                icon:  const Icon(Icons.refresh),
                label: const Text('Scan Library'),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, i) {
          if (i == 0) {
            return const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text('Your Library', style: AppTextStyles.sectionHeader),
            );
          }
          final song = state.localSongs[i - 1];
          return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
            buildWhen: (p, c) =>
                (p is AudioPlayerReady) != (c is AudioPlayerReady) ||
                (c is AudioPlayerReady &&
                    (c.currentSong.id == song.id ||
                        (p is AudioPlayerReady &&
                            p.currentSong.id == song.id))),
            builder: (context, playerState) {
              final isPlaying = playerState is AudioPlayerReady &&
                  playerState.currentSong.id == song.id &&
                  playerState.isPlaying;
              return SongListTile(
                song:      song,
                isPlaying: isPlaying,
                onTap: () => _play(context, song, state.localSongs),
              );
            },
          );
        },
        childCount: state.localSongs.length + 1,
      ),
    );
  }

  void _play(BuildContext context, Song song, List<Song> queue) {
    context.read<AudioPlayerBloc>().add(
          PlaySongEvent(song: song, queue: queue),
        );
    Navigator.of(context).push(NowPlayingPage.route(song));
  }
}

// ── Quick Pick 2×2 Grid ──────────────────────────────────────────────────

class _QuickPickGrid extends StatelessWidget {
  final List<Song> songs;
  const _QuickPickGrid({required this.songs});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _row(context, songs[0], songs[1]),
          const SizedBox(height: 8),
          _row(context, songs[2], songs[3]),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Song a, Song b) {
    return Row(
      children: [
        Expanded(child: _cell(context, a)),
        const SizedBox(width: 8),
        Expanded(child: _cell(context, b)),
      ],
    );
  }

  Widget _cell(BuildContext context, Song song) {
    return GestureDetector(
      onTap: () {
        context.read<AudioPlayerBloc>().add(
              PlaySongEvent(song: song, queue: songs),
            );
        Navigator.of(context).push(NowPlayingPage.route(song));
      },
      child: Container(
        height:      56,
        decoration: BoxDecoration(
          color:        AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(8),
              ),
              child: SizedBox(
                width: 56, height: 56,
                child: AlbumArtWidget(song: song, size: 56, borderRadius: 0),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                song.title,
                maxLines:  2,
                overflow:  TextOverflow.ellipsis,
                style: const TextStyle(
                  color:      AppColors.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize:   12,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
