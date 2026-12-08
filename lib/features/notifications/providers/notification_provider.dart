import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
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
    if (employeeId != null && employeeId!.isNotEmpty) {
      // Do not fire tray popups for existing/old notifications on login/startup;
      // baseline them into `seen` and only alert on new notifications arriving afterward.
      loadNotifications(notifyTray: false);
      startPolling();
    }
  }
  final AnnouncementRepository repository;
  final String? employeeId;
  Timer? _pollTimer;
  Timer? _reconnectTimer;
  http.Client? _sseClient;
  bool _sseActive = false;
  int _reconnectSeconds = 2;
  int _revision = 0;
  String get _key => 'portal.announcements.read.$employeeId';
  String get _seenKey => 'portal.notifications.seen.$employeeId';
  String get _lastSeenAtKey => 'portal.notifications.last_seen_at.$employeeId';
  String get _initializedKey => 'portal.notifications.initialized.$employeeId';

  void startPolling() {
    if (!ApiConfig.isConfigured || employeeId == null || employeeId!.isEmpty) {
      return;
    }
    _pollTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadNotifications(silent: true),
    );
    if (!_sseActive) {
      _sseActive = true;
      _reconnectSeconds = 2;
      _connectStream();
    }
  }

  void ensureStreamConnected() {
    if (!ApiConfig.isConfigured ||
        employeeId == null ||
        employeeId!.isEmpty ||
        !mounted) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _sseClient?.close();
    _sseClient = null;
    _sseActive = true;
    _reconnectSeconds = 2;
    _pollTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadNotifications(silent: true),
    );
    _connectStream();
    loadNotifications(silent: true);
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _sseActive = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _sseClient?.close();
    _sseClient = null;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  Future<void> _connectStream() async {
    if (!_sseActive ||
        !mounted ||
        !ApiConfig.isConfigured ||
        employeeId == null ||
        employeeId!.isEmpty) {
      return;
    }

    final token = await ApiClient().getAuthToken();
    if (!_sseActive || !mounted) return;
    if (token == null || token.isEmpty) {
      _scheduleReconnect();
      return;
    }

    final base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1)
        : ApiConfig.baseUrl;
    final streamBase = base.endsWith('/api/v1') ? base : '$base/api/v1';

    String? lastSeenIso;
    try {
      final prefs = await SharedPreferences.getInstance();
      lastSeenIso = prefs.getString(_lastSeenAtKey);
      if (lastSeenIso == null || lastSeenIso.isEmpty) {
        lastSeenIso = DateTime.now().toUtc().toIso8601String();
        await prefs.setString(_lastSeenAtKey, lastSeenIso);
      }
    } catch (_) {}
    if (!_sseActive || !mounted) return;

    final rawStreamUri = Uri.parse('$streamBase/notifications/stream');
    final uri = (lastSeenIso != null && lastSeenIso.isNotEmpty)
        ? rawStreamUri.replace(queryParameters: {'since': lastSeenIso})
        : rawStreamUri;

    final client = http.Client();
    _sseClient = client;

    try {
      debugPrint('[NotificationStream] Connecting to $uri');
      final request = http.Request('GET', uri)
        ..headers['Authorization'] = 'Bearer $token'
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Cache-Control'] = 'no-cache';

      final response = await client.send(request);
      if (response.statusCode == 401) {
        debugPrint('[NotificationStream] HTTP 401, attempting token refresh...');
        client.close();
        final refreshed = await ApiClient().tryRefreshToken();
        if (refreshed && _sseActive && mounted) {
          _reconnectSeconds = 1;
          _scheduleReconnect();
        } else if (!refreshed) {
          ApiClient().notifySessionExpired();
        }
        return;
      }
      if (response.statusCode != 200) {
        debugPrint(
          '[NotificationStream] HTTP ${response.statusCode}, reconnecting...',
        );
        client.close();
        _scheduleReconnect();
        return;
      }

      debugPrint('[NotificationStream] Connected to /notifications/stream');
      _reconnectSeconds = 2;
      String? eventName;
      final dataLines = <String>[];

      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (!_sseActive || !mounted) break;
        if (line.isEmpty) {
          if (dataLines.isNotEmpty) {
            final rawData = dataLines.join('\n');
            dataLines.clear();
            final currentEvent = eventName;
            eventName = null;
            if (currentEvent == null ||
                currentEvent == 'notification' ||
                currentEvent == 'message') {
              await _handleSsePayload(rawData);
            }
          } else {
            eventName = null;
          }
          continue;
        }
        if (line.startsWith(':')) continue;
        if (line.startsWith('event:')) {
          eventName = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          dataLines.add(line.substring(5).trimLeft());
        }
      }
    } catch (e) {
      if (_sseActive && mounted) {
        debugPrint('[NotificationStream] Stream notice: $e');
      }
    } finally {
      if (identical(_sseClient, client)) {
        _sseClient = null;
      }
      client.close();
    }

    if (_sseActive && mounted) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (!_sseActive || !mounted) return;
    _reconnectTimer?.cancel();
    final delay = Duration(seconds: _reconnectSeconds);
    _reconnectSeconds = (_reconnectSeconds * 2).clamp(2, 60);
    _reconnectTimer = Timer(delay, _connectStream);
  }

  Future<void> _handleSsePayload(String rawData) async {
    try {
      final decoded = jsonDecode(rawData);
      final map = decoded is Map<String, dynamic>
          ? (decoded['notification'] is Map<String, dynamic>
                ? decoded['notification'] as Map<String, dynamic>
                : decoded)
          : null;
      if (map == null || map['id'] == null) return;

      final notice = Announcement.fromJson(map);
      if (notice.id.isEmpty) return;

      Set<String> saved = {};
      Set<String> seen = {};
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
        saved = prefs.getStringList(_key)?.toSet() ?? {};
        seen = prefs.getStringList(_seenKey)?.toSet() ?? {};
      } catch (_) {}

      if (!notice.read && !saved.contains(notice.id) && !seen.contains(notice.id)) {
        await NotificationService().showNotification(
          title: notice.title.isNotEmpty ? notice.title : notice.sender,
          message: notice.message,
          notificationType: notice.type,
        );
      }

      if (prefs != null) {
        try {
          if (!seen.contains(notice.id)) {
            await prefs.setStringList(_seenKey, [...seen, notice.id]);
          }
          await prefs.setString(
            _lastSeenAtKey,
            notice.sentAt.toUtc().toIso8601String(),
          );
        } catch (_) {}
      }

      if (!mounted) return;
      final exists = state.notices.any((n) => n.id == notice.id);
      if (!exists) {
        state = NotificationState(
          notices: [notice, ...state.notices],
          readIds: state.readIds,
        );
      }
    } catch (_) {}
  }

  Future<void> loadNotifications({
    bool silent = false,
    bool notifyTray = true,
  }) async {
    if (employeeId == null || employeeId!.isEmpty) return;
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
      var isInitialized = false;
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
        saved = prefs.getStringList(_key)?.toSet() ?? {};
        seen = prefs.getStringList(_seenKey)?.toSet() ?? {};
        isInitialized = prefs.getBool(_initializedKey) == true || seen.isNotEmpty;
      } catch (_) {}

      final isFirstSync = !isInitialized;
      if (notifyTray && !isFirstSync) {
        final newUnread = notices.where((n) {
          if (n.read || saved.contains(n.id) || seen.contains(n.id)) {
            return false;
          }
          return true;
        }).toList();

        for (final n in newUnread.take(3)) {
          await NotificationService().showNotification(
            title: n.title.isNotEmpty ? n.title : n.sender,
            message: n.message,
            notificationType: n.type,
          );
        }
      }

      if (prefs != null) {
        final updatedSeen = {...seen, ...notices.map((n) => n.id)};
        final nowUtc = DateTime.now().toUtc();
        final latestSent = notices.isNotEmpty
            ? notices
                  .map((n) => n.sentAt.toUtc())
                  .reduce((a, b) => a.isAfter(b) ? a : b)
            : nowUtc;
        final cursor = latestSent.isAfter(nowUtc) ? latestSent : nowUtc;
        try {
          await prefs.setBool(_initializedKey, true);
          if (notices.isNotEmpty) {
            await prefs.setStringList(_seenKey, updatedSeen.toList());
          }
          await prefs.setString(_lastSeenAtKey, cursor.toIso8601String());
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
    final unread = state.notices.where(state.unread).toList();
    final ids = {...state.readIds, ...state.notices.map((n) => n.id)};
    state = NotificationState(notices: state.notices, readIds: ids);
    try {
      await (await SharedPreferences.getInstance()).setStringList(
        _key,
        ids.toList(),
      );
    } catch (_) {}
    if (ApiConfig.isConfigured) {
      for (final n in unread) {
        try {
          await ApiClient().patch('/notifications/${n.id}/read');
        } catch (_) {}
      }
    }
  }
}

final announcementRepositoryProvider = Provider(
  (ref) => AnnouncementRepository(),
);
final notificationProvider =
    StateNotifierProvider.autoDispose<NotificationNotifier, NotificationState>(
      (ref) => NotificationNotifier(
        ref.watch(announcementRepositoryProvider),
        ref.watch(authProvider.select((s) => s.employee?.id)),
      ),
    );
