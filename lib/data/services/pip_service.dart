import 'package:flutter/services.dart';

/// Flutter-side wrapper for Picture-in-Picture mode and call notification.
class PipService {
  static const _channel = MethodChannel('com.meet.webrtc_project/pip');

  /// Notify native that we are in an active call (enables auto-PiP on home press).
  static Future<void> setInCall(bool inCall) async {
    try {
      await _channel.invokeMethod('setInCall', {'inCall': inCall});
    } catch (_) {}
  }

  /// Manually enter PiP mode.
  static Future<void> enterPipMode() async {
    try {
      await _channel.invokeMethod('enterPipMode');
    } catch (_) {}
  }
}
