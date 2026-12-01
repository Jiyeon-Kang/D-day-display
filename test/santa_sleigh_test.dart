import 'dart:ui' as ui;

import 'package:d_day_display/particle_forest.dart';
import 'package:d_day_display/santa_sleigh.dart';
import 'package:d_day_display/tree_season.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = ui.Size(393, 852);

Future<Uint8List> _render(void Function(ui.Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(ui.Canvas(recorder)
    ..scale(3)
    ..clipRect(ui.Offset.zero & _size));
  final picture = recorder.endRecording();
  final image = await picture.toImage(393 * 3, 852 * 3);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return Uint8List.fromList(data!.buffer.asUint8List());
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one flight enters from outside, arches behind trees, then exits fully',
      () {
    final sleigh = SantaSleighPainter();
    expect(sleigh.boundsAt(_size, -1), isNull);
    expect(sleigh.boundsAt(_size, 0)!.right, closeTo(0, 0.001));
    final middle = sleigh.boundsAt(_size, 4)!;
    expect(middle.center.dx, closeTo(_size.width / 2, 0.001));
    expect(middle.top, greaterThan(190));
    expect(middle.bottom, lessThan(430));
    expect(middle.width, inInclusiveRange(180, 250));
    var previousX = -double.infinity;
    for (var step = 0; step < 80; step++) {
      final bounds = sleigh.boundsAt(_size, step / 10)!;
      expect(bounds.left, greaterThan(previousX));
      previousX = bounds.left;
    }
    expect(sleigh.boundsAt(_size, 7.999)!.left, closeTo(_size.width, 0.1));
    for (final elapsed in [8.0, 9.0, 20.0, 1000.0]) {
      expect(sleigh.boundsAt(_size, elapsed), isNull);
    }
    expect(sleigh.boundsAt(ui.Size.zero, 3), isNull);
  });

  test('red Santa, gold runners, brown Rudolph and nose are visible dot art',
      () async {
    final sleigh = SantaSleighPainter();
    final pixels = await _render((canvas) => sleigh.paint(canvas, _size, 4));
    final counts = {0xea6573: 0, 0xf4cf79: 0, 0xbd875b: 0, 0xff667d: 0};
    for (var i = 0; i < pixels.length; i += 4) {
      if (pixels[i + 3] < 180) continue;
      final rgb = pixels[i] << 16 | pixels[i + 1] << 8 | pixels[i + 2];
      if (counts.containsKey(rgb)) counts[rgb] = counts[rgb]! + 1;
    }
    for (final entry in counts.entries) {
      expect(entry.value, greaterThan(4), reason: entry.key.toRadixString(16));
    }
    for (final elapsed in [-1.0, 0.0, 8.0, 100.0]) {
      final empty =
          await _render((canvas) => sleigh.paint(canvas, _size, elapsed));
      expect(empty.every((byte) => byte == 0), isTrue);
    }
  });

  test('the flight paints behind fully opaque tree dots and ornaments',
      () async {
    final time = ValueNotifier(4.0);
    final startedAt = ValueNotifier<double?>(0);
    addTearDown(time.dispose);
    addTearDown(startedAt.dispose);
    final season = TreeSeason.fromLocalDate(DateTime(2026, 12, 25));
    final foreground = await _render((canvas) =>
        ParticleForestPainter(time: time, season: season).paint(canvas, _size));
    final sleigh =
        await _render((canvas) => SantaSleighPainter().paint(canvas, _size, 4));
    final behind = await _render((canvas) => ParticleForestPainter(
            time: time, season: season, sleighStartedAt: startedAt)
        .paint(canvas, _size));
    var overlapping = 0;
    var visibleFlight = 0;
    for (var i = 0; i < foreground.length; i += 4) {
      if (foreground[i + 3] == 255) {
        if (sleigh[i + 3] > 150) overlapping++;
        expect(behind.sublist(i, i + 4), foreground.sublist(i, i + 4));
      } else if (sleigh[i + 3] > 150 && behind[i + 3] > foreground[i + 3]) {
        visibleFlight++;
      }
    }
    expect(overlapping, greaterThan(10));
    expect(visibleFlight, greaterThan(500));
  });

  test(
      'without a tap, before Christmas, and after finishing the forest is unchanged',
      () async {
    final time = ValueNotifier(4.0);
    final startedAt = ValueNotifier<double?>(null);
    addTearDown(time.dispose);
    addTearDown(startedAt.dispose);
    for (final day in [24, 25]) {
      final season = TreeSeason.fromLocalDate(DateTime(2026, 12, day));
      Future<Uint8List> baseline() =>
          _render((canvas) => ParticleForestPainter(time: time, season: season)
              .paint(canvas, _size));
      Future<Uint8List> interactive() =>
          _render((canvas) => ParticleForestPainter(
                  time: time, season: season, sleighStartedAt: startedAt)
              .paint(canvas, _size));
      startedAt.value = null;
      expect(listEquals(await baseline(), await interactive()), isTrue);
      startedAt.value = 0;
      if (day == 24) {
        expect(listEquals(await baseline(), await interactive()), isTrue);
      }
      time.value = 12;
      expect(listEquals(await baseline(), await interactive()), isTrue);
      time.value = 4;
    }
  });
}
