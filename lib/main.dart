import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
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

  // Initialize Local Notifications & FCM
  await NotificationService().initialize();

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

class AttendanceSystemApp extends StatelessWidget {
  const AttendanceSystemApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
    );
  }
}
