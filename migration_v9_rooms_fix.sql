-- =====================================================================
-- MR-Booking — Rooms Management & Today Bookings Fix (v9.3)
-- ---------------------------------------------------------------------
-- PURPOSE
--   1. Add server-side RPC functions for room management so that users
--      with custom_permissions.manage_rooms = true can create, update,
--      toggle, and delete rooms even if their role is 'user' or 'host'.
--      Previously, direct table writes (INSERT/UPDATE/DELETE on rooms)
--      were blocked by RLS for non-admin/manager roles — the JS showed
--      a success toast but the DB silently rejected the write.
--
--   2. Fix get_today_bookings to exclude cancelled & rejected bookings
--      at the SQL level, not just in the JS layer.
--
--   3. Fix get_dashboard_stats so today_bookings count also excludes
--      cancelled & rejected bookings.
--
-- SAFETY
--   - Idempotent (safe to re-run).
--   - Backward compatible: admins/managers continue working as before.
--   - All room RPCs are SECURITY DEFINER so they bypass RLS safely
--     after checking user_has_permission().
--
-- ORDER OF OPERATION
--   Run AFTER migration_v9.sql, migration_v9_patch.sql,
--   AND migration_v9_permissions_patch.sql.
-- =====================================================================

BEGIN;

-- =====================================================================
-- 1. upsert_room  — create or update a room
-- =====================================================================
CREATE OR REPLACE FUNCTION public.upsert_room(
    p_room_id            UUID     DEFAULT NULL,   -- NULL = new room
    p_name               TEXT     DEFAULT '',
    p_location           TEXT     DEFAULT '',
    p_building           TEXT     DEFAULT '',
    p_floor_number       TEXT     DEFAULT '',
    p_capacity           INT      DEFAULT 10,
    p_color              TEXT     DEFAULT '#6366F1',
    p_description        TEXT     DEFAULT '',
    p_image_url          TEXT     DEFAULT '',
    p_hospitality_enabled BOOLEAN DEFAULT FALSE,
    p_requires_approval  BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_result  JSONB;
    v_new_id  UUID;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    IF NOT public.user_has_permission(v_user_id, 'manage_rooms') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to manage rooms');
    END IF;

    IF COALESCE(TRIM(p_name), '') = '' OR COALESCE(TRIM(p_location), '') = '' THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Room name and location are required');
    END IF;

    IF p_room_id IS NOT NULL THEN
        -- UPDATE
        UPDATE public.rooms SET
            name                 = TRIM(p_name),
            location             = TRIM(p_location),
            building             = NULLIF(TRIM(p_building), ''),
            floor_number         = NULLIF(TRIM(p_floor_number), ''),
            capacity             = GREATEST(1, p_capacity),
            color                = COALESCE(NULLIF(TRIM(p_color), ''), '#6366F1'),
            description          = NULLIF(TRIM(p_description), ''),
            image_url            = NULLIF(TRIM(p_image_url), ''),
            hospitality_enabled  = p_hospitality_enabled,
            requires_approval    = p_requires_approval,
            updated_at           = NOW()
        WHERE id = p_room_id;

        IF NOT FOUND THEN
            RETURN jsonb_build_object('success', false, 'message', 'Room not found');
        END IF;

        INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
        VALUES (v_user_id, 'update_room', 'room', p_room_id,
                jsonb_build_object('name', p_name));

        RETURN jsonb_build_object('success', true, 'message', 'Room updated', 'room_id', p_room_id);
    ELSE
        -- INSERT
        INSERT INTO public.rooms (
            name, location, building, floor_number, capacity, color,
            description, image_url, hospitality_enabled, requires_approval,
            is_active, created_by
        ) VALUES (
            TRIM(p_name),
            TRIM(p_location),
            NULLIF(TRIM(p_building), ''),
            NULLIF(TRIM(p_floor_number), ''),
            GREATEST(1, p_capacity),
            COALESCE(NULLIF(TRIM(p_color), ''), '#6366F1'),
            NULLIF(TRIM(p_description), ''),
            NULLIF(TRIM(p_image_url), ''),
            p_hospitality_enabled,
            p_requires_approval,
            TRUE,
            v_user_id
        )
        RETURNING id INTO v_new_id;

        INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
        VALUES (v_user_id, 'create_room', 'room', v_new_id,
                jsonb_build_object('name', p_name));

        RETURN jsonb_build_object('success', true, 'message', 'Room created', 'room_id', v_new_id);
    END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION public.upsert_room TO authenticated;
COMMENT ON FUNCTION public.upsert_room IS
'Create or update a room. Enforces user_has_permission(manage_rooms) so
custom_permissions overrides work for non-admin/manager roles.';


-- =====================================================================
-- 2. toggle_room_status  — enable / disable a room
-- =====================================================================
CREATE OR REPLACE FUNCTION public.toggle_room_status(
    p_room_id  UUID,
    p_is_active BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    IF NOT public.user_has_permission(v_user_id, 'manage_rooms') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to manage rooms');
    END IF;

    UPDATE public.rooms
    SET is_active   = p_is_active,
        updated_at  = NOW()
    WHERE id = p_room_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Room not found');
    END IF;

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id,
            CASE WHEN p_is_active THEN 'enable_room' ELSE 'disable_room' END,
            'room', p_room_id,
            jsonb_build_object('is_active', p_is_active));

    RETURN jsonb_build_object('success', true,
        'message', CASE WHEN p_is_active THEN 'Room enabled' ELSE 'Room disabled' END);
END;
$$;

GRANT EXECUTE ON FUNCTION public.toggle_room_status TO authenticated;
COMMENT ON FUNCTION public.toggle_room_status IS
'Enable or disable a room. Enforces manage_rooms permission with
custom_permissions support.';


-- =====================================================================
-- 3. delete_room  — permanently remove a room
-- =====================================================================
CREATE OR REPLACE FUNCTION public.delete_room(
    p_room_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id  UUID := auth.uid();
    v_room_name TEXT;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    IF NOT public.user_has_permission(v_user_id, 'manage_rooms') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to manage rooms');
    END IF;

    SELECT name INTO v_room_name FROM public.rooms WHERE id = p_room_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Room not found');
    END IF;

    -- Cascades to bookings handled by FK constraints (or manual cleanup below)
    DELETE FROM public.rooms WHERE id = p_room_id;

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'delete_room', 'room', p_room_id,
            jsonb_build_object('name', v_room_name));

    RETURN jsonb_build_object('success', true, 'message', 'Room deleted');
END;
$$;

GRANT EXECUTE ON FUNCTION public.delete_room TO authenticated;
COMMENT ON FUNCTION public.delete_room IS
'Permanently delete a room. Enforces manage_rooms permission with
custom_permissions support.';


-- =====================================================================
-- 4. get_today_bookings  — FIX: exclude cancelled & rejected
-- =====================================================================
-- Drop any existing version first (signature may vary)
DO $$
DECLARE fn record;
BEGIN
    FOR fn IN SELECT oid::regprocedure::text AS sig
              FROM pg_proc
              WHERE proname = 'get_today_bookings'
                AND pronamespace = 'public'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.sig || ' CASCADE';
    END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.get_today_bookings()
RETURNS TABLE (
    id                    UUID,
    title                 TEXT,
    status                TEXT,
    booking_date          DATE,
    start_time            TIME,
    end_time              TIME,
    attendees_count       INT,
    hospitality_requested BOOLEAN,
    hospitality_status    TEXT,
    room_id               UUID,
    room_name             TEXT,
    room_color            TEXT,
    room_image_url        TEXT,
    room_location         TEXT,
    user_id               UUID,
    booker_name           TEXT,
    booker_email          TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT
        b.id,
        b.title,
        b.status,
        b.booking_date,
        b.start_time,
        b.end_time,
        b.attendees_count,
        b.hospitality_requested,
        b.hospitality_status,
        r.id          AS room_id,
        r.name        AS room_name,
        r.color       AS room_color,
        r.image_url   AS room_image_url,
        r.location    AS room_location,
        p.id          AS user_id,
        p.full_name   AS booker_name,
        p.email       AS booker_email
    FROM public.bookings b
    INNER JOIN public.rooms    r ON r.id = b.room_id
    LEFT  JOIN public.profiles p ON p.id = b.user_id
    WHERE b.booking_date = CURRENT_DATE
      -- ✅ FIX: exclude cancelled and rejected bookings
      AND b.status NOT IN ('cancelled', 'rejected')
    ORDER BY b.start_time;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_today_bookings TO authenticated;
COMMENT ON FUNCTION public.get_today_bookings IS
'Returns today''s bookings excluding cancelled and rejected statuses.';


-- =====================================================================
-- 5. get_dashboard_stats  — FIX: today count excludes cancelled/rejected
-- =====================================================================
DO $$
DECLARE fn record;
BEGIN
    FOR fn IN SELECT oid::regprocedure::text AS sig
              FROM pg_proc
              WHERE proname = 'get_dashboard_stats'
                AND pronamespace = 'public'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.sig || ' CASCADE';
    END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_total_rooms    INT;
    v_today_bookings INT;
    v_week_bookings  INT;
    v_total_bookings INT;
BEGIN
    SELECT COUNT(*) INTO v_total_rooms
    FROM public.rooms
    WHERE is_active = TRUE;

    -- ✅ FIX: exclude cancelled and rejected from today count
    SELECT COUNT(*) INTO v_today_bookings
    FROM public.bookings
    WHERE booking_date = CURRENT_DATE
      AND status NOT IN ('cancelled', 'rejected');

    SELECT COUNT(*) INTO v_week_bookings
    FROM public.bookings
    WHERE booking_date >= date_trunc('week', CURRENT_DATE)::date
      AND booking_date <  date_trunc('week', CURRENT_DATE)::date + 7
      AND status NOT IN ('cancelled', 'rejected');

    SELECT COUNT(*) INTO v_total_bookings
    FROM public.bookings
    WHERE status NOT IN ('cancelled', 'rejected');

    RETURN jsonb_build_object(
        'total_rooms',    v_total_rooms,
        'today_bookings', v_today_bookings,
        'week_bookings',  v_week_bookings,
        'total_bookings', v_total_bookings
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_dashboard_stats TO authenticated;
COMMENT ON FUNCTION public.get_dashboard_stats IS
'Dashboard summary counts. today/week/total exclude cancelled & rejected.';


COMMIT;

-- =====================================================================
-- VERIFICATION QUERIES (run separately to test)
-- =====================================================================
-- Test room management permission:
--   SELECT public.user_has_permission('<user-uuid>', 'manage_rooms');
--
-- Test upsert (create):
--   SELECT public.upsert_room(
--       NULL, 'Test Room', 'Building A', '', '', 10,
--       '#6366F1', '', '', FALSE, FALSE
--   );
--
-- Test toggle:
--   SELECT public.toggle_room_status('<room-uuid>', FALSE);
--
-- Confirm today filter:
--   SELECT status, count(*) FROM public.get_today_bookings()
--   GROUP BY status;  -- should never show 'cancelled' or 'rejected'
-- =====================================================================
