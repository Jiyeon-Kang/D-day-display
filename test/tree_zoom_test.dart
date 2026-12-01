import 'package:d_day_display/birthday_scene.dart';
import 'package:d_day_display/christmas_countdown.dart';
import 'package:d_day_display/particle_forest.dart';
import 'package:d_day_display/particle_tree.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _viewport = find.byType(InteractiveViewer);

TransformationController _view(WidgetTester tester) =>
    tester.widget<InteractiveViewer>(_viewport).transformationController!;

ParticleForestPainter _forest(WidgetTester tester) => tester
    .widget<CustomPaint>(find.byWidgetPredicate((widget) =>
        widget is CustomPaint && widget.painter is ParticleForestPainter))
    .painter! as ParticleForestPainter;

BirthdayCharacterPainter _birthday(WidgetTester tester) => tester
    .widget<CustomPaint>(find.byWidgetPredicate((widget) =>
        widget is CustomPaint && widget.painter is BirthdayCharacterPainter))
    .painter! as BirthdayCharacterPainter;

Future<void> _show(WidgetTester tester, {DateTime? date}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 852);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(MaterialApp(
    home: ParticleTreePage(previewDate: date ?? DateTime(2026, 12, 25)),
  ));
  await tester.pump();
  await tester.tap(find.text('일시정지'));
  await tester.pumpAndSettle();
}

Future<void> _pinch(WidgetTester tester,
    {double start = 24, double end = 140, bool settle = true}) async {
  final center = tester.getCenter(_viewport);
  final left = await tester.startGesture(center - Offset(start, 0), pointer: 1);
  final right =
      await tester.startGesture(center + Offset(start, 0), pointer: 2);
  await tester.pump();
  for (var frame = 1; frame <= 12; frame++) {
    final distance = start + (end - start) * frame / 12;
    await left.moveTo(center - Offset(distance, 0));
    await right.moveTo(center + Offset(distance, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await left.up();
  await right.up();
  if (settle) await tester.pumpAndSettle();
}

void _expectHome(TransformationController view) {
  expect(view.value.getMaxScaleOnAxis(), closeTo(1, 0.00001));
  expect(view.value.getTranslation().x, closeTo(0, 0.001));
  expect(view.value.getTranslation().y, closeTo(0, 0.001));
}

void main() {
  testWidgets('real pinches zoom and clamp at the original view and 8x',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    _expectHome(view);

    await _pinch(tester, start: 140, end: 10);
    _expectHome(view);
    await _pinch(tester);
    expect(view.value.getMaxScaleOnAxis(), greaterThan(1.5));
    for (var pinch = 0; pinch < 3; pinch++) {
      await _pinch(tester);
    }
    expect(view.value.getMaxScaleOnAxis(), closeTo(8, 0.001));

    for (var pinch = 0; pinch < 3; pinch++) {
      await _pinch(tester, start: 140, end: 5);
    }
    _expectHome(view);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'panning explores ornaments within bounds without moving controls',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    final header = tester.getRect(find.byType(ChristmasCountdown));
    final replay = tester.getRect(find.widgetWithText(OutlinedButton, '다시 보기'));
    final pausedTime = _forest(tester).time.value;

    await tester.drag(_viewport, const Offset(90, 70));
    await tester.pumpAndSettle();
    _expectHome(view);

    await _pinch(tester);
    final beforePan = view.toScene(tester.getCenter(_viewport));
    await tester.drag(_viewport, const Offset(80, 100));
    await tester.pumpAndSettle();
    expect((view.toScene(tester.getCenter(_viewport)) - beforePan).distance,
        greaterThan(10));

    for (final delta in [
      const Offset(2000, 3000),
      const Offset(-4000, -5000)
    ]) {
      await tester.drag(_viewport, delta);
      await tester.pumpAndSettle();
      final scale = view.value.getMaxScaleOnAxis();
      final pan = view.value.getTranslation();
      expect(pan.x, inInclusiveRange(393 * (1 - scale) - 0.01, 0.01));
      expect(pan.y, inInclusiveRange(852 * (1 - scale) - 0.01, 0.01));
    }

    expect(tester.getRect(find.byType(ChristmasCountdown)), header);
    expect(
        tester.getRect(find.widgetWithText(OutlinedButton, '다시 보기')), replay);
    expect(_forest(tester).time.value, pausedTime);
    expect(tester.takeException(), isNull);
  });

  testWidgets('double tap resets the view without replaying held particles',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    final time = _forest(tester).time.value;
    await _pinch(tester);
    await tester.drag(_viewport, const Offset(-60, -80));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(_viewport));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(tester.getCenter(_viewport));
    await tester.pumpAndSettle();
    _expectHome(view);
    expect(_forest(tester).time.value, time);
    expect(find.text('재생'), findsOneWidget);
  });

  testWidgets(
      'replay restores framing and restarts particles from a zoomed view',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    await _pinch(tester);
    await tester.drag(_viewport, const Offset(-60, -80));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다시 보기'));
    await tester.pump();
    _expectHome(view);
    expect(_forest(tester).time.value, lessThan(0.05));
    expect(find.text('일시정지'), findsOneWidget);
  });

  testWidgets('pause and app lifecycle preserve the chosen framing',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    await _pinch(tester);
    final chosen = view.value.clone();
    await tester.tap(find.text('재생'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(view.value, chosen);
    await tester.tap(find.text('일시정지'));
    await tester.pump();
    final paused = _forest(tester).time.value;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(view.value, chosen);
    expect(_forest(tester).time.value, paused);
  });

  testWidgets('replay cancels zoom momentum from a just-released pinch',
      (tester) async {
    await _show(tester);
    final view = _view(tester);
    await _pinch(tester, end: 100, settle: false);
    expect(view.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.tap(find.text('다시 보기'));
    await tester.pump();
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      _expectHome(view);
    }
  });

  for (final day in [5, 6]) {
    testWidgets('December $day characters support zoom, pan, reset, and replay',
        (tester) async {
      await _show(tester, date: DateTime(2026, 12, day));
      final view = _view(tester);
      expect(
          find.descendant(of: _viewport, matching: find.byType(BirthdayScene)),
          findsOneWidget);
      final birthdayState = tester.state(find.byType(BirthdayScene));
      final header = tester.getRect(find.byType(ChristmasCountdown));
      final replay =
          tester.getRect(find.widgetWithText(OutlinedButton, '다시 보기'));
      final time = _birthday(tester).time;
      final pausedTime = time.value;

      await _pinch(tester, start: 140, end: 10);
      _expectHome(view);
      await _pinch(tester);
      expect(view.value.getMaxScaleOnAxis(), greaterThan(1.5));
      final beforePan = view.toScene(tester.getCenter(_viewport));
      await tester.drag(_viewport, const Offset(90, 100));
      await tester.pumpAndSettle();
      expect((view.toScene(tester.getCenter(_viewport)) - beforePan).distance,
          greaterThan(10));
      await _pinch(tester);
      expect(view.value.getMaxScaleOnAxis(), closeTo(8, 0.001));
      expect(tester.getRect(find.byType(ChristmasCountdown)), header);
      expect(
          tester.getRect(find.widgetWithText(OutlinedButton, '다시 보기')), replay);
      expect(tester.state(find.byType(BirthdayScene)), same(birthdayState));
      expect(time.value, pausedTime);

      await tester.tapAt(tester.getCenter(_viewport));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(tester.getCenter(_viewport));
      await tester.pumpAndSettle();
      _expectHome(view);
      expect(time.value, pausedTime);

      await _pinch(tester);
      await tester.tap(find.text('다시 보기'));
      await tester.pump();
      _expectHome(view);
      expect(time.value, lessThan(0.05));
      expect(find.text('일시정지'), findsOneWidget);
      expect(tester.state(find.byType(BirthdayScene)), same(birthdayState));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('daily decorations retain zoom and birthday transitions reset it',
      (tester) async {
    await _show(tester, date: DateTime(2026, 12, 3));
    await _pinch(tester);
    final chosen = _view(tester).value.clone();
    await tester.pumpWidget(MaterialApp(
      home: ParticleTreePage(previewDate: DateTime(2026, 12, 4)),
    ));
    await tester.pump();
    expect(_view(tester).value, chosen);
    expect(_forest(tester).season.ornamentCount, 6);

    await tester.pumpWidget(MaterialApp(
      home: ParticleTreePage(previewDate: DateTime(2026, 12, 5)),
    ));
    await tester.pump();
    _expectHome(_view(tester));
    expect(find.byType(BirthdayScene), findsOneWidget);
    await _pinch(tester);
    final birthdayZoom = _view(tester).value.clone();

    await tester.pumpWidget(MaterialApp(
      home: ParticleTreePage(previewDate: DateTime(2026, 12, 6)),
    ));
    await tester.pump();
    expect(_view(tester).value, birthdayZoom);
    expect(find.byType(BirthdayScene), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: ParticleTreePage(previewDate: DateTime(2026, 12, 7)),
    ));
    await tester.pump();
    _expectHome(_view(tester));
    expect(find.byType(BirthdayScene), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
