import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../auth/providers/auth_provider.dart';
import '../domain/announcement.dart';
import '../services/notification_service.dart';

class NotificationState {
  const NotificationState({
    this.notices = const [],
    this.readIds = const {},
    this.loading = false,
    this.failed = false,
  });
  final List<Announcement> notices;
  final Set<String> readIds;
  final bool loading, failed;
  bool unread(Announcement n) => !n.read && !readIds.contains(n.id);
  int get unreadCount => notices.where(unread).length;
}

class AnnouncementRepository {
  Future<List<Announcement>> load(String employeeId) async {
    if (!ApiConfig.isConfigured || employeeId.isEmpty) return [];
    try {
      final result = await ApiClient().get('/notifications');
      final raw = result is Map
          ? (result['notifications'] ?? result['data'])
          : result;
      if (raw is List) {
        return raw
            .whereType<Map<String, dynamic>>()
            .map(Announcement.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint('[AnnouncementRepository] load notice: $e');
    }
    return [];
  }
}

class NotificationNotifier extends StateNotifier<NotificationState> {
  NotificationNotifier(this.repository, this.employeeId)
    : super(const NotificationState()) {
    loadNotifications();
  }
  final AnnouncementRepository repository;
  final String? employeeId;
  Timer? _pollTimer;
  int _revision = 0;
  String get _key => 'portal.announcements.read.$employeeId';
  String get _seenKey => 'portal.notifications.seen.$employeeId';

  void startPolling() {
    if (_pollTimer != null || employeeId == null || employeeId!.isEmpty) return;
    _pollTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadNotifications(silent: true),
    );
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  Future<void> loadNotifications({bool silent = false}) async {
    if (employeeId == null) return;
    final rev = ++_revision;
    if (!silent) {
      state = NotificationState(
        notices: state.notices,
        readIds: state.readIds,
        loading: true,
      );
    }
    try {
      final notices = await repository.load(employeeId!);
      Set<String> saved = {};
      Set<String> seen = {};
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
        saved = prefs.getStringList(_key)?.toSet() ?? {};
        seen = prefs.getStringList(_seenKey)?.toSet() ?? {};
      } catch (_) {}

      final isFirstSync = seen.isEmpty;
      final newUnread = isFirstSync
          ? <Announcement>[]
          : notices
                .where(
                  (n) => !n.read && !saved.contains(n.id) && !seen.contains(n.id),
                )
                .toList();

      for (final n in newUnread.take(3)) {
        await NotificationService().showNotification(
          title: n.title.isNotEmpty ? n.title : n.sender,
          message: n.message,
          notificationType: n.type,
        );
      }

      if (prefs != null && notices.isNotEmpty) {
        final updatedSeen = {...seen, ...notices.map((n) => n.id)};
        try {
          await prefs.setStringList(_seenKey, updatedSeen.toList());
        } catch (_) {}
      }

      if (mounted && rev == _revision) {
        state = NotificationState(
          notices: notices,
          readIds: {...saved, ...state.readIds},
        );
      }
    } catch (_) {
      if (mounted && rev == _revision && !silent) {
        state = NotificationState(
          notices: state.notices,
          readIds: state.readIds,
          failed: true,
        );
      }
    }
  }

  Future<void> markAllAsRead() async {
    final ids = {...state.readIds, ...state.notices.map((n) => n.id)};
    state = NotificationState(notices: state.notices, readIds: ids);
    try {
      await (await SharedPreferences.getInstance()).setStringList(
        _key,
        ids.toList(),
      );
    } catch (_) {}
  }
}

final announcementRepositoryProvider = Provider(
  (ref) => AnnouncementRepository(),
);
final notificationProvider =
    StateNotifierProvider<NotificationNotifier, NotificationState>(
      (ref) => NotificationNotifier(
        ref.watch(announcementRepositoryProvider),
        ref.watch(authProvider.select((s) => s.employee?.id)),
      ),
    );
