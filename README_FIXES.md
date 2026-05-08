# MR-Booking — Fixes & Improvements Bundle

**Date:** 27 April 2026
**Designer:** Hisham Al Haimli
**Targets:** v9.0 → v9.2 (additive patch)

---

## 1. What was broken

### 1.1 Permissions weren't being honored
When you granted a custom permission (e.g. `cancel_any_booking`, `approve_booking`, `export_data`) to a user/host, the system still said *"You do not have permission"*.

**Two layers were broken:**
- **Frontend:** `requireRole(profile, 'manager')` only checked the role hierarchy and ignored `custom_permissions` entirely.
- **Backend:** SQL RPCs (`approve_booking`, `reject_booking`, `update_hospitality_status`, etc.) hard-coded `IF v_role NOT IN ('admin','manager')`. Even if the frontend let the action through, the database rejected it.
- **UI gap:** The permissions editor in `manage-users.html` was missing several keys (`approve_booking`, `reject_booking`, `extend_any_booking`, `view_hospitality_analytics`).

### 1.2 Cancelled / rejected bookings still appearing as "live"
`dashboard.html` filtered only `status !== 'cancelled'` — `'rejected'` bookings (a separate status from the approval workflow) leaked into "Today", "Next Booking", and "Upcoming" sections.

### 1.3 Calendar UI looked basic
No current-time indicator, no mini-calendar for quick navigation, weak event styling, no status legend, weekends weren't visually distinguished, and the toolbar/hero was minimal.

---

## 2. What's in this bundle

### Files modified (12)
```
js/config.js                      ← New requirePermission(), hasPermission(),
                                    granular Sidebar rendering, expanded
                                    Permissions helper methods.
all-bookings.html                 ← requirePermission('view_all_bookings'),
                                    Export gated by export_data,
                                    per-row Cancel/Extend gated individually,
                                    new "Pending" + "Rejected" filter chips,
                                    Upcoming filter excludes rejected.
activity-log.html                 ← requirePermission('view_activity_log'),
                                    Export gated by export_data.
manage-rooms.html                 ← requirePermission('manage_rooms').
manage-users.html                 ← requirePermission('manage_users');
                                    permissions editor expanded with
                                    approve_booking, reject_booking,
                                    extend_any_booking, view_hospitality_analytics.
pending-approvals.html            ← Allows users with EITHER approve OR reject
                                    permission. Buttons gated individually.
dashboard.html                    ← Quick Actions now permission-driven, not
                                    role-string-driven.
                                    "Today", "Next", and "Upcoming" all filter
                                    cancelled AND rejected bookings.
                                    Hospitality alert uses canManageHospitality.
hospitality.html                  ← Export button gated by export_data.
analytics.html                    ← Export buttons gated by export_data.
my-bookings.html                  ← New "Pending" + "Rejected" filter chips.
calendar.html                     ← Full professional redesign (see §4).
```

### Files added (1)
```
migration_v9_permissions_patch.sql   ← THE CRITICAL BACKEND FIX.
                                       Adds user_has_permission() helper,
                                       rewrites approve_booking, reject_booking,
                                       update_hospitality_status,
                                       get_pending_approvals, cancel_booking,
                                       extend_booking to honor custom_permissions.
```

---

## 3. How to apply

### Step 1 — Upload the new files
Replace the matching files in your Supabase project / hosting with the files in this bundle.

### Step 2 — Run the SQL patch (CRITICAL)
Open the **Supabase SQL Editor** and run the contents of:

```
migration_v9_permissions_patch.sql
```

Order: it should be applied **after** `migration_v9.sql` and `migration_v9_patch.sql`. It's idempotent — safe to re-run if needed.

This is the most important step. Without it, the frontend changes alone won't be enough — the database itself needs to know about `custom_permissions`.

### Step 3 — Test
Pick a regular user and run:

```sql
UPDATE public.profiles
SET custom_permissions = '{"approve_booking": true, "cancel_any_booking": true, "export_data": true}'::jsonb
WHERE email = 'someuser@squ.edu.om';
```

Have them log in. They should now see:
- "Pending Approvals" link in the sidebar.
- "All Bookings" link in the sidebar.
- The Export button on All Bookings.
- The Approve/Cancel buttons inside booking rows.

And the actions should actually work end-to-end (not get rejected by the database).

---

## 4. Calendar redesign — what changed

The calendar was rebuilt from the ground up while keeping all the existing data flow (`get_calendar_bookings`, `get_public_calendar`, `create_booking`, realtime subscriptions, public mode, quick book modal — all unchanged).

### New visual elements
| Element | Description |
|---|---|
| **Hero banner** | Purple gradient panel with three live stats: Today / In View / Rooms. |
| **Mini-calendar** | A second compact calendar in the side panel for jumping months independently of the main view. Shows event dots and highlights today + selected day. |
| **Now-line** | A pink horizontal line in week and day views showing the current time, with a glowing dot. Auto-updates every minute. |
| **Live indicator** | Today's Schedule items currently in progress get a pink "LIVE" pulse. |
| **Weekend awareness** | Friday and Saturday are visually distinguished (rose-tinted background) and clicks show a clear "off day" toast instead of opening Quick Book. |
| **Pending pattern** | Pending-approval events use a 45° diagonal stripe pattern instead of solid color, so they're instantly distinguishable. |
| **Status legend** | Side panel explains confirmed / pending / live indicators. |
| **Rich room cards** | Side-panel rooms show tags for capacity and "Approval needed" status. |
| **Hero stats refresh** | Today / In-view counters update with every navigation. |

### Cancelled & rejected filtering
The calendar now filters out `'cancelled'` and `'rejected'` bookings on load — so a rejected booking will never appear as a "live" event blocking a slot.

### What's preserved
- All existing RPC calls and arguments.
- Public mode (unauthenticated users see the calendar but can't book).
- Quick Book modal flow and email side-effects.
- Approval-required notice when picking a room.
- Realtime subscription updates.

---

## 5. Quick reference — the new permission helpers

### Frontend (`js/config.js`)
```javascript
// Check (no UI side-effect)
hasPermission(profile, 'export_data')        // → true/false
hasPermission(profile, ['approve_booking', 'reject_booking'])   // any-match

// Gate an entire page (redirects + toasts on fail)
requirePermission(profile, 'view_all_bookings')

// Convenience methods on Permissions object
Permissions.canViewAllBookings(role, profile)
Permissions.canApproveBookings(role, profile)
Permissions.canRejectBookings(role, profile)
Permissions.canExportData(role, profile)
Permissions.canExtendAnyBooking(role, profile)
// ...etc
```

### Backend (SQL)
```sql
-- Anywhere you need to check a permission:
SELECT public.user_has_permission(auth.uid(), 'approve_booking');

-- Returns true if:
--  - profile.custom_permissions has the key set to true, OR
--  - the user's role grants it by default
-- Returns false if:
--  - profile.custom_permissions has the key explicitly set to false, OR
--  - neither role nor custom_permissions grant it
```

---

## 6. Permission keys (full list)

These mirror `APP_CONFIG.permissions` in `js/config.js`:

| Key | Default roles | Description |
|---|---|---|
| `create_booking` | user, host, manager, admin | Can create a booking |
| `cancel_own_booking` | all | Can cancel own bookings |
| `cancel_any_booking` | manager, admin | Can cancel anyone's booking |
| `extend_own_booking` | all | Can extend own bookings |
| `extend_any_booking` | manager, admin | Can extend anyone's booking |
| `view_all_bookings` | manager, admin | Can see All Bookings page |
| `approve_booking` | manager, admin | Can approve pending bookings |
| `reject_booking` | manager, admin | Can reject pending bookings |
| `request_hospitality` | all | Can request hospitality |
| `approve_hospitality` | admin, manager | Can approve hospitality |
| `reject_hospitality` | admin, manager | Can reject hospitality |
| `deliver_hospitality` | host, admin | Can mark hospitality delivered |
| `cancel_own_hospitality` | all | Can cancel own hospitality |
| `cancel_any_hospitality` | admin, manager | Can cancel anyone's hospitality |
| `manage_rooms` | manager, admin | Can manage rooms |
| `manage_users` | admin | Can manage users |
| `reset_user_password` | admin | Can reset other users' passwords |
| `view_analytics` | all | Can see Analytics page |
| `view_hospitality_analytics` | manager, admin | Can see hospitality analytics |
| `view_activity_log` | manager, admin | Can see Activity Log page |
| `export_data` | manager, admin | Can export reports/CSVs |

---

## 7. Verification checklist

After applying the patch and uploading the files, verify:

- [ ] A 'user' with `custom_permissions: {"approve_booking": true}` can see Pending Approvals page and approve.
- [ ] A 'user' with `custom_permissions: {"cancel_any_booking": true}` can see the trash icon on All Bookings rows and successfully cancel.
- [ ] A 'user' with `custom_permissions: {"export_data": true}` can see and use the Export button on All Bookings, Activity Log, Hospitality, and Analytics.
- [ ] Setting any permission to `false` for an admin actually blocks them at both frontend and backend.
- [ ] A booking that was rejected from Pending Approvals does NOT appear in dashboard's "Today", "Next Booking", or "Upcoming Bookings" sections.
- [ ] A booking that was cancelled does NOT appear in calendar as a live event.
- [ ] Calendar's mini-calendar in the side panel works independently of the main view.
- [ ] Weekends (Fri/Sat) are visually distinct and show "off day" toast when clicked.
- [ ] Now-line appears in week/day view and updates every minute.

---

## 8. Backward compatibility

All changes are **additive**:
- Existing admin/manager users behave exactly as before.
- Existing `custom_permissions` values keep working.
- The SQL patch uses `CREATE OR REPLACE` and `IF EXISTS` everywhere — safe to re-run.
- No data migration needed.
- No frontend breaking changes (all old function names like `requireRole` still exist).

---
**End of bundle README.**
