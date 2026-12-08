class CalendarDay {
  final String day;
  final String? attendanceId;
  final String? actualOfficeId;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final DateTime? scheduleStartAt;
  final DateTime? scheduleEndAt;
  final DateTime? breakStartAt;
  final DateTime? breakEndAt;
  final DateTime? officeVisitStartAt;
  final DateTime? officeVisitEndAt;
  final String? officeVisitReason;
  final int regularWorkDuration;
  final int totalWorkDuration;
  final int creditedWorkMinutes;
  final int totalOvertimeDuration;
  final int overtimeDuration;
  final String? overtimeStatus;
  final int lateDuration;
  final int earlyExitDuration;
  final int breakDuration;
  final int officeVisitDuration;
  final String? officeId;
  final String dayType;
  final int pendingOvertimeMinutes;
  final int approvedOvertimeMinutes;
  final int rejectedOvertimeMinutes;
  final bool overtimeReviewComplete;
  final int approvedOfficialWorkMinutes;
  final int pendingOfficialWorkMinutes;
  final String? officeVisitReviewStatus;
  final bool hasApprovedLeave;
  final String status;
  final bool persistedAttendance;

  const CalendarDay({
    required this.day,
    this.attendanceId,
    this.actualOfficeId,
    this.checkInAt,
    this.checkOutAt,
    this.scheduleStartAt,
    this.scheduleEndAt,
    this.breakStartAt,
    this.breakEndAt,
    this.officeVisitStartAt,
    this.officeVisitEndAt,
    this.officeVisitReason,
    this.regularWorkDuration = 0,
    this.totalWorkDuration = 0,
    this.creditedWorkMinutes = 0,
    this.totalOvertimeDuration = 0,
    this.overtimeDuration = 0,
    this.overtimeStatus,
    this.lateDuration = 0,
    this.earlyExitDuration = 0,
    this.breakDuration = 0,
    this.officeVisitDuration = 0,
    this.officeId,
    this.dayType = 'working_day',
    this.pendingOvertimeMinutes = 0,
    this.approvedOvertimeMinutes = 0,
    this.rejectedOvertimeMinutes = 0,
    this.overtimeReviewComplete = false,
    this.approvedOfficialWorkMinutes = 0,
    this.pendingOfficialWorkMinutes = 0,
    this.officeVisitReviewStatus,
    this.hasApprovedLeave = false,
    this.status = 'scheduled',
    this.persistedAttendance = false,
  });

  factory CalendarDay.fromJson(Map<String, dynamic> json) {
    return CalendarDay(
      day: (json['day'] ?? '').toString(),
      attendanceId: json['attendance_id']?.toString(),
      actualOfficeId: json['actual_office_id']?.toString(),
      checkInAt: json['check_in_at'] != null
          ? DateTime.tryParse(json['check_in_at'].toString())
          : null,
      checkOutAt: json['check_out_at'] != null
          ? DateTime.tryParse(json['check_out_at'].toString())
          : null,
      scheduleStartAt: json['schedule_start_at'] != null
          ? DateTime.tryParse(json['schedule_start_at'].toString())
          : null,
      scheduleEndAt: json['schedule_end_at'] != null
          ? DateTime.tryParse(json['schedule_end_at'].toString())
          : null,
      breakStartAt: json['break_start_at'] != null
          ? DateTime.tryParse(json['break_start_at'].toString())
          : null,
      breakEndAt: json['break_end_at'] != null
          ? DateTime.tryParse(json['break_end_at'].toString())
          : null,
      officeVisitStartAt: json['office_visit_start_at'] != null
          ? DateTime.tryParse(json['office_visit_start_at'].toString())
          : null,
      officeVisitEndAt: json['office_visit_end_at'] != null
          ? DateTime.tryParse(json['office_visit_end_at'].toString())
          : null,
      officeVisitReason: json['office_visit_reason']?.toString(),
      regularWorkDuration: (json['regular_work_duration'] as num?)?.toInt() ?? 0,
      totalWorkDuration: (json['total_work_duration'] as num?)?.toInt() ?? 0,
      creditedWorkMinutes:
          (json['credited_work_minutes'] as num?)?.toInt() ?? 0,
      totalOvertimeDuration:
          (json['total_overtime_duration'] as num?)?.toInt() ?? 0,
      overtimeDuration: (json['overtime_duration'] as num?)?.toInt() ?? 0,
      overtimeStatus: json['overtime_status']?.toString(),
      lateDuration: (json['late_duration'] as num?)?.toInt() ?? 0,
      earlyExitDuration: (json['early_exit_duration'] as num?)?.toInt() ?? 0,
      breakDuration: (json['break_duration'] as num?)?.toInt() ?? 0,
      officeVisitDuration:
          (json['office_visit_duration'] as num?)?.toInt() ?? 0,
      officeId: json['office_id']?.toString(),
      dayType: (json['day_type'] ?? 'working_day').toString(),
      pendingOvertimeMinutes:
          (json['pending_overtime_minutes'] as num?)?.toInt() ?? 0,
      approvedOvertimeMinutes:
          (json['approved_overtime_minutes'] as num?)?.toInt() ?? 0,
      rejectedOvertimeMinutes:
          (json['rejected_overtime_minutes'] as num?)?.toInt() ?? 0,
      overtimeReviewComplete: json['overtime_review_complete'] == true,
      approvedOfficialWorkMinutes:
          (json['approved_official_work_minutes'] as num?)?.toInt() ?? 0,
      pendingOfficialWorkMinutes:
          (json['pending_official_work_minutes'] as num?)?.toInt() ?? 0,
      officeVisitReviewStatus: json['office_visit_review_status']?.toString(),
      hasApprovedLeave: json['has_approved_leave'] == true,
      status: (json['status'] ?? 'scheduled').toString(),
      persistedAttendance: json['persisted_attendance'] == true,
    );
  }

  /// Effective late minutes using backend `late_duration`, or fallback to `check_in_at - schedule_start_at`.
  int effectiveLateMinutes({DateTime? fallbackScheduleStart}) {
    if (lateDuration > 0) return lateDuration;
    final checkIn = checkInAt?.toLocal();
    final schedStart = scheduleStartAt?.toLocal() ?? fallbackScheduleStart;
    if (checkIn == null || schedStart == null) return 0;
    final diff = checkIn.difference(schedStart).inMinutes;
    return diff > 0 ? diff : 0;
  }

  /// Effective early-exit minutes using backend `early_exit_duration`, or fallback to `schedule_end_at - check_out_at`.
  int effectiveEarlyExitMinutes({DateTime? fallbackScheduleEnd}) {
    if (earlyExitDuration > 0) return earlyExitDuration;
    final checkOut = checkOutAt?.toLocal();
    final schedEnd = scheduleEndAt?.toLocal() ?? fallbackScheduleEnd;
    if (checkOut == null || schedEnd == null) return 0;
    final diff = schedEnd.difference(checkOut).inMinutes;
    return diff > 0 ? diff : 0;
  }

  /// Effective work minutes using `credited_work_minutes`, falling back to
  /// `total_work_duration` and then `regular_work_duration`.
  int get effectiveWorkMinutes {
    if (creditedWorkMinutes > 0) return creditedWorkMinutes;
    if (totalWorkDuration > 0) return totalWorkDuration;
    return regularWorkDuration;
  }

  /// Credited overtime only counts `approved_overtime_minutes` (or `overtime_duration` when `overtime_status == "approved"`).
  int get creditedOvertimeMinutes {
    if (approvedOvertimeMinutes > 0) return approvedOvertimeMinutes;
    if (overtimeStatus?.toLowerCase() == 'approved' && overtimeDuration > 0) {
      return overtimeDuration;
    }
    return 0;
  }
}

class CalendarSummary {
  final int calendarDays;
  final int weeklyOffDays;
  final int weeklyOffWorkedDays;
  final int officialHolidays;
  final int holidayWorkedDays;
  final int presentDays;
  final int absentDays;
  final int leaveDays;
  final int totalWorkMinutes;
  final int regularWorkMinutes;
  final int calculatedOvertimeMinutes;
  final int pendingOvertimeMinutes;
  final int approvedOvertimeMinutes;

  const CalendarSummary({
    this.calendarDays = 0,
    this.weeklyOffDays = 0,
    this.weeklyOffWorkedDays = 0,
    this.officialHolidays = 0,
    this.holidayWorkedDays = 0,
    this.presentDays = 0,
    this.absentDays = 0,
    this.leaveDays = 0,
    this.totalWorkMinutes = 0,
    this.regularWorkMinutes = 0,
    this.calculatedOvertimeMinutes = 0,
    this.pendingOvertimeMinutes = 0,
    this.approvedOvertimeMinutes = 0,
  });

  factory CalendarSummary.fromJson(Map<String, dynamic> json) {
    return CalendarSummary(
      calendarDays: (json['calendar_days'] as num?)?.toInt() ?? 0,
      weeklyOffDays: (json['weekly_off_days'] as num?)?.toInt() ?? 0,
      weeklyOffWorkedDays:
          (json['weekly_off_worked_days'] as num?)?.toInt() ?? 0,
      officialHolidays: (json['official_holidays'] as num?)?.toInt() ?? 0,
      holidayWorkedDays: (json['holiday_worked_days'] as num?)?.toInt() ?? 0,
      presentDays: (json['present_days'] as num?)?.toInt() ?? 0,
      absentDays: (json['absent_days'] as num?)?.toInt() ?? 0,
      leaveDays: (json['leave_days'] as num?)?.toInt() ?? 0,
      totalWorkMinutes: (json['total_work_minutes'] as num?)?.toInt() ?? 0,
      regularWorkMinutes: (json['regular_work_minutes'] as num?)?.toInt() ?? 0,
      calculatedOvertimeMinutes:
          (json['calculated_overtime_minutes'] as num?)?.toInt() ?? 0,
      pendingOvertimeMinutes:
          (json['pending_overtime_minutes'] as num?)?.toInt() ?? 0,
      approvedOvertimeMinutes:
          (json['approved_overtime_minutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class CalendarResponse {
  final String employeeId;
  final String from;
  final String to;
  final List<CalendarDay> days;
  final CalendarSummary summary;

  const CalendarResponse({
    required this.employeeId,
    required this.from,
    required this.to,
    required this.days,
    required this.summary,
  });

  factory CalendarResponse.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final days = rawDays is List
        ? rawDays
              .whereType<Map<String, dynamic>>()
              .map(CalendarDay.fromJson)
              .toList()
        : <CalendarDay>[];
    final rawSummary = json['summary'];
    final summary = rawSummary is Map<String, dynamic>
        ? CalendarSummary.fromJson(rawSummary)
        : const CalendarSummary();
    return CalendarResponse(
      employeeId: (json['employee_id'] ?? '').toString(),
      from: (json['from'] ?? '').toString(),
      to: (json['to'] ?? '').toString(),
      days: days,
      summary: summary,
    );
  }
}

class OfficeBreakSchedule {
  final String? workingStartTime;
  final String? workingEndTime;
  final String? breakStartTime;
  final String? breakEndTime;
  final int breakAllowanceMinutes;
  final int gracePeriodMinutes;
  final bool configured;
  final String timezone;

  const OfficeBreakSchedule({
    this.workingStartTime,
    this.workingEndTime,
    this.breakStartTime,
    this.breakEndTime,
    this.breakAllowanceMinutes = 60,
    this.gracePeriodMinutes = 15,
    this.configured = false,
    this.timezone = 'Asia/Kolkata',
  });

  factory OfficeBreakSchedule.fromJson(Map<String, dynamic> json) {
    return OfficeBreakSchedule(
      workingStartTime: json['working_start_time']?.toString(),
      workingEndTime: json['working_end_time']?.toString(),
      breakStartTime: json['break_start_time']?.toString(),
      breakEndTime: json['break_end_time']?.toString(),
      breakAllowanceMinutes:
          (json['break_allowence'] as num? ??
                  json['break_allowence_minutes'] as num? ??
                  json['break_allowance_minutes'] as num?)
              ?.toInt() ??
          60,
      gracePeriodMinutes:
          (json['office_grace_period'] as num?)?.toInt() ?? 15,
      configured: json['configured'] == true,
      timezone: (json['timezone'] ?? 'Asia/Kolkata').toString(),
    );
  }

  String _fmt(String? hhmmss) {
    if (hhmmss == null || hhmmss.isEmpty) return '';
    final parts = hhmmss.split(':');
    if (parts.length < 2) return hhmmss;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  String get shiftWindowLabel {
    final start = _fmt(workingStartTime);
    final end = _fmt(workingEndTime);
    if (start.isNotEmpty && end.isNotEmpty) return '$start - $end';
    return 'Assigned duty shift';
  }

  DateTime? _parseTimeOnDate(DateTime date, String? hhmmss) {
    if (hhmmss == null || hhmmss.isEmpty) return null;
    final parts = hhmmss.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  DateTime? scheduleStartForDate(DateTime date) =>
      _parseTimeOnDate(date, workingStartTime);

  DateTime? scheduleEndForDate(DateTime date) =>
      _parseTimeOnDate(date, workingEndTime);

  String? get breakWindowLabel {
    if (!configured) return null;
    final start = _fmt(breakStartTime);
    final end = _fmt(breakEndTime);
    if (start.isNotEmpty && end.isNotEmpty) return '$start - $end';
    return null;
  }
}

