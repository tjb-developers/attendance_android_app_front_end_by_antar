import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../location/providers/location_provider.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../home/presentation/active_duty_layout.dart';
import '../../home/presentation/duty_dialogs.dart';

class TeaBreakScreen extends ConsumerWidget {
  const TeaBreakScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employee = ref.watch(authProvider).employee;
    final location = ref.watch(locationProvider);
    final state = ref.watch(attendanceProvider);
    final office = employee?.assignedOffice;

    return ActiveDutyLayout(
      state: state,
      isBreak: true,
      insideOffice: location.isInsideOffice,
      onAction:
          employee == null || (state.isOnBreak && !location.isInsideOffice)
          ? null
          : () async {
              if (await DutyDialogs.breakChange(context, employee, state) !=
                      true ||
                  !context.mounted)
                return;
              final current = ref.read(attendanceProvider);
              if (current.isOnBreak != state.isOnBreak || !current.isCheckedIn)
                return;
              final notifier = ref.read(attendanceProvider.notifier);
              if (!state.isOnBreak) {
                await notifier.startTeaBreak(employeeId: employee.id);
                return;
              }
              final success = await notifier.endTeaBreak(
                employeeId: employee.id,
                officeLat: office?.latitude ?? AppConstants.fallbackOfficeLat,
                officeLng: office?.longitude ?? AppConstants.fallbackOfficeLng,
                radiusMeters:
                    office?.radiusMeters ??
                    AppConstants.defaultOfficeRadiusMeters,
              );
              if (success && context.mounted) {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              }
            },
    );
  }
}
