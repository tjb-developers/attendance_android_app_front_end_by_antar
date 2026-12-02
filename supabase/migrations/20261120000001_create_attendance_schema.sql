-- ============================================================================
-- ATTENDANCE SYSTEM - SUPABASE POSTGRESQL SCHEMA MIGRATION
-- Migration: 20261120000001_create_attendance_schema.sql
-- Description: Core tables, constraints, enums, and indexes
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Enums
CREATE TYPE user_role_type AS ENUM ('employee', 'office_admin', 'super_admin');
CREATE TYPE user_status_type AS ENUM ('active', 'suspended', 'inactive');
CREATE TYPE session_status_type AS ENUM ('not_checked_in', 'working', 'on_break', 'on_official_work', 'checked_out', 'incomplete', 'finalized');
CREATE TYPE interval_type AS ENUM ('working', 'tea_break', 'automatic_break', 'official_work', 'location_unverified');
CREATE TYPE approval_status_type AS ENUM ('pending', 'approved', 'rejected', 'not_applicable');
CREATE TYPE event_type_enum AS ENUM (
    'check_in',
    'working_started',
    'tea_break_started',
    'automatic_break_started',
    'break_ended',
    'office_work_started',
    'office_work_ended',
    'check_out',
    'leave_approved',
    'leave_rejected',
    'attendance_correction'
);

-- 1. Offices Table
CREATE TABLE IF NOT EXISTS offices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_name VARCHAR(150) NOT NULL,
    address TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    radius_meters DOUBLE PRECISION NOT NULL DEFAULT 100.0,
    time_zone VARCHAR(50) NOT NULL DEFAULT 'Asia/Kolkata',
    working_days JSONB NOT NULL DEFAULT '[1,2,3,4,5]', -- Monday=1 to Friday=5
    standard_break_allowance_minutes INT NOT NULL DEFAULT 60,
    break_grace_period_minutes INT NOT NULL DEFAULT 15, -- Backend only
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Profiles Table (Extends auth.users)
CREATE TABLE IF NOT EXISTS profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email VARCHAR(255) NOT NULL UNIQUE,
    full_name VARCHAR(150) NOT NULL,
    role user_role_type NOT NULL DEFAULT 'employee',
    status user_status_type NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Employees Table
CREATE TABLE IF NOT EXISTS employees (
    id UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
    employee_code VARCHAR(50) NOT NULL UNIQUE,
    designation VARCHAR(100) NOT NULL,
    mobile_number VARCHAR(25) NOT NULL,
    office_id UUID NOT NULL REFERENCES offices(id),
    profile_photo_url TEXT,
    date_of_birth DATE,
    residential_address TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Attendance Sessions Table
CREATE TABLE IF NOT EXISTS attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    office_id UUID NOT NULL REFERENCES offices(id),
    attendance_date DATE NOT NULL,
    check_in_time TIMESTAMPTZ NOT NULL,
    check_out_time TIMESTAMPTZ,
    active_status session_status_type NOT NULL DEFAULT 'working',
    
    -- Calculated Durations in minutes
    office_working_minutes INT NOT NULL DEFAULT 0,
    actual_break_minutes INT NOT NULL DEFAULT 0,
    approved_official_work_minutes INT NOT NULL DEFAULT 0,
    pending_official_work_minutes INT NOT NULL DEFAULT 0,
    confirmed_working_minutes INT NOT NULL DEFAULT 0,
    
    -- Coordinates evidence
    check_in_latitude DOUBLE PRECISION NOT NULL,
    check_in_longitude DOUBLE PRECISION NOT NULL,
    check_in_distance_meters DOUBLE PRECISION NOT NULL,
    check_out_latitude DOUBLE PRECISION,
    check_out_longitude DOUBLE PRECISION,
    check_out_distance_meters DOUBLE PRECISION,
    
    is_finalized BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- An employee can have at most one active session per day
    CONSTRAINT unique_employee_date UNIQUE (employee_id, attendance_date)
);

-- 5. Attendance Intervals Table
CREATE TABLE IF NOT EXISTS attendance_intervals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    interval_type interval_type NOT NULL,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ,
    duration_minutes INT,
    is_automatic BOOLEAN NOT NULL DEFAULT FALSE,
    approval_status approval_status_type NOT NULL DEFAULT 'not_applicable',
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Attendance Events Timeline Table
CREATE TABLE IF NOT EXISTS attendance_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID REFERENCES attendance_sessions(id) ON DELETE SET NULL,
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    event_type event_type_enum NOT NULL,
    timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_manual BOOLEAN NOT NULL DEFAULT TRUE,
    duration_seconds INT,
    approval_status approval_status_type,
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Official Duty Requests Table
CREATE TABLE IF NOT EXISTS official_duty_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    office_id UUID NOT NULL REFERENCES offices(id),
    attendance_date DATE NOT NULL,
    reason TEXT NOT NULL,
    destination VARCHAR(255),
    expected_return_time TIME,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ,
    duration_minutes INT,
    evidence_latitude DOUBLE PRECISION,
    evidence_longitude DOUBLE PRECISION,
    approval_status approval_status_type NOT NULL DEFAULT 'pending',
    reviewed_by UUID REFERENCES profiles(id),
    reviewed_at TIMESTAMPTZ,
    admin_remarks TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. Leave Requests Table
CREATE TABLE IF NOT EXISTS leave_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    office_id UUID NOT NULL REFERENCES offices(id),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    reason TEXT NOT NULL,
    status approval_status_type NOT NULL DEFAULT 'pending',
    reviewed_by UUID REFERENCES profiles(id),
    reviewed_at TIMESTAMPTZ,
    admin_remarks TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT valid_date_range CHECK (end_date >= start_date)
);

-- 9. Holidays Table
CREATE TABLE IF NOT EXISTS holidays (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_id UUID REFERENCES offices(id) ON DELETE CASCADE, -- NULL means national/all offices
    holiday_date DATE NOT NULL,
    title VARCHAR(150) NOT NULL,
    description TEXT,
    is_recurring BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Office Working Calendar Table
CREATE TABLE IF NOT EXISTS office_working_calendar (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_id UUID NOT NULL REFERENCES offices(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7), -- 1=Monday, 7=Sunday
    is_working_day BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT unique_office_day UNIQUE (office_id, day_of_week)
);

-- 11. Attendance Corrections Table
CREATE TABLE IF NOT EXISTS attendance_corrections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    original_check_in TIMESTAMPTZ NOT NULL,
    requested_check_in TIMESTAMPTZ NOT NULL,
    original_check_out TIMESTAMPTZ,
    requested_check_out TIMESTAMPTZ,
    reason TEXT NOT NULL,
    status approval_status_type NOT NULL DEFAULT 'pending',
    reviewed_by UUID REFERENCES profiles(id),
    reviewed_at TIMESTAMPTZ,
    admin_remarks TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. Notifications Table
CREATE TABLE IF NOT EXISTS notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    message TEXT NOT NULL,
    notification_type VARCHAR(50) NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    metadata JSONB
);

-- 13. Audit Logs Table
CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL,
    entity VARCHAR(100) NOT NULL,
    entity_id UUID,
    payload JSONB,
    ip_address VARCHAR(45),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 14. Monthly Attendance Summaries (Materialized Cache)
CREATE TABLE IF NOT EXISTS monthly_attendance_summaries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
    year INT NOT NULL,
    month INT NOT NULL,
    total_working_days INT NOT NULL DEFAULT 0,
    present_days INT NOT NULL DEFAULT 0,
    absent_days INT NOT NULL DEFAULT 0,
    approved_leave_days INT NOT NULL DEFAULT 0,
    holidays_count INT NOT NULL DEFAULT 0,
    weekly_offs_count INT NOT NULL DEFAULT 0,
    total_working_minutes INT NOT NULL DEFAULT 0,
    total_break_minutes INT NOT NULL DEFAULT 0,
    approved_official_work_minutes INT NOT NULL DEFAULT 0,
    average_working_minutes_per_day INT NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT unique_employee_month UNIQUE (employee_id, year, month)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_sessions_employee_date ON attendance_sessions(employee_id, attendance_date);
CREATE INDEX IF NOT EXISTS idx_intervals_session ON attendance_intervals(session_id);
CREATE INDEX IF NOT EXISTS idx_intervals_active ON attendance_intervals(session_id) WHERE end_time IS NULL;
CREATE INDEX IF NOT EXISTS idx_events_session ON attendance_events(session_id);
CREATE INDEX IF NOT EXISTS idx_events_employee ON attendance_events(employee_id, timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_official_duty_emp ON official_duty_requests(employee_id, attendance_date);
CREATE INDEX IF NOT EXISTS idx_leave_emp_dates ON leave_requests(employee_id, start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_notifications_emp ON notifications(employee_id, is_read, created_at DESC);

