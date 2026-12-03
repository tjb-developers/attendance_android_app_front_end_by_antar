import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../domain/app_notification.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static int _nextNotificationId = 1;

  static const AndroidNotificationChannel _defaultChannel =
      AndroidNotificationChannel(
        'attendance_system_channel',
        'Attendance Tracker Notifications',
        description:
            'Notifications for attendance status, breaks, and official duties',
        importance: Importance.high,
      );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  String? _pendingRoute;
  void Function(String route)? _onRouteTap;

  void setNavigationHandler(void Function(String route) handler) {
    _onRouteTap = handler;
  }

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  final List<AppNotification> _inMemoryNotifications = [];

  List<AppNotification> get notifications =>
      List.unmodifiable(_inMemoryNotifications);

  Future<void> initialize({bool requestPermission = true}) async {
    if (_isInitialized) return;
    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) {
          debugPrint(
            '[NotificationService] Notification tapped: ${details.payload}',
          );
          _handleLocalNotificationTap(details.payload);
        },
      );

      final launchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        final payload = launchDetails?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          try {
            final decoded = jsonDecode(payload);
            if (decoded is Map<String, dynamic>) {
              _pendingRoute = _resolveRoute(decoded);
            }
          } catch (_) {}
        }
      }

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(_defaultChannel);
      if (requestPermission) {
        await androidPlugin?.requestNotificationsPermission();
      }

      _isInitialized = true;
      debugPrint('[NotificationService] Local notifications initialized.');
    } catch (e) {
      debugPrint('[NotificationService] Initialization error: $e');
    }
  }

  void _handleLocalNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) {
      _onRouteTap?.call('/notifications');
      return;
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        _onRouteTap?.call(_resolveRoute(decoded));
        return;
      }
    } catch (_) {}
    _onRouteTap?.call('/notifications');
  }

  String _resolveRoute(Map<String, dynamic> data) {
    final explicit = data['route']?.toString().trim();
    if (explicit != null && explicit.startsWith('/')) {
      return explicit;
    }
    final type =
        (data['type'] ?? data['notification_type'] ?? data['category'] ?? '')
            .toString()
            .toLowerCase();

    if (type.contains('announcement') || type.contains('notice')) {
      return '/notifications';
    }
    if (type.contains('leave')) {
      return '/leave-requests';
    }
    if (type.contains('roster') ||
        type.contains('shift') ||
        type.contains('schedule') ||
        type.contains('calendar') ||
        type.contains('overtime') ||
        type.contains('office_work_approved') ||
        type.contains('office_work_rejected') ||
        type.contains('office_visit')) {
      return '/notifications';
    }
    if (type.contains('break')) {
      return '/tea-break';
    }
    if (type.contains('checked_in') ||
        type.contains('checked_out') ||
        type.contains('office_work')) {
      return '/home';
    }
    return '/notifications';
  }

  Future<void> showNotification({
    required String title,
    required String message,
    required String notificationType,
    Map<String, dynamic>? metadata,
  }) async {
    final newNotif = AppNotification(
      id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
      employeeId: '',
      title: title,
      message: message,
      notificationType: notificationType,
      isRead: false,
      createdAt: DateTime.now(),
      metadata: metadata,
    );

    _inMemoryNotifications.insert(0, newNotif);

    if (!_isInitialized) return;

    try {
      const androidDetails = AndroidNotificationDetails(
        'attendance_system_channel',
        'Attendance Tracker Notifications',
        channelDescription:
            'Notifications for attendance status, breaks, and official duties',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      );

      const notificationDetails = NotificationDetails(android: androidDetails);

      await _localNotifications.show(
        id: _nextNotificationId++,
        title: title,
        body: message,
        notificationDetails: notificationDetails,
        payload: jsonEncode({
          'type': notificationType,
          ...?metadata,
        }),
      );
    } catch (e) {
      debugPrint('[NotificationService] Show notification error: $e');
    }
  }

  // Pre-configured notification dispatchers

  Future<void> notifyCheckedIn() async {
    await showNotification(
      title: 'Checked In Successfully',
      message: 'Your working timer has started. Welcome to your shift!',
      notificationType: 'checked_in',
    );
  }

  Future<void> notifyCheckedOut({
    required String workingHours,
    required String breakHours,
  }) async {
    await showNotification(
      title: 'Checked Out',
      message:
          'Attendance completed. Total Working: $workingHours, Total Break: $breakHours.',
      notificationType: 'checked_out',
    );
  }

  Future<void> notifyAutoBreakStarted() async {
    await showNotification(
      title: 'Automatic Break Started',
      message: 'You exited the office area. Break timer is now active.',
      notificationType: 'auto_break_started',
    );
  }

  Future<void> notifyAutoBreakEnded() async {
    await showNotification(
      title: 'Welcome Back to Office',
      message: 'Break ended automatically. Working timer resumed.',
      notificationType: 'auto_break_ended',
    );
  }

  Future<void> notifyBreakAllowanceReached() async {
    await showNotification(
      title: 'Break Allowance Reached',
      message: 'You have used your 60-minute daily standard break allowance.',
      notificationType: 'break_allowance_reached',
    );
  }

  Future<void> notifyExcessBreakRecorded(int minutes) async {
    await showNotification(
      title: 'Excess Break Recorded',
      message:
          'Your total break duration today is $minutes minutes, which exceeds standard allowance.',
      notificationType: 'excess_break',
    );
  }

  Future<void> notifyOfficeWorkApproved() async {
    await showNotification(
      title: 'Field Work Approved',
      message: 'Your office administrator approved your field work hours.',
      notificationType: 'office_work_approved',
    );
  }

  Future<void> notifyOfficeWorkRejected() async {
    await showNotification(
      title: 'Field Work Rejected',
      message: 'Your office administrator rejected this entry. Its duration is excluded from confirmed working hours.',
      notificationType: 'office_work_rejected',
    );
  }

  Future<void> notifyLeaveApproved() async {
    await showNotification(
      title: 'Leave Approved',
      message: 'Your leave application has been approved.',
      notificationType: 'leave_approved',
    );
  }

  Future<void> notifyLeaveRejected() async {
    await showNotification(
      title: 'Leave Request Rejected',
      message: 'Your leave application was rejected by administrator.',
      notificationType: 'leave_rejected',
    );
  }

  void markAllAsRead() {
    for (int i = 0; i < _inMemoryNotifications.length; i++) {
      _inMemoryNotifications[i] = _inMemoryNotifications[i].copyWith(
        isRead: true,
      );
    }
  }
}
