import 'package:flutter/services.dart';

/// Flutter-side MethodChannel wrapper to show native incoming call notifications.
class NotificationService {
  static const _channel = MethodChannel('com.meet.webrtc_project/notification');

  /// Show incoming call notification.
  static Future<void> showIncomingCallNotification({
    required String callerName,
    required bool isVideoCall,
    required String callId,
  }) async {
    try {
      await _channel.invokeMethod('showIncomingCallNotification', {
        'callerName': callerName,
        'isVideoCall': isVideoCall,
        'callId': callId,
      });
    } catch (_) {}
  }

  /// Cancel incoming call notification.
  static Future<void> cancelIncomingCallNotification() async {
    try {
      await _channel.invokeMethod('cancelIncomingCallNotification');
    } catch (_) {}
  }
}
