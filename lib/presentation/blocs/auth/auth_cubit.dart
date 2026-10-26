import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/mock/mock_data.dart';
import '../../../domain/models/user_model.dart';

enum AuthStatus { authenticated, guest, unauthenticated }

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;

  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage,
    );
  }
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit()
      : super(AuthState(
          status: AuthStatus.authenticated,
          user: MockData.defaultUser,
        ));

  void continueAsGuest() {
    emit(AuthState(
      status: AuthStatus.guest,
      user: const UserModel(
        id: 'guest-1',
        fullName: 'Гість',
        email: null,
        isAnonymous: true,
      ),
    ));
  }

  void loginWithEmail(String email, String password) {
    if (email.isEmpty || !email.contains('@')) {
      emit(state.copyWith(errorMessage: 'Введіть коректну адресу електронної пошти'));
      return;
    }
    emit(AuthState(
      status: AuthStatus.authenticated,
      user: UserModel(
        id: 'u-custom',
        fullName: email.split('@').first,
        email: email,
        isAnonymous: false,
      ),
    ));
  }

  void signOut() {
    emit(const AuthState(
      status: AuthStatus.unauthenticated,
      user: null,
    ));
  }
}
