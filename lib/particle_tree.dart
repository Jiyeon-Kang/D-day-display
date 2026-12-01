import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'birthday_scene.dart';
import 'christmas_countdown.dart';
import 'particle_forest.dart';
import 'scene_date_controller.dart';
import 'tree_season.dart';

class ParticleTreePage extends StatefulWidget {
  const ParticleTreePage({
    super.key,
    this.previewDate,
    this.now = DateTime.now,
  });

  final DateTime? previewDate;
  final DateTime Function() now;

  @override
  State<ParticleTreePage> createState() => _ParticleTreePageState();
}

class _ParticleTreePageState extends State<ParticleTreePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _time = ValueNotifier<double>(0);
  final _sceneView = TransformationController();
  final _sleighStartedAt = ValueNotifier<double?>(null);
  late final Ticker _ticker;
  late ParticleForestPainter _painter;
  late final SceneDateController _dates;
  late bool _wasBirthday;
  Duration? _lastElapsed;
  bool _paused = false;
  bool _foreground = true;
  int _replayCount = 0;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    _ticker = createTicker(_onTick);
    _dates = SceneDateController(
      now: () => widget.now(),
      initialPreviewDate: widget.previewDate,
      active: _foreground,
    );
    _painter = ParticleForestPainter(
      time: _time,
      season: TreeSeason.fromLocalDate(_dates.date),
      sleighStartedAt: _sleighStartedAt,
      onStarTap: _launchSleigh,
    );
    _wasBirthday = _dates.isBirthday;
    _dates.addListener(_onSceneDateChanged);
    _updatePlayback();
  }

  @override
  void didUpdateWidget(covariant ParticleTreePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.previewDate != widget.previewDate) {
      final preview = widget.previewDate;
      if (preview == null) {
        _dates.useDeviceDate();
      } else {
        _dates.setPreviewDate(preview);
      }
    } else if (oldWidget.now != widget.now) {
      _dates.refresh();
    }
  }

  void _onSceneDateChanged() {
    if (!mounted) return;
    final season = TreeSeason.fromLocalDate(_dates.date);
    if (!season.showStar) _sleighStartedAt.value = null;
    if (season != _painter.season) {
      _painter = ParticleForestPainter(
        time: _time,
        season: season,
        sleighStartedAt: _sleighStartedAt,
        onStarTap: _launchSleigh,
      );
    }
    final birthday = _dates.isBirthday;
    if (birthday != _wasBirthday) {
      _wasBirthday = birthday;
      _resetSceneView();
      _time.value = _paused ? 3 : 0;
      _lastElapsed = null;
    }
    setState(() {});
  }

  void _onTick(Duration elapsed) {
    final previous = _lastElapsed;
    _lastElapsed = elapsed;
    if (previous == null) return;

    // Keep dropped frames from jumping the animation, as in the original.
    final delta =
        (elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond;
    _time.value += delta.clamp(0.0, 0.04);
  }

  void _updatePlayback() {
    if (_foreground && !_paused) {
      if (!_ticker.isActive) {
        _lastElapsed = null;
        _ticker.start();
      }
    } else {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  void _togglePaused() {
    setState(() => _paused = !_paused);
    _updatePlayback();
  }

  void _resetSceneView() {
    _sceneView.value = Matrix4.identity();
  }

  void _onSceneTap(TapUpDetails details, Size size) {
    if (_dates.isBirthday || !_painter.isStarReady) return;
    final bounds = _painter.starBounds(size)!;
    final minimumSize = 44 / _sceneView.value.getMaxScaleOnAxis();
    final target = Rect.fromCenter(
      center: bounds.center,
      width: math.max(bounds.width, minimumSize),
      height: math.max(bounds.height, minimumSize),
    );
    if (target.contains(_sceneView.toScene(details.localPosition))) {
      _launchSleigh();
    }
  }

  void _launchSleigh() {
    if (_dates.isBirthday || !_painter.isStarReady) return;
    _sleighStartedAt.value = _time.value;
    if (_paused) {
      setState(() => _paused = false);
      _updatePlayback();
    }
  }

  void _replay() {
    _resetSceneView();
    _sleighStartedAt.value = null;
    _time.value = 0;
    _lastElapsed = null;
    setState(() {
      _paused = false;
      _replayCount++;
    });
    _updatePlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _dates.setActive(_foreground);
    _updatePlayback();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dates.removeListener(_onSceneDateChanged);
    _dates.dispose();
    _ticker.dispose();
    _time.dispose();
    _sceneView.dispose();
    _sleighStartedAt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonStyle = OutlinedButton.styleFrom(
      foregroundColor: const Color(0xffc8e5e4),
      backgroundColor: const Color(0xff142330),
      side: const BorderSide(color: Color(0xff294455)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      minimumSize: const Size(0, 48),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xff050b12),
      ),
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              hint: '두 손가락으로 확대·축소하고, 확대한 뒤 끌어서 이동합니다. '
                  '두 번 탭하면 기본 크기로 돌아갑니다.',
              onTap: _resetSceneView,
              child: LayoutBuilder(
                  builder: (context, constraints) => GestureDetector(
                        onDoubleTap: _resetSceneView,
                        onTapUp: (details) =>
                            _onSceneTap(details, constraints.biggest),
                        child: InteractiveViewer(
                          key: ValueKey(_dates.isBirthday
                              ? 'birthday-viewport'
                              : 'forest-viewport'),
                          transformationController: _sceneView,
                          minScale: 1,
                          maxScale: 8,
                          boundaryMargin: EdgeInsets.zero,
                          trackpadScrollCausesScale: true,
                          child: _dates.isBirthday
                              ? BirthdayScene(time: _time)
                              : Semantics(
                                  image: true,
                                  label: '눈 내리는 숲에서 입자가 세 그루의 트리로 모입니다',
                                  child: RepaintBoundary(
                                    child: CustomPaint(painter: _painter),
                                  ),
                                ),
                        ),
                      )),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: ChristmasCountdown(
                    now: widget.now,
                    previewDate: _dates.isTesting ? _dates.date : null,
                    animated: !_paused,
                    replayCount: _replayCount,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: math.max(52.0, MediaQuery.paddingOf(context).bottom + 16),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton(
                    style: buttonStyle,
                    onPressed: _replay,
                    child: const Text('다시 보기'),
                  ),
                  OutlinedButton(
                    style: buttonStyle,
                    onPressed: _togglePaused,
                    child: Text(_paused ? '재생' : '일시정지'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
