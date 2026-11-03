import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/repositories/i_auth_repository.dart';

/// Concrete implementation of [IAuthRepository] integrating Firebase Authentication,
/// Google OAuth, Firestore user profiles, and Keychain/Keystore token storage.
class AuthRepository implements IAuthRepository {
  final FirebaseAuth? _auth;
  final GoogleSignIn? _googleSignIn;
  final FlutterSecureStorage _secureStorage;
  final FirebaseFirestore? _firestore;

  static const String _keyToken = 'auth_jwt_token';
  static const String _keyUserId = 'auth_user_id';

  AuthRepository({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
    FlutterSecureStorage? secureStorage,
    FirebaseFirestore? firestore,
  })  : _auth = auth,
        _googleSignIn = googleSignIn,
        _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _firestore = firestore;

  FirebaseAuth? get _safeAuth {
    if (_auth != null) return _auth;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _safeFirestore {
    if (_firestore != null) return _firestore;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  GoogleSignIn get _safeGoogleSignIn => _googleSignIn ?? GoogleSignIn();

  @override
  String? get currentUserId => _safeAuth?.currentUser?.uid;

  @override
  bool get isAuthenticated => _safeAuth?.currentUser != null;

  @override
  bool get isGuest => _safeAuth?.currentUser?.isAnonymous ?? false;

  @override
  String? get currentUserEmail => _safeAuth?.currentUser?.email;

  @override
  String? get currentUserDisplayName => _safeAuth?.currentUser?.displayName;

  @override
  Stream<String?> get authStateChanges {
    final auth = _safeAuth;
    if (auth == null) {
      return Stream.value(null);
    }
    return auth.authStateChanges().map((user) => user?.uid);
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final auth = _safeAuth;
    if (auth == null) {
      throw StateError('Firebase Auth is not initialized');
    }

    final credential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      if (fullName != null && fullName.isNotEmpty) {
        await user.updateDisplayName(fullName);
      }

      await _createOrUpdateFirestoreProfile(
        userId: user.uid,
        email: email,
        fullName: fullName ?? email.split('@').first,
      );

      final token = await user.getIdToken();
      if (token != null) {
        await _secureStorage.write(key: _keyToken, value: token);
        await _secureStorage.write(key: _keyUserId, value: user.uid);
      }
    }
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final auth = _safeAuth;
    if (auth == null) {
      throw StateError('Firebase Auth is not initialized');
    }

    final credential = await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user != null) {
      await _createOrUpdateFirestoreProfile(
        userId: user.uid,
        email: email,
        fullName: user.displayName ?? email.split('@').first,
        avatarUrl: user.photoURL,
      );

      final token = await user.getIdToken();
      if (token != null) {
        await _secureStorage.write(key: _keyToken, value: token);
        await _secureStorage.write(key: _keyUserId, value: user.uid);
      }
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    final auth = _safeAuth;
    if (auth == null) {
      throw StateError('Firebase Auth is not initialized');
    }

    final googleUser = await _safeGoogleSignIn.signIn();
    if (googleUser == null) {
      // User cancelled Google Sign-in flow
      return;
    }

    final googleAuth = await googleUser.authentication;
    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await auth.signInWithCredential(credential);
    final user = userCredential.user;

    if (user != null) {
      await _createOrUpdateFirestoreProfile(
        userId: user.uid,
        email: user.email ?? googleUser.email,
        fullName: user.displayName ?? googleUser.displayName ?? 'Користувач',
        avatarUrl: user.photoURL ?? googleUser.photoUrl,
      );

      final token = await user.getIdToken();
      if (token != null) {
        await _secureStorage.write(key: _keyToken, value: token);
        await _secureStorage.write(key: _keyUserId, value: user.uid);
      }
    }
  }

  @override
  Future<void> signInAnonymously() async {
    final auth = _safeAuth;
    if (auth == null) {
      throw StateError('Firebase Auth is not initialized');
    }

    final credential = await auth.signInAnonymously();
    final user = credential.user;

    if (user != null) {
      // NOTE: Do NOT create a document in Firestore for temporary anonymous sessions
      // to avoid polluting the 'users' collection with temporary guest entries.
      // Firestore profiles are created only when a user explicitly registers/signs up.
      final token = await user.getIdToken();
      if (token != null) {
        await _secureStorage.write(key: _keyToken, value: token);
        await _secureStorage.write(key: _keyUserId, value: user.uid);
      }
    }
  }

  @override
  Future<void> linkAnonymousWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _safeAuth;
    final currentUser = auth?.currentUser;

    if (currentUser == null) {
      throw StateError('No active user to link');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );

    final linkedResult = await currentUser.linkWithCredential(credential);
    final user = linkedResult.user;

    if (user != null) {
      await _createOrUpdateFirestoreProfile(
        userId: user.uid,
        email: email,
        fullName: user.displayName ?? email.split('@').first,
        isAnonymous: false,
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final auth = _safeAuth;
    if (auth == null) {
      throw StateError('Firebase Auth is not initialized');
    }
    await auth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> signOut() async {
    await _secureStorage.delete(key: _keyToken);
    await _secureStorage.delete(key: _keyUserId);

    try {
      await _safeGoogleSignIn.signOut();
    } catch (_) {}

    final auth = _safeAuth;
    if (auth != null) {
      await auth.signOut();
    }
  }

  Future<void> _createOrUpdateFirestoreProfile({
    required String userId,
    required String email,
    required String fullName,
    String? avatarUrl,
    bool isAnonymous = false,
  }) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;

    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await firestore.collection('users').doc(userId).set({
        'user_id': userId,
        'email': email,
        'full_name': fullName,
        'avatar_url': avatarUrl,
        'is_anonymous': isAnonymous,
        'updated_at': now,
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
