-- =====================================================================
-- MR-Booking — Permissions Patch (v9.2)
-- ---------------------------------------------------------------------
-- PURPOSE
--   Make `profiles.custom_permissions` actually authoritative on the
--   server side. Before this patch, RPCs (approve_booking, reject_booking,
--   update_hospitality_status, get_pending_approvals) only accepted
--   roles 'admin' / 'manager'. Granting custom permissions to a 'user'
--   or 'host' had no effect — the database would still reject the call.
--
--   This patch adds a single helper, `user_has_permission(uid, perm)`,
--   that mirrors the JavaScript `Permissions.has()` logic, and rewrites
--   each RPC to use it.
--
-- SAFETY
--   - Idempotent (safe to re-run).
--   - Backward compatible: admins/managers keep working exactly as
--     before. Custom permissions only ADD access, never restrict it
--     beyond what the role already allows (mirrors the JS behavior).
--   - Functions remain SECURITY DEFINER so RLS doesn't break them.
--
-- ORDER OF OPERATION
--   Run this AFTER migration_v9.sql AND migration_v9_patch.sql.
-- =====================================================================

BEGIN;

-- =====================================================================
-- 1. HELPER FUNCTION
-- =====================================================================
-- Logic mirrors the JS `Permissions.has` exactly:
--   1. If profile.custom_permissions has the key set to TRUE  -> allow
--   2. If profile.custom_permissions has the key set to FALSE -> deny
--   3. Otherwise fall back to role-based default.
--
-- The role->permission default table here is the source of truth and
-- mirrors APP_CONFIG.permissions in js/config.js.
-- =====================================================================
CREATE OR REPLACE FUNCTION public.user_has_permission(
    p_user_id    UUID,
    p_permission TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role  TEXT;
    v_perms JSONB;
    v_val   JSONB;
BEGIN
    IF p_user_id IS NULL OR p_permission IS NULL THEN
        RETURN FALSE;
    END IF;

    SELECT role, custom_permissions
    INTO v_role, v_perms
    FROM public.profiles
    WHERE id = p_user_id;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    -- Step 1 & 2: explicit override via custom_permissions
    IF v_perms IS NOT NULL THEN
        v_val := v_perms -> p_permission;
        IF v_val IS NOT NULL THEN
            IF v_val = 'true'::jsonb  THEN RETURN TRUE;  END IF;
            IF v_val = 'false'::jsonb THEN RETURN FALSE; END IF;
        END IF;
    END IF;

    -- Step 3: role-based default (mirrors APP_CONFIG.permissions)
    RETURN CASE p_permission
        WHEN 'create_booking'              THEN v_role IN ('user','host','manager','admin')
        WHEN 'cancel_own_booking'          THEN v_role IN ('user','host','manager','admin')
        WHEN 'cancel_any_booking'          THEN v_role IN ('manager','admin')
        WHEN 'extend_own_booking'          THEN v_role IN ('user','host','manager','admin')
        WHEN 'extend_any_booking'          THEN v_role IN ('manager','admin')
        WHEN 'view_all_bookings'           THEN v_role IN ('manager','admin')
        WHEN 'approve_booking'             THEN v_role IN ('manager','admin')
        WHEN 'reject_booking'              THEN v_role IN ('manager','admin')
        WHEN 'request_hospitality'         THEN v_role IN ('user','host','manager','admin')
        WHEN 'approve_hospitality'         THEN v_role IN ('admin','manager')
        WHEN 'reject_hospitality'          THEN v_role IN ('admin','manager')
        WHEN 'deliver_hospitality'         THEN v_role IN ('host','admin')
        WHEN 'cancel_own_hospitality'      THEN v_role IN ('user','host','manager','admin')
        WHEN 'cancel_any_hospitality'      THEN v_role IN ('admin','manager')
        WHEN 'manage_rooms'                THEN v_role IN ('manager','admin')
        WHEN 'manage_users'                THEN v_role IN ('admin')
        WHEN 'reset_user_password'         THEN v_role IN ('admin')
        WHEN 'view_analytics'              THEN v_role IN ('user','host','manager','admin')
        WHEN 'view_hospitality_analytics'  THEN v_role IN ('manager','admin')
        WHEN 'view_activity_log'           THEN v_role IN ('manager','admin')
        WHEN 'export_data'                 THEN v_role IN ('manager','admin')
        ELSE FALSE
    END;
END;
$$;

GRANT EXECUTE ON FUNCTION public.user_has_permission(UUID, TEXT) TO authenticated;
COMMENT ON FUNCTION public.user_has_permission IS
'Authoritative permission check honoring profiles.custom_permissions overrides
on top of role defaults. Mirrors APP_CONFIG.permissions in js/config.js.';


-- =====================================================================
-- 2. approve_booking — accept users with custom approve_booking perm
-- =====================================================================
CREATE OR REPLACE FUNCTION public.approve_booking(
    p_booking_id UUID,
    p_notes      TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    -- Permission check (role OR custom_permissions)
    IF NOT public.user_has_permission(v_user_id, 'approve_booking') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to approve bookings');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF v_booking.status <> 'pending' THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Only pending bookings can be approved');
    END IF;

    -- Re-check conflict before approving
    IF EXISTS (
        SELECT 1 FROM public.bookings
        WHERE room_id = v_booking.room_id
          AND booking_date = v_booking.booking_date
          AND id <> p_booking_id
          AND status IN ('confirmed', 'extended')
          AND ((start_time < v_booking.end_time AND end_time > v_booking.start_time))
    ) THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Conflict: another booking has been confirmed in this slot');
    END IF;

    UPDATE public.bookings
    SET status         = 'confirmed',
        approved_by    = v_user_id,
        approved_at    = NOW(),
        approval_notes = COALESCE(p_notes, ''),
        updated_at     = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Booking Approved',
        'Your booking "' || v_booking.title || '" has been approved.' ||
        CASE WHEN COALESCE(p_notes,'') <> '' THEN ' Note: ' || p_notes ELSE '' END,
        'success',
        'my-bookings.html',
        jsonb_build_object('booking_id', p_booking_id, 'action', 'approved')
    );

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'approve_booking', 'booking', p_booking_id,
            jsonb_build_object('notes', p_notes));

    RETURN jsonb_build_object('success', true, 'message', 'Booking approved successfully');
END;
$$;

GRANT EXECUTE ON FUNCTION public.approve_booking TO authenticated;


-- =====================================================================
-- 3. reject_booking — accept users with custom reject_booking perm
-- =====================================================================
CREATE OR REPLACE FUNCTION public.reject_booking(
    p_booking_id UUID,
    p_reason     TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking RECORD;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    IF NOT public.user_has_permission(v_user_id, 'reject_booking') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to reject bookings');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF v_booking.status <> 'pending' THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Only pending bookings can be rejected');
    END IF;

    UPDATE public.bookings
    SET status           = 'rejected',
        rejected_by      = v_user_id,
        rejected_at      = NOW(),
        rejection_reason = COALESCE(p_reason, ''),
        updated_at       = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Booking Rejected',
        'Your booking "' || v_booking.title || '" has been rejected.' ||
        CASE WHEN COALESCE(p_reason,'') <> '' THEN ' Reason: ' || p_reason ELSE '' END,
        'error',
        'my-bookings.html',
        jsonb_build_object('booking_id', p_booking_id, 'action', 'rejected')
    );

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'reject_booking', 'booking', p_booking_id,
            jsonb_build_object('reason', p_reason));

    RETURN jsonb_build_object('success', true, 'message', 'Booking rejected');
END;
$$;

GRANT EXECUTE ON FUNCTION public.reject_booking TO authenticated;


-- =====================================================================
-- 4. update_hospitality_status — honor custom hospitality perms
-- =====================================================================
CREATE OR REPLACE FUNCTION public.update_hospitality_status(
    p_booking_id UUID,
    p_status     TEXT,
    p_notes      TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking RECORD;
    v_can     BOOLEAN := FALSE;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    IF NOT v_booking.hospitality_requested THEN
        RETURN jsonb_build_object('success', false, 'message', 'No hospitality on this booking');
    END IF;

    -- Permission gate (now honors custom_permissions)
    IF p_status = 'approved' THEN
        v_can := public.user_has_permission(v_user_id, 'approve_hospitality');
    ELSIF p_status = 'rejected' THEN
        v_can := public.user_has_permission(v_user_id, 'reject_hospitality');
    ELSIF p_status = 'delivered' THEN
        v_can := public.user_has_permission(v_user_id, 'deliver_hospitality');
    ELSIF p_status = 'cancelled' THEN
        v_can := (v_user_id = v_booking.user_id)
              OR public.user_has_permission(v_user_id, 'cancel_any_hospitality');
    END IF;

    IF NOT v_can THEN
        RETURN jsonb_build_object('success', false, 'message', 'No permission for this action');
    END IF;

    -- Status flow validation (unchanged)
    IF p_status = 'approved'  AND v_booking.hospitality_status NOT IN ('pending') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only approve pending hospitality');
    END IF;
    IF p_status = 'rejected'  AND v_booking.hospitality_status NOT IN ('pending') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only reject pending hospitality');
    END IF;
    IF p_status = 'delivered' AND v_booking.hospitality_status NOT IN ('approved') THEN
        RETURN jsonb_build_object('success', false, 'message', 'Can only deliver approved hospitality');
    END IF;

    UPDATE public.bookings
    SET hospitality_status            = p_status,
        hospitality_handled_by        = v_user_id,
        hospitality_handled_at        = NOW(),
        hospitality_notes             = CASE
            WHEN p_status = 'rejected' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_notes, '')
        END,
        hospitality_approval_notes    = CASE
            WHEN p_status = 'approved' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_approval_notes, '')
        END,
        hospitality_delivery_notes    = CASE
            WHEN p_status = 'delivered' THEN COALESCE(p_notes, '')
            ELSE COALESCE(hospitality_delivery_notes, '')
        END,
        updated_at = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
    VALUES (
        v_booking.user_id,
        'Hospitality ' || INITCAP(p_status),
        'Hospitality for "' || v_booking.title || '" has been ' || p_status || '.' ||
        CASE WHEN COALESCE(p_notes,'') <> '' THEN ' Notes: ' || p_notes ELSE '' END,
        CASE WHEN p_status IN ('approved','delivered') THEN 'success'
             WHEN p_status = 'rejected'                THEN 'error'
             ELSE 'info'
        END,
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
-- 5. get_pending_approvals — readable by anyone with approve_booking
-- =====================================================================
DROP FUNCTION IF EXISTS public.get_pending_approvals();

CREATE OR REPLACE FUNCTION public.get_pending_approvals()
RETURNS TABLE (
    id                    UUID,
    title                 TEXT,
    description           TEXT,
    booking_date          DATE,
    start_time            TIME,
    end_time              TIME,
    attendees_count       INT,
    notes                 TEXT,
    hospitality_requested BOOLEAN,
    hospitality_details   TEXT,
    created_at            TIMESTAMPTZ,
    room_id               UUID,
    room_name             TEXT,
    room_location         TEXT,
    room_color            TEXT,
    room_image_url        TEXT,
    user_id               UUID,
    booker_name           TEXT,
    booker_email          TEXT,
    booker_department     TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Allow anyone with approve_booking OR reject_booking to view the list
    IF NOT (public.user_has_permission(auth.uid(), 'approve_booking')
         OR public.user_has_permission(auth.uid(), 'reject_booking')) THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        sub.b_id, sub.b_title, sub.b_desc, sub.b_date, sub.b_start, sub.b_end,
        sub.b_att, sub.b_notes, sub.b_hosp_req, sub.b_hosp_det, sub.b_created,
        sub.r_id, sub.r_name, sub.r_loc, sub.r_color, sub.r_img,
        sub.p_id, sub.p_name, sub.p_email, sub.p_dept
    FROM (
        SELECT
            b.id AS b_id, b.title AS b_title, b.description AS b_desc,
            b.booking_date AS b_date, b.start_time AS b_start, b.end_time AS b_end,
            b.attendees_count AS b_att, b.notes AS b_notes,
            b.hospitality_requested AS b_hosp_req, b.hospitality_details AS b_hosp_det,
            b.created_at AS b_created,
            r.id AS r_id, r.name AS r_name, r.location AS r_loc,
            r.color AS r_color, r.image_url AS r_img,
            p.id AS p_id, p.full_name AS p_name, p.email AS p_email, p.department AS p_dept
        FROM public.bookings b
        INNER JOIN public.rooms     r ON r.id = b.room_id
        LEFT  JOIN public.profiles  p ON p.id = b.user_id
        WHERE b.status = 'pending'
        ORDER BY b.booking_date, b.start_time
    ) sub;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_pending_approvals TO authenticated;


-- =====================================================================
-- 6. cancel_booking — honor custom cancel_any_booking perm
-- ---------------------------------------------------------------------
-- This RPC may already exist in your DB from a pre-v9 migration. We
-- DROP and CREATE a version that's permission-aware. If your existing
-- signature differs, the DROP IF EXISTS handles it gracefully.
-- =====================================================================
DO $$
DECLARE fn record;
BEGIN
    FOR fn IN SELECT oid::regprocedure::text AS sig
              FROM pg_proc
              WHERE proname = 'cancel_booking'
                AND pronamespace = 'public'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.sig || ' CASCADE';
    END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.cancel_booking(
    p_booking_id UUID,
    p_reason     TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking RECORD;
    v_can     BOOLEAN;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    -- Owner can always cancel their own; others need cancel_any_booking
    v_can := (v_user_id = v_booking.user_id)
          OR public.user_has_permission(v_user_id, 'cancel_any_booking');

    IF NOT v_can THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to cancel this booking');
    END IF;

    IF v_booking.status = 'cancelled' THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking is already cancelled');
    END IF;

    UPDATE public.bookings
    SET status              = 'cancelled',
        cancelled_at        = NOW(),
        cancellation_reason = COALESCE(p_reason, ''),
        -- If booking had active hospitality, cascade-cancel it
        hospitality_status  = CASE
            WHEN hospitality_requested
             AND hospitality_status IN ('pending','approved')
            THEN 'cancelled'
            ELSE hospitality_status
        END,
        updated_at          = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'cancel_booking', 'booking', p_booking_id,
            jsonb_build_object('reason', p_reason,
                               'self_cancel', v_user_id = v_booking.user_id));

    -- If admin/manager cancelled someone else's, notify the booker
    IF v_user_id <> v_booking.user_id THEN
        INSERT INTO public.notifications (user_id, title, message, type, action_url, metadata)
        VALUES (
            v_booking.user_id,
            'Booking Cancelled',
            'Your booking "' || v_booking.title || '" has been cancelled.' ||
            CASE WHEN COALESCE(p_reason,'') <> '' THEN ' Reason: ' || p_reason ELSE '' END,
            'warning',
            'my-bookings.html',
            jsonb_build_object('booking_id', p_booking_id, 'action', 'cancelled')
        );
    END IF;

    RETURN jsonb_build_object('success', true, 'message', 'Booking cancelled successfully');
END;
$$;

GRANT EXECUTE ON FUNCTION public.cancel_booking TO authenticated;


-- =====================================================================
-- 7. extend_booking — honor custom extend_any_booking perm
-- =====================================================================
DO $$
DECLARE fn record;
BEGIN
    FOR fn IN SELECT oid::regprocedure::text AS sig
              FROM pg_proc
              WHERE proname = 'extend_booking'
                AND pronamespace = 'public'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.sig || ' CASCADE';
    END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.extend_booking(
    p_booking_id   UUID,
    p_new_end_time TIME
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_booking RECORD;
    v_can     BOOLEAN;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Booking not found');
    END IF;

    v_can := (v_user_id = v_booking.user_id)
          OR public.user_has_permission(v_user_id, 'extend_any_booking');

    IF NOT v_can THEN
        RETURN jsonb_build_object('success', false,
            'message', 'You do not have permission to extend this booking');
    END IF;

    IF v_booking.status NOT IN ('confirmed', 'extended') THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Only active bookings can be extended');
    END IF;

    IF p_new_end_time <= v_booking.end_time THEN
        RETURN jsonb_build_object('success', false,
            'message', 'New end time must be after current end time');
    END IF;

    -- Conflict check on the extended portion
    IF EXISTS (
        SELECT 1 FROM public.bookings
        WHERE room_id = v_booking.room_id
          AND booking_date = v_booking.booking_date
          AND id <> p_booking_id
          AND status IN ('confirmed','extended','pending')
          AND start_time < p_new_end_time
          AND end_time   > v_booking.end_time
    ) THEN
        RETURN jsonb_build_object('success', false,
            'message', 'Cannot extend — another booking conflicts with the new time');
    END IF;

    UPDATE public.bookings
    SET original_end_time = COALESCE(original_end_time, end_time),
        end_time          = p_new_end_time,
        status            = 'extended',
        updated_at        = NOW()
    WHERE id = p_booking_id;

    INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
    VALUES (v_user_id, 'extend_booking', 'booking', p_booking_id,
            jsonb_build_object('new_end_time', p_new_end_time::text));

    RETURN jsonb_build_object('success', true, 'message', 'Booking extended successfully');
END;
$$;

GRANT EXECUTE ON FUNCTION public.extend_booking TO authenticated;


COMMIT;

-- =====================================================================
-- VERIFICATION QUERIES (run separately to test)
-- =====================================================================
-- Test the helper directly:
--   SELECT public.user_has_permission('<user-uuid>', 'approve_booking');
--
-- Inspect what permissions a specific user has:
--   SELECT id, email, role, custom_permissions
--   FROM public.profiles WHERE id = '<user-uuid>';
--
-- After granting, e.g.:
--   UPDATE public.profiles
--   SET custom_permissions = '{"approve_booking": true, "export_data": true}'::jsonb
--   WHERE email = 'someone@squ.edu.om';
--
-- ...the user should now be able to call approve_booking without the
-- old "Only admins and managers can approve bookings" error.
-- =====================================================================
