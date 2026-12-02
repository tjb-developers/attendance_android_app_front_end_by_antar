import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/portal_document.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../home/presentation/duty_header.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/leave_provider.dart';

class LeaveApplicationScreen extends ConsumerStatefulWidget {
  const LeaveApplicationScreen({super.key});
  @override
  ConsumerState<LeaveApplicationScreen> createState() => _ApplicationState();
}

class _ApplicationState extends ConsumerState<LeaveApplicationScreen> {
  final _form = GlobalKey<FormState>();
  final _addressedTo = TextEditingController();
  final _reason = TextEditingController();
  String _type = 'CL';
  bool _multiple = false;
  bool _previewMode = false;
  final Set<DateTime> _selectedDates = {};
  DateTime _focusedDay = DateUtils.dateOnly(DateTime.now());
  String? _dateError;

  @override
  void dispose() {
    _addressedTo.dispose();
    _reason.dispose();
    super.dispose();
  }

  String get _leaveTypeName => switch (_type) {
    'CL' => 'Casual Leave',
    'PL' => 'Privilege Leave',
    'EL' => 'Earned Leave',
    _ => _type,
  };

  List<DateTime> get _sortedDates => _selectedDates.toList()..sort();

  int get _daysCount => _selectedDates.length;

  String get _selectedDatesText {
    final dates = _sortedDates;
    if (dates.isEmpty) return '';
    final fmt = DateFormat('dd MMM yyyy');
    return dates.map(fmt.format).join(', ');
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    final day = DateUtils.dateOnly(selectedDay);
    setState(() {
      _focusedDay = focusedDay;
      _dateError = null;
      if (!_multiple) {
        _selectedDates
          ..clear()
          ..add(day);
      } else {
        if (_selectedDates.contains(day)) {
          _selectedDates.remove(day);
        } else {
          _selectedDates.add(day);
        }
      }
    });
  }

  void _openPreview() {
    if (ref.read(leaveProvider).isLoading) return;
    final valid = _form.currentState!.validate();
    setState(
      () => _dateError = _selectedDates.isEmpty
          ? 'Select at least one leave date on the calendar.'
          : null,
    );
    if (!valid || _dateError != null) return;
    setState(() => _previewMode = true);
  }

  List<String> _applicationLines() {
    final emp = ref.read(authProvider).employee;
    final officeName =
        emp?.assignedOffice?.officeName ?? AppConstants.fallbackOfficeName;
    final today = DateFormat('dd MMM yyyy').format(DateTime.now());
    final days = _daysCount;
    return [
      'APPLICATION FOR LEAVE',
      'Attendance Tracker by TJB',
      '',
      'Date: $today',
      '',
      'To,',
      _addressedTo.text.trim(),
      officeName,
      '',
      'From,',
      '${emp?.fullName ?? "Employee"} (${emp?.employeeCode ?? ""})',
      emp?.designation ?? '',
      '',
      'Subject: Application for $_leaveTypeName ($_type) - $days ${days == 1 ? "Day" : "Days"}',
      'Date(s): $_selectedDatesText',
      '',
      'Respected Sir/Madam,',
      '',
      'I would like to request $_leaveTypeName ($_type) for $days ${days == 1 ? "day" : "days"} on $_selectedDatesText due to the following reason:',
      '',
      _reason.text.trim(),
      '',
      'Kindly grant me leave for the above-mentioned date(s).',
      '',
      'Yours faithfully,',
      emp?.fullName ?? 'Employee',
      if ((emp?.employeeCode ?? '').isNotEmpty) 'Emp Code: ${emp!.employeeCode}',
    ];
  }

  Future<void> _downloadApplication() async {
    final dates = _sortedDates;
    final stamp = DateFormat('yyyyMMdd').format(
      dates.isNotEmpty ? dates.first : DateTime.now(),
    );
    final filename = 'Leave_Application_${_type}_$stamp.pdf';
    final lines = _applicationLines();
    await downloadPortalDocument(
      context,
      filename,
      load: () async => buildTextPdf(lines),
    );
  }

  Future<void> _submit() async {
    if (ref.read(leaveProvider).isLoading) return;
    final employee = ref.read(authProvider).employee;
    final dates = _sortedDates;
    if (employee == null || dates.isEmpty) return;
    final isContiguous =
        dates.last.difference(dates.first).inDays + 1 == dates.length;
    final baseReason = _reason.text.trim();
    final reasonPayload = isContiguous
        ? baseReason
        : '$baseReason\n[Selected dates: $_selectedDatesText]';
    final ok = await ref
        .read(leaveProvider.notifier)
        .submitLeave(
          employeeId: employee.id,
          officeId: employee.officeId,
          leaveType: _type,
          startDate: dates.first,
          endDate: dates.last,
          noOfLeave: dates.length,
          selectedDates: dates,
          reason: reasonPayload,
        );
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Leave application submitted for approval.'),
      ),
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/leave-requests');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leaveProvider);
    final emp = ref.watch(authProvider.select((s) => s.employee));
    final officeName =
        emp?.assignedOffice?.officeName ?? AppConstants.fallbackOfficeName;

    if (_previewMode) {
      final today = DateFormat('dd MMM yyyy').format(DateTime.now());
      final days = _daysCount;
      return Scaffold(
        backgroundColor: portalSurface,
        body: PortalList(
          header: const DutyHeader(title: 'Application Preview', overlap: 0),
          children: [
            PortalCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    decoration: BoxDecoration(
                      gradient: portalGradient,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'APPLICATION FOR LEAVE',
                              style: portalType(
                                15,
                                weight: FontWeight.w800,
                                color: Colors.white,
                                spacing: 0.8,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$days ${days == 1 ? "Day" : "Days"} • $_type',
                                style: portalType(
                                  11.5,
                                  weight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          officeName,
                          style: portalType(
                            12.5,
                            color: const Color(0xffd7eef5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Date: $today',
                            style: portalType(12, color: portalMuted),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xfff8fbff),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: portalLine),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TO',
                                style: portalType(
                                  10.5,
                                  weight: FontWeight.w700,
                                  color: portalMuted,
                                  spacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _addressedTo.text.trim(),
                                style: portalType(14, weight: FontWeight.w700),
                              ),
                              Text(
                                officeName,
                                style: portalType(12.5, color: portalMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xfff8fbff),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: portalLine),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'FROM',
                                style: portalType(
                                  10.5,
                                  weight: FontWeight.w700,
                                  color: portalMuted,
                                  spacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${emp?.fullName ?? "Employee"}${(emp?.employeeCode ?? '').isNotEmpty ? " (${emp!.employeeCode})" : ""}',
                                style: portalType(14, weight: FontWeight.w700),
                              ),
                              if ((emp?.designation ?? '').isNotEmpty)
                                Text(
                                  emp!.designation,
                                  style: portalType(12.5, color: portalMuted),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xffecfdf5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xffa7f3d0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Subject: Application for $_leaveTypeName ($_type) — $days ${days == 1 ? "Day" : "Days"}',
                                style: portalType(
                                  13,
                                  weight: FontWeight.w700,
                                  color: portalNavy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Mentioned Date(s): $_selectedDatesText',
                                style: portalType(
                                  12.5,
                                  weight: FontWeight.w600,
                                  color: portalTeal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Respected Sir/Madam,',
                          style: portalType(13.5, weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'I would like to request $_leaveTypeName ($_type) for $days ${days == 1 ? "day" : "days"} on $_selectedDatesText due to the following reason:',
                          style: portalType(13.5, height: 1.55),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xfff8fbff),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: portalLine),
                          ),
                          child: Text(
                            _reason.text.trim(),
                            style: portalType(13.5, height: 1.5),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Kindly grant me leave for the above-mentioned date(s).',
                          style: portalType(13.5, height: 1.55),
                        ),
                        const SizedBox(height: 20),
                        const Divider(color: portalLine),
                        const SizedBox(height: 8),
                        Text(
                          'Yours faithfully,',
                          style: portalType(12.5, color: portalMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          emp?.fullName ?? 'Employee',
                          style: portalType(14.5, weight: FontWeight.w700),
                        ),
                        if ((emp?.designation ?? '').isNotEmpty)
                          Text(
                            emp!.designation,
                            style: portalType(12, color: portalMuted),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (state.errorMessage != null)
              Text(
                state.errorMessage!,
                style: portalType(13, color: portalRose),
              ),
            Row(
              children: [
                Expanded(
                  child: PortalAction(
                    'Edit',
                    onTap: state.isLoading
                        ? null
                        : () => setState(() => _previewMode = false),
                    icon: Icons.edit_outlined,
                    fill: Colors.white,
                    color: portalBlue,
                    border: portalLine,
                    height: 46,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PortalAction(
                    'Download PDF',
                    onTap: state.isLoading ? null : _downloadApplication,
                    icon: Icons.download_outlined,
                    fill: const Color(0xffecf5ff),
                    color: portalBlue,
                    border: const Color(0xffdbeafe),
                    height: 46,
                  ),
                ),
              ],
            ),
            PortalAction(
              'Final Submit',
              onTap: _submit,
              loading: state.isLoading,
              icon: Icons.send_outlined,
              gradient: portalGradient,
              color: Colors.white,
              height: 48,
              bold: true,
            ),
          ],
        ),
      );
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final lastDay = today.add(const Duration(days: 180));
    final selectedList = _sortedDates;
    return Scaffold(
      backgroundColor: portalSurface,
      body: Form(
        key: _form,
        child: PortalList(
          header: const DutyHeader(title: 'Apply for leave', overlap: 0),
          children: [
            PortalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PortalHeading(
                    'Leave type',
                    icon: Icons.event_available_outlined,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: 'CL',
                        child: Text('Casual Leave (CL)'),
                      ),
                      DropdownMenuItem(
                        value: 'PL',
                        child: Text('Privilege Leave (PL)'),
                      ),
                      DropdownMenuItem(
                        value: 'EL',
                        child: Text('Earned Leave (EL)'),
                      ),
                    ],
                    onChanged: (type) {
                      if (type != null) setState(() => _type = type);
                    },
                  ),
                ],
              ),
            ),
            PortalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PortalHeading(
                    'Addressed To',
                    icon: Icons.person_outline_rounded,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressedTo,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'e.g. The Chief Engineer / Controlling Officer',
                    ),
                    validator: (s) => s == null || s.trim().isEmpty
                        ? 'Enter whom the application is addressed to.'
                        : null,
                  ),
                ],
              ),
            ),
            PortalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PortalHeading(
                    'Leave dates',
                    icon: Icons.calendar_month_outlined,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final multiple in [false, true]) ...[
                        if (multiple) const SizedBox(width: 8),
                        Expanded(
                          child: PortalAction(
                            multiple ? 'Multiple days' : 'Single day',
                            onTap: () => setState(() {
                              _multiple = multiple;
                              _dateError = null;
                              if (!multiple && _selectedDates.length > 1) {
                                final first = _sortedDates.first;
                                _selectedDates
                                  ..clear()
                                  ..add(first);
                              }
                            }),
                            fill: multiple == _multiple
                                ? portalTeal
                                : portalSurface,
                            color: multiple == _multiple
                                ? Colors.white
                                : portalBlue,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _multiple
                        ? 'Tap dates on the calendar to select or unselect them.'
                        : 'Tap a date on the calendar to select your leave day.',
                    style: portalType(12, color: portalMuted),
                  ),
                  const SizedBox(height: 8),
                  TableCalendar(
                    firstDay: today,
                    lastDay: lastDay,
                    focusedDay: _focusedDay.isBefore(today)
                        ? today
                        : _focusedDay.isAfter(lastDay)
                        ? lastDay
                        : _focusedDay,
                    selectedDayPredicate: (day) =>
                        _selectedDates.contains(DateUtils.dateOnly(day)),
                    onDaySelected: _onDaySelected,
                    onPageChanged: (focused) => _focusedDay = focused,
                    headerStyle: HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                      titleTextStyle: portalType(14, weight: FontWeight.w700),
                    ),
                    calendarStyle: CalendarStyle(
                      selectedDecoration: const BoxDecoration(
                        color: portalTeal,
                        shape: BoxShape.circle,
                      ),
                      todayDecoration: BoxDecoration(
                        color: portalBlue.withValues(alpha: .16),
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: portalType(
                        13,
                        color: portalBlue,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selectedList.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in selectedList)
                          InputChip(
                            label: Text(
                              DateFormat('dd MMM').format(d),
                              style: portalType(
                                12,
                                color: portalNavy,
                                weight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: const Color(0xffecfdf5),
                            onDeleted: () => setState(
                              () => _selectedDates.remove(d),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${selectedList.length} ${selectedList.length == 1 ? "day" : "days"} selected',
                      style: portalType(
                        12.5,
                        color: portalTeal,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (_dateError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _dateError!,
                        style: portalType(12, color: portalRose),
                      ),
                    ),
                ],
              ),
            ),
            PortalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PortalHeading(
                    'Reason for leave',
                    icon: Icons.edit_note_rounded,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reason,
                    minLines: 3,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      hintText: 'Enter your reason',
                    ),
                    validator: (s) => s == null || s.trim().isEmpty
                        ? 'Enter a reason for leave.'
                        : null,
                  ),
                ],
              ),
            ),
            if (state.errorMessage != null)
              Text(
                state.errorMessage!,
                style: portalType(13, color: portalRose),
              ),
            PortalAction(
              'Preview Application',
              onTap: _openPreview,
              loading: state.isLoading,
              icon: Icons.description_outlined,
              gradient: portalGradient,
              color: Colors.white,
              height: 48,
              bold: true,
            ),
          ],
        ),
      ),
    );
  }
}
