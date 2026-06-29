import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme.dart';
import '../../domain/models/call_model.dart';
import '../../domain/models/call_status.dart';
import '../../domain/repositories/call_repository.dart';
import '../blocs/call/call_bloc.dart';
import '../blocs/call/call_event.dart';
import '../blocs/call/call_state.dart';
import 'pre_call_screen.dart';

/// Incoming call screen with accept/decline actions.
class IncomingCallScreen extends StatefulWidget {
  final CallModel callModel;
  final CallRepository callRepository;

  const IncomingCallScreen({
    super.key,
    required this.callModel,
    required this.callRepository,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  static const _ringtoneChannel =
      MethodChannel('com.meet.webrtc_project/ringtone');

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Start ringtone
    _startRingtone();

    // Listen for call cancellation by the caller
    widget.callRepository.callStatusStream.listen((status) {
      if (!mounted || _hasNavigated) return;
      if (status == CallStatus.ended ||
          status == CallStatus.failed ||
          status == CallStatus.declined) {
        _hasNavigated = true;
        _stopRingtone();
        Navigator.of(context).pop();
      }
    });
  }

  Future<void> _startRingtone() async {
    try {
      await _ringtoneChannel.invokeMethod('startRingtone');
    } catch (e) {
      debugPrint('Failed to start ringtone: $e');
    }
  }

  Future<void> _stopRingtone() async {
    try {
      await _ringtoneChannel.invokeMethod('stopRingtone');
    } catch (e) {
      debugPrint('Failed to stop ringtone: $e');
    }
  }

  @override
  void dispose() {
    _stopRingtone();
    _pulseController.dispose();
    super.dispose();
  }

  void _acceptCall() {
    if (_hasNavigated) return;
    _hasNavigated = true;
    _stopRingtone();

    final callBloc = context.read<CallBloc>();
    callBloc.add(SetCallJoining(widget.callModel.callId));

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: callBloc),
          ],
          child: PreCallScreen(
            callRepository: widget.callRepository,
            incomingCall: widget.callModel,
            isVideoCall: widget.callModel.type == 'video',
          ),
        ),
      ),
    );
  }

  void _declineCall() {
    if (_hasNavigated) return;
    _hasNavigated = true;
    _stopRingtone();

    context.read<CallBloc>().add(DeclineCall(widget.callModel.callId));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CallBloc, CallState>(
      listener: (context, state) {
        if (_hasNavigated) return;
        if (state.status == CallStatus.ended ||
            state.status == CallStatus.failed ||
            state.status == CallStatus.declined ||
            state.status == CallStatus.idle) {
          _hasNavigated = true;
          _stopRingtone();
          Navigator.of(context).pop();
        }
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final shouldDecline = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Decline Call'),
              content: const Text('Do you want to decline this call?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('No'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.callDeclineColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Decline'),
                ),
              ],
            ),
          );

          if (shouldDecline == true && context.mounted) {
            _declineCall();
          }
        },
        child: Scaffold(
          backgroundColor: AppTheme.backgroundDark,
          body: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),

                // Caller info
                Text(
                  'Incoming Call',
                  style: TextStyle(
                    color: AppTheme.colors.textGray,
                    fontSize: 16,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 24),

                // Animated avatar
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.primaryColor,
                          AppTheme.primaryColor.withValues(alpha: 0.6),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryColor.withValues(alpha: 0.4),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        widget.callModel.callerName.isNotEmpty
                            ? widget.callModel.callerName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  widget.callModel.callerName,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.colors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      widget.callModel.type == 'video' ? Icons.videocam : Icons.phone,
                      color: AppTheme.colors.textGray,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.callModel.type == 'video' ? 'Video Call' : 'Voice Call',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppTheme.colors.textGray,
                      ),
                    ),
                  ],
                ),

                const Spacer(flex: 3),

                // Accept / Decline buttons
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Decline
                      Column(
                        children: [
                          Material(
                            color: AppTheme.callDeclineColor,
                            shape: const CircleBorder(),
                            elevation: 4,
                            child: InkWell(
                              onTap: _declineCall,
                              customBorder: const CircleBorder(),
                              child: const Padding(
                                padding: EdgeInsets.all(20),
                                child: Icon(
                                  Icons.call_end,
                                  size: 32,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Decline',
                            style: TextStyle(color: AppTheme.colors.textGray),
                          ),
                        ],
                      ),

                      // Accept
                      Column(
                        children: [
                          Material(
                            color: AppTheme.callAcceptColor,
                            shape: const CircleBorder(),
                            elevation: 4,
                            child: InkWell(
                              onTap: _acceptCall,
                              customBorder: const CircleBorder(),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Icon(
                                  widget.callModel.type == 'video' ? Icons.videocam : Icons.call,
                                  size: 32,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Accept',
                            style: TextStyle(color: AppTheme.colors.textGray),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
