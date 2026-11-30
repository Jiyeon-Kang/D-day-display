import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'christmas_ornament.dart';
import 'tree_season.dart';

/// Deterministic, opaque artwork used for the iOS primary and alternate icons.
/// Day zero is the bare monochrome tree; days 1–25 add the scene's ornaments.
class SeasonalAppIconPainter extends CustomPainter {
  const SeasonalAppIconPainter({required this.day, this.label})
      : assert(day >= 0 && day <= 25);

  final int day;
  final String? label;

  String get caption =>
      label ?? (day == 25 ? 'merry christmas!' : 'D-${25 - math.max(1, day)}');

  int get ornamentCount => day * 3 ~/ 2;
  bool get showStar => day == 25;

  static const _designSize = 1024.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _designSize, size.height / _designSize);
    final progress = day / 25;
    final background =
        Color.lerp(const Color(0xff101010), const Color(0xff081a16), progress)!;
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, 1024, 1024), Paint()..color = background);
    canvas.drawCircle(
        const Offset(512, 520),
        550,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(
                  const Color(0xff202020), const Color(0xff173b2d), progress)!,
              background,
            ],
          ).createShader(const Rect.fromLTWH(-38, -30, 1100, 1100)));

    final random = math.Random(407);
    for (var index = 0; index < 38; index++) {
      final point = Offset(
          65 + random.nextDouble() * 894, 65 + random.nextDouble() * 880);
      canvas.drawCircle(
          point,
          1.8 + random.nextDouble() * 1.7,
          Paint()
            ..color = Color.lerp(
                    const Color(0xff666666), const Color(0xff6b9384), progress)!
                .withOpacity(0.55));
    }

    canvas.save();
    if (caption.isNotEmpty) {
      canvas.translate(51.2, 0);
      canvas.scale(0.9, 0.85);
    }
    _paintTree(canvas, progress);
    if (day >= 7) _paintGarlands(canvas, progress);
    _paintOrnaments(canvas);
    if (showStar) _paintStar(canvas);
    canvas.restore();
    if (caption.isNotEmpty) _paintCaption(canvas, caption);
    canvas.restore();
  }

  void _paintTree(Canvas canvas, double progress) {
    final trunk =
        Color.lerp(const Color(0xff777777), const Color(0xffb88b61), progress)!;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(478, 815, 68, 98), const Radius.circular(12)),
        Paint()..color = trunk);

    final silhouette = Path();
    for (final tier in const [
      [512.0, 170.0, 360.0, 390.0, 664.0],
      [512.0, 300.0, 270.0, 540.0, 754.0],
      [512.0, 435.0, 180.0, 690.0, 844.0],
      [512.0, 565.0, 105.0, 850.0, 919.0],
    ]) {
      final layer = Path()
        ..moveTo(tier[0], tier[1])
        ..lineTo(tier[2], tier[3])
        ..quadraticBezierTo(512, tier[3] + 26, tier[4], tier[3])
        ..close();
      silhouette.addPath(layer, Offset.zero);
    }
    silhouette.fillType = PathFillType.nonZero;
    canvas.drawPath(
        silhouette,
        Paint()
          ..color = Color.lerp(
              const Color(0xff252525), const Color(0xff123e29), progress)!);

    final paths = List.generate(5, (_) => Path());
    final random = math.Random(714);
    for (var y = 180.0; y <= 865; y += 14.5) {
      for (var x = 110.0; x <= 920; x += 14.5) {
        final point = Offset(x + (random.nextDouble() - 0.5) * 6,
            y + (random.nextDouble() - 0.5) * 6);
        final shade = random.nextInt(paths.length);
        final radius = 2.4 + random.nextDouble() * 1.4;
        if (!silhouette.contains(point)) continue;
        paths[shade].addOval(Rect.fromCircle(center: point, radius: radius));
      }
    }
    const grays = [0xff7f7f7f, 0xffa3a3a3, 0xff666666, 0xff909090, 0xffb6b6b6];
    const greens = [0xff48a77a, 0xff88d1a7, 0xff2f7856, 0xff5dbe8b, 0xffa2e3bb];
    for (var shade = 0; shade < paths.length; shade++) {
      canvas.drawPath(
          paths[shade],
          Paint()
            ..color = Color.lerp(
                Color(grays[shade]), Color(greens[shade]), progress)!);
    }
  }

  void _paintGarlands(Canvas canvas, double progress) {
    final dots = Path();
    for (final row in const [
      [405.0, 135.0],
      [555.0, 225.0],
      [705.0, 310.0],
      [815.0, 365.0],
    ]) {
      for (var t = -1.0; t <= 1; t += 0.042) {
        final y = row[0] + 30 * (1 - t * t);
        dots.addOval(
            Rect.fromCircle(center: Offset(512 + t * row[1], y), radius: 3.6));
      }
    }
    canvas.drawPath(
        dots,
        Paint()
          ..color = Color.lerp(
              const Color(0xff956b73), const Color(0xffef667b), progress)!);
  }

  void _paintOrnaments(Canvas canvas) {
    final slots = <Offset>[];
    for (final row in const [
      [335.0, 3.0, 67.0],
      [460.0, 5.0, 68.0],
      [585.0, 7.0, 70.0],
      [710.0, 10.0, 62.0],
      [815.0, 12.0, 62.0],
    ]) {
      final count = row[1].toInt();
      // Fill each bough from its center outward, with a permanent slot order.
      final offsets =
          List.generate(count, (index) => (index - (count - 1) / 2) * row[2])
            ..sort((a, b) {
              final distance = a.abs().compareTo(b.abs());
              return distance == 0 ? a.compareTo(b) : distance;
            });
      slots.addAll(offsets.map((x) => Offset(512 + x, row[0])));
    }
    for (var index = 0; index < ornamentCount; index++) {
      final center = slots[index];
      final sprite =
          getChristmasOrnamentSprite(TreeSeason.ornamentKindForIndex(index));
      canvas.drawCircle(center, 33,
          Paint()..color = const Color(0xff10251b).withOpacity(0.85));
      canvas.drawLine(
          center - const Offset(0, 36),
          center - const Offset(0, 24),
          Paint()
            ..color = const Color(0xffcfae6a)
            ..strokeWidth = 2.8);
      final paths =
          List.generate(christmasOrnamentColors.length, (_) => Path());
      for (final dot in sprite.dots) {
        paths[dot.color].addOval(Rect.fromCircle(
            center: center + Offset(dot.x * 3.5, dot.y * 3.5), radius: 1.5));
      }
      for (var color = 0; color < paths.length; color++) {
        canvas.drawPath(
            paths[color], Paint()..color = christmasOrnamentColors[color]);
      }
    }
  }

  void _paintStar(Canvas canvas) {
    const center = Offset(512, 126);
    final path = Path();
    for (var point = 0; point < 10; point++) {
      final angle = -math.pi / 2 + point * math.pi / 5;
      final radius = point.isEven ? 52.0 : 23.0;
      final tip = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (point == 0) {
        path.moveTo(tip.dx, tip.dy);
      } else {
        path.lineTo(tip.dx, tip.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xffffdb78));
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xfffff0bc)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    final random = math.Random(54);
    for (var point = 0; point < 55; point++) {
      final offset = center +
          Offset((random.nextDouble() - 0.5) * 80,
              (random.nextDouble() - 0.5) * 80);
      if (path.contains(offset)) {
        canvas.drawCircle(
            offset, 1.4, Paint()..color = const Color(0xffb88636));
      }
    }
  }

  void _paintCaption(Canvas canvas, String caption) {
    final lines =
        caption == 'merry christmas!' ? ['merry', 'christmas!'] : [caption];
    final step = lines.length == 1 ? 17.0 : 13.0;
    final top = lines.length == 1 ? 838.0 : 818.0;
    final paint = Paint()
      ..color = day == 0 ? const Color(0xffdddddd) : const Color(0xffb4e7d0);
    for (var line = 0; line < lines.length; line++) {
      final text = lines[line];
      final glyphs = text.split('').map(_captionRows).toList();
      final width =
          glyphs.fold<int>(0, (sum, rows) => sum + rows.first.length + 1) - 1;
      final left = (1024 - width * step) / 2;
      var offset = 0;
      for (var letter = 0; letter < text.length; letter++) {
        final rows = glyphs[letter];
        if (day == 25) {
          paint.color =
              letter.isEven ? const Color(0xff65d69b) : const Color(0xffea6573);
          if (text[letter] == '!') paint.color = const Color(0xffffdb78);
        }
        for (var y = 0; y < rows.length; y++) {
          for (var x = 0; x < rows[y].length; x++) {
            if (rows[y][x] == '1') {
              canvas.drawCircle(
                  Offset(left + (offset + x) * step,
                      top + line * step * 7 + y * step),
                  step * 0.36,
                  paint);
            }
          }
        }
        offset += rows.first.length + 1;
      }
    }
  }

  @override
  bool shouldRepaint(SeasonalAppIconPainter oldDelegate) =>
      day != oldDelegate.day || label != oldDelegate.label;
}

List<String> _captionRows(String letter) {
  final glyph = _captionGlyphs[letter] ?? _captionGlyphs[' ']!;
  if (glyph.contains('/')) return glyph.split('/');
  return List.generate(7, (row) => glyph.substring(row * 5, row * 5 + 5));
}

const _captionGlyphs = {
  ' ': '00000000000000000000000000000000000',
  '-': '00000000000000011111000000000000000',
  '!': '00100001000010000100001000000000100',
  'D': '11110100011000110001100011000111110',
  '0': '01110100011001110101110011000101110',
  '1': '00100011000010000100001000010001110',
  '2': '01110100010000100010001000100011111',
  '3': '11110000010000101110000010000111110',
  '4': '00010001100101010010111110001000010',
  '5': '11111100001000011110000010000111110',
  '6': '01110100001000011110100011000101110',
  '7': '11111000010001000100010000100001000',
  '8': '01110100011000101110100011000101110',
  '9': '01110100011000101111000010000101110',
  'M': '10001110111010110101100011000110001',
  'E': '11111100001000011110100001000011111',
  'R': '11110100011000111110101001001010001',
  'Y': '10001100010101000100001000010000100',
  'C': '01111100001000010000100001000001111',
  'H': '10001100011000111111100011000110001',
  'I': '01110001000010000100001000010001110',
  'S': '01111100001000001110000010000111110',
  'T': '11111001000010000100001000010000100',
  'A': '01110100011000111111100011000110001',
  'm': '00000/11010/10101/10101/10101/10101/00000',
  'e': '00000/01110/10001/11111/10000/01111/00000',
  'r': '0000/1011/1100/1000/1000/1000/0000',
  'y': '00000/10001/10001/10001/01111/00001/01110',
  'c': '00000/01111/10000/10000/10000/01111/00000',
  'h': '10000/10000/10110/11001/10001/10001/00000',
  'i': '1/0/1/1/1/1/0',
  's': '00000/01111/10000/01110/00001/11110/00000',
  't': '010/111/010/010/010/001/000',
  'a': '00000/01110/00001/01111/10001/01111/00000',
};
