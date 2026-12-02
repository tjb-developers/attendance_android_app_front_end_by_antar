import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../shared/widgets/portal_widgets.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../attendance/providers/attendance_provider.dart';
import '../../../reports/providers/reports_provider.dart';

class MonthlyOverviewCard extends ConsumerWidget {
  const MonthlyOverviewCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(
      reportsProvider.select((state) => state.monthReport),
    );
    Widget tile(
      String name,
      int value,
      IconData icon,
      Color color,
      Color iconFill,
    ) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(minHeight: 63),
        decoration: BoxDecoration(
          color: const Color(0xfff6f9fe),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xffedf2f8)),
        ),
        child: Row(
          children: [
            PortalIcon(
              icon,
              color: color,
              fill: iconFill,
              size: 34,
              iconSize: 17,
              radius: 11,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: portalType(10, color: portalMuted)),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: value.toString().padLeft(2, '0'),
                          style: portalType(
                            16,
                            color: color,
                            weight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: value == 1 ? ' Day' : ' Days',
                          style: portalType(11, color: color),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: PortalHeading(
            'Monthly Overview',
            uppercase: true,
            color: portalMuted,
            icon: Icons.calendar_month_outlined,
            trailing: PortalPill(
              DateFormat('MMM yyyy')
                  .format(DateTime(report.year, report.month)),
              color: portalBlue,
              background: const Color(0xffecf5ff),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PortalCard(
          child: Column(
            children: [
              Row(
                children: [
                  tile(
                    'Working Days',
                    report.workingDays,
                    Icons.date_range_rounded,
                    portalBlue,
                    const Color(0xffecf5ff),
                  ),
                  const SizedBox(width: 10),
                  tile(
                    'Present Days',
                    report.presentDays,
                    Icons.check_circle_outline,
                    portalGreen,
                    const Color(0xffeafaf2),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  tile(
                    'Absent Days',
                    report.absentDays,
                    Icons.cancel_outlined,
                    portalRose,
                    const Color(0xfffce7ef),
                  ),
                  const SizedBox(width: 10),
                  tile(
                    'Leave Days',
                    report.approvedLeaveDays,
                    Icons.event_busy_outlined,
                    const Color(0xff9333ea),
                    const Color(0xfffaf1ff),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: portalLine),
              const SizedBox(height: 8),
              Material(
                color: const Color(0xfff6f9fe),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    ref
                        .read(reportsProvider.notifier)
                        .selectSegment(ReportSegment.month);
                    context.go('/reports');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 11,
                      horizontal: 12,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.insights_rounded,
                          size: 16,
                          color: portalTeal,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'View Full Report',
                            style: portalType(
                              12,
                              color: portalBlue,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: portalMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class MonthAttendanceStrip extends ConsumerWidget {
  const MonthAttendanceStrip({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reportsProvider.select((s) => s.monthReport));
    final employee = ref.watch(authProvider.select((s) => s.employee?.id));
    final fieldDays = ref
        .watch(attendanceRepositoryProvider)
        .getOfficialDutyRequests()
        .where(
          (r) =>
              r.employeeId == employee &&
              r.attendanceDate.year == report.year &&
              r.attendanceDate.month == report.month,
        )
        .map((r) => r.attendanceDate.day)
        .toSet()
        .length;
    Widget count(String label, int count, IconData icon, Color color) =>
        Expanded(
          child: PortalCard(
            radius: 16,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PortalIcon(icon, size: 28, iconSize: 16, color: color),
                const SizedBox(height: 8),
                Text(
                  count.toString().padLeft(2, '0'),
                  style: portalType(20, weight: FontWeight.w700),
                ),
                Text(label, style: portalType(10, color: portalMuted)),
              ],
            ),
          ),
        );
    return Column(
      children: [
        PortalHeading(
          '${DateFormat.MMMM().format(DateTime(report.year, report.month))} Attendance',
          uppercase: true,
          color: portalMuted,
          trailing: InkWell(
            onTap: () => context.go('/calendar'),
            child: Text(
              'Detailed Log ›',
              style: portalType(12, color: portalTeal, weight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              count(
                'Days Present',
                report.presentDays,
                Icons.check_circle,
                portalGreen,
              ),
              const SizedBox(width: 10),
              count(
                'Field Work',
                fieldDays,
                Icons.assignment_turned_in_outlined,
                Colors.blue,
              ),
              const SizedBox(width: 10),
              count(
                'Approved Leave',
                report.approvedLeaveDays,
                Icons.event_busy_rounded,
                Colors.purple,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
