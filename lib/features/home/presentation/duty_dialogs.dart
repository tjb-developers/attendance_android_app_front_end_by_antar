import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/employee.dart';
import '../../../shared/widgets/confirmation_dialog.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/domain/attendance_state.dart';

class DutyDialogs {
  static String _office(Employee employee) =>
      employee.assignedOffice?.officeName ?? AppConstants.fallbackOfficeName;

  static Future<bool?> breakChange(
    BuildContext context,
    Employee employee,
    AttendanceState state,
  ) {
    final ending = state.isOnBreak;
    return ConfirmationDialog.show(
      context: context,
      icon: ending ? Icons.play_arrow_rounded : Icons.coffee_outlined,
      confirmColor: ending ? portalTeal : portalAmber,
      title: ending ? 'Resume your shift?' : 'Take a break?',
      message: ending
          ? 'Your break timer stops now and your working timer resumes.'
          : 'Your working timer pauses now. Tap End Break whenever you are ready to resume your shift.',
      detail: ending
          ? 'Break duration so far: ${AppFormatters.formatHoursMinutes(state.elapsedBreakTime)}.'
          : '${state.remainingStandardBreakMinutes} minutes remain in your daily break allowance. Break time is recorded separately from working hours.',
      confirmLabel: ending ? 'Resume work' : 'Start break',
    );
  }

  static Future<String?> checkInReason(
    BuildContext context, {
    required String title,
    required String subtitle,
  }) async {
    final result = await showDialog<Object?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DutyReasonDialog(
        icon: Icons.schedule_rounded,
        accent: portalTeal,
        title: title,
        message: subtitle,
        fieldLabel: 'CHECK-IN REASON',
        fieldHint: 'Enter check-in reason (1-1000 chars)...',
        emptyError: 'Reason is required',
        confirmLabel: 'Check In',
        cancelLabel: 'Cancel',
      ),
    );
    return result is String ? result : null;
  }

  static Future<({bool confirmed, String? reason})?> fieldWork(
    BuildContext context,
    Employee employee, {
    required bool ending,
  }) async {
    if (ending) {
      final ok = await ConfirmationDialog.show(
        context: context,
        icon: Icons.work_outline_rounded,
        confirmColor: portalIndigo,
        title: 'Finish field work?',
        message:
            'This stops your field work timer. Your location determines whether office work resumes or a break begins.',
        detail:
            '${_office(employee)} will review this entry. Only approved field work counts toward your confirmed hours.',
        confirmLabel: 'Finish field work',
      );
      if (ok != true) return null;
      return (confirmed: true, reason: 'Completed field work');
    }

    final result = await showDialog<Object?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DutyReasonDialog(
        icon: Icons.work_outline_rounded,
        accent: portalIndigo,
        title: 'Start field work?',
        message:
            'Your field work timer starts now. An administrator at ${_office(employee)} will verify the time you record.',
        detail:
            'If the administrator rejects this entry, its duration is excluded from your confirmed working hours.',
        fieldLabel: 'FIELD WORK REASON',
        fieldHint: 'Enter field visit destination & purpose...',
        emptyError: 'Reason is required',
        confirmLabel: 'Start field work',
        cancelLabel: 'Cancel',
      ),
    );
    if (result is! String) return null;
    return (confirmed: true, reason: result);
  }

  static Future<({bool confirmed, String? overtimeReason})?> checkOut(
    BuildContext context,
    AttendanceState state, {
    Duration overtimeDuration = Duration.zero,
    bool forceReason = false,
  }) async {
    final isOvertime = overtimeDuration > Duration.zero || forceReason;
    final message = state.isOnBreak
        ? 'This ends your break and closes today’s attendance.'
        : state.isOnOfficialWork
        ? 'This ends field work and closes today’s attendance. Your field time is pending office approval.'
        : isOvertime
        ? 'You are checking out past scheduled hours. Please provide the reason for overtime.'
        : 'This ends your shift and saves today’s attendance.';
    final detail =
        'Checked in at ${AppFormatters.formatTime(state.currentSession?.checkInTime)}. Your final hours include office work and approved field work.';

    if (!isOvertime) {
      final ok = await ConfirmationDialog.show(
        context: context,
        icon: Icons.logout_rounded,
        confirmColor: portalRose,
        title: 'Check out for today?',
        message: message,
        detail: detail,
        confirmLabel: 'Check out',
        cancelLabel: 'Stay checked in',
      );
      if (ok != true) return null;
      return (confirmed: true, overtimeReason: null);
    }

    final result = await showDialog<Object?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DutyReasonDialog(
        icon: Icons.more_time_rounded,
        accent: portalAmber,
        confirmFill: portalRose,
        title: 'Overtime Check-Out',
        message: message,
        detail: detail,
        bannerText: overtimeDuration > Duration.zero
            ? 'Overtime Duration: ${AppFormatters.formatHoursMinutes(overtimeDuration)}'
            : null,
        fieldLabel: 'REASON FOR OVERTIME',
        fieldHint: 'What was the reason for the overtime?',
        emptyError: 'Please enter the reason for overtime',
        confirmLabel: 'Check out',
        cancelLabel: 'Stay checked in',
      ),
    );
    if (result is! String) return null;
    return (confirmed: true, overtimeReason: result);
  }
}

class _DutyReasonDialog extends StatefulWidget {
  const _DutyReasonDialog({
    required this.icon,
    required this.accent,
    this.confirmFill,
    required this.title,
    required this.message,
    this.detail,
    this.bannerText,
    required this.fieldLabel,
    required this.fieldHint,
    required this.emptyError,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final IconData icon;
  final Color accent;
  final Color? confirmFill;
  final String title;
  final String message;
  final String? detail;
  final String? bannerText;
  final String fieldLabel;
  final String fieldHint;
  final String emptyError;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_DutyReasonDialog> createState() => _DutyReasonDialogState();
}

class _DutyReasonDialogState extends State<_DutyReasonDialog> {
  final _ctrl = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final confirmColor = widget.confirmFill ?? widget.accent;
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: PortalIcon(
                  widget.icon,
                  color: widget.accent,
                  size: 44,
                  iconSize: 23,
                  radius: 14,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title,
                style: portalType(21, weight: FontWeight.w700, spacing: -.5),
              ),
              const SizedBox(height: 8),
              Text(
                widget.message,
                style: portalType(14, color: portalMuted, height: 1.5),
              ),
              if (widget.detail != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: confirmColor.withValues(alpha: .06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 17,
                        color: confirmColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.detail!,
                          style: portalType(12, color: portalInk, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (widget.bannerText != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xfffffbeb),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xfffcd34d)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: widget.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.bannerText!,
                          style: portalType(
                            13,
                            color: widget.accent,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                widget.fieldLabel,
                style: portalType(
                  11,
                  color: portalMuted,
                  weight: FontWeight.w700,
                  spacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _ctrl,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                style: portalType(13.5, color: portalInk),
                decoration: InputDecoration(
                  hintText: widget.fieldHint,
                  hintStyle: portalType(13, color: portalMuted),
                  errorText: _errorText,
                  filled: true,
                  fillColor: const Color(0xfff8fbff),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: portalLine),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: portalLine),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: portalTeal, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: PortalAction(
                      widget.cancelLabel,
                      onTap: () => Navigator.pop(context),
                      height: 44,
                      fill: const Color(0xfff1f5f9),
                      color: portalBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PortalAction(
                      widget.confirmLabel,
                      onTap: () {
                        final text = _ctrl.text.trim();
                        if (text.isEmpty) {
                          setState(() => _errorText = widget.emptyError);
                          return;
                        }
                        Navigator.pop(context, text);
                      },
                      height: 44,
                      color: Colors.white,
                      fill: confirmColor,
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
