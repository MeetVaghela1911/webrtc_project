import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:webrtc_project/domain/models/call_status.dart';
import 'package:webrtc_project/domain/models/call_model.dart';
import 'package:webrtc_project/domain/repositories/call_repository.dart';
import 'package:webrtc_project/presentation/blocs/call/call_bloc.dart';
import 'package:webrtc_project/presentation/blocs/call/call_event.dart';
import 'package:webrtc_project/presentation/blocs/call/call_state.dart';
import 'package:webrtc_project/data/webrtc/webrtc_service.dart';

class MockCallRepository extends Mock implements CallRepository {}
class MockWebRTCService extends Mock implements WebRTCService {}

void main() {
  group('CallBloc', () {
    late MockCallRepository mockCallRepository;
    late MockWebRTCService mockWebRTCService;
    late StreamController<CallStatus> statusController;
    late StreamController<MediaStream> remoteStreamController;
    late StreamController<CallModel> incomingCallController;
    late StreamController<Map<String, bool>> remoteMediaController;

    setUp(() {
      mockCallRepository = MockCallRepository();
      mockWebRTCService = MockWebRTCService();

      statusController = StreamController<CallStatus>.broadcast();
      remoteStreamController = StreamController<MediaStream>.broadcast();
      incomingCallController = StreamController<CallModel>.broadcast();
      remoteMediaController = StreamController<Map<String, bool>>.broadcast();

      when(() => mockCallRepository.callStatusStream).thenAnswer((_) => statusController.stream);
      when(() => mockCallRepository.remoteStreamStream).thenAnswer((_) => remoteStreamController.stream);
      when(() => mockCallRepository.incomingCallStream).thenAnswer((_) => incomingCallController.stream);
      when(() => mockCallRepository.remoteMediaStateStream).thenAnswer((_) => remoteMediaController.stream);
      when(() => mockCallRepository.webRTCService).thenReturn(mockWebRTCService);

      when(() => mockWebRTCService.localStream).thenReturn(null);
      when(() => mockWebRTCService.remoteStream).thenReturn(null);
      when(() => mockWebRTCService.isMuted).thenReturn(false);
      when(() => mockWebRTCService.isCameraOff).thenReturn(false);
      when(() => mockWebRTCService.isSpeakerOn).thenReturn(true);
      when(() => mockWebRTCService.isFrontCamera).thenReturn(true);
    });

    tearDown(() {
      statusController.close();
      remoteStreamController.close();
      incomingCallController.close();
      remoteMediaController.close();
    });

    blocTest<CallBloc, CallState>(
      'emits correct state when CallStatusChanged is added',
      build: () => CallBloc(callRepository: mockCallRepository),
      act: (bloc) => bloc.add(const CallStatusChanged(CallStatus.connecting)),
      expect: () => [
        const CallState(status: CallStatus.connecting),
      ],
    );

    blocTest<CallBloc, CallState>(
      'emits correct state when InitiateCall succeeds',
      build: () {
        when(() => mockCallRepository.initiateCall(
          calleeId: '456',
          calleeName: 'bob',
          videoEnabled: true,
        )).thenAnswer((_) async {});
        return CallBloc(callRepository: mockCallRepository);
      },
      act: (bloc) => bloc.add(const InitiateCall(
        calleeId: '456',
        calleeName: 'bob',
        videoEnabled: true,
      )),
      expect: () => [
        const CallState(
          status: CallStatus.ringingOutgoing,
          isVideoCall: true,
          isMuted: false,
          isCameraOff: false,
        ),
      ],
    );
  });
}
