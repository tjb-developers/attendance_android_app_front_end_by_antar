import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/announcement.dart';
import 'notification_service.dart';

const String _notificationSyncUniqueName = 'attendance_notifications_sync';
const String _notificationSyncTaskName = 'attendanceNotificationsSync';
const String _cachedUserKey = 'attendance_sys_cached_user';

@pragma('vm:entry-point')
void notificationCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await ApiConfig.initialize();
      ApiClient().configureAuthHandlers(
        onUnauthorizedRefresh: AuthRepository().refreshSessionFromSavedCredentials,
      );
      await NotificationService().initialize(requestPermission: false);

      if (!ApiConfig.isConfigured) return true;
      final token = await ApiClient().getAuthToken();
      if (token == null || token.isEmpty) return true;

      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString(_cachedUserKey);
      if (rawUser == null || rawUser.isEmpty) return true;

      final decodedUser = jsonDecode(rawUser);
      if (decodedUser is! Map) return true;
      final employeeId =
          (decodedUser['id'] ??
                  decodedUser['emp_id'] ??
                  decodedUser['user_id'] ??
                  decodedUser['employee_id'] ??
                  '')
              .toString();
      if (employeeId.isEmpty) return true;

      final result = await ApiClient().get(
        '/notifications',
        queryParameters: {'unread_only': 'true'},
      );
      final rawList = result is Map
          ? (result['notifications'] ?? result['data'])
          : result;
      if (rawList is! List) return true;

      final notices = rawList
          .whereType<Map<String, dynamic>>()
          .map(Announcement.fromJson)
          .toList();
      if (notices.isEmpty) return true;

      final seenKey = 'portal.notifications.seen.$employeeId';
      final readKey = 'portal.announcements.read.$employeeId';
      final initKey = 'portal.notifications.initialized.$employeeId';
      final seen = prefs.getStringList(seenKey)?.toSet() ?? <String>{};
      final read = prefs.getStringList(readKey)?.toSet() ?? <String>{};
      final isFirstSync =
          prefs.getBool(initKey) != true && seen.isEmpty;

      for (final n in notices) {
        if (n.id.isEmpty || n.read || read.contains(n.id) || seen.contains(n.id)) {
          continue;
        }
        if (!isFirstSync) {
          await NotificationService().showNotification(
            title: n.title.isNotEmpty ? n.title : n.sender,
            message: n.message,
            notificationType: n.type,
          );
        }
        seen.add(n.id);
      }

      await prefs.setBool(initKey, true);
      await prefs.setStringList(seenKey, seen.toList());
    } catch (e) {
      debugPrint('[NotificationBackgroundSync] Background sync error: $e');
    }
    return true;
  });
}

class NotificationBackgroundSync {
  static Future<void> initialize() async {
    try {
      await Workmanager().initialize(notificationCallbackDispatcher);
    } catch (e) {
      debugPrint('[NotificationBackgroundSync] Init skipped/error: $e');
    }
  }

  static Future<void> schedule() async {
    try {
      await Workmanager().registerPeriodicTask(
        _notificationSyncUniqueName,
        _notificationSyncTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (e) {
      debugPrint('[NotificationBackgroundSync] Schedule skipped/error: $e');
    }
  }

  static Future<void> cancel() async {
    try {
      await Workmanager().cancelByUniqueName(_notificationSyncUniqueName);
    } catch (e) {
      debugPrint('[NotificationBackgroundSync] Cancel skipped/error: $e');
    }
  }
}
