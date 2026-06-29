import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart' as webrtc;
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/constants.dart';

// This is the heart of our WebRTC engine.
// It juggles the RTCPeerConnection, grabs the local camera/mic streams,
// builds the SDP handshakes, and handles all those annoying ICE candidates.
// Also manages the data channel so we can send chat messages back and forth.
class WebRTCService {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  RTCDataChannel? _dataChannel;
  final List<RTCIceCandidate> _remoteCandidateQueue = [];
  bool _hasRemoteDescription = false;

  // Callbacks
  void Function(MediaStream)? onRemoteStream;
  void Function(RTCIceCandidate)? onIceCandidate;
  void Function(RTCIceConnectionState)? onIceConnectionState;
  void Function(RTCDataChannelMessage)? onDataChannelMessage;
  void Function(RTCDataChannelState)? onDataChannelState;

  // State
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = true;
  bool _isFrontCamera = true;

  bool get isMuted => _isMuted;
  bool get isCameraOff => _isCameraOff;
  bool get isSpeakerOn => _isSpeakerOn;
  bool get isFrontCamera => _isFrontCamera;
  RTCPeerConnection? get peerConnection => _peerConnection;
  MediaStream? get localStream => _localStream;
  MediaStream? get remoteStream => _remoteStream;
  RTCDataChannel? get dataChannel => _dataChannel;

  // Fire up the camera and mic and grab the local stream.
  Future<MediaStream> initializeLocalStream({bool videoEnabled = true}) async {
    if (_localStream != null) {
      return _localStream!;
    }


    final constraints = <String, dynamic>{
      'audio': true,
      'video': videoEnabled
          ? {
              'facingMode': 'user',
              'width': {'ideal': 1280},
              'height': {'ideal': 720},
            }
          : false,
    };

    _localStream = await navigator.mediaDevices.getUserMedia(constraints);
    return _localStream!;
  }

  // Set up a fresh peer connection and wire up all the event listeners.
  Future<RTCPeerConnection> initPeerConnection() async {
    _peerConnection = await webrtc.createPeerConnection(
      AppConstants.webRTCConfig,
      {},
    );

    // Add local tracks to the peer connection
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }
    }

    // Listen for remote tracks
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        onRemoteStream?.call(_remoteStream!);
      }
    };

    // Listen for ICE candidates
    _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      onIceCandidate?.call(candidate);
    };

    // Listen for ICE connection state changes
    _peerConnection!.onIceConnectionState =
        (RTCIceConnectionState state) {
      onIceConnectionState?.call(state);
    };

    // Set up data channel for chat
    _setupDataChannel();

    return _peerConnection!;
  }

  // Initialize the WebRTC DataChannel. This is what we use for our in-call text chat.
  void _setupDataChannel() {
    // As caller, create the data channel
    final dataChannelInit = RTCDataChannelInit()
      ..ordered = true
      ..maxRetransmits = 30;

    _peerConnection!
        .createDataChannel(
      AppConstants.chatDataChannelLabel,
      dataChannelInit,
    )
        .then((channel) {
      _dataChannel = channel;
      _configureDataChannel(channel);
    });

    // As callee, receive the data channel
    _peerConnection!.onDataChannel = (RTCDataChannel channel) {
      _dataChannel = channel;
      _configureDataChannel(channel);
    };
  }

  void _configureDataChannel(RTCDataChannel channel) {
    channel.onMessage = (RTCDataChannelMessage message) {
      onDataChannelMessage?.call(message);
    };
    channel.onDataChannelState = (RTCDataChannelState state) {
      onDataChannelState?.call(state);
    };
  }

  // Build the SDP offer. This kicks off the whole connection handshake.
  Future<RTCSessionDescription> createOffer({bool isVideoCall = true}) async {
    final constraints = <String, dynamic>{
      'mandatory': {
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': isVideoCall,
      },
      'optional': <Map<String, dynamic>>[],
    };
    final offer = await _peerConnection!.createOffer(constraints);
    await _peerConnection!.setLocalDescription(offer);
    return offer;
  }

  // Build the SDP answer in response to an incoming offer.
  Future<RTCSessionDescription> createAnswer({bool isVideoCall = true}) async {
    final constraints = <String, dynamic>{
      'mandatory': {
        'OfferToReceiveAudio': true,
        'OfferToReceiveVideo': isVideoCall,
      },
      'optional': <Map<String, dynamic>>[],
    };
    final answer = await _peerConnection!.createAnswer(constraints);
    await _peerConnection!.setLocalDescription(answer);
    return answer;
  }

  // Slap the remote SDP description onto our peer connection.
  // We also flush any ICE candidates we queued up while waiting for this.
  Future<void> setRemoteDescription(RTCSessionDescription description) async {
    await _peerConnection!.setRemoteDescription(description);
    _hasRemoteDescription = true;
    
    // Flush queued candidates
    for (final candidate in _remoteCandidateQueue) {
      await _peerConnection!.addCandidate(candidate);
    }
    _remoteCandidateQueue.clear();
  }

  // Toss an incoming remote ICE candidate into the connection.
  // If we don't have the remote description yet, queue it up so we don't drop it.
  Future<void> addIceCandidate(RTCIceCandidate candidate) async {
    if (_hasRemoteDescription) {
      await _peerConnection!.addCandidate(candidate);
    } else {
      _remoteCandidateQueue.add(candidate);
    }
  }

  // Blast a text message over our dedicated chat DataChannel.
  Future<void> sendDataChannelMessage(String message) async {
    if (_dataChannel?.state == RTCDataChannelState.RTCDataChannelOpen) {
      _dataChannel!.send(RTCDataChannelMessage(message));
    }
  }

  // ─── Media Controls ──────────────────────────────────────────────

  // Flip the mic on or off.
  void toggleMute() {
    _isMuted = !_isMuted;
    final audioTracks = _localStream?.getAudioTracks();
    if (audioTracks != null && audioTracks.isNotEmpty) {
      audioTracks[0].enabled = !_isMuted;
    }
  }

  // Flip the camera on or off.
  void toggleCamera() {
    _isCameraOff = !_isCameraOff;
    final videoTracks = _localStream?.getVideoTracks();
    if (videoTracks != null && videoTracks.isNotEmpty) {
      videoTracks[0].enabled = !_isCameraOff;
    }
  }

  // Switch between earpiece and speakerphone.
  void toggleSpeaker() {
    _isSpeakerOn = !_isSpeakerOn;
    // Also toggle speakerphone mode
    Helper.setSpeakerphoneOn(_isSpeakerOn);
  }

  // Flip between the front selfie cam and the back cam.
  Future<void> switchCamera() async {
    final videoTracks = _localStream?.getVideoTracks();
    if (videoTracks != null && videoTracks.isNotEmpty) {
      await Helper.switchCamera(videoTracks[0]);
      _isFrontCamera = !_isFrontCamera;
    }
  }

  // Nuke everything. Clean up streams, tracks, data channels, and the peer connection
  // so the hardware lights actually turn off and we don't leak memory.
  Future<void> dispose() async {
    _dataChannel?.close();
    _dataChannel = null;

    if (_localStream != null) {
      for (var track in _localStream!.getTracks()) {
        track.enabled = false;
        track.stop();
      }
      await _localStream!.dispose();
      _localStream = null;
    }

    if (_remoteStream != null) {
      for (var track in _remoteStream!.getTracks()) {
        track.enabled = false;
        track.stop();
      }
      await _remoteStream!.dispose();
      _remoteStream = null;
    }

    await _peerConnection?.close();
    await _peerConnection?.dispose();
    _peerConnection = null;

    _isMuted = false;
    _isCameraOff = false;
    _isSpeakerOn = true;
    _isFrontCamera = true;
    _hasRemoteDescription = false;
    _remoteCandidateQueue.clear();
  }
}
