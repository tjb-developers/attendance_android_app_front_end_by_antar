-- ============================================================================
-- ATTENDANCE SYSTEM - SEED DATA & INITIAL SETUP
-- Migration: 20261120000004_seed_data.sql
-- ============================================================================

-- Insert Sample Office (Headquarters)
INSERT INTO offices (
    id,
    office_name,
    address,
    latitude,
    longitude,
    radius_meters,
    time_zone,
    working_days,
    standard_break_allowance_minutes,
    break_grace_period_minutes
) VALUES (
    'a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11',
    'Tech Tower Headquarters',
    'Plot 42, Innovation Cyber Park, Sector 5, Bangalore, Karnataka 560100',
    28.6139,  -- Can be adjusted to user's office or coordinates
    77.2090,
    100.0,
    'Asia/Kolkata',
    '[1, 2, 3, 4, 5]'::jsonb,
    60,
    15
) ON CONFLICT (id) DO NOTHING;

-- Insert Office Working Calendar (Monday to Friday = Working, Saturday & Sunday = Off)
INSERT INTO office_working_calendar (office_id, day_of_week, is_working_day)
VALUES 
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 1, TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 2, TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 3, TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 4, TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 5, TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 6, FALSE), -- Saturday Weekly Off
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 7, FALSE)  -- Sunday Weekly Off
ON CONFLICT (office_id, day_of_week) DO NOTHING;

-- Insert Sample Holidays for 2026
INSERT INTO holidays (office_id, holiday_date, title, description, is_recurring)
VALUES
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-01-01', 'New Year''s Day', 'Public Holiday', TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-01-26', 'Republic Day', 'National Holiday', TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-05-01', 'Labour Day', 'International Workers Day', TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-08-15', 'Independence Day', 'National Holiday', TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-10-02', 'Gandhi Jayanti', 'National Holiday', TRUE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-11-10', 'Diwali Festival', 'Public Holiday', FALSE),
    ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', '2026-12-25', 'Christmas Day', 'Public Holiday', TRUE)
ON CONFLICT DO NOTHING;

