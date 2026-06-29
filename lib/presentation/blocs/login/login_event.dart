import 'package:equatable/equatable.dart';

abstract class LoginEvent extends Equatable {
  const LoginEvent();

  @override
  List<Object?> get props => [];
}

class CheckSavedUser extends LoginEvent {
  const CheckSavedUser();
}

class SubmitLogin extends LoginEvent {
  final String username;

  const SubmitLogin(this.username);

  @override
  List<Object?> get props => [username];
}
