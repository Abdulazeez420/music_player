import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/song.dart';
import '../bloc/audio_player_bloc.dart';
import '../pages/now_playing_page.dart';
import 'song_widgets.dart';

/// A Spotify-style floating pill that sits below the status bar.
///
/// • **Compact** (visible by default) — tiny album thumbnail + animated
///   waveform bars while playing, or a music-note icon when paused.
/// • **Expanded** (tap to reveal) — album art + title/artist + prev/play/next
///   controls.  Auto-collapses after 5 s.  Second tap navigates to NowPlaying.
///
/// Returns [SizedBox.shrink] when no song is loaded so it takes no space.
class DynamicIslandBar extends StatefulWidget {
  const DynamicIslandBar({super.key});

  @override
  State<DynamicIslandBar> createState() => _DynamicIslandBarState();
}

class _DynamicIslandBarState extends State<DynamicIslandBar>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  void _onTap(BuildContext context, AudioPlayerReady state) {
    if (_expanded) {
      // Second tap → open full NowPlayingPage
      setState(() => _expanded = false);
      Navigator.of(context).push(NowPlayingPage.route(state.currentSong));
    } else {
      setState(() => _expanded = true);
      // Auto-collapse after 5 s
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) setState(() => _expanded = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      buildWhen: (prev, curr) {
        if (prev.runtimeType != curr.runtimeType) return true;
        if (curr is AudioPlayerReady && prev is AudioPlayerReady) {
          return prev.currentSong.id != curr.currentSong.id ||
              prev.isPlaying != curr.isPlaying;
        }
        return false;
      },
      builder: (context, state) {
        if (state is! AudioPlayerReady) return const SizedBox.shrink();

        final screenW = MediaQuery.of(context).size.width;

        return GestureDetector(
          onTap: () => _onTap(context, state),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOutCubic,
            width: _expanded ? math.min(screenW - 32.0, 380.0) : 130.0,
            height: _expanded ? 68.0 : 36.0,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: const Color(0xF2090909),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(
                color: AppColors.neonGreen.withOpacity(0.28),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.neonGreen.withOpacity(0.14),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 160) {
                  return _ExpandedContent(
                      song: state.currentSong, state: state);
                }
                return _CompactContent(
                  song: state.currentSong,
                  isPlaying: state.isPlaying,
                  waveCtrl: _waveCtrl,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

// ── Compact island ────────────────────────────────────────────────────────

class _CompactContent extends StatelessWidget {
  final Song song;
  final bool isPlaying;
  final AnimationController waveCtrl;

  const _CompactContent({
    required this.song,
    required this.isPlaying,
    required this.waveCtrl,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          AlbumArtWidget(song: song, size: 22, borderRadius: 4),
          const SizedBox(width: 8),
          isPlaying
              ? _WaveformBars(ctrl: waveCtrl)
              : const Icon(
                  Icons.music_note_rounded,
                  size: 14,
                  color: AppColors.neonGreen,
                ),
        ],
      ),
    );
  }
}

// ── Expanded island ───────────────────────────────────────────────────────

class _ExpandedContent extends StatelessWidget {
  final Song song;
  final AudioPlayerReady state;

  const _ExpandedContent({required this.song, required this.state});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AudioPlayerBloc>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          AlbumArtWidget(song: song, size: 46, borderRadius: 8),
          const SizedBox(width: 10),
          // Title + artist
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.onSurfaceMid,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          // Controls
          _IslandBtn(
            icon: Icons.skip_previous_rounded,
            onTap: () => bloc.add(SkipToPreviousEvent()),
          ),
          _IslandBtn(
            icon: state.isPlaying
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            onTap: () => bloc.add(
              state.isPlaying ? PausePlaybackEvent() : ResumePlaybackEvent(),
            ),
            color: AppColors.neonGreen,
            size: 26,
          ),
          _IslandBtn(
            icon: Icons.skip_next_rounded,
            onTap: () => bloc.add(SkipToNextEvent()),
          ),
        ],
      ),
    );
  }
}

// ── Small icon button ─────────────────────────────────────────────────────

class _IslandBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;

  const _IslandBtn({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
        child: Icon(icon, size: size, color: color),
      ),
    );
  }
}

// ── Animated waveform bars ────────────────────────────────────────────────

class _WaveformBars extends StatelessWidget {
  final AnimationController ctrl;
  const _WaveformBars({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, __) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: List.generate(4, (i) {
          final t = (ctrl.value + i / 4.0) % 1.0;
          final h = 4.0 + 8.0 * (math.sin(t * 2 * math.pi) * 0.5 + 0.5);
          return Container(
            width: 2.5,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: AppColors.neonGreen,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
