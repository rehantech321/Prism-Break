import 'package:flutter/material.dart';

import 'game_screen.dart';
import 'level_select_screen.dart';
import 'prism_game.dart';
import 'storage.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _haptics = Storage.haptics;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: PB.bgGradient),
        child: Stack(
          children: [
            const Positioned.fill(child: PrismBackdrop()),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final tight = c.maxHeight < 660;
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: c.maxHeight),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 28, vertical: tight ? 10 : 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(height: tight ? 10 : 30),
                            Text('PRISM',
                                style: PB.title(c.maxWidth * 0.17).copyWith(
                                  shadows: [
                                    Shadow(
                                        color: PB.cyan.withValues(alpha: 0.6),
                                        blurRadius: 24),
                                  ],
                                )),
                            Text('BREAK',
                                style: PB.title(c.maxWidth * 0.17).copyWith(
                                  color: PB.cyan,
                                  shadows: [
                                    Shadow(
                                        color: PB.violet.withValues(alpha: 0.7),
                                        blurRadius: 24),
                                  ],
                                )),
                            SizedBox(height: tight ? 22 : 40),
                            _StarsChip(stars: Storage.totalStars),
                            SizedBox(height: tight ? 22 : 38),
                            PrismButton(
                              label: 'PLAY',
                              width: double.infinity,
                              height: 70,
                              fontSize: 26,
                              pulse: true,
                              icon: Icons.play_arrow_rounded,
                              onTap: () async {
                                await Navigator.of(context).push(
                                    fadeRoute<void>(const LevelSelectScreen()));
                                if (mounted) setState(() {});
                              },
                            ),
                            const SizedBox(height: 18),
                            PrismButton(
                              label: 'ENDLESS',
                              sub: 'BEST ${Storage.bestEndless}',
                              colors: const [PB.orange, Color(0xFFE2651B)],
                              width: double.infinity,
                              height: 64,
                              fontSize: 21,
                              icon: Icons.all_inclusive_rounded,
                              onTap: () async {
                                await openGame(context,
                                    mode: GameMode.endless);
                                if (mounted) setState(() {});
                              },
                            ),
                            SizedBox(height: tight ? 20 : 34),
                            _HapticToggle(
                              value: _haptics,
                              onChanged: (v) async {
                                await Storage.setHaptics(v);
                                if (mounted) setState(() => _haptics = v);
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarsChip extends StatelessWidget {
  const _StarsChip({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: PB.yellow, size: 20),
            const SizedBox(width: 7),
            Text('$stars / 120', style: PB.label(15)),
          ],
        ),
      );
}

class _HapticToggle extends StatelessWidget {
  const _HapticToggle({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(value ? Icons.vibration_rounded : Icons.phonelink_erase_rounded,
                size: 18, color: value ? PB.cyan : Colors.white38),
            const SizedBox(width: 8),
            Text('HAPTICS',
                style: PB.label(13,
                    c: value ? Colors.white70 : Colors.white38)),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 46,
              height: 26,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: value
                    ? PB.cyan.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border:
                    Border.all(color: Colors.white.withValues(alpha: 0.16)),
              ),
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: value ? PB.cyan : Colors.white38,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      );
}
