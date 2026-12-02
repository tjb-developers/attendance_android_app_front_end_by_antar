# Attendance System — Flutter Android Employee App

### Employee announcements

The header megaphone opens the employee inbox. Set `API_BASE_URL` to the employee REST API when building the connected app. The separate admin panel publishes through that service. The employee app requests `GET /notifications?type=announcement` with the signed-in account’s bearer token. The service must return only notices visible to that account or its office.

Return a JSON array, or an object containing a `notifications` array. Each notice needs an `id`, `message`, and ISO 8601 `created_at`. Optional fields include `title`, `sender_name`, and `is_read`. For a PDF, add `attachment` with `name`, `url`, and `content_type` set to `application/pdf`. Omit `attachment` for plain text. A PDF URL can be relative to the API base, an authenticated same-origin URL, or a signed HTTPS URL. The app keeps the employee’s read markers on the device and refreshes the inbox on opening, resume, and pull-to-refresh.

The connected attendance API receives field work through authenticated POST requests to /attendance/office-work/start and /attendance/office-work/end. The office administrator reviews the entry in the separate panel. The standalone APK records field work locally.

[![Flutter](https://img.shields.io/badge/Flutter-3.47+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13+-0175C2?logo=dart)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL-3ECF8E?logo=supabase)](https://supabase.com)
[![State Management](https://img.shields.io/badge/State-Riverpod-blue)](https://riverpod.dev)
[![Routing](https://img.shields.io/badge/Router-GoRouter-darkblue)](https://pub.dev/packages/go_router)
[![Material Design 3](https://img.shields.io/badge/Design-Material%203-7B1FA2)](https://m3.material.io)

**Attendance System** is a production-quality, modern, and highly intuitive Android employee attendance tracking application designed for seamless daily workplace operations. Built with Flutter, Material Design 3, Riverpod, GoRouter, and Supabase.

---

## 1. Visual Design & Theme System

The user interface follows the modern blue-and-white enterprise attendance system aesthetic:
- **Primary Navy (`#0B2D63`)**: Deep headers, app bars, brand cards, and navigation surfaces.
- **Royal Blue (`#1155E8`)**: Primary action buttons, selection indicators, active tabs, and chart bars.
- **Green Working (`#07964B`)**: Live working status cards, verified return indicators, approved badges.
- **Orange Break (`#E67E00`)**: Prominent Tea Break button, active break timer card, break allowance indicators.
- **Red Absent & Warning (`#DC2626`)**: Outlined Check Out button, absence indicators, perimeter warnings.
- **Background (`#F5F7FC`)**: Clean, soft, distraction-free neutral canvas.
- **Dark Text (`#13223A`)**: High contrast typography for readability under sunlight.

---

## 2. Core Non-Negotiable Business Rules

1. **Manual Check In Only**:
   - Attendance **never** starts automatically merely because an employee enters the 100-meter office perimeter.
   - The app verifies current GPS proximity to the employee's assigned office.
   - If within 100 meters, the large **CHECK IN** button enables.
   - The employee must manually tap **CHECK IN**.
   - Working time and GPS break monitoring begin only after successful manual check-in.
2. **Check Out From Anywhere**:
   - Check Out can be performed at any time from any location (does not require being inside office radius).
   - Tapping **CHECK OUT** prompts a confirmation dialog, terminates active intervals, closes the session, and displays the daily completed summary.
   - Check out timestamp is never displayed before the employee actually checks out.
3. **No Shift Times Displayed**:
   - The employee UI strictly avoids displaying shift start times, shift end times, or expected durations.
4. **Tea Break & Actual Break Deduction**:
   - Tea Break is a primary dashboard button with equal visual weight to Check In/Out (height ~56–64px).
   - Deducts **only actual break duration** (e.g., 30m break during a 9-hour span results in 8h 30m confirmed work; never a mandatory 1-hour subtraction).
5. **Critical UI Grace Period Rule**:
   - **The 15-minute grace period is never displayed anywhere in the Employee App UI** (no grace countdown, badges, or labels).
   - The backend enforces the 15-minute grace threshold before flagging excess break (after 75 cumulative minutes).
   - The UI displays: *Today's Actual Break*, *Remaining Standard Break Allowance* (out of 60m), and *Excess Break* when applicable.
6. **Manual End Break Location Constraint**:
   - Employees can only manually tap **END BREAK** when GPS confirms they have returned inside the 100-meter office perimeter.
7. **Automatic Geofence Break Tracking**:
   - Leaving the office perimeter without active official work triggers an automatic break after 90 seconds of verified exit stability.
   - Returning to the office automatically closes the break after 60 seconds of verified entry stability and resumes working status.
8. **Official Office Work**:
   - Mandatory reason for outdoor company duty with optional destination and expected return time.
   - Sets status to **Pending Approval** and does not classify the employee as on personal break.
   - Upon admin approval, official duty hours count toward confirmed working hours.
9. **Leave Management & Calendar**:
   - Approved leave is marked as **Approved Leave** on the calendar (purple) and is never marked as an unexcused absence.
   - Approved leave duration does **not** add to actual working hours.
   - Weekends and holidays are excluded from unexcused absence counts.

---

## 3. Complete Screen Catalog (18 Screens)

| # | Screen | Route | Description |
|---|--------|-------|-------------|
| 1 | **Splash Screen** | `/splash` | Branded navy-blue splash screen with app logo and session initialization |
| 2 | **Login Screen** | `/login` | Email, password, show/hide toggle, remember me, forgot password, admin note |
| 3 | **Forgot Password** | `/forgot-password` | Self-service password reset email link dispatch |
| 4 | **Home Dashboard** | `/home` | Header, live status card (working/break/duty), large action buttons, 4 metrics, monthly overview, timeline |
| 5 | **GPS Verification** | `/gps-verification` | Real-time coordinates, distance from office, accuracy, and interactive simulation mode |
| 6 | **Tea Break Screen** | `/tea-break` | Large orange break card, live timer, 60m allowance tracker, GPS-gated End Break button |
| 7 | **Office Work Form** | `/office-work-form` | Mandatory reason, optional destination, expected return time picker, start duty |
| 8 | **Active Office Work** | `/active-office-work` | Blue status card, live timer, pending approval status, and end duty button |
| 9 | **Attendance Calendar**| `/calendar` | Interactive calendar with color markers (Present, Absent, Leave, Holiday, Weekly Off) |
| 10| **Day Details** | `/attendance-details` | Check-in, check-out, confirmed hours, breakdown, and full day event timeline |
| 11| **Working Reports** | `/reports` | Segmented **Day \| Month \| Year** selector with monthly & annual bar charts |
| 12| **Apply Leave** | `/apply-leave` | Date pickers for from/to dates, mandatory reason, date range overlap validation |
| 13| **My Leave Requests** | `/leave-requests` | Filter chips (**All \| Pending \| Approved \| Rejected**), status cards, admin remarks |
| 14| **Employee Profile** | `/profile` | Profile photo, employee code, designation, office name, personal details, settings |
| 15| **Edit Profile** | `/edit-profile` | Editable contact details; employee code, office, and designation are strictly read-only |
| 16| **Notifications** | `/notifications` | Chronological notifications list with unread markers and mark all as read |
| 17| **Settings** | `/settings` | Notification switches, high-precision GPS toggle, location privacy explanation |
| 18| **Activity Timeline**| `/activity-timeline` | Chronological log of all check-in, break, duty, and checkout events |

---

## 4. Project Directory Structure

```
attendance_system/
├── android/                             # Android native configuration & manifest permissions
│   └── app/
│       ├── build.gradle.kts             # minSdk=23, Java 17, namespace configuration
│       └── src/main/AndroidManifest.xml # Location, Foreground service & notification permissions
├── lib/
│   ├── main.dart                        # Application bootstrap, orientation lock, ProviderScope
│   ├── core/
│   │   ├── constants/                   # Colors, typography, and system constants
│   │   ├── network/                     # Supabase client manager & environment fallback
│   │   ├── router/                      # GoRouter declarative navigation & ShellRoute
│   │   ├── theme/                       # Material 3 light theme definition
│   │   └── utils/                       # Date/time formatters and Haversine distance calculator
│   ├── features/
│   │   ├── auth/                        # Login, Splash, Forgot Password, and Auth Repository
│   │   ├── home/                        # Home Dashboard with modular widgets
│   │   ├── attendance/                  # Attendance session state machine and repository
│   │   ├── location/                    # Foreground GPS & Geofence stability manager
│   │   ├── breaks/                      # Tea Break screen and allowance tracking
│   │   ├── office_work/                 # Office Work submission and active duty screen
│   │   ├── calendar/                    # Attendance calendar and day details view
│   │   ├── reports/                     # Day, Month (with chart), and Year reports
│   │   ├── leave/                       # Leave application and request history with filters
│   │   ├── profile/                     # Profile view and non-editable field enforcement
│   │   ├── notifications/               # Local push notification dispatcher and in-app alerts
│   │   ├── settings/                    # Application and privacy settings
│   │   └── activity/                    # Full chronological activity timeline screen
│   └── shared/
│       ├── models/                      # Employee and Office data models
│       └── widgets/                     # Reusable buttons, text fields, cards, status badges, dialogs
├── supabase/
│   ├── migrations/
│   │   ├── 20261120000001_create_attendance_schema.sql # Tables, enums, constraints, indexes
│   │   ├── 20261120000002_rls_and_security.sql         # Row Level Security policies
│   │   ├── 20261120000003_rpc_functions.sql            # Atomic SQL RPC attendance functions
│   │   └── 20261120000004_seed_data.sql                # Default office, working calendar & holidays
│   ├── functions/
│   │   └── attendance_audit/index.ts                    # Edge Function for audit logs & alerts
│   └── tests/
│       └── attendance_rules_test.sql                    # SQL business rule verification
├── test/
│   ├── attendance_calculation_test.dart                 # Section 25 calculation verification
│   ├── leave_validation_test.dart                       # Date overlap & working hour isolation
│   ├── reports_calculation_test.dart                    # Calendar math & metric aggregation
│   └── widget_test.dart                                 # Smoke tests for App & Login screens
├── .env.example
├── pubspec.yaml
└── README.md
```

---

## 5. Supabase Setup & Database Deployment

### Step 1: Create a Supabase Project
1. Log in to [Supabase Console](https://database.new) and create a new project.
2. Note your **Project URL** and **Anon Key** from `Project Settings > API`.

### Step 2: Run Database Migrations
Run the SQL migration scripts located in `supabase/migrations/` in sequential order using the Supabase SQL Editor:
1. `20261120000001_create_attendance_schema.sql`: Creates core entities (`offices`, `profiles`, `employees`, `attendance_sessions`, `attendance_intervals`, `attendance_events`, `official_duty_requests`, `leave_requests`, `holidays`, `office_working_calendar`, `attendance_corrections`, `notifications`, `audit_logs`, `monthly_attendance_summaries`).
2. `20261120000002_rls_and_security.sql`: Configures Row Level Security (RLS) guaranteeing employees can only access their own attendance sessions and preventing clients from approving their own leaves.
3. `20261120000003_rpc_functions.sql`: Installs atomic RPC functions:
   - `rpc_check_in_employee`: Validates Haversine distance <= 100m, creates session and initial working interval.
   - `rpc_check_out_employee`: Closes session from any location, calculates actual break, confirms working hours.
   - `rpc_start_tea_break` & `rpc_end_tea_break`: Enforces GPS proximity for ending break.
   - `rpc_start_office_work` & `rpc_end_office_work`: Manages outdoor duty intervals.
   - `rpc_submit_leave_request`: Validates date ranges and prevents overlapping requests.
   - `rpc_get_daily_summary`: Aggregates day data.
4. `20261120000004_seed_data.sql`: Populates the default headquarters office, standard Monday–Friday working calendar, and public holidays.

### Step 3: Run SQL Tests
Run `supabase/tests/attendance_rules_test.sql` in the SQL editor to verify that distance formulas, break deductions, and excess break thresholds compute as expected.

---

## 6. Android Configuration & Permissions

The Android manifest (`android/app/src/main/AndroidManifest.xml`) includes:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
```
- In `android/app/build.gradle.kts`, `minSdk = 23` ensures compatibility with modern Android location and notification channels.

---

## 7. Running the Application

### Running with Dart Defines:
```bash
flutter run --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key
```

### In-App GPS Simulation for Testing:
When evaluating on an emulator or physical device at a desk, navigate to **GPS Location Verification** (`/gps-verification` or tap the location badge in the header):
- Tap **Simulate Inside (25m)** to test manual Check In and manual End Break.
- Tap **Simulate Outside (450m)** to test disabled Check In and automatic geofence break triggers.
- Tap **Reset to Real Device GPS** to resume live device GPS.

---

## 8. Automated Tests

Run the test suite:
```bash
flutter test
```

### Tested Scenarios:
- `attendance_calculation_test.dart`:
  - Section 25 calculation: 9 hours span - 30 min actual break + 1h approved official duty = **8h 30m confirmed work**.
  - Confirms no automatic 1-hour deduction.
  - Confirms pending official work does not count until approved.
  - Confirms backend 75-minute excess threshold while hiding 15m grace from employee UI.
  - Haversine distance verification for points <= 100m (inside) and > 100m (outside).
- `leave_validation_test.dart`:
  - Start date <= End date validation.
  - Overlap detection with existing requests.
  - Approved leave is tracked separately and does not add to actual working hours.
- `reports_calculation_test.dart`:
  - Derivation of working days excluding weekly offs and holidays.
  - Average working hours per attended day.
  - Annual 12-month data point aggregation.
- `widget_test.dart`:
  - App launch smoke test and splash screen rendering.
  - Login screen form rendering with employee credential controls.

---

## 9. Building the Android Release APK

To generate a standalone release APK:
```bash
flutter build apk --release --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key
```
The output APK will be generated at:
`build/app/outputs/flutter-apk/app-release.apk`
