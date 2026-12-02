import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/app_scaffold_with_nav.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/location/presentation/gps_verification_screen.dart';
import '../../features/breaks/presentation/tea_break_screen.dart';
import '../../features/office_work/presentation/office_work_form_screen.dart';
import '../../features/office_work/presentation/active_office_work_screen.dart';
import '../../features/calendar/presentation/attendance_calendar_screen.dart';
import '../../features/calendar/presentation/attendance_day_details_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/leave/presentation/leave_application_screen.dart';
import '../../features/leave/presentation/my_leave_requests_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/activity/presentation/activity_timeline_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    // 1. Splash Screen
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),

    // 2. Login Screen
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),

    // 3. Forgot Password Screen
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),

    // 4. Shell Route with Persistent 5-tab Bottom Navigation
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) =>
          AppScaffoldWithNav(path: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/home',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: HomeScreen()),
        ),
        GoRoute(
          path: '/calendar',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: AttendanceCalendarScreen()),
        ),
        GoRoute(
          path: '/reports',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: ReportsScreen()),
        ),
        GoRoute(
          path: '/leave-requests',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: MyLeaveRequestsScreen()),
        ),
        GoRoute(
          path: '/profile',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: ProfileScreen()),
        ),
      ],
    ),

    // 5. Standalone Screen Routes (Full Screen with back button)
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/gps-verification',
      builder: (context, state) => const GpsVerificationScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/tea-break',
      builder: (context, state) => const TeaBreakScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/office-work-form',
      builder: (context, state) => const OfficeWorkFormScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/active-office-work',
      builder: (context, state) => const ActiveOfficeWorkScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/attendance-details',
      builder: (context, state) => const AttendanceDayDetailsScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/apply-leave',
      builder: (context, state) => const LeaveApplicationScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/edit-profile',
      builder: (context, state) => const EditProfileScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/activity-timeline',
      builder: (context, state) => const ActivityTimelineScreen(),
    ),
  ],
);
