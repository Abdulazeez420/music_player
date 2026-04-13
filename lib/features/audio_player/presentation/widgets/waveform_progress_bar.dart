import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// Waveform-style interactive seek bar.
///
/// Draws [barCount] deterministic bars whose heights are seeded on [seed]
/// (typically `song.id.hashCode`) so the waveform looks unique per track.
/// Bars are coloured with [activeColor] up to the current playback [progress]
/// and [inactiveColor] beyond it.
class WaveformProgressBar extends StatefulWidget {
  final double         progress;  // 0.0 – 1.0
  final int            seed;
  final Color          activeColor;
  final Color          inactiveColor;
  final double         height;
  final ValueChanged<double> onSeek; // value is 0.0 – 1.0

  const WaveformProgressBar({
    super.key,
    required this.progress,
    required this.seed,
    required this.onSeek,
    this.activeColor   = AppColors.neonGreen,
    this.inactiveColor = const Color(0x44FFFFFF),
    this.height        = 56.0,
  });

  @override
  State<WaveformProgressBar> createState() => _WaveformProgressBarState();
}

class _WaveformProgressBarState extends State<WaveformProgressBar> {
  bool _isDragging = false;
  double _dragProgress = 0;

  double get _displayProgress =>
      _isDragging ? _dragProgress : widget.progress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _seek(details.globalPosition, context),
      onHorizontalDragStart: (_) => setState(() => _isDragging = true),
      onHorizontalDragUpdate: (d) {
        final box  = context.findRenderObject()! as RenderBox;
        final xRel = (box.globalToLocal(d.globalPosition).dx / box.size.width)
            .clamp(0.0, 1.0);
        setState(() => _dragProgress = xRel);
      },
      onHorizontalDragEnd: (_) {
        widget.onSeek(_dragProgress);
        setState(() => _isDragging = false);
      },
      child: CustomPaint(
        painter: _WaveformPainter(
          progress:      _displayProgress,
          seed:          widget.seed,
          activeColor:   widget.activeColor,
          inactiveColor: widget.inactiveColor,
          isDragging:    _isDragging,
        ),
        child: SizedBox(height: widget.height, width: double.infinity),
      ),
    );
  }

  void _seek(Offset globalPos, BuildContext ctx) {
    final box  = ctx.findRenderObject()! as RenderBox;
    final xRel = (box.globalToLocal(globalPos).dx / box.size.width)
        .clamp(0.0, 1.0);
    widget.onSeek(xRel);
  }
}

class _WaveformPainter extends CustomPainter {
  static const int   _barCount = 60;
  static const double _barW    = 3.0;
  static const double _gap     = 2.0;
  static const double _minH    = 4.0;

  final double  progress;
  final int     seed;
  final Color   activeColor;
  final Color   inactiveColor;
  final bool    isDragging;

  const _WaveformPainter({
    required this.progress,
    required this.seed,
    required this.activeColor,
    required this.inactiveColor,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rng      = Random(seed);
    final totalW   = _barCount * (_barW + _gap) - _gap;
    final startX   = (size.width - totalW) / 2;
    final midY     = size.height / 2;
    final progressX = startX + totalW * progress;

    // Thumb glow when dragging
    if (isDragging) {
      final glowPaint = Paint()
        ..color      = activeColor.withOpacity(0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(Offset(progressX, midY), 14, glowPaint);
    }

    for (int i = 0; i < _barCount; i++) {
      final maxH = _minH + rng.nextDouble() * (size.height - _minH * 2);
      final x    = startX + i * (_barW + _gap);
      final isActive = x + _barW <= progressX;
      final paint    = Paint()
        ..color = isActive ? activeColor : inactiveColor
        ..style = PaintingStyle.fill;

      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x + _barW / 2, midY),
          width:  _barW,
          height: maxH,
        ),
        const Radius.circular(_barW / 2),
      );
      canvas.drawRRect(rect, paint);
    }

    // Thumb dot
    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(progressX, midY), isDragging ? 7 : 5, thumbPaint);
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.progress    != progress ||
      old.isDragging  != isDragging ||
      old.seed        != seed;
}
