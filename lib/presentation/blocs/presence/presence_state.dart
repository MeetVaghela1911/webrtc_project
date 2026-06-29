import 'package:equatable/equatable.dart';

import '../../../domain/models/user_model.dart';

/// States for the PresenceBloc.
abstract class PresenceState extends Equatable {
  const PresenceState();

  @override
  List<Object?> get props => [];
}

/// Initial state before watching.
class PresenceInitial extends PresenceState {
  const PresenceInitial();
}

/// Loading users.
class PresenceLoading extends PresenceState {
  const PresenceLoading();
}

/// Users loaded successfully.
class PresenceLoaded extends PresenceState {
  final List<UserModel> users;
  final int onlineCount;

  PresenceLoaded({required this.users})
      : onlineCount = users.where((u) => u.online).length;

  @override
  List<Object?> get props => [users, onlineCount];
}

/// Error watching presence.
class PresenceError extends PresenceState {
  final String message;
  const PresenceError(this.message);

  @override
  List<Object?> get props => [message];
}
