import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

enum RiderReviewStatus { pending, approved, rejected }

enum RiderDocument {
  cnicFront('CNIC front'),
  cnicBack('CNIC back'),
  portrait('Passport-size photo'),
  policeCertificate('Police character certificate'),
  drivingLicence('Driving licence');

  const RiderDocument(this.label);

  final String label;

  int get maxBytes => (this == portrait ? 96 : 190) * 1024;
}

class RiderApplication {
  const RiderApplication({
    required this.uid,
    required this.name,
    required this.vehicleType,
    required this.vehicleModel,
    required this.registrationNumber,
    required this.status,
    required this.submittedAt,
    this.rejectionReason = '',
  });

  final String uid;
  final String name;
  final String vehicleType;
  final String vehicleModel;
  final String registrationNumber;
  final RiderReviewStatus status;
  final Timestamp? submittedAt;
  final String rejectionReason;

  factory RiderApplication.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return RiderApplication(
      uid: doc.id,
      name: data['name'] as String,
      vehicleType: data['vehicleType'] as String,
      vehicleModel: data['vehicleModel'] as String,
      registrationNumber: data['registrationNumber'] as String,
      status: RiderReviewStatus.values.byName(data['status'] as String),
      submittedAt: data['submittedAt'] as Timestamp?,
      rejectionReason: data['rejectionReason'] as String? ?? '',
    );
  }
}

class RiderPublicProfile {
  const RiderPublicProfile({required this.name, required this.photo});

  final String name;
  final Uint8List photo;
}
