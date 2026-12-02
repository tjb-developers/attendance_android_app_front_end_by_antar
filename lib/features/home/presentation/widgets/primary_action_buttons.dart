import 'package:flutter/material.dart';

import '../../../../shared/widgets/portal_widgets.dart';
import '../../../attendance/domain/attendance_state.dart';

class PrimaryActionButtons extends StatelessWidget {
  const PrimaryActionButtons({
    super.key,
    required this.state,
    required this.onTeaBreakPressed,
    required this.onOfficeWorkPressed,
  });
  final AttendanceState state;
  final VoidCallback onTeaBreakPressed, onOfficeWorkPressed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PortalAction(
          state.isOnBreak ? 'End Break' : 'Take Break',
          icon: Icons.coffee_outlined,
          color: const Color(0xff92400e),
          fill: const Color(0xfffffbeb),
          border: const Color(0xfffcd34d),
          radius: 16,
          height: 40,
          onTap: state.isLoading || state.isOnOfficialWork
              ? null
              : onTeaBreakPressed,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: PortalAction(
          state.isOnOfficialWork ? 'Finish field work' : 'Field Work',
          icon: Icons.commute_rounded,
          color: portalIndigo,
          fill: const Color(0xffeef2ff),
          border: const Color(0xffc7d2fe),
          radius: 16,
          height: 40,
          onTap: state.isLoading || state.isOnBreak
              ? null
              : onOfficeWorkPressed,
        ),
      ),
    ],
  );
}
