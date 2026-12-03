import 'package:attendance_system/shared/widgets/portal_widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:attendance_system/main.dart';
import 'package:attendance_system/core/router/app_router.dart';
import 'package:attendance_system/features/attendance/domain/attendance_session.dart';
import 'package:attendance_system/features/attendance/domain/attendance_state.dart';
import 'package:attendance_system/features/attendance/domain/calendar_models.dart';
import 'package:attendance_system/features/attendance/providers/attendance_provider.dart';
import 'package:attendance_system/features/auth/data/auth_repository.dart';
import 'package:attendance_system/features/auth/providers/auth_provider.dart';
import 'package:attendance_system/shared/models/employee.dart';
import 'package:attendance_system/features/auth/presentation/login_screen.dart';
import 'package:attendance_system/features/home/presentation/widgets/monthly_overview_card.dart';
import 'package:attendance_system/features/notifications/domain/announcement.dart';
import 'package:attendance_system/features/leave/domain/leave_request.dart';
import 'package:attendance_system/features/leave/presentation/leave_dashboard_data.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  test('Office announcements accept text alone and an optional PDF', () {
    final payload = <String, dynamic>{
      'id': 'office-notice-1',
      'message': 'The front desk opens at nine.',
      'created_at': '2026-03-10T09:00:00Z',
    };
    final plainNotice = Announcement.fromJson(payload);
    expect(plainNotice.message, payload['message']);
    expect(plainNotice.pdfUrl, isNull);
    final withPdf = Announcement.fromJson({
      ...payload,
      'attachment': {
        'name': 'Hours.pdf',
        'url': '/notices/1/file',
        'content_type': 'application/pdf',
      },
    });
    expect(withPdf.pdfUrl, '/notices/1/file');
    expect(withPdf.filename, 'Hours.pdf');
  });
  testWidgets('Attendance System renders App correctly on splash', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AttendanceSystemApp()));

    // Initial frame displays Attendance Tracker by TJB splash branding
    expect(find.text('Attendance Tracker by TJB'), findsOneWidget);
    expect(find.text('Employee Attendance & Work Tracking'), findsOneWidget);

    // Flush splash screen timer
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
  });

  testWidgets(
    'Login screen displays the redesigned Authenticate to mark attendance form',
    (WidgetTester tester) async {
      // Exercise the form at a compact Android viewport.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      await tester.pump();

      expect(find.text('Attendance Tracker'), findsOneWidget);
      expect(find.text('Authenticate to mark attendance'), findsOneWidget);
      expect(find.text('OFFICIAL EMAIL ID'), findsOneWidget);
      expect(find.text('SECURITY PIN / PASSWORD'), findsOneWidget);
      // No static demo credentials prefilled
      expect(find.text('alexander.wright@company.com'), findsNothing);
      expect(find.text('password123'), findsNothing);
    },
  );

  test('Employee.fromJson parses backend /api/v1/auth/login user payload', () {
    final employee = Employee.fromJson({
      'id': 'uuid-123',
      'emp_name': 'Rahul Deb',
      'emp_email': 'employee@example.com',
      'employee_code': 'EMP001',
      'role': 'employee',
      'status': 'active',
      'office_id': 'office-uuid',
      'emp_desig': 'Field Officer',
      'emp_phone': '9876543210',
      'emp_photo_url': 'https://example.com/photo.webp',
    });

    expect(employee.id, 'uuid-123');
    expect(employee.fullName, 'Rahul Deb');
    expect(employee.email, 'employee@example.com');
    expect(employee.employeeCode, 'EMP001');
    expect(employee.role, 'employee');
    expect(employee.status, 'active');
    expect(employee.officeId, 'office-uuid');
    expect(employee.designation, 'Field Officer');
    expect(employee.mobileNumber, '9876543210');
    expect(employee.profilePhotoUrl, 'https://example.com/photo.webp');
  });

  test('CalendarResponse.fromJson parses /api/v1/attendance/calendar payload', () {
    final cal = CalendarResponse.fromJson({
      'success': true,
      'employee_id': 'emp-1',
      'from': '2026-11-01',
      'to': '2026-11-30',
      'days': [
        {
          'day': '2026-11-30',
          'attendance_id': 'att-1',
          'actual_office_id': 'off-1',
          'check_in_at': '2026-11-30T04:01:12.345Z',
          'check_out_at': '2026-11-30T13:15:00.000Z',
          'regular_work_duration': 510,
          'total_work_duration': 553,
          'total_overtime_duration': 45,
          'office_id': 'off-1',
          'day_type': 'working_day',
          'pending_overtime_minutes': 45,
          'approved_overtime_minutes': 0,
          'rejected_overtime_minutes': 0,
          'has_approved_leave': false,
          'status': 'present',
          'persisted_attendance': true,
        },
      ],
      'summary': {
        'calendar_days': 30,
        'weekly_off_days': 8,
        'present_days': 20,
        'absent_days': 0,
        'leave_days': 1,
        'total_work_minutes': 10200,
        'regular_work_minutes': 9600,
      },
    });

    expect(cal.employeeId, 'emp-1');
    expect(cal.days, hasLength(1));
    expect(cal.days.first.status, 'present');
    expect(cal.days.first.regularWorkDuration, 510);
    expect(cal.summary.presentDays, 20);
    expect(cal.summary.leaveDays, 1);
  });

  test('OfficeBreakSchedule.fromJson handles configured and null break windows', () {
    final configured = OfficeBreakSchedule.fromJson({
      'working_start_time': '09:00:00',
      'working_end_time': '17:30:00',
      'break_start_time': '13:00:00',
      'break_end_time': '14:00:00',
      'break_allowence_minutes': 60,
      'configured': true,
      'timezone': 'Asia/Kolkata',
    });
    expect(configured.configured, isTrue);
    expect(configured.shiftWindowLabel, '09:00 - 17:30');
    expect(configured.breakWindowLabel, '13:00 - 14:00');
    expect(configured.breakAllowanceMinutes, 60);

    final unconfigured = OfficeBreakSchedule.fromJson({
      'working_start_time': '09:00:00',
      'working_end_time': '17:30:00',
      'break_start_time': null,
      'break_end_time': null,
      'break_allowence_minutes': 60,
      'configured': false,
      'timezone': 'Asia/Kolkata',
    });
    expect(unconfigured.configured, isFalse);
    expect(unconfigured.breakWindowLabel, isNull);
  });

  test('LeaveBalance and LeaveRequest parse CL/PL/EL and review_reason', () {
    final bal = LeaveBalance.fromJson({
      'leave_category': 'CL',
      'allocated_days': 12,
      'used_days': 1,
      'remaining_days': 11,
      'period_type': 'annual',
      'is_applicable': true,
    });
    expect(bal.code, 'CL');
    expect(bal.label, 'Casual Leave');
    expect(bal.available, 11);
    expect(bal.quota, 12);

    final req = LeaveRequest.fromJson({
      'id': 'lv-1',
      'emp_id': 'emp-1',
      'office_id': 'off-1',
      'office_name': 'test office',
      'leave_type': 'CL',
      'no_of_leave': 1,
      'leave_start_from': '2026-12-04',
      'leave_end_on': '2026-12-04',
      'leave_applied_date': '2026-12-02',
      'leave_reason': 'Personal work',
      'leave_status': 'approved',
      'review_reason': null,
    });
    expect(req.leaveTypeCode, 'CL');
    expect(req.isApproved, isTrue);
    expect(req.totalDays, 1);
    expect(req.officeName, 'test office');

    final notice = Announcement.fromJson({
      'id': 'ann-1',
      'message': 'Updated circular',
      'created_at': '2026-12-02T09:00:00Z',
      'announcement_PDF': 'https://example.supabase.co/storage/v1/object/public/circular.pdf',
    });
    expect(
      notice.pdfUrl,
      'https://example.supabase.co/storage/v1/object/public/circular.pdf',
    );
  });

  testWidgets(
    'Redesigned portal screens fit a compact phone and remain connected',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(_SignedInRepository()),
          attendanceProvider.overrideWith(
            (ref) => _ScreenAttendanceNotifier(
              ref.watch(attendanceRepositoryProvider),
              ref,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AttendanceSystemApp(),
        ),
      );
      appRouter.go('/home');
      await tester.pumpAndSettle();

      final bar = find.byType(PortalNav);
      final bounds = tester.getRect(bar);
      final tabs = ['Attendance', 'Leave', 'Punch', 'Report', 'Profile'];
      void checkBar() {
        expect(tester.getRect(bar), bounds);
        final positions = [
          for (final name in tabs)
            tester
                .getCenter(find.descendant(of: bar, matching: find.text(name)))
                .dx,
        ];
        expect(positions, orderedEquals([...positions]..sort()));
      }

      checkBar();
      expect(find.text('CHECK IN'), findsOneWidget);
      final attendance = container.read(
        attendanceProvider.notifier,
      ) as _ScreenAttendanceNotifier;
      attendance.show(SessionActiveStatus.working);
      await tester.pump();
      expect(find.text('CHECK OUT'), findsOneWidget);
      checkBar();
      for (final (button, title) in [
        ('Take Break', 'Take a break?'),
        ('Field Work', 'Start field work?'),
        ('CHECK OUT', 'Check out for today?'),
      ]) {
        final action = find.text(button).first;
        await Scrollable.ensureVisible(tester.element(action), alignment: 0.4);
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        if (button == 'Field Work') {
          expect(find.textContaining('administrator rejects'), findsOneWidget);
        }
        Navigator.of(tester.element(find.byType(Dialog))).pop(false);
        await tester.pumpAndSettle();
      }
      final strip = find.byType(MonthAttendanceStrip);
      await tester.scrollUntilVisible(find.text('Approved Leave'), 250);
      final cards = find.descendant(
        of: strip,
        matching: find.byType(PortalCard),
      );
      expect(cards, findsNWidgets(3));
      final cardHeight = tester.getSize(cards.first).height;
      expect(tester.getSize(cards.at(1)).height, cardHeight);
      expect(tester.getSize(cards.last).height, cardHeight);
      await tester.tap(find.descendant(of: bar, matching: find.text('Punch')));
      await tester.pumpAndSettle();

      attendance.show(SessionActiveStatus.onBreak);
      await tester.pump();
      await tester.tap(find.text('END BREAK'));
      await tester.pumpAndSettle();
      expect(find.text('Resume work'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      attendance.show(SessionActiveStatus.onOfficialWork);
      await tester.pump();
      await tester.tap(find.text('END FIELD WORK'));
      await tester.pumpAndSettle();
      expect(find.text('Finish field work'), findsAtLeastNWidgets(1));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Attendance'));
      await tester.pumpAndSettle();
      expect(find.text('Attendance Logs'), findsOneWidget);
      checkBar();

      await tester.tap(find.text('Leave').last);
      await tester.pumpAndSettle();
      expect(find.text('New Leave Application'), findsOneWidget);
      checkBar();
      await tester.tap(find.text('New Leave Application'));
      await tester.pumpAndSettle();
      expect(find.text('Apply for leave'), findsOneWidget);
      await tester.tap(find.text('Multiple days'));
      await tester.pump();
      expect(
        find.text('Tap dates on the calendar to select or unselect them.'),
        findsOneWidget,
      );
      appRouter.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      checkBar();
      for (final name in ['Month', 'Year', 'Week']) {
        await tester.tap(find.text(name).first);
        await tester.pumpAndSettle();
        checkBar();
      }
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Employee Profile'), findsOneWidget);
      checkBar();
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Duty Metrics Overview'), findsNothing);
      await tester.tap(find.byTooltip('Change profile photo'));
      await tester.pumpAndSettle();
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      Navigator.of(tester.element(find.text('Take a photo'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('View'), findsNothing);
      expect(container.read(leaveBalancesProvider).first.available, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    },
  );
}

class _SignedInRepository extends AuthRepository {
  @override
  Future<Employee?> getCurrentEmployee() async => const Employee(
    id: 'employee-1',
    employeeCode: 'EMP-01',
    fullName: 'Test Officer',
    designation: 'Senior Officer',
    email: 'officer@example.com',
    mobileNumber: '0000000000',
    officeId: 'office-1',
  );
}

class _ScreenAttendanceNotifier extends AttendanceNotifier {
  _ScreenAttendanceNotifier(super.repository, super.ref);

  void show(SessionActiveStatus status) {
    final now = DateTime.now();
    state = AttendanceState(
      currentSession: AttendanceSession(
        id: 'session-1',
        employeeId: 'employee-1',
        officeId: 'office-1',
        attendanceDate: now,
        checkInTime: now,
        activeStatus: status,
        checkInLatitude: 0,
        checkInLongitude: 0,
        checkInDistanceMeters: 0,
      ),
    );
  }
}
