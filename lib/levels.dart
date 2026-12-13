import 'dart:math';

/// Level patterns. One char per cell, 10 columns, max 12 rows.
/// '.' empty  '1' normal  '2' tough  '3' steel  'X' unbreakable
/// 'E' explosive  'M' moving
class Levels {
  Levels._();

  static const int cols = 10;
  static const int maxRows = 12;
  static const int count = 40;

  static const List<List<String>> _hand = [
    // 1
    [
      '1111111111',
      '1111111111',
    ],
    // 2
    [
      '1111111111',
      '1.1.1.1.1.',
      '1111111111',
    ],
    // 3
    [
      '2222222222',
      '1111111111',
      '1111111111',
      '1111111111',
    ],
    // 4
    [
      '1111111111',
      '1........1',
      '1111111111',
      '1........1',
      '1111111111',
    ],
    // 5
    [
      '2222222222',
      '1111111111',
      '2222222222',
      '1111111111',
      '2222222222',
    ],
    // 6 pyramid
    [
      '....11....',
      '...1111...',
      '..112211..',
      '.11222211.',
      '1122222211',
    ],
    // 7 checkerboard
    [
      '1.1.1.1.1.',
      '.2.2.2.2.2',
      '1.1.1.1.1.',
      '.2.2.2.2.2',
      '1.1.1.1.1.',
    ],
    // 8 diamond
    [
      '....11....',
      '...1221...',
      '..122221..',
      '.12222221.',
      '..122221..',
      '...1221...',
      '....11....',
    ],
    // 9 gates
    [
      '1111111111',
      '1..1111..1',
      '1.X1111X.1',
      '1111111111',
      '.11....11.',
    ],
    // 10 explosive scatter
    [
      '1111111111',
      '11E1111E11',
      '1111111111',
      '11E1111E11',
      '1111111111',
    ],
    // 11 movers
    [
      '2222222222',
      '..........',
      '.M......M.',
      '..........',
      '1111111111',
      '1111111111',
    ],
    // 12 heart
    [
      '.11....11.',
      '1111..1111',
      '1112211111',
      '1111111111',
      '.11111111.',
      '..111111..',
      '...1111...',
      '....11....',
    ],
    // 13 spiral
    [
      '2222222222',
      '2........2',
      '2.111111.2',
      '2.1....1.2',
      '2.1.EE.1.2',
      '2.1....1.2',
      '2.111111.2',
      '2........2',
      '2222222222',
    ],
    // 14 cross
    [
      '3........3',
      '.3......3.',
      '..3....3..',
      '...3..3...',
      '....33....',
      '...3..3...',
      '..3....3..',
      '.3......3.',
      '3........3',
    ],
    // 15 staircase
    [
      '222.......',
      '.222......',
      '..222.....',
      '...2E2....',
      '....222...',
      '.....222..',
      '......222.',
      '.......222',
    ],
    // 16 fortress
    [
      '3333333333',
      '3........3',
      '3.222222.3',
      '3.2E..E2.3',
      '3.222222.3',
      '3........3',
      '3333333333',
    ],
    // 17 arrows
    [
      '....22....',
      '...2222...',
      '..22..22..',
      '.22....22.',
      '2222222222',
      '...1111...',
      '...1111...',
    ],
    // 18 pillars
    [
      '1111111111',
      '1X11..11X1',
      '1111111111',
      '2222222222',
      '1X11EE11X1',
      '1111111111',
    ],
    // 19 waves
    [
      '.1.1.1.1.1',
      '1.1.1.1.1.',
      '.2.2.2.2.2',
      '2.2.2.2.2.',
      '.3.3.3.3.3',
      '..M....M..',
    ],
    // 20 prism core
    [
      '....33....',
      '...3223...',
      '..322223..',
      '.32211223.',
      '3221EE1223',
      '.32211223.',
      '..322223..',
      '...3223...',
      '....33....',
    ],
  ];

  /// Pattern for a 1-based level number.
  static List<String> pattern(int level) {
    final l = level.clamp(1, count);
    if (l <= _hand.length) return _hand[l - 1];
    return _generate(l);
  }

  /// Mirror-symmetric procedural pattern from a seeded Random.
  static List<String> _generate(int level) {
    final rnd = Random(level * 7919);
    final d = ((level - _hand.length) / (count - _hand.length)).clamp(0.0, 1.0);
    final rows = 6 + rnd.nextInt(5);
    final mode = rnd.nextInt(5);
    final out = <String>[];

    for (var r = 0; r < rows; r++) {
      final sb = StringBuffer();
      var movers = 0;
      for (var c = 0; c < 5; c++) {
        var filled = true;
        switch (mode) {
          case 0:
            filled = rnd.nextDouble() < 0.58 + 0.28 * d;
          case 1:
            filled = (r + c).isEven || rnd.nextDouble() < 0.35;
          case 2:
            filled = c >= (rows - 1 - r) ~/ 2;
          case 3:
            filled = (r + c) % 3 != 0;
          default:
            filled = (c + 1) * 1.6 >= (r - rows / 2).abs();
        }
        if (!filled) {
          sb.write('.');
          continue;
        }
        final v = rnd.nextDouble();
        if (v < 0.05 + 0.04 * d) {
          sb.write('X');
        } else if (v < 0.14 + 0.09 * d) {
          sb.write('E');
        } else if (v < 0.18 + 0.05 * d && movers == 0) {
          movers++;
          sb.write('M');
        } else if (v < 0.34 + 0.24 * d) {
          sb.write('3');
        } else if (v < 0.62 + 0.20 * d) {
          sb.write('2');
        } else {
          sb.write('1');
        }
      }
      final half = sb.toString();
      out.add(half + String.fromCharCodes(half.codeUnits.reversed));
    }

    var breakable = 0;
    for (final row in out) {
      for (var i = 0; i < row.length; i++) {
        final ch = row[i];
        if (ch != '.' && ch != 'X') breakable++;
      }
    }
    if (breakable < 10) {
      return const ['2222222222', '1111111111', '1122221111', '1111111111'];
    }
    return out;
  }

  /// A single random row for endless mode (difficulty 0..1).
  static String endlessRow(Random rnd, double d) {
    final sb = StringBuffer();
    for (var c = 0; c < 5; c++) {
      if (rnd.nextDouble() > 0.72 + 0.2 * d) {
        sb.write('.');
        continue;
      }
      final v = rnd.nextDouble();
      if (v < 0.04 + 0.04 * d) {
        sb.write('X');
      } else if (v < 0.13 + 0.07 * d) {
        sb.write('E');
      } else if (v < 0.30 + 0.25 * d) {
        sb.write('3');
      } else if (v < 0.60 + 0.20 * d) {
        sb.write('2');
      } else {
        sb.write('1');
      }
    }
    final half = sb.toString();
    return half + String.fromCharCodes(half.codeUnits.reversed);
  }
}
