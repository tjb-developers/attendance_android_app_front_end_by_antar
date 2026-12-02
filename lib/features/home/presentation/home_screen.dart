import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import 'duty_dialogs.dart';
import '../../auth/providers/auth_provider.dart';
import '../../location/providers/location_provider.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../attendance/domain/attendance_state.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../notifications/services/notification_service.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../reports/providers/reports_provider.dart';
import 'duty_header.dart';
import 'widgets/attendance_status_card.dart';
import 'widgets/primary_action_buttons.dart';
import 'widgets/attendance_summary_cards.dart';
import 'widgets/monthly_overview_card.dart';
import 'widgets/compact_timeline.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  NotificationNotifier? _notificationNotifier;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationNotifier?.stopPolling();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final emp = ref.read(authProvider).employee;
      if (emp != null && emp.id.isNotEmpty) {
        ref.read(attendanceProvider.notifier).syncTodayFromBackend(emp.id);
        ref.read(notificationProvider.notifier).loadNotifications(silent: true);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _refreshLocation();
      final emp = ref.read(authProvider).employee;
      if (emp != null && emp.id.isNotEmpty) {
        _notificationNotifier = ref.read(notificationProvider.notifier);
        _notificationNotifier?.startPolling();
        await ref.read(attendanceProvider.notifier).syncTodayFromBackend(emp.id);
        if (emp.officeId.isNotEmpty) {
          final schedule = await ref
              .read(attendanceRepositoryProvider)
              .fetchBreakSchedule(officeId: emp.officeId);
          if (mounted && schedule != null) {
            ref.read(officeBreakScheduleProvider.notifier).state = schedule;
          }
        }
      }
      if (mounted) {
        ref.read(reportsProvider.notifier).refresh();
        final pendingRoute = NotificationService().consumePendingRoute();
        if (pendingRoute != null && pendingRoute != '/home') {
          const shellRoutes = {
            '/home',
            '/calendar',
            '/reports',
            '/leave-requests',
            '/profile',
          };
          if (shellRoutes.contains(pendingRoute)) {
            context.go(pendingRoute);
          } else {
            context.push(pendingRoute);
          }
        }
      }
    });
  }

  Future<void> _handleRefresh() async {
    _refreshLocation();
    final emp = ref.read(authProvider).employee;
    if (emp != null && emp.id.isNotEmpty) {
      await ref.read(attendanceProvider.notifier).syncTodayFromBackend(emp.id);
      if (emp.officeId.isNotEmpty) {
        final schedule = await ref
            .read(attendanceRepositoryProvider)
            .fetchBreakSchedule(officeId: emp.officeId);
        if (mounted && schedule != null) {
          ref.read(officeBreakScheduleProvider.notifier).state = schedule;
        }
      }
    }
    if (mounted) {
      ref.read(reportsProvider.notifier).refresh();
    }
  }

  void _refreshLocation() {
    final authState = ref.read(authProvider);
    final office = authState.employee?.assignedOffice;
    if (office != null) {
      ref
          .read(locationProvider.notifier)
          .updateCurrentLocation(
            officeLat: office.latitude,
            officeLng: office.longitude,
            radiusMeters: office.radiusMeters,
          );
    }
  }

  DateTime? _todayTime(String? hhmmss) {
    if (hhmmss == null || hhmmss.isEmpty) return null;
    final parts = hhmmss.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, h, m);
  }

  Duration _computeOvertimeDuration(AttendanceState attendance) {
    final now = DateTime.now();
    final repo = ref.read(attendanceRepositoryProvider);
    final calDay = repo.getCalendarDay(now);
    final checkIn = attendance.currentSession?.checkInTime;
    if (calDay != null &&
        (calDay.status == 'weekly_off' ||
            calDay.status == 'weekly_off_worked' ||
            calDay.status == 'official_holiday' ||
            calDay.status == 'holiday_worked')) {
      if (checkIn != null && now.isAfter(checkIn)) {
        return now.difference(checkIn);
      }
    }
    final scheduleEndAt = repo.scheduleEndAt;
    if (scheduleEndAt != null) {
      return now.isAfter(scheduleEndAt)
          ? now.difference(scheduleEndAt)
          : Duration.zero;
    }
    final schedule = ref.read(officeBreakScheduleProvider);
    final scheduledEnd = _todayTime(schedule?.workingEndTime);
    if (scheduledEnd != null) {
      return now.isAfter(scheduledEnd)
          ? now.difference(scheduledEnd)
          : Duration.zero;
    }
    if (checkIn != null) {
      final worked = now.difference(checkIn);
      const standardShift = Duration(hours: 8, minutes: 30);
      if (worked > standardShift) return worked - standardShift;
    }
    return Duration.zero;
  }

  Future<void> _handleCheckIn() async {
    final authState = ref.read(authProvider);
    final employee = authState.employee;
    if (employee == null) return;

    final office = employee.assignedOffice;
    final officeLat = office?.latitude ?? AppConstants.fallbackOfficeLat;
    final officeLng = office?.longitude ?? AppConstants.fallbackOfficeLng;
    final officeId = office?.id ?? employee.officeId;

    final success = await ref
        .read(attendanceProvider.notifier)
        .checkIn(
          employeeId: employee.id,
          officeId: officeId,
          officeLat: officeLat,
          officeLng: officeLng,
          radiusMeters: office?.radiusMeters ?? 100.0,
        );

    if (success && mounted) {
      ref.read(reportsProvider.notifier).refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checked In Successfully! Working timer active.'),
          backgroundColor: AppColors.greenWorking,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (!success && mounted) {
      final err = (ref.read(attendanceProvider).errorMessage ?? '')
          .toLowerCase();
      if (err.contains('already') || err.contains('exists')) {
        await ref
            .read(attendanceProvider.notifier)
            .syncTodayFromBackend(employee.id);
      }
    }
  }

  Future<void> _handleCheckOut() async {
    final attendance = ref.read(attendanceProvider);
    final overtime = _computeOvertimeDuration(attendance);
    final result = await DutyDialogs.checkOut(
      context,
      attendance,
      overtimeDuration: overtime,
    );

    if (result?.confirmed == true &&
        mounted &&
        ref.read(attendanceProvider).isCheckedIn) {
      final authState = ref.read(authProvider);
      final employee = authState.employee;
      if (employee == null) return;

      final office = employee.assignedOffice;
      final officeLat = office?.latitude ?? AppConstants.fallbackOfficeLat;
      final officeLng = office?.longitude ?? AppConstants.fallbackOfficeLng;
      final radius =
          office?.radiusMeters ?? AppConstants.defaultOfficeRadiusMeters;
      final current = ref.read(attendanceProvider);

      // End any open break or office visit before calling POST /attendance/check-out (prevents 409)
      if (current.isOnBreak) {
        final ended = await ref
            .read(attendanceProvider.notifier)
            .endTeaBreak(
              employeeId: employee.id,
              officeLat: officeLat,
              officeLng: officeLng,
              radiusMeters: radius,
            );
        if (!ended || !mounted) return;
      } else if (current.isOnOfficialWork) {
        final ended = await ref
            .read(attendanceProvider.notifier)
            .endOfficeWork(
              employeeId: employee.id,
              officeLat: officeLat,
              officeLng: officeLng,
              radiusMeters: radius,
            );
        if (!ended || !mounted) return;
      }

      var success = await ref
          .read(attendanceProvider.notifier)
          .checkOut(
            employeeId: employee.id,
            officeLat: officeLat,
            officeLng: officeLng,
            overtimeReason: result?.overtimeReason,
          );

      // If backend requires an overtime/off-hours reason (e.g. clock difference), prompt immediately and retry
      if (!success && mounted) {
        final err = (ref.read(attendanceProvider).errorMessage ?? '')
            .toLowerCase();
        if (err.contains('reason')) {
          ref.read(attendanceProvider.notifier).clearMessages();
          final retryResult = await DutyDialogs.checkOut(
            context,
            ref.read(attendanceProvider),
            overtimeDuration: overtime,
            forceReason: true,
          );
          if (retryResult?.confirmed == true && mounted) {
            success = await ref
                .read(attendanceProvider.notifier)
                .checkOut(
                  employeeId: employee.id,
                  officeLat: officeLat,
                  officeLng: officeLng,
                  overtimeReason: retryResult?.overtimeReason,
                );
          }
        }
      }

      if (success && mounted) {
        ref.read(reportsProvider.notifier).refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Checked Out Successfully! Daily summary recorded.'),
            backgroundColor: AppColors.primaryNavy,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleTeaBreak() async {
    final authState = ref.read(authProvider);
    final employee = authState.employee;
    if (employee == null) return;

    final attendance = ref.read(attendanceProvider);

    if (await DutyDialogs.breakChange(context, employee, attendance) != true ||
        !mounted)
      return;
    final now = ref.read(attendanceProvider);
    final notifier = ref.read(attendanceProvider.notifier);
    if (attendance.isOnBreak && now.isOnBreak) {
      final office = employee.assignedOffice;
      await notifier.endTeaBreak(
        employeeId: employee.id,
        officeLat: office?.latitude ?? AppConstants.fallbackOfficeLat,
        officeLng: office?.longitude ?? AppConstants.fallbackOfficeLng,
        radiusMeters:
            office?.radiusMeters ?? AppConstants.defaultOfficeRadiusMeters,
      );
    } else if (attendance.isWorking && now.isWorking) {
      await notifier.startTeaBreak(employeeId: employee.id);
      if (mounted && ref.read(attendanceProvider).isOnBreak)
        context.push('/tea-break');
    }
  }

  Future<void> _handleOfficeWork() async {
    final employee = ref.read(authProvider).employee;
    if (employee == null) return;
    final ending = ref.read(attendanceProvider).isOnOfficialWork;
    final dialogResult = await DutyDialogs.fieldWork(
      context,
      employee,
      ending: ending,
    );
    if (dialogResult?.confirmed != true || !mounted) return;
    final reason = dialogResult?.reason ?? 'Field Work';
    final now = ref.read(attendanceProvider);
    final notifier = ref.read(attendanceProvider.notifier);
    final office = employee.assignedOffice;
    if (ending && now.isOnOfficialWork) {
      await notifier.endOfficeWork(
        employeeId: employee.id,
        officeLat: office?.latitude ?? AppConstants.fallbackOfficeLat,
        officeLng: office?.longitude ?? AppConstants.fallbackOfficeLng,
        radiusMeters:
            office?.radiusMeters ?? AppConstants.defaultOfficeRadiusMeters,
      );
    } else if (!ending && now.isWorking) {
      final ok = await notifier.startOfficeWork(
        employeeId: employee.id,
        officeId: employee.officeId,
        reason: reason,
      );
      if (ok && mounted) context.push('/active-office-work');
    }
    if (mounted) ref.read(reportsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final locationState = ref.watch(locationProvider);
    final attendanceState = ref.watch(attendanceProvider);

    final employee = authState.employee;
    if (employee == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Auto-detect location changes to automatically trigger break when outside, or end break / official duty upon returning
    ref.listen<LocationState>(locationProvider, (prev, next) {
      final attendance = ref.read(attendanceProvider);
      if (attendance.isLoading ||
          !attendance.isCheckedIn ||
          attendance.isCheckedOut)
        return;

      final office = employee.assignedOffice;
      final officeLat = office?.latitude ?? AppConstants.fallbackOfficeLat;
      final officeLng = office?.longitude ?? AppConstants.fallbackOfficeLng;
      final radius =
          office?.radiusMeters ?? AppConstants.defaultOfficeRadiusMeters;

      if (!next.isInsideOffice) {
        // Outside office premises
        // If employee is actively working (not on official duty and not already on break), auto-start tea break
        if (attendance.isWorking &&
            !attendance.isOnOfficialWork &&
            !attendance.isOnBreak) {
          ref
              .read(attendanceProvider.notifier)
              .startTeaBreak(employeeId: employee.id, isAutomatic: true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Outside office premises detected (~${next.distanceMeters.round()} m). Automatic break started.',
              ),
              backgroundColor: AppColors.orangeBreak,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        // Inside office premises
        if (attendance.isOnBreak) {
          ref
              .read(attendanceProvider.notifier)
              .endTeaBreak(
                employeeId: employee.id,
                officeLat: officeLat,
                officeLng: officeLng,
                radiusMeters: radius,
                isAutomatic: true,
              );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Auto-detected back in office! Break ended and working timer resumed.',
              ),
              backgroundColor: AppColors.greenWorking,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else if (attendance.isOnOfficialWork) {
          ref
              .read(attendanceProvider.notifier)
              .endOfficeWork(
                employeeId: employee.id,
                officeLat: officeLat,
                officeLng: officeLng,
                radiusMeters: radius,
              );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Back at the office. Field work ended and the working timer resumed.',
              ),
              backgroundColor: AppColors.royalBlue,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    });

    // Listen for error messages
    ref.listen<AttendanceState>(attendanceProvider, (prev, next) {
      if (next.errorMessage != null &&
          prev?.errorMessage != next.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: AppColors.redAbsent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(attendanceProvider.notifier).clearMessages();
      }
    });

    ref.listen<String?>(authProvider.select((s) => s.employee?.id), (
      prev,
      next,
    ) {
      if (next != null && next.isNotEmpty && next != prev) {
        ref.read(attendanceProvider.notifier).syncTodayFromBackend(next);
      }
    });

    final inSession = attendanceState.isCheckedIn;
    final schedule = ref.watch(officeBreakScheduleProvider);
    return Scaffold(
      extendBody: true,
      backgroundColor: portalSurface,
      bottomNavigationBar: PortalNav(
        selected: '/home',
        onPunch: () {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        },
      ),
      body: PortalList(
        onRefresh: _handleRefresh,
        header: DutyHeader(
          kind: inSession ? DutyHeaderKind.working : DutyHeaderKind.checkIn,
          overlap: 0,
        ),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        gap: inSession ? 16 : 20,
        children: [
          AttendanceStatusCard(
            state: attendanceState.copyWith(
              isInsideOffice: locationState.isInsideOffice,
              currentDistanceMeters: locationState.distanceMeters,
              currentAccuracy: locationState.accuracy,
            ),
            shiftLabel: schedule?.shiftWindowLabel ?? 'Assigned duty shift',
            station:
                employee.assignedOffice?.officeName ??
                AppConstants.fallbackOfficeName,
            scheduledOut: schedule?.workingEndTime != null
                ? schedule!.workingEndTime!.split(':').take(2).join(':')
                : null,
            onActiveSessionPressed: attendanceState.isOnBreak
                ? _handleTeaBreak
                : attendanceState.isOnOfficialWork
                ? _handleOfficeWork
                : null,
            onCheckInPressed: _handleCheckIn,
            onCheckOutPressed: _handleCheckOut,
            onGpsExplainPressed: () => context.push('/gps-verification'),
            actions: inSession
                ? PrimaryActionButtons(
                    state: attendanceState,
                    onTeaBreakPressed: _handleTeaBreak,
                    onOfficeWorkPressed: _handleOfficeWork,
                  )
                : null,
          ),
          if (!inSession) const MonthlyOverviewCard(),
          AttendanceSummaryCards(state: attendanceState),
          if (inSession || attendanceState.events.isNotEmpty)
            CompactTimeline(events: attendanceState.events),
          const MonthAttendanceStrip(),
        ],
      ),
    );
  }
}
