import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../location/providers/location_provider.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../home/presentation/active_duty_layout.dart';
import '../../home/presentation/duty_dialogs.dart';

class ActiveOfficeWorkScreen extends ConsumerWidget {
  const ActiveOfficeWorkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employee = ref.watch(authProvider).employee;
    final location = ref.watch(locationProvider);
    final state = ref.watch(attendanceProvider);
    final office = employee?.assignedOffice;

    return ActiveDutyLayout(
      state: state,
      isBreak: false,
      insideOffice: location.isInsideOffice,
      details: state.isOnOfficialWork ? state.activeInterval?.notes : null,
      onAction:
          employee == null ||
              (state.isOnOfficialWork && !location.isInsideOffice)
          ? null
          : () async {
              final ending = state.isOnOfficialWork;
              final dialogResult = await DutyDialogs.fieldWork(
                context,
                employee,
                ending: ending,
              );
              if (dialogResult?.confirmed != true || !context.mounted) return;
              final reason = dialogResult?.reason ?? 'Field Work';
              final current = ref.read(attendanceProvider);
              if (ending ? !current.isOnOfficialWork : !current.isWorking) {
                return;
              }
              final notifier = ref.read(attendanceProvider.notifier);
              if (!state.isOnOfficialWork) {
                final success = await notifier.startOfficeWork(
                  employeeId: employee.id,
                  officeId: office?.id ?? employee.officeId,
                  reason: reason,
                );
                if (success && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Field Work started.')),
                  );
                }
                return;
              }
              final success = await notifier.endOfficeWork(
                employeeId: employee.id,
                officeLat: office?.latitude ?? AppConstants.fallbackOfficeLat,
                officeLng: office?.longitude ?? AppConstants.fallbackOfficeLng,
                radiusMeters:
                    office?.radiusMeters ??
                    AppConstants.defaultOfficeRadiusMeters,
              );
              if (success && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Field work finished. Your time is pending office review.',
                    ),
                  ),
                );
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
