import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/report_models.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/domain/attendance_interval.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';

enum ReportSegment { week, month, year }

class ReportsState {
  final ReportSegment selectedSegment;
  final DateTime selectedDate;
  final int selectedMonth;
  final int selectedYear;
  final DayReportData dayReport;
  final WeekReportData weekReport;
  final MonthReportData monthReport;
  final YearReportData yearReport;
  final bool isLoading;

  const ReportsState({
    this.selectedSegment = ReportSegment.week,
    required this.selectedDate,
    required this.selectedMonth,
    required this.selectedYear,
    required this.dayReport,
    required this.weekReport,
    required this.monthReport,
    required this.yearReport,
    this.isLoading = false,
  });

  ReportsState copyWith({
    ReportSegment? selectedSegment,
    DateTime? selectedDate,
    int? selectedMonth,
    int? selectedYear,
    DayReportData? dayReport,
    WeekReportData? weekReport,
    MonthReportData? monthReport,
    YearReportData? yearReport,
    bool? isLoading,
  }) {
    return ReportsState(
      selectedSegment: selectedSegment ?? this.selectedSegment,
      selectedDate: selectedDate ?? this.selectedDate,
      selectedMonth: selectedMonth ?? this.selectedMonth,
      selectedYear: selectedYear ?? this.selectedYear,
      dayReport: dayReport ?? this.dayReport,
      weekReport: weekReport ?? this.weekReport,
      monthReport: monthReport ?? this.monthReport,
      yearReport: yearReport ?? this.yearReport,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class ReportsNotifier extends StateNotifier<ReportsState> {
  final AttendanceRepository _repository;
  final String? _employeeId;
  final DateTime? _dateOfJoining;

  ReportsNotifier(
    this._repository, {
    String? employeeId,
    DateTime? dateOfJoining,
  }) : _employeeId = employeeId,
       _dateOfJoining = dateOfJoining,
       super(
         ReportsState(
           selectedDate: DateTime.now(),
           selectedMonth: DateTime.now().month,
           selectedYear: DateTime.now().year,
           dayReport: _generateDayReport(
             DateTime.now(),
             _repository,
             dateOfJoining: dateOfJoining,
           ),
           weekReport: _generateWeekReport(
             DateTime.now(),
             _repository,
             dateOfJoining: dateOfJoining,
           ),
           monthReport: _generateMonthReport(
             DateTime.now().year,
             DateTime.now().month,
             _repository,
             dateOfJoining: dateOfJoining,
           ),
           yearReport: _generateYearReport(
             DateTime.now().year,
             _repository,
             dateOfJoining: dateOfJoining,
           ),
         ),
       ) {
    if (employeeId != null && employeeId.isNotEmpty) {
      Future.microtask(refreshFromBackend);
    }
  }

  Future<void> refreshFromBackend() async {
    final now = DateTime.now();
    final weekStart = state.weekReport.startOfWeek;
    final weekEnd = state.weekReport.endOfWeek;
    final selectedMonthStart = DateTime(
      state.selectedYear,
      state.selectedMonth,
      1,
    );
    final selectedMonthEnd = DateTime(
      state.selectedYear,
      state.selectedMonth + 1,
      0,
    );
    await _fetchRangeAndRefresh(selectedMonthStart, selectedMonthEnd);
    final needsWeekFetch =
        weekStart.isBefore(selectedMonthStart) ||
        weekEnd.isAfter(selectedMonthEnd);
    if (needsWeekFetch) {
      await _fetchRangeAndRefresh(weekStart, weekEnd);
    }
    if (now.year != state.selectedYear || now.month != state.selectedMonth) {
      await _fetchRangeAndRefresh(
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 0),
      );
    }
  }

  Future<void> _fetchRangeAndRefresh(DateTime from, DateTime to) async {
    final empId = _employeeId;
    if (empId == null || empId.isEmpty) return;
    try {
      await _repository.fetchCalendar(from: from, to: to, empId: empId);
      if (mounted) refresh();
    } catch (_) {}
  }

  void selectSegment(ReportSegment segment) {
    state = state.copyWith(selectedSegment: segment);
  }

  void selectDate(DateTime date) {
    final dayReport = _generateDayReport(
      date,
      _repository,
      dateOfJoining: _dateOfJoining,
    );
    state = state.copyWith(selectedDate: date, dayReport: dayReport);
  }

  void selectWeek(DateTime date) {
    final weekReport = _generateWeekReport(
      date,
      _repository,
      dateOfJoining: _dateOfJoining,
    );
    state = state.copyWith(selectedDate: date, weekReport: weekReport);
    _fetchRangeAndRefresh(weekReport.startOfWeek, weekReport.endOfWeek);
  }

  void selectMonthYear(int year, int month) {
    final monthReport = _generateMonthReport(
      year,
      month,
      _repository,
      dateOfJoining: _dateOfJoining,
    );
    state = state.copyWith(
      selectedYear: year,
      selectedMonth: month,
      monthReport: monthReport,
    );
    _fetchRangeAndRefresh(
      DateTime(year, month, 1),
      DateTime(year, month + 1, 0),
    );
  }

  void selectYear(int year) {
    final yearReport = _generateYearReport(
      year,
      _repository,
      dateOfJoining: _dateOfJoining,
    );
    state = state.copyWith(selectedYear: year, yearReport: yearReport);
  }

  void refresh() {
    if (!mounted) return;
    state = state.copyWith(
      dayReport: _generateDayReport(
        state.selectedDate,
        _repository,
        dateOfJoining: _dateOfJoining,
      ),
      weekReport: _generateWeekReport(
        state.selectedDate,
        _repository,
        dateOfJoining: _dateOfJoining,
      ),
      monthReport: _generateMonthReport(
        state.selectedYear,
        state.selectedMonth,
        _repository,
        dateOfJoining: _dateOfJoining,
      ),
      yearReport: _generateYearReport(
        state.selectedYear,
        _repository,
        dateOfJoining: _dateOfJoining,
      ),
    );
  }

  static DayReportData _generateDayReport(
    DateTime date,
    AttendanceRepository repo, {
    DateTime? dateOfJoining,
  }) {
    final targetDate = DateTime(date.year, date.month, date.day);

    if (dateOfJoining != null) {
      final dojOnly = DateTime(
        dateOfJoining.year,
        dateOfJoining.month,
        dateOfJoining.day,
      );
      if (targetDate.isBefore(dojOnly)) {
        return DayReportData(
          date: date,
          status: DayAttendanceStatus.notJoined,
        );
      }
    }

    final calDay = repo.getCalendarDay(targetDate);
    final session = repo.getSessionForDate(targetDate);

    if (calDay != null) {
      final otMin = calDay.creditedOvertimeMinutes;
      final otVerified =
          otMin > 0 &&
          (calDay.overtimeReviewComplete ||
              calDay.approvedOvertimeMinutes > 0 ||
              calDay.overtimeStatus?.toLowerCase() == 'approved');
      final s = calDay.status.toLowerCase();
      final DayAttendanceStatus status;
      if (s == 'not_joined') {
        status = DayAttendanceStatus.notJoined;
      } else if (s == 'weekly_off') {
        status = DayAttendanceStatus.weeklyOff;
      } else if (s == 'official_holiday' || s == 'holiday') {
        status = DayAttendanceStatus.holiday;
      } else if (s == 'on_leave' || calDay.hasApprovedLeave) {
        status = DayAttendanceStatus.approvedLeave;
      } else if (s == 'absent') {
        status = DayAttendanceStatus.absent;
      } else if ((calDay.persistedAttendance && calDay.checkInAt != null) ||
          s == 'present' ||
          s == 'in_progress' ||
          s == 'holiday_worked' ||
          s == 'weekly_off_worked') {
        status = DayAttendanceStatus.present;
      } else {
        // Do not fabricate Absent if the backend did not return absent.
        status = DayAttendanceStatus.noAttendance;
      }

      if (status == DayAttendanceStatus.notJoined) {
        return DayReportData(
          date: date,
          status: DayAttendanceStatus.notJoined,
        );
      }

      final apiWork = calDay.effectiveWorkMinutes;
      final sessionWork = session?.confirmedWorkingMinutes ?? 0;
      final workMin = apiWork > 0 ? apiWork : sessionWork;
      return DayReportData(
        date: date,
        status: status,
        checkIn: calDay.checkInAt?.toLocal() ?? session?.checkInTime,
        checkOut: calDay.checkOutAt?.toLocal() ?? session?.checkOutTime,
        workingMinutes: calDay.regularWorkDuration > 0
            ? calDay.regularWorkDuration
            : (session?.officeWorkingMinutes ?? 0),
        breakMinutes: calDay.breakDuration > 0
            ? calDay.breakDuration
            : (session?.actualBreakMinutes ?? 0),
        approvedOfficialWorkMinutes: calDay.approvedOfficialWorkMinutes > 0
            ? calDay.approvedOfficialWorkMinutes
            : (session?.approvedOfficialWorkMinutes ?? 0),
        pendingOfficialWorkMinutes: calDay.pendingOfficialWorkMinutes > 0
            ? calDay.pendingOfficialWorkMinutes
            : (session?.pendingOfficialWorkMinutes ?? 0),
        confirmedWorkingMinutes: workMin,
        overtimeMinutes: otMin,
        overtimeVerified: otVerified,
        events: repo.getEventsForDate(targetDate),
      );
    }

    // 1. Weekly off check (Saturday=6, Sunday=7)
    if (date.weekday == 6 || date.weekday == 7) {
      return DayReportData(
        date: date,
        status: DayAttendanceStatus.weeklyOff,
      );
    }

    // 2. Check actual approved or pending leave requests
    final leaveRequests = repo.getLeaveRequests();
    final isApprovedLeave = leaveRequests.any((req) =>
        req.status == ApprovalStatus.approved &&
        !targetDate.isBefore(DateTime(req.startDate.year, req.startDate.month, req.startDate.day)) &&
        !targetDate.isAfter(DateTime(req.endDate.year, req.endDate.month, req.endDate.day)));

    if (isApprovedLeave) {
      return DayReportData(
        date: date,
        status: DayAttendanceStatus.approvedLeave,
      );
    }

    final isPendingLeave = leaveRequests.any((req) =>
        req.status == ApprovalStatus.pending &&
        !targetDate.isBefore(DateTime(req.startDate.year, req.startDate.month, req.startDate.day)) &&
        !targetDate.isAfter(DateTime(req.endDate.year, req.endDate.month, req.endDate.day)));

    if (isPendingLeave) {
      return DayReportData(
        date: date,
        status: DayAttendanceStatus.pendingLeave,
      );
    }

    // 3. No API attendance record for this date -> Not Specified
    //    (Only show Present or Absent when returned by the backend API.)
    return DayReportData(
      date: date,
      status: DayAttendanceStatus.noAttendance,
      workingMinutes: 0,
      breakMinutes: 0,
      approvedOfficialWorkMinutes: 0,
      pendingOfficialWorkMinutes: 0,
      confirmedWorkingMinutes: 0,
      events: const [],
    );
  }

  static WeekReportData _generateWeekReport(
    DateTime referenceDate,
    AttendanceRepository repo, {
    DateTime? dateOfJoining,
  }) {
    final refDay = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final monday = refDay.subtract(Duration(days: refDay.weekday - 1));
    final daysList = <WeekDayDataPoint>[];
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    int totalWorkingMinutes = 0;
    int totalBreakMinutes = 0;
    int totalOvertimeMinutes = 0;
    bool allOvertimeVerified = true;
    int presentDays = 0;
    int workingDays = 0;
    int absentDays = 0;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (int i = 0; i < 7; i++) {
      final curDate = DateTime(monday.year, monday.month, monday.day + i);
      final dayReport = _generateDayReport(
        curDate,
        repo,
        dateOfJoining: dateOfJoining,
      );
      final isPastOrToday = !curDate.isAfter(today);

      if (dayReport.status != DayAttendanceStatus.weeklyOff &&
          dayReport.status != DayAttendanceStatus.holiday &&
          dayReport.status != DayAttendanceStatus.notJoined) {
        workingDays++;
        if (dayReport.status == DayAttendanceStatus.present &&
            isPastOrToday) {
          presentDays++;
          totalWorkingMinutes += dayReport.confirmedWorkingMinutes;
          totalBreakMinutes += dayReport.breakMinutes;
          if (dayReport.overtimeMinutes > 0) {
            totalOvertimeMinutes += dayReport.overtimeMinutes;
            if (!dayReport.overtimeVerified) allOvertimeVerified = false;
          }
        } else if (dayReport.status == DayAttendanceStatus.absent && isPastOrToday) {
          absentDays++;
        }
      }

      daysList.add(
        WeekDayDataPoint(
          date: curDate,
          dayName: dayNames[i],
          workingHours: dayReport.confirmedWorkingMinutes / 60.0,
          breakMinutes: dayReport.breakMinutes,
          overtimeMinutes: dayReport.overtimeMinutes,
          overtimeVerified: dayReport.overtimeVerified,
          status: dayReport.status,
        ),
      );
    }

    final double avgHours = presentDays > 0 ? (totalWorkingMinutes / 60.0) / presentDays : 0.0;

    return WeekReportData(
      startOfWeek: monday,
      endOfWeek: monday.add(const Duration(days: 6)),
      workingDays: workingDays,
      presentDays: presentDays,
      absentDays: absentDays,
      totalWorkingMinutes: totalWorkingMinutes,
      totalBreakMinutes: totalBreakMinutes,
      totalOvertimeMinutes: totalOvertimeMinutes,
      overtimeVerified: totalOvertimeMinutes > 0 && allOvertimeVerified,
      averageWorkingHours: avgHours,
      days: daysList,
    );
  }

  static MonthReportData _generateMonthReport(
    int year,
    int month,
    AttendanceRepository repo, {
    DateTime? dateOfJoining,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final dailyPoints = <MonthDailyDataPoint>[];

    int workingDays = 0;
    int presentDays = 0;
    int absentDays = 0;
    int approvedLeaveDays = 0;
    int holidays = 0;
    int weeklyOffs = 0;
    int notJoinedDays = 0;

    int totalWorkMinutes = 0;
    int totalBreakMinutes = 0;
    int approvedDutyMinutes = 0;
    int totalOvertimeMinutes = 0;
    bool allOvertimeVerified = true;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (int d = 1; d <= daysInMonth; d++) {
      final curDate = DateTime(year, month, d);
      final dayReport = _generateDayReport(
        curDate,
        repo,
        dateOfJoining: dateOfJoining,
      );
      final isPastOrToday = !curDate.isAfter(today);

      switch (dayReport.status) {
        case DayAttendanceStatus.notJoined:
          notJoinedDays++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: DayAttendanceStatus.notJoined));
        case DayAttendanceStatus.weeklyOff:
          weeklyOffs++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: DayAttendanceStatus.weeklyOff));
        case DayAttendanceStatus.holiday:
          holidays++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: DayAttendanceStatus.holiday));
        case DayAttendanceStatus.approvedLeave:
          workingDays++;
          approvedLeaveDays++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: DayAttendanceStatus.approvedLeave));
        case DayAttendanceStatus.present:
          workingDays++;
          if (isPastOrToday && dayReport.confirmedWorkingMinutes > 0) {
            presentDays++;
            totalWorkMinutes += dayReport.confirmedWorkingMinutes;
            totalBreakMinutes += dayReport.breakMinutes;
            approvedDutyMinutes += dayReport.approvedOfficialWorkMinutes;
            if (dayReport.overtimeMinutes > 0) {
              totalOvertimeMinutes += dayReport.overtimeMinutes;
              if (!dayReport.overtimeVerified) allOvertimeVerified = false;
            }
          }
          dailyPoints.add(MonthDailyDataPoint(
            day: d,
            workingHours: dayReport.confirmedWorkingMinutes / 60.0,
            status: DayAttendanceStatus.present,
          ));
        case DayAttendanceStatus.absent:
          workingDays++;
          if (isPastOrToday) absentDays++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: DayAttendanceStatus.absent));
        case DayAttendanceStatus.pendingLeave:
        case DayAttendanceStatus.noAttendance:
          workingDays++;
          dailyPoints.add(MonthDailyDataPoint(day: d, workingHours: 0, status: dayReport.status));
      }
    }

    final apiSummary = repo.summaryForMonth(year, month);
    if (apiSummary != null) {
      final apiWorkingDays = (apiSummary.calendarDays -
              apiSummary.weeklyOffDays -
              apiSummary.officialHolidays -
              notJoinedDays)
          .clamp(0, daysInMonth);
      final apiAvgHours = apiSummary.presentDays > 0
          ? (apiSummary.totalWorkMinutes / 60.0) / apiSummary.presentDays
          : 0.0;
      final apiOvertime = apiSummary.approvedOvertimeMinutes;
      final apiOvertimeVerified = apiOvertime > 0;
      return MonthReportData(
        year: year,
        month: month,
        workingDays: apiWorkingDays,
        presentDays: apiSummary.presentDays,
        absentDays: apiSummary.absentDays,
        approvedLeaveDays: apiSummary.leaveDays,
        holidaysCount: apiSummary.officialHolidays,
        weeklyOffsCount: apiSummary.weeklyOffDays,
        totalWorkingMinutes: apiSummary.totalWorkMinutes,
        totalBreakMinutes: totalBreakMinutes,
        approvedOfficialWorkMinutes: approvedDutyMinutes,
        totalOvertimeMinutes: apiOvertime,
        overtimeVerified: apiOvertimeVerified,
        averageWorkingHoursPerAttendedDay: apiAvgHours,
        dailyChartData: dailyPoints,
      );
    }

    final avgHours = presentDays > 0 ? (totalWorkMinutes / 60.0) / presentDays : 0.0;

    return MonthReportData(
      year: year,
      month: month,
      workingDays: workingDays,
      presentDays: presentDays,
      absentDays: absentDays,
      approvedLeaveDays: approvedLeaveDays,
      holidaysCount: holidays,
      weeklyOffsCount: weeklyOffs,
      totalWorkingMinutes: totalWorkMinutes,
      totalBreakMinutes: totalBreakMinutes,
      approvedOfficialWorkMinutes: approvedDutyMinutes,
      totalOvertimeMinutes: totalOvertimeMinutes,
      overtimeVerified: totalOvertimeMinutes > 0 && allOvertimeVerified,
      averageWorkingHoursPerAttendedDay: avgHours,
      dailyChartData: dailyPoints,
    );
  }

  static YearReportData _generateYearReport(
    int year,
    AttendanceRepository repo, {
    DateTime? dateOfJoining,
  }) {
    const monthLabels = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final monthPoints = <YearMonthlyDataPoint>[];

    int totalWorkingDays = 0;
    int totalPresentDays = 0;
    int totalAbsentDays = 0;
    int totalApprovedLeaveDays = 0;
    int totalHolidays = 0;
    int totalWorkingMin = 0;
    int totalBreakMin = 0;
    int totalApprovedDutyMin = 0;

    final now = DateTime.now();

    for (int m = 1; m <= 12; m++) {
      final monthData = _generateMonthReport(
        year,
        m,
        repo,
        dateOfJoining: dateOfJoining,
      );
      final monthWorkingHours = monthData.totalWorkingMinutes / 60.0;

      monthPoints.add(
        YearMonthlyDataPoint(
          month: m,
          monthLabel: monthLabels[m - 1],
          totalWorkingHours: monthWorkingHours,
          presentDays: monthData.presentDays,
        ),
      );

      if (year < now.year || (year == now.year && m <= now.month)) {
        totalWorkingDays += monthData.workingDays;
        totalPresentDays += monthData.presentDays;
        totalAbsentDays += monthData.absentDays;
        totalApprovedLeaveDays += monthData.approvedLeaveDays;
        totalHolidays += monthData.holidaysCount;
        totalWorkingMin += monthData.totalWorkingMinutes;
        totalBreakMin += monthData.totalBreakMinutes;
        totalApprovedDutyMin += monthData.approvedOfficialWorkMinutes;
      }
    }

    final avgHours = totalPresentDays > 0 ? (totalWorkingMin / 60.0) / totalPresentDays : 0.0;

    return YearReportData(
      year: year,
      totalWorkingDays: totalWorkingDays,
      totalPresentDays: totalPresentDays,
      totalAbsentDays: totalAbsentDays,
      totalApprovedLeaveDays: totalApprovedLeaveDays,
      totalHolidays: totalHolidays,
      totalWorkingMinutes: totalWorkingMin,
      totalBreakMinutes: totalBreakMin,
      totalApprovedOfficialWorkMinutes: totalApprovedDutyMin,
      averageWorkingHours: avgHours,
      monthlyChartData: monthPoints,
    );
  }
}

final reportsProvider = StateNotifierProvider<ReportsNotifier, ReportsState>((ref) {
  final repo = ref.watch(attendanceRepositoryProvider);
  final empId = ref.watch(authProvider.select((s) => s.employee?.id));
  final doj = ref.watch(authProvider.select((s) => s.employee?.dateOfJoining));
  final notifier = ReportsNotifier(
    repo,
    employeeId: empId,
    dateOfJoining: doj,
  );
  ref.listen(
    attendanceProvider.select(
      (s) => (
        s.currentSession?.id,
        s.currentSession?.activeStatus,
        s.currentSession?.confirmedWorkingMinutes,
      ),
    ),
    (_, _) => notifier.refresh(),
  );
  return notifier;
});
