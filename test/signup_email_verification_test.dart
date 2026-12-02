import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/data/services/auth_service.dart';
import 'package:parcel_go/features/auth/auth_providers.dart';
import 'package:parcel_go/features/auth/email_verified_provider.dart';
import 'package:parcel_go/features/auth/signup_screen.dart';
import 'package:parcel_go/features/auth/verify_email_screen.dart';

class _FirebaseAuth extends Fake implements FirebaseAuth {
  final user = _User();

  @override
  User? currentUser;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    expect(email, user.email);
    expect(password, 'Parcel123');
    currentUser = user;
    return _Credential(user);
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);

  @override
  final User user;
}

class _User extends Fake implements User {
  @override
  final uid = 'signup-user';

  @override
  final String email = 'parcel@example.com';

  @override
  bool emailVerified = false;

  bool linkOpened = false;
  int emailsSent = 0;
  bool refreshedToken = false;

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    emailsSent++;
  }

  @override
  Future<void> reload() async {
    emailVerified = linkOpened;
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    refreshedToken = forceRefresh;
    return 'test-token';
  }
}

void main() {
  testWidgets(
    'signup sends a link and verification can resend and refresh the account',
    (tester) async {
      final auth = _FirebaseAuth();
      final container = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(AuthService(auth: auth)),
          authStateProvider.overrideWith(
            (ref) => Stream.value(auth.currentUser),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SignUpScreen()),
        ),
      );

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), ' parcel@example.com ');
      await tester.enterText(fields.at(1), 'Parcel123');
      await tester.enterText(fields.at(2), 'Parcel123');
      final createAccount = find.text('Create account');
      await tester.ensureVisible(createAccount);
      await tester.tap(createAccount);
      await tester.pumpAndSettle();

      expect(auth.user.emailsSent, 1);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            key: ValueKey('verify-email'),
            home: VerifyEmailScreen(),
          ),
        ),
      );
      expect(find.text(auth.user.email), findsOneWidget);

      await tester.tap(find.text('I have verified'));
      await tester.pumpAndSettle();
      expect(
        find.text('Open the verification link in your email, then try again.'),
        findsOneWidget,
      );
      expect(container.read(emailVerifiedProvider), isFalse);
      expect(auth.user.refreshedToken, isFalse);

      await tester.tap(find.text('Resend email'));
      await tester.pumpAndSettle();
      expect(auth.user.emailsSent, 2);
      final resendButton = find.widgetWithText(
        TextButton,
        'Resend email in 60 s',
      );
      expect(tester.widget<TextButton>(resendButton).onPressed, isNull);

      auth.user.linkOpened = true;
      await tester.tap(find.text('I have verified'));
      await tester.pumpAndSettle();

      expect(auth.user.refreshedToken, isTrue);
      expect(container.read(emailVerifiedProvider), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
