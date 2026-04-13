import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/services/pip_service.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../domain/entities/repeat_mode.dart';
import '../../domain/entities/song.dart';
import '../bloc/audio_player_bloc.dart';
import '../widgets/song_widgets.dart';
import '../widgets/waveform_progress_bar.dart';

class NowPlayingPage extends StatefulWidget {
  final Song initialSong;
  const NowPlayingPage({super.key, required this.initialSong});

  /// Slide-up modal route with the album art Hero pre-configured.
  static Route<void> route(Song song) => PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => NowPlayingPage(initialSong: song),
        transitionsBuilder: (_, animation, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end:   Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 400),
      );

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  @override
  void initState() {
    super.initState();
    PipService.instance.isInPipMode.addListener(_onPipChanged);
  }

  @override
  void dispose() {
    PipService.instance.isInPipMode.removeListener(_onPipChanged);
    super.dispose();
  }

  void _onPipChanged() {
    if (PipService.instance.isInPipMode.value && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reactively guard against PiP mode: ValueListenableBuilder rebuilds this
    // widget in the same frame that isInPipMode flips, so the constrained PiP
    // layout is never passed to _NowPlayingBody (which would overflow).
    return ValueListenableBuilder<bool>(
      valueListenable: PipService.instance.isInPipMode,
      builder: (context, isInPip, _) {
        if (isInPip) return const Scaffold(backgroundColor: Colors.black);

        return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
          buildWhen: (previous, current) {
            if (previous.runtimeType != current.runtimeType) return true;
            if (previous is AudioPlayerReady && current is AudioPlayerReady) {
              return previous.currentSong.id != current.currentSong.id ||
                  previous.isPlaying != current.isPlaying ||
                  previous.isLoading != current.isLoading ||
                  previous.isBuffering != current.isBuffering ||
                  previous.isShuffled != current.isShuffled ||
                  previous.repeatMode != current.repeatMode;
            }
            return false;
          },
          builder: (context, state) {
            final ready = state is AudioPlayerReady ? state : null;
            final song  = ready?.currentSong ?? widget.initialSong;

            return Scaffold(
              backgroundColor: AppColors.background,
              body: _NowPlayingBody(song: song, state: ready),
            );
          },
        );
      },
    );
  }
}

// ── Body ─────────────────────────────────────────────────────────────────

class _NowPlayingBody extends StatelessWidget {
  final Song             song;
  final AudioPlayerReady? state;

  const _NowPlayingBody({required this.song, required this.state});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Blurred album-art background tint
        Positioned.fill(
          child: _BackgroundBlur(song: song),
        ),
        SafeArea(
          child: Column(
            children: [
              _TopBar(song: song),
              // ── Hero album art ────────────────────────────────────────
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Hero(
                      tag: 'albumArt-${song.id}',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve:    Curves.easeOut,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color:       AppColors.neonGreen.withOpacity(
                                (state?.isPlaying ?? false) ? 0.30 : 0.08,
                              ),
                              blurRadius:  40,
                              spreadRadius: 6,
                              offset:      const Offset(0, 16),
                            ),
                          ],
                        ),
                        child: AlbumArtWidget(
                          song:         song,
                          size:         double.infinity,
                          borderRadius: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // ── Metadata + Controls ───────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    _SongMeta(song: song, state: state),
                    const SizedBox(height: 24),
                    _ProgressSection(song: song),
                    const SizedBox(height: 24),
                    _Controls(state: state),
                    const SizedBox(height: 36),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Background blur ───────────────────────────────────────────────────────

class _BackgroundBlur extends StatelessWidget {
  final Song song;
  const _BackgroundBlur({required this.song});

  @override
  Widget build(BuildContext context) {
    // Base gradient that complements whatever album art colour is present
    final seed = song.title.hashCode.abs();
    final hue  = (seed % 360).toDouble();
    final c1   = HSLColor.fromAHSL(1.0, hue,            0.60, 0.15).toColor();
    final c2   = HSLColor.fromAHSL(1.0, (hue + 60) % 360, 0.40, 0.08).toColor();

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment.topCenter,
          end:    Alignment.bottomCenter,
          colors: [c1, c2, AppColors.background],
          stops:  const [0.0, 0.4, 0.8],
        ),
      ),
    );
  }
}

// ── Top bar ───────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final Song song;
  const _TopBar({required this.song});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                size: 32, color: AppColors.onSurface),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Column(
              children: [
                const Text('NOW PLAYING',
                    style: AppTextStyles.labelSmall),
                const SizedBox(height: 2),
                Text(
                  song.album,
                  maxLines:  1,
                  overflow:  TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AppColors.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize:  13),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded,
                color: AppColors.onSurfaceMid),
            onPressed: () => _showOptionsSheet(context, song),
          ),
        ],
      ),
    );
  }
}

// ── Song metadata row ─────────────────────────────────────────────────────

class _SongMeta extends StatelessWidget {
  final Song             song;
  final AudioPlayerReady? state;
  const _SongMeta({required this.song, required this.state});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                maxLines:  2,
                overflow:  TextOverflow.ellipsis,
                style: AppTextStyles.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium,
              ),
            ],
          ),
        ),
        // Source badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color:        (song.source == SongSource.remote
                    ? AppColors.neonGreen
                    : AppColors.cardSurface)
                .withOpacity(0.2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: song.source == SongSource.remote
                  ? AppColors.neonGreen.withOpacity(0.6)
                  : AppColors.glassBorder,
            ),
          ),
          child: Text(
            song.source == SongSource.remote ? 'Streaming' : 'Local',
            style: TextStyle(
              color:    song.source == SongSource.remote
                  ? AppColors.neonGreen
                  : AppColors.onSurfaceMid,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Progress section ──────────────────────────────────────────────────────

class _ProgressSection extends StatelessWidget {
  final Song             song;
  const _ProgressSection({required this.song});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      buildWhen: (previous, current) {
        if (previous.runtimeType != current.runtimeType) return true;
        if (previous is AudioPlayerReady && current is AudioPlayerReady) {
          return previous.currentSong.id != current.currentSong.id ||
              previous.position != current.position ||
              previous.duration != current.duration;
        }
        return false;
      },
      builder: (context, state) {
        final ready = state is AudioPlayerReady ? state : null;
        final progress = ready?.progress ?? 0.0;
        final position = ready?.position ?? Duration.zero;
        final duration = ready?.duration ?? song.duration;

        return Column(
          children: [
            WaveformProgressBar(
              progress: progress,
              seed:     song.id.hashCode,
              onSeek:   (value) {
                final target = Duration(
                  milliseconds: (duration.inMilliseconds * value).round(),
                );
                context.read<AudioPlayerBloc>().add(SeekToEvent(target));
              },
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(DurationFormatter.format(position),
                    style: AppTextStyles.labelSmall),
                Text(DurationFormatter.format(duration),
                    style: AppTextStyles.labelSmall),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ── Transport Controls ────────────────────────────────────────────────────

class _Controls extends StatelessWidget {
  final AudioPlayerReady? state;
  const _Controls({required this.state});

  @override
  Widget build(BuildContext context) {
    final isPlaying   = state?.isPlaying   ?? false;
    final isLoading   = state?.isLoading   ?? false;
    final isBuffering = state?.isBuffering ?? false;
    final isShuffled  = state?.isShuffled  ?? false;
    final bloc        = context.read<AudioPlayerBloc>();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Shuffle
        IconButton(
          iconSize: 26,
          icon: Icon(
            Icons.shuffle_rounded,
            color: isShuffled ? AppColors.neonGreen : AppColors.onSurfaceDim,
          ),
          onPressed: () => bloc.add(ToggleShuffleEvent()),
        ),
        // Previous
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_previous_rounded,
              color: AppColors.onSurface),
          onPressed: () => bloc.add(SkipToPreviousEvent()),
        ),
        // Play / Pause
        _PlayPauseButton(
          isPlaying:   isPlaying,
          isLoading:   isLoading || isBuffering,
          onTap: () {
            if (isPlaying) {
              bloc.add(PausePlaybackEvent());
            } else {
              bloc.add(ResumePlaybackEvent());
            }
          },
        ),
        // Next
        IconButton(
          iconSize: 36,
          icon: const Icon(Icons.skip_next_rounded, color: AppColors.onSurface),
          onPressed: () => bloc.add(SkipToNextEvent()),
        ),
        // Repeat placeholder
        IconButton(
          iconSize: 26,
          icon: _repeatIcon(state?.repeatMode ?? RepeatMode.off),
          onPressed: () => bloc.add(ToggleRepeatEvent()),
        ),
      ],
    );
  }
}

Widget _repeatIcon(RepeatMode mode) {
  switch (mode) {
    case RepeatMode.off:
      return const Icon(Icons.repeat_rounded, color: AppColors.onSurfaceDim);
    case RepeatMode.all:
      return const Icon(Icons.repeat_rounded, color: AppColors.neonGreen);
    case RepeatMode.one:
      return const Icon(Icons.repeat_one_rounded, color: AppColors.neonGreen);
  }
}

// ── Options bottom sheet ──────────────────────────────────────────────────

void _showOptionsSheet(BuildContext context, Song song) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => _OptionsSheet(song: song),
  );
}

class _OptionsSheet extends StatefulWidget {
  final Song song;
  const _OptionsSheet({required this.song});

  @override
  State<_OptionsSheet> createState() => _OptionsSheetState();
}

class _OptionsSheetState extends State<_OptionsSheet> {
  bool _downloading = false;
  double _progress = 0;

  Future<void> _download() async {
    if (widget.song.source == SongSource.local) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This song is already saved locally.')),
      );
      return;
    }

    setState(() { _downloading = true; _progress = 0; });

    try {
      final dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      // Sanitise filename: remove characters not allowed in file names.
      final safe = widget.song.title
          .replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
      final savePath = '${dir.path}/$safe - ${widget.song.artist}.mp4';

      await Dio().download(
        widget.song.audioUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() => _progress = received / total);
          }
        },
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Download complete!'),
          backgroundColor: AppColors.neonGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _downloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Download failed: ${e.toString()}'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.onSurfaceDim,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Song header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                AlbumArtWidget(song: widget.song, size: 48, borderRadius: 8),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      Text(widget.song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.onSurfaceMid, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.glassBorder, height: 1),
          // Download item
          if (_downloading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.downloading_rounded,
                          color: AppColors.neonGreen, size: 22),
                      const SizedBox(width: 14),
                      Text(
                        'Downloading… ${(_progress * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 14),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _progress,
                    color: AppColors.neonGreen,
                    backgroundColor: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            )
          else
            ListTile(
              leading: const Icon(Icons.cloud_download_outlined,
                  color: AppColors.neonGreen),
              title: Text(
                widget.song.source == SongSource.local
                    ? 'Already downloaded'
                    : 'Download',
                style: TextStyle(
                  color: widget.song.source == SongSource.local
                      ? AppColors.onSurfaceDim
                      : Colors.white,
                ),
              ),
              onTap: widget.song.source == SongSource.local ? null : _download,
            ),
          ListTile(
            leading: const Icon(Icons.queue_music_rounded,
                color: AppColors.onSurfaceMid),
            title: const Text('View queue',
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: Colors.transparent,
                isScrollControlled: true,
                builder: (_) =>
                    BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                  buildWhen: (previous, current) {
                    if (previous.runtimeType != current.runtimeType) {
                      return true;
                    }
                    if (previous is AudioPlayerReady &&
                        current is AudioPlayerReady) {
                      return previous.currentSong.id != current.currentSong.id ||
                          previous.currentIndex != current.currentIndex ||
                          previous.queue != current.queue;
                    }
                    return false;
                  },
                  builder: (ctx, state) {
                    if (state is! AudioPlayerReady) {
                      return const SizedBox.shrink();
                    }
                    return _QueueSheet(state: state);
                  },
                ),
              );
            },
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }
}

// ── Queue sheet ───────────────────────────────────────────────────────────

class _QueueSheet extends StatelessWidget {
  final AudioPlayerReady state;
  const _QueueSheet({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.onSurfaceDim,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Up Next',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16)),
          ),
          const Divider(color: AppColors.glassBorder, height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: state.queue.length,
              itemBuilder: (_, i) {
                final song = state.queue[i];
                final isCurrent = i == state.currentIndex;
                return ListTile(
                  selected: isCurrent,
                  selectedTileColor: AppColors.neonGreen.withOpacity(0.08),
                  leading: AlbumArtWidget(
                      song: song, size: 40, borderRadius: 6),
                  title: Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent
                          ? AppColors.neonGreen
                          : Colors.white,
                      fontWeight: isCurrent
                          ? FontWeight.w700
                          : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.onSurfaceMid, fontSize: 11),
                  ),
                  trailing: isCurrent
                      ? const Icon(Icons.equalizer_rounded,
                          color: AppColors.neonGreen, size: 18)
                      : null,
                  onTap: () {
                    context
                        .read<AudioPlayerBloc>()
                        .add(PlaySongEvent(song: song, queue: state.queue));
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────

class _PlayPauseButton extends StatelessWidget {
  final bool       isPlaying;
  final bool       isLoading;
  final VoidCallback onTap;

  const _PlayPauseButton({
    required this.isPlaying,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width:  70,
        height: 70,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.neonGreen,
          boxShadow: [
            BoxShadow(
              color:       AppColors.neonGreen.withOpacity(0.5),
              blurRadius:  20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: isLoading
            ? const Padding(
                padding: EdgeInsets.all(22),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color:       Colors.black,
                ),
              )
            : Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size:  36,
                color: Colors.black,
              ),
      ),
    );
  }
}
