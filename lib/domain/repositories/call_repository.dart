import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../data/signalling/firestore_signalling_service.dart';
import '../../data/webrtc/webrtc_service.dart';
import '../models/call_model.dart';
import '../models/call_status.dart';
import '../models/chat_message.dart';

/// Orchestrates signalling and WebRTC services to manage the full call lifecycle.
///
/// This is the single point of coordination between Firestore signalling
/// and the WebRTC peer connection. BLoCs interact with this repository
/// instead of directly touching services.
class CallRepository {
  final FirestoreSignallingService _signallingService;
  final WebRTCService _webRTCService;
  final _uuid = const Uuid();

  // Current call state
  String? _currentCallId;
  String? _currentUserId;
  String? _currentUsername;
  bool _isCaller = false;

  // Stream controllers for BLoC consumption
  final _callStatusController = StreamController<CallStatus>.broadcast();
  final _remoteStreamController = StreamController<MediaStream>.broadcast();
  final _chatMessageController = StreamController<ChatMessage>.broadcast();
  final _incomingCallController = StreamController<CallModel>.broadcast();
  final _dataChannelStateController =    StreamController<bool>.broadcast(); // true = open
  final _remoteMediaStateController =     StreamController<Map<String, bool>>.broadcast();

  Stream<CallStatus> get callStatusStream => _callStatusController.stream;
  Stream<MediaStream> get remoteStreamStream =>    _remoteStreamController.stream;
  Stream<ChatMessage> get chatMessageStream =>    _chatMessageController.stream;
  Stream<CallModel> get incomingCallStream =>    _incomingCallController.stream;
  Stream<bool> get dataChannelStateStream =>    _dataChannelStateController.stream;
  Stream<Map<String, bool>> get remoteMediaStateStream =>    _remoteMediaStateController.stream;
  // Getters
  String? get currentCallId => _currentCallId;
  bool get isCaller => _isCaller;
  WebRTCService get webRTCService => _webRTCService;

  CallRepository({
    required FirestoreSignallingService signallingService,
    required WebRTCService webRTCService,
  })  : _signallingService = signallingService,
        _webRTCService = webRTCService;

  /// Set the current user identity.
  void setUser(String userId, String username) {
    _currentUserId = userId;
    _currentUsername = username;
  }

  /// Start listening for incoming calls.
  void startListeningForCalls() {
    if (_currentUserId == null) return;

    _signallingService.listenForIncomingCalls(
      userId: _currentUserId!,
      onIncomingCall: (callModel) {
        _incomingCallController.add(callModel);
      },
    );
  }

  // ─── Outgoing Call Flow ──────────────────────────────────────────

  /// Initiate a call to another user.
  Future<void> initiateCall({
    required String calleeId,
    required String calleeName,
    required bool videoEnabled,
  }) async {
    _currentCallId = _uuid.v4();
    _isCaller = true;

    _callStatusController.add(CallStatus.ringingOutgoing);

    // 1. Initialize local media
    await _webRTCService.initializeLocalStream(videoEnabled: videoEnabled);

    // 2. Create peer connection
    await _webRTCService.initPeerConnection();

    // 3. Set up WebRTC callbacks
    _setupWebRTCCallbacks();

    // 4. Send local ICE candidates to Firestore (registered before offer creation)
    _webRTCService.onIceCandidate = (candidate) {
      _signallingService.addIceCandidate(
        callId: _currentCallId!,
        senderId: _currentUserId!,
        candidate: candidate,
      );
    };

    // 5. Listen for remote signalling (answers and ICE candidates)
    _signallingService.listenForSignalling(
      callId: _currentCallId!,
      myUserId: _currentUserId!,
      onAnswer: (answer) async {
        _ringingTimer?.cancel();
        await _webRTCService.setRemoteDescription(answer);
        _callStatusController.add(CallStatus.connecting);
      },
      onCandidate: (candidate) {
        _webRTCService.addIceCandidate(candidate);
      },
    );

    // 6. Listen for call status changes
    _signallingService.listenForCallUpdates(
      callId: _currentCallId!,
      onUpdate: (callModel) async {
        if (callModel.status == 'declined') {
          _callStatusController.add(CallStatus.declined);
          await _cleanup();
        } else if (callModel.status == 'ended') {
          _callStatusController.add(CallStatus.ended);
          await _cleanup();
        } else if (callModel.status == 'connection_failed' || callModel.status == 'failed') {
          _callStatusController.add(CallStatus.failed);
          await _cleanup();
        } else if (callModel.status == 'joining') {
          _callStatusController.add(CallStatus.joining);
          _ringingTimer?.cancel();
        }
      },
    );

    // 7. Create SDP offer (triggers ICE candidate generation)
    final offer = await _webRTCService.createOffer(isVideoCall: videoEnabled);

    // 8. Send offer via Firestore
    await _signallingService.createCall(
      callId: _currentCallId!,
      callerId: _currentUserId!,
      callerName: _currentUsername!,
      calleeId: calleeId,
      calleeName: calleeName,
      isVideoCall: videoEnabled,
      offer: offer,
    );

    // 9. Set user as in-call
    await _signallingService.setUserInCall(_currentUserId!, true);

    // 10. Start ringing timeout
    _startRingingTimeout();
  }

  // ─── Incoming Call Flow ──────────────────────────────────────────

  /// Accept an incoming call.
  Future<void> acceptCall({
    required CallModel callModel,
    required bool videoEnabled,
  }) async {
    _ringingTimer?.cancel();
    _ringingTimer = null;
    _currentCallId = callModel.callId;
    _isCaller = false;

    _callStatusController.add(CallStatus.connecting);

    // 1. Initialize local media
    await _webRTCService.initializeLocalStream(videoEnabled: videoEnabled);

    // 2. Create peer connection
    await _webRTCService.initPeerConnection();

    // 3. Set up WebRTC callbacks
    _setupWebRTCCallbacks();

    // 4. Send local ICE candidates (registered before SDP exchange)
    _webRTCService.onIceCandidate = (candidate) {
      _signallingService.addIceCandidate(
        callId: _currentCallId!,
        senderId: _currentUserId!,
        candidate: candidate,
      );
    };

    // 5. Listen for remote ICE candidates
    _signallingService.listenForSignalling(
      callId: _currentCallId!,
      myUserId: _currentUserId!,
      onCandidate: (candidate) {
        _webRTCService.addIceCandidate(candidate);
      },
    );

    // 6. Listen for call status changes
    _signallingService.listenForCallUpdates(
      callId: _currentCallId!,
      onUpdate: (updatedCall) {
        if (updatedCall.status == 'ended') {
          _callStatusController.add(CallStatus.ended);
          _cleanup();
        }
      },
    );

    // 7. Get and set remote description (the offer)
    final offer = await _signallingService.getCallOffer(_currentCallId!);
    if (offer != null) {
      await _webRTCService.setRemoteDescription(offer);
    } else {
      // Failed to get offer, we should abort
      await declineCall(callModel.callId);
      return;
    }

    // 8. Create and send SDP answer
    final answer = await _webRTCService.createAnswer(isVideoCall: videoEnabled);
    await _signallingService.sendCallAnswer(
      callId: _currentCallId!,
      calleeId: _currentUserId!,
      answer: answer,
    );

    // 9. Set user as in-call
    await _signallingService.setUserInCall(_currentUserId!, true);
  }

  /// Listen for call cancellation before the callee answers.
  /// This allows the IncomingCallScreen to dismiss if the caller hangs up or times out.
  void listenForCallCancellation({required String callId}) {
    // Start local ringing timeout on callee side to match caller's timeout
    _ringingTimer?.cancel();
    _ringingTimer = Timer(
      Duration(seconds: AppConstants.callRingingTimeoutSeconds),
      () {
        if (_currentCallId == null) {
          // If the callee hasn't answered yet, decline the call
          declineCall(callId);
        }
      },
    );

    _signallingService.listenForCallUpdates(
      callId: callId,
      onUpdate: (callModel) async {
        if (callModel.status == 'ended' ||
            callModel.status == 'declined' ||
            callModel.status == 'failed') {
          _ringingTimer?.cancel();
          _ringingTimer = null;
          _callStatusController.add(CallStatus.ended);
          await _cleanup();
        } else if (callModel.status == 'joining') {
          _ringingTimer?.cancel();
          _ringingTimer = null;
          _callStatusController.add(CallStatus.joining);
        }
      },
    );
  }

  /// Decline an incoming call.
  Future<void> declineCall(String callId) async {
    await _signallingService.declineCall(callId, _currentUserId!);
    _callStatusController.add(CallStatus.idle);
    await _cleanup();
  }

  // ─── Call Controls ───────────────────────────────────────────────

  /// End the current call.
  Future<void> endCall() async {
    if (_currentCallId != null) {
      await _signallingService.endCall(_currentCallId!, _currentUserId!);
    }
    _callStatusController.add(CallStatus.ended);
    await _cleanup();
  }

  /// Sets the call status to joining (e.g., when callee is on pre-call screen).
  Future<void> setCallJoining(String callId) async {
    await _signallingService.updateCallStatus(callId, 'joining');
  }

  /// Toggle microphone mute.
  void toggleMute() {
    _webRTCService.toggleMute();
    _broadcastMediaState();
  }

  /// Toggle camera on/off.
  void toggleCamera() {
    _webRTCService.toggleCamera();
    _broadcastMediaState();
  }

  void _broadcastMediaState() {
    final state = {
      'type': 'mediaState',
      'isMuted': _webRTCService.isMuted,
      'isCameraOff': _webRTCService.isCameraOff,
    };
    _webRTCService.sendDataChannelMessage(jsonEncode(state));
  }

  /// Toggle speaker.
  void toggleSpeaker() => _webRTCService.toggleSpeaker();

  /// Switch camera (front/back).
  Future<void> switchCamera() => _webRTCService.switchCamera();

  // ─── In-Call Chat ────────────────────────────────────────────────

  /// Send a chat message over the DataChannel.
  void sendChatMessage(String text) {
    if (_currentUserId == null) return;

    final message = ChatMessage(
      id: _uuid.v4(),
      senderId: _currentUserId!,
      senderName: _currentUsername ?? 'Me',
      text: text,
      timestamp: DateTime.now(),
      isMe: true,
    );

    _webRTCService.sendDataChannelMessage(jsonEncode(message.toJson()));
    _chatMessageController.add(message);
  }

  // ─── Private Helpers ─────────────────────────────────────────────

  void _setupWebRTCCallbacks() {
    _webRTCService.onRemoteStream = (stream) {
      _remoteStreamController.add(stream);
    };

    _webRTCService.onIceConnectionState = (state) {
      switch (state) {
        case RTCIceConnectionState.RTCIceConnectionStateConnected:
        case RTCIceConnectionState.RTCIceConnectionStateCompleted:
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          _callStatusController.add(CallStatus.connected);
          break;
        case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
          _callStatusController.add(CallStatus.reconnecting);
          // Start a 10-second reconnection timeout
          _reconnectTimer?.cancel();
          _reconnectTimer = Timer(const Duration(seconds: 10), () {
            // If still disconnected after 10s, force-end call
            if (_currentCallId != null && _currentUserId != null) {
              _signallingService.endCall(_currentCallId!, _currentUserId!, reason: 'connection_lost');
            }
            _callStatusController.add(CallStatus.failed);
            _cleanup();
          });
          break;
        case RTCIceConnectionState.RTCIceConnectionStateFailed:
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          // Update Firestore so the other side knows
          if (_currentCallId != null && _currentUserId != null) {
            _signallingService.endCall(_currentCallId!, _currentUserId!, reason: 'connection_failed');
          }
          _callStatusController.add(CallStatus.failed);
          _cleanup();
          break;
        case RTCIceConnectionState.RTCIceConnectionStateClosed:
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          if (_currentCallId != null && _currentUserId != null) {
            _signallingService.endCall(_currentCallId!, _currentUserId!);
          }
          _callStatusController.add(CallStatus.ended);
          _cleanup();
          break;
        default:
          break;
      }
    };

    _webRTCService.onDataChannelMessage = (message) {
      if (message.isBinary) return;
      try {
        final json = jsonDecode(message.text) as Map<String, dynamic>;
        
        // Handle media state updates
        if (json['type'] == 'mediaState') {
          _remoteMediaStateController.add({
            'isMuted': json['isMuted'] as bool? ?? false,
            'isCameraOff': json['isCameraOff'] as bool? ?? false,
          });
          return;
        }
        
        final chatMessage = ChatMessage.fromJson(json, _currentUserId!);
        _chatMessageController.add(chatMessage);
      } catch (_) {
        // Ignore malformed messages
      }
    };

    _webRTCService.onDataChannelState = (state) {
      final isOpen = state == RTCDataChannelState.RTCDataChannelOpen;
      _dataChannelStateController.add(isOpen);
      if (isOpen) {
        _broadcastMediaState();
      }
    };
  }

  Timer? _ringingTimer;
  Timer? _reconnectTimer;

  void _startRingingTimeout() {
    _ringingTimer?.cancel();
    _ringingTimer = Timer(
      Duration(seconds: AppConstants.callRingingTimeoutSeconds),
      () async {
        // Only timeout if still ringing
        if (_currentCallId != null) {
          await _signallingService.endCall(_currentCallId!, _currentUserId!);
          _callStatusController.add(CallStatus.failed);
          await _cleanup();
        }
      },
    );
  }

  Future<void> _cleanup() async {
    _ringingTimer?.cancel();
    _ringingTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    if (_currentUserId != null) {
      await _signallingService.setUserInCall(_currentUserId!, false);
    }

    if (_currentCallId != null) {
      // Clean up Firestore call data immediately
      final callId = _currentCallId!;
      _signallingService.cleanupCall(callId);
    }

    await _webRTCService.dispose();
    _signallingService.cleanupCallSubscriptions();

    _currentCallId = null;
    _isCaller = false;
  }

  /// Dispose everything.
  Future<void> dispose() async {
    _ringingTimer?.cancel();
    _reconnectTimer?.cancel();
    await _webRTCService.dispose();
    _signallingService.dispose();

    await _callStatusController.close();
    await _remoteStreamController.close();
    await _chatMessageController.close();
    await _incomingCallController.close();
    await _dataChannelStateController.close();
    await _remoteMediaStateController.close();
  }
}
