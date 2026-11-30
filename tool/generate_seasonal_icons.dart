// Run with: flutter test --no-pub tool/generate_seasonal_icons.dart
// This explicit generator is outside test/ so normal tests never rewrite assets.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:d_day_display/seasonal_app_icon_painter.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _render(int day, int pixels) async {
  final recorder = ui.PictureRecorder();
  SeasonalAppIconPainter(day: day).paint(
      ui.Canvas(recorder), ui.Size(pixels.toDouble(), pixels.toDouble()));
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(pixels, pixels);
  } finally {
    picture.dispose();
  }
}

Future<void> _writeImage(ui.Image image, File output) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await output.writeAsBytes(data!.buffer.asUint8List());
}

Future<ui.Image> _resize(ui.Image source, int size) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
      source,
      ui.Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(size, size);
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('generate opaque iOS seasonal app icon assets and contact sheet',
      () async {
    final assets = Directory('ios/Runner/Assets.xcassets');
    final template = jsonDecode(
        await File('${assets.path}/AppIcon.appiconset/Contents.json')
            .readAsString()) as Map<String, dynamic>;
    final images = (template['images'] as List).cast<Map<String, dynamic>>();
    final previews = Directory('build/previews');
    await previews.create(recursive: true);
    final sheetRecorder = ui.PictureRecorder();
    final sheet = ui.Canvas(sheetRecorder);
    sheet.drawColor(const ui.Color(0xffe4e7e5), ui.BlendMode.src);
    const cell = 180;
    const gap = 14;
    for (var day = 0; day <= 25; day++) {
      final name = day == 0
          ? 'AppIcon'
          : 'ChristmasDay${day.toString().padLeft(2, '0')}';
      final destination = Directory('${assets.path}/$name.appiconset');
      await destination.create(recursive: true);
      await File('${destination.path}/Contents.json').writeAsString(
          '${const JsonEncoder.withIndent('  ').convert(template)}\n');
      final image = await _render(day, 1024);
      try {
        final writtenSizes = <String>{};
        for (final variant in images) {
          final filename = variant['filename'] as String;
          if (!writtenSizes.add(filename)) continue;
          final points =
              double.parse((variant['size'] as String).split('x')[0]);
          final scale =
              int.parse((variant['scale'] as String).replaceAll('x', ''));
          final pixels = (points * scale).round();
          if (pixels == 1024) {
            await _writeImage(image, File('${destination.path}/$filename'));
          } else {
            final scaled = await _resize(image, pixels);
            try {
              await _writeImage(scaled, File('${destination.path}/$filename'));
            } finally {
              scaled.dispose();
            }
          }
        }
        final x = gap + (day % 6) * (cell + gap);
        final y = gap + (day ~/ 6) * (cell + gap);
        sheet.drawImageRect(
            image,
            const ui.Rect.fromLTWH(0, 0, 1024, 1024),
            ui.Rect.fromLTWH(
                x.toDouble(), y.toDouble(), cell.toDouble(), cell.toDouble()),
            ui.Paint()..filterQuality = ui.FilterQuality.high);
        if ([0, 1, 7, 12, 24, 25].contains(day)) {
          await _writeImage(
              image,
              File(
                  '${previews.path}/seasonal_icon_day${day.toString().padLeft(2, '0')}.png'));
        }
      } finally {
        image.dispose();
      }
    }
    final picture = sheetRecorder.endRecording();
    final image =
        await picture.toImage(6 * (cell + gap) + gap, 5 * (cell + gap) + gap);
    try {
      await _writeImage(image, File('${previews.path}/seasonal_icons.png'));
    } finally {
      image.dispose();
      picture.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
