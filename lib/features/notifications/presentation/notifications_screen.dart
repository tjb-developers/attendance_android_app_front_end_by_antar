import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/widgets/portal_document.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../home/presentation/duty_header.dart';
import '../providers/notification_provider.dart';
import '../domain/announcement.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() => _AnnouncementsState();
}

class _AnnouncementsState extends ConsumerState<NotificationsScreen>
    with WidgetsBindingObserver {
  String _query = '';
  String _category = 'all';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(notificationProvider.notifier)
            .loadNotifications(notifyTray: false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref
          .read(notificationProvider.notifier)
          .loadNotifications(silent: true, notifyTray: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);
    final notifier = ref.read(notificationProvider.notifier);
    final rows = state.notices.where((n) {
      final t = n.type.toLowerCase();
      final matchesCategory = switch (_category) {
        'announcement' => t.contains('announcement') || t.contains('notice'),
        'leave' => t.contains('leave'),
        'roster' => t.contains('roster') || t.contains('shift'),
        'field_work' =>
          t.contains('office_visit') ||
              t.contains('office_work') ||
              t.contains('field'),
        'overtime' => t.contains('overtime'),
        _ => true,
      };
      if (!matchesCategory) return false;
      if (_query.isEmpty) return true;
      return [
        n.title,
        n.message,
        n.sender,
        n.type,
        n.id,
      ].any((v) => v.toLowerCase().contains(_query));
    });
    return Scaffold(
      extendBody: true,
      backgroundColor: portalSurface,
      bottomNavigationBar: const PortalNav(selected: '/notifications'),
      body: PortalList(
        onRefresh: notifier.loadNotifications,
        physics: const AlwaysScrollableScrollPhysics(),
        header: DutyHeader(
          title: 'Notifications',
          action: HeaderControl(
            icon: Icons.done_all_rounded,
            tooltip: 'Mark all as read',
            onTap: notifier.markAllAsRead,
          ),
        ),
        children: [
            TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search notifications',
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in const [
                    ('all', 'All'),
                    ('announcement', 'Announcements'),
                    ('leave', 'Leave'),
                    ('roster', 'Roster'),
                    ('field_work', 'Field Work'),
                    ('overtime', 'Overtime'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(item.$2),
                        selected: _category == item.$1,
                        onSelected: (_) => setState(() => _category = item.$1),
                      ),
                    ),
                ],
              ),
            ),
            if (state.loading) const LinearProgressIndicator(),
            if (state.failed)
              PortalCard(
                child: Column(
                  children: [
                    const Text('Notifications could not be loaded.'),
                    TextButton(
                      onPressed: notifier.loadNotifications,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            if (!state.loading && !state.failed && rows.isEmpty)
              PortalCard(
                child: Text(
                  _query.isEmpty && _category == 'all'
                      ? 'No notifications yet.'
                      : 'No matching notifications.',
                  style: portalType(14, color: portalMuted),
                ),
              ),
            for (final n in rows) _AnnouncementCard(n, state.unread(n)),
          ],
        ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard(this.notice, this.unread);
  final Announcement notice;
  final bool unread;
  (IconData, Color, String) _badge(Announcement n) {
    final t = n.type.toLowerCase();
    final combined = '${n.title} ${n.message}'.toLowerCase();
    final statusColor =
        combined.contains('rejected') || combined.contains('declined')
        ? portalRose
        : combined.contains('approved') || combined.contains('accepted')
        ? portalGreen
        : null;
    if (t.contains('leave')) {
      return (
        Icons.event_note_outlined,
        statusColor ?? portalAmber,
        'Leave',
      );
    }
    if (t.contains('roster') || t.contains('shift')) {
      return (
        Icons.calendar_today_outlined,
        portalIndigo,
        'Roster',
      );
    }
    if (t.contains('office_visit') ||
        t.contains('office_work') ||
        t.contains('field')) {
      return (
        Icons.commute_rounded,
        statusColor ?? portalBlue,
        'Field Work',
      );
    }
    if (t.contains('overtime')) {
      return (
        Icons.schedule_rounded,
        statusColor ?? portalAmber,
        'Overtime',
      );
    }
    return (Icons.campaign_outlined, portalTeal, 'Announcement');
  }

  @override
  Widget build(BuildContext context) {
    final n = notice;
    final name = n.filename;
    final load = n.pdfUrl == null ? null : () => ApiClient().getPdf(n.pdfUrl!);
    final (icon, accent, categoryLabel) = _badge(n);
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PortalIcon(icon, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.sender,
                      style: portalType(13, weight: FontWeight.w700),
                    ),
                    Text(
                      DateFormat('d MMM yyyy, h:mm a')
                          .format(n.sentAt.toLocal()),
                      style: portalType(11, color: portalMuted),
                    ),
                  ],
                ),
              ),
              PortalPill(categoryLabel, color: accent, size: 10.5),
              if (unread) ...[
                const SizedBox(width: 6),
                const PortalPill('New', dot: true),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (n.title.isNotEmpty) ...[
            Text(n.title, style: portalType(16, weight: FontWeight.w700)),
            const SizedBox(height: 5),
          ],
          SelectableText(n.message, style: portalType(14, height: 1.5)),
          if (name != null && load != null) ...[
            const Divider(height: 24, color: portalLine),
            Row(
              children: [
                const PortalIcon(
                  Icons.picture_as_pdf_outlined,
                  color: portalRose,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: portalType(12, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PortalAction(
                    'View',
                    icon: Icons.visibility_outlined,
                    onTap: () => viewPortalDocument(context, name, load: load),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PortalAction(
                    'Download',
                    icon: Icons.download_outlined,
                    color: Colors.white,
                    fill: portalTeal,
                    onTap: () =>
                        downloadPortalDocument(context, name, load: load),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
