import 'dart:ui' as ui;

import 'package:d_day_display/seasonal_app_icon_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _pixels(int day) async {
  final recorder = ui.PictureRecorder();
  SeasonalAppIconPainter(day: day)
      .paint(ui.Canvas(recorder), const ui.Size(256, 256));
  final picture = recorder.endRecording();
  final image = await picture.toImage(256, 256);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return Uint8List.fromList(bytes!.buffer.asUint8List());
  } finally {
    image.dispose();
    picture.dispose();
  }
}

int _count(Uint8List bytes, bool Function(int r, int g, int b) predicate,
    {int top = 0, int bottom = 256}) {
  var result = 0;
  for (var index = top * 256 * 4; index < bottom * 256 * 4; index += 4) {
    if (bytes[index + 3] > 245 &&
        predicate(bytes[index], bytes[index + 1], bytes[index + 2])) result++;
  }
  return result;
}

bool _gold(int r, int g, int b) => r > 225 && g > 170 && b < 155;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'the pre-event icon is opaque and monochrome with a readable D-24 caption',
      () async {
    final bytes = await _pixels(0);
    for (var index = 0; index < bytes.length; index += 4) {
      expect(bytes[index + 3], 255);
      expect(bytes[index], bytes[index + 1]);
      expect(bytes[index + 1], bytes[index + 2]);
    }
    expect(_count(bytes, (r, g, b) => r > 140, top: 205), greaterThan(60));
    expect(_count(bytes, _gold, bottom: 60), 0);
  });

  test('ornaments keep the scene count and the tree gains Christmas color',
      () async {
    final first = await _pixels(1);
    final seventh = await _pixels(7);
    final last = await _pixels(25);
    expect(listEquals(first, seventh), isFalse);
    int warmDecorations(Uint8List image) =>
        _count(image, (r, g, b) => r > 90 && r > g * 1.2 && g > b * 1.1,
            bottom: 200);
    expect(warmDecorations(first), greaterThan(3));
    expect(warmDecorations(seventh), greaterThan(warmDecorations(first)));
    expect(warmDecorations(last), greaterThan(warmDecorations(seventh)));
    expect(_count(last, (r, g, b) => g > r * 1.5 && g > b * 1.1),
        greaterThan(_count(first, (r, g, b) => g > r * 1.5 && g > b * 1.1)));
  });

  test(
      'a gold star appears only on the final icon and caption is green and red',
      () async {
    for (final day in [0, 1, 7, 24]) {
      expect(_count(await _pixels(day), _gold, bottom: 50), 0,
          reason: 'day $day');
    }
    final christmas = await _pixels(25);
    expect(_count(christmas, _gold, bottom: 50), greaterThan(100));
    expect(_count(christmas, (r, g, b) => r > 180 && r > g * 1.4, top: 200),
        greaterThan(30));
    expect(_count(christmas, (r, g, b) => g > 180 && g > r * 1.2, top: 200),
        greaterThan(30));
    expect(const SeasonalAppIconPainter(day: 25).caption, 'merry christmas!');
  });

  test('the icon artwork renders deterministically', () async {
    expect(listEquals(await _pixels(25), await _pixels(25)), isTrue);
  });
}
