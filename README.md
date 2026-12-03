<p align="center">
  <img src="assets/icon/app_icon.png" width="96" height="96" alt="ParcelGo app icon">
</p>

<h1 align="center">ParcelGo</h1>

<p align="center">Same-city parcel delivery for customers and riders in Pakistan.</p>

<p align="center">
  <a href="https://github.com/mhamzafaisal/Parcel_go/releases/tag/v1.0.0">Download for Android</a>
  ·
  <a href="#screenshots">Screenshots</a>
  ·
  <a href="#run-from-source">Run from source</a>
</p>

<p align="center">
  <a href="https://github.com/mhamzafaisal/Parcel_go/actions/workflows/flutter.yml">
    <img src="https://github.com/mhamzafaisal/Parcel_go/actions/workflows/flutter.yml/badge.svg?branch=main" alt="Flutter CI status">
  </a>
</p>

## Screenshots

Screens captured from the app with sample delivery data. Select any image to view it at full size.

| Customer home | Live tracking | Rider dashboard |
| :---: | :---: | :---: |
| <a href="docs/screenshots/customer-home.png"><img src="docs/screenshots/customer-home.png" width="212" alt="Customer dashboard with booking, tracking, and recent shipments"></a> | <a href="docs/screenshots/live-tracking.png"><img src="docs/screenshots/live-tracking.png" width="212" alt="Shipment tracking map with the rider, pickup, and drop-off markers"></a> | <a href="docs/screenshots/rider-home.png"><img src="docs/screenshots/rider-home.png" width="212" alt="Online rider dashboard with nearby parcel jobs"></a> |

<details>
<summary>Getting started</summary>

| Welcome | Sign in | Verify email |
| :---: | :---: | :---: |
| <a href="docs/screenshots/welcome.png"><img src="docs/screenshots/welcome.png" width="212" alt="ParcelGo onboarding screen"></a> | <a href="docs/screenshots/sign-in.png"><img src="docs/screenshots/sign-in.png" width="212" alt="Email and password sign-in screen"></a> | <a href="docs/screenshots/verify-email.png"><img src="docs/screenshots/verify-email.png" width="212" alt="Email verification instructions and resend option"></a> |

</details>

<details>
<summary>Customer booking, orders, and account</summary>

| Pickup location | Parcel details | Fare estimate |
| :---: | :---: | :---: |
| <a href="docs/screenshots/pickup-location.png"><img src="docs/screenshots/pickup-location.png" width="212" alt="Map picker with an address search and a selected pickup point"></a> | <a href="docs/screenshots/parcel-details.png"><img src="docs/screenshots/parcel-details.png" width="212" alt="Parcel category, size, weight, and recipient details form"></a> | <a href="docs/screenshots/fare-estimate.png"><img src="docs/screenshots/fare-estimate.png" width="212" alt="Shipment summary with delivery speed and an itemized fare"></a> |

| Cash payment | Booking confirmation | Order history |
| :---: | :---: | :---: |
| <a href="docs/screenshots/cash-payment.png"><img src="docs/screenshots/cash-payment.png" width="212" alt="Payment screen with a choice of sender or recipient paying"></a> | <a href="docs/screenshots/booking-confirmed.png"><img src="docs/screenshots/booking-confirmed.png" width="212" alt="Confirmation with a sample tracking ID and delivery code"></a> | <a href="docs/screenshots/order-history.png"><img src="docs/screenshots/order-history.png" width="212" alt="Customer orders with status filters"></a> |

| Notifications | Customer profile | Delivery rating |
| :---: | :---: | :---: |
| <a href="docs/screenshots/notifications.png"><img src="docs/screenshots/notifications.png" width="212" alt="Notifications for recent shipment status changes"></a> | <a href="docs/screenshots/customer-profile.png"><img src="docs/screenshots/customer-profile.png" width="212" alt="Customer profile with account settings and saved addresses"></a> | <a href="docs/screenshots/rate-delivery.png"><img src="docs/screenshots/rate-delivery.png" width="212" alt="Post-delivery rating and comment form"></a> |

</details>

<details>
<summary>Rider jobs, handover, and earnings</summary>

| Job request | Active delivery | Parcel handover |
| :---: | :---: | :---: |
| <a href="docs/screenshots/rider-job.png"><img src="docs/screenshots/rider-job.png" width="212" alt="Nearby job request with route, pickup distance, and rider earnings"></a> | <a href="docs/screenshots/rider-delivery.png"><img src="docs/screenshots/rider-delivery.png" width="212" alt="Rider map and delivery progress for an active job"></a> | <a href="docs/screenshots/rider-handover.png"><img src="docs/screenshots/rider-handover.png" width="212" alt="Rider form for the delivery code, cash collection, and optional photo"></a> |

| Earnings | Rider profile |
| :---: | :---: |
| <a href="docs/screenshots/rider-earnings.png"><img src="docs/screenshots/rider-earnings.png" width="212" alt="Rider earnings, cash summary, and delivery history"></a> | <a href="docs/screenshots/rider-profile.png"><img src="docs/screenshots/rider-profile.png" width="212" alt="Rider account with statistics and customer ratings"></a> |

</details>

Map data © OpenStreetMap contributors. [Map attribution and license](https://www.openstreetmap.org/copyright)

## Delivery workflow

1. **Book.** Customers choose pickup and drop-off locations by address, GPS, or map pin. They select standard or express delivery and review the fare in PKR and estimated delivery time before confirming.
2. **Accept.** Online riders see nearby jobs and can accept a booking. The app provides pickup and drop-off details so riders can navigate to each stop.
3. **Track.** Riders update the shipment status and share their live location during delivery. Customers can see the rider on a map, receive in-app updates, and revisit past shipments.
4. **Hand over.** The recipient gives the rider a six-digit delivery code. The rider can attach a proof-of-delivery photo, and the customer can rate the rider afterward.

The sender can pay the rider in cash at pickup, or the recipient can pay at delivery. Riders can review earnings and cash collected.

## Run from source

Install Flutter with Dart 3.13.7 or a later 3.x version. For Android, set up the Android SDK and connect a device or start an emulator. For web, install Chrome. [Flutter installation guide](https://docs.flutter.dev/install)

```sh
git clone https://github.com/mhamzafaisal/Parcel_go.git
cd Parcel_go
flutter pub get
```

Run `flutter run` on a connected Android device or emulator, or run `flutter run -d chrome` for web.

### Use your own Firebase project

The checked-in configuration points to ParcelGo's Firebase project. To use a separate backend, enable the **Email/Password** provider in Firebase Authentication and create a default Cloud Firestore database in your project. Install the Firebase and FlutterFire CLIs, then sign in with `firebase login`. [FlutterFire setup guide](https://firebase.google.com/docs/flutter/setup)

From the repository root, replace `YOUR_PROJECT_ID` with your Firebase project ID and run the following commands for Android and web.

```sh
flutterfire configure --project=YOUR_PROJECT_ID --platforms=android,web
firebase deploy --only firestore:rules --project YOUR_PROJECT_ID
```

New users verify their email before completing their profile. After opening the link sent by Firebase Authentication, return to the app and select **I have verified**. Use **Resend email** to request another link.

### Rider approval admin

1. In Firebase Console, create an Email/Password user under **Authentication → Users**, then copy the user's UID.
2. In the default Cloud Firestore database, create a document in the `admins` collection with that UID as its document ID. Set the Boolean field `active` to `true`.
3. Sign in with the admin account and verify its email. The app opens **Rider approvals**, where the admin can review pending documents and approve or reject each application.

Riders upload five photos and their vehicle details after registration. Approval enables online availability and shares the reviewed name and passport-size photo with customers. Customers see the rider's rating on the tracking screen.

## Codebase

The app uses Flutter and Dart, Riverpod for state management, and GoRouter for navigation. Firebase Authentication handles sign-in, and Cloud Firestore stores shipments and streams delivery updates. Maps use `flutter_map` with OpenStreetMap tiles, Nominatim for address search, and Geolocator for device location.

| Path | Contents |
| --- | --- |
| [`lib/app/`](lib/app/) | Routing, theme, and app-wide state |
| [`lib/features/`](lib/features/) | Customer, rider, account, and notification screens |
| [`lib/data/`](lib/data/) | Models, repositories, and services for pricing, job matching, and tracking |
| [`lib/core/`](lib/core/) | Shared widgets and utilities |
| [`test/`](test/) | Flutter unit and widget tests |

## Development checks

```sh
flutter analyze --no-fatal-infos
flutter test
```
