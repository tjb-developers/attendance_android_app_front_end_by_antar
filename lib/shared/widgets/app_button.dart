import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';

enum AppButtonVariant {
  primary,
  teaBreak,
  officeWork,
  checkOut,
  secondary,
  outlined,
}

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final double? width;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.height = 58.0, // Large readable button between 56-64px
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isLoading;

    Color backgroundColor;
    Color foregroundColor;
    BorderSide borderSide = BorderSide.none;

    switch (variant) {
      case AppButtonVariant.primary:
        backgroundColor = AppColors.royalBlue;
        foregroundColor = AppColors.textWhite;
        break;
      case AppButtonVariant.teaBreak:
        backgroundColor = AppColors.orangeBreak;
        foregroundColor = AppColors.textWhite;
        break;
      case AppButtonVariant.officeWork:
        backgroundColor = AppColors.buttonOfficeWork;
        foregroundColor = AppColors.textWhite;
        break;
      case AppButtonVariant.checkOut:
        backgroundColor = Colors.white;
        foregroundColor = AppColors.redAbsent;
        borderSide = const BorderSide(color: AppColors.redAbsent, width: 2.0);
        break;
      case AppButtonVariant.secondary:
        backgroundColor = AppColors.softBlue;
        foregroundColor = AppColors.royalBlue;
        break;
      case AppButtonVariant.outlined:
        backgroundColor = Colors.transparent;
        foregroundColor = AppColors.royalBlue;
        borderSide = const BorderSide(color: AppColors.royalBlue, width: 1.5);
        break;
    }

    if (!isEnabled && variant != AppButtonVariant.checkOut) {
      backgroundColor = const Color(0xFFD6DEEB);
      foregroundColor = const Color(0xFF8C9BAE);
    } else if (!isEnabled && variant == AppButtonVariant.checkOut) {
      borderSide = const BorderSide(color: Color(0xFFD6DEEB), width: 1.5);
      foregroundColor = const Color(0xFF8C9BAE);
    }

    Widget content;
    if (isLoading) {
      content = SizedBox(
        height: 24,
        width: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
        ),
      );
    } else {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: foregroundColor),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              label,
              style: AppTypography.buttonText.copyWith(
                color: foregroundColor,
                fontSize: label.contains('\n') ? 14.5 : 16.0,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return SizedBox(
      height: height,
      width: width ?? double.infinity,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: borderSide,
        ),
        elevation: isEnabled && variant != AppButtonVariant.checkOut && variant != AppButtonVariant.outlined ? 2 : 0,
        shadowColor: backgroundColor.withOpacity(0.3),
        child: InkWell(
          onTap: isEnabled ? onPressed : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

