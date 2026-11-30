import 'dart:async';

import 'package:d_day_display/seasonal_app_icon_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeIconPlatform implements AppIconPlatform {
  _FakeIconPlatform({this.installed});

  String? installed;
  int reads = 0;
  final requests = <String?>[];
  Completer<String?>? getGate;
  Completer<void>? setGate;
  PlatformException? failure;

  @override
  Future<String?> getIconName() async {
    reads++;
    final gate = getGate;
    getGate = null;
    return gate == null ? installed : gate.future;
  }

  @override
  Future<void> setIconName(String? name) async {
    requests.add(name);
    final error = failure;
    if (error != null) throw error;
    final gate = setGate;
    setGate = null;
    if (gate != null) await gate.future;
    installed = name;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('startup restores the primary icon before the event',
      (tester) async {
    final platform = _FakeIconPlatform(installed: 'ChristmasDay25');
    final controller = SeasonalAppIconController(
      now: () => DateTime(2026, 11, 30),
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      await tester.pump();
      expect(controller.identity.label, 'D-24');
      expect(platform.requests, [null]);
      expect(platform.installed, isNull);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('matching icons do not cause repeated iOS change alerts',
      (tester) async {
    final platform = _FakeIconPlatform(installed: 'ChristmasDay10');
    final controller = SeasonalAppIconController(
      now: () => DateTime(2026, 12, 10, 12),
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      await tester.pump();
      controller.start();
      controller.refresh();
      await tester.pump(const Duration(seconds: 31));
      expect(platform.reads, greaterThanOrEqualTo(2));
      expect(platform.requests, isEmpty);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('midnight updates the caption and icon to Christmas',
      (tester) async {
    var now = DateTime(2026, 12, 24, 23, 59, 59);
    final platform = _FakeIconPlatform(installed: 'ChristmasDay24');
    final controller = SeasonalAppIconController(
      now: () => now,
      platform: platform,
      enabled: true,
    );
    try {
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.start();
      await tester.pump();

      now = DateTime(2026, 12, 25, 0, 0, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.identity.label, 'merry christmas!');
      expect(platform.requests, ['ChristmasDay25']);
      expect(notifications, 1);

      for (final held in [
        DateTime(2026, 12, 31),
        DateTime(2027, 1, 1),
        DateTime(2027, 12, 1),
        DateTime(2027, 12, 6),
      ]) {
        now = held;
        await tester.pump(const Duration(seconds: 31));
        expect(controller.identity.label, 'merry christmas!');
        expect(platform.installed, 'ChristmasDay25');
      }
      expect(platform.requests, ['ChristmasDay25']);
      expect(notifications, 1);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('background suspends changes and resume uses the current date',
      (tester) async {
    var now = DateTime(2026, 12, 24, 20);
    final platform = _FakeIconPlatform(installed: 'ChristmasDay24');
    final controller = SeasonalAppIconController(
      now: () => now,
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      await tester.pump();
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);

      now = DateTime(2027, 1, 1);
      controller.refresh();
      await tester.pump(const Duration(hours: 24));
      expect(controller.identity.label, 'D-1');
      expect(platform.requests, isEmpty);

      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();
      expect(controller.identity.label, 'merry christmas!');
      expect(platform.requests, ['ChristmasDay25']);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('a date changed during a pending read uses only the newest icon',
      (tester) async {
    var now = DateTime(2026, 12, 24);
    final gate = Completer<String?>();
    final platform = _FakeIconPlatform()..getGate = gate;
    final controller = SeasonalAppIconController(
      now: () => now,
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      now = DateTime(2027, 1, 1);
      controller.refresh();
      gate.complete(null);
      await tester.pump();

      expect(platform.reads, 1);
      expect(platform.requests, ['ChristmasDay25']);
      expect(controller.identity.label, 'merry christmas!');
    } finally {
      controller.dispose();
    }
  });

  testWidgets('pending icon writes serialize and catch up with a changed date',
      (tester) async {
    var now = DateTime(2026, 12, 24);
    final gate = Completer<void>();
    final platform = _FakeIconPlatform()..setGate = gate;
    final controller = SeasonalAppIconController(
      now: () => now,
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      await tester.pump();
      expect(platform.requests, ['ChristmasDay24']);

      now = DateTime(2026, 12, 25);
      controller.refresh();
      await tester.pump();
      expect(platform.requests, ['ChristmasDay24']);
      gate.complete();
      await tester.pump();
      expect(platform.requests, ['ChristmasDay24', 'ChristmasDay25']);
      expect(platform.installed, 'ChristmasDay25');
      expect(platform.reads, 1);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('native failure is recorded and a later refresh retries',
      (tester) async {
    final error = PlatformException(code: 'icon_change_failed');
    final platform = _FakeIconPlatform()..failure = error;
    final controller = SeasonalAppIconController(
      now: () => DateTime(2026, 12, 25),
      platform: platform,
      enabled: true,
    );
    try {
      controller.start();
      await tester.pump();
      expect(controller.lastError, same(error));

      platform.failure = null;
      await tester.pump(const Duration(seconds: 31));
      expect(platform.installed, 'ChristmasDay25');
      expect(controller.lastError, isNull);
      expect(platform.requests, ['ChristmasDay25', 'ChristmasDay25']);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('dispose prevents a pending read from starting an icon change',
      (tester) async {
    final gate = Completer<String?>();
    final platform = _FakeIconPlatform()..getGate = gate;
    final controller = SeasonalAppIconController(
      now: () => DateTime(2026, 12, 25),
      platform: platform,
      enabled: true,
    );
    controller.start();
    controller.dispose();
    gate.complete(null);
    await tester.pump(const Duration(seconds: 31));
    expect(platform.requests, isEmpty);
  });

  testWidgets('unsupported platforms update metadata without calling iOS',
      (tester) async {
    var now = DateTime(2026, 12, 24);
    final platform = _FakeIconPlatform();
    final controller = SeasonalAppIconController(
      now: () => now,
      platform: platform,
      enabled: false,
    );
    try {
      controller.start();
      now = DateTime(2027, 1, 1);
      controller.refresh();
      await tester.pump();
      expect(controller.identity.label, 'merry christmas!');
      expect(platform.reads, 0);
      expect(platform.requests, isEmpty);
    } finally {
      controller.dispose();
    }
  });

  test('method channel transmits primary and alternate icon names', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(IosAppIconPlatform.channel,
        (call) async {
      calls.add(call);
      return call.method == 'getIconName' ? 'ChristmasDay24' : null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(IosAppIconPlatform.channel, null));
    const platform = IosAppIconPlatform();

    expect(await platform.getIconName(), 'ChristmasDay24');
    await platform.setIconName('ChristmasDay25');
    await platform.setIconName(null);
    expect(calls.map((call) => call.method),
        ['getIconName', 'setIconName', 'setIconName']);
    expect(calls[1].arguments, {'name': 'ChristmasDay25'});
    expect(calls[2].arguments, {'name': null});
  });
}
