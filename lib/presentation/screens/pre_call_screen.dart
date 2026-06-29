import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme.dart';
import '../../domain/repositories/call_repository.dart';
import '../../domain/models/user_model.dart';
import '../../domain/models/call_model.dart';
import '../blocs/call/call_bloc.dart';
import '../blocs/call/call_event.dart';
import '../blocs/call/call_state.dart';
import '../../domain/models/call_status.dart';
import '../blocs/chat/chat_bloc.dart';
import '../blocs/chat/chat_event.dart';
import 'call_screen.dart';

class PreCallScreen extends StatefulWidget {
  final CallRepository callRepository;
  
  // Either callee info (for outgoing) or callModel (for incoming)
  final UserModel? callee;
  final CallModel? incomingCall;
  final bool isVideoCall;

  const PreCallScreen({
    super.key,
    required this.callRepository,
    this.callee,
    this.incomingCall,
    required this.isVideoCall,
  });

  @override
  State<PreCallScreen> createState() => _PreCallScreenState();
}

class _PreCallScreenState extends State<PreCallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initRenderer();
  }

  Future<void> _initRenderer() async {
    await _localRenderer.initialize();
    
    try {
      final stream = await widget.callRepository.webRTCService.initializeLocalStream(
        videoEnabled: widget.isVideoCall,
      );
      
      if (mounted) {
        setState(() {
          _localRenderer.srcObject = stream;
          _isMuted = widget.callRepository.webRTCService.isMuted;
          _isCameraOff = widget.callRepository.webRTCService.isCameraOff;
          _isInitialized = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to access media: $e')),
        );
      }
    }
  }

  void _toggleMute() {
    widget.callRepository.toggleMute();
    setState(() {
      _isMuted = widget.callRepository.webRTCService.isMuted;
    });
  }

  void _toggleCamera() {
    widget.callRepository.toggleCamera();
    setState(() {
      _isCameraOff = widget.callRepository.webRTCService.isCameraOff;
    });
  }

  void _startOrJoinCall() {
    final callBloc = context.read<CallBloc>();
    final chatBloc = ChatBloc(callRepository: widget.callRepository);

    if (widget.callee != null) {
      // Outgoing call
      callBloc.add(InitiateCall(
        calleeId: widget.callee!.userId,
        calleeName: widget.callee!.username,
        videoEnabled: widget.isVideoCall,
      ));
    } else if (widget.incomingCall != null) {
      // Incoming call
      callBloc.add(AcceptCall(
        callModel: widget.incomingCall!,
        videoEnabled: widget.isVideoCall,
      ));
    }

    chatBloc.add(const StartChat());

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: callBloc),
            BlocProvider.value(value: chatBloc),
          ],
          child: CallScreen(
            callRepository: widget.callRepository,
            remoteName: widget.callee?.username ?? widget.incomingCall?.callerName ?? 'Unknown',
          ),
        ),
      ),
    );
  }

  void _goBack() {
    // Dispose stream since we are cancelling the call preparation
    widget.callRepository.webRTCService.dispose();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _localRenderer.srcObject = null;
    _localRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.callee != null ? 'Call ${widget.callee!.username}' : 'Join Call';
    final displayName = widget.callee?.username ?? widget.incomingCall?.callerName ?? 'Unknown';
    
    return BlocListener<CallBloc, CallState>(
      listener: (context, state) {
        // If the call is dropped or cancelled while we are on the PreCall screen
        if (state.status == CallStatus.ended ||
            state.status == CallStatus.failed ||
            state.status == CallStatus.declined) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Call ${state.status.name}'),
              backgroundColor: AppTheme.colors.red,
            ),
          );
          _goBack();
        }
      },
      child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.colors.background,
        appBar: AppBar(
          title: Text(
            'Ready to $title?',
            style: TextStyle(color: AppTheme.colors.textDark),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppTheme.colors.textDark),
            onPressed: _goBack,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.colors.cardDark,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.colors.divider),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(10),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_isInitialized)
                        const Center(child: CircularProgressIndicator())
                      else if (_isCameraOff || !widget.isVideoCall)
                        Center(
                          child: widget.isVideoCall
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.videocam_off,
                                      size: 80,
                                      color: AppTheme.colors.textGray,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Camera is Off',
                                      style: TextStyle(
                                        color: AppTheme.colors.textDark,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                )
                              : _PulsingAvatar(username: displayName),
                        )
                      else
                        RTCVideoView(
                          _localRenderer,
                          mirror: true,
                          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                    ],
                  ),
                ),
              ),
              
              // Controls Section (Moved outside the card)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildControlButton(
                      icon: _isMuted ? Icons.mic_off : Icons.mic,
                      isOff: _isMuted,
                      onPressed: _toggleMute,
                    ),
                    if (widget.isVideoCall) const SizedBox(width: 32),
                    if (widget.isVideoCall)
                      _buildControlButton(
                        icon: _isCameraOff ? Icons.videocam_off : Icons.videocam,
                        isOff: _isCameraOff,
                        onPressed: _toggleCamera,
                      ),
                  ],
                ),
              ),
              
              // Start/Join Call Button
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: ElevatedButton(
                  onPressed: _isInitialized ? _startOrJoinCall : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    minimumSize: const Size(double.infinity, 56),
                    elevation: 4,
                  ),
                  child: Text(
                    widget.callee != null ? 'Start Call' : 'Join Call',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ), // Column
        ), // SafeArea
      ), // Scaffold
    ), // PopScope
    ); // BlocListener
  }

  Widget _buildControlButton({
    required IconData icon,
    required bool isOff,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: isOff ? AppTheme.colors.red : AppTheme.colors.colorPrimaryLight,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Icon(
            icon,
            size: 32,
            color: isOff ? Colors.white : AppTheme.colors.colorPrimaryDark,
          ),
        ),
      ),
    );
  }
}

class _PulsingAvatar extends StatefulWidget {
  final String username;
  const _PulsingAvatar({required this.username});

  @override
  State<_PulsingAvatar> createState() => _PulsingAvatarState();
}

class _PulsingAvatarState extends State<_PulsingAvatar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: 140 + (_controller.value * 40),
          height: 140 + (_controller.value * 40),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.colors.colorPrimary.withAlpha(20 + (_controller.value * 30).toInt()),
            border: Border.all(
              color: AppTheme.colors.colorPrimary.withAlpha((_controller.value * 80).toInt()),
              width: 2,
            )
          ),
          child: Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.colors.colorPrimary,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.colors.colorPrimary.withAlpha(100),
                    blurRadius: 15,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  widget.username.isNotEmpty ? widget.username[0].toUpperCase() : '?',
                  style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
