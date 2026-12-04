import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../models/fare_offer.dart';
import '../models/job.dart';
import '../services/job_matching.dart';

final fareOfferRepositoryProvider = Provider<FareOfferRepository>(
  (ref) => FareOfferRepository(),
);

class FareOfferException implements Exception {
  final String message;
  const FareOfferException(this.message);
}

class FareOfferRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _offers =>
      _db.collection('fareOffers');

  Stream<List<FareOffer>> watchCustomerOffers(
    String shipmentId,
    String customerId,
  ) {
    return _offers
        .where('customerId', isEqualTo: customerId)
        .where('shipmentId', isEqualTo: shipmentId)
        .snapshots()
        .map((snapshot) {
          final offers = snapshot.docs.map(FareOffer.fromDoc).toList();
          offers.sort((a, b) {
            final byFare = a.amount.compareTo(b.amount);
            if (byFare != 0) return byFare;
            final byDistance = a.pickupDistanceKm.compareTo(b.pickupDistanceKm);
            if (byDistance != 0) return byDistance;
            return a.riderId.compareTo(b.riderId);
          });
          return offers;
        });
  }

  Stream<FareOffer?> watchRiderOffer(String shipmentId, String riderId) {
    return _offers
        .where('riderId', isEqualTo: riderId)
        .where('shipmentId', isEqualTo: shipmentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(FareOffer.fromDoc).firstOrNull);
  }

  Future<void> sendOffer({
    required String shipmentId,
    required String riderId,
    required int amount,
  }) {
    if (amount < 1 || amount > FareOffer.maxAmount) {
      throw ArgumentError.value(amount, 'amount');
    }
    final jobRef = _db.collection('jobs').doc(shipmentId);
    final riderRef = _db.collection('users').doc(riderId);
    final offerRef = _offers.doc('${shipmentId}_$riderId');

    return _db.runTransaction((tx) async {
      final jobDoc = await tx.get(jobRef);
      final jobData = jobDoc.data();
      if (jobData == null ||
          jobData['status'] != 'open' ||
          jobData['fareOffersEnabled'] != true) {
        throw const FareOfferException(
          'This request is no longer open for offers.',
        );
      }
      final riderData = (await tx.get(riderRef)).data();
      if (riderData == null || riderData['isOnline'] != true) {
        throw const FareOfferException('Go online to send a fare offer.');
      }
      if (riderData['activeJobId'] != null) {
        throw const FareOfferException('Finish your current delivery first.');
      }

      final location = AppUser.fromMap(riderData).location;
      if (location == null) {
        throw const FareOfferException(
          'Update your location on Home and try again.',
        );
      }
      final job = Job.fromDoc(jobDoc);
      final nearby = findNearbyJobs([job], location).firstOrNull;
      if (nearby == null) {
        throw const FareOfferException(
          'This pickup is outside your nearby area.',
        );
      }

      tx.set(offerRef, {
        'shipmentId': shipmentId,
        'customerId': job.customerId,
        'riderId': riderId,
        'amount': amount,
        'pickupDistanceKm': double.parse(
          nearby.pickupRoadKm.toStringAsFixed(1),
        ),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
