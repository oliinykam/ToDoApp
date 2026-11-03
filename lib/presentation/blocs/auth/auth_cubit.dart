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
  final bool isLoading;

  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.isLoading = false,
  });

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
    bool clearError = false,
    bool? isLoading,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthCubit extends Cubit<AuthState> {
  final IAuthRepository? _authRepository;
  StreamSubscription<String?>? _authSubscription;

  AuthCubit({IAuthRepository? authRepository})
      : _authRepository = authRepository,
        super(_computeInitialState(authRepository)) {
    if (_authRepository != null) {
      _listenAuthChanges();
    }
  }

  static String _resolveDisplayName(IAuthRepository? repo, String uid, bool isGuest) {
    if (isGuest) return 'Гість';
    final name = repo?.currentUserDisplayName;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    final email = repo?.currentUserEmail;
    if (email != null && email.contains('@')) {
      final local = email.split('@').first;
      if (local.isNotEmpty) {
        return local[0].toUpperCase() + local.substring(1);
      }
    }
    return uid == 'u-andrii' ? 'Андрій Олійник' : 'Користувач';
  }

  static String? _resolveEmail(IAuthRepository? repo, String uid, bool isGuest) {
    if (isGuest) return null;
    final email = repo?.currentUserEmail;
    if (email != null && email.isNotEmpty) return email;
    return uid == 'u-andrii' ? 'andrii.oliinyk.23@pnu.edu.ua' : null;
  }

  static AuthState _computeInitialState(IAuthRepository? repo) {
    if (repo == null) {
      return AuthState(
        status: AuthStatus.authenticated,
        user: MockData.defaultUser,
      );
    }
    final uid = repo.currentUserId;
    if (uid != null) {
      final isGuest = repo.isGuest;
      return AuthState(
        status: isGuest ? AuthStatus.guest : AuthStatus.authenticated,
        user: UserModel(
          id: uid,
          fullName: _resolveDisplayName(repo, uid, isGuest),
          email: _resolveEmail(repo, uid, isGuest),
          isAnonymous: isGuest,
        ),
      );
    }
    return const AuthState(
      status: AuthStatus.unauthenticated,
      user: null,
    );
  }

  void _listenAuthChanges() {
    final repo = _authRepository;
    if (repo == null) return;
    _authSubscription = repo.authStateChanges.listen((userId) {
      if (userId == null) {
        if (state.status != AuthStatus.unauthenticated || state.user != null) {
          emit(const AuthState(
            status: AuthStatus.unauthenticated,
            user: null,
          ));
        }
      } else {
        final isGuest = repo.isGuest;
        final resolvedName = _resolveDisplayName(repo, userId, isGuest);
        final resolvedEmail = _resolveEmail(repo, userId, isGuest);

        if (state.user?.id != userId ||
            state.user?.email != resolvedEmail ||
            state.user?.fullName != resolvedName) {
          emit(AuthState(
            status: isGuest ? AuthStatus.guest : AuthStatus.authenticated,
            user: UserModel(
              id: userId,
              fullName: resolvedName,
              email: resolvedEmail,
              isAnonymous: isGuest,
            ),
          ));
        }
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
        final local = email.split('@').first;
        final name = repo.currentUserDisplayName ??
            (local.isNotEmpty ? local[0].toUpperCase() + local.substring(1) : 'Користувач');
        emit(state.copyWith(
          status: AuthStatus.authenticated,
          user: UserModel(
            id: repo.currentUserId ?? state.user?.id ?? 'u-1',
            fullName: name,
            email: email,
            isAnonymous: false,
          ),
        ));
      } catch (e) {
        // If user account is not registered yet in this fresh Firebase project, auto-register
        try {
          await repo.signUp(
            email: email,
            password: password,
            fullName: email.split('@').first,
          );
          final local = email.split('@').first;
          final name = (local.isNotEmpty ? local[0].toUpperCase() + local.substring(1) : 'Користувач');
          emit(state.copyWith(
            status: AuthStatus.authenticated,
            user: UserModel(
              id: repo.currentUserId ?? state.user?.id ?? 'u-1',
              fullName: name,
              email: email,
              isAnonymous: false,
            ),
          ));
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

  Future<void> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    if (email.isEmpty || !email.contains('@')) {
      emit(state.copyWith(errorMessage: 'Введіть коректну адресу електронної пошти'));
      return;
    }
    if (password.length < 6) {
      emit(state.copyWith(errorMessage: 'Пароль має містити щонайменше 6 символів'));
      return;
    }

    emit(state.copyWith(isLoading: true, clearError: true));
    final repo = _authRepository;
    if (repo != null) {
      try {
        await repo.signUp(
          email: email,
          password: password,
          fullName: fullName,
        );
        final local = email.split('@').first;
        final name = (fullName != null && fullName.isNotEmpty)
            ? fullName
            : (local.isNotEmpty ? local[0].toUpperCase() + local.substring(1) : 'Користувач');
        emit(state.copyWith(
          isLoading: false,
          status: AuthStatus.authenticated,
          user: UserModel(
            id: repo.currentUserId ?? state.user?.id ?? 'u-1',
            fullName: name,
            email: email,
            isAnonymous: false,
          ),
        ));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      }
    } else {
      emit(AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(
          id: 'u-${DateTime.now().millisecondsSinceEpoch}',
          fullName: fullName ?? email.split('@').first,
          email: email,
          isAnonymous: false,
        ),
        isLoading: false,
      ));
    }
  }

  Future<void> signInWithGoogle() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    final repo = _authRepository;
    if (repo != null) {
      try {
        await repo.signInWithGoogle();
        emit(state.copyWith(isLoading: false));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      }
    } else {
      // Mock Google sign in
      emit(const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(
          id: 'u-google-1',
          fullName: 'Google Користувач',
          email: 'user@gmail.com',
          isAnonymous: false,
        ),
        isLoading: false,
      ));
    }
  }

  void clearError() {
    emit(state.copyWith(clearError: true));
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
