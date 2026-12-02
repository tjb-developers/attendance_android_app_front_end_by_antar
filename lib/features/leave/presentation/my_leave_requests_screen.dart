import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../shared/widgets/confirmation_dialog.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/presentation/duty_header.dart';
import '../../home/presentation/widgets/attendance_summary_cards.dart';
import '../domain/leave_request.dart';
import '../providers/leave_provider.dart';
import 'leave_dashboard_data.dart';

class MyLeaveRequestsScreen extends ConsumerStatefulWidget {
  const MyLeaveRequestsScreen({super.key});
  @override
  ConsumerState<MyLeaveRequestsScreen> createState() => _LeavePageState();
}

class _LeavePageState extends ConsumerState<MyLeaveRequestsScreen> {
  final _recentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadLeaveData());
  }

  Future<void> _loadLeaveData() async {
    final empId = ref.read(authProvider).employee?.id;
    if (empId == null || empId.isEmpty) return;
    await ref.read(leaveProvider.notifier).refreshFromBackend(empId);
    final entitlements = await ref
        .read(attendanceRepositoryProvider)
        .fetchLeaveEntitlements(empId);
    if (mounted && entitlements.isNotEmpty) {
      ref.read(leaveEntitlementsStateProvider.notifier).state = entitlements;
    }
  }

  Future<void> _selectFilter(LeaveFilterType filter) async {
    ref.read(leaveProvider.notifier).setFilter(filter);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final anchor = _recentKey.currentContext;
    if (anchor != null && anchor.mounted) {
      await Scrollable.ensureVisible(
        anchor,
        duration: const Duration(milliseconds: 240),
      );
    }
  }

  void _filters(LeaveFilterType selected) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Filter applications',
            style: portalType(17, weight: FontWeight.w700),
          ),
          for (final filter in LeaveFilterType.values)
            ListTile(
              title: Text(toBeginningOfSentenceCase(filter.name)),
              trailing: selected == filter
                  ? const Icon(Icons.check, color: portalTeal)
                  : null,
              onTap: () {
                Navigator.pop(sheet);
                _selectFilter(filter);
              },
            ),
        ],
      ),
    );
  }

  void _details(LeaveRequest r, {bool flow = false}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(sheet).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              flow
                  ? 'Processing Flow'
                  : '${r.leaveTypeDisplayName} (${r.leaveTypeCode})',
              style: portalType(18, weight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              'Ref: #${r.id}',
              style: portalType(11, color: portalMuted),
            ),
            const SizedBox(height: 16),
            DetailLine(Icons.calendar_month_outlined, 'Period', _range(r)),
            const Divider(height: 20),
            DetailLine(
              Icons.timelapse_outlined,
              'Duration',
              '${r.totalDays} ${r.totalDays == 1 ? "Day" : "Days"}',
            ),
            const Divider(height: 20),
            DetailLine(
              Icons.schedule,
              'Applied On',
              DateFormat.yMMMd().format(r.createdAt),
            ),
            const Divider(height: 20),
            DetailLine(
              Icons.assignment_outlined,
              'Status',
              r.status.displayName,
            ),
            if (r.officeName?.isNotEmpty == true) ...[
              const Divider(height: 20),
              DetailLine(
                Icons.business_outlined,
                'Office',
                r.officeName!,
              ),
            ],
            if (r.reviewedAt != null) ...[
              const Divider(height: 20),
              DetailLine(
                Icons.verified_user_outlined,
                'Reviewed On',
                DateFormat('dd MMM yyyy, h:mm a').format(r.reviewedAt!),
              ),
            ],
            const Divider(height: 20),
            Text(
              'REASON',
              style: portalType(
                10.5,
                color: portalMuted,
                weight: FontWeight.w700,
                spacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(r.reason, style: portalType(14)),
            if (r.adminRemarks?.isNotEmpty == true) ...[
              const Divider(height: 20),
              Text(
                'REVIEW REMARKS',
                style: portalType(
                  10.5,
                  color: portalMuted,
                  weight: FontWeight.w700,
                  spacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                r.adminRemarks!,
                style: portalType(13, color: portalInk),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _range(LeaveRequest r) {
    final fmt = DateFormat('dd MMM yyyy');
    return DateUtils.isSameDay(r.startDate, r.endDate)
        ? fmt.format(r.startDate)
        : '${DateFormat(r.startDate.year == r.endDate.year ? "dd MMM" : "dd MMM yyyy").format(r.startDate)} – ${fmt.format(r.endDate)}';
  }

  Future<void> _withdraw(LeaveRequest r) async {
    final confirmed = await ConfirmationDialog.show(
      context: context,
      title: 'Withdraw application',
      message: 'Withdraw this pending leave application?',
      confirmLabel: 'Withdraw',
      confirmColor: portalRose,
      icon: Icons.event_busy_outlined,
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(leaveProvider.notifier)
        .deleteLeaveRequest(requestId: r.id, employeeId: r.employeeId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Application withdrawn.'
                : ref.read(leaveProvider).errorMessage ??
                      'Could not withdraw this application.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leaveProvider);
    final inSession = ref.watch(
      attendanceProvider.select((s) => s.isCheckedIn),
    );
    final id = ref.watch(authProvider.select((s) => s.employee?.id));
    final balances = ref.watch(leaveBalancesProvider);
    final all = state.requests.where((r) => r.employeeId == id).toList();
    final rows = all
        .where(
          (r) => switch (state.activeFilter) {
            LeaveFilterType.all => true,
            LeaveFilterType.pending => r.isPending,
            LeaveFilterType.approved => r.isApproved,
            LeaveFilterType.rejected => r.isRejected,
            LeaveFilterType.cancelled => r.isCancelled,
          },
        )
        .toList();
    return Scaffold(
      backgroundColor: portalSurface,
      body: PortalList(
        onRefresh: _loadLeaveData,
        header: DutyHeader(
          kind: inSession ? DutyHeaderKind.working : DutyHeaderKind.checkIn,
          overlap: 0,
        ),
        children: [
          const PortalHeading('Leave Management'),
          PortalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortalHeading(
                  'Leave Balance (CY ${DateTime.now().year})',
                  uppercase: true,
                  icon: Icons.account_balance_wallet_outlined,
                  trailing: InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Quota Rules'),
                        content: const Text(
                          'Your office has not supplied annual leave entitlements. Contact your leave administrator for your quota.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                    child: Text(
                      'Quota Rules →',
                      style: portalType(
                        11,
                        color: portalTeal,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < balances.length; i++) ...[
                        if (i > 0) const SizedBox(width: 9),
                        Expanded(
                          child: _QuotaTile(balance: balances[i], index: i),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          PortalCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const PortalIcon(Icons.edit_calendar_outlined, size: 32),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Apply & Intimations',
                        style: portalType(14, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                PortalAction(
                  'New Leave Application',
                  onTap: () => context.push('/apply-leave'),
                  height: 44,
                  icon: Icons.add_circle_outline,
                  color: Colors.white,
                  gradient: portalGradient,
                  fontSize: 14,
                  bold: true,
                ),
                const SizedBox(height: 12),
                PortalAction(
                  'Track Approvals',
                  onTap: () => _selectFilter(LeaveFilterType.pending),
                  height: 36,
                  radius: 8,
                  icon: Icons.track_changes_rounded,
                  fill: const Color(0xffecf5ff),
                  border: const Color(0xffdbeafe),
                ),
              ],
            ),
          ),
          Row(
            key: _recentKey,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'RECENT APPLICATIONS',
                      style: portalType(
                        13,
                        weight: FontWeight.w700,
                        spacing: .6,
                      ),
                    ),
                    PortalPill(
                      '${rows.length} ${state.activeFilter == LeaveFilterType.all ? "Active" : state.activeFilter.name}',
                      color: portalBlue,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _filters(state.activeFilter),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Filter',
                      style: portalType(
                        12,
                        color: portalTeal,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.tune, size: 15, color: portalTeal),
                  ],
                ),
              ),
            ],
          ),
          if (rows.isEmpty)
            PortalCard(
              child: Text(
                'No applications match this filter.',
                style: portalType(13, color: portalMuted),
              ),
            ),
          for (final r in rows) _requestCard(r),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () {
                final archived = all
                    .where(
                      (r) =>
                          r.startDate.year < DateTime.now().year ||
                          ![
                            'Casual Leave',
                            'Earned Leave',
                            'Restricted Holiday',
                          ].contains(r.leaveType),
                    )
                    .toList();
                showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (sheet) => ListView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                    children: [
                      Text(
                        'Archived & Special Leaves',
                        style: portalType(17, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      if (archived.isEmpty)
                        const Text(
                          'No archived or special leave applications.',
                        ),
                      for (final r in archived)
                        ListTile(
                          title: Text(r.leaveType),
                          subtitle: Text(_range(r)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.pop(sheet);
                            _details(r);
                          },
                        ),
                    ],
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    const PortalIcon(Icons.folder_special_outlined, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Archived & Special Leaves',
                            style: portalType(14, weight: FontWeight.w700),
                          ),
                          Text(
                            'Maternity/Paternity, Child Care, Commuted & Past Years',
                            style: portalType(11, color: portalMuted),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: portalMuted,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _requestCard(LeaveRequest r) {
    final code = r.leaveTypeCode;
    final status = r.isPending
        ? 'Under Review'
        : r.isApproved
        ? 'Accepted'
        : r.isCancelled
        ? 'Cancelled'
        : 'Rejected';
    final color = r.isPending
        ? portalAmber
        : r.isApproved
        ? portalGreen
        : portalRose;
    const availed = false;
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${r.leaveTypeDisplayName} ($code)',
                          style: portalType(14, weight: FontWeight.w700),
                        ),
                        PortalPill(
                          status,
                          color: color,
                          outlined: !availed,
                          icon: availed
                              ? null
                              : r.isPending
                              ? Icons.hourglass_top
                              : Icons.check_circle_outline,
                          size: 10,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ref: #${r.id}',
                      style: portalType(10.5, color: portalMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${r.totalDays} ${r.totalDays == 1 ? "Day" : "Days"}',
                    style: portalType(14, weight: FontWeight.w700),
                  ),
                  Text(
                    'Leave period',
                    style: portalType(10, color: portalMuted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xfff2f8ff),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xffe1effc)),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: availed ? () => _details(r) : null,
                  child: DetailLine(
                    Icons.calendar_today_outlined,
                    availed ? 'Date Availed' : 'Period',
                    _range(r),
                  ),
                ),
                if (!availed) ...[
                  const SizedBox(height: 8),
                  DetailLine(
                    r.isPending
                        ? Icons.pending_actions
                        : Icons.verified_user_outlined,
                    r.isPending ? 'Current Desk' : 'Authority',
                    r.reviewedBy ??
                        (r.isPending
                            ? 'Pending approval'
                            : 'Office administration'),
                  ),
                ],
              ],
            ),
          ),
          if (!availed) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: () => _details(r, flow: r.isPending),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              r.isPending
                                  ? Icons.alt_route
                                  : Icons.description_outlined,
                              size: 16,
                              color: portalTeal,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                r.isPending
                                    ? 'Processing Flow'
                                    : 'Application details',
                                style: portalType(
                                  11.5,
                                  color: portalTeal,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (r.isPending)
                  PortalAction(
                    'Withdraw',
                    onTap: () => _withdraw(r),
                    color: portalRose,
                    fill: const Color(0xfffff1f2),
                    border: const Color(0xfffecdd3),
                    height: 28,
                    radius: 8,
                    fontSize: 11,
                  )
                else
                  InkWell(
                    onTap: () => _details(r),
                    child: Text(
                      'Details ›',
                      style: portalType(11, color: portalMuted),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuotaTile extends StatelessWidget {
  const _QuotaTile({required this.balance, required this.index});
  final LeaveBalance balance;
  final int index;
  @override
  Widget build(BuildContext context) {
    final color = [portalGreen, portalBlue, portalAmber][index % 3];
    return Container(
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(minHeight: 96),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .17)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                balance.code,
                style: portalType(11, color: color, weight: FontWeight.w700),
              ),
              Icon(
                [
                  Icons.check_circle_outline,
                  Icons.event_available_outlined,
                  Icons.workspace_premium_outlined,
                ][index % 3],
                size: 14,
                color: color,
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: balance.available?.toString().padLeft(2, '0') ?? '—',
                    style: portalType(
                      22,
                      color: Color.lerp(color, Colors.black, .65)!,
                      weight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${balance.quota?.toString().padLeft(2, "0") ?? "—"}',
                    style: portalType(11, color: color, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            balance.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: portalType(10, color: color, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
