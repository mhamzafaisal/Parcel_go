import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/errors.dart' as errors;

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;

  /// Naya account banao aur verification email bhejo.
  Future<void> signUp(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user?.sendEmailVerification();
  }

  Future<void> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resendVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'unauthenticated');
    await user.sendEmailVerification();
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// User ko reload karta hai aur Firestore rules ke liye ID token taza karta hai.
  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = _auth.currentUser;
    if (refreshed == null ||
        refreshed.uid != user.uid ||
        !refreshed.emailVerified) {
      return false;
    }
    await refreshed.getIdToken(true);
    return true;
  }

  Future<void> signOut() => _auth.signOut();

  static String friendlyError(Object e) => errors.friendlyError(e);
}
