import 'package:cloud_firestore/cloud_firestore.dart';

import 'parcel_options.dart';
import 'place_result.dart';

class Job {
  final String id;
  final String trackingId;
  final String customerId;
  final String status;
  final String? riderId;
  final PlaceResult pickup;
  final PlaceResult drop;
  final ParcelCategory category;
  final ParcelSize size;
  final double weightKg;
  final bool fragile;
  final DeliverySpeed speed;
  final int price;
  final int riderEarning;
  final int? agreedFare;
  final bool fareOffersEnabled;
  final double roadKm;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final int extensions;

  const Job({
    required this.id,
    required this.trackingId,
    required this.customerId,
    this.status = 'open',
    this.riderId,
    required this.pickup,
    required this.drop,
    required this.category,
    required this.size,
    required this.weightKg,
    required this.fragile,
    required this.speed,
    required this.price,
    required this.riderEarning,
    this.agreedFare,
    required this.roadKm,
    required this.createdAt,
    this.fareOffersEnabled = false,
    this.expiresAt,
    this.extensions = 0,
  });

  factory Job.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final ts = d['createdAt'];
    final expires = d['expiresAt'];
    return Job(
      id: doc.id,
      trackingId: d['trackingId'] as String? ?? doc.id,
      customerId: d['customerId'] as String? ?? '',
      status: d['status'] as String? ?? 'open',
      riderId: d['riderId'] as String?,
      pickup: PlaceResult.fromMap(d['pickup'] as Map<String, dynamic>),
      drop: PlaceResult.fromMap(d['drop'] as Map<String, dynamic>),
      category: ParcelCategory.values.firstWhere(
        (c) => c.value == d['category'],
        orElse: () => ParcelCategory.other,
      ),
      size: ParcelSize.values.firstWhere(
        (s) => s.value == d['size'],
        orElse: () => ParcelSize.small,
      ),
      weightKg: (d['weightKg'] as num?)?.toDouble() ?? 0,
      fragile: d['fragile'] as bool? ?? false,
      speed: DeliverySpeed.values.firstWhere(
        (s) => s.value == d['speed'],
        orElse: () => DeliverySpeed.standard,
      ),
      price: (d['price'] as num?)?.toInt() ?? 0,
      riderEarning: (d['riderEarning'] as num?)?.toInt() ?? 0,
      agreedFare: (d['agreedFare'] as num?)?.toInt(),
      fareOffersEnabled: d['fareOffersEnabled'] == true,
      roadKm: (d['roadKm'] as num?)?.toDouble() ?? 0,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      expiresAt: expires is Timestamp ? expires.toDate() : null,
      extensions: (d['extensions'] as num?)?.toInt() ?? 0,
    );
  }
}
