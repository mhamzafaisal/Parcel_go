import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/models/shipment.dart';
import '../../data/services/booking_expiry.dart';
import '../utils/format.dart';
import 'app_card.dart';
import 'status_chip.dart';

class ShipmentCard extends StatelessWidget {
  final Shipment shipment;
  final VoidCallback? onCancel;
  final bool cancelLoading;
  const ShipmentCard({
    super.key,
    required this.shipment,
    this.onCancel,
    this.cancelLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final expired =
        shipment.status == ShipmentStatus.created &&
        isExpired(shipment.expiresAt, DateTime.now());
    return AppCard(
      onTap: () => context.push('/track/${shipment.id}'),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: Color(0x1F4F7F36),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.inventory_2_outlined, color: AppColors.green),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shipment.trackingId,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(height: 2),
                    Text(
                      '${shipment.pickupAddress} \u2192 ${shipment.dropAddress}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    SizedBox(height: 2),
                    Text(
                      formatDateTime(shipment.createdAt),
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusChip(status: shipment.status, expired: expired),
                  SizedBox(height: 6),
                  Text(
                    shipment.fareOffersEnabled &&
                            shipment.status == ShipmentStatus.created
                        ? 'Fare offers'
                        : formatRs(shipment.price.round()),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ],
          ),
          if (onCancel != null) ...[
            SizedBox(height: 8),
            Divider(height: 1, color: context.line),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: cancelLoading ? null : onCancel,
                icon: cancelLoading
                    ? SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.danger,
                        ),
                      )
                    : Icon(Icons.cancel_outlined, size: 18),
                label: Text(cancelLoading ? 'Cancelling...' : 'Cancel'),
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
