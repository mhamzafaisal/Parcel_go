import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/models/fare_offer.dart';
import '../../../data/models/rating.dart';
import '../../../data/repositories/fare_offer_repository.dart';
import '../../auth/auth_providers.dart';
import '../../rider/verification/rider_verification_providers.dart';

final customerFareOffersProvider = StreamProvider.autoDispose
    .family<List<FareOffer>, String>((ref, shipmentId) {
      final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
      if (uid == null) return Stream.value(const <FareOffer>[]);
      return ref
          .watch(fareOfferRepositoryProvider)
          .watchCustomerOffers(shipmentId, uid);
    });

class FareOffersSection extends ConsumerWidget {
  final String shipmentId;
  const FareOffersSection({super.key, required this.shipmentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = customerFareOffersProvider(shipmentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fare offers', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ref
            .watch(provider)
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => AppCard(
                child: Row(
                  children: [
                    const Expanded(child: Text('Could not load fare offers.')),
                    TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (offers) {
                if (offers.isEmpty) {
                  return const AppCard(
                    child: Text('Waiting for nearby riders to send offers.'),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (final offer in offers)
                      _FareOfferCard(
                        key: ValueKey(offer.riderId),
                        offer: offer,
                      ),
                  ],
                );
              },
            ),
      ],
    );
  }
}

class _FareOfferCard extends ConsumerWidget {
  final FareOffer offer;
  const _FareOfferCard({super.key, required this.offer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(riderPublicProfileProvider(offer.riderId)).value;
    final rating = ref
        .watch(publicRiderStatsProvider(offer.riderId))
        .when(
          data: (stats) =>
              stats.count == 0 ? 'No ratings yet' : ratingLabel(stats),
          loading: () => 'Loading rating…',
          error: (_, _) => 'Rating unavailable',
        );
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  profile?.name ?? 'Rider',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRs(offer.amount),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: AppColors.green,
                  ),
                  const SizedBox(width: 4),
                  Text(rating, style: theme.textTheme.bodyMedium),
                ],
              ),
              Text(
                '${offer.pickupDistanceKm.toStringAsFixed(1)} km to pickup (est.)',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
