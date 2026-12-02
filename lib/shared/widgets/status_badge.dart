import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

enum StatusBadgeType {
  working,
  onBreak,
  officialWork,
  pending,
  approved,
  rejected,
  absent,
  holiday,
  weeklyOff,
  neutral,
}

class StatusBadge extends StatelessWidget {
  final String label;
  final StatusBadgeType type;
  final IconData? icon;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.label,
    required this.type,
    this.icon,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    switch (type) {
      case StatusBadgeType.working:
        bg = AppColors.greenLight;
        fg = AppColors.greenWorking;
        break;
      case StatusBadgeType.onBreak:
        bg = AppColors.orangeLight;
        fg = AppColors.orangeBreak;
        break;
      case StatusBadgeType.officialWork:
        bg = AppColors.blueOfficialWorkLight;
        fg = AppColors.blueOfficialWork;
        break;
      case StatusBadgeType.pending:
        bg = AppColors.amberPendingLight;
        fg = AppColors.amberPending;
        break;
      case StatusBadgeType.approved:
        bg = AppColors.greenLight;
        fg = AppColors.greenWorking;
        break;
      case StatusBadgeType.rejected:
      case StatusBadgeType.absent:
        bg = AppColors.redLight;
        fg = AppColors.redAbsent;
        break;
      case StatusBadgeType.holiday:
        bg = AppColors.holidayBlueLight;
        fg = AppColors.holidayBlue;
        break;
      case StatusBadgeType.weeklyOff:
        bg = AppColors.weeklyOffGrayLight;
        fg = AppColors.weeklyOffGray;
        break;
      case StatusBadgeType.neutral:
        bg = AppColors.background;
        fg = AppColors.textSecondary;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withOpacity(0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

