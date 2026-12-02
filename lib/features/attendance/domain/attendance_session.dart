enum SessionActiveStatus {
  notCheckedIn,
  working,
  onBreak,
  onOfficialWork,
  checkedOut,
  finalized;

  static SessionActiveStatus fromString(String val) {
    switch (val) {
      case 'working':
        return SessionActiveStatus.working;
      case 'on_break':
        return SessionActiveStatus.onBreak;
      case 'on_official_work':
        return SessionActiveStatus.onOfficialWork;
      case 'checked_out':
        return SessionActiveStatus.checkedOut;
      case 'finalized':
        return SessionActiveStatus.finalized;
      case 'not_checked_in':
      default:
        return SessionActiveStatus.notCheckedIn;
    }
  }

  String toDbString() {
    switch (this) {
      case SessionActiveStatus.working:
        return 'working';
      case SessionActiveStatus.onBreak:
        return 'on_break';
      case SessionActiveStatus.onOfficialWork:
        return 'on_official_work';
      case SessionActiveStatus.checkedOut:
        return 'checked_out';
      case SessionActiveStatus.finalized:
        return 'finalized';
      case SessionActiveStatus.notCheckedIn:
        return 'not_checked_in';
    }
  }

  String get displayName {
    switch (this) {
      case SessionActiveStatus.working:
        return 'WORKING';
      case SessionActiveStatus.onBreak:
        return 'ON BREAK';
      case SessionActiveStatus.onOfficialWork:
        return 'FIELD WORK';
      case SessionActiveStatus.checkedOut:
        return 'Checked Out';
      case SessionActiveStatus.finalized:
        return 'Finalized';
      case SessionActiveStatus.notCheckedIn:
        return 'Not Checked In';
    }
  }
}

class AttendanceSession {
  final String id;
  final String employeeId;
  final String officeId;
  final DateTime attendanceDate;
  final DateTime checkInTime;
  final DateTime? checkOutTime; // Null before check-out completed
  final SessionActiveStatus activeStatus;

  final int officeWorkingMinutes;
  final int actualBreakMinutes;
  final int approvedOfficialWorkMinutes;
  final int pendingOfficialWorkMinutes;
  final int confirmedWorkingMinutes;

  final double checkInLatitude;
  final double checkInLongitude;
  final double checkInDistanceMeters;
  final double? checkOutLatitude;
  final double? checkOutLongitude;
  final double? checkOutDistanceMeters;
  final bool isFinalized;

  const AttendanceSession({
    required this.id,
    required this.employeeId,
    required this.officeId,
    required this.attendanceDate,
    required this.checkInTime,
    this.checkOutTime,
    required this.activeStatus,
    this.officeWorkingMinutes = 0,
    this.actualBreakMinutes = 0,
    this.approvedOfficialWorkMinutes = 0,
    this.pendingOfficialWorkMinutes = 0,
    this.confirmedWorkingMinutes = 0,
    required this.checkInLatitude,
    required this.checkInLongitude,
    required this.checkInDistanceMeters,
    this.checkOutLatitude,
    this.checkOutLongitude,
    this.checkOutDistanceMeters,
    this.isFinalized = false,
  });

  bool get isCheckedIn => activeStatus != SessionActiveStatus.notCheckedIn;
  bool get isCheckedOut =>
      activeStatus == SessionActiveStatus.checkedOut || isFinalized;

  factory AttendanceSession.fromJson(Map<String, dynamic> json) {
    return AttendanceSession(
      id: json['id'] as String,
      employeeId: json['employee_id'] as String,
      officeId: json['office_id'] as String,
      attendanceDate: DateTime.parse(json['attendance_date'] as String),
      checkInTime: DateTime.parse(json['check_in_time'] as String),
      checkOutTime: json['check_out_time'] != null
          ? DateTime.parse(json['check_out_time'] as String)
          : null,
      activeStatus: SessionActiveStatus.fromString(
        json['active_status'] as String,
      ),
      officeWorkingMinutes: json['office_working_minutes'] as int? ?? 0,
      actualBreakMinutes: json['actual_break_minutes'] as int? ?? 0,
      approvedOfficialWorkMinutes:
          json['approved_official_work_minutes'] as int? ?? 0,
      pendingOfficialWorkMinutes:
          json['pending_official_work_minutes'] as int? ?? 0,
      confirmedWorkingMinutes: json['confirmed_working_minutes'] as int? ?? 0,
      checkInLatitude: (json['check_in_latitude'] as num?)?.toDouble() ?? 0.0,
      checkInLongitude: (json['check_in_longitude'] as num?)?.toDouble() ?? 0.0,
      checkInDistanceMeters:
          (json['check_in_distance_meters'] as num?)?.toDouble() ?? 0.0,
      checkOutLatitude: (json['check_out_latitude'] as num?)?.toDouble(),
      checkOutLongitude: (json['check_out_longitude'] as num?)?.toDouble(),
      checkOutDistanceMeters: (json['check_out_distance_meters'] as num?)
          ?.toDouble(),
      isFinalized: json['is_finalized'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'office_id': officeId,
      'attendance_date': attendanceDate.toIso8601String(),
      'check_in_time': checkInTime.toIso8601String(),
      'check_out_time': checkOutTime?.toIso8601String(),
      'active_status': activeStatus.toDbString(),
      'office_working_minutes': officeWorkingMinutes,
      'actual_break_minutes': actualBreakMinutes,
      'approved_official_work_minutes': approvedOfficialWorkMinutes,
      'pending_official_work_minutes': pendingOfficialWorkMinutes,
      'confirmed_working_minutes': confirmedWorkingMinutes,
      'check_in_latitude': checkInLatitude,
      'check_in_longitude': checkInLongitude,
      'check_in_distance_meters': checkInDistanceMeters,
      'check_out_latitude': checkOutLatitude,
      'check_out_longitude': checkOutLongitude,
      'check_out_distance_meters': checkOutDistanceMeters,
      'is_finalized': isFinalized,
    };
  }
}
