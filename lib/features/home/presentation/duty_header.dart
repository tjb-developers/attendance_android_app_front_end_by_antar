import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../location/providers/location_provider.dart';
import '../../notifications/providers/notification_provider.dart';

enum DutyHeaderKind { page, checkIn, working, onBreak, outDuty }

class DutyHeader extends ConsumerWidget {
  const DutyHeader({
    super.key,
    this.title,
    this.kind = DutyHeaderKind.page,
    this.action,
    this.locationLabel,
    this.overlap = 12,
    this.extraBottom = 0,
    this.extraTop = 0,
    this.sessionActive = true,
  });
  final String? title, locationLabel;
  final DutyHeaderKind kind;
  final Widget? action;
  final double overlap, extraBottom, extraTop;
  final bool sessionActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employee = ref.watch(authProvider.select((state) => state.employee));
    final inside = ref.watch(
      locationProvider.select((state) => state.isInsideOffice),
    );
    final unread = ref.watch(
      notificationProvider.select((state) => state.unreadCount),
    );
    final named = kind == DutyHeaderKind.page;
    final pre = kind == DutyHeaderKind.checkIn;
    final onBreak = kind == DutyHeaderKind.onBreak;
    final outDuty = kind == DutyHeaderKind.outDuty;
    final background = switch (kind) {
      DutyHeaderKind.page => const [Color(0xff0b2847), Color(0xff15466e)],
      DutyHeaderKind.checkIn => const [portalBlue, portalBlue],
      DutyHeaderKind.working => const [Color(0xff0b243b), portalBlue],
      DutyHeaderKind.onBreak => const [Color(0xff422006), Color(0xff92400e)],
      DutyHeaderKind.outDuty => const [Color(0xff1e1b4b), Color(0xff3730a3)],
    };
    final zoneColor = onBreak
        ? const Color(0xfffcd34d)
        : outDuty
        ? const Color(0xffc7d2fe)
        : inside
        ? const Color(0xff6ee7b7)
        : const Color(0xfffda4af);
    final subtitle = onBreak
        ? (sessionActive
              ? 'Break Mode Active • Official Duty Paused'
              : 'Duty break')
        : outDuty
        ? (sessionActive ? 'Field work in progress' : 'Field work')
        : employee?.designation ?? '';
    final name = title ?? employee?.fullName ?? 'Officer';
    final chip = onBreak
        ? (sessionActive ? 'Break Active' : 'Ready')
        : outDuty
        ? (sessionActive ? 'GPS Tracking' : 'Ready')
        : inside
        ? (named ? 'In Geofence' : 'Zone Locked')
        : 'Outside Zone';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: -overlap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: background,
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(36),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x20153b5b),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                named ? 16 : 20,
                (named
                        ? 16
                        : pre
                        ? 25
                        : outDuty
                        ? 36
                        : 20) +
                    extraTop,
                named ? 16 : 20,
                (named
                        ? 14
                        : pre
                        ? 22
                        : 26) +
                    extraBottom,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (named)
                        HeaderControl(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                        )
                      else
                        InkWell(
                          onTap: () => context.go('/profile'),
                          borderRadius: BorderRadius.circular(24),
                          child: Semantics(
                            label: 'Profile',
                            button: true,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: pre
                                        ? Colors.white12
                                        : (outDuty
                                              ? const Color(0xffc7d2fe)
                                              : onBreak
                                              ? const Color(0xfffde7af)
                                              : const Color(0xfffcd249)),
                                    borderRadius: BorderRadius.circular(
                                      pre ? 15 : 24,
                                    ),
                                    border: Border.all(color: Colors.white30),
                                  ),
                                  child: (employee?.profilePhotoUrl != null &&
                                          employee!.profilePhotoUrl!.isNotEmpty)
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            pre ? 14 : 23,
                                          ),
                                          child: Image.network(
                                            employee.profilePhotoUrl!,
                                            width: 48,
                                            height: 48,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, error, __) {
                                              debugPrint(
                                                '[DutyHeader] Photo load failed (${employee.profilePhotoUrl}): $error',
                                              );
                                              return Icon(
                                                pre
                                                    ? Icons.account_circle
                                                    : Icons
                                                          .person_outline_rounded,
                                                size: 29,
                                                color: pre
                                                    ? const Color(0xfffcd34d)
                                                    : background.first,
                                              );
                                            },
                                          ),
                                        )
                                      : Icon(
                                          pre
                                              ? Icons.account_circle
                                              : Icons.person_outline_rounded,
                                          size: 29,
                                          color: pre
                                              ? const Color(0xfffcd34d)
                                              : background.first,
                                        ),
                                ),
                                Positioned(
                                  right: -1,
                                  bottom: -2,
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: onBreak
                                          ? Colors.amber
                                          : outDuty
                                          ? const Color(0xff818cf8)
                                          : const Color(0xff10b981),
                                      border: Border.all(
                                        color: background.last,
                                        width: 2,
                                      ),
                                    ),
                                    child: pre
                                        ? const Icon(
                                            Icons.circle,
                                            size: 4,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      SizedBox(width: named ? 10 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: portalType(
                                named
                                    ? 18
                                    : pre
                                    ? 14
                                    : 16,
                                color: Colors.white,
                                weight: FontWeight.w700,
                                spacing: -.5,
                              ),
                            ),
                            if (!named)
                              Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: portalType(
                                  12,
                                  color: onBreak || outDuty
                                      ? zoneColor
                                      : const Color(0xffcbd5e1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      action ??
                          HeaderControl(
                            icon: Icons.notifications_outlined,
                            tooltip: 'Notifications',
                            unread: unread > 0,
                            square: !named,
                            onTap: () => context.push('/notifications'),
                          ),
                    ],
                  ),
                  SizedBox(height: named ? 14 : 16),
                  Material(
                    color: Colors.black.withValues(alpha: named ? .23 : .35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(named ? 11 : 16),
                      side: const BorderSide(color: Colors.white10),
                    ),
                    child: InkWell(
                      onTap: () => context.push('/gps-verification'),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: named ? 11 : 12,
                          vertical: named ? 7 : 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              onBreak
                                  ? Icons.restaurant_rounded
                                  : outDuty
                                  ? Icons.near_me_outlined
                                  : Icons.location_on_outlined,
                              size: named ? 14 : 17,
                              color: named
                                  ? const Color(0xff99f2eb)
                                  : onBreak || outDuty
                                  ? zoneColor
                                  : const Color(0xfffb7185),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                locationLabel ??
                                    employee?.assignedOffice?.officeName ??
                                    AppConstants.fallbackOfficeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: portalType(
                                  named ? 10.5 : 11.5,
                                  color: const Color(0xffe2e8f0),
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PortalPill(
                              chip,
                              color: zoneColor,
                              background: zoneColor.withValues(alpha: .10),
                              dot: !pre,
                              outlined: true,
                              icon: pre ? Icons.verified_outlined : null,
                              size: named ? 10 : 11,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HeaderControl extends StatelessWidget {
  const HeaderControl({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.unread = false,
    this.square = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool unread, square;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white12,
      borderRadius: BorderRadius.circular(square ? 13 : 20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(square ? 13 : 20),
        child: SizedBox.square(
          dimension: square ? 40 : 36,
          child: Center(
            child: Badge(
              isLabelVisible: unread,
              backgroundColor: const Color(0xfff43f5e),
              child: Icon(icon, size: 18, color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );
}

class PortalPageBar extends ConsumerWidget implements PreferredSizeWidget {
  const PortalPageBar(this.title, {super.key, this.showAnnouncements = true});
  final String title;
  final bool showAnnouncements;
  @override
  Size get preferredSize => const Size.fromHeight(60);
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppBar(
    title: Text(
      title,
      style: portalType(17, color: Colors.white, weight: FontWeight.w700),
    ),
    toolbarHeight: 60,
    foregroundColor: Colors.white,
    backgroundColor: portalNavy,
    flexibleSpace: const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [portalNavy, portalBlue]),
      ),
    ),
    actions: [
      if (showAnnouncements)
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: HeaderControl(
            icon: Icons.notifications_outlined,
            tooltip: 'Notifications',
            unread: ref.watch(
              notificationProvider.select((s) => s.unreadCount > 0),
            ),
            onTap: () => context.push('/notifications'),
          ),
        ),
    ],
  );
}
