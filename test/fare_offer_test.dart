import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/data/models/fare_offer.dart';
import 'package:parcel_go/data/models/rating.dart';
import 'package:parcel_go/data/services/fare_offer_sorting.dart';

void main() {
  test('fare bounds follow ceil half price and floor double price', () {
    expect(FareOffer.fareBounds(150), (min: 75, max: 300));
    expect(FareOffer.fareBounds(151), (min: 76, max: 302));
    expect(FareOffer.fareBounds(290), (min: 145, max: 580));
  });

  test('fare bounds keep the global 1 to 50000 limits', () {
    expect(FareOffer.fareBounds(40000), (min: 20000, max: 50000));
    expect(FareOffer.isValidFare(1), isTrue);
    expect(FareOffer.isValidFare(50000), isTrue);
    expect(FareOffer.isValidFare(0), isFalse);
    expect(FareOffer.isValidFare(50001), isFalse);
  });

  test('offer state helpers describe the rider lifecycle', () {
    const pending = FareOffer(
      riderId: 'rider-1',
      fare: 300,
      pickupDistanceKm: 1.5,
    );
    expect(pending.isPending, isTrue);
    expect(pending.canChoose, isTrue);
    expect(pending.canWithdraw, isTrue);
    expect(pending.canEdit, isTrue);
    expect(pending.canSendAgain, isFalse);

    const accepted = FareOffer(
      riderId: 'rider-1',
      fare: 300,
      pickupDistanceKm: 1.5,
      status: OfferStatus.accepted,
    );
    expect(accepted.isAccepted, isTrue);
    expect(accepted.canChoose, isFalse);
    expect(accepted.canWithdraw, isFalse);
    expect(accepted.canEdit, isFalse);

    const withdrawn = FareOffer(
      riderId: 'rider-1',
      fare: 300,
      pickupDistanceKm: 1.5,
      status: OfferStatus.withdrawn,
    );
    expect(withdrawn.isWithdrawn, isTrue);
    expect(withdrawn.canChoose, isFalse);
    expect(withdrawn.canSendAgain, isTrue);
  });

  test('legacy offer maps default to pending and read amount as fare', () {
    final offer = FareOffer.fromMap({
      'shipmentId': 'PGABCDEFG',
      'customerId': 'customer-1',
      'riderId': 'rider-1',
      'amount': 275,
      'pickupDistanceKm': 2.0,
    });
    expect(offer.fare, 275);
    expect(offer.amount, 275);
    expect(offer.status, OfferStatus.pending);
  });

  test('lowest fare sort orders by fare then rating', () {
    const offers = [
      FareOffer(riderId: 'expensive', fare: 400, pickupDistanceKm: 1),
      FareOffer(riderId: 'cheap-low', fare: 250, pickupDistanceKm: 1),
      FareOffer(riderId: 'cheap-high', fare: 250, pickupDistanceKm: 2),
    ];
    const stats = {
      'expensive': RiderStats(sum: 25, count: 5),
      'cheap-low': RiderStats(sum: 20, count: 5),
      'cheap-high': RiderStats(sum: 24, count: 5),
    };
    final sorted = sortFareOffers(offers, stats, OfferSort.lowestFare);
    expect(sorted.map((offer) => offer.riderId), [
      'cheap-high',
      'cheap-low',
      'expensive',
    ]);
  });

  test('best rating sort breaks rating ties by lowest fare', () {
    const offers = [
      FareOffer(
        riderId: 'same-rating-expensive',
        fare: 350,
        pickupDistanceKm: 1,
      ),
      FareOffer(riderId: 'lower-rated', fare: 200, pickupDistanceKm: 1),
      FareOffer(riderId: 'same-rating-cheap', fare: 300, pickupDistanceKm: 2),
    ];
    const stats = {
      'same-rating-expensive': RiderStats(sum: 25, count: 5),
      'lower-rated': RiderStats(sum: 20, count: 5),
      'same-rating-cheap': RiderStats(sum: 25, count: 5),
    };
    final sorted = sortFareOffers(offers, stats, OfferSort.bestRating);
    expect(sorted.map((offer) => offer.riderId), [
      'same-rating-cheap',
      'same-rating-expensive',
      'lower-rated',
    ]);
  });
}
