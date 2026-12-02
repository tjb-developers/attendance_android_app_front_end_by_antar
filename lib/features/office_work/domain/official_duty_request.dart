import '../../attendance/domain/attendance_interval.dart';

class OfficialDutyRequest {
  final String id;
  final String employeeId;
  final String officeId;
  final DateTime attendanceDate;
  final String reason;
  final String? destination;
  final String? expectedReturnTime;
  final DateTime startTime;
  final DateTime? endTime;
  final int? durationMinutes;
  final ApprovalStatus approvalStatus;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? adminRemarks;
  final double? evidenceLatitude;
  final double? evidenceLongitude;

  const OfficialDutyRequest({
    required this.id,
    required this.employeeId,
    required this.officeId,
    required this.attendanceDate,
    required this.reason,
    this.destination,
    this.expectedReturnTime,
    required this.startTime,
    this.endTime,
    this.durationMinutes,
    this.approvalStatus = ApprovalStatus.pending,
    this.reviewedBy,
    this.reviewedAt,
    this.adminRemarks,
    this.evidenceLatitude,
    this.evidenceLongitude,
  });

  bool get isPending => approvalStatus == ApprovalStatus.pending;
  bool get isApproved => approvalStatus == ApprovalStatus.approved;
  bool get isRejected => approvalStatus == ApprovalStatus.rejected;

  factory OfficialDutyRequest.fromJson(Map<String, dynamic> json) {
    return OfficialDutyRequest(
      id: json['id'] as String,
      employeeId: json['employee_id'] as String,
      officeId: json['office_id'] as String,
      attendanceDate: DateTime.parse(json['attendance_date'] as String),
      reason: json['reason'] as String,
      destination: json['destination'] as String?,
      expectedReturnTime: json['expected_return_time'] as String?,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: json['end_time'] != null ? DateTime.parse(json['end_time'] as String) : null,
      durationMinutes: json['duration_minutes'] as int?,
      approvalStatus: ApprovalStatus.fromString(json['approval_status'] as String?),
      reviewedBy: json['reviewed_by'] as String?,
      reviewedAt: json['reviewed_at'] != null ? DateTime.parse(json['reviewed_at'] as String) : null,
      adminRemarks: json['admin_remarks'] as String?,
      evidenceLatitude: (json['evidence_latitude'] as num?)?.toDouble(),
      evidenceLongitude: (json['evidence_longitude'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'office_id': officeId,
      'attendance_date': attendanceDate.toIso8601String(),
      'reason': reason,
      'destination': destination,
      'expected_return_time': expectedReturnTime,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
      'duration_minutes': durationMinutes,
      'approval_status': approvalStatus.toDbString(),
      'reviewed_by': reviewedBy,
      'reviewed_at': reviewedAt?.toIso8601String(),
      'admin_remarks': adminRemarks,
      'evidence_latitude': evidenceLatitude,
      'evidence_longitude': evidenceLongitude,
    };
  }
}

