-- =====================================================================
-- College of Nursing Room Booking System - Migration v9.0
-- Adds: Booking Approval Workflow + Hospitality Notes for All Actions
-- IMPORTANT: This migration is ADDITIVE and BACKWARD-COMPATIBLE
-- Existing rooms keep auto-approve. Existing bookings keep their status.
-- Run this in Supabase SQL Editor (with admin/service role privileges).
-- =====================================================================

BEGIN;

-- =====================================================================
-- 0. DEFENSIVE: Drop ALL signatures of functions we'll redefine
-- This handles the case where existing functions have different signatures
-- (e.g., different default values, different parameter types).
-- IF EXISTS makes these safe to run on a fresh DB too.
-- =====================================================================
DO $$
DECLARE
    fn record;
    fn_names text[] := ARRAY[
        'create_booking',
        'update_hospitality_status',
        'get_calendar_bookings',
        'approve_booking',
        'reject_booking',
        'get_pending_approvals',
        'get_hospitality_analytics',
        'get_public_calendar',
        'get_public_rooms'
    ];
    fn_name text;
BEGIN
    FOREACH fn_name IN ARRAY fn_names LOOP
        FOR fn IN
            SELECT oid::regprocedure::text AS sig
            FROM pg_proc
            WHERE proname = fn_name
              AND pronamespace = 'public'::regnamespace
        LOOP
            EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.sig || ' CASCADE';
            RAISE NOTICE 'Dropped: %', fn.sig;
        END LOOP;
    END LOOP;
END $$;

-- =====================================================================
-- 1. ADD NEW COLUMNS TO ROOMS (room-level approval requirement)
-- =====================================================================
ALTER TABLE public.rooms
    ADD COLUMN IF NOT EXISTS requires_approval BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN public.rooms.requires_approval IS
'When true, bookings for this room start as pending and must be approved by admin/manager.
Default false = auto-approve (preserves existing room behavior).';

-- =====================================================================
-- 2. ADD NEW COLUMNS TO BOOKINGS (approval workflow)
-- =====================================================================
ALTER TABLE public.bookings
    ADD COLUMN IF NOT EXISTS approval_notes TEXT DEFAULT '',
    ADD COLUMN IF NOT EXISTS approved_by UUID REFERENCES public.profiles(id),
    ADD COLUMN IF NOT EXISTS approved_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS rejected_by UUID REFERENCES public.profiles(id),
    ADD COLUMN IF NOT EXISTS rejected_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS rejection_reason TEXT DEFAULT '',
    ADD COLUMN IF NOT EXISTS hospitality_delivery_notes TEXT DEFAULT '',
    ADD COLUMN IF NOT EXISTS hospitality_approval_notes TEXT DEFAULT '';

COMMENT ON COLUMN public.bookings.approval_notes IS 'Optional notes from admin when approving a booking';
COMMENT ON COLUMN public.bookings.rejection_reason IS 'Reason given when a booking is rejected';
COMMENT ON COLUMN public.bookings.hospitality_delivery_notes IS 'Notes from host when marking hospitality as delivered';
COMMENT ON COLUMN public.bookings.hospitality_approval_notes IS 'Notes from admin when approving hospitality (separate from rejection)';

-- =====================================================================
-- 3. UPDATE BOOKING STATUS CHECK CONSTRAINT (add 'pending' and 'rejected')
-- =====================================================================
ALTER TABLE public.bookings DROP CONSTRAINT IF EXISTS bookings_status_check;
ALTER TABLE public.bookings ADD CONSTRAINT bookings_status_check
    CHECK (status = ANY (ARRAY['pending'::text, 'confirmed'::text, 'cancelled'::text, 'completed'::text, 'extended'::text, 'rejected'::text]));

-- =====================================================================
-- 4. INDEXES (for fast filtering of pending approvals)
-- =====================================================================
CREATE INDEX IF NOT EXISTS idx_bookings_status_date ON public.bookings(status, booking_date);
CREATE INDEX IF NOT EXISTS idx_bookings_pending ON public.bookings(status) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_rooms_requires_approval ON public.rooms(requires_approval) WHERE requires_approval = true;

-- =====================================================================
-- 5. UPDATE create_booking RPC TO HANDLE APPROVAL
-- =====================================================================
-- Drop existing function first (CREATE OR REPLACE cannot change return type)
DROP FUNCTION IF EXISTS public.create_booking(uuid, text, text, date, time, time, integer, text, boolean, text, text, date);
DROP FUNCTION IF EXISTS public.create_booking(uuid, text, text, date, time without time zone, time without time zone, integer, text, boolean, text, text, date);

CREATE OR REPLACE FUNCTION public.create_booking(
    p_room_id UUID,
    p_title TEXT,
    p_description TEXT DEFAULT '',
    p_booking_date DATE DEFAULT CURRENT_DATE,
    p_start_time TIME DEFAULT '08:00',
    p_end_time TIME DEFAULT '09:00',
    p_attendees_count INTEGER DEFAULT 1,
    p_notes TEXT DEFAULT '',
    p_hospitality_requested BOOLEAN DEFAULT false,
    p_hospitality_details TEXT DEFAULT '',
    p_recurrence_type TEXT DEFAULT 'none',
    p_recurrence_end_date DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking_id UUID;
    v_recurrence_group UUID;
    v_room RECORD;
    v_initial_status TEXT;
    v_current_date DATE;
    v_inserted INT := 0;
    v_skipped INT := 0;
    v_dates DATE[];
    v_max_dates INT := 365;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    -- Validate room exists and is active
    SELECT * INTO v_room FROM public.rooms WHERE id = p_room_id AND is_active = true;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Room not found or inactive');
    END IF;

    -- Validate hospitality is allowed for this room
    IF p_hospitality_requested AND NOT v_room.hospitality_enabled THEN
        RETURN jsonb_build_object('success', false, 'message', 'Hospitality is not available for this room');
    END IF;

    -- Determine initial status based on room.requires_approval
    IF v_room.requires_approval THEN
        v_initial_status := 'pending';
    ELSE
        v_initial_status := 'confirmed';
    END IF;

    -- Validate times
    IF p_start_time >= p_end_time THEN
        RETURN jsonb_build_object('success', false, 'message', 'End time must be after start time');
    END IF;

    -- Build dates list
    IF p_recurrence_type = 'none' OR p_recurrence_end_date IS NULL THEN
        v_dates := ARRAY[p_booking_date];
    ELSE
        v_recurrence_group := uuid_generate_v4();
        v_current_date := p_booking_date;
        WHILE v_current_date <= p_recurrence_end_date AND array_length(v_dates, 1) < v_max_dates LOOP
            v_dates := array_append(v_dates, v_current_date);
            CASE p_recurrence_type
                WHEN 'daily' THEN v_current_date := v_current_date + INTERVAL '1 day';
                WHEN 'weekly' THEN v_current_date := v_current_date + INTERVAL '7 days';
                WHEN 'biweekly' THEN v_current_date := v_current_date + INTERVAL '14 days';
                WHEN 'monthly' THEN v_current_date := v_current_date + INTERVAL '1 month';
                ELSE EXIT;
            END CASE;
        END LOOP;
    END IF;

    -- Insert each date, skip if conflict (only check confirmed/pending for conflict)
    FOREACH v_current_date IN ARRAY v_dates LOOP
        -- Check overlap (cancelled/rejected/completed don't block)
        IF EXISTS (
            SELECT 1 FROM public.bookings
            WHERE room_id = p_room_id
              AND booking_date = v_current_date
              AND status IN ('confirmed', 'pending', 'extended')
              AND ((start_time < p_end_time AND end_time > p_start_time))
        ) THEN
            v_skipped := v_skipped + 1;
            CONTINUE;
        END IF;

        INSERT INTO public.bookings (
            room_id, user_id, title, description, booking_date,
            start_time, end_time, status, attendees_count, notes,
            hospitality_requested, hospitality_details, hospitality_status,
            recurrence_type, recurrence_end_date, recurrence_group_id
        ) VALUES (
            p_room_id, v_user_id, p_title, p_description, v_current_date,
            p_start_time, p_end_time, v_initial_status, p_attendees_count, p_notes,
            p_hospitality_requested, p_hospitality_details,
            CASE WHEN p_hospitality_requested THEN 'pending' ELSE 'none' END,
            p_recurrence_type, p_recurrence_end_date, v_recurrence_group
        ) RETURNING id INTO v_booking_id;

        v_inserted := v_inserted + 1;
    END LOOP;

    -- Activity log
    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'create_booking', 'booking', v_booking_id, jsonb_build_object(
        'title', p_title, 'room_id', p_room_id, 'inserted', v_inserted,
        'skipped', v_skipped, 'status', v_initial_status,
        'requires_approval', v_room.requires_approval
    ));

    IF v_inserted = 0 THEN
        RETURN jsonb_build_object('success', false, 'message', 'All slots conflict with existing bookings');
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'booking_id', v_booking_id,
        'inserted', v_inserted,
        'skipped', v_skipped,
        'status', v_initial_status,
        'requires_approval', v_room.requires_approval,
        'message', CASE
            WHEN v_room.requires_approval THEN
                'Booking submitted for approval' ||
                CASE WHEN v_inserted > 1 THEN ' (' || v_inserted || ' occurrences)' ELSE '' END ||
                CASE WHEN v_skipped > 0 THEN '. ' || v_skipped || ' skipped due to conflicts.' ELSE '' END
            ELSE
                'Booking confirmed' ||
                CASE WHEN v_inserted > 1 THEN ' (' || v_inserted || ' occurrences)' ELSE '' END ||
                CASE WHEN v_skipped > 0 THEN '. ' || v_skipped || ' skipped due to conflicts.' ELSE '' END
        END
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_booking TO authenticated;

-- =====================================================================
-- 6. NEW RPC: approve_booking (admin/manager only)
-- =====================================================================
DROP FUNCTION IF EXISTS public.approve_booking(uuid, text);

CREATE OR REPLACE FUNCTION public.approve_booking(
    p_booking_id UUID,
    p_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    v_booking RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    -- Check role: only admin/manager can approve
    SELECT role INTO v_role FROM public.profiles WHERE id = v_user_id;
    IF v_role NOT IN ('admin', 'manager') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Only admins and managers can approve bookings');
    END IF;

    -- Fetch booking
    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF v_booking.status <> 'pending' THEN
        RETURN jsonb_build_object('success', false, 'message', 'Only pending bookings can be approved');
    END IF;

    -- Re-check conflict before approving (a confirmed conflict could have appeared)
    IF EXISTS (
        SELECT 1 FROM public.bookings
        WHERE room_id = v_booking.room_id
          AND booking_date = v_booking.booking_date
          AND id <> p_booking_id
          AND status IN ('confirmed', 'extended')
          AND ((start_time < v_booking.end_time AND end_time > v_booking.start_time))
    ) THEN
        RETURN jsonb_build_object('success', false, 'message', 'Conflict: another booking has been confirmed in this slot');
    END IF;

    UPDATE public.bookings
    SET status = 'confirmed',
        approved_by = v_user_id,
        approved_at = NOW(),
        approval_notes = COALESCE(p_notes, ''),
        updated_at = NOW()
    WHERE id = p_booking_id;

    -- Notify the booker
    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Booking Approved',
        'Your booking "' || v_booking.title || '" has been approved.' ||
        CASE WHEN p_notes <> '' THEN ' Note: ' || p_notes ELSE '' END,
        'success',
        'my-bookings.html',
        jsonb_build_object('booking_id', p_booking_id, 'action', 'approved')
    );

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'approve_booking', 'booking', p_booking_id, jsonb_build_object('notes', p_notes));

    RETURN jsonb_build_object('success', true, 'message', 'Booking approved successfully');
END;
$$;

GRANT EXECUTE ON FUNCTION public.approve_booking TO authenticated;

-- =====================================================================
-- 7. NEW RPC: reject_booking (admin/manager only)
-- =====================================================================
DROP FUNCTION IF EXISTS public.reject_booking(uuid, text);

CREATE OR REPLACE FUNCTION public.reject_booking(
    p_booking_id UUID,
    p_reason TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    v_booking RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    SELECT role INTO v_role FROM public.profiles WHERE id = v_user_id;
    IF v_role NOT IN ('admin', 'manager') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Only admins and managers can reject bookings');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF v_booking.status <> 'pending' THEN
        RETURN jsonb_build_object('success', false, 'message', 'Only pending bookings can be rejected');
    END IF;

    UPDATE public.bookings
    SET status = 'rejected',
        rejected_by = v_user_id,
        rejected_at = NOW(),
        rejection_reason = COALESCE(p_reason, ''),
        updated_at = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Booking Rejected',
        'Your booking "' || v_booking.title || '" has been rejected.' ||
        CASE WHEN p_reason <> '' THEN ' Reason: ' || p_reason ELSE '' END,
        'error',
        'my-bookings.html',
        jsonb_build_object('booking_id', p_booking_id, 'action', 'rejected')
    );

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'reject_booking', 'booking', p_booking_id, jsonb_build_object('reason', p_reason));

    RETURN jsonb_build_object('success', true, 'message', 'Booking rejected');
END;
$$;

GRANT EXECUTE ON FUNCTION public.reject_booking TO authenticated;

-- =====================================================================
-- 8. UPDATE update_hospitality_status TO STORE NOTES SEPARATELY
-- (notes for approve, notes for deliver — distinct from rejection_notes)
-- =====================================================================
DROP FUNCTION IF EXISTS public.update_hospitality_status(uuid, text, text);

CREATE OR REPLACE FUNCTION public.update_hospitality_status(
    p_booking_id UUID,
    p_status TEXT,
    p_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_role TEXT;
    v_booking RECORD;
    v_can BOOLEAN := false;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    SELECT role INTO v_role FROM public.profiles WHERE id = v_user_id;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF NOT v_booking.hospitality_requested THEN
        RETURN jsonb_build_object('success', false, 'message', 'No hospitality on this booking');
    END IF;

    -- Permission gate
    IF p_status IN ('approved', 'rejected') AND v_role IN ('admin', 'manager') THEN
        v_can := true;
    ELSIF p_status = 'delivered' AND v_role IN ('host', 'admin') THEN
        v_can := true;
    ELSIF p_status = 'cancelled' AND (v_user_id = v_booking.user_id OR v_role IN ('admin', 'manager')) THEN
        v_can := true;
    END IF;

    IF NOT v_can THEN
        RETURN jsonb_build_object('success', false, 'message', 'No permission for this action');
    END IF;

    -- Status flow validation
    IF p_status = 'approved' AND v_booking.hospitality_status NOT IN ('pending') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only approve pending hospitality');
    END IF;
    IF p_status = 'rejected' AND v_booking.hospitality_status NOT IN ('pending') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only reject pending hospitality');
    END IF;
    IF p_status = 'delivered' AND v_booking.hospitality_status NOT IN ('approved') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only deliver approved hospitality');
    END IF;

    -- Apply update with notes routed to the right column
    UPDATE public.bookings
    SET hospitality_status = p_status,
        hospitality_handled_by = v_user_id,
        hospitality_handled_at = NOW(),
        hospitality_notes = CASE
            WHEN p_status = 'rejected' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_notes, '')
        END,
        hospitality_approval_notes = CASE
            WHEN p_status = 'approved' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_approval_notes, '')
        END,
        hospitality_delivery_notes = CASE
            WHEN p_status = 'delivered' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_delivery_notes, '')
        END,
        updated_at = NOW()
    WHERE id = p_booking_id;

    -- Notify booker
    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Hospitality ' || INITCAP(p_status),
        'Hospitality for "' || v_booking.title || '" has been ' || p_status || '.' ||
        CASE WHEN COALESCE(p_notes, '') <> '' THEN ' Notes: ' || p_notes ELSE '' END,
        CASE WHEN p_status IN ('approved', 'delivered') THEN 'success'
             WHEN p_status = 'rejected' THEN 'error'
             ELSE 'info' END,
        'my-hospitality.html',
        jsonb_build_object('booking_id', p_booking_id, 'hospitality_status', p_status)
    );

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'hospitality_' || p_status, 'booking', p_booking_id,
            jsonb_build_object('notes', p_notes));

    RETURN jsonb_build_object('success', true, 'message', 'Hospitality ' || p_status || ' successfully');
END;
$$;

GRANT EXECUTE ON FUNCTION public.update_hospitality_status TO authenticated;

-- =====================================================================
-- 9. UPDATE get_calendar_bookings TO INCLUDE ROOM IMAGES & MORE DATA
-- =====================================================================
-- Return type changed (added columns), so we must DROP first
DROP FUNCTION IF EXISTS public.get_calendar_bookings(date, date, uuid);

CREATE OR REPLACE FUNCTION public.get_calendar_bookings(
    p_from_date DATE,
    p_to_date DATE,
    p_room_id UUID DEFAULT NULL
)
RETURNS TABLE (
    id UUID,
    title TEXT,
    description TEXT,
    booking_date DATE,
    start_time TIME,
    end_time TIME,
    status TEXT,
    room_id UUID,
    room_name TEXT,
    room_color TEXT,
    room_location TEXT,
    room_image_url TEXT,
    room_capacity INT,
    user_id UUID,
    booker_name TEXT,
    booker_email TEXT,
    user_name TEXT,
    attendees_count INT,
    hospitality_requested BOOLEAN,
    hospitality_status TEXT,
    requires_approval BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT
        b.id, b.title, b.description, b.booking_date,
        b.start_time, b.end_time, b.status,
        r.id, r.name, r.color, r.location, r.image_url, r.capacity,
        b.user_id, p.full_name, p.email, p.full_name,
        b.attendees_count, b.hospitality_requested, b.hospitality_status,
        r.requires_approval
    FROM public.bookings b
    INNER JOIN public.rooms r ON r.id = b.room_id
    LEFT JOIN public.profiles p ON p.id = b.user_id
    WHERE b.booking_date BETWEEN p_from_date AND p_to_date
      AND b.status NOT IN ('cancelled', 'rejected')
      AND (p_room_id IS NULL OR b.room_id = p_room_id)
      AND r.is_active = true
    ORDER BY b.booking_date, b.start_time;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_calendar_bookings TO authenticated, anon;

-- =====================================================================
-- 10. PUBLIC CALENDAR RPC (for unauthenticated visitors)
-- Returns minimal info (no booker emails) for privacy
-- =====================================================================
DROP FUNCTION IF EXISTS public.get_public_calendar(date, date, uuid);

CREATE OR REPLACE FUNCTION public.get_public_calendar(
    p_from_date DATE,
    p_to_date DATE,
    p_room_id UUID DEFAULT NULL
)
RETURNS TABLE (
    id UUID,
    title TEXT,
    booking_date DATE,
    start_time TIME,
    end_time TIME,
    status TEXT,
    room_id UUID,
    room_name TEXT,
    room_color TEXT,
    room_location TEXT,
    room_image_url TEXT,
    room_capacity INT,
    booker_name TEXT,
    attendees_count INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT
        b.id, b.title, b.booking_date,
        b.start_time, b.end_time, b.status,
        r.id, r.name, r.color, r.location, r.image_url, r.capacity,
        p.full_name, b.attendees_count
    FROM public.bookings b
    INNER JOIN public.rooms r ON r.id = b.room_id
    LEFT JOIN public.profiles p ON p.id = b.user_id
    WHERE b.booking_date BETWEEN p_from_date AND p_to_date
      AND b.status = 'confirmed'
      AND (p_room_id IS NULL OR b.room_id = p_room_id)
      AND r.is_active = true
    ORDER BY b.booking_date, b.start_time;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_public_calendar TO authenticated, anon;

-- =====================================================================
-- 11. PUBLIC ROOMS LIST (for visitors to browse)
-- =====================================================================
DROP FUNCTION IF EXISTS public.get_public_rooms();

CREATE OR REPLACE FUNCTION public.get_public_rooms()
RETURNS TABLE (
    id UUID,
    name TEXT,
    location TEXT,
    building TEXT,
    floor_number TEXT,
    capacity INT,
    description TEXT,
    image_url TEXT,
    color TEXT,
    requires_approval BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT r.id, r.name, r.location, r.building, r.floor_number,
           r.capacity, r.description, r.image_url, r.color, r.requires_approval
    FROM public.rooms r
    WHERE r.is_active = true
    ORDER BY r.name;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_public_rooms TO authenticated, anon;

-- =====================================================================
-- 12. PENDING APPROVALS RPC (admin/manager view)
-- =====================================================================
DROP FUNCTION IF EXISTS public.get_pending_approvals();

CREATE OR REPLACE FUNCTION public.get_pending_approvals()
RETURNS TABLE (
    id UUID,
    title TEXT,
    description TEXT,
    booking_date DATE,
    start_time TIME,
    end_time TIME,
    attendees_count INT,
    notes TEXT,
    hospitality_requested BOOLEAN,
    hospitality_details TEXT,
    created_at TIMESTAMPTZ,
    room_id UUID,
    room_name TEXT,
    room_location TEXT,
    room_color TEXT,
    room_image_url TEXT,
    user_id UUID,
    booker_name TEXT,
    booker_email TEXT,
    booker_department TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
BEGIN
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    IF v_role NOT IN ('admin', 'manager') THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT b.id, b.title, b.description, b.booking_date, b.start_time, b.end_time,
           b.attendees_count, b.notes, b.hospitality_requested, b.hospitality_details,
           b.created_at,
           r.id, r.name, r.location, r.color, r.image_url,
           p.id, p.full_name, p.email, p.department
    FROM public.bookings b
    INNER JOIN public.rooms r ON r.id = b.room_id
    LEFT JOIN public.profiles p ON p.id = b.user_id
    WHERE b.status = 'pending'
    ORDER BY b.booking_date, b.start_time;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_pending_approvals TO authenticated;

-- =====================================================================
-- 13. HOSPITALITY ANALYTICS RPC (admin/manager view)
-- =====================================================================
DROP FUNCTION IF EXISTS public.get_hospitality_analytics(date, date);

CREATE OR REPLACE FUNCTION public.get_hospitality_analytics(
    p_from_date DATE,
    p_to_date DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
    v_total INT;
    v_approved INT;
    v_rejected INT;
    v_delivered INT;
    v_pending INT;
    v_top_requesters JSONB;
    v_top_rooms JSONB;
    v_by_status JSONB;
    v_by_day JSONB;
    v_avg_response_hours NUMERIC;
    v_approval_rate NUMERIC;
    v_delivery_rate NUMERIC;
    v_insights JSONB := '[]'::jsonb;
BEGIN
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    IF v_role NOT IN ('admin', 'manager') THEN
        RETURN jsonb_build_object('success', false, 'message', 'No permission');
    END IF;

    -- Totals
    SELECT
        COUNT(*) FILTER (WHERE hospitality_requested),
        COUNT(*) FILTER (WHERE hospitality_status = 'approved'),
        COUNT(*) FILTER (WHERE hospitality_status = 'rejected'),
        COUNT(*) FILTER (WHERE hospitality_status = 'delivered'),
        COUNT(*) FILTER (WHERE hospitality_status = 'pending')
    INTO v_total, v_approved, v_rejected, v_delivered, v_pending
    FROM public.bookings
    WHERE booking_date BETWEEN p_from_date AND p_to_date
      AND hospitality_requested = true;

    -- Top requesters
    SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb) INTO v_top_requesters
    FROM (
        SELECT p.id, p.full_name, p.email, p.department, COUNT(*) as count,
               COUNT(*) FILTER (WHERE b.hospitality_status = 'delivered') as delivered_count,
               COUNT(*) FILTER (WHERE b.hospitality_status = 'rejected') as rejected_count
        FROM public.bookings b
        INNER JOIN public.profiles p ON p.id = b.user_id
        WHERE b.hospitality_requested = true
          AND b.booking_date BETWEEN p_from_date AND p_to_date
        GROUP BY p.id, p.full_name, p.email, p.department
        ORDER BY count DESC
        LIMIT 10
    ) t;

    -- Top rooms with hospitality
    SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb) INTO v_top_rooms
    FROM (
        SELECT r.id, r.name, r.color, COUNT(*) as count
        FROM public.bookings b
        INNER JOIN public.rooms r ON r.id = b.room_id
        WHERE b.hospitality_requested = true
          AND b.booking_date BETWEEN p_from_date AND p_to_date
        GROUP BY r.id, r.name, r.color
        ORDER BY count DESC
        LIMIT 10
    ) t;

    -- By status
    SELECT jsonb_build_object(
        'pending', v_pending,
        'approved', v_approved,
        'rejected', v_rejected,
        'delivered', v_delivered
    ) INTO v_by_status;

    -- By day
    SELECT COALESCE(jsonb_agg(row_to_json(t) ORDER BY t.day), '[]'::jsonb) INTO v_by_day
    FROM (
        SELECT booking_date::text as day, COUNT(*) as count
        FROM public.bookings
        WHERE hospitality_requested = true
          AND booking_date BETWEEN p_from_date AND p_to_date
        GROUP BY booking_date
        ORDER BY booking_date
    ) t;

    -- Average response time
    SELECT EXTRACT(EPOCH FROM AVG(hospitality_handled_at - created_at)) / 3600
    INTO v_avg_response_hours
    FROM public.bookings
    WHERE hospitality_requested = true
      AND hospitality_handled_at IS NOT NULL
      AND booking_date BETWEEN p_from_date AND p_to_date;

    v_approval_rate := CASE WHEN v_total > 0 THEN ROUND((v_approved + v_delivered)::NUMERIC / v_total * 100, 1) ELSE 0 END;
    v_delivery_rate := CASE WHEN v_approved + v_delivered > 0 THEN ROUND(v_delivered::NUMERIC / (v_approved + v_delivered) * 100, 1) ELSE 0 END;

    -- Smart insights
    IF v_total = 0 THEN
        v_insights := v_insights || jsonb_build_object('icon', '📊', 'severity', 'info',
            'text', 'No hospitality requests in this period.');
    ELSE
        IF v_approval_rate >= 90 THEN
            v_insights := v_insights || jsonb_build_object('icon', '🎉', 'severity', 'low',
                'text', 'Excellent approval rate (' || v_approval_rate || '%) — most requests are being fulfilled.');
        ELSIF v_approval_rate < 50 THEN
            v_insights := v_insights || jsonb_build_object('icon', '⚠️', 'severity', 'high',
                'text', 'Low approval rate (' || v_approval_rate || '%) — review request quality or budget constraints.');
        END IF;

        IF v_pending > 5 THEN
            v_insights := v_insights || jsonb_build_object('icon', '⏰', 'severity', 'medium',
                'text', v_pending || ' hospitality requests are still pending. Consider reviewing them.');
        END IF;

        IF v_avg_response_hours IS NOT NULL AND v_avg_response_hours > 24 THEN
            v_insights := v_insights || jsonb_build_object('icon', '🐢', 'severity', 'medium',
                'text', 'Average response time is ' || ROUND(v_avg_response_hours, 1) || ' hours — consider faster decisions.');
        ELSIF v_avg_response_hours IS NOT NULL AND v_avg_response_hours < 4 THEN
            v_insights := v_insights || jsonb_build_object('icon', '⚡', 'severity', 'low',
                'text', 'Fast average response time: ' || ROUND(v_avg_response_hours, 1) || ' hours.');
        END IF;

        IF v_delivery_rate < 80 AND v_approved + v_delivered > 0 THEN
            v_insights := v_insights || jsonb_build_object('icon', '🚚', 'severity', 'medium',
                'text', 'Only ' || v_delivery_rate || '% of approved orders were delivered. Follow up with hosts.');
        END IF;
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'total', v_total,
        'approved', v_approved,
        'rejected', v_rejected,
        'delivered', v_delivered,
        'pending', v_pending,
        'approval_rate', v_approval_rate,
        'delivery_rate', v_delivery_rate,
        'avg_response_hours', ROUND(COALESCE(v_avg_response_hours, 0), 1),
        'top_requesters', v_top_requesters,
        'top_rooms', v_top_rooms,
        'by_status', v_by_status,
        'by_day', v_by_day,
        'insights', v_insights
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_hospitality_analytics TO authenticated;

-- =====================================================================
-- 14. RLS POLICIES — make sure pending bookings are visible to admins
-- =====================================================================

-- Allow authenticated users to view rooms (already works via RLS) — re-affirm
DO $$
BEGIN
    -- Make sure rooms are readable by anon for the public calendar
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'rooms'
          AND policyname = 'rooms_public_read'
    ) THEN
        EXECUTE 'CREATE POLICY rooms_public_read ON public.rooms FOR SELECT TO anon USING (is_active = true)';
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Skipping rooms RLS policy (may already exist or RLS not enabled)';
END $$;

-- =====================================================================
-- 15. BACKFILL: ensure all existing rooms have requires_approval = false
-- (NOT NULL DEFAULT false handles new rows; this catches NULLs if any exist)
-- =====================================================================
UPDATE public.rooms SET requires_approval = false WHERE requires_approval IS NULL;

-- =====================================================================
-- DONE — verify with these queries:
-- =====================================================================
-- SELECT name, requires_approval, hospitality_enabled FROM public.rooms;
-- SELECT status, COUNT(*) FROM public.bookings GROUP BY status;
-- SELECT proname FROM pg_proc WHERE proname IN ('approve_booking','reject_booking','get_pending_approvals','get_hospitality_analytics','get_public_calendar','get_public_rooms');

COMMIT;
