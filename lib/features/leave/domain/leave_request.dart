import '../../attendance/domain/attendance_interval.dart';

class LeaveRequest {
  final String id;
  final String employeeId;
  final String officeId;
  final String? officeName;
  final String leaveType;
  final DateTime startDate;
  final DateTime endDate;
  final int? noOfLeave;
  final String reason;
  final ApprovalStatus status;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? adminRemarks;
  final DateTime createdAt;

  const LeaveRequest({
    required this.id,
    required this.employeeId,
    required this.officeId,
    this.officeName,
    this.leaveType = 'CL',
    required this.startDate,
    required this.endDate,
    this.noOfLeave,
    required this.reason,
    this.status = ApprovalStatus.pending,
    this.reviewedBy,
    this.reviewedAt,
    this.adminRemarks,
    required this.createdAt,
  });

  bool get isPending => status == ApprovalStatus.pending;
  bool get isApproved => status == ApprovalStatus.approved;
  bool get isRejected => status == ApprovalStatus.rejected;
  bool get isCancelled => status == ApprovalStatus.cancelled;

  int get totalDays {
    return noOfLeave ?? (endDate.difference(startDate).inDays + 1);
  }

  String get leaveTypeCode {
    switch (leaveType.toUpperCase()) {
      case 'CL':
      case 'CASUAL LEAVE':
        return 'CL';
      case 'PL':
      case 'PRIVILEGE LEAVE':
        return 'PL';
      case 'EL':
      case 'EARNED LEAVE':
        return 'EL';
      default:
        return leaveType;
    }
  }

  String get leaveTypeDisplayName {
    switch (leaveTypeCode) {
      case 'CL':
        return 'Casual Leave';
      case 'PL':
        return 'Privilege Leave';
      case 'EL':
        return 'Earned Leave';
      default:
        return leaveType;
    }
  }

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    final startRaw =
        (json['leave_start_from'] ?? json['start_date'] ?? '').toString();
    final endRaw =
        (json['leave_end_on'] ?? json['end_date'] ?? startRaw).toString();
    final statusRaw =
        (json['leave_status'] ?? json['status'])?.toString().toLowerCase();
    final appliedRaw = json['leave_applied_date'] ?? json['created_at'];
    return LeaveRequest(
      id: (json['id'] ?? json['leave_id'] ?? '').toString(),
      employeeId: (json['emp_id'] ?? json['employee_id'] ?? '').toString(),
      officeId: (json['office_id'] ?? '').toString(),
      officeName: json['office_name']?.toString(),
      leaveType: (json['leave_type'] ?? 'CL').toString(),
      startDate: DateTime.tryParse(startRaw) ?? DateTime.now(),
      endDate: DateTime.tryParse(endRaw) ?? DateTime.now(),
      noOfLeave: (json['no_of_leave'] as num?)?.toInt(),
      reason: (json['leave_reason'] ?? json['reason'] ?? '').toString(),
      status: ApprovalStatus.fromString(statusRaw),
      reviewedBy:
          (json['reviewed_by'] ?? json['leave_accepted_by_admin_id'])
              ?.toString(),
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString())?.toLocal()
          : null,
      adminRemarks:
          (json['review_reason'] ?? json['admin_remarks'])?.toString(),
      createdAt: appliedRaw != null
          ? (DateTime.tryParse(appliedRaw.toString())?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'office_id': officeId,
      'leave_type': leaveTypeCode,
      'leave_start_from': startDate.toIso8601String().split('T').first,
      'leave_end_on': endDate.toIso8601String().split('T').first,
      'no_of_leave': totalDays,
      'leave_reason': reason,
      'status': status.toDbString(),
      'reviewed_by': reviewedBy,
      'reviewed_at': reviewedAt?.toIso8601String(),
      'review_reason': adminRemarks,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
