import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/theme.dart';
import '../../data/services/pip_service.dart';
import '../../domain/models/call_status.dart';
import '../../domain/repositories/call_repository.dart';
import '../blocs/call/call_bloc.dart';
import '../blocs/call/call_event.dart';
import '../blocs/call/call_state.dart';
import '../blocs/chat/chat_bloc.dart';
import '../blocs/chat/chat_event.dart';
import '../blocs/chat/chat_state.dart';
import '../widgets/audio_level_meter.dart';
import '../widgets/call_controls.dart';

import '../widgets/chat_overlay.dart';

/// Active call screen with video renderers, controls, and chat overlay.
class CallScreen extends StatefulWidget {
  final CallRepository callRepository;
  final String remoteName;

  const CallScreen({
    super.key,
    required this.callRepository,
    required this.remoteName,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  bool _isChatOpen = false;
  bool _showControls = true;
  Timer? _hideControlsTimer;
  Timer? _callDurationTimer;
  int _callDurationSeconds = 0;

  // Draggable PiP position
  double _pipX = 16;
  double _pipY = 80;

  @override
  void initState() {
    super.initState();
    _initRenderers();
    _startAutoHideControls();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();

    // Bind local stream if available
    final localStream = widget.callRepository.webRTCService.localStream;
    if (localStream != null) {
      _localRenderer.srcObject = localStream;
    }

    // Listen for remote stream
    widget.callRepository.remoteStreamStream.listen((stream) {
      if (mounted) {
        setState(() {
          _remoteRenderer.srcObject = stream;
        });
      }
    });

    // If remote stream already available
    final remoteStream = widget.callRepository.webRTCService.remoteStream;
    if (remoteStream != null) {
      _remoteRenderer.srcObject = remoteStream;
    }
  }

  void _startAutoHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startAutoHideControls();
    }
  }

  void _toggleChat() {
    setState(() {
      _isChatOpen = !_isChatOpen;
    });
    if (_isChatOpen) {
      context.read<ChatBloc>().add(const MarkMessagesRead());
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _callDurationTimer?.cancel();
    _localRenderer.srcObject = null;
    _remoteRenderer.srcObject = null;
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CallBloc, CallState>(
      listener: (context, state) {
        // Update renderer sources
        if (state.localStream != null) {
          _localRenderer.srcObject = state.localStream;
        }
        if (state.remoteStream != null) {
          _remoteRenderer.srcObject = state.remoteStream;
        }

        // Start duration timer when connected
        if (state.status == CallStatus.connected &&
            _callDurationTimer == null) {
          _callDurationTimer = Timer.periodic(
            const Duration(seconds: 1),
            (_) {
              if (mounted) {
                setState(() => _callDurationSeconds++);
              }
            },
          );
          // Notify native for auto-PiP
          PipService.setInCall(true);
        }

        // Navigate back on terminal states
        if (state.status == CallStatus.ended ||
            state.status == CallStatus.failed ||
            state.status == CallStatus.declined) {
          _callDurationTimer?.cancel();
          PipService.setInCall(false);
          
          // Immediately turn off hardware devices
          final localStream = widget.callRepository.webRTCService.localStream;
          if (localStream != null) {
            for (var track in localStream.getTracks()) {
              track.enabled = false;
              track.stop();
            }
          }

          // Immediately detach streams to release hardware locks
          _localRenderer.srcObject = null;
          _remoteRenderer.srcObject = null;

          Future.delayed(const Duration(seconds: 2), () {
            if (context.mounted) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          });
        }
      },
      builder: (context, state) {
        final isVideoCall = state.isVideoCall;
        final isRinging = state.status == CallStatus.ringingOutgoing ||
            state.status == CallStatus.connecting ||
            state.status == CallStatus.joining;
        final isConnected = state.status == CallStatus.connected || state.status == CallStatus.connecting;
        final isFullyConnected = state.status == CallStatus.connected;
        final controlsVisible = !isFullyConnected || _showControls || !isVideoCall;

        return BlocListener<ChatBloc, ChatState>(
          listener: (context, chatState) {
            if (_isChatOpen && chatState.unreadCount > 0) {
              context.read<ChatBloc>().add(const MarkMessagesRead());
            }
          },
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                _showEndCallDialog(context);
              }
            },
            child: Scaffold(
              backgroundColor: isVideoCall ? Colors.black : AppTheme.colors.background,
              body: SizedBox.expand(
                child: Stack(
                  children: [
                    // ── Background: full-screen view ──
                    GestureDetector(
                      onTap: isVideoCall ? _toggleControls : null,
                      child: _buildMainView(state, isVideoCall, isRinging, isConnected),
                    ),

                    // ── Caller Name & Duration/Status (Header) ──
                    if (controlsVisible)
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 24,
                        left: 0,
                        right: 0,
                        child: Column(
                          children: [
                            Text(
                              widget.remoteName,
                              style: TextStyle(
                                color: isVideoCall ? Colors.white : AppTheme.colors.textDark,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                shadows: isVideoCall ? const [
                                  Shadow(blurRadius: 10, color: Colors.black87),
                                ] : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            if (isConnected)
                              Text(
                                state.status == CallStatus.connecting
                                    ? 'Connecting...'
                                    : _formatDuration(_callDurationSeconds),
                                style: TextStyle(
                                  color: isVideoCall ? Colors.white70 : AppTheme.colors.textGray,
                                  fontSize: 14,
                                  shadows: isVideoCall ? const [
                                    Shadow(blurRadius: 8, color: Colors.black87),
                                  ] : null,
                                ),
                              )
                            else
                              Text(
                                state.status.displayLabel,
                                style: TextStyle(
                                  color: isVideoCall ? Colors.white70 : AppTheme.colors.textGray,
                                  fontSize: 14,
                                  shadows: isVideoCall ? const [
                                    Shadow(blurRadius: 8, color: Colors.black87),
                                  ] : null,
                                ),
                              ),
                          ],
                        ),
                      ),

                    // ── Remote mute indicator overlay (on video view) ──
                    if (isConnected && isVideoCall && !state.isRemoteCameraOff && state.isRemoteMuted)
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 16,
                        left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.mic_off, color: Colors.redAccent, size: 16),
                              SizedBox(width: 4),
                              Text(
                                'Muted',
                                style: TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // ── Draggable local PiP (video calls, when connected) ──
                    if (isVideoCall && isFullyConnected)
                      Positioned(
                        right: _pipX,
                        top: MediaQuery.of(context).padding.top + _pipY,
                        child: GestureDetector(
                          onPanUpdate: (details) {
                            setState(() {
                              _pipX -= details.delta.dx;
                              _pipY += details.delta.dy;
                              // Clamp within bounds
                              _pipX = _pipX.clamp(0.0, MediaQuery.of(context).size.width - 136);
                              _pipY = _pipY.clamp(0.0, MediaQuery.of(context).size.height - 220);
                            });
                          },
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              AudioLevelMeter(isMuted: state.isMuted),
                              const SizedBox(width: 8),
                              _buildLocalVideo(state),
                            ],
                          ),
                        ),
                      ),

                    // ── Audio Meter only (voice calls) ──
                    if (!isVideoCall)
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 80,
                        right: 24,
                        child: AudioLevelMeter(isMuted: state.isMuted),
                      ),

                    // ── Controls (bottom) ──
                    if (controlsVisible)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: BlocBuilder<ChatBloc, ChatState>(
                          builder: (context, chatState) {
                            return CallControls(
                              isMuted: state.isMuted,
                              isCameraOff: state.isCameraOff,
                              isSpeakerOn: state.isSpeakerOn,
                              hasVideo: isVideoCall,
                              unreadMessagesCount: chatState.unreadCount,
                              onToggleMute: () =>
                                  context.read<CallBloc>().add(const ToggleMute()),
                              onToggleCamera: () =>
                                  context.read<CallBloc>().add(const ToggleCamera()),
                              onToggleSpeaker: () =>
                                  context.read<CallBloc>().add(const ToggleSpeaker()),
                              onSwitchCamera: () =>
                                  context.read<CallBloc>().add(const SwitchCamera()),
                              onEndCall: () =>
                                  context.read<CallBloc>().add(const EndCall()),
                              onToggleChat: _toggleChat,
                            );
                          },
                        ),
                      ),

                    // ── Chat overlay ──
                    if (_isChatOpen)
                      Positioned.fill(
                        child: ChatOverlay(
                          onClose: _toggleChat,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The main full-screen background view.
  Widget _buildMainView(CallState state, bool isVideoCall, bool isRinging, bool isConnected) {
    // Video call while ringing: show local camera full-screen
    if (isVideoCall && isRinging && state.localStream != null && !state.isCameraOff) {
      return SizedBox.expand(
        child: RTCVideoView(
          _localRenderer,
          mirror: true,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        ),
      );
    }

    // Video call + connected + remote camera ON → show remote video
    if (isVideoCall &&
        isConnected &&
        state.remoteStream != null &&
        !state.isRemoteCameraOff) {
      return SizedBox.expand(
        child: RTCVideoView(
          _remoteRenderer,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        ),
      );
    }

    // Fallback: avatar view or camera off placeholder
    return _buildAvatarView(state, isVideoCall);
  }

  Widget _buildAvatarView(CallState state, bool isVideoCall) {
    if (isVideoCall) {
      // Remote camera off placeholder (light gray)
      return Container(
        color: const Color(0xFFE0E6EB),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off,
                size: 80,
                color: Color(0xFF708090),
              ),
              const SizedBox(height: 16),
              Text(
                'Camera is off',
                style: const TextStyle(
                  color: Color(0xFF0A1F2D),
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Voice call Whatsapp-style centered avatar
    return Container(
      color: AppTheme.colors.background,
      child: Center(
        child: Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.colors.colorPrimary.withAlpha(40),
            border: Border.all(color: AppTheme.colors.colorPrimary.withAlpha(80), width: 2),
            boxShadow: [
              BoxShadow(
                color: AppTheme.colors.colorPrimary.withAlpha(20),
                blurRadius: 20,
                spreadRadius: 10,
              ),
            ]
          ),
          child: Center(
            child: Text(
              widget.remoteName.isNotEmpty
                  ? widget.remoteName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                fontSize: 64,
                fontWeight: FontWeight.bold,
                color: AppTheme.colors.colorPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocalVideo(CallState state) {
    return Container(
      width: 120,
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white24,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(100),
            blurRadius: 10,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: state.isCameraOff
          ? Container(
              color: const Color(0xFFE0E6EB),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.videocam_off,
                      color: Color(0xFF708090),
                      size: 28,
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Camera Off',
                      style: TextStyle(
                        color: Color(0xFF708090),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : (state.localStream != null
              ? RTCVideoView(
                  _localRenderer,
                  mirror: true,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              : Container(
                  color: const Color(0xFFE0E6EB),
                  child: const Center(
                    child: Icon(
                      Icons.videocam_off,
                      color: Color(0xFF708090),
                    ),
                  ),
                )),
    );
  }

  void _showEndCallDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.colors.cardDark,
        title: Text('End Call', style: TextStyle(color: AppTheme.colors.textDark)),
        content: Text('Are you sure you want to end this call?', style: TextStyle(color: AppTheme.colors.textGray)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: AppTheme.colors.textDark)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<CallBloc>().add(const EndCall());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.colors.red,
            ),
            child: const Text('End Call', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
