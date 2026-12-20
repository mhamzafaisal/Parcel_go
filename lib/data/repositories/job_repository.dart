import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/job.dart';
import '../models/app_notification.dart';
import '../models/shipment.dart';
import '../services/booking_expiry.dart';

final jobRepositoryProvider = Provider<JobRepository>((ref) => JobRepository());

enum JobError { taken, gone, busy, offline, requiresOffer }

class JobException implements Exception {
  final JobError error;
  const JobException(this.error);

  String get message {
    switch (error) {
      case JobError.taken:
        return 'Sorry, another rider just took this parcel.';
      case JobError.gone:
        return 'This parcel is no longer available.';
      case JobError.busy:
        return 'Finish your current delivery first.';
      case JobError.offline:
        return 'Go online to accept parcels.';
      case JobError.requiresOffer:
        return 'This customer is collecting fare offers.';
    }
  }
}

class JobRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('jobs');

  /// Saare khule jobs (max 100). Radius ka filter app mein hota hai.
  Stream<List<Job>> watchOpenJobs() {
    return _col
        .where('status', isEqualTo: 'open')
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(Job.fromDoc)
              .where((job) => !isExpired(job.expiresAt, DateTime.now()))
              .toList(),
        );
  }

  /// Ek job ka live state. Rules deny this once another rider takes it or it is
  /// cancelled; an assigned rider can still read their own taken job.
  Stream<Job?> watchJob(String jobId) {
    return _col
        .doc(jobId)
        .snapshots()
        .map((doc) => doc.exists ? Job.fromDoc(doc) : null);
  }

  /// Transaction: ya to sab kuch hota hai, ya kuch bhi nahi.
  /// Do riders ek saath accept karein to doosre ko JobError.taken milta hai.
  Future<void> acceptJob({required String jobId, required String riderId}) {
    final jobRef = _col.doc(jobId);
    final shipmentRef = _db.collection('shipments').doc(jobId);
    final userRef = _db.collection('users').doc(riderId);

    return _db.runTransaction((tx) async {
      final job = await tx.get(jobRef);
      if (!job.exists) throw const JobException(JobError.gone);
      final data = job.data()!;
      if (data['status'] != 'open' || data['riderId'] != null) {
        throw const JobException(JobError.taken);
      }
      if (isExpired(Job.fromDoc(job).expiresAt, DateTime.now())) {
        throw const JobException(JobError.gone);
      }
      if (data['fareOffersEnabled'] == true) {
        throw const JobException(JobError.requiresOffer);
      }

      final user = (await tx.get(userRef)).data() ?? {};
      if (user['isOnline'] != true) throw const JobException(JobError.offline);
      if (user['activeJobId'] != null) throw const JobException(JobError.busy);

      tx.update(jobRef, {
        'status': 'taken',
        'riderId': riderId,
        'takenAt': FieldValue.serverTimestamp(),
      });
      tx.update(shipmentRef, {
        'status': 'assigned',
        'riderId': riderId,
        'assignedAt': FieldValue.serverTimestamp(),
      });
      tx.update(userRef, {'activeJobId': jobId});
      tx.set(shipmentRef.collection('events').doc(), {
        'status': 'assigned',
        'at': FieldValue.serverTimestamp(),
        'by': riderId,
      });
      tx.set(
        _db
            .collection('notifications')
            .doc(statusNotificationId(jobId, ShipmentStatus.assigned)),
        statusNotificationData(
          userId: data['customerId'] as String,
          shipmentId: jobId,
          status: ShipmentStatus.assigned,
        ),
      );
    });
  }
}
