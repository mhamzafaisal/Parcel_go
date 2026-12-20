import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

enum OfferStatus {
  pending('pending'),
  accepted('accepted'),
  withdrawn('withdrawn');

  final String value;
  const OfferStatus(this.value);

  static OfferStatus fromValue(Object? value) => OfferStatus.values.firstWhere(
    (status) => status.value == value,
    orElse: () => OfferStatus.pending,
  );
}

class FareOffer {
  static const int minFare = 1;
  static const int maxFare = 50000;
  static const int maxAmount = maxFare;

  /// Effective fare limits for an offer on a job priced at [jobPrice].
  ///
  /// Matches Firestore rules: ceil(0.5 * job.price) through
  /// floor(2 * job.price), bounded by the global 1..50000 fare limits.
  static ({int min, int max}) fareBounds(int jobPrice) {
    final minBound = max(minFare, (jobPrice * 0.5).ceil());
    final maxBound = min(maxFare, (jobPrice * 2).floor());
    return (min: minBound, max: maxBound);
  }

  final String shipmentId;
  final String customerId;
  final String riderId;
  final int fare;
  final double pickupDistanceKm;
  final OfferStatus status;
  final DateTime? createdAt;
  final DateTime? acceptedAt;

  const FareOffer({
    this.shipmentId = '',
    this.customerId = '',
    required this.riderId,
    int? fare,
    int? amount,
    required this.pickupDistanceKm,
    this.status = OfferStatus.pending,
    this.createdAt,
    this.acceptedAt,
  }) : assert(fare != null || amount != null),
       fare = fare ?? amount ?? 0;

  static bool isValidFare(int fare) => fare >= minFare && fare <= maxFare;

  /// Task 36 name, kept for older callers.
  int get amount => fare;

  bool get isPending => status == OfferStatus.pending;
  bool get isAccepted => status == OfferStatus.accepted;
  bool get isWithdrawn => status == OfferStatus.withdrawn;
  bool get canChoose => isPending;
  bool get canWithdraw => isPending;
  bool get canEdit => isPending;
  bool get canSendAgain => isWithdrawn;

  factory FareOffer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return FareOffer.fromMap(doc.data()!);
  }

  factory FareOffer.fromMap(Map<String, dynamic> data) {
    final created = data['createdAt'];
    final accepted = data['acceptedAt'];
    return FareOffer(
      shipmentId: data['shipmentId'] as String? ?? '',
      customerId: data['customerId'] as String? ?? '',
      riderId: data['riderId'] as String? ?? '',
      fare: ((data['fare'] ?? data['amount']) as num?)?.toInt() ?? 0,
      pickupDistanceKm: (data['pickupDistanceKm'] as num?)?.toDouble() ?? 0,
      status: OfferStatus.fromValue(data['status']),
      createdAt: created is Timestamp ? created.toDate() : null,
      acceptedAt: accepted is Timestamp ? accepted.toDate() : null,
    );
  }
}
