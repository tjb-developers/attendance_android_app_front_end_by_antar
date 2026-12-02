import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/portal_widgets.dart';
import '../../../attendance/domain/attendance_event.dart';

class CompactTimeline extends StatelessWidget {
  const CompactTimeline({
    super.key,
    required this.events,
    this.sessionColor,
    this.breakReason,
  });
  final List<AttendanceEvent> events;
  final Color? sessionColor;
  final String? breakReason;

  @override
  Widget build(BuildContext context) {
    final entries = events.reversed.take(4).toList();
    return PortalCard(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PortalHeading(
            "Today's Activity",
            uppercase: sessionColor != null,
            subtitle: sessionColor == portalAmber
                ? null
                : 'Chronological duty & movement log',
            trailing: InkWell(
              onTap: () => context.push('/activity-timeline'),
              child: PortalPill(
                '${events.length} Events',
                color: sessionColor ?? portalMuted,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Text(
              'No duty movements recorded today.',
              style: portalType(12, color: portalMuted),
            ),
          for (var i = 0; i < entries.length; i++)
            _TimelineEntry(
              event: entries[i],
              last: i == entries.length - 1,
              highlight: i == 0 ? sessionColor : null,
              boxed:
                  sessionColor == portalAmber ||
                  (sessionColor == portalIndigo && i == 0),
              breakReason: i == 0 ? breakReason : null,
            ),
        ],
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.event,
    required this.last,
    required this.highlight,
    required this.boxed,
    this.breakReason,
  });
  final AttendanceEvent event;
  final bool last, boxed;
  final Color? highlight;
  final String? breakReason;
  @override
  Widget build(BuildContext context) {
    final (icon, normalColor, title) = switch (event.eventType) {
      AttendanceEventType.checkIn => (
        Icons.login_rounded,
        portalGreen,
        'Shift Checked In',
      ),
      AttendanceEventType.teaBreakStarted ||
      AttendanceEventType.automaticBreakStarted => (
        Icons.coffee_outlined,
        portalAmber,
        breakReason == null ? 'Break Started' : '$breakReason Break Started',
      ),
      AttendanceEventType.breakEnded => (
        Icons.play_arrow_rounded,
        portalGreen,
        'Break Ended • Duty Resumed',
      ),
      AttendanceEventType.officeWorkStarted => (
        Icons.commute_rounded,
        portalIndigo,
        'Field work started',
      ),
      AttendanceEventType.officeWorkEnded => (
        Icons.assignment_turned_in_outlined,
        portalIndigo,
        'Field work completed',
      ),
      _ => (Icons.schedule_rounded, portalBlue, event.eventType.displayName),
    };
    final color = highlight ?? normalColor;
    final detail =
        event.metadata?['reason']?.toString() ??
        event.metadata?['destination']?.toString() ??
        (event.isManual
            ? 'Officer attendance record'
            : 'Automatic geofence record');
    return Stack(
      children: [
        if (!last)
          Positioned(
            left: 15,
            top: 23,
            bottom: 0,
            child: Container(width: 1, color: portalLine),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PortalIcon(
                icon,
                size: 30,
                iconSize: 16,
                color: color,
                radius: 20,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Container(
                  padding: EdgeInsets.all(boxed ? 9 : 2),
                  decoration: boxed
                      ? BoxDecoration(
                          color: color.withValues(alpha: .04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: color.withValues(alpha: .17),
                          ),
                        )
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: portalType(12, weight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppFormatters.formatTime(event.timestamp),
                            style: portalType(
                              10,
                              color: portalMuted,
                              figures: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(detail, style: portalType(11, color: portalMuted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
