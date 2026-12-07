import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/attendance_repository.dart';
import '../domain/attendance_session.dart';
import '../domain/attendance_state.dart';
import '../domain/calendar_models.dart';
import '../../location/providers/location_provider.dart';
import '../../notifications/services/notification_service.dart';
import '../../../core/utils/formatters.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository();
});

final officeBreakScheduleProvider = StateProvider<OfficeBreakSchedule?>(
  (ref) => null,
);

class AttendanceNotifier extends StateNotifier<AttendanceState> {
  final AttendanceRepository _repository;
  final Ref _ref;
  Timer? _liveTickerTimer;

  AttendanceNotifier(this._repository, this._ref)
    : super(const AttendanceState()) {
    _initFromRepository();
  }

  void _initFromRepository() {
    final session = _repository.getTodaySession();
    final intervals = _repository.getIntervals();
    final events = _repository.getEvents();

    if (session != null && !session.isCheckedOut) {
      state = state.copyWith(
        currentSession: session,
        intervals: intervals,
        events: events,
      );
      _startLiveTicker();
    }
  }

  /// Sync today's attendance state from GET /api/v1/attendance/calendar
  Future<void> syncTodayFromBackend(String employeeId) async {
    try {
      final now = DateTime.now();
      await _repository.fetchCalendar(
        from: DateTime(now.year, now.month, 1),
        to: DateTime(now.year, now.month + 1, 0),
        empId: employeeId,
      );
      final session = _repository.getTodaySession();
      if (!mounted) return;
      if (session != null) {
        final calDay = _repository.getCalendarDay(now);
        final intervals = _repository.getIntervals();
        final activeInterval = intervals.where((i) => i.isActive).firstOrNull;
        final elapsed = session.isCheckedOut
            ? Duration(minutes: session.confirmedWorkingMinutes)
            : DateTime.now().difference(session.checkInTime);
        final onBreak = session.activeStatus == SessionActiveStatus.onBreak;
        final onOfficialWork =
            session.activeStatus == SessionActiveStatus.onOfficialWork;
        final elapsedBreak =
            onBreak && calDay?.breakStartAt != null
            ? DateTime.now().difference(calDay!.breakStartAt!.toLocal())
            : Duration.zero;
        final visitStart =
            calDay?.officeVisitStartAt?.toLocal() ?? activeInterval?.startTime;
        final elapsedOfficialWork = onOfficialWork && visitStart != null
            ? DateTime.now().difference(visitStart)
            : Duration.zero;
        final totalBreak =
            Duration(
              minutes: calDay?.breakDuration ?? session.actualBreakMinutes,
            ) +
            (elapsedBreak.isNegative ? Duration.zero : elapsedBreak);
        state = state.copyWith(
          currentSession: session,
          activeInterval: activeInterval,
          intervals: intervals,
          events: _repository.getEvents(),
          elapsedWorkingTime: elapsed.isNegative ? Duration.zero : elapsed,
          elapsedBreakTime: elapsedBreak.isNegative
              ? Duration.zero
              : elapsedBreak,
          elapsedOfficialWorkTime: elapsedOfficialWork.isNegative
              ? Duration.zero
              : elapsedOfficialWork,
          totalAccumulatedBreakTime: totalBreak.isNegative
              ? Duration.zero
              : totalBreak,
        );
        if (!session.isCheckedOut) {
          _startLiveTicker();
        }
      } else if (state.currentSession != null) {
        _liveTickerTimer?.cancel();
        state = state.copyWith(
          clearActiveSession: true,
          intervals: const [],
          events: const [],
          elapsedWorkingTime: Duration.zero,
          elapsedBreakTime: Duration.zero,
          elapsedOfficialWorkTime: Duration.zero,
          totalAccumulatedBreakTime: Duration.zero,
        );
      }
    } catch (_) {}
  }

  /// Start 1-second live ticker
  void _startLiveTicker() {
    _liveTickerTimer?.cancel();
    _liveTickerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!state.isCheckedIn || state.isCheckedOut) {
        timer.cancel();
        return;
      }

      if (state.isWorking) {
        state = state.copyWith(
          elapsedWorkingTime:
              state.elapsedWorkingTime + const Duration(seconds: 1),
        );
      } else if (state.isOnBreak) {
        final newBreakTime =
            state.elapsedBreakTime + const Duration(seconds: 1);
        final newTotalBreak =
            state.totalAccumulatedBreakTime + const Duration(seconds: 1);

        state = state.copyWith(
          elapsedBreakTime: newBreakTime,
          totalAccumulatedBreakTime: newTotalBreak,
        );

        // Check if 60 minutes break allowance reached
        if (newTotalBreak.inMinutes == 60 &&
            newTotalBreak.inSeconds % 60 == 0) {
          NotificationService().notifyBreakAllowanceReached();
        }
        // Excess break backend notification after 75 minutes threshold
        if (newTotalBreak.inMinutes == 76 &&
            newTotalBreak.inSeconds % 60 == 0) {
          NotificationService().notifyExcessBreakRecorded(
            newTotalBreak.inMinutes,
          );
        }
      } else if (state.isOnOfficialWork) {
        state = state.copyWith(
          elapsedOfficialWorkTime:
              state.elapsedOfficialWorkTime + const Duration(seconds: 1),
        );
      }
    });
  }

  /// Check In Employee
  Future<bool> checkIn({
    required String employeeId,
    required String officeId,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
    String? reason,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final locState = _ref.read(locationProvider);

      final session = await _repository.checkIn(
        employeeId: employeeId,
        officeId: officeId,
        latitude: locState.latitude,
        longitude: locState.longitude,
        officeLat: officeLat,
        officeLng: officeLng,
        radiusMeters: radiusMeters,
        reason: reason,
      );

      final intervals = _repository.getIntervals();
      state = state.copyWith(
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        elapsedWorkingTime: Duration.zero,
        elapsedBreakTime: Duration.zero,
        elapsedOfficialWorkTime: Duration.zero,
        totalAccumulatedBreakTime: Duration.zero,
        isLoading: false,
        successMessage: 'Check In Successful!',
      );

      _startLiveTicker();

      // Start automatic geofence monitoring
      _ref
          .read(geofenceManagerProvider)
          .startMonitoring(
            officeLat: officeLat,
            officeLng: officeLng,
            radiusMeters: radiusMeters,
            onExit: () {
              // Automatic break trigger when outside office premises
              if (state.isWorking &&
                  !state.isOnOfficialWork &&
                  !state.isOnBreak) {
                startTeaBreak(employeeId: employeeId, isAutomatic: true);
                NotificationService().notifyAutoBreakStarted();
              }
            },
            onEntry: () {
              // Break and field work are ended manually by the employee.
            },
          );

      NotificationService().notifyCheckedIn();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// Check Out Employee (can be done from ANY location)
  Future<bool> checkOut({
    required String employeeId,
    required double officeLat,
    required double officeLng,
    String? overtimeReason,
  }) async {
    if (state.isLoading || !state.isCheckedIn) return false;
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final locState = _ref.read(locationProvider);

      if (state.isOnBreak) {
        await _repository.endBreakForCheckOut();
      } else if (state.isOnOfficialWork) {
        await _repository.endOfficeWorkForCheckOut(employeeId: employeeId);
      }

      final session = await _repository.checkOut(
        employeeId: employeeId,
        latitude: locState.latitude,
        longitude: locState.longitude,
        officeLat: officeLat,
        officeLng: officeLng,
        overtimeReason: overtimeReason,
      );

      _liveTickerTimer?.cancel();
      _ref.read(geofenceManagerProvider).stopMonitoring();

      final intervals = _repository.getIntervals();
      state = state.copyWith(
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        isLoading: false,
        successMessage: 'Checked Out Successfully!',
      );

      NotificationService().notifyCheckedOut(
        workingHours: AppFormatters.formatMinutes(
          session.confirmedWorkingMinutes,
        ),
        breakHours: AppFormatters.formatMinutes(session.actualBreakMinutes),
      );

      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// Start Tea Break
  Future<void> startTeaBreak({
    required String employeeId,
    bool isAutomatic = false,
  }) async {
    if (!state.isWorking) return;
    try {
      await _repository.startTeaBreak(
        employeeId: employeeId,
        isAutomatic: isAutomatic,
      );
      _ref.read(geofenceManagerProvider).markOutside();
      final session = _repository.getTodaySession();

      final intervals = _repository.getIntervals();
      state = state.copyWith(
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        elapsedBreakTime: Duration.zero,
      );
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  /// End Tea Break (manual requires GPS verification inside office)
  Future<bool> endTeaBreak({
    required String employeeId,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
    bool isAutomatic = false,
  }) async {
    if (!state.isOnBreak) return false;

    try {
      final locState = _ref.read(locationProvider);

      await _repository.endTeaBreak(
        employeeId: employeeId,
        latitude: locState.latitude,
        longitude: locState.longitude,
        officeLat: officeLat,
        officeLng: officeLng,
        radiusMeters: radiusMeters,
        isAutomatic: isAutomatic,
      );

      final session = _repository.getTodaySession();

      final intervals = _repository.getIntervals();
      state = state.copyWith(
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        elapsedBreakTime: Duration.zero,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// Start field work
  Future<bool> startOfficeWork({
    required String employeeId,
    required String officeId,
    String reason = 'Field Work',
  }) async {
    if (state.isLoading || !state.isWorking) return false;
    state = state.copyWith(isLoading: true);
    try {
      final locState = _ref.read(locationProvider);

      await _repository.startOfficeWork(
        employeeId: employeeId,
        officeId: officeId,
        reason: reason,
        latitude: locState.latitude,
        longitude: locState.longitude,
      );

      _ref.read(geofenceManagerProvider).markOutside();
      final session = _repository.getTodaySession();
      final intervals = _repository.getIntervals();

      state = state.copyWith(
        isLoading: false,
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        elapsedOfficialWorkTime: Duration.zero,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  /// End Office Work
  Future<bool> endOfficeWork({
    required String employeeId,
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
  }) async {
    if (state.isLoading || !state.isOnOfficialWork) return false;
    state = state.copyWith(isLoading: true);
    try {
      final locState = _ref.read(locationProvider);

      await _repository.endOfficeWork(
        employeeId: employeeId,
        latitude: locState.latitude,
        longitude: locState.longitude,
        officeLat: officeLat,
        officeLng: officeLng,
        radiusMeters: radiusMeters,
      );

      final session = _repository.getTodaySession();
      final intervals = _repository.getIntervals();

      state = state.copyWith(
        isLoading: false,
        currentSession: session,
        activeInterval: intervals.where((i) => i.isActive).lastOrNull,
        intervals: intervals,
        events: _repository.getEvents(),
        elapsedOfficialWorkTime: Duration.zero,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(errorMessage: null, successMessage: null);
  }

  @override
  void dispose() {
    _liveTickerTimer?.cancel();
    super.dispose();
  }
}

final attendanceProvider =
    StateNotifierProvider<AttendanceNotifier, AttendanceState>((ref) {
      final repo = ref.watch(attendanceRepositoryProvider);
      return AttendanceNotifier(repo, ref);
    });
