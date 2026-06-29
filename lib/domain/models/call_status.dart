/// Represents the lifecycle states of a call.
///
/// State machine transitions:
/// idle → ringingOutgoing (caller initiates)
/// idle → ringingIncoming (callee receives offer)
/// ringingOutgoing → connecting (callee accepts)
/// ringingIncoming → connecting (accept call)
/// ringingOutgoing → idle (callee declines / timeout)
/// ringingIncoming → idle (decline call)
/// connecting → connected (ICE connected)
/// connected → idle (end call)
/// connecting → failed (ICE failed)
/// connected → reconnecting (ICE disconnected)
/// reconnecting → connected (ICE reconnected)
/// reconnecting → failed (timeout)
/// failed → idle (reset)
enum CallStatus {
  /// No active call.
  idle,

  /// Caller is waiting for callee to answer.
  ringingOutgoing,

  /// Callee received an incoming call.
  ringingIncoming,

  /// Call accepted, establishing WebRTC connection.
  connecting,

  /// WebRTC connection established, call active.
  connected,

  /// Connection lost, attempting to recover.
  reconnecting,

  /// Call failed (ICE failure, timeout, etc.).
  failed,

  /// Call ended normally.
  ended,

  /// Call was declined by the callee.
  declined,

  /// Callee is on the pre-call screen, getting ready to join.
  joining,
}

/// Extension to add display-friendly labels and colors.
extension CallStatusExtension on CallStatus {
  String get displayLabel {
    switch (this) {
      case CallStatus.idle:
        return 'Ready';
      case CallStatus.ringingOutgoing:
        return 'Ringing...';
      case CallStatus.ringingIncoming:
        return 'Incoming Call';
      case CallStatus.connecting:
        return 'Connecting...';
      case CallStatus.connected:
        return 'Connected';
      case CallStatus.reconnecting:
        return 'Reconnecting...';
      case CallStatus.failed:
        return 'Call Failed';
      case CallStatus.ended:
        return 'Call Ended';
      case CallStatus.declined:
        return 'Call Declined';
      case CallStatus.joining:
        return 'Joining call...';
    }
  }

  bool get isActive =>
      this == CallStatus.connecting ||
      this == CallStatus.connected ||
      this == CallStatus.reconnecting;

  bool get isRinging =>
      this == CallStatus.ringingOutgoing ||
      this == CallStatus.ringingIncoming;
}
