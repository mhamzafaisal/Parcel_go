const bookingWindow = Duration(minutes: 10);
const maxBookingExtensions = 2;

bool isExpired(DateTime? expiresAt, DateTime now) {
  return expiresAt != null && !expiresAt.isAfter(now);
}

Duration? remaining(DateTime? expiresAt, DateTime now) {
  if (expiresAt == null) return null;
  final left = expiresAt.difference(now);
  return left.isNegative ? Duration.zero : left;
}

bool canExtend(int extensions) => extensions < maxBookingExtensions;

bool canCancel(String status, String? riderId) {
  return status == 'created' && riderId == null ||
      status == 'assigned' && riderId != null;
}
