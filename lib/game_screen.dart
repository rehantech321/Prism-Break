import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'components.dart';
import 'levels.dart';
import 'prism_game.dart';
import 'storage.dart';
import 'theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.mode, this.level = 1});

  final GameMode mode;
  final int level;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final PrismGame game =
      PrismGame(mode: widget.mode, firstLevel: widget.level);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) game.pauseGame();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent || e is KeyRepeatEvent) {
      if (k == LogicalKeyboardKey.arrowLeft) {
        game.keyDir = -1;
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowRight) {
        game.keyDir = 1;
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.space) {
        game.launch();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.escape) {
        game.pauseGame();
        return KeyEventResult.handled;
      }
    } else if (e is KeyUpEvent) {
      if (k == LogicalKeyboardKey.arrowLeft && game.keyDir == -1) {
        game.keyDir = 0;
      }
      if (k == LogicalKeyboardKey.arrowRight && game.keyDir == 1) {
        game.keyDir = 0;
      }
    }
    return KeyEventResult.ignored;
  }

  bool get _blocked => game.paused || game.frozen;

  void _pointer(double x, double y, {bool down = false}) {
    if (_blocked) return;
    if (down && y < game.topInset) return;
    game.movePaddleTo(x);
    if (down) game.launch();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    game.setInsets(pad.top + 84, pad.bottom);

    return Scaffold(
      backgroundColor: PB.bg0,
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) =>
              _pointer(e.localPosition.dx, e.localPosition.dy, down: true),
          onPointerMove: (e) => _pointer(e.localPosition.dx, e.localPosition.dy),
          child: GameWidget<PrismGame>(
            game: game,
            overlayBuilderMap: {
              'hud': (ctx, g) => _Hud(game: g),
              'pause': (ctx, g) => _PauseCard(game: g),
              'clear': (ctx, g) => _ClearCard(game: g),
              'over': (ctx, g) => _OverCard(game: g),
            },
            initialActiveOverlays: const ['hud'],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------- HUD

class _Hud extends StatelessWidget {
  const _Hud({required this.game});
  final PrismGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: game.hudTick,
      builder: (context, _, _) {
        final timed = game.timers.entries.toList();
        return SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 86,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _Chip(
                          label: game.mode == GameMode.endless
                              ? 'ENDLESS'
                              : 'LEVEL ${game.level}',
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${game.score}',
                          maxLines: 1,
                          style: PB.title(30).copyWith(
                            shadows: [
                              Shadow(
                                color: PB.cyan.withValues(alpha: 0.55),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 86,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: game.pauseGame,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16)),
                            ),
                            child: const Icon(Icons.pause_rounded,
                                color: Colors.white, size: 24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (var i = 0; i < min(game.lives, 6); i++)
                      const Padding(
                        padding: EdgeInsets.only(right: 2),
                        child: Icon(Icons.favorite_rounded,
                            color: PB.red, size: 16),
                      ),
                    if (game.shield)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.shield_rounded,
                            color: PB.green, size: 16),
                      ),
                    const Spacer(),
                    if (game.comboMult >= 2)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text('x${game.comboMult}',
                            style: PB.label(18, c: PB.yellow)),
                      ),
                    for (final e in timed)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: _PowerPill(
                          type: e.key,
                          progress: (e.value /
                                  (kPowerDurations[e.key] ?? 1))
                              .clamp(0.0, 1.0),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Text(label,
            maxLines: 1, style: PB.label(11, c: Colors.white70)),
      );
}

class _PowerPill extends StatelessWidget {
  const _PowerPill({required this.type, required this.progress});
  final PowerType type;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final c = powerColor[type]!;
    return SizedBox(
      width: 28,
      height: 28,
      child: CustomPaint(
        painter: _RingPainter(progress, c),
        child: Center(
          child: Text(powerGlyph[type]!, style: PB.label(12, c: Colors.white)),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.p, this.color);
  final double p;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final bg = Paint()..color = color.withValues(alpha: 0.22);
    canvas.drawCircle(c, r - 1, bg);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r - 2), -pi / 2,
        2 * pi * p, false, ring);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.p != p || old.color != color;
}

// ------------------------------------------------------------------ Cards

class _Scrim extends StatelessWidget {
  const _Scrim({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withValues(alpha: 0.66),
        alignment: Alignment.center,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
              child: child,
            ),
          ),
        ),
      );
}

class _PauseCard extends StatelessWidget {
  const _PauseCard({required this.game});
  final PrismGame game;

  @override
  Widget build(BuildContext context) => _Scrim(
        child: PrismCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('PAUSED', style: PB.title(30)),
              const SizedBox(height: 20),
              PrismButton(
                label: 'RESUME',
                width: double.infinity,
                onTap: game.resumeGame,
              ),
              const SizedBox(height: 14),
              PrismButton(
                label: 'RESTART',
                colors: const [PB.orange, Color(0xFFE2651B)],
                width: double.infinity,
                onTap: () {
                  game.clearOverlays();
                  game.retry();
                },
              ),
              const SizedBox(height: 14),
              PrismButton(
                label: 'HOME',
                colors: const [PB.panel2, PB.panel],
                width: double.infinity,
                onTap: () {
                  game.clearOverlays();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
            ],
          ),
        ),
      );
}

class _ClearCard extends StatelessWidget {
  const _ClearCard({required this.game});
  final PrismGame game;

  @override
  Widget build(BuildContext context) {
    final last = game.level >= Levels.count;
    return _Scrim(
      child: PrismCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('LEVEL ${game.level}', style: PB.label(14, c: Colors.white70)),
            const SizedBox(height: 2),
            Text('CLEAR!', style: PB.title(34).copyWith(color: PB.cyan)),
            const SizedBox(height: 14),
            _BouncyStars(stars: game.stars),
            const SizedBox(height: 14),
            Text('${game.score}', style: PB.title(32)),
            Text('BEST ${game.best}',
                style: PB.label(12, c: Colors.white54)),
            if (game.newBest) ...[
              const SizedBox(height: 8),
              const _NewBestBadge(),
            ],
            const SizedBox(height: 20),
            if (!last)
              PrismButton(
                label: 'NEXT LEVEL',
                width: double.infinity,
                onTap: () {
                  game.clearOverlays();
                  game.nextLevel();
                },
              ),
            if (!last) const SizedBox(height: 12),
            PrismButton(
              label: 'RETRY',
              colors: const [PB.orange, Color(0xFFE2651B)],
              width: double.infinity,
              height: 52,
              fontSize: 18,
              onTap: () {
                game.clearOverlays();
                game.retry();
              },
            ),
            const SizedBox(height: 12),
            PrismButton(
              label: 'LEVELS',
              colors: const [PB.panel2, PB.panel],
              width: double.infinity,
              height: 52,
              fontSize: 18,
              onTap: () {
                game.clearOverlays();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _OverCard extends StatelessWidget {
  const _OverCard({required this.game});
  final PrismGame game;

  @override
  Widget build(BuildContext context) => _Scrim(
        child: PrismCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('GAME OVER', style: PB.title(30).copyWith(color: PB.red)),
              const SizedBox(height: 16),
              Text('${game.score}', style: PB.title(40)),
              const SizedBox(height: 2),
              Text('BEST ${game.best}', style: PB.label(13, c: Colors.white54)),
              if (game.newBest) ...[
                const SizedBox(height: 10),
                const _NewBestBadge(),
              ],
              const SizedBox(height: 22),
              PrismButton(
                label: 'PLAY AGAIN',
                width: double.infinity,
                onTap: () {
                  game.clearOverlays();
                  game.retry();
                },
              ),
              const SizedBox(height: 12),
              PrismButton(
                label: 'HOME',
                colors: const [PB.panel2, PB.panel],
                width: double.infinity,
                height: 52,
                fontSize: 18,
                onTap: () {
                  game.clearOverlays();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
            ],
          ),
        ),
      );
}

class _NewBestBadge extends StatelessWidget {
  const _NewBestBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [PB.yellow, PB.orange]),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text('NEW BEST!',
            style: PB.label(12, c: Color(0xFF2A1A00), w: FontWeight.w900)),
      );
}

class _BouncyStars extends StatefulWidget {
  const _BouncyStars({required this.stars});
  final int stars;

  @override
  State<_BouncyStars> createState() => _BouncyStarsState();
}

class _BouncyStarsState extends State<_BouncyStars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(builder: (_) {
                final t = ((_c.value - i * 0.22) / 0.4).clamp(0.0, 1.0);
                final s = Curves.elasticOut.transform(t);
                return Transform.scale(
                  scale: s,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: StarIcon(filled: i < widget.stars, size: 46),
                  ),
                );
              }),
          ],
        ),
      );
}

/// Convenience launcher used by the other screens.
Future<void> openGame(BuildContext context,
    {required GameMode mode, int level = 1}) async {
  await Storage.init();
  if (!context.mounted) return;
  await Navigator.of(context).push(fadeRoute<void>(
    GameScreen(mode: mode, level: level),
  ));
}

