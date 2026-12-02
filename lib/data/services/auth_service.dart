import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/errors.dart' as errors;

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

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
    await _auth.currentUser?.sendEmailVerification();
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// User ko reload karta hai aur Firestore rules ke liye ID token taza karta hai.
  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    await _auth.currentUser?.getIdToken(true);
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Galat email se sign up kiya ho to account discard karke dobara shuru karo.
  Future<void> discardUnverifiedAccount() async {
    try {
      final user = _auth.currentUser;
      if (user != null && user.email != null && !user.emailVerified) {
        await user.reload();
        final reloadedUser = _auth.currentUser;
        if (reloadedUser != null &&
            reloadedUser.uid == user.uid &&
            !reloadedUser.emailVerified) {
          await reloadedUser.delete();
        }
      }
    } catch (_) {
      // Delete na ho sake to sign out karo.
    }
    await _auth.signOut();
  }

  Future<void> signOut() => _auth.signOut();

  static String friendlyError(Object e) => errors.friendlyError(e);
}
