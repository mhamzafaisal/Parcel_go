import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/app/theme.dart';
import 'package:parcel_go/core/widgets/connectivity_banner.dart';
import 'package:parcel_go/core/widgets/error_view.dart';
import 'package:parcel_go/core/widgets/primary_button.dart';
import 'package:parcel_go/core/widgets/status_chip.dart';
import 'package:parcel_go/data/models/fare_offer.dart';
import 'package:parcel_go/data/models/rating.dart';
import 'package:parcel_go/data/models/shipment.dart';
import 'package:parcel_go/data/services/connectivity_service.dart';
import 'package:parcel_go/features/customer/tracking/fare_offers_section.dart';
import 'package:parcel_go/features/rider/verification/rider_verification_providers.dart';

Widget wrap(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('ErrorView shows a friendly message and retries', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      wrap(ErrorView(error: TimeoutException('x'), onRetry: () => retried++)),
    );

    expect(find.textContaining('taking too long'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('PrimaryButton shows a spinner and ignores taps while loading', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        PrimaryButton(label: 'Pay', isLoading: true, onPressed: () => taps++),
      ),
    );

    expect(find.text('Pay'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(ElevatedButton));
    expect(taps, 0);
  });

  testWidgets('StatusChip shows the label of every status', (tester) async {
    for (final s in ShipmentStatus.values) {
      await tester.pumpWidget(wrap(StatusChip(status: s)));
      expect(find.text(s.label), findsOneWidget);
    }
  });

  testWidgets(
    'Customer sees arriving and updated fares with ratings and pickup distances',
    (tester) async {
      const shipmentId = 'PGABCDEFG';
      const rated = 'rated-rider';
      const unrated = 'unrated-rider';
      final offers = StreamController<List<FareOffer>>();
      addTearDown(offers.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerFareOffersProvider(shipmentId)
                .overrideWith((ref) => offers.stream),
            riderPublicProfileProvider(rated)
                .overrideWith((ref) => Stream.value(null)),
            riderPublicProfileProvider(unrated)
                .overrideWith((ref) => Stream.value(null)),
            publicRiderStatsProvider(rated).overrideWith(
              (ref) => Stream.value(const RiderStats(sum: 9, count: 2)),
            ),
            publicRiderStatsProvider(unrated)
                .overrideWith((ref) => Stream.value(RiderStats.empty)),
          ],
          child: wrap(const FareOffersSection(shipmentId: shipmentId)),
        ),
      );

      offers.add([]);
      await tester.pumpAndSettle();
      expect(find.textContaining('Waiting for nearby riders'), findsOneWidget);

      const firstOffer = FareOffer(
        riderId: unrated,
        amount: 290,
        pickupDistanceKm: 2.5,
      );
      offers.add(const [
        firstOffer,
        FareOffer(riderId: rated, amount: 350, pickupDistanceKm: 1.2),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Rs 290'), findsOneWidget);
      expect(find.text('Rs 350'), findsOneWidget);
      expect(find.text('4.5 (2)'), findsOneWidget);
      expect(find.text('No ratings yet'), findsOneWidget);
      expect(find.text('1.2 km to pickup (est.)'), findsOneWidget);
      expect(find.text('2.5 km to pickup (est.)'), findsOneWidget);
      expect(find.text('Lowest fare'), findsOneWidget);
      expect(find.text('Best rating'), findsOneWidget);
      expect(find.text('Choose'), findsNWidgets(2));

      await tester.tap(find.text('Best rating'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Rs 350')).dy,
        lessThan(tester.getTopLeft(find.text('Rs 290')).dy),
      );

      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();
      expect(find.text('Choose this rider?'), findsOneWidget);
      expect(find.text('Rating'), findsOneWidget);
      expect(find.text('Trips'), findsOneWidget);
      expect(find.text('Fare'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      offers.add(const [
        firstOffer,
        FareOffer(riderId: rated, amount: 310, pickupDistanceKm: 1.2),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Rs 310'), findsOneWidget);
      expect(find.text('Rs 350'), findsNothing);
    },
  );

  testWidgets('ConnectivityBanner is hidden online and shown offline', (
    tester,
  ) async {
    final connectivity = StreamController<bool>();
    addTearDown(connectivity.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWith((ref) => connectivity.stream),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: ConnectivityBanner(child: Text('content')),
          ),
        ),
      ),
    );

    connectivity.add(true);
    await tester.pump();
    expect(find.text('content'), findsOneWidget);
    expect(find.textContaining('You are offline'), findsNothing);

    connectivity.add(false);
    await tester.pumpAndSettle();
    expect(find.textContaining('You are offline'), findsOneWidget);
    expect(find.text('content'), findsOneWidget);

    connectivity.add(true);
    await tester.pumpAndSettle();
    expect(find.textContaining('You are offline'), findsNothing);
    expect(find.text('content'), findsOneWidget);
  });
}
