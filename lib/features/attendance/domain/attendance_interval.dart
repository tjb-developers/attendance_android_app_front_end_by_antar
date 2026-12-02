enum IntervalType {
  working,
  teaBreak,
  automaticBreak,
  officialWork,
  locationUnverified;

  static IntervalType fromString(String val) {
    switch (val) {
      case 'working':
        return IntervalType.working;
      case 'tea_break':
        return IntervalType.teaBreak;
      case 'automatic_break':
        return IntervalType.automaticBreak;
      case 'official_work':
        return IntervalType.officialWork;
      case 'location_unverified':
      default:
        return IntervalType.locationUnverified;
    }
  }

  String toDbString() {
    switch (this) {
      case IntervalType.working:
        return 'working';
      case IntervalType.teaBreak:
        return 'tea_break';
      case IntervalType.automaticBreak:
        return 'automatic_break';
      case IntervalType.officialWork:
        return 'official_work';
      case IntervalType.locationUnverified:
        return 'location_unverified';
    }
  }

  String get displayName {
    switch (this) {
      case IntervalType.working:
        return 'Office Working';
      case IntervalType.teaBreak:
        return 'Break';
      case IntervalType.automaticBreak:
        return 'Automatic Break';
      case IntervalType.officialWork:
        return 'Field Work';
      case IntervalType.locationUnverified:
        return 'Location Unverified';
    }
  }
}

enum ApprovalStatus {
  pending,
  approved,
  rejected,
  cancelled,
  notApplicable;

  static ApprovalStatus fromString(String? val) {
    switch (val) {
      case 'pending':
        return ApprovalStatus.pending;
      case 'approved':
        return ApprovalStatus.approved;
      case 'rejected':
        return ApprovalStatus.rejected;
      case 'cancelled':
        return ApprovalStatus.cancelled;
      default:
        return ApprovalStatus.notApplicable;
    }
  }

  String toDbString() {
    switch (this) {
      case ApprovalStatus.pending:
        return 'pending';
      case ApprovalStatus.approved:
        return 'approved';
      case ApprovalStatus.rejected:
        return 'rejected';
      case ApprovalStatus.cancelled:
        return 'cancelled';
      case ApprovalStatus.notApplicable:
        return 'not_applicable';
    }
  }

  String get displayName {
    switch (this) {
      case ApprovalStatus.pending:
        return 'Pending Approval';
      case ApprovalStatus.approved:
        return 'Approved';
      case ApprovalStatus.rejected:
        return 'Rejected';
      case ApprovalStatus.cancelled:
        return 'Cancelled';
      case ApprovalStatus.notApplicable:
        return 'N/A';
    }
  }
}

class AttendanceInterval {
  final String id;
  final String sessionId;
  final String employeeId;
  final IntervalType intervalType;
  final DateTime startTime;
  final DateTime? endTime;
  final int? durationMinutes;
  final bool isAutomatic;
  final ApprovalStatus approvalStatus;
  final String? notes;

  const AttendanceInterval({
    required this.id,
    required this.sessionId,
    required this.employeeId,
    required this.intervalType,
    required this.startTime,
    this.endTime,
    this.durationMinutes,
    this.isAutomatic = false,
    this.approvalStatus = ApprovalStatus.notApplicable,
    this.notes,
  });

  bool get isActive => endTime == null;

  Duration get calculatedDuration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  factory AttendanceInterval.fromJson(Map<String, dynamic> json) {
    return AttendanceInterval(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      employeeId: json['employee_id'] as String,
      intervalType: IntervalType.fromString(json['interval_type'] as String),
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: json['end_time'] != null
          ? DateTime.parse(json['end_time'] as String)
          : null,
      durationMinutes: json['duration_minutes'] as int?,
      isAutomatic: json['is_automatic'] as bool? ?? false,
      approvalStatus: ApprovalStatus.fromString(
        json['approval_status'] as String?,
      ),
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'session_id': sessionId,
      'employee_id': employeeId,
      'interval_type': intervalType.toDbString(),
      'start_time': startTime.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
      'duration_minutes': durationMinutes,
      'is_automatic': isAutomatic,
      'approval_status': approvalStatus.toDbString(),
      'notes': notes,
    };
  }
}
