import '../models/fare_offer.dart';
import '../models/rating.dart';

enum OfferSort {
  lowestFare('Lowest fare'),
  bestRating('Best rating');

  final String label;
  const OfferSort(this.label);
}

double _rating(Map<String, RiderStats> statsById, FareOffer offer) {
  return statsById[offer.riderId]?.average ?? -1;
}

int compareFareOffers(
  FareOffer a,
  FareOffer b,
  Map<String, RiderStats> statsById,
  OfferSort sort,
) {
  final aRating = _rating(statsById, a);
  final bRating = _rating(statsById, b);

  int result;
  switch (sort) {
    case OfferSort.lowestFare:
      result = a.fare.compareTo(b.fare);
      if (result == 0) result = bRating.compareTo(aRating);
      break;
    case OfferSort.bestRating:
      result = bRating.compareTo(aRating);
      if (result == 0) result = a.fare.compareTo(b.fare);
      break;
  }
  if (result != 0) return result;
  result = a.pickupDistanceKm.compareTo(b.pickupDistanceKm);
  if (result != 0) return result;
  return a.riderId.compareTo(b.riderId);
}

List<FareOffer> sortFareOffers(
  List<FareOffer> offers,
  Map<String, RiderStats> statsById,
  OfferSort sort,
) {
  return [...offers]..sort((a, b) => compareFareOffers(a, b, statsById, sort));
}
