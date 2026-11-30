import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:d_day_display/seasonal_app_identity.dart';
import 'package:d_day_display/seasonal_app_icon_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every date maps to a complete iPhone and iPad icon catalog', () async {
    final originals = <Uint8List>[];
    for (var day = 0; day <= 25; day++) {
      final identity = SeasonalAppIdentity.fromLocalDate(
          day == 0 ? DateTime(2026, 11, 30) : DateTime(2026, 12, day));
      final catalog = identity.iconName ?? 'AppIcon';
      expect(SeasonalAppIconPainter(day: identity.day).caption, identity.label,
          reason: 'Artwork text must match the device date on day $day');
      final directory = 'ios/Runner/Assets.xcassets/$catalog.appiconset';
      final manifest =
          jsonDecode(await File('$directory/Contents.json').readAsString())
              as Map;
      final images = (manifest['images'] as List).cast<Map>();
      expect(images.map((image) => image['idiom']).toSet(),
          containsAll(['iphone', 'ipad', 'ios-marketing']));
      for (final image in images) {
        final bytes =
            await File('$directory/${image['filename']}').readAsBytes();
        expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
        final metadata = ByteData.sublistView(bytes);
        final points = double.parse((image['size'] as String).split('x').first);
        final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
        expect(metadata.getUint32(16), (points * scale).round(),
            reason: '$catalog ${image['filename']} width');
        expect(metadata.getUint32(20), (points * scale).round(),
            reason: '$catalog ${image['filename']} height');
        if (image['idiom'] == 'ios-marketing') originals.add(bytes);
      }
    }
    // Day-specific artwork must never accidentally reuse another day's PNG.
    for (var day = 1; day < originals.length; day++) {
      expect(listEquals(originals[day - 1], originals[day]), isFalse,
          reason: 'Icon artwork must progress on day $day');
    }
  });

  test('shipped first and final PNGs are opaque and show the intended colors',
      () async {
    for (final catalog in ['AppIcon', 'ChristmasDay25']) {
      final bytes = await File('ios/Runner/Assets.xcassets/$catalog.appiconset/'
              'Icon-App-1024x1024@1x.png')
          .readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      try {
        final rgba =
            await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        var colored = 0;
        var transparent = 0;
        for (var i = 0; i < rgba!.lengthInBytes; i += 4) {
          if (rgba.getUint8(i + 3) != 255) transparent++;
          final r = rgba.getUint8(i);
          final g = rgba.getUint8(i + 1);
          final b = rgba.getUint8(i + 2);
          if (r != g || g != b) colored++;
        }
        expect(transparent, 0, reason: 'App icons must be opaque: $catalog');
        expect(colored, catalog == 'AppIcon' ? 0 : greaterThan(100000));
      } finally {
        frame.image.dispose();
        codec.dispose();
      }
    }
  });
}
