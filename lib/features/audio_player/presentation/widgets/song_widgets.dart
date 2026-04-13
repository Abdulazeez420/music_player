import 'dart:convert';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/song.dart';

/// Renders album art for both local (base64) and remote (http) songs.
/// Falls back to a gradient tile seeded on the song's title.
class AlbumArtWidget extends StatelessWidget {
  final Song   song;
  final double size;
  final double borderRadius;

  const AlbumArtWidget({
    super.key,
    required this.song,
    this.size         = 56,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width:  size,
        height: size,
        child:  _buildImage(),
      ),
    );
  }

  Widget _buildImage() {
    final uri = song.albumArtUri;
    if (uri == null || uri.isEmpty) return _placeholder();

    // Remote HTTPS image
    if (uri.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl:  uri,
        fit:       BoxFit.cover,
        width:     size,
        height:    size,
        errorWidget: (_, __, ___) => _placeholder(),
        placeholder: (_, __) => _shimmer(),
      );
    }

    // Local base64-encoded album art returned by the native layer
    try {
      final bytes = base64Decode(uri);
      return Image.memory(
        bytes,
        fit:    BoxFit.cover,
        width:  size,
        height: size,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } catch (_) {
      return _placeholder();
    }
  }

  Widget _shimmer() => Container(color: AppColors.cardSurface);

  Widget _placeholder() {
    // Deterministic gradient derived from the song title hash
    final seed   = song.title.hashCode.abs();
    final hue    = (seed % 360).toDouble();
    final color1 = HSLColor.fromAHSL(1.0, hue,       0.60, 0.25).toColor();
    final color2 = HSLColor.fromAHSL(1.0, (hue + 40) % 360, 0.50, 0.15).toColor();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment.topLeft,
          end:    Alignment.bottomRight,
          colors: [color1, color2],
        ),
      ),
      child: Center(
        child: Text(
          _initials(song.title),
          style: TextStyle(
            color:      Colors.white70,
            // Guard against double.infinity being passed as size
            fontSize:   (size.isFinite ? size * 0.35 : 24.0).clamp(10.0, 64.0),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  String _initials(String text) {
    final words = text.trim().split(RegExp(r'\s+'));
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return text.length >= 2
        ? text.substring(0, 2).toUpperCase()
        : text.toUpperCase();
  }
}

/// Compact horizontal card used in category shelves.
class SongCard extends StatelessWidget {
  final Song     song;
  final VoidCallback onTap;

  const SongCard({super.key, required this.song, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AlbumArtWidget(song: song, size: 150, borderRadius: 8),
            const SizedBox(height: 8),
            Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color:      AppColors.onSurface,
                fontSize:   14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              song.artist,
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
    );
  }
}

/// Row-style list tile for search results and the library page.
class SongListTile extends StatelessWidget {
  final Song       song;
  final VoidCallback onTap;
  final bool       isPlaying;

  const SongListTile({
    super.key,
    required this.song,
    required this.onTap,
    this.isPlaying = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap:         onTap,
      leading:       AlbumArtWidget(song: song, size: 52, borderRadius: 6),
      title: Text(
        song.title,
        maxLines:  1,
        overflow:  TextOverflow.ellipsis,
        style: TextStyle(
          color:      isPlaying ? AppColors.neonGreen : AppColors.onSurface,
          fontWeight: FontWeight.w600,
          fontSize:   14,
        ),
      ),
      subtitle: Text(
        song.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.onSurfaceMid, fontSize: 12),
      ),
      trailing: isPlaying
          ? const _PlayingIndicator()
          : const Icon(Icons.more_vert, color: AppColors.onSurfaceDim),
    );
  }
}

/// Animated three-bar "now playing" indicator.
class _PlayingIndicator extends StatefulWidget {
  const _PlayingIndicator();
  @override
  State<_PlayingIndicator> createState() => _PlayingIndicatorState();
}

class _PlayingIndicatorState extends State<_PlayingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          final phase = (i / 3) * 2 * pi;
          final h     = 8 + 8 * sin(_ctrl.value * 2 * pi + phase);
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            width:  3,
            height: h,
            decoration: BoxDecoration(
              color:        AppColors.neonGreen,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
