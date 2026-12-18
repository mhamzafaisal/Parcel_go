import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/utils/errors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/cancel_booking_dialog.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/fare_offer.dart';
import '../../../data/models/rating.dart';
import '../../../data/models/rider_application.dart';
import '../../../data/models/shipment.dart';
import '../../../data/repositories/fare_offer_repository.dart';
import '../../../data/repositories/shipment_repository.dart';
import '../../../data/services/booking_expiry.dart';
import '../../../data/services/fare_offer_sorting.dart';
import '../../auth/auth_providers.dart';
import '../../rider/verification/rider_verification_providers.dart';
import 'tracking_providers.dart';

final customerFareOffersProvider = StreamProvider.autoDispose
    .family<List<FareOffer>, String>((ref, shipmentId) {
      final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
      if (uid == null) return Stream.value(const <FareOffer>[]);
      return ref
          .watch(fareOfferRepositoryProvider)
          .watchCustomerOffers(shipmentId, uid);
    });

class FareOffersSection extends ConsumerStatefulWidget {
  final String shipmentId;
  const FareOffersSection({super.key, required this.shipmentId});

  @override
  ConsumerState<FareOffersSection> createState() => _FareOffersSectionState();
}

class _FareOffersSectionState extends ConsumerState<FareOffersSection> {
  Timer? _ticker;
  bool _extending = false;
  bool _cancelling = false;
  bool _autoCancelAttempted = false;
  bool _hadTimeLeft = false;
  String? _choosingRiderId;
  OfferSort _sort = OfferSort.lowestFare;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _extend() async {
    if (_extending || _cancelling) return;
    final shipment = ref.read(shipmentByIdProvider(widget.shipmentId)).value;
    final uid = ref.read(authStateProvider).value?.uid;
    if (shipment == null || uid == null || !canExtend(shipment.extensions)) {
      return;
    }

    setState(() => _extending = true);
    try {
      await ref
          .read(shipmentRepositoryProvider)
          .extendBooking(shipmentId: widget.shipmentId, uid: uid);
      _autoCancelAttempted = false;
      _hadTimeLeft = true;
    } catch (e) {
      if (mounted) {
        _snack(
          actionError(e, 'Could not extend this booking. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _extending = false);
    }
  }

  Future<void> _cancel({required String reason, bool ask = true}) async {
    if (_cancelling || _extending) return;
    setState(() => _cancelling = true);
    try {
      if (ask) {
        final ok = await confirmCancelBooking(context);
        if (!ok || !mounted) return;
      }
      final uid = ref.read(authStateProvider).value?.uid;
      if (uid == null) return;
      await ref
          .read(shipmentRepositoryProvider)
          .cancelBooking(
            shipmentId: widget.shipmentId,
            uid: uid,
            reason: reason,
          );
    } catch (e) {
      if (mounted) {
        _snack(
          actionError(e, 'Could not cancel this booking. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<bool?> _confirmChoose({
    required FareOffer offer,
    required RiderPublicProfile? profile,
    required RiderStats stats,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final photo = profile?.photo;
        return AlertDialog(
          title: const Text('Choose this rider?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      foregroundImage: photo == null
                          ? null
                          : MemoryImage(photo),
                      onForegroundImageError: photo == null ? null : (_, _) {},
                      child: const Icon(Icons.two_wheeler),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        profile?.name ?? 'Rider',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _DialogStat(
                  label: 'Rating',
                  value: stats.count == 0 ? 'New' : ratingLabel(stats),
                ),
                const SizedBox(height: 8),
                _DialogStat(label: 'Trips', value: '${stats.count}'),
                const SizedBox(height: 8),
                _DialogStat(
                  label: 'Fare',
                  value: formatRs(offer.fare),
                  color: AppColors.green,
                ),
                const SizedBox(height: 12),
                Text(
                  'This agreed cash fare replaces the original estimate.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Choose rider'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _chooseOffer({
    required FareOffer offer,
    required RiderPublicProfile? profile,
    required RiderStats stats,
  }) async {
    if (_choosingRiderId != null || _cancelling || _extending) return;
    final confirmed = await _confirmChoose(
      offer: offer,
      profile: profile,
      stats: stats,
    );
    if (confirmed != true || !mounted) return;

    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final provider = customerFareOffersProvider(widget.shipmentId);
    setState(() => _choosingRiderId = offer.riderId);

    try {
      await ref
          .read(fareOfferRepositoryProvider)
          .chooseOffer(
            shipmentId: widget.shipmentId,
            customerId: uid,
            riderId: offer.riderId,
            agreedFare: offer.fare,
          );
      if (mounted) context.go('/track/${widget.shipmentId}');
    } catch (e) {
      if (!mounted) return;
      ref.invalidate(provider);
      _snack(
        e is FareOfferException
            ? e.message
            : actionError(e, 'Could not choose this offer. Please try again.'),
      );
    } finally {
      if (mounted) setState(() => _choosingRiderId = null);
    }
  }

  String _countdown(Duration left) {
    final total = (left.inMilliseconds / 1000).ceil();
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _windowCard(Shipment shipment, Duration? left, bool expired) {
    if (shipment.expiresAt != null && expired) {
      final extendAllowed = canExtend(shipment.extensions);
      final busy = _extending || _cancelling;
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This request has expired.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Extend it for another 10 minutes or cancel the booking.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Extend 10 minutes',
              icon: Icons.more_time,
              isLoading: _extending,
              onPressed: extendAllowed && !busy ? _extend : null,
            ),
            if (!extendAllowed) ...[
              const SizedBox(height: 6),
              Text(
                'Extension limit reached.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => _cancel(reason: 'customer'),
                icon: _cancelling
                    ? SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.danger,
                        ),
                      )
                    : Icon(Icons.cancel_outlined),
                label: Text(_cancelling ? 'Cancelling...' : 'Cancel booking'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(color: AppColors.danger),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (shipment.expiresAt == null || left == null) {
      return AppCard(
        child: Row(
          children: [
            Icon(Icons.schedule, color: AppColors.green),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('This request stays open until a rider accepts.'),
            ),
            TextButton(
              onPressed: _cancelling || _extending
                  ? null
                  : () => _cancel(reason: 'customer'),
              child: Text(
                'Cancel booking',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.timer_outlined, color: AppColors.green),
              const SizedBox(width: 10),
              const Expanded(child: Text('Offer window closes in')),
              Text(
                _countdown(left),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.green,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _cancelling || _extending
                  ? null
                  : () => _cancel(reason: 'customer'),
              child: Text(
                _cancelling ? 'Cancelling...' : 'Cancel booking',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = customerFareOffersProvider(widget.shipmentId);
    final shipment = ref.watch(shipmentByIdProvider(widget.shipmentId)).value;
    final uid = ref.watch(authStateProvider).value?.uid;
    final now = DateTime.now();
    final active =
        shipment?.status == ShipmentStatus.created &&
        shipment?.customerId == uid;
    final expired = active && isExpired(shipment?.expiresAt, now);
    final left = active ? remaining(shipment?.expiresAt, now) : null;

    if (active && shipment != null && shipment.expiresAt != null && !expired) {
      _hadTimeLeft = true;
    }

    if (active &&
        shipment != null &&
        expired &&
        _hadTimeLeft &&
        canCancel(shipment.status.value, shipment.riderId) &&
        !_autoCancelAttempted) {
      _autoCancelAttempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cancel(reason: 'expired', ask: false);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fare offers', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (active && shipment != null) ...[
          _windowCard(shipment, left, expired),
          const SizedBox(height: 8),
        ],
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
                final statsById = <String, RiderStats>{
                  for (final offer in offers)
                    offer.riderId:
                        ref
                            .watch(publicRiderStatsProvider(offer.riderId))
                            .value ??
                        RiderStats.empty,
                };
                final sortedOffers = sortFareOffers(offers, statsById, _sort);
                final busy =
                    _choosingRiderId != null || _cancelling || _extending;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    SegmentedButton<OfferSort>(
                      segments: [
                        for (final sort in OfferSort.values)
                          ButtonSegment(value: sort, label: Text(sort.label)),
                      ],
                      selected: {_sort},
                      onSelectionChanged: _choosingRiderId != null
                          ? null
                          : (selection) =>
                                setState(() => _sort = selection.single),
                    ),
                    for (final offer in sortedOffers)
                      _FareOfferCard(
                        key: ValueKey(offer.riderId),
                        offer: offer,
                        choosing: _choosingRiderId == offer.riderId,
                        chooseEnabled: !busy,
                        onChoose: (profile, stats) => _chooseOffer(
                          offer: offer,
                          profile: profile,
                          stats: stats,
                        ),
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
  final bool choosing;
  final bool chooseEnabled;
  final void Function(RiderPublicProfile? profile, RiderStats stats) onChoose;

  const _FareOfferCard({
    super.key,
    required this.offer,
    required this.choosing,
    required this.chooseEnabled,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(riderPublicProfileProvider(offer.riderId)).value;
    final statsAsync = ref.watch(publicRiderStatsProvider(offer.riderId));
    final stats = statsAsync.value ?? RiderStats.empty;
    final rating = statsAsync.when(
      data: (value) => value.count == 0 ? 'No ratings yet' : ratingLabel(value),
      loading: () => 'Loading rating...',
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
          const SizedBox(height: 12),
          PrimaryButton(
            label: choosing ? 'Choosing...' : 'Choose',
            icon: Icons.check_circle_outline,
            isLoading: choosing,
            onPressed: chooseEnabled ? () => onChoose(profile, stats) : null,
          ),
        ],
      ),
    );
  }
}

class _DialogStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _DialogStat({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: color),
        ),
      ],
    );
  }
}
