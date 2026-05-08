-- =====================================================================
-- PATCH v9.1 - Three Fixes:
-- 1. Fix "column reference 'id' is ambiguous" in get_pending_approvals
-- 2. Fix create_booking to respect requires_approval (set status = pending)
-- 3. Add server-side working days validation (Sun-Thu only; Fri/Sat blocked)
-- =====================================================================

-- =========================================================
-- FIX 1: get_pending_approvals — resolve ambiguous 'id' error
-- =========================================================
DROP FUNCTION IF EXISTS public.get_pending_approvals();

CREATE OR REPLACE FUNCTION public.get_pending_approvals()
RETURNS TABLE (
    id                   UUID,
    title                TEXT,
    description          TEXT,
    booking_date         DATE,
    start_time           TIME,
    end_time             TIME,
    attendees_count      INT,
    notes                TEXT,
    hospitality_requested BOOLEAN,
    hospitality_details  TEXT,
    created_at           TIMESTAMPTZ,
    room_id              UUID,
    room_name            TEXT,
    room_location        TEXT,
    room_color           TEXT,
    room_image_url       TEXT,
    user_id              UUID,
    booker_name          TEXT,
    booker_email         TEXT,
    booker_department    TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
BEGIN
    SELECT role INTO v_role FROM public.profiles WHERE profiles.id = auth.uid();
    IF v_role NOT IN ('admin', 'manager') THEN
        RETURN;
    END IF;

    -- Use subquery with renamed columns to avoid PL/pgSQL
    -- treating the RETURNS TABLE column 'id' as an ambiguous OUT-variable
    RETURN QUERY
    SELECT
        sub.b_id,
        sub.b_title,
        sub.b_desc,
        sub.b_date,
        sub.b_start,
        sub.b_end,
        sub.b_att,
        sub.b_notes,
        sub.b_hosp_req,
        sub.b_hosp_det,
        sub.b_created,
        sub.r_id,
        sub.r_name,
        sub.r_loc,
        sub.r_color,
        sub.r_img,
        sub.p_id,
        sub.p_name,
        sub.p_email,
        sub.p_dept
    FROM (
        SELECT
            b.id              AS b_id,
            b.title           AS b_title,
            b.description     AS b_desc,
            b.booking_date    AS b_date,
            b.start_time      AS b_start,
            b.end_time        AS b_end,
            b.attendees_count AS b_att,
            b.notes           AS b_notes,
            b.hospitality_requested AS b_hosp_req,
            b.hospitality_details   AS b_hosp_det,
            b.created_at      AS b_created,
            r.id              AS r_id,
            r.name            AS r_name,
            r.location        AS r_loc,
            r.color           AS r_color,
            r.image_url       AS r_img,
            p.id              AS p_id,
            p.full_name       AS p_name,
            p.email           AS p_email,
            p.department      AS p_dept
        FROM public.bookings b
        INNER JOIN public.rooms   r ON r.id = b.room_id
        LEFT  JOIN public.profiles p ON p.id = b.user_id
        WHERE b.status = 'pending'
        ORDER BY b.booking_date, b.start_time
    ) sub;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_pending_approvals TO authenticated;


-- =========================================================
-- FIX 2 & 3: create_booking — requires_approval + working days
-- =========================================================
DROP FUNCTION IF EXISTS public.create_booking(uuid,text,text,date,time without time zone,time without time zone,integer,text,boolean,text,text,date);
DROP FUNCTION IF EXISTS public.create_booking(uuid,text,text,date,time,time,integer,text,boolean,text,text,date);

CREATE OR REPLACE FUNCTION public.create_booking(
    p_room_id               UUID,
    p_title                 TEXT,
    p_description           TEXT      DEFAULT '',
    p_booking_date          DATE      DEFAULT CURRENT_DATE,
    p_start_time            TIME      DEFAULT '08:00',
    p_end_time              TIME      DEFAULT '09:00',
    p_attendees_count       INTEGER   DEFAULT 1,
    p_notes                 TEXT      DEFAULT '',
    p_hospitality_requested BOOLEAN   DEFAULT false,
    p_hospitality_details   TEXT      DEFAULT '',
    p_recurrence_type       TEXT      DEFAULT 'none',
    p_recurrence_end_date   DATE      DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id        UUID;
    v_room           RECORD;
    v_booking_id     UUID;
    v_initial_status TEXT;
    v_conflict_id    UUID;
    v_recur_dates    DATE[];
    v_recur_date     DATE;
    v_group_id       UUID;
    v_count          INT := 0;
    v_dow            INT;
BEGIN
    -- Auth check
    v_user_id := auth.uid();
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'message', 'Not authenticated');
    END IF;

    -- Basic time validation
    IF p_end_time <= p_start_time THEN
        RETURN jsonb_build_object('success', false, 'message', 'End time must be after start time');
    END IF;

    -- Past date check
    IF p_booking_date < CURRENT_DATE THEN
        RETURN jsonb_build_object('success', false, 'message', 'Cannot book a date in the past');
    END IF;

    -- FIX 3: Working day validation (0=Sun,1=Mon,2=Tue,3=Wed,4=Thu allowed; 5=Fri,6=Sat blocked)
    v_dow := EXTRACT(DOW FROM p_booking_date)::INT;
    IF v_dow IN (5, 6) THEN
        RETURN jsonb_build_object(
            'success', false,
            'message', 'Bookings are only allowed Sunday–Thursday. Friday and Saturday are off days.'
        );
    END IF;

    -- Load room
    SELECT rooms.id, rooms.name, rooms.requires_approval, rooms.is_active,
           rooms.capacity, rooms.hospitality_enabled
    INTO v_room
    FROM public.rooms
    WHERE rooms.id = p_room_id;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Room not found');
    END IF;

    IF NOT v_room.is_active THEN
        RETURN jsonb_build_object('success', false, 'message', 'Room is not available for booking');
    END IF;

    -- FIX 2: Respect requires_approval flag
    IF v_room.requires_approval THEN
        v_initial_status := 'pending';
    ELSE
        v_initial_status := 'confirmed';
    END IF;

    -- Build dates list
    IF p_recurrence_type IS NULL OR p_recurrence_type = 'none' THEN
        v_recur_dates := ARRAY[p_booking_date];
    ELSE
        IF p_recurrence_end_date IS NULL OR p_recurrence_end_date < p_booking_date THEN
            RETURN jsonb_build_object('success', false, 'message', 'Invalid recurrence end date');
        END IF;
        v_recur_dates := ARRAY[]::DATE[];
        v_recur_date  := p_booking_date;
        WHILE v_recur_date <= p_recurrence_end_date
              AND COALESCE(array_length(v_recur_dates, 1), 0) < 365
        LOOP
            -- Only add if it's a working day (skip Fri/Sat in recurrence too)
            IF EXTRACT(DOW FROM v_recur_date)::INT NOT IN (5, 6) THEN
                v_recur_dates := array_append(v_recur_dates, v_recur_date);
            END IF;
            CASE p_recurrence_type
                WHEN 'daily'    THEN v_recur_date := v_recur_date + INTERVAL '1 day';
                WHEN 'weekly'   THEN v_recur_date := v_recur_date + INTERVAL '7 days';
                WHEN 'biweekly' THEN v_recur_date := v_recur_date + INTERVAL '14 days';
                WHEN 'monthly'  THEN v_recur_date := v_recur_date + INTERVAL '1 month';
                ELSE EXIT;
            END CASE;
        END LOOP;
        v_group_id := gen_random_uuid();
    END IF;

    -- Insert a booking per date
    FOREACH v_recur_date IN ARRAY v_recur_dates LOOP
        -- Conflict check
        SELECT bookings.id INTO v_conflict_id
        FROM public.bookings
        WHERE bookings.room_id    = p_room_id
          AND bookings.booking_date = v_recur_date
          AND bookings.status      IN ('confirmed', 'pending', 'extended')
          AND bookings.start_time  < p_end_time
          AND bookings.end_time    > p_start_time
        LIMIT 1;

        IF FOUND THEN
            IF array_length(v_recur_dates, 1) = 1 THEN
                RETURN jsonb_build_object('success', false,
                    'message', 'Room is already booked for this time slot on ' || v_recur_date::TEXT);
            ELSE
                CONTINUE;
            END IF;
        END IF;

        v_booking_id := gen_random_uuid();

        INSERT INTO public.bookings (
            id, room_id, user_id, title, description,
            booking_date, start_time, end_time, status,
            attendees_count, notes,
            hospitality_requested, hospitality_details, hospitality_status,
            recurrence_type, recurrence_end_date, recurrence_group_id
        ) VALUES (
            v_booking_id, p_room_id, v_user_id,
            p_title, COALESCE(p_description, ''),
            v_recur_date, p_start_time, p_end_time, v_initial_status,
            p_attendees_count, COALESCE(p_notes, ''),
            p_hospitality_requested, COALESCE(p_hospitality_details, ''),
            CASE WHEN p_hospitality_requested THEN 'pending' ELSE 'none' END,
            COALESCE(p_recurrence_type, 'none'), p_recurrence_end_date, v_group_id
        );

        INSERT INTO public.activity_log (user_id, action, entity_type, entity_id, details)
        VALUES (v_user_id, 'create_booking', 'booking', v_booking_id,
            jsonb_build_object(
                'room_id', p_room_id,
                'booking_date', v_recur_date,
                'status', v_initial_status,
                'requires_approval', v_room.requires_approval
            ));

        v_count := v_count + 1;
    END LOOP;

    IF v_count = 0 THEN
        RETURN jsonb_build_object('success', false,
            'message', 'No bookings could be created (all time slots are taken)');
    END IF;

    RETURN jsonb_build_object(
        'success',           true,
        'booking_id',        v_booking_id,
        'status',            v_initial_status,
        'requires_approval', v_room.requires_approval,
        'bookings_created',  v_count,
        'message',
            CASE
                WHEN v_room.requires_approval THEN
                    'Booking request submitted and is pending approval.'
                ELSE
                    'Room booked successfully' ||
                    CASE WHEN v_count > 1
                         THEN ' (' || v_count || ' recurring bookings)'
                         ELSE ''
                    END
            END
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_booking TO authenticated;
