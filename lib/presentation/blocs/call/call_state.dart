import 'package:equatable/equatable.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../domain/models/call_model.dart';
import '../../../domain/models/call_status.dart';

/// States for the CallBloc.
class CallState extends Equatable {
  final CallStatus status;
  final CallModel? callModel;
  final bool isVideoCall;
  final MediaStream? localStream;
  final MediaStream? remoteStream;
  final bool isMuted;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final bool isFrontCamera;
  final bool isRemoteMuted;
  final bool isRemoteCameraOff;
  final Duration callDuration;
  final String? errorMessage;

  const CallState({
    this.status = CallStatus.idle,
    this.callModel,
    this.isVideoCall = true,
    this.localStream,
    this.remoteStream,
    this.isMuted = false,
    this.isCameraOff = false,
    this.isSpeakerOn = true,
    this.isFrontCamera = true,
    this.isRemoteMuted = false,
    this.isRemoteCameraOff = false,
    this.callDuration = Duration.zero,
    this.errorMessage,
  });

  CallState copyWith({
    CallStatus? status,
    CallModel? callModel,
    bool? isVideoCall,
    MediaStream? localStream,
    MediaStream? remoteStream,
    bool? isMuted,
    bool? isCameraOff,
    bool? isSpeakerOn,
    bool? isFrontCamera,
    bool? isRemoteMuted,
    bool? isRemoteCameraOff,
    Duration? callDuration,
    String? errorMessage,
  }) {
    return CallState(
      status: status ?? this.status,
      callModel: callModel ?? this.callModel,
      isVideoCall: isVideoCall ?? this.isVideoCall,
      localStream: localStream ?? this.localStream,
      remoteStream: remoteStream ?? this.remoteStream,
      isMuted: isMuted ?? this.isMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      isRemoteMuted: isRemoteMuted ?? this.isRemoteMuted,
      isRemoteCameraOff: isRemoteCameraOff ?? this.isRemoteCameraOff,
      callDuration: callDuration ?? this.callDuration,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        callModel,
        isVideoCall,
        localStream,
        remoteStream,
        isMuted,
        isCameraOff,
        isSpeakerOn,
        isFrontCamera,
        isRemoteMuted,
        isRemoteCameraOff,
        callDuration,
        errorMessage,
      ];
}
