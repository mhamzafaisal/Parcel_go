import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/fare_offer.dart';
import '../../../data/models/job.dart';
import '../../../data/models/shipment.dart';
import '../../../data/repositories/fare_offer_repository.dart';
import '../../../data/repositories/job_repository.dart';
import '../../../data/repositories/shipment_repository.dart';
import '../../../data/services/booking_expiry.dart';
import '../../../data/services/job_matching.dart';
import '../../auth/auth_providers.dart';
import '../verification/rider_verification_providers.dart';

/// Wo jobs jo rider ne reject kiye (ya jin ka time khatam ho gaya).
/// Sirf app ki memory mein: refresh par wapas aa jate hain.
class DismissedJobsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void dismiss(String id) => state = {...state, id};
}

final dismissedJobsProvider =
    NotifierProvider<DismissedJobsNotifier, Set<String>>(
      DismissedJobsNotifier.new,
    );

/// Jobs tabhi sunte hain jab rider online ho
final openJobsProvider = StreamProvider<List<Job>>((ref) {
  final riderOnline = ref.watch(
    appUserProvider.select(
      (a) => a.value?.role == UserRole.rider && (a.value?.isOnline ?? false),
    ),
  );
  if (!riderOnline || !ref.watch(riderApprovedProvider)) {
    return Stream.value(const <Job>[]);
  }
  return ref.watch(jobRepositoryProvider).watchOpenJobs();
});

final nearbyJobsProvider = Provider<AsyncValue<List<NearbyJob>>>((ref) {
  final jobs = ref.watch(openJobsProvider);
  final location = ref.watch(appUserProvider.select((a) => a.value?.location));
  final dismissed = ref.watch(dismissedJobsProvider);
  return jobs.whenData((list) {
    if (location == null) return const <NearbyJob>[];
    final now = DateTime.now();
    final visible = list
        .where((j) => !isExpired(j.expiresAt, now) && !dismissed.contains(j.id))
        .toList();
    return findNearbyJobs(visible, location);
  });
});

/// Rider ka maujooda delivery (agar ho)
final activeShipmentProvider = StreamProvider<Shipment?>((ref) {
  final id = ref.watch(appUserProvider.select((a) => a.value?.activeJobId));
  if (id == null) return Stream.value(null);
  return ref.watch(shipmentRepositoryProvider).watchShipment(id);
});

/// Rider ki is job par offer (pending, accepted ya withdrawn).
final riderFareOfferProvider = StreamProvider.autoDispose
    .family<FareOffer?, (String, String)>((ref, key) {
      return ref
          .watch(fareOfferRepositoryProvider)
          .watchRiderOffer(key.$1, key.$2);
    });

/// Is rider ki nazar mein ek job ka live state. Closed/other-rider jobs error.
final riderJobProvider = StreamProvider.autoDispose.family<Job?, String>((
  ref,
  id,
) {
  return ref.watch(jobRepositoryProvider).watchJob(id);
});
