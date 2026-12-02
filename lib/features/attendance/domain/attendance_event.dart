import 'attendance_interval.dart';

enum AttendanceEventType {
  checkIn,
  workingStarted,
  teaBreakStarted,
  automaticBreakStarted,
  breakEnded,
  officeWorkStarted,
  officeWorkEnded,
  checkOut,
  leaveApproved,
  leaveRejected,
  attendanceCorrection;

  static AttendanceEventType fromString(String val) {
    switch (val) {
      case 'check_in':
        return AttendanceEventType.checkIn;
      case 'working_started':
        return AttendanceEventType.workingStarted;
      case 'tea_break_started':
        return AttendanceEventType.teaBreakStarted;
      case 'automatic_break_started':
        return AttendanceEventType.automaticBreakStarted;
      case 'break_ended':
        return AttendanceEventType.breakEnded;
      case 'office_work_started':
        return AttendanceEventType.officeWorkStarted;
      case 'office_work_ended':
        return AttendanceEventType.officeWorkEnded;
      case 'check_out':
        return AttendanceEventType.checkOut;
      case 'leave_approved':
        return AttendanceEventType.leaveApproved;
      case 'leave_rejected':
        return AttendanceEventType.leaveRejected;
      case 'attendance_correction':
      default:
        return AttendanceEventType.attendanceCorrection;
    }
  }

  String toDbString() {
    switch (this) {
      case AttendanceEventType.checkIn:
        return 'check_in';
      case AttendanceEventType.workingStarted:
        return 'working_started';
      case AttendanceEventType.teaBreakStarted:
        return 'tea_break_started';
      case AttendanceEventType.automaticBreakStarted:
        return 'automatic_break_started';
      case AttendanceEventType.breakEnded:
        return 'break_ended';
      case AttendanceEventType.officeWorkStarted:
        return 'office_work_started';
      case AttendanceEventType.officeWorkEnded:
        return 'office_work_ended';
      case AttendanceEventType.checkOut:
        return 'check_out';
      case AttendanceEventType.leaveApproved:
        return 'leave_approved';
      case AttendanceEventType.leaveRejected:
        return 'leave_rejected';
      case AttendanceEventType.attendanceCorrection:
        return 'attendance_correction';
    }
  }

  String get displayName {
    switch (this) {
      case AttendanceEventType.checkIn:
        return 'Checked In';
      case AttendanceEventType.workingStarted:
        return 'Working Started';
      case AttendanceEventType.teaBreakStarted:
        return 'Break Started';
      case AttendanceEventType.automaticBreakStarted:
        return 'Automatic Break Started';
      case AttendanceEventType.breakEnded:
        return 'Break Ended';
      case AttendanceEventType.officeWorkStarted:
        return 'Field work started';
      case AttendanceEventType.officeWorkEnded:
        return 'Field work ended';
      case AttendanceEventType.checkOut:
        return 'Checked Out';
      case AttendanceEventType.leaveApproved:
        return 'Leave Approved';
      case AttendanceEventType.leaveRejected:
        return 'Leave Rejected';
      case AttendanceEventType.attendanceCorrection:
        return 'Attendance Correction';
    }
  }
}

class AttendanceEvent {
  final String id;
  final String? sessionId;
  final String employeeId;
  final AttendanceEventType eventType;
  final DateTime timestamp;
  final bool isManual;
  final int? durationSeconds;
  final ApprovalStatus? approvalStatus;
  final Map<String, dynamic>? metadata;

  const AttendanceEvent({
    required this.id,
    this.sessionId,
    required this.employeeId,
    required this.eventType,
    required this.timestamp,
    this.isManual = true,
    this.durationSeconds,
    this.approvalStatus,
    this.metadata,
  });

  factory AttendanceEvent.fromJson(Map<String, dynamic> json) {
    return AttendanceEvent(
      id: json['id'] as String,
      sessionId: json['session_id'] as String?,
      employeeId: json['employee_id'] as String,
      eventType: AttendanceEventType.fromString(json['event_type'] as String),
      timestamp: DateTime.parse(json['timestamp'] as String),
      isManual: json['is_manual'] as bool? ?? true,
      durationSeconds: json['duration_seconds'] as int?,
      approvalStatus: json['approval_status'] != null
          ? ApprovalStatus.fromString(json['approval_status'] as String)
          : null,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'session_id': sessionId,
      'employee_id': employeeId,
      'event_type': eventType.toDbString(),
      'timestamp': timestamp.toIso8601String(),
      'is_manual': isManual,
      'duration_seconds': durationSeconds,
      'approval_status': approvalStatus?.toDbString(),
      'metadata': metadata,
    };
  }
}
