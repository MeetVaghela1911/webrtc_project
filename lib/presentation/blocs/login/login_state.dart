import 'package:equatable/equatable.dart';

enum LoginStatus { initial, checking, success, error }

class LoginState extends Equatable {
  final LoginStatus status;
  final String? userId;
  final String? username;
  final String? errorMessage;

  const LoginState({
    this.status = LoginStatus.initial,
    this.userId,
    this.username,
    this.errorMessage,
  });

  LoginState copyWith({
    LoginStatus? status,
    String? userId,
    String? username,
    String? errorMessage,
  }) {
    return LoginState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, userId, username, errorMessage];
}
