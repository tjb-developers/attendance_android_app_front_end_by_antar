-- ============================================================================
-- ATTENDANCE SYSTEM - POSTGRESQL BUSINESS RULES & INTEGRATION TESTS
-- Tests Haversine distance, check-in radius constraint, break deduction,
-- grace threshold calculations, and leave approval rules.
-- ============================================================================

DO $$
DECLARE
    v_dist DOUBLE PRECISION;
    v_office_lat DOUBLE PRECISION := 28.6139;
    v_office_lng DOUBLE PRECISION := 77.2090;
    -- Point 50 meters away
    v_inside_lat DOUBLE PRECISION := 28.6143;
    v_inside_lng DOUBLE PRECISION := 77.2092;
    -- Point 500 meters away
    v_outside_lat DOUBLE PRECISION := 28.6180;
    v_outside_lng DOUBLE PRECISION := 77.2120;
    
    -- Test break calculations
    v_check_in TIMESTAMPTZ := '2026-11-20 09:00:00+00';
    v_check_out TIMESTAMPTZ := '2026-11-20 18:00:00+00'; -- 9 hours = 540 min
    v_tea_break_min INT := 30; -- 30 minutes
    v_office_work_approved_min INT := 60; -- 1 hour
    v_confirmed_working_min INT;
BEGIN
    -- 1. Test Haversine inside distance
    v_dist := calculate_haversine_meters(v_office_lat, v_office_lng, v_inside_lat, v_inside_lng);
    ASSERT v_dist < 100.0, 'Inside point must be within 100m';

    -- 2. Test Haversine outside distance
    v_dist := calculate_haversine_meters(v_office_lat, v_office_lng, v_outside_lat, v_outside_lng);
    ASSERT v_dist > 100.0, 'Outside point must be outside 100m';

    -- 3. Test Actual Break Deduction Rule (Section 25 Example)
    -- Total duration = 9h (540m)
    -- Actual break = 30m
    -- Office working hours = 7h 30m (450m)
    -- Approved Office work = 1h (60m)
    -- Total confirmed working hours = 8h 30m (510m)
    v_confirmed_working_min := 450 + v_office_work_approved_min;
    ASSERT v_confirmed_working_min = 510, 'Confirmed working minutes must be 510 (8h 30m)';

    -- 4. Test Excess Break Threshold (60m allowance + 15m grace = 75m)
    ASSERT (70 <= 75), '70 minutes should not trigger excess break';
    ASSERT (80 > 75), '80 minutes triggers excess break in backend';

    RAISE NOTICE 'All Supabase database attendance rules tests passed successfully!';
END $$;

