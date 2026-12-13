import 'package:shared_preferences/shared_preferences.dart';
import 'levels.dart';

class Storage {
  Storage._();
  static SharedPreferences? _p;

  static Future<void> init() async {
    _p ??= await SharedPreferences.getInstance();
  }

  static int get unlocked => (_p?.getInt('unlocked') ?? 1).clamp(1, Levels.count);

  static Future<void> unlock(int level) async {
    if (level <= Levels.count && level > unlocked) {
      await _p?.setInt('unlocked', level);
    }
  }

  static int stars(int level) => _p?.getInt('stars_$level') ?? 0;

  static Future<void> setStars(int level, int s) async {
    if (s > stars(level)) await _p?.setInt('stars_$level', s);
  }

  static int get totalStars {
    var t = 0;
    for (var i = 1; i <= Levels.count; i++) {
      t += stars(i);
    }
    return t;
  }

  static int bestLevelScore(int level) => _p?.getInt('bscore_$level') ?? 0;

  static Future<void> setBestLevelScore(int level, int s) async {
    if (s > bestLevelScore(level)) await _p?.setInt('bscore_$level', s);
  }

  static int get bestEndless => _p?.getInt('best_endless') ?? 0;

  static Future<void> setBestEndless(int s) async {
    if (s > bestEndless) await _p?.setInt('best_endless', s);
  }

  static bool get haptics => _p?.getBool('haptics') ?? true;

  static Future<void> setHaptics(bool v) async => _p?.setBool('haptics', v);
}
