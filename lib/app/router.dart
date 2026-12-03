import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/main_shell.dart';
import '../data/models/app_user.dart';
import '../data/models/rider_application.dart';
import '../data/repositories/user_repository.dart';
import '../features/admin/admin_riders_screen.dart';
import '../features/auth/account_deletion_provider.dart';
import '../features/auth/auth_providers.dart';
import '../features/auth/email_verified_provider.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/onboarding_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/customer/history/history_screen.dart';
import '../features/customer/home/home_screen.dart';
import '../features/profile/change_password_screen.dart';
import '../features/profile/delete_account_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/rider/home/rider_home_screen.dart';
import '../features/customer/create_shipment/current_location_screen.dart';
import '../features/customer/create_shipment/create_shipment_screen.dart';
import '../features/customer/create_shipment/location_picker_screen.dart';
import '../features/customer/create_shipment/parcel_details_screen.dart';
import '../features/customer/create_shipment/shipment_summary_screen.dart';
import '../features/customer/create_shipment/booking_confirmed_screen.dart';
import '../features/customer/create_shipment/payment_screen.dart';
import '../core/widgets/rider_shell.dart';
import '../features/rider/earnings/rider_earnings_screen.dart';
import '../features/rider/profile/rider_profile_screen.dart';
import '../features/rider/verification/rider_documents_screen.dart';
import '../features/rider/verification/rider_verification_providers.dart';
import '../data/services/job_matching.dart';
import '../features/rider/jobs/job_request_screen.dart';
import '../features/rider/delivery/delivery_screen.dart';
import '../features/rider/delivery/handover_screen.dart';
import '../features/customer/tracking/tracking_screen.dart';
import '../features/customer/tracking/rating_screen.dart';
import '../features/notifications/notifications_screen.dart';

/// Login ya profile badalte hi router ko dobara check karwata hai
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authStateProvider, (prev, next) => notifyListeners());
    ref.listen(appUserProvider, (prev, next) => notifyListeners());
    ref.listen(emailVerifiedProvider, (prev, next) => notifyListeners());
    ref.listen(adminAccessProvider, (prev, next) => notifyListeners());
    ref.listen(deletionInProgressProvider, (prev, next) => notifyListeners());
    ref.listen(
      pendingAccountDeletionProvider,
      (prev, next) => notifyListeners(),
    );
  }
}

const _publicRoutes = ['/splash', '/onboarding', '/login', '/signup'];
const _authFlowRoutes = ['/login', '/signup', '/verify-email', '/register'];

const _customerOnlyRoutes = [
  '/home',
  '/history',
  '/profile',
  '/create-shipment',
  '/pick-location',
  '/parcel-details',
  '/shipment-summary',
  '/payment',
  '/booking-confirmed',
];

String? _redirect(Ref ref, String loc) {
  final auth = ref.read(authStateProvider);
  final profileAsync = ref.read(appUserProvider);
  final atSplash = loc == '/splash';

  // 1. Firebase abhi check kar raha hai ke login hai ya nahi
  if (auth.isLoading) return atSplash ? null : '/splash';

  // 2. Logged out ya purana phone-only session
  final firebaseUser = auth.value;
  if (firebaseUser == null || firebaseUser.email == null) {
    return _publicRoutes.contains(loc) ? null : '/login';
  }

  // Keep the deletion screen open while Firestore and Auth finish in order.
  if (ref.read(deletionInProgressProvider)) return null;

  // 3b. Login hai magar email abhi verify nahi hua
  if (!ref.read(emailVerifiedProvider)) {
    return atSplash || loc == '/verify-email' || loc == '/onboarding'
        ? null
        : '/verify-email';
  }

  final adminAccess = ref.read(adminAccessProvider);
  if (adminAccess.asData?.value == true) {
    return loc.startsWith('/admin/') ? null : '/admin/riders';
  }
  if (atSplash || loc == '/onboarding') return null;
  if (adminAccess.isLoading && profileAsync.value == null) return '/splash';

  // 4. Profile load ho raha hai
  if (profileAsync.isLoading) {
    return _authFlowRoutes.contains(loc) ? null : '/splash';
  }

  // 5. Profile load nahi ho saka (network wagera): abhi kuch nahi karte
  if (profileAsync.hasError) {
    return loc.startsWith('/admin/') ? '/splash' : null;
  }

  // 6. Login hai magar profile nahi bani
  final profile = profileAsync.value;
  if (profile == null) {
    final pendingDeletion = ref.read(pendingAccountDeletionProvider);
    if (pendingDeletion.value == firebaseUser.uid) {
      return loc == '/delete-account' ? null : '/delete-account';
    }
    if (pendingDeletion.isLoading) return '/splash';
    return loc == '/register' ? null : '/register';
  }

  // 7. Role ke hisaab se
  final home = UserRepository.homeRouteFor(profile);
  if (loc == '/register' && profile.role == UserRole.rider) {
    return '/rider-documents';
  }
  if (loc.startsWith('/admin/')) return home;
  if (_authFlowRoutes.contains(loc)) return home;

  if (profile.role == UserRole.customer && loc.startsWith('/rider')) {
    return home;
  }
  if (profile.role == UserRole.rider &&
      (_customerOnlyRoutes.contains(loc) ||
          loc.startsWith('/track/') ||
          loc.startsWith('/rate/'))) {
    return home;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => _redirect(ref, state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => SplashScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/rider-documents',
        builder: (context, state) => const RiderDocumentsScreen(),
      ),
      GoRoute(
        path: '/admin/riders',
        builder: (context, state) => const AdminRidersScreen(),
        routes: [
          GoRoute(
            path: 'review',
            redirect: (context, state) =>
                state.extra is RiderApplication ? null : '/admin/riders',
            builder: (context, state) => AdminRiderReviewScreen(
              application: state.extra as RiderApplication,
            ),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            RiderShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rider-home',
                builder: (context, state) => RiderHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rider-earnings',
                builder: (context, state) => RiderEarningsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rider-profile',
                builder: (context, state) => RiderProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/map-test',
        builder: (context, state) => CurrentLocationScreen(),
      ),
      GoRoute(
        path: '/rider-job-request',
        redirect: (context, state) =>
            state.extra is NearbyJob ? null : '/rider-home',
        builder: (context, state) =>
            JobRequestScreen(nearby: state.extra as NearbyJob),
      ),
      GoRoute(
        path: '/rider-delivery',
        builder: (context, state) => DeliveryScreen(),
      ),
      GoRoute(
        path: '/rider-handover',
        builder: (context, state) => HandoverScreen(),
      ),
      GoRoute(
        path: '/track/:id',
        builder: (context, state) =>
            TrackingScreen(shipmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/rate/:id',
        builder: (context, state) =>
            RatingScreen(shipmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => NotificationsScreen(),
      ),
      GoRoute(
        path: '/edit-profile',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/delete-account',
        builder: (context, state) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: '/create-shipment',
        builder: (context, state) => CreateShipmentScreen(),
      ),
      GoRoute(
        path: '/pick-location',
        builder: (context, state) {
          final args = state.extra;
          return LocationPickerScreen(
            args: args is PickerArgs
                ? args
                : PickerArgs(title: 'Choose location'),
          );
        },
      ),
      GoRoute(
        path: '/parcel-details',
        builder: (context, state) => ParcelDetailsScreen(),
      ),
      GoRoute(
        path: '/shipment-summary',
        builder: (context, state) => ShipmentSummaryScreen(),
      ),
      GoRoute(path: '/payment', builder: (context, state) => PaymentScreen()),
      GoRoute(
        path: '/booking-confirmed',
        redirect: (context, state) =>
            state.extra is BookingConfirmation ? null : '/home',
        builder: (context, state) =>
            BookingConfirmedScreen(data: state.extra as BookingConfirmation),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (context, state) => HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (context, state) => HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
