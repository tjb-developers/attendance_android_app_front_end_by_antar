import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/presentation/duty_header.dart';
import '../providers/reports_provider.dart';
import 'widgets/week_report_view.dart';
import 'widgets/month_report_view.dart';
import 'widgets/year_report_view.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(reportsProvider.notifier).refreshFromBackend();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reportsProvider);
    final segment = state.selectedSegment;
    final notifier = ref.read(reportsProvider.notifier);
    Future<void> pick() async {
      final initial = switch (segment) {
        ReportSegment.week => state.weekReport.startOfWeek,
        ReportSegment.month => DateTime(
          state.monthReport.year,
          state.monthReport.month,
        ),
        ReportSegment.year => DateTime(state.yearReport.year),
      };
      final last = DateTime(DateTime.now().year + 1, 12, 31);
      final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(initial.year < 2024 ? initial.year : 2024),
        lastDate: initial.isAfter(last) ? initial : last,
        initialDatePickerMode: segment == ReportSegment.year
            ? DatePickerMode.year
            : DatePickerMode.day,
      );
      if (date == null || !context.mounted) return;
      switch (segment) {
        case ReportSegment.week:
          notifier.selectWeek(date);
        case ReportSegment.month:
          notifier.selectMonthYear(date.year, date.month);
        case ReportSegment.year:
          notifier.selectYear(date.year);
      }
    }

    final inSession = ref.watch(
      attendanceProvider.select((s) => s.isCheckedIn),
    );
    final doj = ref.watch(authProvider.select((s) => s.employee?.dateOfJoining));
    return Scaffold(
      backgroundColor: portalSurface,
      body: PortalList(
        onRefresh: () async {
          await ref.read(reportsProvider.notifier).refreshFromBackend();
        },
        header: DutyHeader(
          kind: inSession ? DutyHeaderKind.working : DutyHeaderKind.checkIn,
          overlap: 0,
        ),
        children: [
          PortalHeading(
            'Working hours report',
            trailing: PortalPill(
              doj != null
                  ? 'DOJ: ${DateFormat('dd MMM yyyy').format(doj)}'
                  : 'DOJ: Not Set',
              color: portalNavy,
              background: const Color(0xffe2e8f0),
            ),
          ),
          PortalCard(
            padding: const EdgeInsets.all(5),
            child: Row(
              children: [
                for (final item in ReportSegment.values) ...[
                  if (item != ReportSegment.week) const SizedBox(width: 4),
                  Expanded(
                    child: PortalAction(
                      switch (item) {
                        ReportSegment.week => 'Week',
                        ReportSegment.month => 'Month',
                        ReportSegment.year => 'Year',
                      },
                      onTap: () => notifier.selectSegment(item),
                      fill: segment == item ? portalTeal : Colors.white,
                      color: segment == item ? Colors.white : portalMuted,
                      bold: segment == item,
                      height: 38,
                    ),
                  ),
                ],
              ],
            ),
          ),
          switch (segment) {
            ReportSegment.week => WeekReportView(
              data: state.weekReport,
              onPickWeek: pick,
            ),
            ReportSegment.month => MonthReportView(
              data: state.monthReport,
              onPickMonth: pick,
            ),
            ReportSegment.year => YearReportView(
              data: state.yearReport,
              onPickYear: pick,
            ),
          },
        ],
      ),
    );
  }
}
