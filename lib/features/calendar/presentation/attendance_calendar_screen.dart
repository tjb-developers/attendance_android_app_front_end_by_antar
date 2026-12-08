import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/domain/attendance_event.dart';
import '../../attendance/domain/attendance_session.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/presentation/duty_header.dart';
import '../../leave/providers/leave_provider.dart';
import '../../reports/domain/report_models.dart';
import '../../reports/providers/reports_provider.dart';

enum _Mark {
  onTime(portalGreen),
  late(portalRose),
  holiday(Color(0xfff59e0b)),
  leave(portalIndigo),
  pending(Color(0xffa855f7)),
  absent(Color(0xff94a3b8)),
  off(Color(0xffd8e1ec)),
  empty(Color(0xffe2e8f0));

  const _Mark(this.color);
  final Color color;
}

class AttendanceCalendarScreen extends ConsumerStatefulWidget {
  const AttendanceCalendarScreen({super.key});
  @override
  ConsumerState<AttendanceCalendarScreen> createState() =>
      _AttendanceCalendarState();
}

class _AttendanceCalendarState extends ConsumerState<AttendanceCalendarScreen> {
  late DateTime _selected;
  @override
  void initState() {
    super.initState();
    _selected = DateUtils.dateOnly(DateTime.now());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(reportsProvider.notifier).selectDate(_selected);
      _loadMonth(_selected);
    });
  }

  Future<void> _loadMonth(DateTime date) async {
    final empId = ref.read(authProvider).employee?.id;
    if (empId == null || empId.isEmpty) return;
    try {
      await ref.read(attendanceRepositoryProvider).fetchCalendar(
        from: DateTime(date.year, date.month, 1),
        to: DateTime(date.year, date.month + 1, 0),
        empId: empId,
      );
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _select(DateTime day) {
    setState(() => _selected = DateUtils.dateOnly(day));
    ref.read(reportsProvider.notifier).selectDate(_selected);
  }

  bool _inRange(DateTime day) =>
      day.year > 0 && day.year <= DateTime.now().year + 1;
  void _move(int months) {
    final month = DateTime(_selected.year, _selected.month + months);
    if (!_inRange(month)) return;
    final limit = DateUtils.getDaysInMonth(month.year, month.month);
    _select(DateTime(month.year, month.month, _selected.day.clamp(1, limit)));
    _loadMonth(month);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateUtils.dateOnly(DateTime.now());
    final current = ref.watch(attendanceProvider);
    final repo = ref.watch(attendanceRepositoryProvider);
    final schedule = ref.watch(officeBreakScheduleProvider);
    final reports = ref.watch(reportsProvider);
    final employee = ref.watch(authProvider.select((s) => s.employee));
    final requests = ref
        .watch(leaveProvider.select((s) => s.requests))
        .where((r) => r.employeeId == employee?.id && !r.isRejected)
        .toList();
    final workdays =
        employee?.assignedOffice?.workingDays ?? const [1, 2, 3, 4, 5];
    AttendanceSession? sessionFor(DateTime date) {
      final s = current.currentSession;
      if (s != null &&
          DateUtils.isSameDay(s.attendanceDate, date) &&
          s.employeeId == employee?.id) {
        return s;
      }
      final stored = repo.getSessionForDate(date);
      return stored?.employeeId == employee?.id ? stored : null;
    }

    int lateMinutesFor(DateTime date) {
      final calDay = repo.getCalendarDay(date);
      final fallbackStart = schedule?.scheduleStartForDate(date);
      if (calDay != null) {
        final calLate = calDay.effectiveLateMinutes(
          fallbackScheduleStart: fallbackStart,
        );
        if (calLate > 0) return calLate;
      }
      final session = sessionFor(date);
      if (session != null && fallbackStart != null) {
        final diff = session.checkInTime.difference(fallbackStart).inMinutes;
        if (diff > 0) return diff;
      }
      return 0;
    }

    int earlyExitMinutesFor(DateTime date) {
      final calDay = repo.getCalendarDay(date);
      final fallbackEnd = schedule?.scheduleEndForDate(date);
      if (calDay != null) {
        final calEarly = calDay.effectiveEarlyExitMinutes(
          fallbackScheduleEnd: fallbackEnd,
        );
        if (calEarly > 0) return calEarly;
      }
      final session = sessionFor(date);
      if (session?.checkOutTime != null && fallbackEnd != null) {
        final diff = fallbackEnd.difference(session!.checkOutTime!).inMinutes;
        if (diff > 0) return diff;
      }
      return 0;
    }

    _Mark classify(DateTime date) {
      final doj = employee?.dateOfJoining;
      if (doj != null && date.isBefore(DateUtils.dateOnly(doj))) {
        return _Mark.empty;
      }
      final calDay = repo.getCalendarDay(date);
      if (calDay != null) {
        switch (calDay.status) {
          case 'present':
          case 'in_progress':
          case 'weekly_off_worked':
          case 'holiday_worked':
            return lateMinutesFor(date) > 0 ? _Mark.late : _Mark.onTime;
          case 'official_holiday':
          case 'holiday':
            return _Mark.holiday;
          case 'on_leave':
            return _Mark.leave;
          case 'weekly_off':
            return _Mark.off;
          case 'absent':
            return _Mark.absent;
          case 'not_joined':
          case 'scheduled':
          default:
            return _Mark.empty;
        }
      }
      final request = requests
          .where(
            (r) =>
                !date.isBefore(DateUtils.dateOnly(r.startDate)) &&
                !date.isAfter(DateUtils.dateOnly(r.endDate)),
          )
          .firstOrNull;
      if (request != null) {
        return request.isApproved ? _Mark.leave : _Mark.pending;
      }
      final report = reports.monthReport;
      if (report.month == date.month &&
          report.year == date.year &&
          report.dailyChartData.any(
            (d) => d.day == date.day && d.status == DayAttendanceStatus.holiday,
          )) {
        return _Mark.holiday;
      }
      if (!workdays.contains(date.weekday)) return _Mark.off;
      // Do not fabricate Absent if the backend did not return absent.
      return _Mark.empty;
    }

    final month = DateTime(_selected.year, _selected.month);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final marks = [
      for (var d = 1; d <= days; d++)
        classify(DateTime(month.year, month.month, d)),
    ];
    int count(_Mark mark) => marks.where((m) => m == mark).length;
    final present = count(_Mark.onTime),
        late = count(_Mark.late),
        holidays = count(_Mark.holiday);
    final total = present + late;
    final isToday = DateUtils.isSameDay(now, _selected);
    final mark = marks[_selected.day - 1];
    final session = sessionFor(_selected);
    final live =
        session != null &&
        isToday &&
        current.isCheckedIn &&
        current.currentSession?.id == session.id;
    final worked = live
        ? current.elapsedWorkingTime.inMinutes +
              (session.approvedOfficialWorkMinutes)
        : session?.confirmedWorkingMinutes ?? 0;
    final breakTime = live
        ? current.totalAccumulatedBreakTime.inMinutes
        : session?.actualBreakMinutes ?? 0;
    final od =
        (session?.approvedOfficialWorkMinutes ?? 0) +
        (session?.pendingOfficialWorkMinutes ?? 0) +
        (live ? current.elapsedOfficialWorkTime.inMinutes : 0);
    final events = live ? current.events : repo.getEventsForDate(_selected);
    final breaks = events
        .where(
          (e) =>
              e.employeeId == employee?.id &&
              (e.eventType == AttendanceEventType.teaBreakStarted ||
                  e.eventType == AttendanceEventType.automaticBreakStarted),
        )
        .length;
    final selectedCalDay = repo.getCalendarDay(_selected);
    final doj = employee?.dateOfJoining;
    final isNotJoinedSelected =
        (doj != null && _selected.isBefore(DateUtils.dateOnly(doj))) ||
        selectedCalDay?.status.toLowerCase() == 'not_joined';
    final selectedLateMin = lateMinutesFor(_selected);
    final selectedEarlyMin = earlyExitMinutesFor(_selected);
    final dayStatus = switch (mark) {
      _Mark.onTime => 'On Time',
      _Mark.late =>
        selectedLateMin > 0
            ? 'Late (${AppFormatters.formatMinutes(selectedLateMin)})'
            : 'Late Arrival',
      _Mark.holiday => 'Holiday',
      _Mark.leave => 'Approved Leave',
      _Mark.pending => 'Pending Leave',
      _Mark.off => 'Weekly Off',
      _Mark.absent => 'Absent',
      _Mark.empty =>
        isNotJoinedSelected ? 'Not Joined' : 'Not Specified',
    };
    return Scaffold(
      backgroundColor: const Color(0xfff3f6fa),
      body: PortalList(
        onRefresh: () async {
          await _loadMonth(_selected);
          ref.read(reportsProvider.notifier).refresh();
        },
        header: DutyHeader(
          kind: current.isCheckedIn
              ? DutyHeaderKind.working
              : DutyHeaderKind.checkIn,
          overlap: 0,
        ),
        children: [
          PortalHeading(
            'Attendance Logs',
            trailing: PortalPill(
              doj != null
                  ? 'DOJ: ${DateFormat('dd MMM yyyy').format(doj)}'
                  : 'DOJ: Not Set',
              color: portalNavy,
              background: const Color(0xffe2e8f0),
            ),
          ),
          PortalCard(
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      color: portalBlue,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        DateFormat.yMMMM().format(month),
                        style: portalType(14, weight: FontWeight.w700),
                      ),
                    ),
                    _MonthButton(
                      icon: Icons.chevron_left_rounded,
                      label: 'Previous month',
                      onTap: _inRange(DateTime(month.year, month.month - 1))
                          ? () => _move(-1)
                          : null,
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => _select(now),
                      child: const PortalPill(
                        'Today',
                        color: portalNavy,
                        background: Color(0xfff1f5f9),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _MonthButton(
                      icon: Icons.chevron_right_rounded,
                      label: 'Next month',
                      onTap: _inRange(DateTime(month.year, month.month + 1))
                          ? () => _move(1)
                          : null,
                    ),
                  ],
                ),
                const Divider(height: 24, color: portalLine),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CalendarStat(
                        label: 'Present',
                        value: '$present',
                        badge: total == 0
                            ? '—'
                            : '${(100 * present / total).round()}%',
                        color: portalGreen,
                        icon: Icons.check_circle_outline,
                      ),
                      const SizedBox(width: 9),
                      _CalendarStat(
                        label: 'Late Arrival',
                        value: '$late',
                        badge: selectedLateMin > 0
                            ? AppFormatters.formatMinutes(selectedLateMin)
                            : 'Late',
                        color: portalRose,
                        icon: Icons.schedule_rounded,
                      ),
                      const SizedBox(width: 9),
                      _CalendarStat(
                        label: 'Gazetted Holiday',
                        value: '$holidays',
                        badge: 'RH/GH',
                        color: const Color(0xffd97706),
                        icon: Icons.event_busy_outlined,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          PortalCard(
            radius: 24,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragEnd: (d) {
                final velocity = d.primaryVelocity ?? 0;
                if (velocity.abs() > 100) _move(velocity < 0 ? 1 : -1);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 5,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      for (final (label, color) in [
                        ('Present ($present)', portalGreen),
                        ('Late ($late)', portalRose),
                        ('Holiday ($holidays)', const Color(0xfff59e0b)),
                        ('Leave (${count(_Mark.leave)})', portalIndigo),
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 8, color: color),
                            const SizedBox(width: 3),
                            Text(
                              label,
                              style: portalType(10, color: portalMuted),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const Divider(height: 22, color: portalLine),
                  Row(
                    children: [
                      for (final name in const [
                        'MON',
                        'TUE',
                        'WED',
                        'THU',
                        'FRI',
                        'SAT',
                        'SUN',
                      ])
                        Expanded(
                          child: Text(
                            name,
                            textAlign: TextAlign.center,
                            style: portalType(
                              10.5,
                              color: const Color(0xff94a3b8),
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  for (
                    var week = 0;
                    week < ((month.weekday - 1 + days) / 7).ceil();
                    week++
                  )
                    Row(
                      children: [
                        for (var weekday = 0; weekday < 7; weekday++)
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final date = DateTime(
                                  month.year,
                                  month.month,
                                  2 - month.weekday + week * 7 + weekday,
                                );
                                final inMonth = date.month == month.month,
                                    selected = DateUtils.isSameDay(
                                      date,
                                      _selected,
                                    );
                                final d = inMonth
                                    ? marks[date.day - 1]
                                    : _Mark.empty;
                                final accent =
                                    d == _Mark.holiday ||
                                    d == _Mark.leave ||
                                    d == _Mark.pending;
                                return Semantics(
                                  button: true,
                                  selected: selected,
                                  label: AppFormatters.formatDate(date),
                                  child: InkWell(
                                    onTap: _inRange(date)
                                        ? () => _select(date)
                                        : null,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                        vertical: 2,
                                      ),
                                      constraints: const BoxConstraints(
                                        minHeight: 40,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? portalNavy
                                            : accent
                                            ? d.color.withValues(alpha: .06)
                                            : null,
                                        borderRadius: BorderRadius.circular(12),
                                        border: selected
                                            ? Border.all(
                                                color: portalTeal,
                                                width: 2,
                                              )
                                            : null,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            '${date.day}',
                                            style: portalType(
                                              12,
                                              color: selected
                                                  ? Colors.white
                                                  : !inMonth || d == _Mark.off
                                                  ? const Color(0xffa0afbf)
                                                  : accent
                                                  ? d.color
                                                  : portalInk,
                                              weight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Icon(
                                            Icons.circle,
                                            size: 5.5,
                                            color: !inMonth
                                                ? Colors.transparent
                                                : d.color,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          PortalCard(
            radius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortalHeading(
                  isToday ? "Today's Attendance Summary" : 'Attendance Summary',
                  trailing: PortalPill(
                    dayStatus,
                    color: mark == _Mark.empty ? portalBlue : mark.color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppFormatters.dayDateFormat.format(_selected),
                  style: portalType(11, color: portalMuted),
                ),
                const Divider(height: 24, color: portalLine),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DayValue(
                      'Check-In',
                      AppFormatters.formatTime(session?.checkInTime),
                      'Office punch',
                      Icons.login,
                      portalGreen,
                    ),
                    const SizedBox(width: 7),
                    _DayValue(
                      'Break',
                      AppFormatters.formatMinutes(breakTime),
                      '$breaks session${breaks == 1 ? "" : "s"}',
                      Icons.coffee_outlined,
                      portalAmber,
                    ),
                    const SizedBox(width: 7),
                    _DayValue(
                      'Field Work',
                      AppFormatters.formatMinutes(od),
                      'Field work',
                      Icons.commute,
                      portalIndigo,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Material(
                  color: const Color(0xfff1f5f9),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: () => context.push('/attendance-details'),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const PortalIcon(
                            Icons.timelapse,
                            size: 31,
                            iconSize: 16,
                            radius: 18,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppFormatters.formatMinutes(worked),
                                  style: portalType(
                                    13,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Effective Worked Hours',
                                  style: portalType(10, color: portalMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppFormatters.formatTime(session?.checkOutTime),
                                style: portalType(11, weight: FontWeight.w700),
                              ),
                              Text(
                                selectedEarlyMin > 0
                                    ? 'Early Exit (${AppFormatters.formatMinutes(selectedEarlyMin)})'
                                    : 'Last Out Punch',
                                style: portalType(
                                  10,
                                  color: selectedEarlyMin > 0
                                      ? portalRose
                                      : portalMuted,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: PortalIcon(
        icon,
        color: onTap == null ? Colors.grey : portalMuted,
        size: 28,
        iconSize: 16,
        radius: 20,
        fill: const Color(0xfff1f5f9),
      ),
    ),
  );
}

class _CalendarStat extends StatelessWidget {
  const _CalendarStat({
    required this.label,
    required this.value,
    required this.badge,
    required this.color,
    required this.icon,
  });
  final String label, value, badge;
  final Color color;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(minHeight: 98),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 3),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PortalPill(badge, color: color, size: 9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Spacer(),
          Text(
            int.tryParse(value)?.toString().padLeft(2, '0') ?? value,
            style: portalType(18, weight: FontWeight.w800),
          ),
          Text(label, style: portalType(10.5, color: portalMuted)),
        ],
      ),
    ),
  );
}

class _DayValue extends StatelessWidget {
  const _DayValue(this.label, this.value, this.note, this.icon, this.color);
  final String label, value, note;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xfff8fafc),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: portalLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(label, style: portalType(10, color: portalMuted)),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(value, style: portalType(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(note, style: portalType(10, color: color)),
        ],
      ),
    ),
  );
}
