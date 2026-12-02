import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/auth_service.dart';
import 'auth_providers.dart';

/// Router is se tay karta hai ke verification screen dikhani hai ya nahi.
class EmailVerifiedNotifier extends Notifier<bool> {
  @override
  bool build() {
    final user = ref.watch(authStateProvider).value;
    return user?.emailVerified ?? false;
  }

  Future<bool> refresh() async {
    final authService = ref.read(authServiceProvider);
    final uid = authService.currentUser?.uid;
    final verified = await authService.reloadAndCheckVerified();
    if (ref.mounted && authService.currentUser?.uid == uid) {
      state = verified;
    }
    return verified;
  }
}

final emailVerifiedProvider = NotifierProvider<EmailVerifiedNotifier, bool>(
  EmailVerifiedNotifier.new,
);
