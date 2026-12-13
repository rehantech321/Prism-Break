import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'components.dart';
import 'levels.dart';
import 'storage.dart';
import 'theme.dart';

// ------------------------------------------------------------- TUNABLES
const int kCols = 10;
const int kGridRows = 44;
const int kStartLives = 3;

const double kBallSpeedBase = 300;
const double kBallSpeedPerLevel = 5.0;
const double kBallSpeedPerTenHits = 9.0;
const double kBallSpeedMax = 560;
const double kSlowFactor = 0.75;
const double kMinVerticalFrac = 0.34;
const double kMaxBounceDeg = 60;

const double kPaddleWidthFrac = 0.21;
const double kPaddleHeight = 16;
const double kPaddleBottomGap = 108;
const double kPaddleSmoothing = 14;
const double kPaddleKeySpeed = 520;
const double kWideMultiplier = 1.4;

const double kPowerChance = 0.15;
const double kCapsuleFallSpeed = 125;
const double kDurWide = 12;
const double kDurSlow = 10;
const double kDurFire = 6;
const double kDurLaser = 8;
const double kDurMagnet = 12;
const double kLaserInterval = 0.38;
const double kLaserSpeed = 620;

const int kScoreHit = 10;
const int kScoreDestroy = 50;
const int kComboMax = 5;
const int kLifeBonus = 250;

const double kExplodeDelay = 0.08;
const double kEndlessStartInterval = 11;
const double kEndlessMinInterval = 4;

const Map<PowerType, double> kPowerWeights = {
  PowerType.wide: 18,
  PowerType.slow: 12,
  PowerType.multi: 14,
  PowerType.fire: 11,
  PowerType.laser: 13,
  PowerType.magnet: 10,
  PowerType.shield: 12,
  PowerType.life: 3,
};

const Map<PowerType, double> kPowerDurations = {
  PowerType.wide: kDurWide,
  PowerType.slow: kDurSlow,
  PowerType.fire: kDurFire,
  PowerType.laser: kDurLaser,
  PowerType.magnet: kDurMagnet,
};

enum GameMode { levels, endless }

class _Blast {
  _Blast(this.row, this.col, this.t);
  final int row;
  final int col;
  double t;
}

class PrismGame extends FlameGame {
  PrismGame({required this.mode, required this.firstLevel});

  final GameMode mode;
  final int firstLevel;

  // geometry
  double topInset = 100;
  double bottomInset = 0;
  double brickW = 30;
  double brickH = 16;
  double fieldLeft = 3;
  double brickTop = 110;
  double ballRadius = 7.5;
  bool _ready = false;
  bool _built = false;

  // scene
  late Backdrop backdrop;
  late PositionComponent root;
  late Paddle paddle;
  late ParticleLayer fx;
  late TextLayer texts;
  late ShieldBar shieldBar;

  final List<Ball> balls = [];
  final List<Brick?> grid = List<Brick?>.filled(kCols * kGridRows, null);
  final List<Brick> movers = [];
  final List<PowerCapsule> caps = [];
  final List<LaserShot> shots = [];
  final List<_Blast> _pending = [];

  // state
  int level = 1;
  int score = 0;
  int lives = kStartLives;
  int combo = 0;
  int bestCombo = 0;
  int livesLost = 0;
  int hits = 0;
  int stars = 3;
  bool shield = false;
  bool frozen = false;
  bool cleared = false;
  bool over = false;
  bool newBest = false;

  final Map<PowerType, double> timers = {};
  double _laserCd = 0;
  double _shake = 0;
  double paddleTargetX = 0;
  int keyDir = 0;

  // endless
  double elapsed = 0;
  double descendTimer = 0;
  double descendInterval = kEndlessStartInterval;
  double _smooth = 0;
  final Random _rnd = Random();

  final ValueNotifier<int> hudTick = ValueNotifier<int>(0);
  double _hudAcc = 0;
  int _lastHaptic = 0;

  int get comboMult => combo <= 1 ? 1 : min(combo, kComboMax);
  bool has(PowerType t) => (timers[t] ?? 0) > 0;

  double get ballSpeed {
    final s = kBallSpeedBase +
        (level - 1) * kBallSpeedPerLevel +
        (hits ~/ 10) * kBallSpeedPerTenHits;
    return min(s, kBallSpeedMax) * (has(PowerType.slow) ? kSlowFactor : 1.0);
  }

  // ------------------------------------------------------------- lifecycle

  @override
  Color backgroundColor() => PB.bg0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _geom();
    backdrop = Backdrop(sz: size.clone())..priority = -10;
    add(backdrop);
    root = PositionComponent();
    add(root);
    fx = ParticleLayer();
    texts = TextLayer();
    paddle = Paddle(
      pos: Vector2(size.x / 2, size.y - kPaddleBottomGap - bottomInset),
      w: size.x * kPaddleWidthFrac,
      h: kPaddleHeight,
    );
    shieldBar = ShieldBar(
      pos: Vector2(0, size.y - 34 - bottomInset),
      w: size.x,
    );
    root.addAll([fx, texts, paddle, shieldBar]);
    paddleTargetX = size.x / 2;
    _ready = true;
    startLevel(firstLevel);
  }

  @override
  void onGameResize(Vector2 size) {
    final s = size;
    super.onGameResize(size);
    _geom();
    if (!_ready) return;
    backdrop.size = s.clone();
    paddle.baseW = s.x * kPaddleWidthFrac;
    paddle.position.y = s.y - kPaddleBottomGap - bottomInset;
    shieldBar.size.x = s.x;
    shieldBar.position.y = s.y - 34 - bottomInset;
  }

  void setInsets(double top, double bottom) {
    if (topInset == top && bottomInset == bottom) return;
    topInset = top;
    bottomInset = bottom;
    if (!_ready) return;
    _geom();
    paddle.position.y = size.y - kPaddleBottomGap - bottomInset;
    shieldBar.position.y = size.y - 34 - bottomInset;
  }

  void _geom() {
    fieldLeft = 3;
    brickW = (size.x - fieldLeft * 2) / kCols;
    brickH = min(max(brickW * 0.46, 15.0), 26.0);
    brickTop = topInset + 12;
    ballRadius = max(6.0, size.x * 0.021);
  }

  // ------------------------------------------------------------- level

  void startLevel(int lvl) {
    level = lvl.clamp(1, Levels.count);
    score = 0;
    lives = kStartLives;
    livesLost = 0;
    hits = 0;
    _reset();
    if (mode == GameMode.endless) {
      elapsed = 0;
      descendTimer = 0;
      descendInterval = kEndlessStartInterval;
      for (var r = 0; r < 5; r++) {
        _spawnRow(r, Levels.endlessRow(_rnd, 0), delay: r * 0.03);
      }
    } else {
      _buildPattern(Levels.pattern(level));
    }
    _attachBall();
    _hud();
  }

  void retry() => startLevel(level);

  void nextLevel() => startLevel(level + 1);

  void _reset() {
    cleared = false;
    over = false;
    frozen = false;
    newBest = false;
    combo = 0;
    bestCombo = 0;
    shield = false;
    shieldBar.on = false;
    timers.clear();
    _pending.clear();
    _smooth = 0;
    _shake = 0;
    root.position.setValues(0, 0);
    for (var i = 0; i < grid.length; i++) {
      grid[i]?.removeFromParent();
      grid[i] = null;
    }
    for (final m in movers) {
      m.removeFromParent();
    }
    movers.clear();
    for (final b in balls) {
      b.removeFromParent();
    }
    balls.clear();
    for (final c in caps) {
      c.removeFromParent();
    }
    caps.clear();
    for (final s in shots) {
      s.removeFromParent();
    }
    shots.clear();
    fx.clear();
    texts.clear();
    paddle.wideMul = 1;
    paddle.position.x = size.x / 2;
    paddleTargetX = size.x / 2;
    _built = true;
  }

  void _buildPattern(List<String> rows) {
    final n = min(rows.length, Levels.maxRows);
    for (var r = 0; r < n; r++) {
      _spawnRow(r, rows[r], delay: r * 0.03);
    }
  }

  void _spawnRow(int r, String pattern, {double delay = 0}) {
    for (var c = 0; c < kCols && c < pattern.length; c++) {
      final t = brickFromChar(pattern[c]);
      if (t == null) continue;
      var type = t;
      if (type == BrickType.moving) {
        final l = c > 0 ? brickFromChar(pattern[c - 1]) : null;
        final rt = c < pattern.length - 1 ? brickFromChar(pattern[c + 1]) : null;
        if (l != null && rt != null) type = BrickType.normal;
      }
      final brick = Brick(
        type: type,
        row: r,
        col: c,
        color: PB.rowColor(r),
        cellTopLeft: Vector2(fieldLeft + c * brickW, brickTop + r * brickH),
        cellSize: Vector2(brickW - 2, brickH - 2),
        minX: fieldLeft,
        maxX: size.x - fieldLeft,
        delay: delay,
      );
      root.add(brick);
      if (type == BrickType.moving) {
        movers.add(brick);
      } else {
        grid[r * kCols + c] = brick;
      }
    }
  }

  void _attachBall() {
    final b = Ball(
      pos: Vector2(paddle.position.x,
          paddle.position.y - paddle.size.y / 2 - ballRadius - 2),
      radius: ballRadius,
    );
    b.stuck = true;
    b.stickOffset = 0;
    balls.add(b);
    root.add(b);
  }

  // ------------------------------------------------------------- input

  void movePaddleTo(double x) => paddleTargetX = x;

  void launch() {
    if (frozen) return;
    var any = false;
    for (final b in balls) {
      if (!b.stuck) continue;
      any = true;
      b.stuck = false;
      final a = (_rnd.nextDouble() - 0.5) * 0.6;
      b.vel.setValues(sin(a), -cos(a));
      _normalize(b);
      b.clearTrail();
      fx.ring(b.position.x, b.position.y, PB.cyan, sz: 8);
    }
    if (any) _haptic(0);
  }

  // ------------------------------------------------------------- update

  @override
  void update(double dt) {
    final d = min(dt, 1 / 30);
    super.update(d);
    if (frozen) {
      _hud(force: false, dt: d);
      return;
    }
    elapsed += d;

    // paddle
    if (keyDir != 0) paddleTargetX += keyDir * kPaddleKeySpeed * d;
    final half = paddle.size.x / 2;
    paddleTargetX = paddleTargetX.clamp(half, max(half, size.x - half));
    paddle.position.x +=
        (paddleTargetX - paddle.position.x) * min(1, d * kPaddleSmoothing);

    _tickTimers(d);
    _tickBlasts(d);
    _tickCapsules(d);
    _tickLasers(d);

    for (var i = balls.length - 1; i >= 0; i--) {
      _stepBall(balls[i], d);
    }
    if (balls.isEmpty) _loseLife();

    if (mode == GameMode.endless) _tickEndless(d);

    if (_shake > 0) {
      _shake = max(0, _shake - d * 42);
      root.position.setValues(
        (_rnd.nextDouble() - 0.5) * _shake,
        (_rnd.nextDouble() - 0.5) * _shake,
      );
    } else if (root.position.x != 0 || root.position.y != 0) {
      root.position.setValues(0, 0);
    }

    _hud(force: false, dt: d);
  }

  void _tickTimers(double d) {
    if (timers.isEmpty) return;
    final done = <PowerType>[];
    for (final e in timers.entries) {
      final v = e.value - d;
      if (v <= 0) {
        done.add(e.key);
      } else {
        timers[e.key] = v;
      }
    }
    for (final t in done) {
      timers.remove(t);
      _onPowerEnd(t);
    }
    if (done.isNotEmpty) _hud();
  }

  void _onPowerEnd(PowerType t) {
    switch (t) {
      case PowerType.wide:
        paddle.wideMul = 1;
      case PowerType.fire:
        for (final b in balls) {
          b.fire = false;
        }
      case PowerType.magnet:
        for (final b in balls) {
          if (b.stuck) b.stuck = false;
        }
        launch();
      default:
        break;
    }
  }

  void _tickBlasts(double d) {
    if (_pending.isEmpty) return;
    for (var i = _pending.length - 1; i >= 0; i--) {
      final p = _pending[i];
      p.t -= d;
      if (p.t > 0) continue;
      _pending.removeAt(i);
      _blast(p.row, p.col);
    }
    _checkClear();
  }

  void _blast(int row, int col) {
    fx.sparks(
      fieldLeft + (col + 0.5) * brickW,
      brickTop + (row + 0.5) * brickH + _smooth,
      PB.orange,
      n: 12,
    );
    fx.ring(
      fieldLeft + (col + 0.5) * brickW,
      brickTop + (row + 0.5) * brickH + _smooth,
      PB.orange,
      sz: 10,
    );
    for (var r = row - 1; r <= row + 1; r++) {
      for (var c = col - 1; c <= col + 1; c++) {
        if (r < 0 || r >= kGridRows || c < 0 || c >= kCols) continue;
        final b = grid[r * kCols + c];
        if (b == null || !b.breakable) continue;
        _destroy(b);
      }
    }
    for (var i = movers.length - 1; i >= 0; i--) {
      final m = movers[i];
      if ((m.row - row).abs() <= 1 &&
          (m.position.x - (fieldLeft + (col + 0.5) * brickW)).abs() <
              brickW * 1.6) {
        _destroy(m);
      }
    }
  }

  void _tickCapsules(double d) {
    for (var i = caps.length - 1; i >= 0; i--) {
      final c = caps[i];
      c.position.y += kCapsuleFallSpeed * d;
      if (c.position.y - 10 > size.y) {
        caps.removeAt(i);
        c.removeFromParent();
        continue;
      }
      if (c.aabb.overlaps(paddle.rect)) {
        caps.removeAt(i);
        c.removeFromParent();
        _collect(c.type);
      }
    }
  }

  void _tickLasers(double d) {
    if (has(PowerType.laser)) {
      _laserCd -= d;
      if (_laserCd <= 0) {
        _laserCd = kLaserInterval;
        final y = paddle.position.y - paddle.size.y;
        for (final dx in [-paddle.size.x * 0.34, paddle.size.x * 0.34]) {
          final s = LaserShot(pos: Vector2(paddle.position.x + dx, y));
          shots.add(s);
          root.add(s);
        }
      }
    }
    for (var i = shots.length - 1; i >= 0; i--) {
      final s = shots[i];
      s.position.y -= kLaserSpeed * d;
      if (s.position.y < topInset - 20) {
        shots.removeAt(i);
        s.removeFromParent();
        continue;
      }
      final hit = _brickAt(s.position.x, s.position.y);
      if (hit != null) {
        shots.removeAt(i);
        s.removeFromParent();
        _damage(hit, 1, fromBall: false);
      }
    }
    if (shots.isNotEmpty) _checkClear();
  }

  void _tickEndless(double d) {
    if (_smooth < 0) {
      _smooth = min(0, _smooth + brickH * d / 0.35);
      _applyShift();
    }
    descendInterval =
        max(kEndlessMinInterval, kEndlessStartInterval - elapsed / 26);
    descendTimer += d;
    if (descendTimer >= descendInterval) {
      descendTimer = 0;
      _descend();
    }
    // lose when bricks reach the paddle line
    final limit = paddle.position.y - paddle.size.y;
    for (final b in grid) {
      if (b != null && b.position.y + brickH / 2 >= limit) {
        _gameOver();
        return;
      }
    }
    for (final m in movers) {
      if (m.position.y + brickH / 2 >= limit) {
        _gameOver();
        return;
      }
    }
  }

  void _applyShift() {
    for (final b in grid) {
      b?.shiftY = _smooth;
    }
    for (final m in movers) {
      m.shiftY = _smooth;
    }
  }

  void _descend() {
    for (var c = 0; c < kCols; c++) {
      final idx = (kGridRows - 1) * kCols + c;
      grid[idx]?.removeFromParent();
      grid[idx] = null;
    }
    for (var r = kGridRows - 1; r > 0; r--) {
      for (var c = 0; c < kCols; c++) {
        final b = grid[(r - 1) * kCols + c];
        grid[r * kCols + c] = b;
        grid[(r - 1) * kCols + c] = null;
        if (b != null) {
          b.row = r;
          b.baseY += brickH;
        }
      }
    }
    for (var i = movers.length - 1; i >= 0; i--) {
      final m = movers[i];
      m.row++;
      m.baseY += brickH;
      if (m.row >= kGridRows) {
        m.removeFromParent();
        movers.removeAt(i);
      }
    }
    final diff = (elapsed / 120).clamp(0.0, 1.0);
    _spawnRow(0, Levels.endlessRow(_rnd, diff));
    _smooth = -brickH;
    _applyShift();
  }

  // ------------------------------------------------------------- physics

  void _normalize(Ball b) {
    var v = b.vel;
    if (v.length2 < 0.0001) v.setValues(0, -1);
    v = v.normalized();
    if (v.y.abs() < kMinVerticalFrac) {
      final sy = v.y == 0 ? -1.0 : v.y.sign;
      v.y = sy * kMinVerticalFrac;
      v = v.normalized();
    }
    b.vel.setFrom(v * ballSpeed);
  }

  void _stepBall(Ball b, double dt) {
    if (b.stuck) {
      b.position.setValues(
        (paddle.position.x + b.stickOffset)
            .clamp(ballRadius, size.x - ballRadius),
        paddle.position.y - paddle.size.y / 2 - b.radius - 2,
      );
      b.tickTrail(dt);
      return;
    }
    b.fire = has(PowerType.fire);
    // keep magnitude in sync with current speed / slow power-up
    final target = ballSpeed;
    if ((b.vel.length - target).abs() > 1) {
      b.vel.setFrom(b.vel.normalized() * target);
    }

    final dist = b.vel.length * dt;
    final steps = max(3, (dist / (brickH * 0.4)).ceil()).clamp(3, 24);
    final sdt = dt / steps;
    for (var i = 0; i < steps; i++) {
      b.position.x += b.vel.x * sdt;
      b.position.y += b.vel.y * sdt;

      // walls
      if (b.position.x - b.radius < 0) {
        b.position.x = b.radius;
        b.vel.x = b.vel.x.abs();
        fx.sparks(b.position.x, b.position.y, PB.cyan, n: 3);
      } else if (b.position.x + b.radius > size.x) {
        b.position.x = size.x - b.radius;
        b.vel.x = -b.vel.x.abs();
        fx.sparks(b.position.x, b.position.y, PB.cyan, n: 3);
      }
      if (b.position.y - b.radius < topInset) {
        b.position.y = topInset + b.radius;
        b.vel.y = b.vel.y.abs();
        fx.sparks(b.position.x, b.position.y, PB.cyan, n: 3);
      }

      _brickCollide(b);
      _paddleCollide(b);

      if (b.position.y - b.radius > size.y) {
        if (shield) {
          shield = false;
          shieldBar.on = false;
          b.position.y = size.y - 40;
          b.vel.y = -b.vel.y.abs();
          _normalize(b);
          fx.sparks(b.position.x, size.y - 36, PB.green, n: 14);
          texts.spawn('SHIELD!', b.position.x, size.y - 70, PB.green);
          _haptic(1);
          _hud();
        } else {
          balls.remove(b);
          b.removeFromParent();
        }
        return;
      }
      if (b.stuck) return;
    }
    b.tickTrail(dt);
  }

  Brick? _brickAt(double x, double y) {
    final r = ((y - brickTop - _smooth) / brickH).floor();
    final c = ((x - fieldLeft) / brickW).floor();
    if (r >= 0 && r < kGridRows && c >= 0 && c < kCols) {
      final b = grid[r * kCols + c];
      if (b != null && b.intro > 0.9) return b;
    }
    for (final m in movers) {
      if (m.intro > 0.9 && m.aabb.contains(Offset(x, y))) return m;
    }
    return null;
  }

  void _brickCollide(Ball b) {
    final r0 = ((b.position.y - b.radius - brickTop - _smooth) / brickH).floor();
    final r1 = ((b.position.y + b.radius - brickTop - _smooth) / brickH).floor();
    final c0 = ((b.position.x - b.radius - fieldLeft) / brickW).floor();
    final c1 = ((b.position.x + b.radius - fieldLeft) / brickW).floor();
    var hitSomething = false;
    for (var r = r0; r <= r1; r++) {
      if (r < 0 || r >= kGridRows) continue;
      for (var c = c0; c <= c1; c++) {
        if (c < 0 || c >= kCols) continue;
        final br = grid[r * kCols + c];
        if (br == null || br.intro < 0.9) continue;
        if (_resolve(b, br)) {
          hitSomething = true;
          if (!b.fire) {
            _checkClear();
            return;
          }
        }
      }
    }
    for (var i = movers.length - 1; i >= 0; i--) {
      final m = movers[i];
      if (m.intro < 0.9) continue;
      if ((m.position.y - b.position.y).abs() > brickH + b.radius) continue;
      if (_resolve(b, m)) {
        hitSomething = true;
        if (!b.fire) break;
      }
    }
    if (hitSomething) _checkClear();
  }

  bool _resolve(Ball b, Brick br) {
    final rect = br.aabb;
    final nx = b.position.x.clamp(rect.left, rect.right);
    final ny = b.position.y.clamp(rect.top, rect.bottom);
    final dx = b.position.x - nx;
    final dy = b.position.y - ny;
    if (dx * dx + dy * dy > b.radius * b.radius) return false;

    final bounce = !b.fire || !br.breakable;
    if (bounce) {
      final ox = (b.radius + rect.width / 2) -
          (b.position.x - rect.center.dx).abs();
      final oy = (b.radius + rect.height / 2) -
          (b.position.y - rect.center.dy).abs();
      if (ox < oy) {
        if (b.position.x < rect.center.dx) {
          b.position.x -= ox;
          b.vel.x = -b.vel.x.abs();
        } else {
          b.position.x += ox;
          b.vel.x = b.vel.x.abs();
        }
      } else {
        if (b.position.y < rect.center.dy) {
          b.position.y -= oy;
          b.vel.y = -b.vel.y.abs();
        } else {
          b.position.y += oy;
          b.vel.y = b.vel.y.abs();
        }
      }
      _normalize(b);
    }
    _damage(br, b.fire ? 9 : 1);
    return true;
  }

  void _paddleCollide(Ball b) {
    if (b.vel.y <= 0) return;
    final p = paddle.rect;
    if (b.position.y + b.radius < p.top) return;
    if (b.position.y - b.radius > p.bottom) return;
    if (b.position.x < p.left - b.radius || b.position.x > p.right + b.radius) {
      return;
    }
    b.position.y = p.top - b.radius;
    combo = 0;
    paddle.squash = 1;
    if (has(PowerType.magnet)) {
      b.stuck = true;
      b.stickOffset = (b.position.x - paddle.position.x)
          .clamp(-paddle.size.x / 2 + 6, paddle.size.x / 2 - 6);
      _haptic(0);
      return;
    }
    final rel = ((b.position.x - paddle.position.x) / (paddle.size.x / 2))
        .clamp(-1.0, 1.0);
    final ang = rel * kMaxBounceDeg * pi / 180;
    b.vel.setValues(sin(ang), -cos(ang));
    _normalize(b);
    _haptic(0);
    _hud();
  }

  // ------------------------------------------------------------- bricks

  void _damage(Brick br, int amount, {bool fromBall = true}) {
    if (!br.breakable) {
      br.pulse = 1;
      br.flash = 1;
      fx.sparks(br.position.x, br.position.y, Colors.white70, n: 3);
      _haptic(0);
      return;
    }
    combo++;
    if (combo > bestCombo) bestCombo = combo;
    hits++;
    final mult = comboMult;
    score += kScoreHit * mult;
    for (var i = 0; i < amount && br.hp > 0; i++) {
      br.hit();
    }
    if (br.hp <= 0) {
      _destroy(br);
    } else {
      fx.sparks(br.position.x, br.position.y, br.color, n: 4);
      _haptic(0);
    }
    if (combo >= 2 && fromBall) {
      texts.spawn('x$mult COMBO', br.position.x, br.position.y - brickH,
          PB.yellow, size: 13 + mult.toDouble());
    }
    _hud();
  }

  void _destroy(Brick br) {
    final idx = br.row * kCols + br.col;
    if (idx >= 0 && idx < grid.length && grid[idx] == br) grid[idx] = null;
    movers.remove(br);

    final mult = comboMult;
    score += kScoreDestroy * mult;
    fx.shatter(br.position.x, br.position.y, br.color,
        n: 6, sz: brickH * 0.55);
    fx.ring(br.position.x, br.position.y, Colors.white, sz: 5);
    br.removeFromParent();
    _haptic(1);

    if (br.type == BrickType.explosive) {
      _pending.add(_Blast(br.row, br.col, kExplodeDelay));
      _shake = max(_shake, 7);
      _haptic(2);
    }
    if (_rnd.nextDouble() < kPowerChance) _drop(br.position.x, br.position.y);
    _hud();
  }

  void _drop(double x, double y) {
    var total = 0.0;
    for (final w in kPowerWeights.values) {
      total += w;
    }
    var pick = _rnd.nextDouble() * total;
    PowerType chosen = PowerType.wide;
    for (final e in kPowerWeights.entries) {
      pick -= e.value;
      if (pick <= 0) {
        chosen = e.key;
        break;
      }
    }
    final c = PowerCapsule(type: chosen, pos: Vector2(x, y));
    caps.add(c);
    root.add(c);
  }

  int _breakableLeft() {
    var n = 0;
    for (final b in grid) {
      if (b != null && b.breakable) n++;
    }
    for (final m in movers) {
      if (m.breakable) n++;
    }
    return n;
  }

  void _checkClear() {
    if (cleared || over || mode == GameMode.endless) return;
    if (_pending.isNotEmpty) return;
    if (_breakableLeft() > 0) return;
    _levelClear();
  }

  // ------------------------------------------------------------- power-ups

  void _collect(PowerType t) {
    texts.spawn(powerName[t]!, paddle.position.x, paddle.position.y - 32,
        powerColor[t]!, size: 16);
    fx.sparks(paddle.position.x, paddle.position.y, powerColor[t]!, n: 10);
    _haptic(1);
    switch (t) {
      case PowerType.wide:
        paddle.wideMul = kWideMultiplier;
        timers[t] = kDurWide;
      case PowerType.slow:
        timers[t] = kDurSlow;
      case PowerType.fire:
        timers[t] = kDurFire;
        for (final b in balls) {
          b.fire = true;
        }
      case PowerType.laser:
        timers[t] = kDurLaser;
        _laserCd = 0;
      case PowerType.magnet:
        timers[t] = kDurMagnet;
      case PowerType.multi:
        _split();
      case PowerType.shield:
        shield = true;
        shieldBar.on = true;
      case PowerType.life:
        lives++;
    }
    _hud();
  }

  void _split() {
    if (balls.isEmpty) return;
    final src = balls.first;
    for (var i = 0; i < 2; i++) {
      if (balls.length >= 8) break;
      final b = Ball(pos: src.position.clone(), radius: ballRadius);
      b.stuck = false;
      b.fire = src.fire;
      final a = (i == 0 ? -0.5 : 0.5);
      final base = src.stuck ? Vector2(0, -1) : src.vel.normalized();
      b.vel.setValues(
        base.x * cos(a) - base.y * sin(a),
        base.x * sin(a) + base.y * cos(a),
      );
      _normalize(b);
      balls.add(b);
      root.add(b);
    }
    if (src.stuck) launch();
  }

  // ------------------------------------------------------------- flow

  void _loseLife() {
    if (frozen) return;
    lives--;
    livesLost++;
    combo = 0;
    _shake = 16;
    _haptic(2);
    texts.spawn('LIFE LOST', size.x / 2, size.y * 0.55, PB.red, size: 22);
    timers.clear();
    paddle.wideMul = 1;
    if (lives <= 0) {
      lives = 0;
      _gameOver();
    } else {
      _attachBall();
    }
    _hud();
  }

  void _levelClear() {
    cleared = true;
    frozen = true;
    score += lives * kLifeBonus;
    stars = livesLost == 0 ? 3 : (livesLost == 1 ? 2 : 1);
    for (final b in balls) {
      b.removeFromParent();
    }
    balls.clear();
    for (final c in caps) {
      c.removeFromParent();
    }
    caps.clear();
    fx.confetti(size.x, size.y, n: 40);
    newBest = score > Storage.bestLevelScore(level);
    Storage.setStars(level, stars);
    Storage.setBestLevelScore(level, score);
    Storage.unlock(level + 1);
    _haptic(1);
    overlays.add('clear');
    _hud();
  }

  void _gameOver() {
    if (over) return;
    over = true;
    frozen = true;
    for (final b in balls) {
      b.removeFromParent();
    }
    balls.clear();
    _shake = 20;
    _haptic(2);
    if (mode == GameMode.endless) {
      newBest = score > Storage.bestEndless;
      Storage.setBestEndless(score);
    } else {
      newBest = score > Storage.bestLevelScore(level);
      Storage.setBestLevelScore(level, score);
    }
    overlays.add('over');
    _hud();
  }

  void pauseGame() {
    if (frozen || overlays.isActive('pause')) return;
    overlays.add('pause');
    paused = true;
  }

  void resumeGame() {
    overlays.remove('pause');
    paused = false;
  }

  void clearOverlays() {
    overlays.remove('pause');
    overlays.remove('clear');
    overlays.remove('over');
    paused = false;
  }

  int get best =>
      mode == GameMode.endless ? Storage.bestEndless : Storage.bestLevelScore(level);

  // ------------------------------------------------------------- helpers

  void _hud({bool force = true, double dt = 0}) {
    if (force) {
      hudTick.value++;
      _hudAcc = 0;
      return;
    }
    _hudAcc += dt;
    if (_hudAcc >= 0.06) {
      _hudAcc = 0;
      hudTick.value++;
    }
  }

  void _haptic(int kind) {
    if (!Storage.haptics) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastHaptic < 60) return;
    _lastHaptic = now;
    switch (kind) {
      case 0:
        HapticFeedback.lightImpact();
      case 1:
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.heavyImpact();
    }
  }

  bool get built => _built;

  @override
  void onRemove() {
    hudTick.dispose();
    super.onRemove();
  }
}

