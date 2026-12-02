import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/portal_widgets.dart';
import '../../../attendance/domain/attendance_state.dart';

class AttendanceStatusCard extends StatelessWidget {
  const AttendanceStatusCard({
    super.key,
    required this.state,
    required this.onCheckInPressed,
    required this.onGpsExplainPressed,
    required this.shiftLabel,
    required this.station,
    this.scheduledOut,
    this.onCheckOutPressed,
    this.onActiveSessionPressed,
    this.actions,
  });
  final AttendanceState state;
  final String shiftLabel, station;
  final String? scheduledOut;
  final VoidCallback onCheckInPressed, onGpsExplainPressed;
  final VoidCallback? onCheckOutPressed, onActiveSessionPressed;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final session = state.currentSession;
    if (state.isCheckedOut) {
      return PortalCard(
        radius: 24,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PortalPill('Shift completed', icon: Icons.verified_outlined),
            const SizedBox(height: 12),
            _PunchTimes(
              checkIn: AppFormatters.formatTime(session?.checkInTime),
              outLabel: 'Out Time',
              checkOut: AppFormatters.formatTime(session?.checkOutTime),
            ),
          ],
        ),
      );
    }
    if (!state.isCheckedIn) {
      return PortalCard(
        radius: 24,
        raised: true,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 2),
        child: Column(
          children: [
            PortalPill(
              shiftLabel,
              icon: Icons.schedule,
              size: 11,
              color: portalBlue,
              background: const Color(0xffecf5ff),
            ),
            const SizedBox(height: 6),
            const _DutyClock(),
            PortalPunch(
              icon: Icons.fingerprint_rounded,
              label: 'CHECK IN',
              color: portalTeal,
              beforeCheckIn: true,
              loading: state.isLoading,
              onPressed: state.isInsideOffice ? onCheckInPressed : null,
            ),
            if (!state.isInsideOffice)
              TextButton(
                onPressed: onGpsExplainPressed,
                child: const Text('Check location to punch in'),
              ),
          ],
        ),
      );
    }
    final onBreak = state.isOnBreak;
    final outDuty = state.isOnOfficialWork;
    final start = session?.checkInTime;
    final elapsed = start == null
        ? Duration.zero
        : DateTime.now().difference(start);
    return SessionPanel(
      color: onBreak
          ? portalAmber
          : outDuty
          ? portalIndigo
          : portalTeal,
      tag: shiftLabel,
      tagIcon: Icons.schedule,
      status: onBreak
          ? 'Break Active'
          : outDuty
          ? 'Field work active'
          : 'On Duty Active',
      title: onBreak
          ? 'Break Duration Elapsed'
          : outDuty
          ? 'Field work duration'
          : 'Time Elapsed Since Check-In',
      duration: onBreak
          ? state.elapsedBreakTime
          : outDuty
          ? state.elapsedOfficialWorkTime
          : elapsed,
      timerIcon: Icons.timelapse,
      detail: 'Punch In Recorded: Today at ${AppFormatters.formatTime(start)}',
      icon: onBreak
          ? Icons.coffee_outlined
          : outDuty
          ? Icons.commute_rounded
          : Icons.logout_rounded,
      label: onBreak
          ? 'END BREAK'
          : outDuty
          ? 'END FIELD WORK'
          : 'CHECK OUT',
      onPunch: (onBreak || outDuty)
          ? (state.isLoading ? null : onActiveSessionPressed)
          : (state.isLoading ? null : onCheckOutPressed),
      caption: state.isInsideOffice
          ? 'Office geofence verified • $station'
          : 'Outside office geofence • $station',
      hint: onBreak
          ? 'End your break before checking out.'
          : outDuty
          ? 'Finish field work before checking out.'
          : null,
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PunchTimes(
            checkIn: AppFormatters.formatTime(start),
            outLabel: 'Scheduled Out',
            checkOut: scheduledOut ?? '—',
          ),
          if (actions != null) ...[const SizedBox(height: 12), actions!],
          if ((onBreak || outDuty) && onCheckOutPressed != null) ...[
            const SizedBox(height: 10),
            PortalAction(
              'Check Out',
              icon: Icons.logout_rounded,
              color: portalRose,
              fill: const Color(0xfffff1f2),
              border: const Color(0xfffecdd3),
              radius: 16,
              height: 40,
              onTap: state.isLoading ? null : onCheckOutPressed,
            ),
          ],
        ],
      ),
    );
  }
}

class _DutyClock extends StatefulWidget {
  const _DutyClock();
  @override
  State<_DutyClock> createState() => _DutyClockState();
}

class _DutyClockState extends State<_DutyClock> {
  late DateTime _now;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    _now = DateTime.now();
    _timer = Timer(
      Duration(milliseconds: 60000 - (_now.second * 1000 + _now.millisecond)),
      () {
        if (mounted) setState(_tick);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        AppFormatters.formatTime(_now),
        style: portalType(
          30,
          color: portalBlue,
          weight: FontWeight.w700,
          spacing: -.8,
        ),
      ),
      Text(
        AppFormatters.dayDateFormat.format(_now),
        style: portalType(11, color: portalMuted),
      ),
    ],
  );
}

class _PunchTimes extends StatelessWidget {
  const _PunchTimes({
    required this.checkIn,
    required this.checkOut,
    required this.outLabel,
  });
  final String checkIn, checkOut, outLabel;
  @override
  Widget build(BuildContext context) {
    Widget time(String label, String value, IconData icon, Color color) =>
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .035),
              border: Border.all(color: color.withValues(alpha: .13)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                PortalIcon(icon, size: 32, iconSize: 16, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: portalType(11, color: portalMuted)),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: portalType(
                          14,
                          weight: FontWeight.w700,
                          figures: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        time('In Time', checkIn, Icons.login_rounded, portalGreen),
        const SizedBox(width: 12),
        time(outLabel, checkOut, Icons.logout_rounded, const Color(0xff64748b)),
      ],
    );
  }
}

class SessionPanel extends StatelessWidget {
  const SessionPanel({
    super.key,
    required this.color,
    required this.tag,
    required this.tagIcon,
    required this.status,
    required this.title,
    required this.duration,
    required this.timerIcon,
    required this.detail,
    required this.icon,
    required this.label,
    required this.caption,
    required this.actions,
    this.onPunch,
    this.hint,
  });
  final Color color;
  final String tag, status, title, detail, label, caption;
  final IconData tagIcon, timerIcon, icon;
  final Duration duration;
  final Widget actions;
  final VoidCallback? onPunch;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final isWorking = color == portalTeal;
    final tinted = isWorking
        ? const Color(0xffecfdf5)
        : color == portalAmber
        ? const Color(0xfffff8db)
        : const Color(0xffedf0ff);
    return PortalCard(
      radius: 28,
      border: isWorking ? portalLine : color.withValues(alpha: .16),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          tinted,
          Colors.white,
          Colors.white,
          tinted.withValues(alpha: .85),
        ],
        stops: const [0, .21, .78, 1],
      ),
      padding: EdgeInsets.all(color == portalAmber ? 20 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 6,
            children: [
              PortalPill(
                tag,
                color: isWorking ? portalMuted : color,
                icon: tagIcon,
                size: 11.5,
                background: isWorking ? const Color(0xfff1f5f9) : tinted,
              ),
              PortalPill(
                status,
                color: isWorking ? portalGreen : color,
                dot: true,
                outlined: true,
                size: 11.5,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: portalType(
              12,
              color: isWorking
                  ? const Color(0xff94a3b8)
                  : Color.lerp(color, Colors.white, .36)!,
              weight: FontWeight.w700,
              spacing: .65,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: tinted,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isWorking
                      ? const Color(0xffa7f3d0)
                      : color.withValues(alpha: .35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(timerIcon, size: 20, color: color),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      AppFormatters.formatDigitalClock(
                        duration.isNegative ? Duration.zero : duration,
                      ),
                      style: TextStyle(
                        fontFamily: 'Roboto Mono',
                        fontSize: 30,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        fontVariations: const [FontVariation('wght', 700)],
                        color: Color.lerp(color, Colors.black, .48),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: portalType(11, color: const Color(0xff8495ae)),
          ),
          Center(
            child: PortalPunch(
              icon: icon,
              color: color,
              label: label,
              onPressed: onPunch,
            ),
          ),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: portalType(12, color: isWorking ? portalMuted : color),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: portalLine),
          const SizedBox(height: 12),
          actions,
          if (hint != null) ...[
            const SizedBox(height: 8),
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: portalType(11, color: const Color(0xff8495ae)),
            ),
          ],
        ],
      ),
    );
  }
}
