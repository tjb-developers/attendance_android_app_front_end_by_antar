-- ============================================================================
-- ATTENDANCE SYSTEM - SECURE RPC FUNCTIONS & BUSINESS LOGIC
-- Migration: 20261120000003_rpc_functions.sql
-- ============================================================================

-- Function: Calculate Haversine Distance in Meters
CREATE OR REPLACE FUNCTION calculate_haversine_meters(
    lat1 DOUBLE PRECISION,
    lon1 DOUBLE PRECISION,
    lat2 DOUBLE PRECISION,
    lon2 DOUBLE PRECISION
)
RETURNS DOUBLE PRECISION AS $$
DECLARE
    r CONSTANT DOUBLE PRECISION := 6371000.0; -- Earth radius in meters
    d_lat DOUBLE PRECISION;
    d_lon DOUBLE PRECISION;
    a DOUBLE PRECISION;
    c DOUBLE PRECISION;
BEGIN
    d_lat := radians(lat2 - lat1);
    d_lon := radians(lon2 - lon1);
    
    a := sin(d_lat / 2.0) * sin(d_lat / 2.0) +
         cos(radians(lat1)) * cos(radians(lat2)) *
         sin(d_lon / 2.0) * sin(d_lon / 2.0);
         
    c := 2.0 * atan2(sqrt(a), sqrt(1.0 - a));
    
    RETURN r * c;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- 1. RPC: Check In Employee
CREATE OR REPLACE FUNCTION rpc_check_in_employee(
    p_employee_id UUID,
    p_office_id UUID,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION
)
RETURNS JSONB AS $$
DECLARE
    v_office offices%ROWTYPE;
    v_distance DOUBLE PRECISION;
    v_today DATE := CURRENT_DATE;
    v_session_id UUID;
    v_existing_session attendance_sessions%ROWTYPE;
    v_result JSONB;
BEGIN
    -- Authorization check: employee can only check in themselves
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized: You can only check in for your own account.';
    END IF;

    -- Fetch office coordinates and radius
    SELECT * INTO v_office FROM offices WHERE id = p_office_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Assigned office not found.';
    END IF;

    -- Calculate distance
    v_distance := calculate_haversine_meters(p_latitude, p_longitude, v_office.latitude, v_office.longitude);

    -- Strict validation: Must be within office radius (default 100m)
    IF v_distance > v_office.radius_meters THEN
        RAISE EXCEPTION 'You are outside your office attendance area. Distance: % m, Allowed: % m',
            ROUND(v_distance::NUMERIC, 1), v_office.radius_meters;
    END IF;

    -- Check if active or completed session already exists for today
    SELECT * INTO v_existing_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today;

    IF FOUND THEN
        IF v_existing_session.active_status = 'checked_out' OR v_existing_session.is_finalized THEN
            RAISE EXCEPTION 'Attendance session for today has already been checked out.';
        ELSE
            RAISE EXCEPTION 'You already have an active check-in session for today.';
        END IF;
    END IF;

    -- Insert new Attendance Session
    INSERT INTO attendance_sessions (
        employee_id,
        office_id,
        attendance_date,
        check_in_time,
        active_status,
        check_in_latitude,
        check_in_longitude,
        check_in_distance_meters,
        is_finalized
    ) VALUES (
        p_employee_id,
        p_office_id,
        v_today,
        NOW(),
        'working',
        p_latitude,
        p_longitude,
        v_distance,
        FALSE
    ) RETURNING id INTO v_session_id;

    -- Insert Initial Working Interval
    INSERT INTO attendance_intervals (
        session_id,
        employee_id,
        interval_type,
        start_time,
        is_automatic,
        approval_status
    ) VALUES (
        v_session_id,
        p_employee_id,
        'working',
        NOW(),
        FALSE,
        'not_applicable'
    );

    -- Log Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual,
        metadata
    ) VALUES (
        v_session_id,
        p_employee_id,
        'check_in',
        NOW(),
        TRUE,
        jsonb_build_object(
            'distance_meters', v_distance,
            'office_id', p_office_id,
            'latitude', p_latitude,
            'longitude', p_longitude
        )
    );

    -- Return newly created session
    SELECT to_jsonb(s.*) INTO v_result FROM attendance_sessions s WHERE s.id = v_session_id;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 2. RPC: Check Out Employee (Can be performed from any location)
CREATE OR REPLACE FUNCTION rpc_check_out_employee(
    p_employee_id UUID,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_office offices%ROWTYPE;
    v_distance DOUBLE PRECISION := NULL;
    v_now TIMESTAMPTZ := NOW();
    v_today DATE := CURRENT_DATE;
    v_working_minutes INT := 0;
    v_actual_break_minutes INT := 0;
    v_approved_duty_minutes INT := 0;
    v_pending_duty_minutes INT := 0;
    v_confirmed_minutes INT := 0;
    v_result JSONB;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    -- Fetch active session
    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND active_status != 'checked_out';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No active attendance session found to check out.';
    END IF;

    -- Close any open intervals
    UPDATE attendance_intervals
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60
    WHERE session_id = v_session.id AND end_time IS NULL;

    -- Calculate distance from office if office exists (for logging only, NOT required to be inside)
    SELECT * INTO v_office FROM offices WHERE id = v_session.office_id;
    IF FOUND AND p_latitude IS NOT NULL AND p_longitude IS NOT NULL THEN
        v_distance := calculate_haversine_meters(p_latitude, p_longitude, v_office.latitude, v_office.longitude);
    END IF;

    -- Aggregate totals from intervals
    SELECT
        COALESCE(SUM(CASE WHEN interval_type = 'working' THEN duration_minutes ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN interval_type IN ('tea_break', 'automatic_break') THEN duration_minutes ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN interval_type = 'official_work' AND approval_status = 'approved' THEN duration_minutes ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN interval_type = 'official_work' AND approval_status = 'pending' THEN duration_minutes ELSE 0 END), 0)
    INTO v_working_minutes, v_actual_break_minutes, v_approved_duty_minutes, v_pending_duty_minutes
    FROM attendance_intervals
    WHERE session_id = v_session.id;

    -- Confirmed working time = Office working hours + Approved official work hours
    v_confirmed_minutes := v_working_minutes + v_approved_duty_minutes;

    -- Update session record
    UPDATE attendance_sessions
    SET active_status = 'checked_out',
        check_out_time = v_now,
        check_out_latitude = p_latitude,
        check_out_longitude = p_longitude,
        check_out_distance_meters = v_distance,
        office_working_minutes = v_working_minutes,
        actual_break_minutes = v_actual_break_minutes,
        approved_official_work_minutes = v_approved_duty_minutes,
        pending_official_work_minutes = v_pending_duty_minutes,
        confirmed_working_minutes = v_confirmed_minutes,
        is_finalized = TRUE,
        updated_at = v_now
    WHERE id = v_session.id;

    -- Log Check Out Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual,
        duration_seconds,
        metadata
    ) VALUES (
        v_session.id,
        p_employee_id,
        'check_out',
        v_now,
        TRUE,
        EXTRACT(EPOCH FROM (v_now - v_session.check_in_time))::INT,
        jsonb_build_object(
            'confirmed_working_minutes', v_confirmed_minutes,
            'actual_break_minutes', v_actual_break_minutes,
            'check_out_lat', p_latitude,
            'check_out_lng', p_longitude
        )
    );

    SELECT to_jsonb(s.*) INTO v_result FROM attendance_sessions s WHERE s.id = v_session.id;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. RPC: Start Tea Break (Manual)
CREATE OR REPLACE FUNCTION rpc_start_tea_break(
    p_employee_id UUID,
    p_is_automatic BOOLEAN DEFAULT FALSE
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_now TIMESTAMPTZ := NOW();
    v_today DATE := CURRENT_DATE;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND active_status = 'working';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Cannot start break: Employee is not currently in working status.';
    END IF;

    -- Close active working interval
    UPDATE attendance_intervals
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60
    WHERE session_id = v_session.id AND end_time IS NULL;

    -- Start Break interval
    INSERT INTO attendance_intervals (
        session_id,
        employee_id,
        interval_type,
        start_time,
        is_automatic,
        approval_status
    ) VALUES (
        v_session.id,
        p_employee_id,
        CASE WHEN p_is_automatic THEN 'automatic_break'::interval_type ELSE 'tea_break'::interval_type END,
        v_now,
        p_is_automatic,
        'not_applicable'
    );

    -- Update session status
    UPDATE attendance_sessions
    SET active_status = 'on_break',
        updated_at = v_now
    WHERE id = v_session.id;

    -- Log Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual
    ) VALUES (
        v_session.id,
        p_employee_id,
        CASE WHEN p_is_automatic THEN 'automatic_break_started'::event_type_enum ELSE 'tea_break_started'::event_type_enum END,
        v_now,
        NOT p_is_automatic
    );

    RETURN jsonb_build_object('success', TRUE, 'active_status', 'on_break', 'start_time', v_now);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4. RPC: End Tea Break (Manual requires GPS validation inside office)
CREATE OR REPLACE FUNCTION rpc_end_tea_break(
    p_employee_id UUID,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION,
    p_is_automatic BOOLEAN DEFAULT FALSE
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_office offices%ROWTYPE;
    v_distance DOUBLE PRECISION;
    v_now TIMESTAMPTZ := NOW();
    v_today DATE := CURRENT_DATE;
    v_break_duration INT;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND active_status = 'on_break';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No active break found to end.';
    END IF;

    -- Verify employee is back inside office radius
    SELECT * INTO v_office FROM offices WHERE id = v_session.office_id;
    v_distance := calculate_haversine_meters(p_latitude, p_longitude, v_office.latitude, v_office.longitude);

    IF v_distance > v_office.radius_meters THEN
        RAISE EXCEPTION 'You cannot end break: You are still outside your office attendance area (% m away).',
            ROUND(v_distance::NUMERIC, 1);
    END IF;

    -- Close open break interval
    UPDATE attendance_intervals
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60
    WHERE session_id = v_session.id AND end_time IS NULL;

    -- Resume Working interval
    INSERT INTO attendance_intervals (
        session_id,
        employee_id,
        interval_type,
        start_time,
        is_automatic,
        approval_status
    ) VALUES (
        v_session.id,
        p_employee_id,
        'working',
        v_now,
        FALSE,
        'not_applicable'
    );

    -- Update session status
    UPDATE attendance_sessions
    SET active_status = 'working',
        updated_at = v_now
    WHERE id = v_session.id;

    -- Log Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual
    ) VALUES (
        v_session.id,
        p_employee_id,
        'break_ended',
        v_now,
        NOT p_is_automatic
    );

    RETURN jsonb_build_object('success', TRUE, 'active_status', 'working');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 5. RPC: Start Official Office Work
CREATE OR REPLACE FUNCTION rpc_start_office_work(
    p_employee_id UUID,
    p_reason TEXT,
    p_destination VARCHAR(255),
    p_expected_return_time TIME,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_duty_id UUID;
    v_now TIMESTAMPTZ := NOW();
    v_today DATE := CURRENT_DATE;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    IF TRIM(COALESCE(p_reason, '')) = '' THEN
        RAISE EXCEPTION 'Reason for Office Work is mandatory and cannot be empty.';
    END IF;

    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND active_status = 'working';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Cannot start office work: Employee must be in working status.';
    END IF;

    -- Close current working interval
    UPDATE attendance_intervals
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60
    WHERE session_id = v_session.id AND end_time IS NULL;

    -- Insert Official Duty Request
    INSERT INTO official_duty_requests (
        employee_id,
        office_id,
        attendance_date,
        reason,
        destination,
        expected_return_time,
        start_time,
        evidence_latitude,
        evidence_longitude,
        approval_status
    ) VALUES (
        p_employee_id,
        v_session.office_id,
        v_today,
        p_reason,
        p_destination,
        p_expected_return_time,
        v_now,
        p_latitude,
        p_longitude,
        'pending'
    ) RETURNING id INTO v_duty_id;

    -- Insert Official Work Interval
    INSERT INTO attendance_intervals (
        session_id,
        employee_id,
        interval_type,
        start_time,
        is_automatic,
        approval_status,
        notes
    ) VALUES (
        v_session.id,
        p_employee_id,
        'official_work',
        v_now,
        FALSE,
        'pending',
        p_reason
    );

    -- Update session status
    UPDATE attendance_sessions
    SET active_status = 'on_official_work',
        updated_at = v_now
    WHERE id = v_session.id;

    -- Log Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual,
        approval_status,
        metadata
    ) VALUES (
        v_session.id,
        p_employee_id,
        'office_work_started',
        v_now,
        TRUE,
        'pending',
        jsonb_build_object('duty_id', v_duty_id, 'reason', p_reason)
    );

    RETURN jsonb_build_object(
        'success', TRUE,
        'duty_id', v_duty_id,
        'active_status', 'on_official_work',
        'start_time', v_now
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 6. RPC: End Official Office Work
CREATE OR REPLACE FUNCTION rpc_end_office_work(
    p_employee_id UUID,
    p_latitude DOUBLE PRECISION,
    p_longitude DOUBLE PRECISION
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_office offices%ROWTYPE;
    v_distance DOUBLE PRECISION := NULL;
    v_now TIMESTAMPTZ := NOW();
    v_today DATE := CURRENT_DATE;
    v_duty_duration INT;
    v_next_status session_status_type;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND active_status = 'on_official_work';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No active official work session found to end.';
    END IF;

    -- Close official work interval
    UPDATE attendance_intervals
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60
    WHERE session_id = v_session.id AND end_time IS NULL;

    -- Close active official duty request
    UPDATE official_duty_requests
    SET end_time = v_now,
        duration_minutes = EXTRACT(EPOCH FROM (v_now - start_time)) / 60,
        updated_at = v_now
    WHERE employee_id = p_employee_id AND attendance_date = v_today AND end_time IS NULL;

    -- Check if employee is back inside office
    SELECT * INTO v_office FROM offices WHERE id = v_session.office_id;
    IF p_latitude IS NOT NULL AND p_longitude IS NOT NULL THEN
        v_distance := calculate_haversine_meters(p_latitude, p_longitude, v_office.latitude, v_office.longitude);
    END IF;

    IF v_distance IS NOT NULL AND v_distance <= v_office.radius_meters THEN
        -- Inside office -> resume normal Working
        v_next_status := 'working';
        INSERT INTO attendance_intervals (
            session_id,
            employee_id,
            interval_type,
            start_time,
            is_automatic,
            approval_status
        ) VALUES (
            v_session.id,
            p_employee_id,
            'working',
            v_now,
            FALSE,
            'not_applicable'
        );
    ELSE
        -- Outside office -> switch to break so non-office time is not falsely counted as official work
        v_next_status := 'on_break';
        INSERT INTO attendance_intervals (
            session_id,
            employee_id,
            interval_type,
            start_time,
            is_automatic,
            approval_status
        ) VALUES (
            v_session.id,
            p_employee_id,
            'tea_break',
            v_now,
            TRUE,
            'not_applicable'
        );
    END IF;

    UPDATE attendance_sessions
    SET active_status = v_next_status,
        updated_at = v_now
    WHERE id = v_session.id;

    -- Log Event
    INSERT INTO attendance_events (
        session_id,
        employee_id,
        event_type,
        timestamp,
        is_manual
    ) VALUES (
        v_session.id,
        p_employee_id,
        'office_work_ended',
        v_now,
        TRUE
    );

    RETURN jsonb_build_object(
        'success', TRUE,
        'active_status', v_next_status,
        'inside_office', (v_distance IS NOT NULL AND v_distance <= v_office.radius_meters)
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 7. RPC: Submit Leave Request
CREATE OR REPLACE FUNCTION rpc_submit_leave_request(
    p_employee_id UUID,
    p_start_date DATE,
    p_end_date DATE,
    p_reason TEXT
)
RETURNS JSONB AS $$
DECLARE
    v_office_id UUID;
    v_leave_id UUID;
    v_existing_leave INT;
BEGIN
    IF auth.uid() IS NOT NULL AND auth.uid() != p_employee_id THEN
        RAISE EXCEPTION 'Unauthorized.';
    END IF;

    IF p_end_date < p_start_date THEN
        RAISE EXCEPTION 'Leave end date cannot be earlier than start date.';
    END IF;

    IF TRIM(COALESCE(p_reason, '')) = '' THEN
        RAISE EXCEPTION 'Reason for leave is mandatory.';
    END IF;

    -- Check for overlapping pending or approved leave requests
    SELECT COUNT(*) INTO v_existing_leave FROM leave_requests
    WHERE employee_id = p_employee_id
      AND status IN ('pending', 'approved')
      AND NOT (end_date < p_start_date OR start_date > p_end_date);

    IF v_existing_leave > 0 THEN
        RAISE EXCEPTION 'You already have an existing or pending leave request overlapping with the selected dates.';
    END IF;

    SELECT office_id INTO v_office_id FROM employees WHERE id = p_employee_id;

    INSERT INTO leave_requests (
        employee_id,
        office_id,
        start_date,
        end_date,
        reason,
        status
    ) VALUES (
        p_employee_id,
        v_office_id,
        p_start_date,
        p_end_date,
        p_reason,
        'pending'
    ) RETURNING id INTO v_leave_id;

    RETURN jsonb_build_object('success', TRUE, 'leave_id', v_leave_id, 'status', 'pending');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8. RPC: Get Daily Attendance Summary
CREATE OR REPLACE FUNCTION rpc_get_daily_summary(
    p_employee_id UUID,
    p_date DATE
)
RETURNS JSONB AS $$
DECLARE
    v_session attendance_sessions%ROWTYPE;
    v_intervals JSONB;
    v_events JSONB;
    v_result JSONB;
BEGIN
    SELECT * INTO v_session FROM attendance_sessions
    WHERE employee_id = p_employee_id AND attendance_date = p_date;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('status', 'not_found');
    END IF;

    SELECT jsonb_agg(to_jsonb(i.*)) INTO v_intervals
    FROM attendance_intervals i WHERE i.session_id = v_session.id
    ORDER BY i.start_time ASC;

    SELECT jsonb_agg(to_jsonb(e.*)) INTO v_events
    FROM attendance_events e WHERE e.session_id = v_session.id
    ORDER BY e.timestamp ASC;

    v_result := to_jsonb(v_session) || jsonb_build_object(
        'intervals', COALESCE(v_intervals, '[]'::jsonb),
        'events', COALESCE(v_events, '[]'::jsonb)
    );

    RETURN v_result;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

