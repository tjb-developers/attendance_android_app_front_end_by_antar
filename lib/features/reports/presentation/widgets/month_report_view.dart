import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/formatters.dart';
import '../../domain/report_models.dart';
import 'report_components.dart';

class MonthReportView extends StatelessWidget {
  const MonthReportView({
    super.key,
    required this.data,
    required this.onPickMonth,
  });
  final MonthReportData data;
  final VoidCallback onPickMonth;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ReportPeriod(
        period: DateFormat.yMMMM().format(DateTime(data.year, data.month)),
        onPick: onPickMonth,
        hours: AppFormatters.formatMinutes(data.totalWorkingMinutes),
        secondary: 'Average daily hours',
        value: '${data.averageWorkingHoursPerAttendedDay.toStringAsFixed(1)} h',
      ),
      const SizedBox(height: 14),
      HoursChart('Daily working hours', [
        for (final d in data.dailyChartData) ('${d.day}', d.workingHours),
      ], year: false),
      const SizedBox(height: 14),
      ReportFigures('Month in detail', [
        ('Working days', '${data.workingDays}'),
        ('Present days', '${data.presentDays}'),
        ('Absent days', '${data.absentDays}'),
        ('Approved leave', '${data.approvedLeaveDays} days'),
        ('Holidays', '${data.holidaysCount}'),
        ('Weekly days off', '${data.weeklyOffsCount}'),
        (
          'Total break time',
          AppFormatters.formatMinutes(data.totalBreakMinutes),
        ),
        (
          'Approved field work',
          AppFormatters.formatMinutes(data.approvedOfficialWorkMinutes),
        ),
        (
          'Overtime',
          data.totalOvertimeMinutes > 0
              ? '${AppFormatters.formatMinutes(data.totalOvertimeMinutes)} (${data.overtimeVerified ? 'Verified' : 'Unverified'})'
              : '0 min',
        ),
      ]),
    ],
  );
}
