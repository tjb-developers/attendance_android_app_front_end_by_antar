import 'package:flutter/material.dart';

import 'portal_widgets.dart';

class ConfirmationDialog extends StatelessWidget {
  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel = 'Cancel',
    this.confirmColor,
    this.icon,
    this.detail,
    this.onCancel,
  });

  final String title, message, confirmLabel, cancelLabel;
  final String? detail;
  final Color? confirmColor;
  final IconData? icon;
  final VoidCallback onConfirm;
  final VoidCallback? onCancel;

  static Future<bool?> show({
    required BuildContext context,
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Cancel',
    Color? confirmColor,
    IconData? icon,
    String? detail,
  }) => showDialog<bool>(
    context: context,
    builder: (dialog) => ConfirmationDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      confirmColor: confirmColor,
      icon: icon,
      detail: detail,
      onConfirm: () => Navigator.pop(dialog, true),
      onCancel: () => Navigator.pop(dialog, false),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final accent = confirmColor ?? portalTeal;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: PortalIcon(
                    icon!,
                    color: accent,
                    size: 44,
                    iconSize: 23,
                    radius: 14,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                title,
                style: portalType(21, weight: FontWeight.w700, spacing: -.5),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: portalType(14, color: portalMuted, height: 1.5),
              ),
              if (detail != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 17, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          detail!,
                          style: portalType(12, color: portalInk, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: PortalAction(
                      cancelLabel,
                      onTap: onCancel,
                      height: 44,
                      fill: const Color(0xfff1f5f9),
                      color: portalBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PortalAction(
                      confirmLabel,
                      onTap: onConfirm,
                      height: 44,
                      color: Colors.white,
                      fill: accent,
                      bold: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
