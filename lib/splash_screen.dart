import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app.dart';

/// Entry-point splash shown for 3 s before transitioning to the main app.
/// The icon is drawn in Flutter (no asset required) — same design as the
/// attached app icon: deep navy radial gradient, teal ripple rings,
/// orange location-pin with play arrow, and a white music note.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _ripple; // 0 → 1, used by ripple painter

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.55, curve: Curves.easeIn)),
    );

    _scale = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack)),
    );

    _ripple = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.3, 1.0, curve: Curves.easeOut)),
    );

    _ctrl.forward();

    // Navigate after 3 s
    Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 600),
          pageBuilder: (_, __, ___) => const SungsSpotApp(),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.3),
            radius: 1.6,
            colors: [
              Color(0xFF00C8E0), // bright cyan top
              Color(0xFF002240), // deep navy mid
              Color(0xFF000B18), // almost black bottom
            ],
            stops: [0.0, 0.48, 1.0],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),

            // ── Animated icon ────────────────────────────────────────────
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  child: SizedBox(
                    width: 200,
                    height: 200,
                    child: CustomPaint(
                      painter: _RipplePainter(_ripple.value),
                      child: Center(
                        child: Container(
                          width: 160,
                          height: 160,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(36),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF0090BB), Color(0xFF00405A)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00D4FF).withOpacity(0.45),
                                blurRadius: 40,
                                spreadRadius: 8,
                              ),
                            ],
                          ),
                          child: const _IconContent(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const Spacer(),

            // ── App name ─────────────────────────────────────────────────
            FadeTransition(
              opacity: _fade,
              child: const Padding(
                padding: EdgeInsets.only(bottom: 56),
                child: Column(
                  children: [
                    Text(
                      'Sungs Spot',
                      style: TextStyle(
                        color:          Colors.white,
                        fontSize:       30,
                        fontWeight:     FontWeight.w800,
                        letterSpacing:  2.0,
                        shadows: [
                          Shadow(
                            color:      Color(0xFF00D4FF),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Your music, everywhere',
                      style: TextStyle(
                        color:          Color(0xFF80E8FF),
                        fontSize:       13,
                        letterSpacing:  1.2,
                        fontWeight:     FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Icon content (music note + pin + play) ────────────────────────────────

class _IconContent extends StatelessWidget {
  const _IconContent();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Orange location pin with play arrow
        Positioned(
          bottom: 28,
          child: CustomPaint(
            size: const Size(68, 80),
            painter: _PinPainter(),
          ),
        ),
        // White music note
        Positioned(
          top: 18,
          right: 26,
          child: Transform.rotate(
            angle: math.pi / 12,
            child: const Icon(
              Icons.music_note_rounded,
              color: Colors.white,
              size: 52,
              shadows: [
                Shadow(
                  color:      Color(0xFF00D4FF),
                  blurRadius: 12,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Location pin with play icon ───────────────────────────────────────────

class _PinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // Orange glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFF9500).withOpacity(0.6),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
          center: Offset(cx, size.height * 0.35), radius: size.width * 0.7))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(
        Offset(cx, size.height * 0.35), size.width * 0.52, glowPaint);

    // Pin body
    final pinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFB700), Color(0xFFFF5800)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final pinPath = Path();
    final r = size.width * 0.46;
    final topY = size.height * 0.08;
    final centerY = topY + r;
    pinPath.addOval(
        Rect.fromCircle(center: Offset(cx, centerY), radius: r));
    // Tail
    pinPath.moveTo(cx - 10, centerY + r * 0.7);
    pinPath.quadraticBezierTo(cx, size.height + 2, cx + 10, centerY + r * 0.7);
    canvas.drawPath(pinPath, pinPaint);

    // Play arrow
    final playPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    const ps = 14.0;
    final py = centerY;
    final playPath = Path()
      ..moveTo(cx - ps * 0.5, py - ps * 0.7)
      ..lineTo(cx + ps * 0.8, py)
      ..lineTo(cx - ps * 0.5, py + ps * 0.7)
      ..close();
    canvas.drawPath(playPath, playPaint);
  }

  @override
  bool shouldRepaint(_PinPainter old) => false;
}

// ── Teal ripple rings ─────────────────────────────────────────────────────

class _RipplePainter extends CustomPainter {
  final double progress; // 0 → 1
  _RipplePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseRadius = 78.0;

    for (int i = 0; i < 3; i++) {
      final delay = i * 0.25;
      final t = ((progress - delay) / 0.75).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final radius = baseRadius + t * 46.0;
      final opacity = (1.0 - t) * 0.35;
      final paint = Paint()
        ..color = const Color(0xFF00D4FF).withOpacity(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.progress != progress;
}
