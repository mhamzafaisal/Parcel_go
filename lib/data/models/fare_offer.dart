import 'package:cloud_firestore/cloud_firestore.dart';

class FareOffer {
  static const maxAmount = 50000;

  final String riderId;
  final int amount;
  final double pickupDistanceKm;

  const FareOffer({
    required this.riderId,
    required this.amount,
    required this.pickupDistanceKm,
  });

  factory FareOffer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return FareOffer(
      riderId: data['riderId'] as String,
      amount: data['amount'] as int,
      pickupDistanceKm: (data['pickupDistanceKm'] as num).toDouble(),
    );
  }
}
