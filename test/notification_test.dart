import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/data/models/app_notification.dart';
import 'package:parcel_go/data/models/shipment.dart';

void main() {
  test('status titles match the wording the rules expect', () {
    expect(statusNotificationTitle(ShipmentStatus.assigned), 'Rider assigned');
    expect(
      statusNotificationTitle(ShipmentStatus.pickedUp),
      'Parcel picked up',
    );
    expect(
      statusNotificationTitle(ShipmentStatus.inTransit),
      'Parcel on the way',
    );
    expect(
      statusNotificationTitle(ShipmentStatus.delivered),
      'Parcel delivered',
    );
  });

  test('status notification has a fixed id, body and recipient', () {
    expect(
      statusNotificationId('PGABC2345', ShipmentStatus.pickedUp),
      'PGABC2345_picked_up',
    );
    final data = statusNotificationData(
      userId: 'customer1',
      shipmentId: 'PGABC2345',
      status: ShipmentStatus.pickedUp,
    );
    expect(data['userId'], 'customer1');
    expect(data['kind'], 'picked_up');
    expect(data['title'], 'Parcel picked up');
    expect(data['body'], 'Tracking ID PGABC2345');
    expect(data['read'], false);
  });

  test('rating notification goes to the rider with fixed text', () {
    expect(ratingNotificationId('PGABC2345'), 'PGABC2345_rating');
    final data = ratingNotificationData(
      userId: 'rider1',
      shipmentId: 'PGABC2345',
    );
    expect(data['userId'], 'rider1');
    expect(data['kind'], 'rating');
    expect(data['title'], 'New rating');
    expect(data['body'], 'You received a new rating');
  });

  test('offer accepted notification has a fixed id, text and recipient', () {
    expect(
      offerAcceptedNotificationId('PGABC2345'),
      'PGABC2345_offer_accepted',
    );
    final data = offerAcceptedNotificationData(
      userId: 'rider1',
      shipmentId: 'PGABC2345',
    );
    expect(data['userId'], 'rider1');
    expect(data['kind'], 'offer_accepted');
    expect(data['title'], 'Offer accepted');
    expect(data['body'], 'Your offer was accepted');
    expect(data['shipmentId'], 'PGABC2345');
    expect(data['read'], false);
  });

  test('new offer notification goes to the customer with fixed text', () {
    expect(
      newOfferNotificationId('PGABC2345', 'rider1'),
      'PGABC2345_offer_rider1',
    );
    final data = newOfferNotificationData(
      userId: 'customer1',
      shipmentId: 'PGABC2345',
    );
    expect(data['userId'], 'customer1');
    expect(data['kind'], 'new_offer');
    expect(data['title'], 'New offer');
    expect(data['body'], 'New offer received');
    expect(data['shipmentId'], 'PGABC2345');
    expect(data['read'], false);
  });

  test('booking cancelled notification goes to the rider with fixed text', () {
    expect(bookingCancelledNotificationId('PGABC2345'), 'PGABC2345_cancelled');
    final data = bookingCancelledNotificationData(
      userId: 'rider1',
      shipmentId: 'PGABC2345',
    );
    expect(data['userId'], 'rider1');
    expect(data['kind'], 'booking_cancelled');
    expect(data['title'], 'Booking cancelled');
    expect(data['body'], 'Tracking ID PGABC2345');
    expect(data['shipmentId'], 'PGABC2345');
    expect(data['read'], false);
  });
}
