import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/leave_request.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../attendance/domain/attendance_interval.dart';

enum LeaveFilterType { all, pending, approved, rejected, cancelled }

class LeaveState {
  final List<LeaveRequest> requests;
  final LeaveFilterType activeFilter;
  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;

  const LeaveState({
    this.requests = const [],
    this.activeFilter = LeaveFilterType.all,
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  List<LeaveRequest> get filteredRequests {
    switch (activeFilter) {
      case LeaveFilterType.pending:
        return requests.where((r) => r.status == ApprovalStatus.pending).toList();
      case LeaveFilterType.approved:
        return requests.where((r) => r.status == ApprovalStatus.approved).toList();
      case LeaveFilterType.rejected:
        return requests.where((r) => r.status == ApprovalStatus.rejected).toList();
      case LeaveFilterType.cancelled:
        return requests.where((r) => r.status == ApprovalStatus.cancelled).toList();
      case LeaveFilterType.all:
        return requests;
    }
  }

  LeaveState copyWith({
    List<LeaveRequest>? requests,
    LeaveFilterType? activeFilter,
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
  }) {
    return LeaveState(
      requests: requests ?? this.requests,
      activeFilter: activeFilter ?? this.activeFilter,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

class LeaveNotifier extends StateNotifier<LeaveState> {
  final AttendanceRepository _repository;

  LeaveNotifier(this._repository) : super(const LeaveState()) {
    loadRequests();
  }

  void loadRequests() {
    final list = _repository.getLeaveRequests();
    state = state.copyWith(requests: list);
  }

  Future<void> refreshFromBackend(String employeeId) async {
    if (employeeId.isEmpty) return;
    final list = await _repository.fetchLeaves(employeeId);
    if (mounted) {
      state = state.copyWith(requests: list);
    }
  }

  void setFilter(LeaveFilterType filter) {
    state = state.copyWith(activeFilter: filter);
  }

  Future<bool> submitLeave({
    required String employeeId,
    required String officeId,
    String leaveType = 'Casual Leave',
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
    int? noOfLeave,
    List<DateTime>? selectedDates,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null, successMessage: null);

    try {
      await _repository.submitLeaveRequest(
        employeeId: employeeId,
        officeId: officeId,
        leaveType: leaveType,
        startDate: startDate,
        endDate: endDate,
        reason: reason,
        noOfLeave: noOfLeave,
        selectedDates: selectedDates,
      );

      final updated = _repository.getLeaveRequests();
      state = state.copyWith(
        requests: updated,
        isLoading: false,
        successMessage: 'Leave request submitted successfully!',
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

  Future<bool> deleteLeaveRequest({
    required String requestId,
    required String employeeId,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null, successMessage: null);
    try {
      await _repository.deleteLeaveRequest(requestId: requestId, employeeId: employeeId);
      final updated = _repository.getLeaveRequests();
      state = state.copyWith(
        requests: updated,
        isLoading: false,
        successMessage: 'Leave request deleted successfully.',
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
}

final leaveProvider = StateNotifierProvider<LeaveNotifier, LeaveState>((ref) {
  final repo = ref.watch(attendanceRepositoryProvider);
  return LeaveNotifier(repo);
});

