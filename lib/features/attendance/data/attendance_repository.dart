import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/location_helper.dart';
import '../domain/attendance_session.dart';
import '../domain/attendance_interval.dart';
import '../domain/attendance_event.dart';
import '../domain/calendar_models.dart';
import '../../office_work/domain/official_duty_request.dart';
import '../../leave/domain/leave_request.dart';
import '../../leave/presentation/leave_dashboard_data.dart';

class AttendanceRepository {
  final Uuid _uuid = const Uuid();

  // In-memory persistent cache for seamless offline and active demo operations
  AttendanceSession? _todaySession;
  final Map<String, AttendanceSession> _sessionsByDate = {};
  final List<AttendanceInterval> _intervals = [];
  final List<AttendanceEvent> _events = [];
  final List<OfficialDutyRequest> _dutyRequests = [];
  final List<LeaveRequest> _leaveRequests = [];
  final List<LeaveBalance> _leaveBalances = [];
  final Map<String, CalendarDay> _calendarDaysByDate = {};
  final Set<String> _holidayDates = {};
  CalendarSummary? _latestMonthSummary;
  String? _latestSummaryMonthKey;
  OfficeBreakSchedule? _breakSchedule;
  DateTime? _scheduleEndAt;

  DateTime? get scheduleEndAt => _scheduleEndAt;

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  CalendarDay? getCalendarDay(DateTime date) => _calendarDaysByDate[_ymd(date)];
  bool isHolidayDate(DateTime date) {
    final key = _ymd(date);
    if (_holidayDates.contains(key)) return true;
    final day = getCalendarDay(date);
    if (day == null) return false;
    return day.dayType.toLowerCase() == 'holiday' ||
        day.status.toLowerCase() == 'holiday' ||
        day.status.toLowerCase() == 'official_holiday';
  }

  List<LeaveBalance> getLeaveEntitlements() =>
      List.unmodifiable(_leaveBalances);
  CalendarSummary? summaryForMonth(int year, int month) =>
      _latestSummaryMonthKey == '$year-$month' ? _latestMonthSummary : null;
  OfficeBreakSchedule? get breakSchedule => _breakSchedule;

  /// Fetch Office Break Preset Schedule from GET /api/v1/offices/:id/break-schedule?date=YYYY-MM-DD
  Future<OfficeBreakSchedule?> fetchBreakSchedule({
    required String officeId,
    String? onDate,
  }) async {
    if (!ApiConfig.isConfigured || officeId.isEmpty) return null;
    try {
      final dateStr = (onDate != null && onDate.isNotEmpty)
          ? onDate
          : _ymd(DateTime.now());
      final result = await ApiClient().get(
        '/offices/$officeId/break-schedule',
        queryParameters: {'date': dateStr},
      );
      if (result is Map<String, dynamic>) {
        final data = result['schedule'] ?? result['data'] ?? result;
        if (data is Map<String, dynamic>) {
          _breakSchedule = OfficeBreakSchedule.fromJson(data);
          return _breakSchedule;
        }
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] break-schedule notice: $e');
    }
    return null;
  }

  /// Fetch Employee Leave Entitlements from GET /api/v1/employees/:empId/leave-entitlements
  Future<List<LeaveBalance>> fetchLeaveEntitlements(String empId) async {
    if (!ApiConfig.isConfigured || empId.isEmpty) return [];
    try {
      final result = await ApiClient().get(
        '/employees/$empId/leave-entitlements',
      );
      final raw = result is Map
          ? (result['leave_entitlements'] ??
                result['entitlements'] ??
                result['data'] ??
                result['balances'])
          : result;
      if (raw is List) {
        final parsed = raw
            .whereType<Map<String, dynamic>>()
            .map(LeaveBalance.fromJson)
            .toList();
        final byCode = {for (final b in parsed) b.code: b};
        final normalized = [
          byCode['CL'] ?? const LeaveBalance('CL', 'Casual Leave', null, null),
          byCode['PL'] ??
              const LeaveBalance('PL', 'Paid Leave', null, null),
          byCode['EL'] ?? const LeaveBalance('EL', 'Earned Leave', null, null),
        ];
        _leaveBalances
          ..clear()
          ..addAll(normalized);
        return normalized;
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] leave-entitlements notice: $e');
    }
    return [];
  }

  /// Fetch Employee Leaves from GET /api/v1/leaves
  Future<List<LeaveRequest>> fetchLeaves(String empId) async {
    if (!ApiConfig.isConfigured || empId.isEmpty) return _leaveRequests;
    try {
      final result = await ApiClient().get(
        '/leaves',
        queryParameters: {'emp_id': empId},
      );
      final raw = result is Map
          ? (result['leaves'] ?? result['data'])
          : result;
      if (raw is List) {
        final parsed = raw
            .whereType<Map<String, dynamic>>()
            .map(LeaveRequest.fromJson)
            .toList();
        _leaveRequests
          ..clear()
          ..addAll(parsed);
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] fetchLeaves notice: $e');
    }
    return List.unmodifiable(_leaveRequests);
  }

  /// Fetch Employee Rosters from GET /api/v1/attendance/rosters
  Future<List<Map<String, dynamic>>> fetchRosters(String empId) async {
    if (!ApiConfig.isConfigured || empId.isEmpty) return [];
    try {
      final result = await ApiClient().get(
        '/attendance/rosters',
        queryParameters: {'emp_id': empId},
      );
      final raw = result is Map
          ? (result['rosters'] ?? result['data'])
          : result;
      if (raw is List) {
        return raw.whereType<Map<String, dynamic>>().toList();
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] fetchRosters notice: $e');
    }
    return [];
  }

  /// Fetch Official Holidays from GET /api/v1/holidays
  Future<Set<String>> fetchHolidays() async {
    if (!ApiConfig.isConfigured) return _holidayDates;
    try {
      final result = await ApiClient().get('/holidays');
      final raw = result is Map
          ? (result['holidays'] ?? result['data'])
          : result;
      if (raw is List) {
        final dates = <String>{};
        for (final item in raw) {
          if (item is Map) {
            final rawDate =
                (item['holiday_date'] ?? item['date'] ?? item['day'] ?? '')
                    .toString();
            final parsed = DateTime.tryParse(rawDate);
            if (parsed != null) {
              dates.add(_ymd(parsed));
            } else if (rawDate.length >= 10) {
              dates.add(rawDate.substring(0, 10));
            }
          }
        }
        _holidayDates
          ..clear()
          ..addAll(dates);
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] fetchHolidays notice: $e');
    }
    return Set.unmodifiable(_holidayDates);
  }

  /// Fetch Special Dates from GET /api/v1/attendance/special-dates
  Future<List<Map<String, dynamic>>> fetchSpecialDates() async {
    if (!ApiConfig.isConfigured) return [];
    try {
      final result = await ApiClient().get('/attendance/special-dates');
      final raw = result is Map
          ? (result['special_dates'] ?? result['dates'] ?? result['data'])
          : result;
      if (raw is List) {
        return raw.whereType<Map<String, dynamic>>().toList();
      }
    } catch (e) {
      debugPrint('[AttendanceRepository] fetchSpecialDates notice: $e');
    }
    return [];
  }

  /// Fetch Attendance Calendar from GET /api/v1/attendance/calendar/:empId
  Future<CalendarResponse?> fetchCalendar({
    required DateTime from,
    required DateTime to,
    String? empId,
  }) async {
    if (!ApiConfig.isConfigured) return null;
    final path = (empId != null && empId.isNotEmpty)
        ? '/attendance/calendar/$empId'
        : '/attendance/calendar';
    final query = <String, dynamic>{
      'from': _ymd(from),
      'to': _ymd(to),
    };
    final result = await ApiClient().get(
      path,
      queryParameters: query,
    );
    if (result is! Map<String, dynamic>) return null;
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final rangeIncludesToday =
        !todayDate.isBefore(DateTime(from.year, from.month, from.day)) &&
        !todayDate.isAfter(DateTime(to.year, to.month, to.day));
    if (rangeIncludesToday) {
      _todaySession = null;
      _scheduleEndAt = null;
    }

    final parsed = CalendarResponse.fromJson(result);
    for (final day in parsed.days) {
      _calendarDaysByDate[day.day] = day;
      if (day.persistedAttendance && day.checkInAt != null) {
        final dt = DateTime.tryParse(day.day);
        if (dt != null) {
          final key = '${dt.year}-${dt.month}-${dt.day}';
          final isOut = day.checkOutAt != null;
          final onBreak =
              !isOut && day.breakStartAt != null && day.breakEndAt == null;
          final onVisit =
              !isOut &&
              day.officeVisitStartAt != null &&
              day.officeVisitEndAt == null;
          final session = AttendanceSession(
            id: day.attendanceId ?? 'cal-${day.day}',
            employeeId: parsed.employeeId.isNotEmpty
                ? parsed.employeeId
                : (empId ?? ''),
            officeId: day.actualOfficeId ?? day.officeId ?? '',
            attendanceDate: dt,
            checkInTime: day.checkInAt!.toLocal(),
            checkOutTime: day.checkOutAt?.toLocal(),
            activeStatus: isOut
                ? SessionActiveStatus.checkedOut
                : onBreak
                ? SessionActiveStatus.onBreak
                : onVisit
                ? SessionActiveStatus.onOfficialWork
                : SessionActiveStatus.working,
            officeWorkingMinutes: day.totalWorkDuration,
            actualBreakMinutes: day.breakDuration,
            approvedOfficialWorkMinutes: day.approvedOfficialWorkMinutes > 0
                ? day.approvedOfficialWorkMinutes
                : (day.officeVisitReviewStatus?.toLowerCase() == 'approved'
                    ? day.officeVisitDuration
                    : 0),
            pendingOfficialWorkMinutes: day.pendingOfficialWorkMinutes > 0
                ? day.pendingOfficialWorkMinutes
                : ((day.officeVisitStartAt != null &&
                        day.officeVisitEndAt != null &&
                        (day.officeVisitReviewStatus == null ||
                            day.officeVisitReviewStatus!.toLowerCase() ==
                                'pending'))
                    ? day.officeVisitDuration
                    : 0),
            confirmedWorkingMinutes: day.effectiveWorkMinutes,
            checkInLatitude: 0.0,
            checkInLongitude: 0.0,
            checkInDistanceMeters: 0.0,
            isFinalized: isOut,
          );
          _sessionsByDate[key] = session;
          final now = DateTime.now();
          if (dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day) {
            _todaySession = session;
            if (day.scheduleEndAt != null) {
              _scheduleEndAt = day.scheduleEndAt!.toLocal();
            }
            if (_intervals.isEmpty) {
              if (onBreak && day.breakStartAt != null) {
                _intervals.add(
                  AttendanceInterval(
                    id: 'int-break-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    intervalType: IntervalType.teaBreak,
                    startTime: day.breakStartAt!.toLocal(),
                    isAutomatic: false,
                  ),
                );
              } else if (onVisit && day.officeVisitStartAt != null) {
                _intervals.add(
                  AttendanceInterval(
                    id: 'int-visit-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    intervalType: IntervalType.officialWork,
                    startTime: day.officeVisitStartAt!.toLocal(),
                    isAutomatic: false,
                    approvalStatus: ApprovalStatus.pending,
                    notes: day.officeVisitReason,
                  ),
                );
              } else if (!isOut) {
                _intervals.add(
                  AttendanceInterval(
                    id: 'int-work-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    intervalType: IntervalType.working,
                    startTime: day.checkInAt!.toLocal(),
                    isAutomatic: false,
                  ),
                );
              }
            }
            if (_events.isEmpty) {
              _events.add(
                AttendanceEvent(
                  id: 'evt-in-${day.day}',
                  sessionId: session.id,
                  employeeId: session.employeeId,
                  eventType: AttendanceEventType.checkIn,
                  timestamp: day.checkInAt!.toLocal(),
                  isManual: true,
                ),
              );
              if (day.breakStartAt != null) {
                _events.add(
                  AttendanceEvent(
                    id: 'evt-bstart-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    eventType: AttendanceEventType.teaBreakStarted,
                    timestamp: day.breakStartAt!.toLocal(),
                    isManual: true,
                  ),
                );
              }
              if (day.breakEndAt != null) {
                _events.add(
                  AttendanceEvent(
                    id: 'evt-bend-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    eventType: AttendanceEventType.breakEnded,
                    timestamp: day.breakEndAt!.toLocal(),
                    isManual: true,
                  ),
                );
              }
              if (day.officeVisitStartAt != null) {
                _events.add(
                  AttendanceEvent(
                    id: 'evt-ostart-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    eventType: AttendanceEventType.officeWorkStarted,
                    timestamp: day.officeVisitStartAt!.toLocal(),
                    isManual: true,
                    approvalStatus: ApprovalStatus.pending,
                  ),
                );
              }
              if (day.officeVisitEndAt != null) {
                _events.add(
                  AttendanceEvent(
                    id: 'evt-oend-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    eventType: AttendanceEventType.officeWorkEnded,
                    timestamp: day.officeVisitEndAt!.toLocal(),
                    isManual: true,
                  ),
                );
              }
              if (day.checkOutAt != null) {
                _events.add(
                  AttendanceEvent(
                    id: 'evt-out-${day.day}',
                    sessionId: session.id,
                    employeeId: session.employeeId,
                    eventType: AttendanceEventType.checkOut,
                    timestamp: day.checkOutAt!.toLocal(),
                    isManual: true,
                  ),
                );
              }
            }
          }
        }
      }
    }
    final isFullCalendarMonth =
        from.day == 1 &&
        to.year == from.year &&
        to.month == from.month &&
        to.day == DateTime(from.year, from.month + 1, 0).day;
    if (isFullCalendarMonth) {
      _latestMonthSummary = parsed.summary;
      _latestSummaryMonthKey = '${from.year}-${from.month}';
    }
    return parsed;
  }

  /// Perform Check In
  Future<AttendanceSession> checkIn({
    required String employeeId,
    required String officeId,
    required double latitude,
    required double longitude,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
    String? reason,
  }) async {
    // 1. Validate distance: Must be within 100m of office
    final distance = LocationHelper.calculateDistanceMeters(
      lat1: latitude,
      lon1: longitude,
      lat2: officeLat,
      lon2: officeLng,
    );

    if (distance > radiusMeters) {
      throw Exception(
        'You are outside your office attendance area (${distance.round()} m away). Allowed radius: ${radiusMeters.round()} m.',
      );
    }

    String sessionId = 'session-${_uuid.v4()}';
    var now = DateTime.now();
    var today = DateTime(now.year, now.month, now.day);

    if (ApiConfig.isConfigured) {
      final body = <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      };
      final result = await ApiClient().post('/attendance/check-in', body: body);
      if (result is Map) {
        if (result['attendance_id'] != null) {
          sessionId = result['attendance_id'].toString();
        }
        final checkInParsed = DateTime.tryParse(
          result['check_in_at']?.toString() ?? '',
        );
        if (checkInParsed != null) {
          now = checkInParsed.toLocal();
        }
        final dateParsed = DateTime.tryParse(
          result['attendance_date']?.toString() ?? '',
        );
        if (dateParsed != null) {
          today = DateTime(dateParsed.year, dateParsed.month, dateParsed.day);
        }
        final endParsed = DateTime.tryParse(
          result['schedule_end_at']?.toString() ?? '',
        );
        if (endParsed != null) {
          _scheduleEndAt = endParsed.toLocal();
        }
      }
    }

    _todaySession = AttendanceSession(
      id: sessionId,
      employeeId: employeeId,
      officeId: officeId,
      attendanceDate: today,
      checkInTime: now,
      checkOutTime: null,
      activeStatus: SessionActiveStatus.working,
      officeWorkingMinutes: 0,
      actualBreakMinutes: 0,
      approvedOfficialWorkMinutes: 0,
      pendingOfficialWorkMinutes: 0,
      confirmedWorkingMinutes: 0,
      checkInLatitude: latitude,
      checkInLongitude: longitude,
      checkInDistanceMeters: distance,
      isFinalized: false,
    );

    // Initial working interval
    final interval = AttendanceInterval(
      id: 'int-${_uuid.v4()}',
      sessionId: sessionId,
      employeeId: employeeId,
      intervalType: IntervalType.working,
      startTime: now,
      isAutomatic: false,
      approvalStatus: ApprovalStatus.notApplicable,
    );
    _intervals.add(interval);

    // Check In event
    _events.add(
      AttendanceEvent(
        id: 'evt-${_uuid.v4()}',
        sessionId: sessionId,
        employeeId: employeeId,
        eventType: AttendanceEventType.checkIn,
        timestamp: now,
        isManual: true,
        metadata: {'distance_meters': distance},
      ),
    );

    final todayKey = '${today.year}-${today.month}-${today.day}';
    _sessionsByDate[todayKey] = _todaySession!;

    return _todaySession!;
  }

  /// Perform Check Out (can be done from ANY location)
  Future<AttendanceSession> checkOut({
    required String employeeId,
    required double latitude,
    required double longitude,
    required double officeLat,
    required double officeLng,
    String? overtimeReason,
  }) async {
    if (_todaySession == null) {
      throw Exception('No active session found to check out.');
    }

    var now = DateTime.now();
    int? apiRegularMinutes;
    int? apiTotalMinutes;
    int? apiBreakMinutes;
    DateTime? apiCheckIn;

    if (ApiConfig.isConfigured) {
      final body = <String, dynamic>{
        if (overtimeReason != null && overtimeReason.trim().isNotEmpty)
          'reason': overtimeReason.trim(),
      };
      final result = await ApiClient().post('/attendance/check-out', body: body);
      if (result is Map) {
        final outParsed = DateTime.tryParse(
          result['check_out_at']?.toString() ?? '',
        );
        if (outParsed != null) {
          now = outParsed.toLocal();
        }
        apiCheckIn = DateTime.tryParse(
          result['check_in_at']?.toString() ?? '',
        )?.toLocal();
        apiRegularMinutes =
            (result['credited_work_minutes'] as num? ??
                    result['regular_minutes'] as num?)
                ?.toInt();
        apiTotalMinutes = (result['total_minutes'] as num?)?.toInt();
        apiBreakMinutes = (result['break_minutes'] as num?)?.toInt();
      }
    }

    _finishFieldWork(employeeId, now);
    final dist = LocationHelper.calculateDistanceMeters(
      lat1: latitude,
      lon1: longitude,
      lat2: officeLat,
      lon2: officeLng,
    );

    // Close any active interval
    for (int i = 0; i < _intervals.length; i++) {
      if (_intervals[i].sessionId == _todaySession!.id &&
          _intervals[i].isActive) {
        final start = _intervals[i].startTime;
        final durationMin = now.difference(start).inMinutes;
        _intervals[i] = AttendanceInterval(
          id: _intervals[i].id,
          sessionId: _intervals[i].sessionId,
          employeeId: _intervals[i].employeeId,
          intervalType: _intervals[i].intervalType,
          startTime: start,
          endTime: now,
          durationMinutes: durationMin,
          isAutomatic: _intervals[i].isAutomatic,
          approvalStatus: _intervals[i].approvalStatus,
          notes: _intervals[i].notes,
        );
      }
    }

    // Calculate totals
    int totalOfficeWorkMin = 0;
    int totalBreakMin = 0;
    int approvedDutyMin = 0;
    int pendingDutyMin = 0;

    for (final it in _intervals) {
      if (it.sessionId != _todaySession!.id) continue;
      final dur = it.durationMinutes ?? it.calculatedDuration.inMinutes;
      if (it.intervalType == IntervalType.working) {
        totalOfficeWorkMin += dur;
      } else if (it.intervalType == IntervalType.teaBreak ||
          it.intervalType == IntervalType.automaticBreak) {
        totalBreakMin += dur;
      } else if (it.intervalType == IntervalType.officialWork) {
        if (it.approvalStatus == ApprovalStatus.approved) {
          approvedDutyMin += dur;
        } else if (it.approvalStatus == ApprovalStatus.pending) {
          pendingDutyMin += dur;
        }
      }
    }

    // Confirmed working time = office working time + approved official duty
    final confirmedWorkMin =
        apiRegularMinutes ?? (totalOfficeWorkMin + approvedDutyMin);
    final officeWorkMin = apiTotalMinutes ?? totalOfficeWorkMin;

    _todaySession = AttendanceSession(
      id: _todaySession!.id,
      employeeId: employeeId,
      officeId: _todaySession!.officeId,
      attendanceDate: _todaySession!.attendanceDate,
      checkInTime: apiCheckIn ?? _todaySession!.checkInTime,
      checkOutTime: now, // Recorded upon checkout
      activeStatus: SessionActiveStatus.checkedOut,
      officeWorkingMinutes: officeWorkMin,
      actualBreakMinutes: apiBreakMinutes ?? totalBreakMin,
      approvedOfficialWorkMinutes: approvedDutyMin,
      pendingOfficialWorkMinutes: pendingDutyMin,
      confirmedWorkingMinutes: confirmedWorkMin,
      checkInLatitude: _todaySession!.checkInLatitude,
      checkInLongitude: _todaySession!.checkInLongitude,
      checkInDistanceMeters: _todaySession!.checkInDistanceMeters,
      checkOutLatitude: latitude,
      checkOutLongitude: longitude,
      checkOutDistanceMeters: dist,
      isFinalized: true,
    );

    _events.add(
      AttendanceEvent(
        id: 'evt-${_uuid.v4()}',
        sessionId: _todaySession!.id,
        employeeId: employeeId,
        eventType: AttendanceEventType.checkOut,
        timestamp: now,
        isManual: true,
        durationSeconds: now.difference(_todaySession!.checkInTime).inSeconds,
      ),
    );

    final today = _todaySession!.attendanceDate;
    final todayKey = '${today.year}-${today.month}-${today.day}';
    _sessionsByDate[todayKey] = _todaySession!;

    return _todaySession!;
  }

  /// Record break/office visit event via POST /api/v1/attendance/event
  Future<DateTime> _recordEvent(String event, {String? reason}) async {
    if (ApiConfig.isConfigured) {
      final body = <String, dynamic>{
        'event': event,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      };
      final result = await ApiClient().post('/attendance/event', body: body);
      if (result is Map && result['event_at'] != null) {
        final parsed = DateTime.tryParse(result['event_at'].toString());
        if (parsed != null) return parsed.toLocal();
      }
    }
    return DateTime.now();
  }

  /// Start Tea Break
  Future<void> startTeaBreak({
    required String employeeId,
    bool isAutomatic = false,
  }) async {
    if (_todaySession == null) return;
    final now = await _recordEvent('break_start');

    // Close current working interval
    _closeActiveInterval(now);

    // Add Break interval
    _intervals.add(
      AttendanceInterval(
        id: 'int-${_uuid.v4()}',
        sessionId: _todaySession!.id,
        employeeId: employeeId,
        intervalType: isAutomatic
            ? IntervalType.automaticBreak
            : IntervalType.teaBreak,
        startTime: now,
        isAutomatic: isAutomatic,
        approvalStatus: ApprovalStatus.notApplicable,
      ),
    );

    _todaySession = AttendanceSession(
      id: _todaySession!.id,
      employeeId: employeeId,
      officeId: _todaySession!.officeId,
      attendanceDate: _todaySession!.attendanceDate,
      checkInTime: _todaySession!.checkInTime,
      checkOutTime: null,
      activeStatus: SessionActiveStatus.onBreak,
      officeWorkingMinutes: _todaySession!.officeWorkingMinutes,
      actualBreakMinutes: _todaySession!.actualBreakMinutes,
      approvedOfficialWorkMinutes: _todaySession!.approvedOfficialWorkMinutes,
      pendingOfficialWorkMinutes: _todaySession!.pendingOfficialWorkMinutes,
      confirmedWorkingMinutes: _todaySession!.confirmedWorkingMinutes,
      checkInLatitude: _todaySession!.checkInLatitude,
      checkInLongitude: _todaySession!.checkInLongitude,
      checkInDistanceMeters: _todaySession!.checkInDistanceMeters,
      isFinalized: false,
    );

    _events.add(
      AttendanceEvent(
        id: 'evt-${_uuid.v4()}',
        sessionId: _todaySession!.id,
        employeeId: employeeId,
        eventType: isAutomatic
            ? AttendanceEventType.automaticBreakStarted
            : AttendanceEventType.teaBreakStarted,
        timestamp: now,
        isManual: !isAutomatic,
      ),
    );
  }

  void _ensureInsideOfficeArea({
    required String actionLabel,
    required double? latitude,
    required double? longitude,
    required double officeLat,
    required double officeLng,
    required double radiusMeters,
  }) {
    if (latitude == null || longitude == null) {
      throw Exception(
        'Unable to verify your GPS location. Please enable location to $actionLabel.',
      );
    }
    final distance = LocationHelper.calculateDistanceMeters(
      lat1: latitude,
      lon1: longitude,
      lat2: officeLat,
      lon2: officeLng,
    );
    if (distance > radiusMeters) {
      throw Exception(
        'You cannot $actionLabel: You are outside your office attendance area (${distance.round()} m away).',
      );
    }
  }

  /// End Tea Break (manual requires GPS verification inside office)
  Future<void> endTeaBreak({
    required String employeeId,
    required double latitude,
    required double longitude,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
    bool isAutomatic = false,
  }) async {
    _ensureInsideOfficeArea(
      actionLabel: 'end break',
      latitude: latitude,
      longitude: longitude,
      officeLat: officeLat,
      officeLng: officeLng,
      radiusMeters: radiusMeters,
    );
    if (_todaySession == null) return;
    final now = await _recordEvent('break_end');

    // Close break interval
    _closeActiveInterval(now);

    // Start new working interval
    _intervals.add(
      AttendanceInterval(
        id: 'int-${_uuid.v4()}',
        sessionId: _todaySession!.id,
        employeeId: employeeId,
        intervalType: IntervalType.working,
        startTime: now,
        isAutomatic: false,
        approvalStatus: ApprovalStatus.notApplicable,
      ),
    );

    _todaySession = AttendanceSession(
      id: _todaySession!.id,
      employeeId: employeeId,
      officeId: _todaySession!.officeId,
      attendanceDate: _todaySession!.attendanceDate,
      checkInTime: _todaySession!.checkInTime,
      checkOutTime: null,
      activeStatus: SessionActiveStatus.working,
      officeWorkingMinutes: _todaySession!.officeWorkingMinutes,
      actualBreakMinutes: _todaySession!.actualBreakMinutes,
      approvedOfficialWorkMinutes: _todaySession!.approvedOfficialWorkMinutes,
      pendingOfficialWorkMinutes: _todaySession!.pendingOfficialWorkMinutes,
      confirmedWorkingMinutes: _todaySession!.confirmedWorkingMinutes,
      checkInLatitude: _todaySession!.checkInLatitude,
      checkInLongitude: _todaySession!.checkInLongitude,
      checkInDistanceMeters: _todaySession!.checkInDistanceMeters,
      isFinalized: false,
    );

    _events.add(
      AttendanceEvent(
        id: 'evt-${_uuid.v4()}',
        sessionId: _todaySession!.id,
        employeeId: employeeId,
        eventType: AttendanceEventType.breakEnded,
        timestamp: now,
        isManual: !isAutomatic,
      ),
    );
  }

  /// Start Official Office Work
  Future<OfficialDutyRequest> startOfficeWork({
    required String employeeId,
    required String officeId,
    required String reason,
    double? latitude,
    double? longitude,
  }) async {
    if (reason.trim().isEmpty) {
      throw Exception(
        'Reason for field work is mandatory and cannot be empty.',
      );
    }

    final now = await _recordEvent('office_visit_start', reason: reason);
    final duty = OfficialDutyRequest(
      id: 'duty-${_uuid.v4()}',
      employeeId: employeeId,
      officeId: officeId,
      attendanceDate: DateTime(now.year, now.month, now.day),
      reason: reason.trim(),
      startTime: now,
      approvalStatus: ApprovalStatus.pending,
      evidenceLatitude: latitude,
      evidenceLongitude: longitude,
    );

    _dutyRequests.insert(0, duty);

    if (_todaySession != null) {
      _closeActiveInterval(now);

      _intervals.add(
        AttendanceInterval(
          id: 'int-${_uuid.v4()}',
          sessionId: _todaySession!.id,
          employeeId: employeeId,
          intervalType: IntervalType.officialWork,
          startTime: now,
          isAutomatic: false,
          approvalStatus: ApprovalStatus.pending,
          notes: reason,
        ),
      );

      _todaySession = AttendanceSession(
        id: _todaySession!.id,
        employeeId: employeeId,
        officeId: _todaySession!.officeId,
        attendanceDate: _todaySession!.attendanceDate,
        checkInTime: _todaySession!.checkInTime,
        checkOutTime: null,
        activeStatus: SessionActiveStatus.onOfficialWork,
        officeWorkingMinutes: _todaySession!.officeWorkingMinutes,
        actualBreakMinutes: _todaySession!.actualBreakMinutes,
        approvedOfficialWorkMinutes: _todaySession!.approvedOfficialWorkMinutes,
        pendingOfficialWorkMinutes: _todaySession!.pendingOfficialWorkMinutes,
        confirmedWorkingMinutes: _todaySession!.confirmedWorkingMinutes,
        checkInLatitude: _todaySession!.checkInLatitude,
        checkInLongitude: _todaySession!.checkInLongitude,
        checkInDistanceMeters: _todaySession!.checkInDistanceMeters,
        isFinalized: false,
      );

      _events.add(
        AttendanceEvent(
          id: 'evt-${_uuid.v4()}',
          sessionId: _todaySession!.id,
          employeeId: employeeId,
          eventType: AttendanceEventType.officeWorkStarted,
          timestamp: now,
          isManual: true,
          approvalStatus: ApprovalStatus.pending,
        ),
      );
    }

    return duty;
  }

  void _finishFieldWork(String employeeId, DateTime now) {
    for (var i = 0; i < _dutyRequests.length; i++) {
      final r = _dutyRequests[i];
      if (r.employeeId == employeeId && r.endTime == null) {
        _dutyRequests[i] = OfficialDutyRequest(
          id: r.id,
          employeeId: r.employeeId,
          officeId: r.officeId,
          attendanceDate: r.attendanceDate,
          reason: r.reason,
          destination: r.destination,
          expectedReturnTime: r.expectedReturnTime,
          startTime: r.startTime,
          endTime: now,
          durationMinutes: now.difference(r.startTime).inMinutes,
          approvalStatus: r.approvalStatus,
          reviewedBy: r.reviewedBy,
          reviewedAt: r.reviewedAt,
          adminRemarks: r.adminRemarks,
          evidenceLatitude: r.evidenceLatitude,
          evidenceLongitude: r.evidenceLongitude,
        );
      }
    }
  }

  /// End Break immediately before Check Out (no office-area restriction)
  Future<void> endBreakForCheckOut() async {
    if (_todaySession == null) return;
    final now = await _recordEvent('break_end');
    _closeActiveInterval(now);
  }

  /// End Field Work immediately before Check Out (no office-area restriction)
  Future<void> endOfficeWorkForCheckOut({required String employeeId}) async {
    if (_todaySession == null) return;
    final now = await _recordEvent('office_visit_end');
    _finishFieldWork(employeeId, now);
    _closeActiveInterval(now);
  }

  /// End Official Office Work (manual requires GPS verification inside office)
  Future<void> endOfficeWork({
    required String employeeId,
    required double? latitude,
    required double? longitude,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
  }) async {
    _ensureInsideOfficeArea(
      actionLabel: 'finish field work',
      latitude: latitude,
      longitude: longitude,
      officeLat: officeLat,
      officeLng: officeLng,
      radiusMeters: radiusMeters,
    );
    final now = await _recordEvent('office_visit_end');

    _finishFieldWork(employeeId, now);

    // Close official work interval
    _closeActiveInterval(now);

    bool isInside = false;
    if (latitude != null && longitude != null) {
      final dist = LocationHelper.calculateDistanceMeters(
        lat1: latitude,
        lon1: longitude,
        lat2: officeLat,
        lon2: officeLng,
      );
      isInside = dist <= radiusMeters;
    }

    final nextStatus = isInside
        ? SessionActiveStatus.working
        : SessionActiveStatus.onBreak;

    _intervals.add(
      AttendanceInterval(
        id: 'int-${_uuid.v4()}',
        sessionId: _todaySession?.id ?? 'sess-temp',
        employeeId: employeeId,
        intervalType: isInside ? IntervalType.working : IntervalType.teaBreak,
        startTime: now,
        isAutomatic: !isInside,
        approvalStatus: ApprovalStatus.notApplicable,
      ),
    );

    if (_todaySession != null) {
      _todaySession = AttendanceSession(
        id: _todaySession!.id,
        employeeId: employeeId,
        officeId: _todaySession!.officeId,
        attendanceDate: _todaySession!.attendanceDate,
        checkInTime: _todaySession!.checkInTime,
        checkOutTime: null,
        activeStatus: nextStatus,
        officeWorkingMinutes: _todaySession!.officeWorkingMinutes,
        actualBreakMinutes: _todaySession!.actualBreakMinutes,
        approvedOfficialWorkMinutes: _todaySession!.approvedOfficialWorkMinutes,
        pendingOfficialWorkMinutes: _todaySession!.pendingOfficialWorkMinutes,
        confirmedWorkingMinutes: _todaySession!.confirmedWorkingMinutes,
        checkInLatitude: _todaySession!.checkInLatitude,
        checkInLongitude: _todaySession!.checkInLongitude,
        checkInDistanceMeters: _todaySession!.checkInDistanceMeters,
        isFinalized: false,
      );

      _events.add(
        AttendanceEvent(
          id: 'evt-${_uuid.v4()}',
          sessionId: _todaySession!.id,
          employeeId: employeeId,
          eventType: AttendanceEventType.officeWorkEnded,
          timestamp: now,
          isManual: true,
        ),
      );
    }
  }

  /// Submit Leave Request
  Future<LeaveRequest> submitLeaveRequest({
    required String employeeId,
    required String officeId,
    String leaveType = 'Casual Leave',
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
    int? noOfLeave,
    List<DateTime>? selectedDates,
  }) async {
    if (endDate.isBefore(startDate)) {
      throw Exception('Leave end date cannot be earlier than start date.');
    }
    if (reason.trim().isEmpty) {
      throw Exception('Reason for leave is mandatory.');
    }

    final code = switch (leaveType.toUpperCase()) {
      'CL' || 'CASUAL LEAVE' => 'CL',
      'PL' || 'PAID LEAVE' || 'PRIVILEGE LEAVE' => 'PL',
      'EL' || 'EARNED LEAVE' => 'EL',
      _ => leaveType,
    };
    final totalDays = noOfLeave ??
        ((selectedDates != null && selectedDates.isNotEmpty)
            ? selectedDates.length
            : (endDate.difference(startDate).inDays + 1));

    // Check remaining balance before checking date overlap
    final balance = _leaveBalances
        .where((b) => b.code == code)
        .cast<LeaveBalance?>()
        .firstOrNull;
    if (balance != null && balance.available != null) {
      final pendingDays = _leaveRequests
          .where((r) => r.isPending && r.leaveTypeCode == code)
          .fold<int>(0, (sum, r) => sum + r.totalDays);
      final availableForApply = (balance.available! - pendingDays) < 0
          ? 0
          : (balance.available! - pendingDays);
      if (totalDays > availableForApply) {
        throw Exception(
          'Insufficient $code leave balance (available: $availableForApply day(s)).',
        );
      }
    }

    // Check for overlap (per individual date when selectedDates is provided)
    for (final req in _leaveRequests) {
      if (req.status != ApprovalStatus.rejected &&
          req.status != ApprovalStatus.cancelled) {
        final overlaps = (selectedDates != null && selectedDates.isNotEmpty)
            ? selectedDates.any(req.coversDate)
            : (req.leaveDates.isNotEmpty
                ? req.leaveDates.any(
                    (d) =>
                        !d.isBefore(
                          DateTime(
                            startDate.year,
                            startDate.month,
                            startDate.day,
                          ),
                        ) &&
                        !d.isAfter(
                          DateTime(endDate.year, endDate.month, endDate.day),
                        ),
                  )
                : !(endDate.isBefore(req.startDate) ||
                    startDate.isAfter(req.endDate)));
        if (overlaps) {
          throw Exception(
            'A leave request already exists or is pending for overlapping dates.',
          );
        }
      }
    }

    var leaveId = 'leave-${_uuid.v4()}';
    if (ApiConfig.isConfigured) {
      final result = await ApiClient().post(
        '/leaves',
        body: {
          'leave_type': code,
          'leave_start_from': _ymd(startDate),
          'leave_end_on': _ymd(endDate),
          'no_of_leave': totalDays,
          'leave_reason': reason.trim(),
          if (selectedDates != null && selectedDates.isNotEmpty)
            'leave_dates': selectedDates.map(_ymd).toList(),
        },
      );
      if (result is Map) {
        final data = result['leave'] ?? result['data'] ?? result;
        if (data is Map && (data['id'] ?? data['leave_id']) != null) {
          leaveId = (data['id'] ?? data['leave_id']).toString();
        }
      }
    }

    final leave = LeaveRequest(
      id: leaveId,
      employeeId: employeeId,
      officeId: officeId,
      leaveType: code,
      startDate: startDate,
      endDate: endDate,
      noOfLeave: totalDays,
      leaveDates: selectedDates ?? const [],
      reason: reason.trim(),
      status: ApprovalStatus.pending,
      createdAt: DateTime.now(),
    );

    _leaveRequests.insert(0, leave);

    return leave;
  }

  /// Cancel Pending Leave Request via PATCH /api/v1/leaves/:leaveId/cancel
  Future<bool> deleteLeaveRequest({
    required String requestId,
    required String employeeId,
    String? reason,
  }) async {
    final index = _leaveRequests.indexWhere(
      (r) => r.id == requestId && r.employeeId == employeeId,
    );
    if (index == -1) {
      throw Exception('Leave request not found.');
    }
    final req = _leaveRequests[index];
    if (req.status != ApprovalStatus.pending) {
      throw Exception('Only pending leave requests can be cancelled.');
    }

    if (ApiConfig.isConfigured) {
      await ApiClient().patch(
        '/leaves/$requestId/cancel',
        body: (reason != null && reason.trim().isNotEmpty)
            ? {'reason': reason.trim()}
            : {},
      );
    }

    _leaveRequests.removeAt(index);

    return true;
  }

  List<LeaveRequest> getLeaveRequests() {
    return List.unmodifiable(_leaveRequests);
  }

  List<OfficialDutyRequest> getOfficialDutyRequests() {
    return List.unmodifiable(_dutyRequests);
  }

  AttendanceSession? getTodaySession() {
    if (_todaySession == null) return null;
    final now = DateTime.now();
    final d = _todaySession!.attendanceDate;
    if (d.year != now.year || d.month != now.month || d.day != now.day) {
      _todaySession = null;
      _scheduleEndAt = null;
      _intervals.clear();
      _events.clear();
      return null;
    }
    return _todaySession;
  }

  AttendanceSession? getSessionForDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return _todaySession;
    }
    final key = '${date.year}-${date.month}-${date.day}';
    return _sessionsByDate[key];
  }

  List<AttendanceEvent> getEventsForDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return _events;
    }
    return _events
        .where(
          (e) =>
              e.timestamp.year == date.year &&
              e.timestamp.month == date.month &&
              e.timestamp.day == date.day,
        )
        .toList();
  }

  List<AttendanceInterval> getIntervals() {
    return List.unmodifiable(_intervals);
  }

  List<AttendanceEvent> getEvents() {
    return List.unmodifiable(_events);
  }

  void _closeActiveInterval(DateTime now) {
    for (int i = 0; i < _intervals.length; i++) {
      if (_intervals[i].isActive) {
        final start = _intervals[i].startTime;
        final dur = now.difference(start).inMinutes;
        _intervals[i] = AttendanceInterval(
          id: _intervals[i].id,
          sessionId: _intervals[i].sessionId,
          employeeId: _intervals[i].employeeId,
          intervalType: _intervals[i].intervalType,
          startTime: start,
          endTime: now,
          durationMinutes: dur,
          isAutomatic: _intervals[i].isAutomatic,
          approvalStatus: _intervals[i].approvalStatus,
          notes: _intervals[i].notes,
        );
      }
    }
  }
}
