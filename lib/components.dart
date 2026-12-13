import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

enum BrickType { normal, tough, steel, unbreakable, explosive, moving }

enum PowerType { wide, slow, multi, fire, laser, magnet, shield, life }

const Map<PowerType, String> powerGlyph = {
  PowerType.wide: 'W',
  PowerType.slow: 'S',
  PowerType.multi: '3',
  PowerType.fire: 'F',
  PowerType.laser: 'L',
  PowerType.magnet: 'M',
  PowerType.shield: 'O',
  PowerType.life: '+',
};

const Map<PowerType, String> powerName = {
  PowerType.wide: 'WIDE',
  PowerType.slow: 'SLOW',
  PowerType.multi: 'MULTI',
  PowerType.fire: 'FIRE',
  PowerType.laser: 'LASER',
  PowerType.magnet: 'MAGNET',
  PowerType.shield: 'SHIELD',
  PowerType.life: 'LIFE',
};

const Map<PowerType, Color> powerColor = {
  PowerType.wide: PB.cyan,
  PowerType.slow: PB.blue,
  PowerType.multi: PB.violet,
  PowerType.fire: PB.orange,
  PowerType.laser: PB.red,
  PowerType.magnet: PB.pink,
  PowerType.shield: PB.green,
  PowerType.life: PB.yellow,
};

BrickType? brickFromChar(String c) => switch (c) {
      '1' => BrickType.normal,
      '2' => BrickType.tough,
      '3' => BrickType.steel,
      'X' => BrickType.unbreakable,
      'E' => BrickType.explosive,
      'M' => BrickType.moving,
      _ => null,
    };

int hpFor(BrickType t) => switch (t) {
      BrickType.normal => 1,
      BrickType.tough => 2,
      BrickType.steel => 3,
      BrickType.unbreakable => 9999,
      BrickType.explosive => 1,
      BrickType.moving => 1,
    };

// ---------------------------------------------------------------- Backdrop

class Backdrop extends PositionComponent {
  Backdrop({required Vector2 sz}) : super(size: sz);

  final Paint _bg = Paint();
  final Paint _dot = Paint();
  double _t = 0;
  double _shaderH = -1;

  static final List<double> _r =
      List.generate(120, (i) => Random(i * 97 + 13).nextDouble());

  void _shader() {
    _bg.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PB.bg0, PB.bg1],
    ).createShader(Rect.fromLTWH(0, 0, size.x, size.y));
    _shaderH = size.y;
  }

  @override
  void update(double dt) {
    _t += dt;
  }

  @override
  void render(Canvas canvas) {
    if (_shaderH != size.y) _shader();
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _bg);
    for (var i = 0; i < 40; i++) {
      final a = _r[i];
      final b = _r[i + 40];
      final c = _r[i + 80];
      final x = (a * size.x + sin(_t * 0.09 + a * 6.28) * 14) % size.x;
      final y = (b * size.y + _t * (4 + c * 8)) % size.y;
      _dot.color = Colors.white.withValues(alpha: 0.06 + 0.12 * c);
      canvas.drawCircle(Offset(x, y), 0.7 + c * 1.5, _dot);
    }
  }
}

// ---------------------------------------------------------------- Brick

class Brick extends PositionComponent {
  Brick({
    required this.type,
    required this.row,
    required this.col,
    required this.color,
    required Vector2 cellTopLeft,
    required Vector2 cellSize,
    required this.minX,
    required this.maxX,
    this.delay = 0,
    this.moves = true,
  }) : super(
          position: cellTopLeft + cellSize / 2,
          size: cellSize.clone(),
          anchor: Anchor.center,
        ) {
    hp = hpFor(type);
    maxHp = hp;
    baseX = position.x;
    baseY = position.y;
    dir = col.isEven ? 1 : -1;
    priority = 10;
  }

  final BrickType type;
  int row;
  int col;
  Color color;
  final double minX;
  final double maxX;
  final double delay;
  final bool moves;

  late int hp;
  late int maxHp;
  late double baseX;
  late double baseY;
  late int dir;
  double shiftY = 0;
  double pulse = 0;
  double flash = 0;
  double _t = 0;
  double intro = 0;
  Path? _crack;

  final Paint _body = Paint();
  final Paint _edge = Paint();
  final Paint _hi = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final Paint _border = Paint()..style = PaintingStyle.stroke;
  final Paint _crackPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..color = const Color(0xCC0B0F22);
  final Paint _extra = Paint();

  bool get breakable => type != BrickType.unbreakable;

  Rect get aabb => Rect.fromLTWH(
        position.x - size.x / 2,
        position.y - size.y / 2,
        size.x,
        size.y,
      );

  @override
  Future<void> onLoad() async {
    final base = switch (type) {
      BrickType.unbreakable => PB.gunmetal,
      BrickType.explosive => PB.orange,
      _ => color,
    };
    final light = Color.lerp(base, Colors.white, 0.45)!;
    _body.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [light, base],
    ).createShader(Rect.fromLTWH(0, 0, size.x, size.y));
    _edge.color = Color.lerp(base, Colors.black, 0.6)!;
    _hi.color = Colors.white.withValues(alpha: 0.5);
    _border.color = Colors.white.withValues(alpha: 0.75);
    _border.strokeWidth = type == BrickType.steel ? 2.6 : 1.9;
  }

  void hit() {
    pulse = 1;
    flash = 1;
    if (breakable) hp--;
    if (hp < maxHp && breakable) {
      _crack = _makeCrack(maxHp - hp);
    }
  }

  Path _makeCrack(int n) {
    final rnd = Random(row * 131 + col * 17 + n);
    final p = Path();
    for (var i = 0; i < n; i++) {
      var x = size.x * (0.2 + 0.6 * rnd.nextDouble());
      var y = 1.0;
      p.moveTo(x, y);
      for (var s = 1; s <= 3; s++) {
        x += (rnd.nextDouble() - 0.5) * size.x * 0.32;
        y += size.y / 3;
        p.lineTo(x.clamp(1.0, size.x - 1), y);
      }
    }
    return p;
  }

  @override
  void update(double dt) {
    _t += dt;
    if (intro < 1) {
      intro = ((_t - delay) / 0.3).clamp(0.0, 1.0);
    }
    if (pulse > 0) pulse = max(0, pulse - dt * 5.5);
    if (flash > 0) flash = max(0, flash - dt * 7);
    if (type == BrickType.moving && moves) {
      baseX += dir * 28 * dt;
      if (baseX - size.x / 2 < minX) {
        baseX = minX + size.x / 2;
        dir = 1;
      } else if (baseX + size.x / 2 > maxX) {
        baseX = maxX - size.x / 2;
        dir = -1;
      }
    }
    final e = Curves.easeOutCubic.transform(intro);
    position.x = baseX;
    position.y = baseY + shiftY - (1 - e) * 150;
    final s = 1 + pulse * 0.16;
    scale.setValues(s, s);
  }

  @override
  void render(Canvas canvas) {
    if (intro <= 0.001) return;
    final w = size.x, h = size.y;
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h), const Radius.circular(6));

    canvas.drawRRect(rr.shift(const Offset(0, 3)), _edge);
    canvas.drawRRect(rr, _body);

    // faceted edges
    canvas.drawLine(const Offset(4, 1.8), Offset(w - 5, 1.8), _hi);
    canvas.drawLine(const Offset(1.8, 4), Offset(1.8, h - 6), _hi);

    switch (type) {
      case BrickType.tough:
      case BrickType.steel:
        canvas.drawRRect(rr.deflate(1.2), _border);
      case BrickType.unbreakable:
        _extra
          ..shader = null
          ..color = const Color(0xFF6B7391);
        for (var i = 0; i < 2; i++) {
          for (var j = 0; j < 2; j++) {
            canvas.drawCircle(
              Offset(5 + i * (w - 10), 5 + j * (h - 10)),
              1.9,
              _extra,
            );
          }
        }
      case BrickType.explosive:
        final g = 0.22 + 0.22 * sin(_t * 6);
        _extra
          ..shader = null
          ..color = PB.yellow.withValues(alpha: g);
        canvas.drawRRect(rr.deflate(1.5), _extra);
        _extra.color = Colors.white.withValues(alpha: 0.9);
        final cx = w / 2, cy = h / 2, s = h * 0.3;
        canvas.drawLine(Offset(cx - s, cy), Offset(cx + s, cy), _hi);
        canvas.drawLine(Offset(cx, cy - s), Offset(cx, cy + s), _hi);
        canvas.drawCircle(Offset(cx, cy), 1.6, _extra);
      case BrickType.moving:
        _extra
          ..shader = null
          ..color = Colors.white.withValues(alpha: 0.55);
        canvas.drawCircle(Offset(w / 2 - 5, h / 2), 1.4, _extra);
        canvas.drawCircle(Offset(w / 2 + 5, h / 2), 1.4, _extra);
      case BrickType.normal:
        break;
    }

    if (_crack != null) canvas.drawPath(_crack!, _crackPaint);

    if (flash > 0) {
      _extra
        ..shader = null
        ..color = Colors.white.withValues(alpha: 0.55 * flash);
      canvas.drawRRect(rr, _extra);
    }
  }
}

// ---------------------------------------------------------------- Paddle

class Paddle extends PositionComponent {
  Paddle({required Vector2 pos, required double w, required double h})
      : super(position: pos, size: Vector2(w, h), anchor: Anchor.center) {
    baseW = w;
    priority = 25;
  }

  double baseW = 100;
  double wideMul = 1;
  double squash = 0;
  double _shaderW = -1;

  final Paint _body = Paint();
  final Paint _edge = Paint()..color = const Color(0xFF123050);
  final Paint _hi = Paint();
  final Paint _glow = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

  Rect get rect => Rect.fromCenter(
        center: Offset(position.x, position.y),
        width: size.x,
        height: size.y,
      );

  void _shader() {
    _body.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [PB.cyan, PB.violet],
    ).createShader(Rect.fromLTWH(0, 0, size.x, size.y));
    _glow.color = PB.cyan.withValues(alpha: 0.35);
    _hi.color = Colors.white.withValues(alpha: 0.45);
    _shaderW = size.x;
  }

  @override
  void update(double dt) {
    final target = baseW * wideMul;
    if ((size.x - target).abs() > 0.4) {
      size.x += (target - size.x) * min(1, dt * 10);
    } else {
      size.x = target;
    }
    if (squash > 0) squash = max(0, squash - dt * 6);
    scale.setValues(1 + squash * 0.1, 1 - squash * 0.32);
  }

  @override
  void render(Canvas canvas) {
    if ((_shaderW - size.x).abs() > 0.5) _shader();
    final w = size.x, h = size.y;
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h), Radius.circular(h / 2));
    canvas.drawRRect(rr, _glow);
    canvas.drawRRect(rr.shift(const Offset(0, 4)), _edge);
    canvas.drawRRect(rr, _body);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.09, h * 0.16, w * 0.82, h * 0.26),
        Radius.circular(h * 0.2),
      ),
      _hi,
    );
  }
}

// ---------------------------------------------------------------- Ball

class Ball extends PositionComponent {
  Ball({required Vector2 pos, required this.radius})
      : super(position: pos, size: Vector2.all(radius * 2), anchor: Anchor.center) {
    priority = 30;
  }

  final double radius;
  final Vector2 vel = Vector2.zero();
  bool stuck = true;
  bool fire = false;
  double stickOffset = 0;

  final List<double> _tx = List.filled(8, 0);
  final List<double> _ty = List.filled(8, 0);
  int _ti = 0;
  int _tn = 0;
  double _acc = 0;

  final Paint _glow = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
  final Paint _core = Paint()..color = Colors.white;
  final Paint _trail = Paint();

  void tickTrail(double dt) {
    _acc += dt;
    if (_acc < 0.016) return;
    _acc = 0;
    _tx[_ti] = position.x;
    _ty[_ti] = position.y;
    _ti = (_ti + 1) % 8;
    if (_tn < 8) _tn++;
  }

  void clearTrail() {
    _tn = 0;
    _ti = 0;
  }

  @override
  void render(Canvas canvas) {
    final cx = radius, cy = radius;
    final tint = fire ? PB.orange : PB.cyan;
    for (var i = 0; i < _tn; i++) {
      final idx = (_ti - 1 - i + 16) % 8;
      final a = (1 - i / 8) * 0.3;
      _trail.color = tint.withValues(alpha: a);
      canvas.drawCircle(
        Offset(_tx[idx] - position.x + cx, _ty[idx] - position.y + cy),
        radius * (1 - i / 11),
        _trail,
      );
    }
    _glow.color = tint.withValues(alpha: 0.6);
    canvas.drawCircle(Offset(cx, cy), radius * 1.5, _glow);
    _core.color = fire ? PB.yellow : Colors.white;
    canvas.drawCircle(Offset(cx, cy), radius, _core);
  }
}

// ---------------------------------------------------------------- Capsule

class PowerCapsule extends PositionComponent {
  PowerCapsule({required this.type, required Vector2 pos})
      : super(position: pos, size: Vector2(34, 20), anchor: Anchor.center) {
    priority = 20;
  }

  final PowerType type;
  double rot = 0;
  double _t = 0;

  static final Map<PowerType, TextPainter> _glyphs = {};

  static TextPainter _glyph(PowerType t) => _glyphs.putIfAbsent(t, () {
        final tp = TextPainter(
          text: TextSpan(
            text: powerGlyph[t],
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        tp.layout();
        return tp;
      });

  final Paint _body = Paint();
  final Paint _glow = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
  final Paint _edge = Paint();
  final Paint _hi = Paint();

  Rect get aabb => Rect.fromCenter(
        center: Offset(position.x, position.y),
        width: size.x,
        height: size.y,
      );

  @override
  Future<void> onLoad() async {
    final c = powerColor[type]!;
    _body.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color.lerp(c, Colors.white, 0.5)!, c],
    ).createShader(Rect.fromLTWH(0, 0, size.x, size.y));
    _glow.color = c.withValues(alpha: 0.55);
    _edge.color = Color.lerp(c, Colors.black, 0.55)!;
    _hi.color = Colors.white.withValues(alpha: 0.4);
  }

  @override
  void update(double dt) {
    _t += dt;
    rot = sin(_t * 3) * 0.22;
    angle = rot;
  }

  @override
  void render(Canvas canvas) {
    final w = size.x, h = size.y;
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h), Radius.circular(h / 2));
    canvas.drawRRect(rr, _glow);
    canvas.drawRRect(rr.shift(const Offset(0, 3)), _edge);
    canvas.drawRRect(rr, _body);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, 2, w * 0.76, h * 0.26),
        Radius.circular(h * 0.2),
      ),
      _hi,
    );
    final tp = _glyph(type);
    tp.paint(canvas, Offset((w - tp.width) / 2, (h - tp.height) / 2));
  }
}

// ---------------------------------------------------------------- Laser

class LaserShot extends PositionComponent {
  LaserShot({required Vector2 pos})
      : super(position: pos, size: Vector2(4, 16), anchor: Anchor.center) {
    priority = 22;
  }

  final Paint _p = Paint()..color = PB.red;
  final Paint _g = Paint()
    ..color = PB.red.withValues(alpha: 0.6)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

  Rect get aabb => Rect.fromCenter(
        center: Offset(position.x, position.y),
        width: size.x,
        height: size.y,
      );

  @override
  void render(Canvas canvas) {
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.x, size.y), const Radius.circular(2));
    canvas.drawRRect(rr, _g);
    canvas.drawRRect(rr, _p);
  }
}

// ---------------------------------------------------------------- Shield

class ShieldBar extends PositionComponent {
  ShieldBar({required Vector2 pos, required double w})
      : super(position: pos, size: Vector2(w, 7), anchor: Anchor.centerLeft) {
    priority = 24;
  }

  bool on = false;
  double _t = 0;

  final Paint _p = Paint();
  final Paint _g = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    if (!on) return;
    final a = 0.55 + 0.25 * sin(_t * 5);
    _g.color = PB.green.withValues(alpha: a * 0.7);
    _p
      ..shader = null
      ..color = PB.green.withValues(alpha: a);
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.x, size.y), const Radius.circular(4));
    canvas.drawRRect(rr, _g);
    canvas.drawRRect(rr, _p);
  }
}

// ---------------------------------------------------------------- Particles

class _P {
  double x = 0, y = 0, vx = 0, vy = 0, g = 0;
  double life = 0, maxLife = 1, sz = 3, rot = 0, rotV = 0;
  int shape = 0; // 0 shard, 1 confetti, 2 spark, 3 ring
  Color color = Colors.white;
  bool active = false;
}

class ParticleLayer extends Component {
  ParticleLayer() {
    priority = 40;
  }

  static const int cap = 120;
  final List<_P> _pool = List.generate(cap, (_) => _P());
  final Paint _paint = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4;
  final Random _rnd = Random(7);

  _P? _free() {
    for (final p in _pool) {
      if (!p.active) return p;
    }
    return null;
  }

  void shatter(double x, double y, Color c, {int n = 6, double sz = 4}) {
    for (var i = 0; i < n; i++) {
      final p = _free();
      if (p == null) return;
      final a = -pi / 2 + (_rnd.nextDouble() - 0.5) * pi * 1.6;
      final s = 60 + _rnd.nextDouble() * 150;
      p
        ..active = true
        ..x = x
        ..y = y
        ..vx = cos(a) * s
        ..vy = sin(a) * s
        ..g = 520
        ..life = 0.55 + _rnd.nextDouble() * 0.35
        ..sz = sz * (0.6 + _rnd.nextDouble() * 0.8)
        ..rot = _rnd.nextDouble() * pi
        ..rotV = (_rnd.nextDouble() - 0.5) * 12
        ..shape = 0
        ..color = c;
      p.maxLife = p.life;
    }
  }

  void sparks(double x, double y, Color c, {int n = 8}) {
    for (var i = 0; i < n; i++) {
      final p = _free();
      if (p == null) return;
      final a = _rnd.nextDouble() * pi * 2;
      final s = 80 + _rnd.nextDouble() * 180;
      p
        ..active = true
        ..x = x
        ..y = y
        ..vx = cos(a) * s
        ..vy = sin(a) * s
        ..g = 120
        ..life = 0.35 + _rnd.nextDouble() * 0.3
        ..sz = 1.6 + _rnd.nextDouble() * 2.2
        ..shape = 2
        ..color = c;
      p.maxLife = p.life;
    }
  }

  void ring(double x, double y, Color c, {double sz = 10}) {
    final p = _free();
    if (p == null) return;
    p
      ..active = true
      ..x = x
      ..y = y
      ..vx = 0
      ..vy = 0
      ..g = 0
      ..life = 0.35
      ..maxLife = 0.35
      ..sz = sz
      ..shape = 3
      ..color = c;
  }

  void confetti(double w, double h, {int n = 40}) {
    for (var i = 0; i < n; i++) {
      final p = _free();
      if (p == null) return;
      p
        ..active = true
        ..x = _rnd.nextDouble() * w
        ..y = -10 - _rnd.nextDouble() * h * 0.3
        ..vx = (_rnd.nextDouble() - 0.5) * 90
        ..vy = 90 + _rnd.nextDouble() * 160
        ..g = 90
        ..life = 1.6 + _rnd.nextDouble() * 0.4
        ..sz = 5 + _rnd.nextDouble() * 4
        ..rot = _rnd.nextDouble() * pi
        ..rotV = (_rnd.nextDouble() - 0.5) * 8
        ..shape = 1
        ..color = PB.rainbow[_rnd.nextInt(8)];
      p.maxLife = p.life;
    }
  }

  void clear() {
    for (final p in _pool) {
      p.active = false;
    }
  }

  @override
  void update(double dt) {
    for (final p in _pool) {
      if (!p.active) continue;
      p.life -= dt;
      if (p.life <= 0) {
        p.active = false;
        continue;
      }
      p.vy += p.g * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rot += p.rotV * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    for (final p in _pool) {
      if (!p.active) continue;
      final f = (p.life / p.maxLife).clamp(0.0, 1.0);
      switch (p.shape) {
        case 3:
          _stroke.color = p.color.withValues(alpha: f * 0.8);
          canvas.drawCircle(Offset(p.x, p.y), p.sz + (1 - f) * 26, _stroke);
        case 2:
          _paint.color = p.color.withValues(alpha: f);
          canvas.drawCircle(Offset(p.x, p.y), p.sz * f, _paint);
        default:
          _paint.color = p.color.withValues(alpha: f);
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rot);
          final s = p.sz;
          canvas.drawRect(Rect.fromLTWH(-s / 2, -s / 2, s, s * 0.8), _paint);
          canvas.restore();
      }
    }
  }
}

// ---------------------------------------------------------------- Texts

class _FT {
  final TextPainter tp =
      TextPainter(textDirection: TextDirection.ltr, maxLines: 1);
  double x = 0, y = 0, life = 0, maxLife = 1, sz = 14;
  int bucket = -1;
  Color color = Colors.white;
  String text = '';
  bool active = false;
}

class TextLayer extends Component {
  TextLayer() {
    priority = 50;
  }

  final List<_FT> _slots = List.generate(10, (_) => _FT());

  void _layout(_FT f, double alpha) {
    f.tp.text = TextSpan(
      text: f.text,
      style: TextStyle(
        color: f.color.withValues(alpha: alpha),
        fontSize: f.sz,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
    );
    f.tp.layout();
  }

  void spawn(String text, double x, double y, Color color, {double size = 15}) {
    _FT? slot;
    for (final f in _slots) {
      if (!f.active) {
        slot = f;
        break;
      }
    }
    slot ??= _slots.reduce((a, b) => a.life <= b.life ? a : b);
    slot
      ..active = true
      ..x = x
      ..y = y
      ..life = 0.85
      ..maxLife = 0.85
      ..sz = size
      ..color = color
      ..text = text
      ..bucket = 4;
    _layout(slot, 1);
  }

  void clear() {
    for (final f in _slots) {
      f.active = false;
    }
  }

  @override
  void update(double dt) {
    for (final f in _slots) {
      if (!f.active) continue;
      f.life -= dt;
      if (f.life <= 0) {
        f.active = false;
        continue;
      }
      f.y -= 42 * dt;
      final b = (f.life / f.maxLife * 4).ceil();
      if (b != f.bucket) {
        f.bucket = b;
        _layout(f, (b / 4).clamp(0.0, 1.0));
      }
    }
  }

  @override
  void render(Canvas canvas) {
    for (final f in _slots) {
      if (!f.active) continue;
      final p = 1 - (f.life / f.maxLife);
      final s = 1 + 0.25 * (1 - (p * 4).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(f.x, f.y);
      canvas.scale(s, s);
      f.tp.paint(canvas, Offset(-f.tp.width / 2, -f.tp.height / 2));
      canvas.restore();
    }
  }
}
