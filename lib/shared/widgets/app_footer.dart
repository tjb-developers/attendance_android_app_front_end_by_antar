import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Reusable enterprise footer displayed at the bottom of screens
class AppFooter extends StatelessWidget {
  final Color? color;
  final EdgeInsetsGeometry padding;

  const AppFooter({
    super.key,
    this.color,
    this.padding = const EdgeInsets.symmetric(vertical: 20),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Center(
        child: Text(
          'Designed and Developed by IT Team, TJB',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: color ?? AppColors.textMuted,
            letterSpacing: 0.25,
          ),
        ),
      ),
    );
  }
}

