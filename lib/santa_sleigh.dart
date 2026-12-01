import 'dart:math' as math;

import 'package:flutter/rendering.dart';

const _colors = [
  Color(0xffea6573), // Santa's red coat and sleigh.
  Color(0xfffff4e6), // Hat trim and beard.
  Color(0xffffcfaa), // Face.
  Color(0xfff4cf79), // Runners, reins and bells.
  Color(0xffbd875b), // Rudolph's coat.
  Color(0xffe0b883), // Antlers and muzzle.
  Color(0xff354454), // Boots and eyes.
  Color(0xff8ec89f), // Gift sack.
  Color(0xffff667d), // Bright red nose.
];

const _ink = {
  'r': 0,
  'w': 1,
  'f': 2,
  'g': 3,
  'b': 4,
  'a': 5,
  'd': 6,
  's': 7,
  'n': 8,
};

// Side-on silhouettes face right: Santa sits in a curled red/gold sleigh,
// with a green sack behind him and a red-nosed, antlered reindeer in front.
const _sleigh = [
  '.......................rrr..............',
  '.....................rrrrrr............',
  '....................rrrrrrrr...........',
  '...................rrrrrrrrrww.........',
  '...................wwwwwwwww...........',
  '....................fffffff............',
  '....................ffffdff............',
  '...................wwfffffff...........',
  '........ssss.......wwwwwff.............',
  '.......ssssss.......wwwww..............',
  '......ssssssss.....rrwwwrr.............',
  '.....ssssssssss...rrrrwrrrrr............',
  '.....ssssssssss...rrgrwrrrrrff..........',
  '......ssssssss....rrrgwrrr.ffff.........',
  '......ssssssss....rrrdrrrr..............',
  '.......ssssss.....rrrrrrrr..............',
  '.....grrrrrrrrrrrrrrrrrrrr.........gg...',
  '....grrrrrrrrrrrrrrrrrrrrrr.......grrg..',
  '.....rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrg...',
  '......rrrrrrrrrrrrrrrrrrrrrrrrrrrrg....',
  '.......grrrrrrrrgrrrrrrrrrrrrrrrrg.....',
  '........gggggggggggggggggggggggg.......',
  '...........gg.............gg...........',
  '...........gg.............gg...........',
  '.....g.....gg.............gg.......g...',
  '......ggggggggggggggggggggggggggggg....',
  '........ggggggggggggggggggggggggg......',
];

const _rudolph = [
  '..................a.....a.......',
  '..................aa...aa.......',
  '.................a.aa.aa.a......',
  '..................aaaaaa........',
  '....................aa..........',
  '...................bbbbb........',
  '..................bbbbbbbb......',
  '..................bbdbbbbann....',
  '...................bbbbbaann....',
  '..................bbbbbaaa......',
  '.................bbbrbb.........',
  '.....bb.........bbbbgb..........',
  '....bbbbbbbbbbbbbbbbbb..........',
  '...bbbbbbbbbbbbbbbbbbb..........',
  '..bbbbbbbbbbbbbbbbbbb...........',
  '...bbbbbbbbbbbbbbbbb............',
  '....bbbbbbbbbbbbbbbb............',
  '.....bbbbbbbbbbbbbb.............',
  '......bb........bb..............',
];

List<Path> _spritePaths() {
  final paths = List.generate(_colors.length, (_) => Path());
  void add(List<String> rows, double left, double top) {
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        final color = _ink[rows[y][x]];
        if (color == null) continue;
        paths[color].addRect(
            Rect.fromLTWH(left + x + 0.09, top + y + 0.14, 0.82, 0.72));
      }
    }
  }

  add(_sleigh, 0, 3);
  add(_rudolph, 53, 0);
  return paths;
}

final _sprites = _spritePaths();

/// A single dotted flight, drawn in forest coordinates before the tree paths.
class SantaSleighPainter {
  static const duration = 8.0;
  static const _width = 114.0; // Includes the trailing sparkles.
  static const _height = 31.0;
  final _paints = [for (final color in _colors) Paint()..color = color];

  Rect? boundsAt(Size size, double elapsed) {
    if (size.isEmpty || elapsed < 0 || elapsed >= duration) return null;
    final unit = (size.width / 393).clamp(0.75, 1.25) * 1.9;
    final progress = elapsed / duration;
    final width = _width * unit;
    final height = _height * unit;
    final centerY =
        size.height * (0.45 - math.sin(progress * math.pi) * 0.045) +
            math.sin(elapsed * 2.6) * 2;
    return Rect.fromLTWH(-width + (size.width + width) * progress,
        centerY - height / 2, width, height);
  }

  void paint(Canvas canvas, Size size, double elapsed) {
    final bounds = boundsAt(size, elapsed);
    if (bounds == null) return;
    canvas.save();
    final unit = bounds.width / _width;
    canvas.translate(bounds.left + 28 * unit, bounds.top);
    canvas.scale(unit);
    for (var color = 0; color < _sprites.length; color++) {
      canvas.drawPath(_sprites[color], _paints[color]);
    }

    final reins = Path();
    for (var i = 0; i < 27; i++) {
      final t = i / 26;
      reins.addRect(Rect.fromCenter(
          center: Offset(32 + t * 40, 16 - t * 5 + math.sin(t * math.pi) * 4),
          width: 0.62,
          height: 0.54));
    }
    canvas.drawPath(reins, _paints[3]);

    // Alternating pairs of little legs give Rudolph a gentle airborne gallop.
    final legs = Path();
    final hooves = Path();
    for (var leg = 0; leg < 4; leg++) {
      final hip = Offset(60 + (leg ~/ 2) * 12.0, 17);
      final stride = math.sin(elapsed * 6 + (leg.isEven ? 0 : math.pi)) * 4;
      final hoof = hip + Offset(stride + (leg < 2 ? -2 : 3), 8);
      for (var dot = 0; dot < 8; dot++) {
        legs.addRect(Rect.fromCenter(
            center: Offset.lerp(hip, hoof, dot / 8)!,
            width: 0.86,
            height: 0.72));
      }
      hooves.addRect(Rect.fromCenter(center: hoof, width: 1.7, height: 0.8));
    }
    canvas.drawPath(legs, _paints[4]);
    canvas.drawPath(hooves, _paints[6]);

    final sparkles = Path();
    for (var i = 0; i < 7; i++) {
      final pulse = 0.45 + 0.4 * math.sin(elapsed * 4 + i * 1.7);
      final center = Offset(-5 - i * 3.5, 22 + math.sin(i * 2.4) * 5);
      sparkles.addRect(Rect.fromCenter(
          center: center, width: pulse * 1.8, height: pulse * 0.65));
      sparkles.addRect(Rect.fromCenter(
          center: center, width: pulse * 0.65, height: pulse * 1.8));
    }
    canvas.drawPath(sparkles, _paints[3]);
    canvas.restore();
  }
}
