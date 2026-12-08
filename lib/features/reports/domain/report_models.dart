import '../../attendance/domain/attendance_session.dart';
import '../../attendance/domain/attendance_event.dart';

enum DayAttendanceStatus {
  present,
  absent,
  notJoined,
  noAttendance,
  approvedLeave,
  pendingLeave,
  holiday,
  weeklyOff;

  String get displayName {
    switch (this) {
      case DayAttendanceStatus.present:
        return 'Present';
      case DayAttendanceStatus.absent:
        return 'Absent';
      case DayAttendanceStatus.notJoined:
        return 'Not Joined';
      case DayAttendanceStatus.noAttendance:
        return 'Not Specified';
      case DayAttendanceStatus.approvedLeave:
        return 'Approved Leave';
      case DayAttendanceStatus.pendingLeave:
        return 'Pending Leave';
      case DayAttendanceStatus.holiday:
        return 'Holiday';
      case DayAttendanceStatus.weeklyOff:
        return 'Weekly Off';
    }
  }
}

class DayReportData {
  final DateTime date;
  final DayAttendanceStatus status;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int workingMinutes;
  final int breakMinutes;
  final int approvedOfficialWorkMinutes;
  final int pendingOfficialWorkMinutes;
  final int confirmedWorkingMinutes;
  final int overtimeMinutes;
  final bool overtimeVerified;
  final List<AttendanceEvent> events;

  const DayReportData({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.workingMinutes = 0,
    this.breakMinutes = 0,
    this.approvedOfficialWorkMinutes = 0,
    this.pendingOfficialWorkMinutes = 0,
    this.confirmedWorkingMinutes = 0,
    this.overtimeMinutes = 0,
    this.overtimeVerified = false,
    this.events = const [],
  });
}

class WeekDayDataPoint {
  final DateTime date;
  final String dayName;
  final double workingHours;
  final int breakMinutes;
  final int overtimeMinutes;
  final bool overtimeVerified;
  final DayAttendanceStatus status;

  const WeekDayDataPoint({
    required this.date,
    required this.dayName,
    required this.workingHours,
    required this.breakMinutes,
    this.overtimeMinutes = 0,
    this.overtimeVerified = false,
    required this.status,
  });
}

class WeekReportData {
  final DateTime startOfWeek;
  final DateTime endOfWeek;
  final int workingDays;
  final int presentDays;
  final int absentDays;
  final int totalWorkingMinutes;
  final int totalBreakMinutes;
  final int totalOvertimeMinutes;
  final bool overtimeVerified;
  final double averageWorkingHours;
  final List<WeekDayDataPoint> days;

  const WeekReportData({
    required this.startOfWeek,
    required this.endOfWeek,
    required this.workingDays,
    required this.presentDays,
    required this.absentDays,
    required this.totalWorkingMinutes,
    required this.totalBreakMinutes,
    this.totalOvertimeMinutes = 0,
    this.overtimeVerified = false,
    required this.averageWorkingHours,
    this.days = const [],
  });
}

class MonthDailyDataPoint {
  final int day;
  final double workingHours;
  final DayAttendanceStatus status;

  const MonthDailyDataPoint({
    required this.day,
    required this.workingHours,
    required this.status,
  });
}

class MonthReportData {
  final int year;
  final int month;
  final int workingDays;
  final int presentDays;
  final int absentDays;
  final int approvedLeaveDays;
  final int holidaysCount;
  final int weeklyOffsCount;
  final int totalWorkingMinutes;
  final int totalBreakMinutes;
  final int approvedOfficialWorkMinutes;
  final int totalOvertimeMinutes;
  final bool overtimeVerified;
  final double averageWorkingHoursPerAttendedDay;
  final List<MonthDailyDataPoint> dailyChartData;

  const MonthReportData({
    required this.year,
    required this.month,
    required this.workingDays,
    required this.presentDays,
    required this.absentDays,
    required this.approvedLeaveDays,
    required this.holidaysCount,
    required this.weeklyOffsCount,
    required this.totalWorkingMinutes,
    required this.totalBreakMinutes,
    required this.approvedOfficialWorkMinutes,
    this.totalOvertimeMinutes = 0,
    this.overtimeVerified = false,
    required this.averageWorkingHoursPerAttendedDay,
    this.dailyChartData = const [],
  });
}

class YearMonthlyDataPoint {
  final int month;
  final String monthLabel;
  final double totalWorkingHours;
  final int presentDays;

  const YearMonthlyDataPoint({
    required this.month,
    required this.monthLabel,
    required this.totalWorkingHours,
    required this.presentDays,
  });
}

class YearReportData {
  final int year;
  final int totalWorkingDays;
  final int totalPresentDays;
  final int totalAbsentDays;
  final int totalApprovedLeaveDays;
  final int totalHolidays;
  final int totalWorkingMinutes;
  final int totalBreakMinutes;
  final int totalApprovedOfficialWorkMinutes;
  final double averageWorkingHours;
  final List<YearMonthlyDataPoint> monthlyChartData;

  const YearReportData({
    required this.year,
    required this.totalWorkingDays,
    required this.totalPresentDays,
    required this.totalAbsentDays,
    required this.totalApprovedLeaveDays,
    required this.totalHolidays,
    required this.totalWorkingMinutes,
    required this.totalBreakMinutes,
    required this.totalApprovedOfficialWorkMinutes,
    required this.averageWorkingHours,
    this.monthlyChartData = const [],
  });
}

