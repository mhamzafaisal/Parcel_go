import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../models/rider_application.dart';

final riderApplicationRepositoryProvider = Provider<RiderApplicationRepository>(
  (ref) => RiderApplicationRepository(),
);

class RiderApplicationRepository {
  final _db = FirebaseFirestore.instance;
  static const _server = GetOptions(source: Source.server);

  CollectionReference<Map<String, dynamic>> get _applications =>
      _db.collection('riderApplications');
  CollectionReference<Map<String, dynamic>> get _documents =>
      _db.collection('riderDocuments');
  CollectionReference<Map<String, dynamic>> get _publicProfiles =>
      _db.collection('riderPublicProfiles');

  Stream<bool> watchAdmin(String uid) => _db
      .collection('admins')
      .doc(uid)
      .snapshots()
      .map((doc) => doc.data()?['active'] == true);

  Stream<RiderApplication?> watchApplication(String uid) => _applications
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .where((doc) => !doc.metadata.hasPendingWrites)
      .map((doc) => doc.exists ? RiderApplication.fromDoc(doc) : null);

  Stream<List<RiderApplication>> watchPending() => _applications
      .where('status', isEqualTo: RiderReviewStatus.pending.name)
      .snapshots()
      .map((snapshot) {
        final applications = snapshot.docs
            .map(RiderApplication.fromDoc)
            .toList();
        applications.sort(
          (a, b) => (a.submittedAt?.millisecondsSinceEpoch ?? 0).compareTo(
            b.submittedAt?.millisecondsSinceEpoch ?? 0,
          ),
        );
        return applications;
      });

  Future<Map<RiderDocument, Uint8List>> loadDocuments(
    RiderApplication application,
  ) async {
    final doc = await _documents.doc(application.uid).get(_server);
    final data = doc.data();
    if (data == null || data['submittedAt'] != application.submittedAt) {
      throw const RiderApplicationChanged();
    }
    return {
      for (final kind in RiderDocument.values)
        kind: (data[kind.name] as Blob).bytes,
    };
  }

  Future<void> submit({
    required AppUser rider,
    required String vehicleType,
    required String vehicleModel,
    required String registrationNumber,
    required Map<RiderDocument, Uint8List> documents,
  }) {
    final batch = _db.batch();
    final timestamp = FieldValue.serverTimestamp();
    batch.set(_applications.doc(rider.uid), {
      'name': rider.name,
      'vehicleType': vehicleType,
      'vehicleModel': vehicleModel,
      'registrationNumber': registrationNumber,
      'status': RiderReviewStatus.pending.name,
      'submittedAt': timestamp,
    });
    batch.set(_documents.doc(rider.uid), {
      for (final kind in RiderDocument.values)
        kind.name: Blob(documents[kind]!),
      'submittedAt': timestamp,
    });
    // Existing riders may still have an online flag from before reviews.
    if (rider.isOnline && rider.activeJobId == null) {
      batch.update(_db.collection('users').doc(rider.uid), {'isOnline': false});
    }
    return batch.commit();
  }

  Future<void> review({
    required RiderApplication application,
    required String adminUid,
    required Uint8List portrait,
    String? rejectionReason,
  }) {
    final reference = _applications.doc(application.uid);
    return _db.runTransaction((transaction) async {
      final doc = await transaction.get(reference);
      final current = doc.exists ? RiderApplication.fromDoc(doc) : null;
      if (current == null ||
          current.status != RiderReviewStatus.pending ||
          current.submittedAt != application.submittedAt) {
        throw const RiderApplicationChanged();
      }

      final approved = rejectionReason == null;
      transaction.update(reference, {
        'status': approved
            ? RiderReviewStatus.approved.name
            : RiderReviewStatus.rejected.name,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': adminUid,
        'rejectionReason': rejectionReason ?? '',
      });
      if (approved) {
        transaction.set(_publicProfiles.doc(application.uid), {
          'name': current.name,
          'photo': Blob(portrait),
        });
      }
    });
  }

  Stream<RiderPublicProfile?> watchPublicProfile(String uid) =>
      _publicProfiles.doc(uid).snapshots().map((doc) {
        final data = doc.data();
        return data == null
            ? null
            : RiderPublicProfile(
                name: data['name'] as String,
                photo: (data['photo'] as Blob).bytes,
              );
      });
}

class RiderApplicationChanged implements Exception {
  const RiderApplicationChanged();
}
