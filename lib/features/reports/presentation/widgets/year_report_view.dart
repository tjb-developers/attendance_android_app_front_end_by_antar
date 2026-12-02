import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../domain/report_models.dart';
import 'report_components.dart';

class YearReportView extends StatelessWidget {
  const YearReportView({
    super.key,
    required this.data,
    required this.onPickYear,
  });
  final YearReportData data;
  final VoidCallback onPickYear;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ReportPeriod(
        period: '${data.year}',
        onPick: onPickYear,
        hours: AppFormatters.formatMinutes(data.totalWorkingMinutes),
        secondary: 'Days present',
        value: '${data.totalPresentDays}',
      ),
      const SizedBox(height: 14),
      HoursChart('Monthly working hours', [
        for (final d in data.monthlyChartData)
          (d.monthLabel, d.totalWorkingHours),
      ], year: true),
      const SizedBox(height: 14),
      ReportFigures('Year in detail', [
        ('Working days', '${data.totalWorkingDays}'),
        ('Present days', '${data.totalPresentDays}'),
        ('Absent days', '${data.totalAbsentDays}'),
        ('Approved leave', '${data.totalApprovedLeaveDays} days'),
        ('Holidays', '${data.totalHolidays}'),
        (
          'Total break time',
          AppFormatters.formatMinutes(data.totalBreakMinutes),
        ),
        (
          'Approved field work',
          AppFormatters.formatMinutes(data.totalApprovedOfficialWorkMinutes),
        ),
        (
          'Average daily hours',
          '${data.averageWorkingHours.toStringAsFixed(1)} h',
        ),
      ]),
    ],
  );
}
