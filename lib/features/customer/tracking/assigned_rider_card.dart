import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../data/models/rating.dart';
import '../../rider/verification/rider_verification_providers.dart';

class AssignedRiderCard extends ConsumerWidget {
  const AssignedRiderCard({super.key, required this.riderId});

  final String riderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(riderPublicProfileProvider(riderId)).value;
    if (profile == null) return const SizedBox.shrink();
    final stats = ref.watch(publicRiderStatsProvider(riderId)).value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            foregroundImage: MemoryImage(profile.photo),
            onForegroundImageError: (error, stack) {},
            child: const Icon(Icons.two_wheeler),
          ),
          title: Text(
            profile.name,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: const Text('Your rider'),
          trailing: stats == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: AppColors.green,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    Text(ratingLabel(stats)),
                  ],
                ),
        ),
      ),
    );
  }
}
