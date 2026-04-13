import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../../core/constants/app_colors.dart';
import '../bloc/audio_player_bloc.dart';
import '../cubit/library_cubit.dart';
import '../widgets/song_widgets.dart';
import 'now_playing_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with SingleTickerProviderStateMixin {
  final _controller  = TextEditingController();
  final _stt         = SpeechToText();
  Timer? _debounce;

  bool _sttReady     = false;
  bool _listening    = false;
  String _voiceHint  = 'Listening…';

  // Pulse animation controller for the mic button while listening
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.92,
      upperBound: 1.08,
    );
    _initStt();
  }

  Future<void> _initStt() async {
    final ready = await _stt.initialize(
      onError: (_) => _stopListening(),
      onStatus: (status) {
        if (status == SpeechToText.doneStatus ||
            status == SpeechToText.notListeningStatus) {
          _stopListening();
        }
      },
    );
    if (mounted) setState(() => _sttReady = ready);
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      _stopListening();
      return;
    }
    if (!_sttReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Speech recognition not available on this device.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    setState(() {
      _listening  = true;
      _voiceHint  = 'Listening…';
    });
    _pulseCtrl.repeat(reverse: true);

    await _stt.listen(
      onResult: (result) {
        final words = result.recognizedWords;
        setState(() {
          _controller.text = words;
          _controller.selection =
              TextSelection.fromPosition(TextPosition(offset: words.length));
          _voiceHint = words.isEmpty ? 'Listening…' : words;
        });
        if (result.finalResult && words.isNotEmpty) {
          _stopListening();
          _search(words);
        }
      },
      listenFor:      const Duration(seconds: 15),
      pauseFor:       const Duration(seconds: 4),
      localeId:       'en_US',
      listenOptions:  SpeechListenOptions(
        partialResults:      true,
        cancelOnError:       true,
        listenMode:          ListenMode.dictation,
      ),
    );
  }

  void _stopListening() {
    _stt.stop();
    _pulseCtrl.stop();
    _pulseCtrl.value = 1.0;
    if (mounted) setState(() => _listening = false);
  }

  @override
  void dispose() {
    _controller.dispose();
    _debounce?.cancel();
    _pulseCtrl.dispose();
    _stt.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller:      _controller,
                autofocus:       false,
                style: const TextStyle(color: AppColors.onSurface),
                cursorColor:     AppColors.neonGreen,
                textInputAction: TextInputAction.search,
                onSubmitted:     _search,
                decoration: InputDecoration(
                  hintText:  _listening ? _voiceHint : 'Songs, artists, albums…',
                  hintStyle: TextStyle(
                    color: _listening
                        ? AppColors.neonGreen.withOpacity(0.9)
                        : AppColors.onSurfaceDim,
                    fontStyle:
                        _listening ? FontStyle.italic : FontStyle.normal,
                  ),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.onSurfaceMid),
                  suffixIcon: _buildSuffixIcon(),
                  filled:    true,
                  fillColor: _listening
                      ? AppColors.neonGreen.withOpacity(0.07)
                      : AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:  BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: _listening
                        ? BorderSide(
                            color: AppColors.neonGreen.withOpacity(0.5),
                            width: 1.2)
                        : BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _listening
                          ? AppColors.neonGreen
                          : AppColors.neonGreen.withOpacity(0.5),
                      width: 1.5,
                    ),
                  ),
                ),
                onChanged: (v) {
                  setState(() {});
                  _debounce?.cancel();
                  if (v.trim().isEmpty) {
                    context.read<LibraryCubit>().searchRemote('');
                  } else {
                    _debounce = Timer(
                      const Duration(milliseconds: 400),
                      () => _search(v),
                    );
                  }
                },
              ),
            ),
            Expanded(
              child: BlocBuilder<LibraryCubit, LibraryState>(
                builder: (context, state) {
                  if (state is! LibraryLoaded) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.neonGreen),
                    );
                  }

                  if (state.isSearching) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.neonGreen),
                    );
                  }

                  if (_controller.text.isEmpty) {
                    return _EmptySearch();
                  }

                  if (state.searchResults.isEmpty) {
                    return const Center(
                      child: Text(
                        'No results found.',
                        style:
                            TextStyle(color: AppColors.onSurfaceMid),
                      ),
                    );
                  }

                  return ListView.builder(
                    physics:   const BouncingScrollPhysics(),
                    itemCount: state.searchResults.length,
                    itemBuilder: (context, i) {
                      final song = state.searchResults[i];
                      return BlocBuilder<AudioPlayerBloc,
                          AudioPlayerState>(
                        buildWhen: (previous, current) {
                          if (previous.runtimeType != current.runtimeType) {
                            return true;
                          }
                          if (previous is AudioPlayerReady &&
                              current is AudioPlayerReady) {
                            final wasCurrent = previous.currentSong.id == song.id;
                            final isCurrent = current.currentSong.id == song.id;
                            return wasCurrent != isCurrent ||
                                (isCurrent &&
                                    previous.isPlaying != current.isPlaying);
                          }
                          return false;
                        },
                        builder: (ctx, ps) {
                          final playing = ps is AudioPlayerReady &&
                              ps.currentSong.id == song.id &&
                              ps.isPlaying;
                          return SongListTile(
                            song:      song,
                            isPlaying: playing,
                            onTap: () {
                              context.read<AudioPlayerBloc>().add(
                                    PlaySongEvent(
                                      song:  song,
                                      queue: state.searchResults,
                                    ),
                                  );
                              Navigator.of(context)
                                  .push(NowPlayingPage.route(song));
                            },
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Widget _buildSuffixIcon() {
    // Show clear button when there is text and not listening
    if (_controller.text.isNotEmpty && !_listening) {
      return IconButton(
        icon: const Icon(Icons.clear, color: AppColors.onSurfaceMid),
        onPressed: () {
          _controller.clear();
          context.read<LibraryCubit>().searchRemote('');
          setState(() {});
        },
      );
    }

    // Mic button — pulsates while listening
    return ScaleTransition(
      scale: _pulseCtrl,
      child: IconButton(
        tooltip: _listening ? 'Stop listening' : 'Voice search',
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _listening
              ? const Icon(
                  Icons.mic_rounded,
                  key:   ValueKey('mic_on'),
                  color: AppColors.neonGreen,
                )
              : Icon(
                  Icons.mic_none_rounded,
                  key:   const ValueKey('mic_off'),
                  color: _sttReady
                      ? AppColors.onSurfaceMid
                      : AppColors.onSurfaceDim,
                ),
        ),
        onPressed: _toggleListening,
      ),
    );
  }

  void _search(String query) {
    if (query.trim().isEmpty) return;
    context.read<LibraryCubit>().searchRemote(query.trim());
  }

  /// Called from the genre grid inside [_EmptySearch].
  void searchGenre(String genre) {
    _controller.text = genre;
    setState(() {});
    context.read<LibraryCubit>().searchRemote(genre);
  }
}

// ── Empty state / genre grid ──────────────────────────────────────────────

class _EmptySearch extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const genres = [
      ('Pop',        Icons.music_note_rounded),
      ('Hip-Hop',    Icons.headphones_rounded),
      ('Electronic', Icons.electric_bolt_rounded),
      ('Classical',  Icons.piano_rounded),
      ('Jazz',       Icons.queue_music_rounded),
      ('Rock',       Icons.audiotrack_rounded),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Browse Categories',
              style: TextStyle(
                  color:      AppColors.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize:   16)),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.count(
              crossAxisCount:   2,
              mainAxisSpacing:  10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.4,
              physics:          const NeverScrollableScrollPhysics(),
              children: genres.map((g) {
                final seed = g.$1.hashCode;
                final hue  = (seed % 360).toDouble();
                return GestureDetector(
                  onTap: () {
                    final s = context
                        .findAncestorStateOfType<_SearchPageState>();
                    s?.searchGenre(g.$1);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          HSLColor.fromAHSL(
                                  1, hue, 0.7, 0.3)
                              .toColor(),
                          HSLColor.fromAHSL(
                                  1, (hue + 30) % 360, 0.5, 0.2)
                              .toColor(),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Icon(g.$2, color: Colors.white70, size: 20),
                          const SizedBox(width: 8),
                          Text(g.$1,
                              style: const TextStyle(
                                  color:      Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

