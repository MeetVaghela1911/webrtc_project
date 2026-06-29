import 'package:equatable/equatable.dart';

import '../../../domain/models/user_model.dart';

/// Events for the PresenceBloc.
abstract class PresenceEvent extends Equatable {
  const PresenceEvent();

  @override
  List<Object?> get props => [];
}

/// Start watching user presence.
class StartWatchingPresence extends PresenceEvent {
  final String myUserId;
  const StartWatchingPresence(this.myUserId);

  @override
  List<Object?> get props => [myUserId];
}

/// User list updated from Firestore.
class UsersUpdated extends PresenceEvent {
  final List<UserModel> users;
  const UsersUpdated(this.users);

  @override
  List<Object?> get props => [users];
}

/// Stop watching presence.
class StopWatchingPresence extends PresenceEvent {
  const StopWatchingPresence();
}
