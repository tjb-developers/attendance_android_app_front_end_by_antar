import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/portal_widgets.dart';
import '../../domain/report_models.dart';
import 'report_components.dart';

class WeekReportView extends StatelessWidget {
  const WeekReportView({
    super.key,
    required this.data,
    required this.onPickWeek,
  });
  final WeekReportData data;
  final VoidCallback onPickWeek;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ReportPeriod(
        period:
            '${DateFormat.MMMd().format(data.startOfWeek)} – ${DateFormat.yMMMd().format(data.endOfWeek)}',
        onPick: onPickWeek,
        hours: AppFormatters.formatMinutes(data.totalWorkingMinutes),
        secondary: 'Days present',
        value: '${data.presentDays} / ${data.workingDays}',
      ),
      const SizedBox(height: 14),
      ReportFigures('Weekly summary', [
        (
          'Average daily hours',
          '${data.averageWorkingHours.toStringAsFixed(1)} h',
        ),
        (
          'Total break time',
          AppFormatters.formatMinutes(data.totalBreakMinutes),
        ),
        (
          'Overtime',
          data.totalOvertimeMinutes > 0
              ? '${AppFormatters.formatMinutes(data.totalOvertimeMinutes)} (${data.overtimeVerified ? 'Verified' : 'Unverified'})'
              : '0 min',
        ),
      ]),
      const SizedBox(height: 14),
      PortalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PortalHeading(
              'Daily attendance',
              icon: Icons.calendar_today_outlined,
            ),
            for (final d in data.days) ...[
              const Divider(height: 20, color: portalLine),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEE, d MMM').format(d.date),
                          style: portalType(13, weight: FontWeight.w600),
                        ),
                        Text(
                          d.status.displayName,
                          style: portalType(
                            11,
                            color: d.status == DayAttendanceStatus.absent
                                ? portalRose
                                : portalMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${d.workingHours.toStringAsFixed(1)} h',
                          style: portalType(
                            14,
                            color: portalTeal,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Break ${d.breakMinutes} min',
                          style: portalType(11, color: portalMuted),
                        ),
                        if (d.overtimeMinutes > 0)
                          Text(
                            'OT ${d.overtimeMinutes} min (${d.overtimeVerified ? 'Verified' : 'Unverified'})',
                            style: portalType(
                              11,
                              color: d.overtimeVerified
                                  ? portalGreen
                                  : portalAmber,
                              weight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
