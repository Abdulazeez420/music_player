import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Manages Android Picture-in-Picture mode.
/// On non-Android platforms every method is a no-op.
class PipService {
  PipService._();
  static final PipService instance = PipService._();

  static const _channel = MethodChannel('com.example.sungs/pip');

  /// `true` while the app is showing inside the PiP window.
  final isInPipMode = ValueNotifier<bool>(false);

  bool _initialized = false;

  /// Call once from [MainScaffold.initState].
  void init() {
    if (_initialized || !Platform.isAndroid) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPipModeChanged') {
        isInPipMode.value = call.arguments as bool? ?? false;
      }
    });
  }

  /// Asks Android to enter PiP mode immediately (e.g. from a button).
  Future<void> enterPip() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('enterPip');
    } catch (_) {}
  }

  /// Tells Android whether audio is currently playing so it knows whether to
  /// auto-enter PiP when the user presses the home button.
  void notifyIsPlaying(bool playing) {
    if (!Platform.isAndroid) return;
    _channel.invokeMethod<void>('setIsPlaying', playing);
  }
}
