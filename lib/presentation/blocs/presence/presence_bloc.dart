import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/signalling/firestore_signalling_service.dart';
import 'presence_event.dart';
import 'presence_state.dart';

/// BLoC managing live user presence (online/offline list).
class PresenceBloc extends Bloc<PresenceEvent, PresenceState> {
  final FirestoreSignallingService _signallingService;
  StreamSubscription? _usersSubscription;

  PresenceBloc({
    required FirestoreSignallingService signallingService,
  })  : _signallingService = signallingService,
        super(const PresenceInitial()) {
    on<StartWatchingPresence>(_onStartWatching);
    on<UsersUpdated>(_onUsersUpdated);
    on<StopWatchingPresence>(_onStopWatching);
  }

  void _onStartWatching(
    StartWatchingPresence event,
    Emitter<PresenceState> emit,
  ) {
    emit(const PresenceLoading());

    _usersSubscription?.cancel();
    _usersSubscription = _signallingService
        .watchUsers(event.myUserId)
        .listen(
          (users) => add(UsersUpdated(users)),
          onError: (error) =>
              emit(PresenceError('Failed to load users: $error')),
        );
  }

  void _onUsersUpdated(
    UsersUpdated event,
    Emitter<PresenceState> emit,
  ) {
    emit(PresenceLoaded(users: event.users));
  }

  void _onStopWatching(
    StopWatchingPresence event,
    Emitter<PresenceState> emit,
  ) {
    _usersSubscription?.cancel();
    emit(const PresenceInitial());
  }

  @override
  Future<void> close() {
    _usersSubscription?.cancel();
    return super.close();
  }
}
