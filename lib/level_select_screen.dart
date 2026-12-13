import 'package:flutter/material.dart';

import 'game_screen.dart';
import 'levels.dart';
import 'prism_game.dart';
import 'storage.dart';
import 'theme.dart';

class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _sc = ScrollController();
  bool _jumped = false;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    _sc.dispose();
    super.dispose();
  }

  void _jumpToCurrent(double rowHeight) {
    if (_jumped) return;
    _jumped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_sc.hasClients) return;
      final row = ((Storage.unlocked - 1) ~/ 5);
      final target = (row - 1).clamp(0, 100) * rowHeight;
      _sc.jumpTo(target.clamp(0.0, _sc.position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = Storage.unlocked;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: PB.bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: Colors.white,
                    ),
                    Expanded(
                      child: Text('SELECT LEVEL',
                          textAlign: TextAlign.center,
                          style: PB.title(21)),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded,
                            color: PB.yellow, size: 18),
                        const SizedBox(width: 4),
                        Text('${Storage.totalStars}', style: PB.label(14)),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    const pad = 14.0;
                    const gap = 10.0;
                    final cell = (c.maxWidth - pad * 2 - gap * 4) / 5;
                    _jumpToCurrent(cell * 1.18 + gap);
                    return GridView.builder(
                      controller: _sc,
                      padding: const EdgeInsets.fromLTRB(pad, 4, pad, 24),
                      itemCount: Levels.count,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 5,
                        mainAxisSpacing: gap,
                        crossAxisSpacing: gap,
                        childAspectRatio: 1 / 1.18,
                      ),
                      itemBuilder: (context, i) {
                        final lvl = i + 1;
                        final locked = lvl > unlocked;
                        final stars = Storage.stars(lvl);
                        final current = lvl == unlocked;
                        final tile = _LevelTile(
                          level: lvl,
                          locked: locked,
                          stars: stars,
                          color: PB.rowColor(i),
                          onTap: locked
                              ? null
                              : () async {
                                  await openGame(context,
                                      mode: GameMode.levels, level: lvl);
                                  if (mounted) setState(() {});
                                },
                        );
                        if (!current) return tile;
                        return AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, child) => Transform.scale(
                            scale: 1 +
                                0.05 *
                                    Curves.easeInOut.transform(_pulse.value),
                            child: child,
                          ),
                          child: tile,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.locked,
    required this.stars,
    required this.color,
    required this.onTap,
  });

  final int level;
  final bool locked;
  final int stars;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final edge = Color.lerp(color, Colors.black, 0.5)!;
    return Opacity(
      opacity: locked ? 0.4 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: locked
                  ? [PB.panel2, PB.panel]
                  : [Color.lerp(color, Colors.white, 0.28)!, color],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: locked ? Colors.black54 : edge,
                  offset: const Offset(0, 5),
                  blurRadius: 0),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (locked)
                const Icon(Icons.lock_rounded, color: Colors.white70, size: 22)
              else
                Text('$level', style: PB.title(22)),
              const SizedBox(height: 3),
              if (!locked) StarsRow(stars: stars, size: 12),
            ],
          ),
        ),
      ),
    );
  }
}
