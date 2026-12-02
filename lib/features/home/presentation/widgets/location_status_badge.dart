import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

class LocationStatusBadge extends StatelessWidget {
  final bool isInside;
  final double distanceMeters;
  final VoidCallback? onTap;

  const LocationStatusBadge({
    super.key,
    required this.isInside,
    required this.distanceMeters,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isInside ? AppColors.greenLight : AppColors.redLight;
    final fg = isInside ? AppColors.greenWorking : AppColors.redAbsent;
    final label = isInside ? 'Inside Office Area' : 'Outside Office Area';
    final icon = isInside
        ? Icons.location_on_rounded
        : Icons.location_off_rounded;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: fg.withOpacity(0.3), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '(${distanceMeters.round()}m)',
              style: TextStyle(
                color: fg.withOpacity(0.85),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
