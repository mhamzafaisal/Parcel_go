# ParcelGo

<img src="assets/icon/app_icon.png" alt="ParcelGo app icon" width="96">

ParcelGo is a Flutter app for local parcel delivery in Pakistan. Customers can book a pickup and follow the delivery on a map. Riders can accept nearby jobs and manage each delivery from pickup to handover.

## Download

[Download the Android APK from the v1.0.0 release](https://github.com/mhamzafaisal/Parcel_go/releases/tag/v1.0.0)

## Features

### For customers

- Choose pickup and drop-off points using address search, GPS, or a map pin.
- Get a fare estimate in PKR and a delivery estimate for standard or express service. Choose whether the sender or receiver pays the rider in cash.
- Follow the rider's live location during delivery, receive in-app updates, and view past shipments.
- Share a six-digit handover code with the recipient and rate the rider after delivery.

### For riders

- Go online to see nearby parcels and accept a delivery job.
- Navigate to pickup and drop-off locations, update delivery status, and share live location during the job.
- Verify the handover code, attach an optional proof photo, and review earnings and cash collected.

## Run locally

Install Flutter with Dart 3.13.7 or a later 3.x version. For Android, set up the Android SDK and connect a device or start an emulator. [Flutter installation guide](https://docs.flutter.dev/install)

```sh
git clone https://github.com/mhamzafaisal/Parcel_go.git
cd Parcel_go
flutter pub get
flutter run
```

To run in Chrome, use `flutter run -d chrome`.

### Firebase setup

The repository includes Firebase configuration for ParcelGo. To use your own backend, configure the app for your Firebase project with FlutterFire, enable **Email/Password** in Firebase Authentication, and create a Cloud Firestore database. [FlutterFire setup guide](https://firebase.google.com/docs/flutter/setup)

With the Firebase CLI, deploy the rules to your project from the repository root.

```sh
firebase deploy --only firestore:rules --project YOUR_FIREBASE_PROJECT_ID
```

After signing up, open the verification link from Firebase Authentication, then return to ParcelGo and tap **I have verified** to finish setting up your profile. Use **Resend email** to request another link. [Firebase email limits](https://firebase.google.com/docs/auth/limits#email_sending_limits)

## Tech stack

- **App** — Flutter and Dart, with Riverpod for state and GoRouter for navigation.
- **Backend** — Firebase Authentication for sign-in and Cloud Firestore for shipments, rider locations, and other app data.
- **Maps** — `flutter_map` with OpenStreetMap tiles, Nominatim address search, and Geolocator for device location.

## Development checks

```sh
flutter analyze --no-fatal-infos
flutter test
```
