import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/domain/attendance_interval.dart';
import '../../attendance/domain/attendance_state.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';
import 'duty_header.dart';
import 'widgets/attendance_status_card.dart';
import 'widgets/attendance_summary_cards.dart';
import 'widgets/compact_timeline.dart';

final _breakReasonProvider = StateProvider<String>((ref) {
  ref.watch(
    attendanceProvider.select(
      (s) => s.intervals
          .where(
            (i) =>
                (i.intervalType == IntervalType.teaBreak ||
                    i.intervalType == IntervalType.automaticBreak) &&
                i.isActive,
          )
          .lastOrNull
          ?.id,
    ),
  );
  return 'Lunch';
});

class ActiveDutyLayout extends ConsumerWidget {
  const ActiveDutyLayout({
    super.key,
    required this.state,
    required this.isBreak,
    required this.insideOffice,
    required this.onAction,
    this.details,
  });
  final AttendanceState state;
  final bool isBreak, insideOffice;
  final VoidCallback? onAction;
  final String? details;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = isBreak ? state.isOnBreak : state.isOnOfficialWork;
    final color = isBreak ? portalAmber : portalIndigo;
    final icon = isBreak ? Icons.coffee_outlined : Icons.commute_rounded;
    const allowance = AppConstants.dailyStandardBreakAllowanceMinutes;
    final current = state.intervals
        .where(
          (i) =>
              i.isActive &&
              (isBreak
                  ? i.intervalType == IntervalType.teaBreak ||
                        i.intervalType == IntervalType.automaticBreak
                  : i.intervalType == IntervalType.officialWork),
        )
        .lastOrNull;
    final officerId = ref.watch(authProvider.select((s) => s.employee?.id));
    final duty = isBreak
        ? null
        : ref
              .read(attendanceRepositoryProvider)
              .getOfficialDutyRequests()
              .where((r) => r.employeeId == officerId && r.endTime == null)
              .lastOrNull;
    final reason = ref.watch(_breakReasonProvider);
    final start = AppFormatters.formatTime(
      current?.startTime ?? duty?.startTime,
    );
    final storedReason = duty?.reason ?? details;
    final fieldLabel =
        storedReason == null || storedReason.toLowerCase() == 'office out duty'
        ? 'Field Work'
        : storedReason;
    final button = isBreak
        ? (active ? 'Resume work' : 'Start Break')
        : (active ? 'Finish field work' : 'Start field work');
    return Scaffold(
      extendBody: true,
      backgroundColor: isBreak
          ? const Color(0xfffaf7f2)
          : const Color(0xfff4f5fb),
      bottomNavigationBar: PortalNav(
        selected: isBreak ? '/tea-break' : '/active-office-work',
        accent: color,
        punchIcon: icon,
      ),
      body: PortalList(
        header: DutyHeader(
          kind: isBreak ? DutyHeaderKind.onBreak : DutyHeaderKind.outDuty,
          sessionActive: active,
          locationLabel: duty?.destination,
          overlap: 12,
        ),
        children: [
          SessionPanel(
            color: color,
            tag: isBreak ? 'Tea & Lunch Break' : fieldLabel,
            tagIcon: isBreak
                ? Icons.local_cafe_outlined
                : Icons.account_balance_outlined,
            status: active
                ? (isBreak ? 'Clock Running' : 'Field work active')
                : 'Ready',
            title: isBreak ? 'Break Duration Elapsed' : 'Field work duration',
            duration: active
                ? (isBreak
                      ? state.elapsedBreakTime
                      : state.elapsedOfficialWorkTime)
                : Duration.zero,
            timerIcon: isBreak
                ? Icons.timer_outlined
                : Icons.directions_run_rounded,
            detail: !active
                ? (isBreak
                      ? 'Daily break allowance: ${allowance}m'
                      : 'Record an official field visit')
                : isBreak
                ? 'Started at $start • Max Policy Allowance: ${allowance}m'
                : 'Departed at $start • ${duty?.destination ?? "Field work"}',
            icon: icon,
            label: active ? (isBreak ? 'ON BREAK' : 'FIELD WORK') : 'READY',
            caption: !active
                ? (isBreak
                      ? 'Start a break to pause the duty timer'
                      : 'Start field work to record your time in the field')
                : isBreak
                ? 'Duty timer is currently paused automatically'
                : 'Field work counts toward confirmed hours after office approval',
            actions: PortalAction(
              button,
              onTap: onAction,
              loading: state.isLoading,
              icon: isBreak
                  ? Icons.play_circle_outline_rounded
                  : Icons.check_circle,
              gradient: LinearGradient(
                colors: isBreak
                    ? const [Color(0xff059669), Color(0xff0f766e)]
                    : const [Color(0xff4338ca), Color(0xff3730a3)],
              ),
              color: Colors.white,
              height: 48,
              radius: 16,
              fontSize: 14,
              bold: true,
            ),
            hint: isBreak
                ? (insideOffice
                      ? 'Resuming duty will restart your primary shift clock'
                      : 'Return to the office area to end break')
                : (insideOffice
                      ? 'Finishing field work resumes your primary shift clock'
                      : 'Return to the office area to finish field work'),
          ),
          if (isBreak)
            PortalCard(
              radius: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PortalHeading(
                    "Today's Break Usage Summary",
                    uppercase: true,
                    color: portalMuted,
                    trailing: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Break policy'),
                          content: const Text(
                            'The daily standard allowance is 60 minutes. All breaks count toward the daily total.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                      child: Text(
                        'Policy Rules',
                        style: portalType(
                          12,
                          color: portalAmber,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DutyMetric(
                          label: 'Current Session',
                          value: '${state.elapsedBreakTime.inMinutes} min',
                          note: '$reason break',
                          icon: Icons.hourglass_top,
                          color: portalAmber,
                          tint: const Color(0xfffffbef),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DutyMetric(
                          label: 'Remaining Quota',
                          value: '${state.remainingStandardBreakMinutes} min',
                          note: 'From ${allowance}m official cap',
                          icon: Icons.timelapse,
                          color: portalMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Switch Break Reason:',
                    style: portalType(11, color: portalMuted),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      for (final item in const [
                        'Lunch',
                        'Tea',
                        'Personal / Med',
                      ]) ...[
                        if (item != 'Lunch') const SizedBox(width: 6),
                        Expanded(
                          child: PortalAction(
                            item,
                            height: 30,
                            fontSize: 11,
                            fill: reason == item
                                ? const Color(0xfff59e0b)
                                : const Color(0xfff1f5f9),
                            color: reason == item ? Colors.white : portalBlue,
                            onTap: active
                                ? () =>
                                      ref
                                              .read(
                                                _breakReasonProvider.notifier,
                                              )
                                              .state =
                                          item
                                : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          CompactTimeline(
            events: state.events,
            sessionColor: color,
            breakReason: isBreak ? reason : null,
          ),
          AttendanceSummaryCards(
            state: state,
            breakReason: isBreak ? reason : null,
          ),
        ],
      ),
    );
  }
}
