import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../core/network/api_client.dart';
import '../domain/app_notification.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    debugPrint('[FCM] Background message received: ${message.messageId}');
  } catch (e) {
    debugPrint('[FCM] Background handler error: $e');
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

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
  bool _fcmInitialized = false;
  String? _fcmToken;
  String? _activeEmployeeId;
  String? _activeOfficeId;
  String? _pendingRoute;
  void Function(String route)? _onRouteTap;

  String? get fcmToken => _fcmToken;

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

  Future<void> initialize() async {
    if (!_isInitialized) {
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

        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.createNotificationChannel(_defaultChannel);
        await androidPlugin?.requestNotificationsPermission();

        _isInitialized = true;
        debugPrint('[NotificationService] Local notifications initialized.');
      } catch (e) {
        debugPrint('[NotificationService] Initialization error: $e');
      }
    }

    await _initializeFcm();
  }

  Future<void> _initializeFcm() async {
    if (_fcmInitialized) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      messaging.onRegistered.listen((newToken) {
        _fcmToken = newToken;
        debugPrint('[NotificationService] FCM Token: $newToken');
        if (_activeEmployeeId != null) {
          _registerTokenWithBackend(_activeEmployeeId!, _activeOfficeId);
        }
      });
      await messaging.register();
      try {
        await messaging.subscribeToTopic('all_employees');
      } catch (_) {}

      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        debugPrint(
          '[NotificationService] Notification opened app: ${message.messageId}',
        );
        final route = _resolveRoute(message.data);
        _onRouteTap?.call(route);
      });

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        debugPrint(
          '[NotificationService] Launched from notification: ${initialMessage.messageId}',
        );
        _pendingRoute = _resolveRoute(initialMessage.data);
      }

      _fcmInitialized = true;
    } catch (e) {
      debugPrint('[NotificationService] FCM initialization skipped/error: $e');
    }
  }

  String _sanitizeTopic(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9\-_.~%]'), '_');

  Future<void> syncFcmContext({
    required String employeeId,
    String? officeId,
  }) async {
    if (employeeId.isEmpty) return;
    _activeEmployeeId = employeeId;
    _activeOfficeId = officeId;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic('all_employees');
      await messaging.subscribeToTopic(
        'employee_${_sanitizeTopic(employeeId)}',
      );
      if (officeId != null && officeId.isNotEmpty) {
        await messaging.subscribeToTopic('office_${_sanitizeTopic(officeId)}');
      }
    } catch (e) {
      debugPrint('[NotificationService] Topic subscription skipped/error: $e');
    }

    await _registerTokenWithBackend(employeeId, officeId);
  }

  Future<void> clearFcmContext() async {
    final empId = _activeEmployeeId;
    final officeId = _activeOfficeId;
    _activeEmployeeId = null;
    _activeOfficeId = null;

    try {
      final messaging = FirebaseMessaging.instance;
      if (empId != null && empId.isNotEmpty) {
        await messaging.unsubscribeFromTopic(
          'employee_${_sanitizeTopic(empId)}',
        );
      }
      if (officeId != null && officeId.isNotEmpty) {
        await messaging.unsubscribeFromTopic(
          'office_${_sanitizeTopic(officeId)}',
        );
      }
    } catch (e) {
      debugPrint('[NotificationService] Topic unsubscribe skipped/error: $e');
    }
  }

  Future<void> _registerTokenWithBackend(
    String employeeId,
    String? officeId,
  ) async {
    final token = _fcmToken;
    if (!ApiConfig.isConfigured || token == null || token.isEmpty) return;
    try {
      await ApiClient().post(
        '/notifications/register-token',
        body: {
          'fcm_token': token,
          'platform': 'android',
          'emp_id': employeeId,
          if (officeId != null && officeId.isNotEmpty) 'office_id': officeId,
        },
      );
    } catch (e) {
      debugPrint('[NotificationService] Token registration notice: $e');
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
        type.contains('office_work_rejected')) {
      return '/calendar';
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

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    final title =
        notification?.title ??
        message.data['title']?.toString() ??
        'Attendance Tracker';
    final body =
        notification?.body ?? message.data['body']?.toString() ?? '';

    if (title.isEmpty && body.isEmpty) return;

    await showNotification(
      title: title,
      message: body,
      notificationType:
          message.data['type']?.toString() ?? 'push_notification',
      metadata: message.data.isEmpty ? null : message.data,
    );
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
        id: DateTime.now().millisecond,
        title: title,
        body: message,
        notificationDetails: notificationDetails,
        payload: jsonEncode({
          'type': notificationType,
          if (metadata != null) ...metadata,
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
