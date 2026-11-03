/// Abstract contract for the authentication data layer.
abstract class IAuthRepository {
  /// Returns the current Firebase user ID, or null if not signed in.
  String? get currentUserId;

  /// Whether a user is currently authenticated (including anonymous).
  bool get isAuthenticated;

  /// Whether the current session is an anonymous guest session.
  bool get isGuest;

  /// Current user email from Firebase Auth (if available).
  String? get currentUserEmail;

  /// Current user display name from Firebase Auth (if available).
  String? get currentUserDisplayName;

  /// Stream of auth state changes (emits userId or null on sign-out).
  Stream<String?> get authStateChanges;

  /// Sign up with email and password.
  /// Throws [AuthException] on failure.
  Future<void> signUp({required String email, required String password, String? fullName});

  /// Sign in with email and password.
  Future<void> signIn({required String email, required String password});

  /// Sign in with Google OAuth.
  Future<void> signInWithGoogle();

  /// Sign in anonymously (guest mode).
  Future<void> signInAnonymously();

  /// Upgrade an anonymous account to a permanent one with email/password.
  Future<void> linkAnonymousWithEmail({
    required String email,
    required String password,
  });

  /// Send a password-reset email.
  Future<void> sendPasswordResetEmail(String email);

  /// Sign out and clear all local credentials.
  Future<void> signOut();
}
