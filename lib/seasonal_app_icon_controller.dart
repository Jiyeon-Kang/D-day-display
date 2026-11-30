import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'seasonal_app_identity.dart';

abstract interface class AppIconPlatform {
  Future<String?> getIconName();
  Future<void> setIconName(String? name);
}

class IosAppIconPlatform implements AppIconPlatform {
  const IosAppIconPlatform();

  static const channel = MethodChannel('d_day_display/app_icon');

  @override
  Future<String?> getIconName() => channel.invokeMethod<String>('getIconName');

  @override
  Future<void> setIconName(String? name) =>
      channel.invokeMethod<void>('setIconName', {'name': name});
}

/// Reconciles the actual device date with iOS while the app is in foreground.
/// iOS cannot guarantee icon changes while the app is closed or suspended.
class SeasonalAppIconController extends ChangeNotifier
    with WidgetsBindingObserver {
  SeasonalAppIconController({
    DateTime Function() now = DateTime.now,
    AppIconPlatform platform = const IosAppIconPlatform(),
    bool? enabled,
  })  : _now = now,
        _platform = platform,
        _enabled =
            enabled ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS),
        _identity = SeasonalAppIdentity.fromLocalDate(now());

  final DateTime Function() _now;
  final AppIconPlatform _platform;
  final bool _enabled;
  SeasonalAppIdentity _identity;
  Timer? _timer;
  bool _started = false;
  bool _foreground = true;
  bool _syncing = false;
  bool _disposed = false;
  Object? _lastError;

  SeasonalAppIdentity get identity => _identity;
  Object? get lastError => _lastError;

  void start() {
    if (_started || _disposed) return;
    _started = true;
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    refresh();
  }

  void refresh() {
    if (_disposed || !_started || !_foreground) return;
    final date = _now().toLocal();
    final next = SeasonalAppIdentity.fromLocalDate(date);
    if (next != _identity) {
      _identity = next;
      notifyListeners();
      if (_disposed) return;
    }
    _timer?.cancel();
    final untilMidnight =
        DateTime(date.year, date.month, date.day + 1).difference(date);
    final delay = untilMidnight < const Duration(seconds: 30)
        ? untilMidnight + const Duration(milliseconds: 1)
        : const Duration(seconds: 30);
    _timer = Timer(delay, refresh);
    unawaited(_synchronizeIcon());
  }

  Future<void> _synchronizeIcon() async {
    if (!_enabled || _syncing || !_foreground || _disposed) return;
    _syncing = true;
    try {
      var installedName = await _platform.getIconName();
      while (!_disposed && _foreground) {
        final desiredName = _identity.iconName;
        if (installedName == desiredName) break;
        await _platform.setIconName(desiredName);
        installedName = desiredName;
      }
      if (!_disposed) _lastError = null;
    } on Exception catch (error) {
      if (!_disposed) _lastError = error;
    } finally {
      _syncing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      refresh();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}
