import 'dart:math';
import 'package:flutter/material.dart';

class PB {
  PB._();
  static const bg0 = Color(0xFF0A0E24);
  static const bg1 = Color(0xFF141A3A);
  static const panel = Color(0xFF1A2148);
  static const panel2 = Color(0xFF232C5C);

  static const red = Color(0xFFFF4D6D);
  static const orange = Color(0xFFFF9F1C);
  static const yellow = Color(0xFFFFD93D);
  static const green = Color(0xFF2ECC71);
  static const cyan = Color(0xFF38D5FF);
  static const blue = Color(0xFF3B82F6);
  static const violet = Color(0xFF8B5CF6);
  static const pink = Color(0xFFFF5CC6);
  static const gunmetal = Color(0xFF4A5068);

  static const rainbow = <Color>[
    red, orange, yellow, green, cyan, blue, violet, pink,
    red, orange, yellow, green,
  ];

  static Color rowColor(int r) => rainbow[r % rainbow.length];

  static const bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bg0, bg1],
  );

  static ThemeData theme() {
    final base = ColorScheme.fromSeed(
      seedColor: violet,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: base.copyWith(surface: bg0),
      scaffoldBackgroundColor: bg0,
      textTheme: const TextTheme().apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
    );
  }

  static TextStyle title(double s) => TextStyle(
    fontSize: s,
    fontWeight: FontWeight.w900,
    letterSpacing: s * 0.08,
    color: Colors.white,
    height: 1.0,
  );

  static TextStyle label(double s, {Color c = Colors.white, FontWeight w = FontWeight.w800}) =>
      TextStyle(fontSize: s, fontWeight: w, color: c, letterSpacing: 0.4, height: 1.1);
}

/// 3D pressable button with a hard bottom edge.
class PrismButton extends StatefulWidget {
  const PrismButton({
    super.key,
    required this.label,
    required this.onTap,
    this.colors = const [PB.cyan, PB.violet],
    this.width,
    this.height = 58,
    this.fontSize = 20,
    this.icon,
    this.pulse = false,
    this.sub,
  });

  final String label;
  final String? sub;
  final VoidCallback onTap;
  final List<Color> colors;
  final double? width;
  final double height;
  final double fontSize;
  final IconData? icon;
  final bool pulse;

  @override
  State<PrismButton> createState() => _PrismButtonState();
}

class _PrismButtonState extends State<PrismButton> with SingleTickerProviderStateMixin {
  bool _down = false;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final edge = Color.lerp(widget.colors.last, Colors.black, 0.45)!;
    Widget body = AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: widget.colors),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: edge, offset: Offset(0, _down ? 1 : 5), blurRadius: 0),
        ],
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, size: widget.fontSize + 2, color: Colors.white),
              const SizedBox(width: 8),
            ],
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.label,
                    style: PB.label(widget.fontSize).copyWith(letterSpacing: 1.4)),
                if (widget.sub != null)
                  Text(widget.sub!,
                      style: PB.label(11, c: Colors.white70, w: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
    );

    if (widget.pulse) {
      body = AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.scale(
          scale: 1 + 0.035 * Curves.easeInOut.transform(_c.value),
          child: child,
        ),
        child: body,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: body,
    );
  }
}

class PrismCard extends StatelessWidget {
  const PrismCard({super.key, required this.child, this.padding = 22});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [PB.panel2, PB.panel],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.5), offset: const Offset(0, 8), blurRadius: 0),
        ],
      ),
      child: child,
    );
  }
}

class StarIcon extends StatelessWidget {
  const StarIcon({super.key, required this.filled, this.size = 16});
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) => Icon(
        filled ? Icons.star_rounded : Icons.star_outline_rounded,
        size: size,
        color: filled ? PB.yellow : Colors.white24,
      );
}

class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.stars, this.size = 16});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) StarIcon(filled: i < stars, size: size),
        ],
      );
}

Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    );

/// Faded decorative backdrop: slow bouncing bricks + a ball.
class PrismBackdrop extends StatefulWidget {
  const PrismBackdrop({super.key});

  @override
  State<PrismBackdrop> createState() => _PrismBackdropState();
}

class _PrismBackdropState extends State<PrismBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            painter: _BackdropPainter(_c.value),
            size: Size.infinite,
          ),
        ),
      );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.t);
  final double t;
  static final _p = Paint();
  static final List<double> _seed =
      List.generate(60, (i) => Random(i * 31 + 7).nextDouble());

  @override
  void paint(Canvas canvas, Size size) {
    _p
      ..style = PaintingStyle.fill
      ..shader = null;
    for (var i = 0; i < 10; i++) {
      final sx = _seed[i];
      final sy = _seed[i + 10];
      final sp = 0.3 + _seed[i + 20];
      final w = size.width * 0.17;
      final h = w * 0.42;
      final x = (sx * size.width + sin((t * sp + sx) * 2 * pi) * 26) % size.width;
      final y = sy * size.height * 0.9 + cos((t * sp + sy) * 2 * pi) * 20;
      _p.color = PB.rowColor(i).withValues(alpha: 0.10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(6)),
        _p,
      );
    }
    // dust
    for (var i = 0; i < 34; i++) {
      final sx = _seed[(i * 7) % 60];
      final sy = _seed[(i * 13 + 3) % 60];
      final y = (sy * size.height + t * size.height * 0.25) % size.height;
      _p.color = Colors.white.withValues(alpha: 0.05 + 0.07 * sx);
      canvas.drawCircle(Offset(sx * size.width, y), 1.0 + sx, _p);
    }
    // ball
    final bx = size.width * (0.2 + 0.6 * (0.5 + 0.5 * sin(t * 2 * pi)));
    final by = size.height * (0.25 + 0.45 * (0.5 + 0.5 * cos(t * 3 * pi)));
    _p.color = PB.cyan.withValues(alpha: 0.16);
    canvas.drawCircle(Offset(bx, by), 16, _p);
    _p.color = Colors.white.withValues(alpha: 0.18);
    canvas.drawCircle(Offset(bx, by), 7, _p);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.t != t;
}

