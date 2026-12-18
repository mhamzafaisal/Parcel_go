import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/chunks.dart';

final accountDeletionServiceProvider = Provider<AccountDeletionService>(
  (ref) => AccountDeletionService(),
);

class DeletionBlocked implements Exception {
  final String message;
  const DeletionBlocked(this.message);
}

typedef DeletionProgress = void Function(String message, double fraction);

class AccountDeletionService {
  final _db = FirebaseFirestore.instance;

  // A batch can make up to 20 security rules document access calls.
  static const _guardedBatch = 8;
  static const _writeTimeout = Duration(seconds: 20);
  static const _server = GetOptions(source: Source.server);

  Future<List<DocumentReference<Map<String, dynamic>>>> _refs(
    Query<Map<String, dynamic>> query,
  ) async {
    final snapshot = await query.get(_server);
    return snapshot.docs.map((doc) => doc.reference).toList();
  }

  void _checkActiveJob(Map<String, dynamic> user) {
    if (user['activeJobId'] != null) {
      throw const DeletionBlocked(
        'Finish your current delivery first, then delete your account.',
      );
    }
  }

  void _checkShipments(QuerySnapshot<Map<String, dynamic>> shipments) {
    const moving = {'assigned', 'picked_up', 'in_transit'};
    if (shipments.docs.any((doc) => moving.contains(doc.data()['status']))) {
      throw const DeletionBlocked(
        'You have a parcel that is on its way. Wait until it is delivered, then delete your account.',
      );
    }
  }

  Future<void> deleteEverything({
    required String uid,
    required Future<void> Function() beforeProfileRemoval,
    bool resumeWithoutProfile = false,
    DeletionProgress? onProgress,
  }) async {
    onProgress?.call('Checking your parcels...', 0.02);
    final userRef = _db.collection('users').doc(uid);
    var profile = await userRef.get(_server);
    if (profile.metadata.hasPendingWrites) {
      // A retry must wait for the previous profile deletion to reach Firestore.
      await _db.waitForPendingWrites();
      profile = await userRef.get(_server);
    }
    final user = profile.data();
    if (user == null) {
      if (resumeWithoutProfile) return;
      throw StateError('Profile not found');
    }
    _checkActiveJob(user);
    final cnic = user['cnic'] as String?;

    final shipmentQuery = _db
        .collection('shipments')
        .where('customerId', isEqualTo: uid);
    var shipments = await shipmentQuery.get(_server);
    _checkShipments(shipments);

    if (user['deleting'] != true) {
      await _db.runTransaction((transaction) async {
        final current = (await transaction.get(userRef)).data();
        if (current == null) throw StateError('Profile not found');
        _checkActiveJob(current);
        transaction.update(userRef, {'deleting': true});
      }).timeout(_writeTimeout);

      // Catch bookings and assignments that committed before the marker.
      shipments = await shipmentQuery.get(_server);
      _checkShipments(shipments);
    }

    onProgress?.call('Collecting your data...', 0.05);
    final subDocs = <DocumentReference<Map<String, dynamic>>>[];
    for (final shipment in shipments.docs) {
      for (final name in const ['events', 'photos', 'secret', 'live']) {
        subDocs.addAll(await _refs(shipment.reference.collection(name)));
      }
    }
    final parents = shipments.docs.map((doc) => doc.reference).toList();
    final jobs = await _refs(
      _db.collection('jobs').where('customerId', isEqualTo: uid),
    );
    final offers = _db.collection('fareOffers');
    final fareOffers = <DocumentReference<Map<String, dynamic>>>{
      ...await _refs(offers.where('customerId', isEqualTo: uid)),
      ...await _refs(offers.where('riderId', isEqualTo: uid)),
    }.toList();
    final ratings = <DocumentReference<Map<String, dynamic>>>{
      ...await _refs(
        _db.collection('ratings').where('customerId', isEqualTo: uid),
      ),
      ...await _refs(
        _db.collection('ratings').where('riderId', isEqualTo: uid),
      ),
    }.toList();
    final earnings = await _refs(
      _db.collection('earnings').where('riderId', isEqualTo: uid),
    );
    final statsSnapshot = await _db
        .collection('riderStats')
        .doc(uid)
        .get(_server);
    final notifications = await _refs(
      _db.collection('notifications').where('userId', isEqualTo: uid),
    );
    final addresses = await _refs(userRef.collection('addresses'));

    final steps =
        <(String, List<DocumentReference<Map<String, dynamic>>>, int)>[
          ('Deleting parcel records...', subDocs, _guardedBatch),
          ('Deleting fare offers...', fareOffers, _guardedBatch),
          ('Deleting your parcels...', parents, _guardedBatch),
          ('Deleting jobs...', jobs, _guardedBatch),
          ('Deleting ratings...', ratings, _guardedBatch),
          ('Deleting your earnings...', earnings, _guardedBatch),
          (
            'Deleting your rating summary...',
            [if (statsSnapshot.exists) statsSnapshot.reference],
            _guardedBatch,
          ),
          ('Deleting notifications...', notifications, _guardedBatch),
          ('Deleting saved addresses...', addresses, _guardedBatch),
        ];
    final total = steps.fold<int>(0, (soFar, step) => soFar + step.$2.length);

    var done = 0;
    for (final (label, refs, size) in steps) {
      for (final part in chunked(refs, size)) {
        final batch = _db.batch();
        for (final record in part) {
          batch.delete(record);
        }
        await batch.commit().timeout(_writeTimeout);
        done += part.length;
        onProgress?.call(label, 0.1 + 0.85 * done / total);
      }
    }

    onProgress?.call('Removing your profile...', 0.97);
    await beforeProfileRemoval();
    final last = _db.batch();
    if (user['role'] == 'rider') {
      for (final collection in [
        'riderApplications',
        'riderDocuments',
        'riderPublicProfiles',
      ]) {
        last.delete(_db.collection(collection).doc(uid));
      }
    }
    last.delete(userRef);
    if (cnic != null && cnic.isNotEmpty) {
      last.delete(_db.collection('cnics').doc(cnic));
    }
    await last.commit().timeout(_writeTimeout);
  }
}
