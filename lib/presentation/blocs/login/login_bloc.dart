import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'login_event.dart';
import 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc() : super(const LoginState()) {
    on<CheckSavedUser>(_onCheckSavedUser);
    on<SubmitLogin>(_onSubmitLogin);
  }

  Future<void> _onCheckSavedUser(
    CheckSavedUser event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.checking));
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUsername = prefs.getString('username');
      final savedUserId = prefs.getString('userId');
      
      if (savedUsername != null && savedUserId != null && savedUsername.isNotEmpty) {
        emit(state.copyWith(
          status: LoginStatus.success,
          userId: savedUserId,
          username: savedUsername,
        ));
      } else {
        emit(state.copyWith(status: LoginStatus.initial));
      }
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.initial));
    }
  }

  Future<void> _onSubmitLogin(
    SubmitLogin event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.checking));
    
    try {
      final userId = const Uuid().v4();
      final username = event.username.trim();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('userId', userId);
      await prefs.setString('username', username);

      emit(state.copyWith(
        status: LoginStatus.success,
        userId: userId,
        username: username,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: LoginStatus.error,
        errorMessage: 'Failed to save login info',
      ));
    }
  }
}
