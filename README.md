<p align="center">
  <img src="assets/icon/app_icon.png" width="96" height="96" alt="ParcelGo app icon">
</p>

<h1 align="center">ParcelGo</h1>

<p align="center">Same-city parcel delivery for customers and riders in Pakistan.</p>

<p align="center">
  <a href="https://github.com/mhamzafaisal/Parcel_go/releases/tag/v1.0.0">Download for Android</a>
  ·
  <a href="#run-from-source">Run from source</a>
</p>

<p align="center">
  <a href="https://github.com/mhamzafaisal/Parcel_go/actions/workflows/flutter.yml">
    <img src="https://github.com/mhamzafaisal/Parcel_go/actions/workflows/flutter.yml/badge.svg?branch=main" alt="Flutter CI status">
  </a>
</p>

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
