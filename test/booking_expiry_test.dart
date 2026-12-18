import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/data/services/booking_expiry.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12);

  test('old bookings without expiresAt never expire', () {
    expect(isExpired(null, now), isFalse);
    expect(remaining(null, now), isNull);
  });

  test('a booking is expired at and after its deadline', () {
    expect(isExpired(now, now), isTrue);
    expect(isExpired(now.subtract(const Duration(seconds: 1)), now), isTrue);
    expect(remaining(now, now), Duration.zero);
    expect(
      remaining(now.subtract(const Duration(seconds: 1)), now),
      Duration.zero,
    );
  });

  test('remaining time counts down before the deadline', () {
    expect(
      remaining(now.add(const Duration(minutes: 4, seconds: 30)), now),
      const Duration(minutes: 4, seconds: 30),
    );
    expect(isExpired(now.add(const Duration(milliseconds: 1)), now), isFalse);
  });

  test('only two extensions are allowed', () {
    expect(canExtend(0), isTrue);
    expect(canExtend(1), isTrue);
    expect(canExtend(2), isFalse);
    expect(canExtend(3), isFalse);
  });

  test('customer can cancel created or assigned bookings before pickup', () {
    expect(canCancel('created', null), isTrue);
    expect(canCancel('created', 'rider-1'), isFalse);
    expect(canCancel('assigned', 'rider-1'), isTrue);
    expect(canCancel('assigned', null), isFalse);
    expect(canCancel('picked_up', 'rider-1'), isFalse);
    expect(canCancel('in_transit', 'rider-1'), isFalse);
    expect(canCancel('delivered', 'rider-1'), isFalse);
    expect(canCancel('cancelled', null), isFalse);
  });
}
