import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(),
);

class UserRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  Future<AppUser?> getUser(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.data()!);
  }

  Stream<AppUser?> watchUser(String uid) {
    return _users.doc(uid).snapshots(includeMetadataChanges: true).map((doc) {
      final data = doc.data();
      // Wait for the server to accept a new profile before routing home.
      if (doc.metadata.hasPendingWrites &&
          data?['cnic'] != null &&
          data?['createdAt'] == null) {
        return null;
      }
      return data == null ? null : AppUser.fromMap(data);
    });
  }

  /// Profile aur CNIC reservation ek hi batch mein create hote hain.
  Future<void> registerUser(AppUser user) {
    final cnic = user.cnic;
    if (cnic == null || user.dob == null || user.city == null) {
      throw ArgumentError(
        'Registration requires a CNIC, date of birth and city',
      );
    }
    final batch = _db.batch();
    batch.set(_users.doc(user.uid), user.toCreateMap());
    batch.set(_db.collection('cnics').doc(cnic), {
      'uid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  Future<void> setRiderStatus(
    String uid, {
    required bool online,
    double? lat,
    double? lng,
  }) {
    return _users.doc(uid).update({
      'isOnline': online,
      if (lat != null && lng != null) ...{
        'location': {'lat': lat, 'lng': lng},
        'locationAt': FieldValue.serverTimestamp(),
      },
    });
  }

  Future<void> updateName(String uid, String name) {
    return _users.doc(uid).update({'name': name});
  }

  /// Updates the editable contact and profile details.
  Future<void> updateDetails(
    String uid, {
    required String name,
    required String phone,
    required String city,
  }) {
    return _users.doc(uid).update({'name': name, 'phone': phone, 'city': city});
  }

  /// Login ke baad kahan jana hai
  static String homeRouteFor(AppUser? user) {
    if (user == null) return '/register';
    return user.role == UserRole.rider ? '/rider-home' : '/home';
  }
}
