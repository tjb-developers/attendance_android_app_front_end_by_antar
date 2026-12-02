import 'package:flutter_riverpod/flutter_riverpod.dart';

class LeaveBalance {
  const LeaveBalance(
    this.code,
    this.label,
    this.available,
    this.quota, {
    this.usedDays,
    this.periodType,
    this.isApplicable = true,
  });

  final String code, label;
  final int? available, quota, usedDays;
  final String? periodType;
  final bool isApplicable;

  factory LeaveBalance.fromJson(Map<String, dynamic> json) {
    final code = (json['leave_category'] ??
            json['leave_type'] ??
            json['code'] ??
            'CL')
        .toString()
        .toUpperCase();
    final label = switch (code) {
      'CL' => 'Casual Leave',
      'PL' => 'Privilege Leave',
      'EL' => 'Earned Leave',
      _ => code,
    };
    return LeaveBalance(
      code,
      label,
      (json['remaining_days'] as num?)?.toInt(),
      (json['allocated_days'] as num?)?.toInt(),
      usedDays: (json['used_days'] as num?)?.toInt(),
      periodType: json['period_type']?.toString(),
      isApplicable: json['is_applicable'] != false,
    );
  }
}

final leaveEntitlementsStateProvider = StateProvider<List<LeaveBalance>>(
  (ref) => const [
    LeaveBalance('CL', 'Casual Leave', null, null),
    LeaveBalance('PL', 'Privilege Leave', null, null),
    LeaveBalance('EL', 'Earned Leave', null, null),
  ],
);

final leaveBalancesProvider = Provider<List<LeaveBalance>>((ref) {
  return ref.watch(leaveEntitlementsStateProvider);
});
