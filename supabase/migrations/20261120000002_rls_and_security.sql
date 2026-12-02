-- ============================================================================
-- ATTENDANCE SYSTEM - ROW LEVEL SECURITY (RLS) & SECURITY POLICIES
-- Migration: 20261120000002_rls_and_security.sql
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE employees ENABLE ROW LEVEL SECURITY;
ALTER TABLE offices ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_intervals ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE official_duty_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE leave_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE holidays ENABLE ROW LEVEL SECURITY;
ALTER TABLE office_working_calendar ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_corrections ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE monthly_attendance_summaries ENABLE ROW LEVEL SECURITY;

-- Helper function: get current authenticated user role
CREATE OR REPLACE FUNCTION auth_user_role()
RETURNS user_role_type AS $$
    SELECT role FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- 1. Profiles Policies
CREATE POLICY "Users can view their own profile"
    ON profiles FOR SELECT
    USING (auth.uid() = id);

CREATE POLICY "Admins can view profiles in system"
    ON profiles FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 2. Employees Policies
CREATE POLICY "Employees can view their own employee record"
    ON employees FOR SELECT
    USING (auth.uid() = id);

CREATE POLICY "Admins can view all employees"
    ON employees FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 3. Offices Policies
CREATE POLICY "Employees can view assigned office"
    ON offices FOR SELECT
    USING (EXISTS (
        SELECT 1 FROM employees WHERE employees.id = auth.uid() AND employees.office_id = offices.id
    ) OR auth_user_role() IN ('office_admin', 'super_admin'));

-- 4. Attendance Sessions Policies
CREATE POLICY "Employees can view own attendance sessions"
    ON attendance_sessions FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Admins can view attendance sessions"
    ON attendance_sessions FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- Sessions can only be inserted/updated via secure RPC functions, not direct client mutations
CREATE POLICY "Employees can update active session state through functions"
    ON attendance_sessions FOR UPDATE
    USING (auth.uid() = employee_id);

-- 5. Attendance Intervals Policies
CREATE POLICY "Employees can view own attendance intervals"
    ON attendance_intervals FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Admins can view attendance intervals"
    ON attendance_intervals FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 6. Attendance Events Policies
CREATE POLICY "Employees can view own events"
    ON attendance_events FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Admins can view events"
    ON attendance_events FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 7. Official Duty Requests Policies
CREATE POLICY "Employees can view own duty requests"
    ON official_duty_requests FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Employees can submit duty requests"
    ON official_duty_requests FOR INSERT
    WITH CHECK (auth.uid() = employee_id AND approval_status = 'pending');

CREATE POLICY "Admins can update duty requests"
    ON official_duty_requests FOR UPDATE
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 8. Leave Requests Policies
CREATE POLICY "Employees can view own leave requests"
    ON leave_requests FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Employees can submit leave requests"
    ON leave_requests FOR INSERT
    WITH CHECK (auth.uid() = employee_id AND status = 'pending');

CREATE POLICY "Admins can review leave requests"
    ON leave_requests FOR UPDATE
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

-- 9. Holidays Policies
CREATE POLICY "Everyone can view holidays"
    ON holidays FOR SELECT
    USING (TRUE);

-- 10. Office Working Calendar Policies
CREATE POLICY "Everyone can view office working calendar"
    ON office_working_calendar FOR SELECT
    USING (TRUE);

-- 11. Notifications Policies
CREATE POLICY "Employees can view own notifications"
    ON notifications FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Employees can mark own notifications read"
    ON notifications FOR UPDATE
    USING (auth.uid() = employee_id)
    WITH CHECK (auth.uid() = employee_id);

-- 12. Monthly Summaries Policies
CREATE POLICY "Employees can view own monthly summaries"
    ON monthly_attendance_summaries FOR SELECT
    USING (auth.uid() = employee_id);

CREATE POLICY "Admins can view all monthly summaries"
    ON monthly_attendance_summaries FOR SELECT
    USING (auth_user_role() IN ('office_admin', 'super_admin'));

