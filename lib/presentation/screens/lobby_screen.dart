import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme.dart';
import '../../data/signalling/firestore_signalling_service.dart';
import '../../data/services/presence_service.dart';
import '../../data/webrtc/webrtc_service.dart';
import '../../domain/models/call_status.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/call_repository.dart';
import '../blocs/call/call_bloc.dart';
import '../blocs/call/call_state.dart';
import '../blocs/presence/presence_bloc.dart';
import '../blocs/presence/presence_event.dart';
import '../blocs/presence/presence_state.dart';
import '../widgets/user_tile.dart';
import '../../core/permissions.dart';
import 'incoming_call_screen.dart';
import 'pre_call_screen.dart';

/// Lobby screen showing online users with live presence indicators.
class LobbyScreen extends StatefulWidget {
  final String userId;
  final String username;

  const LobbyScreen({
    super.key,
    required this.userId,
    required this.username,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> with WidgetsBindingObserver {
  late final FirestoreSignallingService _signallingService;
  late final WebRTCService _webRTCService;
  late final CallRepository _callRepository;
  late final PresenceService _presenceService;
  late final PresenceBloc _presenceBloc;
  late final CallBloc _callBloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Initialize services
    _signallingService = FirestoreSignallingService();
    _webRTCService = WebRTCService();
    _presenceService = PresenceService();
    _callRepository = CallRepository(
      signallingService: _signallingService,
      webRTCService: _webRTCService,
    );

    // Set user identity
    _callRepository.setUser(widget.userId, widget.username);

    // Initialize BLoCs
    _presenceBloc = PresenceBloc(signallingService: _signallingService);
    _callBloc = CallBloc(callRepository: _callRepository);

    // Register user and start presence
    _registerAndStartPresence();
  }

  Future<void> _registerAndStartPresence() async {
    await _signallingService.registerUser(widget.userId, widget.username);
    _presenceService.initializePresence(widget.userId);
    _presenceBloc.add(StartWatchingPresence(widget.userId));
    _callRepository.startListeningForCalls();

    // Request notification permissions
    await PermissionHelper.requestNotificationPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _presenceService.setOffline(widget.userId);
        break;
      case AppLifecycleState.resumed:
        _signallingService.registerUser(widget.userId, widget.username);
        _presenceService.initializePresence(widget.userId);
        break;
      default:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _signallingService.setUserOffline(widget.userId);
    _presenceBloc.close();
    _callBloc.close();
    _callRepository.dispose();
    super.dispose();
  }

  Future<void> _onUserTap(UserModel user, bool isVideoCall) async {
    if (!user.online) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${user.username} is offline'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    if (user.inCall) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${user.username} is busy in another call'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      ),
    );

    // Request permissions
    final granted = await PermissionHelper.requestCallPermissions(
      videoEnabled: isVideoCall,
    );

    if (!mounted) return;

    if (!granted) {
      Navigator.of(context).pop(); // Close loading
      final permanentlyDenied = await PermissionHelper.isAnyPermanentlyDenied(
        videoEnabled: isVideoCall,
      );

      if (!mounted) return;

      if (permanentlyDenied) {
        await PermissionHelper.showPermissionDeniedDialog(
          context,
          deniedPermissions: ['Microphone', if (isVideoCall) 'Camera'],
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera/Microphone permissions are required'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    // Navigate to PreCallScreen
    Navigator.of(context).pop(); // Close loading
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: _callBloc),
          ],
          child: PreCallScreen(
            callRepository: _callRepository,
            callee: user,
            isVideoCall: isVideoCall,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _presenceBloc),
        BlocProvider.value(value: _callBloc),
      ],
      child: BlocListener<CallBloc, CallState>(
        listener: (context, state) {
          if (state.status == CallStatus.ringingIncoming &&
              state.callModel != null) {
            // Show incoming call screen
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: _callBloc),
                  ],
                  child: IncomingCallScreen(
                    callModel: state.callModel!,
                    callRepository: _callRepository,
                  ),
                ),
              ),
            );
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Video SDK'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Chip(
                  avatar: Icon(Icons.person, size: 16, color: AppTheme.colors.textDark),
                  label: Text(
                    widget.username,
                    style: TextStyle(fontSize: 12, color: AppTheme.colors.textDark),
                  ),
                  backgroundColor: AppTheme.colors.cardDark,
                  side: BorderSide.none,
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // User list
              Expanded(
                child: BlocBuilder<PresenceBloc, PresenceState>(
                  builder: (context, state) {
                    if (state is PresenceInitial || state is PresenceLoading) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (state is PresenceError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 48,
                              color: AppTheme.errorColor,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              state.message,
                              style: TextStyle(color: AppTheme.colors.textGray),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    if (state is PresenceLoaded) {
                      if (state.users.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.people_outline,
                                size: 64,
                                color: AppTheme.colors.textGray.withAlpha(50),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No other users yet',
                                style: TextStyle(
                                  color: AppTheme.colors.textGray,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Open the app on another device\nto start a call',
                                style: TextStyle(
                                  color: AppTheme.colors.textGray.withAlpha(150),
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }

                      // Sort: online first, then alphabetical
                      final sortedUsers = List<UserModel>.from(state.users)
                        ..sort((a, b) {
                          if (a.online != b.online) {
                            return a.online ? -1 : 1;
                          }
                          return a.username.compareTo(b.username);
                        });

                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: sortedUsers.length,
                        itemBuilder: (context, index) {
                          final user = sortedUsers[index];
                          return UserTile(
                            user: user,
                            onAudioTap: () => _onUserTap(user, false),
                            onVideoTap: () => _onUserTap(user, true),
                          );
                        },
                      );
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
