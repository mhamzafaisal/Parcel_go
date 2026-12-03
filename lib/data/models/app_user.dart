import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../../core/utils/validators.dart';

enum UserRole { customer, rider }

class AppUser {
  final String uid;
  final String name;
  final String phone;
  final String? email;
  final UserRole role;
  final bool isOnline;
  final double rating;
  final LatLng? location;
  final DateTime? locationAt;
  final String? activeJobId;
  final bool deleting;

  /// Purane accounts mein ye teen nahi hote.
  final DateTime? dob;
  final String? cnic;
  final String? city;

  const AppUser({
    required this.uid,
    required this.name,
    required this.phone,
    this.email,
    required this.role,
    this.isOnline = false,
    this.rating = 0,
    this.location,
    this.locationAt,
    this.activeJobId,
    this.dob,
    this.cnic,
    this.city,
    this.deleting = false,
  });

  int? get age => dob == null ? null : ageOn(dob!, DateTime.now());

  /// Registration par document banane ke liye (dob, cnic aur city zaroori).
  Map<String, dynamic> toCreateMap() => {
    'uid': uid,
    'name': name,
    'phone': phone,
    'email': email,
    'role': role.name,
    'isOnline': false,
    'rating': 0,
    'createdAt': FieldValue.serverTimestamp(),
    'dob': Timestamp.fromDate(dob!),
    'cnic': cnic,
    'city': city,
  };

  factory AppUser.fromMap(Map<String, dynamic> map) {
    final loc = map['location'];
    final at = map['locationAt'];
    final dob = map['dob'];
    return AppUser(
      uid: map['uid'] as String,
      name: map['name'] as String,
      phone: map['phone'] as String? ?? '',
      email: map['email'] as String?,
      role: UserRole.values.byName(map['role'] as String),
      isOnline: map['isOnline'] as bool? ?? false,
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      location: loc is Map
          ? LatLng(
              (loc['lat'] as num).toDouble(),
              (loc['lng'] as num).toDouble(),
            )
          : null,
      locationAt: at is Timestamp ? at.toDate() : null,
      activeJobId: map['activeJobId'] as String?,
      dob: dob is Timestamp ? dob.toDate().toUtc() : null,
      cnic: map['cnic'] as String?,
      city: map['city'] as String?,
      deleting: map['deleting'] as bool? ?? false,
    );
  }
}
