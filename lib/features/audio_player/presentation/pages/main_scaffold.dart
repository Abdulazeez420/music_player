import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/floating_player_service.dart';
import '../../../../core/services/pip_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../bloc/audio_player_bloc.dart';
import '../widgets/waveform_progress_bar.dart';
import '../widgets/dynamic_island_bar.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_widgets.dart';
import 'home_page.dart';
import 'library_page.dart';
import 'search_page.dart';

/// Root scaffold — houses BottomNavigationBar, all pages via [IndexedStack],
/// the persistent [MiniPlayer], the [DynamicIslandBar] overlay, and Android
/// Picture-in-Picture support via [PipService].
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _overlayPermissionRequested = false;

  static const _pages = <Widget>[
    HomePage(),
    SearchPage(),
    LibraryPage(),
  ];

  @override
  void initState() {
    super.initState();
    PipService.instance.init();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _requestBatteryOptimizationExemption());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Show the overlay when the app is backgrounded while a song is playing.
  // Hide it immediately when the app comes back to the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || !Platform.isAndroid) return;
    final playerState = context.read<AudioPlayerBloc>().state;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (playerState is AudioPlayerReady && playerState.isPlaying) {
        unawaited(FloatingPlayerService.instance.show(
          title:     playerState.currentSong.title,
          artist:    playerState.currentSong.artist,
          isPlaying: true,
        ));
      }
    } else if (state == AppLifecycleState.resumed) {
      unawaited(FloatingPlayerService.instance.hide());
      // Reset so the overlay-permission flow re-runs after the user returns
      // from the "Allow restricted settings" → App Details screen. Without
      // this the Manage Overlay page is never opened on the second prompt.
      _overlayPermissionRequested = false;
    }
  }

  /// Ask the user to exclude the app from battery optimisation once per
  /// install (Android-only). Required so the media foreground service keeps
  /// running when the screen is locked on aggressive OEM skins (MIUI, OneUI).
  Future<void> _requestBatteryOptimizationExemption() async {
    if (!Platform.isAndroid) return;
    if (await Permission.ignoreBatteryOptimizations.isGranted) return;
    await Permission.ignoreBatteryOptimizations.request();
  }

  /// Ask for SYSTEM_ALERT_WINDOW once on first play start (Android only).
  Future<void> _ensureOverlayPermission() async {
    if (!Platform.isAndroid || _overlayPermissionRequested) return;
    _overlayPermissionRequested = true;
    if (await FloatingPlayerService.instance.hasOverlayPermission()) return;

    if (mounted) {
      // Always show guidance. On sideloaded release builds the toggle on the
      // next screen may be grayed out ("Restricted settings") — the user must
      // open the 3-dot overflow menu and tap "Allow restricted settings" first,
      // then return to that page and toggle "Display over other apps" on.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enable "Display over other apps" on the next screen. '
            'If the toggle is grayed out, tap ⋮ → "Allow restricted settings", '
            'then come back and turn it on.',
          ),
          duration: Duration(seconds: 8),
        ),
      );
    }
    await FloatingPlayerService.instance.requestOverlayPermission();
  }

  @override
  Widget build(BuildContext context) {
    // BlocListener keeps PipService aware of the current playback state so
    // the native side can decide whether to enter PiP on home-button press.
    return BlocListener<AudioPlayerBloc, AudioPlayerState>(
      listenWhen: (previous, current) {
        if (previous.runtimeType != current.runtimeType) return true;
        if (previous is AudioPlayerReady && current is AudioPlayerReady) {
          return previous.isPlaying != current.isPlaying;
        }
        return false;
      },
      listener: (_, state) {
        PipService.instance.notifyIsPlaying(
          state is AudioPlayerReady && state.isPlaying,
        );
        // Request overlay permission the first time a song starts playing.
        if (state is AudioPlayerReady && Platform.isAndroid) {
          unawaited(_ensureOverlayPermission());
        }
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: PipService.instance.isInPipMode,
        builder: (context, isInPip, _) {
          // While in PiP window show a compact, single-screen player.
          if (isInPip) return const _PipNowPlayingView();
          return _buildMainUI(context);
        },
      ),
    );
  }

  Widget _buildMainUI(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppColors.background,
          body: IndexedStack(index: _index, children: _pages),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Mini-player: visible only when a song is loaded
              BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
                buildWhen: (prev, curr) =>
                    (prev is AudioPlayerReady) != (curr is AudioPlayerReady),
                builder: (_, state) => state is AudioPlayerReady
                    ? const MiniPlayer()
                    : const SizedBox.shrink(),
              ),
              NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                backgroundColor: AppColors.background,
                indicatorColor: AppColors.neonGreen.withOpacity(0.15),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined, color: AppColors.onSurfaceMid),
                    selectedIcon: Icon(Icons.home_rounded, color: AppColors.neonGreen),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.search_outlined, color: AppColors.onSurfaceMid),
                    selectedIcon: Icon(Icons.search_rounded, color: AppColors.neonGreen),
                    label: 'Search',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.library_music_outlined, color: AppColors.onSurfaceMid),
                    selectedIcon: Icon(Icons.library_music_rounded, color: AppColors.neonGreen),
                    label: 'Library',
                  ),
                ],
              ),
            ],
          ),
        ),
        // Dynamic Island bar — floats above the scaffold below the status bar.
        // The DynamicIslandBar hides itself when no song is loaded.
        Positioned(
          top: topPad + 6,
          left: 0,
          right: 0,
          child: const Center(child: DynamicIslandBar()),
        ),
      ],
    );
  }
}

// ── Compact PiP window view ───────────────────────────────────────────────

/// Shown only when the app is running inside an Android PiP window.
/// Landscape 16 : 9 layout: album art | title/artist | play | next.
class _PipNowPlayingView extends StatelessWidget {
  const _PipNowPlayingView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AudioPlayerBloc, AudioPlayerState>(
      buildWhen: (previous, current) {
        if (previous.runtimeType != current.runtimeType) return true;
        if (previous is AudioPlayerReady && current is AudioPlayerReady) {
          return previous.currentSong.id != current.currentSong.id ||
              previous.isPlaying != current.isPlaying ||
              previous.isLoading != current.isLoading ||
              previous.isBuffering != current.isBuffering;
        }
        return false;
      },
      builder: (context, state) {
        if (state is! AudioPlayerReady) {
          return const ColoredBox(color: Colors.black);
        }
        final bloc = context.read<AudioPlayerBloc>();
        final song = state.currentSong;
        return ColoredBox(
          color: Colors.black,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    AlbumArtWidget(song: song, size: 40, borderRadius: 6),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.onSurfaceMid,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => bloc.add(
                        state.isPlaying ? PausePlaybackEvent() : ResumePlaybackEvent(),
                      ),
                      child: Icon(
                        state.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: AppColors.neonGreen,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => bloc.add(SkipToNextEvent()),
                      child: const Icon(
                        Icons.skip_next_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _PipProgressBar(songId: song.id),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PipProgressBar extends StatelessWidget {
  final String songId;

  const _PipProgressBar({required this.songId});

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
        if (state is! AudioPlayerReady) {
          return const SizedBox.shrink();
        }

        return WaveformProgressBar(
          progress: state.progress,
          seed:     songId.hashCode,
          height:   18,
          onSeek: (value) {
            final target = Duration(
              milliseconds: (state.duration.inMilliseconds * value).round(),
            );
            context.read<AudioPlayerBloc>().add(SeekToEvent(target));
          },
        );
      },
    );
  }
}
