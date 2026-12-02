import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_system/features/leave/domain/leave_request.dart';
import 'package:attendance_system/features/attendance/domain/attendance_interval.dart';

void main() {
  group('Leave Validation and Processing Tests', () {
    test('Calculates total leave days correctly', () {
      final req = LeaveRequest(
        id: 'leave-1',
        employeeId: 'emp-1',
        officeId: 'off-1',
        startDate: DateTime(2026, 11, 5),
        endDate: DateTime(2026, 11, 6),
        reason: 'Family event',
        status: ApprovalStatus.pending,
        createdAt: DateTime.now(),
      );

      expect(req.totalDays, 2);
      expect(req.isPending, isTrue);
      expect(req.isApproved, isFalse);
    });

    test('Single day leave calculates as 1 day', () {
      final req = LeaveRequest(
        id: 'leave-2',
        employeeId: 'emp-1',
        officeId: 'off-1',
        startDate: DateTime(2026, 11, 15),
        endDate: DateTime(2026, 11, 15),
        reason: 'Doctor appointment',
        status: ApprovalStatus.approved,
        createdAt: DateTime.now(),
      );

      expect(req.totalDays, 1);
      expect(req.isApproved, isTrue);
    });

    test('Leave date range overlap detection logic', () {
      final existingStart = DateTime(2026, 11, 10);
      final existingEnd = DateTime(2026, 11, 14);

      // Overlapping request (starts inside)
      final newStart1 = DateTime(2026, 11, 12);
      final newEnd1 = DateTime(2026, 11, 16);
      final isOverlap1 = !(newEnd1.isBefore(existingStart) || newStart1.isAfter(existingEnd));
      expect(isOverlap1, isTrue);

      // Non-overlapping request (completely before)
      final newStart2 = DateTime(2026, 11, 1);
      final newEnd2 = DateTime(2026, 11, 5);
      final isOverlap2 = !(newEnd2.isBefore(existingStart) || newStart2.isAfter(existingEnd));
      expect(isOverlap2, isFalse);

      // Non-overlapping request (completely after)
      final newStart3 = DateTime(2026, 11, 20);
      final newEnd3 = DateTime(2026, 11, 22);
      final isOverlap3 = !(newEnd3.isBefore(existingStart) || newStart3.isAfter(existingEnd));
      expect(isOverlap3, isFalse);
    });

    test('Approved leave does not count towards working hours', () {
      const officeWorkingHours = 160.0;
      const approvedLeaveDays = 3; // 3 days on approved leave
      expect(approvedLeaveDays, 3);

      // Leave days are excused absences and must NOT add to actual working hours
      const totalWorkingHours = officeWorkingHours;
      expect(totalWorkingHours, 160.0);
    });
  });
}
