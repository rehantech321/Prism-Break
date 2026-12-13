import 'dart:math';

import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(fadeRoute<void>(const HomeScreen()));
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: PB.bgGradient),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final titleT = ((t - 0.45) / 0.3).clamp(0.0, 1.0);
            final e = Curves.easeOutBack.transform(titleT);
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _SplashPainter(t)),
                ),
                Center(
                  child: Opacity(
                    opacity: titleT.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.7 + 0.3 * e,
                      child: _ShimmerTitle(t: t),
                    ),
                  ),
                ),
                Positioned(
                  left: 48,
                  right: 48,
                  bottom: 64,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          height: 4,
                          color: Colors.white.withValues(alpha: 0.12),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: Curves.easeInOut.transform(t),
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient:
                                    LinearGradient(colors: [PB.cyan, PB.violet]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text('LOADING',
                          style: PB.label(11, c: Colors.white38)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ShimmerTitle extends StatelessWidget {
  const _ShimmerTitle({required this.t});
  final double t;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final sweep = ((t - 0.6) / 0.35).clamp(0.0, 1.0);
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [Colors.white, Colors.white],
      ).createShader(rect),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('PRISM',
                  style: PB.title(w * 0.165).copyWith(
                    shadows: [
                      Shadow(
                          color: PB.cyan.withValues(alpha: 0.65),
                          blurRadius: 26),
                    ],
                  )),
              Text('BREAK',
                  style: PB.title(w * 0.165).copyWith(
                    color: PB.cyan,
                    shadows: [
                      Shadow(
                          color: PB.violet.withValues(alpha: 0.75),
                          blurRadius: 26),
                    ],
                  )),
            ],
          ),
          if (sweep > 0 && sweep < 1)
            Positioned(
              left: -w + sweep * 2 * w,
              child: Transform.rotate(
                angle: 0.32,
                child: Container(
                  width: w * 0.22,
                  height: w * 0.9,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: 0.55),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SplashPainter extends CustomPainter {
  _SplashPainter(this.t);
  final double t;

  static final Paint _p = Paint();
  static final Paint _glow = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
  static const int cols = 7;
  static const int rows = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = 1 - ((t - 0.5) / 0.3).clamp(0.0, 1.0);
    if (fade <= 0) return;

    final wallW = size.width * 0.88;
    final bw = wallW / cols;
    final bh = bw * 0.46;
    final left = (size.width - wallW) / 2;
    final top = size.height * 0.3;

    final travel = (t / 0.52).clamp(0.0, 1.0);
    final bx = -30 + (size.width + 60) * travel;
    final by = top + rows * bh * 0.5 + sin(t * 5.4 * pi) * size.height * 0.1;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final cx = left + c * bw + bw / 2;
        final cy = top + r * bh + bh / 2;
        final color = PB.rowColor(r * 2 + c % 2);
        final prog = ((bx - cx) / (size.width * 0.22)).clamp(0.0, 1.4);
        if (prog <= 0) {
          _p
            ..shader = null
            ..color = color.withValues(alpha: 0.95 * fade);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(cx, cy), width: bw - 3, height: bh - 3),
              const Radius.circular(6),
            ),
            _p,
          );
          _p.color = Colors.white.withValues(alpha: 0.35 * fade);
          canvas.drawRect(
            Rect.fromLTWH(cx - bw / 2 + 3, cy - bh / 2 + 2, bw - 6, 2),
            _p,
          );
        } else if (prog < 1.4) {
          final f = (1 - prog / 1.4).clamp(0.0, 1.0);
          for (var i = 0; i < 4; i++) {
            final a = (i * 1.7 + r + c) % 6.28;
            final d = prog * 44;
            final sx = cx + cos(a) * d;
            final sy = cy + sin(a) * d + prog * prog * 36;
            _p
              ..shader = null
              ..color = color.withValues(alpha: f * fade);
            canvas.save();
            canvas.translate(sx, sy);
            canvas.rotate(prog * 3 + i);
            canvas.drawRect(
                Rect.fromLTWH(-bh * 0.2, -bh * 0.2, bh * 0.4, bh * 0.32), _p);
            canvas.restore();
          }
        }
      }
    }

    if (travel < 1) {
      _glow.color = PB.cyan.withValues(alpha: 0.6 * fade);
      canvas.drawCircle(Offset(bx, by), 18, _glow);
      _p
        ..shader = null
        ..color = Colors.white.withValues(alpha: fade);
      canvas.drawCircle(Offset(bx, by), 9, _p);
    }
  }

  @override
  bool shouldRepaint(_SplashPainter old) => old.t != t;
}
