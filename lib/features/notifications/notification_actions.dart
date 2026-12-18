import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../data/models/app_notification.dart';
import '../../data/repositories/notification_repository.dart';

/// Notification kholna: padha hua nishan lagao aur sahi screen par jao
void openNotification(WidgetRef ref, AppNotification n) {
  if (!n.read) {
    ref
        .read(notificationRepositoryProvider)
        .markRead(n.id)
        .catchError((Object e) => debugPrint('Mark read failed: $e'));
  }
  final router = ref.read(routerProvider);
  switch (n.kind) {
    case 'rating':
      router.go('/rider-profile');
    case 'offer_accepted':
      router.push('/rider-delivery');
    case 'booking_cancelled':
      router.go('/rider-home');
    case 'new_offer':
    default:
      router.push('/track/${n.shipmentId}');
  }
}
