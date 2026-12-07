import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/notifications/providers/notification_provider.dart';
import 'features/notifications/services/notification_background_sync.dart';
import 'features/notifications/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation to portrait for employee mobile experience
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Initialize Local Notifications & Background Workmanager Sync
  await NotificationService().initialize();
  await NotificationBackgroundSync.initialize();

  const shellRoutes = {
    '/home',
    '/calendar',
    '/reports',
    '/leave-requests',
    '/profile',
  };
  NotificationService().setNavigationHandler((route) {
    if (shellRoutes.contains(route)) {
      appRouter.go(route);
    } else {
      appRouter.push(route);
    }
  });

  // Initialize Backend REST API Client
  await ApiConfig.initialize();

  runApp(
    const ProviderScope(
      child: AttendanceSystemApp(),
    ),
  );
}

class AttendanceSystemApp extends ConsumerStatefulWidget {
  const AttendanceSystemApp({super.key});

  @override
  ConsumerState<AttendanceSystemApp> createState() =>
      _AttendanceSystemAppState();
}

class _AttendanceSystemAppState extends ConsumerState<AttendanceSystemApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final empId = ref.read(authProvider).employee?.id;
      if (empId != null && empId.isNotEmpty) {
        ref.read(notificationProvider.notifier).ensureStreamConnected();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep NotificationNotifier alive at the authenticated app root across all tabs/routes.
    ref.watch(notificationProvider.select((s) => s.unreadCount));
    ref.listen<bool>(authProvider.select((s) => s.isAuthenticated), (
      wasAuthenticated,
      isAuthenticated,
    ) {
      if (wasAuthenticated == true && !isAuthenticated) {
        appRouter.go('/login');
      }
    });
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}
