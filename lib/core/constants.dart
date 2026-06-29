/// Application-wide constants and WebRTC configuration.
class AppConstants {
  AppConstants._();

  /// App name shown in the UI.
  static const String appName = 'WebRTC & Native Channel Showcase';

  /// Firestore collection names.
  static const String usersCollection = 'users';
  static const String callsCollection = 'calls';
  static const String chatsCollection = 'chats';
  static const String messagesCollection = 'messages';
  static const String signallingCollection = 'signalling';
  static const String chatMessages = 'chatMessages';

  /// WebRTC STUN/TURN server configuration.
  static const Map<String, dynamic> webRTCConfig = {
    'iceServers': [
      {
        'urls': [
          'stun:stun1.l.google.com:19302',
          'stun:stun2.l.google.com:19302',
        ],
      },
      {
        'urls': 'turn:openrelay.metered.ca:80',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
      {
        'urls': 'turn:openrelay.metered.ca:443',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
      {
        'urls': 'turn:openrelay.metered.ca:443?transport=tcp',
        'username': 'openrelayproject',
        'credential': 'openrelayproject',
      },
    ],
  };

  /// WebRTC media constraints for audio + video.
  static const Map<String, dynamic> mediaConstraints = {
    'audio': true,
    'video': {
      'facingMode': 'user',
    },
  };

  /// WebRTC offer/answer SDP constraints.
  static const Map<String, dynamic> offerSdpConstraints = {
    'mandatory': {
      'OfferToReceiveAudio': true,
      'OfferToReceiveVideo': true,
    },
    'optional': <Map<String, dynamic>>[],
  };

  /// Presence heartbeat interval in seconds.
  static const int presenceHeartbeatSeconds = 10;

  /// Consider a user offline if heartbeat is older than this (seconds).
  static const int presenceTimeoutSeconds = 60;

  /// Call ringing timeout in seconds.
  static const int callRingingTimeoutSeconds = 60;

  /// DataChannel label for in-call text chat.
  static const String chatDataChannelLabel = 'chat';
}
