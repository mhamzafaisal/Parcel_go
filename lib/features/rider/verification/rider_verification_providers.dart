import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/rating.dart';
import '../../../data/models/rider_application.dart';
import '../../../data/repositories/rating_repository.dart';
import '../../../data/repositories/rider_application_repository.dart';
import '../../auth/auth_providers.dart';
import '../../auth/email_verified_provider.dart';

final adminAccessProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(authStateProvider.select((state) => state.value?.uid));
  if (uid == null || !ref.watch(emailVerifiedProvider)) {
    return Stream.value(false);
  }
  return ref.watch(riderApplicationRepositoryProvider).watchAdmin(uid);
});

final riderApplicationProvider = StreamProvider<RiderApplication?>((ref) {
  final profile = ref.watch(appUserProvider).asData?.value;
  if (profile == null || profile.role != UserRole.rider) {
    return Stream.value(null);
  }
  return ref
      .watch(riderApplicationRepositoryProvider)
      .watchApplication(profile.uid);
});

final riderApprovedProvider = Provider<bool>((ref) {
  return ref.watch(
    riderApplicationProvider.select(
      (state) => state.asData?.value?.status == RiderReviewStatus.approved,
    ),
  );
});

final pendingRiderApplicationsProvider =
    StreamProvider.autoDispose<List<RiderApplication>>((ref) {
      return ref.watch(riderApplicationRepositoryProvider).watchPending();
    });

final riderDocumentsProvider = FutureProvider.autoDispose
    .family<Map<RiderDocument, Uint8List>, RiderApplication>((
      ref,
      application,
    ) {
      return ref
          .watch(riderApplicationRepositoryProvider)
          .loadDocuments(application);
    });

final riderPublicProfileProvider = StreamProvider.autoDispose
    .family<RiderPublicProfile?, String>((ref, uid) {
      return ref
          .watch(riderApplicationRepositoryProvider)
          .watchPublicProfile(uid);
    });

final publicRiderStatsProvider = StreamProvider.autoDispose
    .family<RiderStats, String>((ref, uid) {
      return ref.watch(ratingRepositoryProvider).watchRiderStats(uid);
    });
