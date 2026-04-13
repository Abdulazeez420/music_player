import 'dart:io';

import 'package:flutter/services.dart';

/// Dart wrapper for the Android FloatingPlayerService.
///
/// Shows/hides a draggable overlay pill with playback controls that stays
/// visible even after the user fully closes the app. Internally it connects
/// to audio_service's MediaBrowserService so controls work without Flutter.
///
/// iOS is a no-op — Live Activities cover that platform separately.
class FloatingPlayerService {
  FloatingPlayerService._();

  static final instance = FloatingPlayerService._();

  static const _channel = MethodChannel('com.example.sungs/floating_player');

  // ── Permission ───────────────────────────────────────────────────────────

  /// Returns whether SYSTEM_ALERT_WINDOW is granted.
  Future<bool> hasOverlayPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns true when the permission is blocked by Android's "Restricted
  /// settings" (Android 13+, enforced on 16+). In this state the overlay
  /// settings toggle is greyed out; the user must first tap
  /// Settings → Apps → [app] → ⋮ → Allow restricted settings.
  Future<bool> isOverlayPermissionRestricted() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isOverlayPermissionRestricted') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the appropriate settings screen:
  /// - If restricted → App Details page (so user can enable restricted settings first).
  /// - Otherwise → Manage Overlay Permission page.
  Future<void> requestOverlayPermission() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('requestOverlayPermission');
    } catch (_) {}
  }

  // ── Show / update ────────────────────────────────────────────────────────

  /// Starts (or updates) the floating player overlay.
  Future<void> show({
    required String title,
    required String artist,
    required bool isPlaying,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('showFloatingPlayer', {
        'title':     title,
        'artist':    artist,
        'isPlaying': isPlaying,
      });
    } catch (_) {}
  }

  // ── Hide ─────────────────────────────────────────────────────────────────

  /// Stops the floating player service and removes the overlay window.
  Future<void> hide() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('hideFloatingPlayer');
    } catch (_) {}
  }
}
