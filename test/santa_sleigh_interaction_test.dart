import 'package:d_day_display/particle_forest.dart';
import 'package:d_day_display/particle_tree.dart';
import 'package:d_day_display/santa_sleigh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

final _viewport = find.byType(InteractiveViewer);

ParticleForestPainter _forest(WidgetTester tester) => tester
    .widget<CustomPaint>(find.byWidgetPredicate((widget) =>
        widget is CustomPaint && widget.painter is ParticleForestPainter))
    .painter! as ParticleForestPainter;

Future<void> _advance(WidgetTester tester, double seconds) async {
  for (var frame = 0; frame < (seconds / 0.04).ceil(); frame++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _show(WidgetTester tester, DateTime date,
    {bool form = true}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 852);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester
      .pumpWidget(MaterialApp(home: ParticleTreePage(previewDate: date)));
  await tester.pump();
  if (form) await _advance(tester, 3.2);
  await tester.tap(find.text('일시정지'));
  await tester.pumpAndSettle();
}

Offset _starPosition(WidgetTester tester) {
  final viewer = tester.widget<InteractiveViewer>(_viewport);
  final star = _forest(tester).starBounds(tester.getSize(_viewport))!;
  return tester.getTopLeft(_viewport) +
      MatrixUtils.transformPoint(
          viewer.transformationController!.value, star.center);
}

Future<void> _tapStar(WidgetTester tester,
    {Offset offset = Offset.zero}) async {
  await tester.tapAt(_starPosition(tester) + offset);
  // The single tap waits for the existing double-tap-to-reset recognizer.
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  for (final date in [
    DateTime(2026, 12, 25),
    DateTime(2026, 12, 26),
    DateTime(2027, 1, 1),
    DateTime(2027, 12, 5),
  ]) {
    testWidgets('star starts a flight on $date without reforming trees',
        (tester) async {
      await _show(tester, date);
      final painter = _forest(tester);
      final time = painter.time.value;
      expect(painter.sleighStartedAt!.value, isNull);
      await _tapStar(tester);
      expect(painter.sleighStartedAt!.value, time);
      expect(painter.time.value, greaterThanOrEqualTo(time));
      expect(painter.isStarReady, isTrue);
      expect(find.text('일시정지'), findsOneWidget);
      expect(_forest(tester), same(painter));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('star hit target follows pinch zoom and panning', (tester) async {
    await _show(tester, DateTime(2026, 12, 25));
    final painter = _forest(tester);
    final view =
        tester.widget<InteractiveViewer>(_viewport).transformationController!;
    final original = _starPosition(tester);
    view.value = Matrix4.identity()
      ..translate(196.5 - original.dx * 3, 420 - original.dy * 3)
      ..scale(3.0);
    await tester.pump();
    final zoom = view.value.clone();
    await tester.tapAt(original);
    await tester.pump(const Duration(milliseconds: 350));
    expect(painter.sleighStartedAt!.value, isNull);
    await _tapStar(tester);
    expect(painter.sleighStartedAt!.value, isNotNull);
    expect(view.value, zoom);
  });

  testWidgets(
      'a small star has a 44 point touch target; double tap resets only',
      (tester) async {
    await _show(tester, DateTime(2026, 12, 25));
    final painter = _forest(tester);
    final position = _starPosition(tester);
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 350));
    expect(painter.sleighStartedAt!.value, isNull);
    await _tapStar(tester, offset: const Offset(20, 0));
    expect(painter.sleighStartedAt!.value, isNotNull);
  });

  testWidgets('no invisible star action before Christmas or during the intro',
      (tester) async {
    await _show(tester, DateTime(2026, 12, 24));
    final previous = _forest(tester);
    expect(previous.starBounds(tester.getSize(_viewport)), isNull);
    await tester.tapAt(const Offset(196.5, 216));
    await tester.pump(const Duration(milliseconds: 350));
    expect(previous.sleighStartedAt!.value, isNull);

    await tester.pumpWidget(MaterialApp(
      home: ParticleTreePage(
          previewDate: DateTime(2026, 12, 25), key: UniqueKey()),
    ));
    await tester.pump();
    final intro = _forest(tester);
    expect(intro.isStarReady, isFalse);
    await _tapStar(tester);
    expect(intro.sleighStartedAt!.value, isNull);
  });

  testWidgets(
      'flight pauses with the scene and never loops without another tap',
      (tester) async {
    await _show(tester, DateTime(2026, 12, 25));
    await _tapStar(tester);
    final painter = _forest(tester);
    final start = painter.sleighStartedAt!.value!;
    await _advance(tester, 1);
    await tester.tap(find.text('일시정지'));
    await tester.pumpAndSettle();
    final held = painter.time.value;
    await tester.pump(const Duration(seconds: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 20));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(painter.time.value, held);
    expect(painter.sleighStartedAt!.value, start);
    await tester.tap(find.text('재생'));
    await tester.pump();
    await _advance(tester, 10);
    expect(
        painter.time.value - start, greaterThan(SantaSleighPainter.duration));
    expect(painter.sleighStartedAt!.value, start);
    await _tapStar(tester);
    expect(painter.sleighStartedAt!.value, greaterThan(start));
    expect(
        painter.time.value - painter.sleighStartedAt!.value!, lessThan(0.05));
  });

  testWidgets('replay clears the flight and date transitions cannot leak it',
      (tester) async {
    await _show(tester, DateTime(2026, 12, 25));
    await _tapStar(tester);
    final startedAt = _forest(tester).sleighStartedAt!;
    final start = startedAt.value;
    await tester.pumpWidget(
        MaterialApp(home: ParticleTreePage(previewDate: DateTime(2027, 1, 1))));
    await tester.pump();
    expect(startedAt.value, start);
    await tester.tap(find.text('다시 보기'));
    await tester.pump();
    expect(startedAt.value, isNull);
    expect(_forest(tester).time.value, lessThan(0.05));
    await _advance(tester, 3.2);
    expect(startedAt.value, isNull);
    await _tapStar(tester);
    expect(startedAt.value, isNotNull);
    await tester.pumpWidget(MaterialApp(
        home: ParticleTreePage(previewDate: DateTime(2026, 12, 5))));
    await tester.pump();
    expect(startedAt.value, isNull);
  });

  testWidgets('the star also exposes a labeled accessibility action',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await _show(tester, DateTime(2026, 12, 25));
      SemanticsNode? star;
      void visit(SemanticsNode node) {
        if (node.label == '별: 산타와 루돌프 썰매 보기') star = node;
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      final owner = tester.renderObject(_viewport).owner!.semanticsOwner!;
      visit(owner.rootSemanticsNode!);
      expect(star, isNotNull);
      expect(star!.hasFlag(SemanticsFlag.isButton), isTrue);
      owner.performAction(star!.id, SemanticsAction.tap);
      await tester.pump();
      expect(_forest(tester).sleighStartedAt!.value, isNotNull);
    } finally {
      semantics.dispose();
    }
  });
}
