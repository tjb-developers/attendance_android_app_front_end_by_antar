import '../../home/presentation/duty_header.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/app_footer.dart';
import '../../attendance/domain/attendance_event.dart';
import '../../attendance/providers/attendance_provider.dart';

class ActivityTimelineScreen extends ConsumerWidget {
  const ActivityTimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendanceState = ref.watch(attendanceProvider);
    final events = attendanceState.events;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('Attendance Activity Timeline'),
      body: events.isEmpty
          ? const Column(
              children: [
                Expanded(
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: 'No Activity Recorded',
                    message: 'Check in or start an attendance session to view real-time activity events.',
                  ),
                ),
                AppFooter(),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              itemCount: events.length + 1,
              itemBuilder: (context, index) {
                if (index == events.length) {
                  return const AppFooter();
                }
                // Reverse order so latest is at the top
                final evt = events[events.length - 1 - index];
                final isLast = index == events.length - 1;
                return _buildTimelineItem(evt, isLast);
              },
            ),
    );
  }

  Widget _buildTimelineItem(AttendanceEvent event, bool isLast) {
    IconData icon;
    Color iconColor;
    Color iconBg;

    switch (event.eventType) {
      case AttendanceEventType.checkIn:
        icon = Icons.login_rounded;
        iconColor = AppColors.greenWorking;
        iconBg = AppColors.greenLight;
        break;
      case AttendanceEventType.checkOut:
        icon = Icons.logout_rounded;
        iconColor = AppColors.redAbsent;
        iconBg = AppColors.redLight;
        break;
      case AttendanceEventType.teaBreakStarted:
      case AttendanceEventType.automaticBreakStarted:
        icon = Icons.pause_circle_filled_rounded;
        iconColor = AppColors.orangeBreak;
        iconBg = AppColors.orangeLight;
        break;
      case AttendanceEventType.breakEnded:
        icon = Icons.play_arrow_rounded;
        iconColor = AppColors.greenWorking;
        iconBg = AppColors.greenLight;
        break;
      case AttendanceEventType.officeWorkStarted:
      case AttendanceEventType.officeWorkEnded:
        icon = Icons.business_center_rounded;
        iconColor = AppColors.blueOfficialWork;
        iconBg = AppColors.blueOfficialWorkLight;
        break;
      case AttendanceEventType.leaveApproved:
        icon = Icons.check_circle_rounded;
        iconColor = AppColors.greenWorking;
        iconBg = AppColors.greenLight;
        break;
      case AttendanceEventType.leaveRejected:
        icon = Icons.cancel_rounded;
        iconColor = AppColors.redAbsent;
        iconBg = AppColors.redLight;
        break;
      default:
        icon = Icons.event_note_rounded;
        iconColor = AppColors.royalBlue;
        iconBg = AppColors.softBlue;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline indicator line & icon
          Column(
            children: [
              Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: iconColor.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: AppColors.divider,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),

          // Event Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryNavy.withOpacity(0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        event.eventType.displayName,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      Text(
                        AppFormatters.timeWithSecondsFormat.format(
                          event.timestamp,
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: event.isManual
                              ? AppColors.softBlue
                              : AppColors.orangeLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          event.isManual
                              ? 'Manual Action'
                              : 'Automatic GPS Trigger',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: event.isManual
                                ? AppColors.royalBlue
                                : AppColors.orangeBreak,
                          ),
                        ),
                      ),
                      if (event.approvalStatus != null) ...[
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: event.approvalStatus!.displayName,
                          type: StatusBadgeType.pending,
                          fontSize: 10,
                        ),
                      ],
                    ],
                  ),
                  if (event.durationSeconds != null &&
                      event.durationSeconds! > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Session Duration: ${AppFormatters.formatHoursMinutes(Duration(seconds: event.durationSeconds!))}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
