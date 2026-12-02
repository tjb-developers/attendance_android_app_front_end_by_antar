import 'attendance_session.dart';
import 'attendance_interval.dart';
import 'attendance_event.dart';

class AttendanceState {
  final AttendanceSession? currentSession;
  final AttendanceInterval? activeInterval;
  final List<AttendanceInterval> intervals;
  final List<AttendanceEvent> events;

  // Live Timers
  final Duration elapsedWorkingTime;
  final Duration elapsedBreakTime;
  final Duration elapsedOfficialWorkTime;
  final Duration totalAccumulatedBreakTime;

  // GPS Status
  final bool isInsideOffice;
  final double currentDistanceMeters;
  final double currentAccuracy;
  final bool isGpsReady;

  // Operational Flags
  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;

  const AttendanceState({
    this.currentSession,
    this.activeInterval,
    this.intervals = const [],
    this.events = const [],
    this.elapsedWorkingTime = Duration.zero,
    this.elapsedBreakTime = Duration.zero,
    this.elapsedOfficialWorkTime = Duration.zero,
    this.totalAccumulatedBreakTime = Duration.zero,
    this.isInsideOffice = false,
    this.currentDistanceMeters = 0.0,
    this.currentAccuracy = 0.0,
    this.isGpsReady = false,
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  bool get isCheckedIn =>
      currentSession != null &&
      currentSession!.activeStatus != SessionActiveStatus.notCheckedIn &&
      !currentSession!.isCheckedOut;

  bool get isWorking =>
      isCheckedIn && currentSession!.activeStatus == SessionActiveStatus.working;

  bool get isOnBreak =>
      isCheckedIn && currentSession!.activeStatus == SessionActiveStatus.onBreak;

  bool get isOnOfficialWork =>
      isCheckedIn && currentSession!.activeStatus == SessionActiveStatus.onOfficialWork;

  bool get isCheckedOut =>
      currentSession != null && currentSession!.isCheckedOut;

  // Break policy helper: Daily standard allowance is 60 minutes
  int get remainingStandardBreakMinutes {
    const allowance = 60;
    final usedMinutes = totalAccumulatedBreakTime.inMinutes;
    final remaining = allowance - usedMinutes;
    return remaining > 0 ? remaining : 0;
  }

  // Excess break occurs after 75 cumulative minutes (60 standard + 15 grace backend threshold)
  int get excessBreakMinutes {
    const backendExcessThreshold = 75;
    final usedMinutes = totalAccumulatedBreakTime.inMinutes;
    if (usedMinutes > backendExcessThreshold) {
      return usedMinutes - backendExcessThreshold;
    }
    return 0;
  }

  AttendanceState copyWith({
    AttendanceSession? currentSession,
    AttendanceInterval? activeInterval,
    List<AttendanceInterval>? intervals,
    List<AttendanceEvent>? events,
    Duration? elapsedWorkingTime,
    Duration? elapsedBreakTime,
    Duration? elapsedOfficialWorkTime,
    Duration? totalAccumulatedBreakTime,
    bool? isInsideOffice,
    double? currentDistanceMeters,
    double? currentAccuracy,
    bool? isGpsReady,
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
    bool clearActiveSession = false,
  }) {
    return AttendanceState(
      currentSession: clearActiveSession ? null : (currentSession ?? this.currentSession),
      activeInterval: clearActiveSession ? null : (activeInterval ?? this.activeInterval),
      intervals: intervals ?? this.intervals,
      events: events ?? this.events,
      elapsedWorkingTime: elapsedWorkingTime ?? this.elapsedWorkingTime,
      elapsedBreakTime: elapsedBreakTime ?? this.elapsedBreakTime,
      elapsedOfficialWorkTime: elapsedOfficialWorkTime ?? this.elapsedOfficialWorkTime,
      totalAccumulatedBreakTime: totalAccumulatedBreakTime ?? this.totalAccumulatedBreakTime,
      isInsideOffice: isInsideOffice ?? this.isInsideOffice,
      currentDistanceMeters: currentDistanceMeters ?? this.currentDistanceMeters,
      currentAccuracy: currentAccuracy ?? this.currentAccuracy,
      isGpsReady: isGpsReady ?? this.isGpsReady,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

