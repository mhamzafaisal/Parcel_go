import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/app/router.dart';
import 'package:parcel_go/data/models/app_user.dart';
import 'package:parcel_go/data/models/rider_application.dart';
import 'package:parcel_go/features/auth/account_deletion_provider.dart';
import 'package:parcel_go/features/auth/auth_providers.dart';
import 'package:parcel_go/features/rider/home/rider_home_screen.dart';
import 'package:parcel_go/features/rider/verification/rider_verification_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Admin extends Fake implements User {
  @override
  String get uid => 'admin';

  @override
  String get email => 'admin@example.test';

  @override
  bool get emailVerified => true;
}

void main() {
  testWidgets(
    'a verified admin opens the review queue without a user profile',
    (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(_Admin())),
          appUserProvider.overrideWith((ref) => Stream.value(null)),
          adminAccessProvider.overrideWith((ref) => Stream.value(true)),
          pendingAccountDeletionProvider.overrideWithBuild(
            (ref, notifier) => null,
          ),
          pendingRiderApplicationsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, _) =>
                MaterialApp.router(routerConfig: ref.watch(routerProvider)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      final router = container.read(routerProvider);
      expect(
        find.text('Rider approvals'),
        findsOneWidget,
        reason:
            'Route ${router.routerDelegate.currentConfiguration.uri}, '
            'admin access ${container.read(adminAccessProvider)}',
      );
      expect(find.text('No riders are waiting for review.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('rider availability appears only after approval', (tester) async {
    final applications = StreamController<RiderApplication?>();
    addTearDown(applications.close);
    const rider = AppUser(
      uid: 'rider',
      name: 'Test Rider',
      phone: '',
      role: UserRole.rider,
    );

    RiderApplication application(RiderReviewStatus status) => RiderApplication(
      uid: rider.uid,
      name: rider.name,
      vehicleType: 'Motorcycle',
      vehicleModel: 'Test model',
      registrationNumber: 'ABC-123',
      status: status,
      submittedAt: null,
    );

    applications.add(application(RiderReviewStatus.pending));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          appUserProvider.overrideWith((ref) => Stream.value(rider)),
          riderApplicationProvider.overrideWith((ref) => applications.stream),
        ],
        child: const MaterialApp(home: RiderHomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Documents under review'), findsOneWidget);
    expect(find.text('You are offline'), findsNothing);

    applications.add(application(RiderReviewStatus.approved));
    await tester.pumpAndSettle();

    expect(find.text('Documents under review'), findsNothing);
    expect(find.text('You are offline'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
