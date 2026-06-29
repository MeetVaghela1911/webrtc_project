import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/models/call_status.dart';
import '../../../domain/repositories/call_repository.dart';
import '../../../data/services/notification_service.dart';
import 'call_event.dart';
import 'call_state.dart';

/// BLoC managing the full call lifecycle.
///
/// Coordinates with [CallRepository] and translates domain events
/// into UI-consumable states.
class CallBloc extends Bloc<CallEvent, CallState> {
  final CallRepository _callRepository;

  StreamSubscription? _callStatusSubscription;
  StreamSubscription? _remoteStreamSubscription;
  StreamSubscription? _incomingCallSubscription;
  StreamSubscription? _remoteMediaStateSubscription;
  Timer? _callDurationTimer;

  CallBloc({
    required CallRepository callRepository,
  })  : _callRepository = callRepository,
        super(const CallState()) {
    on<InitiateCall>(_onInitiateCall);
    on<IncomingCallReceived>(_onIncomingCallReceived);
    on<AcceptCall>(_onAcceptCall);
    on<DeclineCall>(_onDeclineCall);
    on<SetCallJoining>(_onSetCallJoining);
    on<EndCall>(_onEndCall);
    on<CallStatusChanged>(_onCallStatusChanged);
    on<ToggleMute>(_onToggleMute);
    on<ToggleCamera>(_onToggleCamera);
    on<ToggleSpeaker>(_onToggleSpeaker);
    on<SwitchCamera>(_onSwitchCamera);
    on<RemoteStreamReceived>(_onRemoteStreamReceived);
    on<RemoteMediaStateChanged>(_onRemoteMediaStateChanged);
    on<ResetCallState>(_onResetCallState);

    _subscribeToRepository();
  }

  void _subscribeToRepository() {
    _callStatusSubscription = _callRepository.callStatusStream.listen(
      (status) => add(CallStatusChanged(status)),
    );

    _remoteStreamSubscription = _callRepository.remoteStreamStream.listen(
      (_) => add(const RemoteStreamReceived()),
    );

    _incomingCallSubscription = _callRepository.incomingCallStream.listen(
      (callModel) => add(IncomingCallReceived(callModel)),
    );

    _remoteMediaStateSubscription = _callRepository.remoteMediaStateStream.listen(
      (state) => add(RemoteMediaStateChanged(
        isMuted: state['isMuted'] ?? false,
        isCameraOff: state['isCameraOff'] ?? false,
      )),
    );
  }

  Future<void> _onInitiateCall(
    InitiateCall event,
    Emitter<CallState> emit,
  ) async {
    try {
      await _callRepository.initiateCall(
        calleeId: event.calleeId,
        calleeName: event.calleeName,
        videoEnabled: event.videoEnabled,
      );

      emit(state.copyWith(
        status: CallStatus.ringingOutgoing,
        isVideoCall: event.videoEnabled,
        localStream: _callRepository.webRTCService.localStream,
        isMuted: _callRepository.webRTCService.isMuted,
        isCameraOff: _callRepository.webRTCService.isCameraOff,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Failed to initiate call: $e',
      ));
    }
  }

  void _onIncomingCallReceived(
    IncomingCallReceived event,
    Emitter<CallState> emit,
  ) {
    // Only show incoming call if we're idle
    if (state.status == CallStatus.idle) {
      emit(state.copyWith(
        status: CallStatus.ringingIncoming,
        callModel: event.callModel,
        isVideoCall: event.callModel.type == 'video',
      ));

      // Show notification
      NotificationService.showIncomingCallNotification(
        callerName: event.callModel.callerName,
        isVideoCall: event.callModel.type == 'video',
        callId: event.callModel.callId,
      );

      // Start listening for call doc changes so if the caller cancels,
      // the callee gets notified immediately.
      _callRepository.listenForCallCancellation(
        callId: event.callModel.callId,
      );
    }
  }

  Future<void> _onAcceptCall(
    AcceptCall event,
    Emitter<CallState> emit,
  ) async {
    try {
      emit(state.copyWith(status: CallStatus.connecting));
      NotificationService.cancelIncomingCallNotification();

      await _callRepository.acceptCall(
        callModel: event.callModel,
        videoEnabled: event.videoEnabled,
      );

      emit(state.copyWith(
        localStream: _callRepository.webRTCService.localStream,
        isMuted: _callRepository.webRTCService.isMuted,
        isCameraOff: _callRepository.webRTCService.isCameraOff,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: CallStatus.failed,
        errorMessage: 'Failed to accept call: $e',
      ));
      // Notify sender that the call failed (we can use declineCall to clean up)
      await _callRepository.declineCall(event.callModel.callId);
    }
  }

  Future<void> _onDeclineCall(
    DeclineCall event,
    Emitter<CallState> emit,
  ) async {
    NotificationService.cancelIncomingCallNotification();
    await _callRepository.declineCall(event.callId);
    emit(const CallState()); // Reset to idle
  }

  Future<void> _onSetCallJoining(
    SetCallJoining event,
    Emitter<CallState> emit,
  ) async {
    NotificationService.cancelIncomingCallNotification();
    await _callRepository.setCallJoining(event.callId);
    emit(state.copyWith(status: CallStatus.joining));
  }

  Future<void> _onEndCall(
    EndCall event,
    Emitter<CallState> emit,
  ) async {
    NotificationService.cancelIncomingCallNotification();
    _callDurationTimer?.cancel();
    await _callRepository.endCall();
    emit(state.copyWith(status: CallStatus.ended));

    // Auto-reset to idle after showing "ended" state briefly
    await Future.delayed(const Duration(seconds: 2));
    emit(const CallState());
  }

  void _onCallStatusChanged(
    CallStatusChanged event,
    Emitter<CallState> emit,
  ) {
    final status = event.status as CallStatus;

    if (status == CallStatus.connected) {
      _startCallDurationTimer(emit);
    } else if (status == CallStatus.ended ||
        status == CallStatus.failed ||
        status == CallStatus.declined) {
      _callDurationTimer?.cancel();
    }

    if (status != CallStatus.ringingIncoming) {
      NotificationService.cancelIncomingCallNotification();
    }

    emit(state.copyWith(
      status: status,
      remoteStream: _callRepository.webRTCService.remoteStream,
    ));

    // Auto-reset for terminal states
    if (status == CallStatus.ended ||
        status == CallStatus.failed ||
        status == CallStatus.declined) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (!isClosed) {
          add(const ResetCallState());
        }
      });
    }
  }

  void _onToggleMute(ToggleMute event, Emitter<CallState> emit) {
    _callRepository.toggleMute();
    emit(state.copyWith(
      isMuted: _callRepository.webRTCService.isMuted,
    ));
  }

  void _onToggleCamera(ToggleCamera event, Emitter<CallState> emit) {
    _callRepository.toggleCamera();
    emit(state.copyWith(
      isCameraOff: _callRepository.webRTCService.isCameraOff,
    ));
  }

  void _onToggleSpeaker(ToggleSpeaker event, Emitter<CallState> emit) {
    _callRepository.toggleSpeaker();
    emit(state.copyWith(
      isSpeakerOn: _callRepository.webRTCService.isSpeakerOn,
    ));
  }

  Future<void> _onSwitchCamera(
    SwitchCamera event,
    Emitter<CallState> emit,
  ) async {
    await _callRepository.switchCamera();
    emit(state.copyWith(
      isFrontCamera: _callRepository.webRTCService.isFrontCamera,
    ));
  }

  void _onRemoteStreamReceived(
    RemoteStreamReceived event,
    Emitter<CallState> emit,
  ) {
    emit(state.copyWith(
      remoteStream: _callRepository.webRTCService.remoteStream,
    ));
  }

  void _onRemoteMediaStateChanged(
    RemoteMediaStateChanged event,
    Emitter<CallState> emit,
  ) {
    emit(state.copyWith(
      isRemoteMuted: event.isMuted,
      isRemoteCameraOff: event.isCameraOff,
    ));
  }

  void _onResetCallState(ResetCallState event, Emitter<CallState> emit) {
    NotificationService.cancelIncomingCallNotification();
    _callDurationTimer?.cancel();
    emit(const CallState());
  }

  void _startCallDurationTimer(Emitter<CallState> emit) {
    _callDurationTimer?.cancel();
    _callDurationTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        // Duration is tracked in the CallScreen widget directly
      },
    );
  }

  @override
  Future<void> close() {
    _callStatusSubscription?.cancel();
    _remoteStreamSubscription?.cancel();
    _incomingCallSubscription?.cancel();
    _remoteMediaStateSubscription?.cancel();
    _callDurationTimer?.cancel();
    return super.close();
  }
}
