import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/mock/mock_data.dart';
import '../../../domain/models/user_model.dart';
import '../../../domain/repositories/i_auth_repository.dart';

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
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthCubit extends Cubit<AuthState> {
  final IAuthRepository? _authRepository;
  StreamSubscription<String?>? _authSubscription;

  AuthCubit({IAuthRepository? authRepository})
      : _authRepository = authRepository,
        super(AuthState(
          status: AuthStatus.authenticated,
          user: MockData.defaultUser,
        )) {
    if (_authRepository != null) {
      _listenAuthChanges();
    }
  }

  void _listenAuthChanges() {
    final repo = _authRepository;
    if (repo == null) return;
    _authSubscription = repo.authStateChanges.listen((userId) {
      if (userId == null) {
        emit(const AuthState(
          status: AuthStatus.unauthenticated,
          user: null,
        ));
      } else {
        final isGuest = repo.isGuest;
        emit(AuthState(
          status: isGuest ? AuthStatus.guest : AuthStatus.authenticated,
          user: UserModel(
            id: userId,
            fullName: isGuest ? 'Гість' : (userId == 'u-andrii' ? 'Андрій Олійник' : 'Користувач'),
            email: isGuest ? null : '$userId@todo.app',
            isAnonymous: isGuest,
          ),
        ));
      }
    });
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }

  Future<void> continueAsGuest() async {
    final repo = _authRepository;
    if (repo != null) {
      try {
        await repo.signInAnonymously();
      } catch (_) {
        // Fallback to local guest mode
        emit(const AuthState(
          status: AuthStatus.guest,
          user: UserModel(
            id: 'guest-1',
            fullName: 'Гість',
            email: null,
            isAnonymous: true,
          ),
        ));
      }
    } else {
      emit(const AuthState(
        status: AuthStatus.guest,
        user: UserModel(
          id: 'guest-1',
          fullName: 'Гість',
          email: null,
          isAnonymous: true,
        ),
      ));
    }
  }

  Future<void> loginWithEmail(String email, String password) async {
    if (email.isEmpty || !email.contains('@')) {
      emit(state.copyWith(errorMessage: 'Введіть коректну адресу електронної пошти'));
      return;
    }
    final repo = _authRepository;
    if (repo != null) {
      try {
        await repo.signIn(email: email, password: password);
      } catch (e) {
        // If user account is not registered yet in this fresh Firebase project, auto-register
        try {
          await repo.signUp(
            email: email,
            password: password,
            fullName: email.split('@').first,
          );
          return;
        } catch (_) {}
        emit(state.copyWith(errorMessage: e.toString()));
      }
    } else {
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
  }

  Future<void> signOut() async {
    final repo = _authRepository;
    if (repo != null) {
      try {
        await repo.signOut();
      } catch (_) {}
    }
    emit(const AuthState(
      status: AuthStatus.unauthenticated,
      user: null,
    ));
  }
}
