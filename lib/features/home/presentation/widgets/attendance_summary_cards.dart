import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/portal_widgets.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../location/providers/location_provider.dart';
import '../../../attendance/domain/attendance_state.dart';
import '../../../attendance/providers/attendance_provider.dart';

class AttendanceSummaryCards extends ConsumerWidget {
  const AttendanceSummaryCards({
    super.key,
    required this.state,
    this.breakReason,
  });
  final AttendanceState state;
  final String? breakReason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employee = ref.watch(authProvider.select((s) => s.employee));
    final inside = ref.watch(locationProvider.select((s) => s.isInsideOffice));
    final schedule = ref.watch(officeBreakScheduleProvider);
    final cap = schedule?.breakAllowanceMinutes ??
        AppConstants.dailyStandardBreakAllowanceMinutes;
    final breakMinutes = state.totalAccumulatedBreakTime.inMinutes;
    final confirmed = state.isCheckedOut
        ? state.currentSession!.confirmedWorkingMinutes
        : state.elapsedWorkingTime.inMinutes +
              (state.currentSession?.approvedOfficialWorkMinutes ?? 0);
    final station =
        employee?.assignedOffice?.officeName ?? AppConstants.fallbackOfficeName;
    final shift = schedule?.shiftWindowLabel ?? 'Assigned shift';
    final pre = !state.isCheckedIn && !state.isCheckedOut;
    final status = state.isOnBreak
        ? 'On Duty (Break Active)'
        : state.isOnOfficialWork
        ? 'Field Work'
        : state.isCheckedOut
        ? 'Completed'
        : state.isWorking
        ? 'On Duty'
        : 'Awaiting punch';
    final secondary = state.isOnBreak
        ? 'Active Session'
        : state.isOnOfficialWork
        ? 'Field work time'
        : pre
        ? 'Break Balance'
        : 'Break Consumed';
    final secondaryValue = state.isOnBreak
        ? breakReason ?? 'Break'
        : state.isOnOfficialWork
        ? AppFormatters.formatHoursMinutes(state.elapsedOfficialWorkTime)
        : pre
        ? '${state.remainingStandardBreakMinutes}m'
        : '${breakMinutes}m';
    final header = PortalHeading(
      "Today's Attendance Summary",
      uppercase: pre || state.isOnBreak || state.isOnOfficialWork,
      color: pre ? portalMuted : portalInk,
      subtitle: pre || state.isOnBreak
          ? null
          : 'Real-time metrics for current shift',
      trailing: PortalPill(
        pre
            ? (inside ? 'In Geofence' : 'Outside')
            : state.isOnBreak
            ? 'Standard Shift'
            : state.isOnOfficialWork
            ? 'Field Work'
            : state.isWorking
            ? 'On Duty'
            : 'Completed',
        color: portalGreen,
      ),
    );
    final panel = PortalCard(
      radius: pre ? 16 : 24,
      child: Column(
        children: [
          if (!pre) ...[header, const SizedBox(height: 12)],
          if (pre) ...[
            DetailLine(Icons.timer_outlined, 'Shift Schedule', shift),
            const SizedBox(height: 8),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: DutyMetric(
                  label: pre ? 'Effective Duty Logged' : 'Effective Duty',
                  value: AppFormatters.formatMinutes(confirmed),
                  note: 'Confirmed working hours',
                  icon: Icons.timelapse,
                  color: portalTeal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DutyMetric(
                  label: secondary,
                  value: secondaryValue,
                  note: state.isOnOfficialWork
                      ? 'Field work'
                      : '${breakMinutes}m / ${cap}m consumed',
                  icon: state.isOnOfficialWork
                      ? Icons.commute_rounded
                      : Icons.coffee_outlined,
                  color: state.isOnOfficialWork ? portalIndigo : portalAmber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xfff8fafc),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: portalLine),
            ),
            child: Column(
              children: [
                if (!pre) ...[
                  DetailLine(
                    Icons.schedule,
                    'Shift Timing & Status',
                    '$shift • $status',
                  ),
                  const Divider(height: 16, color: portalLine),
                ],
                DetailLine(
                  Icons.verified_outlined,
                  'Geofence Station',
                  '$station • ${inside ? "Inside" : "Outside"}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!pre) return panel;
    return Column(children: [header, const SizedBox(height: 10), panel]);
  }
}

class DutyMetric extends StatelessWidget {
  const DutyMetric({
    super.key,
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    this.color = portalBlue,
    this.tint = const Color(0xfff8fafc),
  });
  final String label, value, note;
  final IconData icon;
  final Color color, tint;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: portalLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: portalType(11, color: portalMuted)),
            ),
            PortalIcon(icon, size: 24, iconSize: 14, color: color),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: portalType(18, weight: FontWeight.w700, spacing: -.35),
        ),
        const SizedBox(height: 4),
        Text(note, style: portalType(10, color: color)),
      ],
    ),
  );
}

class DetailLine extends StatelessWidget {
  const DetailLine(this.icon, this.label, this.value, {super.key});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: portalMuted, size: 15),
      const SizedBox(width: 8),
      Expanded(
        flex: 4,
        child: Text(label, style: portalType(12, color: portalMuted)),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 6,
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: portalType(12, weight: FontWeight.w600),
        ),
      ),
    ],
  );
}
