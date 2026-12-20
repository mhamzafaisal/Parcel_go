import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/fare_offer.dart';
import '../models/job.dart';
import '../services/booking_expiry.dart';
import '../services/job_matching.dart';
import '../services/pricing_service.dart';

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
          final offers = snapshot.docs
              .map(FareOffer.fromDoc)
              .where((offer) => offer.canChoose)
              .toList();
          offers.sort((a, b) {
            final byFare = a.fare.compareTo(b.fare);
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
    if (!FareOffer.isValidFare(amount)) {
      throw ArgumentError.value(amount, 'amount');
    }
    final jobRef = _db.collection('jobs').doc(shipmentId);
    final riderRef = _db.collection('users').doc(riderId);
    final offerRef = _offers.doc('${shipmentId}_$riderId');

    return _db
        .runTransaction((tx) async {
          final jobDoc = await tx.get(jobRef);
          final jobData = jobDoc.data();
          if (jobData == null ||
              jobData['status'] != 'open' ||
              jobData['fareOffersEnabled'] != true) {
            throw const FareOfferException(
              'This request is no longer open for offers.',
            );
          }
          final job = Job.fromDoc(jobDoc);
          if (isExpired(job.expiresAt, DateTime.now())) {
            throw const FareOfferException(
              'This request is no longer open for offers.',
            );
          }
          final bounds = FareOffer.fareBounds(job.price);
          if (amount < bounds.min || amount > bounds.max) {
            throw ArgumentError.value(amount, 'amount');
          }
          final riderData = (await tx.get(riderRef)).data();
          if (riderData == null || riderData['isOnline'] != true) {
            throw const FareOfferException('Go online to send a fare offer.');
          }
          if (riderData['activeJobId'] != null) {
            throw const FareOfferException(
              'Finish your current delivery first.',
            );
          }

          final existingOffer = await tx.get(offerRef);
          if (existingOffer.data()?['status'] == OfferStatus.accepted.value) {
            throw const FareOfferException(
              'This request is no longer open for offers.',
            );
          }

          final location = AppUser.fromMap(riderData).location;
          if (location == null) {
            throw const FareOfferException(
              'Update your location on Home and try again.',
            );
          }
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
            'fare': amount,
            'pickupDistanceKm': double.parse(
              nearby.pickupRoadKm.toStringAsFixed(1),
            ),
            'status': OfferStatus.pending.value,
            if (existingOffer.data()?['createdAt'] == null)
              'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          if (!existingOffer.exists) {
            tx.set(
              _db
                  .collection('notifications')
                  .doc(newOfferNotificationId(shipmentId, riderId)),
              newOfferNotificationData(
                userId: job.customerId,
                shipmentId: shipmentId,
              ),
            );
          }
        })
        .timeout(const Duration(seconds: 20));
  }

  /// Customer chooses one pending offer. All six writes commit atomically.
  Future<void> chooseOffer({
    required String shipmentId,
    required String customerId,
    required String riderId,
    required int agreedFare,
  }) async {
    if (!FareOffer.isValidFare(agreedFare)) {
      throw ArgumentError.value(agreedFare, 'agreedFare');
    }

    final jobRef = _db.collection('jobs').doc(shipmentId);
    final shipmentRef = _db.collection('shipments').doc(shipmentId);
    final riderRef = _db.collection('users').doc(riderId);
    final offerRef = _offers.doc('${shipmentId}_$riderId');
    final timestamp = FieldValue.serverTimestamp();
    final batch = _db.batch();

    batch.update(jobRef, {
      'status': 'taken',
      'riderId': riderId,
      'agreedFare': agreedFare,
      'riderEarning': PricingService.riderEarning(agreedFare),
      'takenAt': timestamp,
    });
    batch.update(shipmentRef, {
      'status': 'assigned',
      'riderId': riderId,
      'price': agreedFare,
      'assignedAt': timestamp,
    });
    batch.set(shipmentRef.collection('events').doc('assigned'), {
      'status': 'assigned',
      'at': timestamp,
      'by': customerId,
    });
    batch.update(riderRef, {'activeJobId': shipmentId});
    batch.update(offerRef, {
      'status': OfferStatus.accepted.value,
      'acceptedAt': timestamp,
    });
    batch.set(
      _db
          .collection('notifications')
          .doc(offerAcceptedNotificationId(shipmentId)),
      offerAcceptedNotificationData(userId: riderId, shipmentId: shipmentId),
    );

    try {
      await batch.commit().timeout(const Duration(seconds: 20));
    } on FirebaseException catch (e) {
      if (_offerClosed(e)) {
        throw const FareOfferException(
          'This offer is no longer available. Please pick another one.',
        );
      }
      rethrow;
    }
  }

  Future<void> withdrawOffer({
    required String shipmentId,
    required String riderId,
  }) async {
    try {
      await _offers
          .doc('${shipmentId}_$riderId')
          .update({'status': OfferStatus.withdrawn.value})
          .timeout(const Duration(seconds: 20));
    } on FirebaseException catch (e) {
      if (_offerClosed(e)) {
        throw const FareOfferException(
          'This request is no longer open for offers.',
        );
      }
      rethrow;
    }
  }

  bool _offerClosed(FirebaseException error) {
    return const {
      'permission-denied',
      'not-found',
      'failed-precondition',
      'aborted',
    }.contains(error.code);
  }
}
