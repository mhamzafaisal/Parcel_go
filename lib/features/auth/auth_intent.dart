import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Welcome screen par user ne kya chuna.
enum AuthIntent { login, register }

class AuthIntentNotifier extends Notifier<AuthIntent> {
  @override
  AuthIntent build() => AuthIntent.login;

  void set(AuthIntent intent) => state = intent;
}

final authIntentProvider = NotifierProvider<AuthIntentNotifier, AuthIntent>(
  AuthIntentNotifier.new,
);
