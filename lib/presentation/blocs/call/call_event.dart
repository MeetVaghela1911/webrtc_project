import 'package:equatable/equatable.dart';

import '../../../domain/models/call_model.dart';

/// Events for the CallBloc.
abstract class CallEvent extends Equatable {
  const CallEvent();

  @override
  List<Object?> get props => [];
}

/// Initiate a call to another user.
class InitiateCall extends CallEvent {
  final String calleeId;
  final String calleeName;
  final bool videoEnabled;

  const InitiateCall({
    required this.calleeId,
    required this.calleeName,
    this.videoEnabled = true,
  });

  @override
  List<Object?> get props => [calleeId, calleeName, videoEnabled];
}

/// An incoming call was received.
class IncomingCallReceived extends CallEvent {
  final CallModel callModel;
  const IncomingCallReceived(this.callModel);

  @override
  List<Object?> get props => [callModel];
}

/// Accept the current incoming call.
class AcceptCall extends CallEvent {
  final CallModel callModel;
  final bool videoEnabled;

  const AcceptCall({
    required this.callModel,
    this.videoEnabled = true,
  });

  @override
  List<Object?> get props => [callModel, videoEnabled];
}

/// Decline the current incoming call.
class DeclineCall extends CallEvent {
  final String callId;
  const DeclineCall(this.callId);

  @override
  List<Object?> get props => [callId];
}

/// Set the call status to joining.
class SetCallJoining extends CallEvent {
  final String callId;
  const SetCallJoining(this.callId);

  @override
  List<Object?> get props => [callId];
}

/// End the current active call.
class EndCall extends CallEvent {
  const EndCall();
}

/// Call status changed (from repository stream).
class CallStatusChanged extends CallEvent {
  final dynamic status;
  const CallStatusChanged(this.status);

  @override
  List<Object?> get props => [status];
}

/// Toggle microphone mute.
class ToggleMute extends CallEvent {
  const ToggleMute();
}

/// Toggle camera on/off.
class ToggleCamera extends CallEvent {
  const ToggleCamera();
}

/// Toggle speaker.
class ToggleSpeaker extends CallEvent {
  const ToggleSpeaker();
}

/// Switch camera (front/back).
class SwitchCamera extends CallEvent {
  const SwitchCamera();
}

/// Remote stream received.
class RemoteStreamReceived extends CallEvent {
  const RemoteStreamReceived();
}

/// Reset call state to idle.
class ResetCallState extends CallEvent {
  const ResetCallState();
}

/// Remote media state changed (mute/camera toggled).
class RemoteMediaStateChanged extends CallEvent {
  final bool isMuted;
  final bool isCameraOff;

  const RemoteMediaStateChanged({
    required this.isMuted,
    required this.isCameraOff,
  });

  @override
  List<Object?> get props => [isMuted, isCameraOff];
}
