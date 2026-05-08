// js/config.js
/**
 * College of Nursing Meeting Room Booking System v9.0
 * NEW: Booking Approval Workflow (per-room requires_approval)
 * NEW: Notes for all hospitality actions (approve, reject, deliver)
 * NEW: Hospitality Analytics (top requesters, smart insights)
 * NEW: Public Calendar (visitor-friendly with room images)
 * IMPROVED: Permissions for admin/manager booking approvals
 * Designed by: Hisham Al Haimli
 */

const SUPABASE_URL = 'https://pnrnebbbjsxknwqhxefb.supabase.co';
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBucm5lYmJianN4a253cWh4ZWZiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ3OTI3NDksImV4cCI6MjA5MDM2ODc0OX0.XtKZot5wrH1cXlgrnpMB5tjwzuvb3ozkD1PH8I-yvCw';
const APPS_SCRIPT_URL = 'https://script.google.com/macros/s/AKfycbxu7YLIs4B24vghkjDU8lPlmHCYl6Q-QHbbR-lZl-B0foi9RVoIrzXi3vgyT15L5BKIhA/exec';

const SQU_LOGO = 'https://www.squ.edu.om/Portals/24/SRC/nur_logo.png';

const APP_CONFIG = {
    appName: 'Room Booking',
    appNameFull: 'College of Nursing Room Booking System',
    university: 'College of Nursing - Sultan Qaboos University',
    universityShort: 'College of Nursing - SQU',
    allowedDomains: ['@squ.edu.om', '@student.squ.edu.om'],
    designer: 'Hisham Al Haimli',
    version: '9.0.0',
    logo: SQU_LOGO,
    booking: { startHour: 7, endHour: 22, timeSlotMinutes: 15, maxAdvanceDays: 90, workingDays: [0,1,2,3,4] },
    // workingDays: 0=Sunday,1=Monday,2=Tuesday,3=Wednesday,4=Thursday (Fri=5, Sat=6 are OFF)
    notifications: { toastDuration: 5000 },
    recurrence: {
        types: {
            none: { label: 'No Repeat', value: 'none' },
            daily: { label: 'Daily', value: 'daily' },
            weekly: { label: 'Weekly', value: 'weekly' },
            biweekly: { label: 'Every 2 Weeks', value: 'biweekly' },
            monthly: { label: 'Monthly', value: 'monthly' },
        }
    },
    roles: {
        user: { label: 'User', color: '#3B82F6', level: 1 },
        host: { label: 'Hospitality Host', color: '#8B5CF6', level: 2 },
        manager: { label: 'Manager', color: '#F59E0B', level: 3 },
        admin: { label: 'Administrator', color: '#EF4444', level: 4 },
    },
    permissions: {
        create_booking: ['user', 'host', 'manager', 'admin'],
        cancel_own_booking: ['user', 'host', 'manager', 'admin'],
        cancel_any_booking: ['manager', 'admin'],
        extend_own_booking: ['user', 'host', 'manager', 'admin'],
        extend_any_booking: ['manager', 'admin'],
        view_all_bookings: ['manager', 'admin'],
        approve_booking: ['manager', 'admin'],
        reject_booking: ['manager', 'admin'],
        request_hospitality: ['user', 'host', 'manager', 'admin'],
        approve_hospitality: ['admin', 'manager'],
        reject_hospitality: ['admin', 'manager'],
        deliver_hospitality: ['host', 'admin'],
        cancel_own_hospitality: ['user', 'host', 'manager', 'admin'],
        cancel_any_hospitality: ['admin', 'manager'],
        manage_rooms: ['manager', 'admin'],
        manage_users: ['admin'],
        reset_user_password: ['admin'],
        view_analytics: ['user', 'host', 'manager', 'admin'],
        view_hospitality_analytics: ['manager', 'admin'],
        view_activity_log: ['manager', 'admin'],
        export_data: ['manager', 'admin'],
    },
    cancellationReasons: {
        booking: [
            { value: 'schedule_change', label: 'Schedule change' },
            { value: 'meeting_cancelled', label: 'Meeting cancelled' },
            { value: 'room_change', label: 'Room change needed' },
            { value: 'organizer_unavailable', label: 'Organizer unavailable' },
            { value: 'duplicate_booking', label: 'Duplicate booking' },
            { value: 'admin_action', label: 'Administrative action' },
            { value: 'other', label: 'Other reason' },
        ],
        rejection: [
            { value: 'room_unavailable', label: 'Room unavailable at this time' },
            { value: 'capacity_issue', label: 'Capacity or setup mismatch' },
            { value: 'priority_event', label: 'Higher priority event scheduled' },
            { value: 'incomplete_info', label: 'Incomplete or unclear request' },
            { value: 'policy_violation', label: 'Booking policy violation' },
            { value: 'maintenance', label: 'Maintenance / cleaning needed' },
            { value: 'other', label: 'Other reason' },
        ],
        approval: [
            { value: 'standard', label: 'Standard approval' },
            { value: 'priority', label: 'Approved as priority booking' },
            { value: 'with_conditions', label: 'Approved with conditions (see notes)' },
            { value: 'other', label: 'Other (see notes)' },
        ],
        hospitality: [
            { value: 'not_needed', label: 'No longer needed' },
            { value: 'budget_constraints', label: 'Budget constraints' },
            { value: 'meeting_cancelled', label: 'Meeting cancelled' },
            { value: 'change_order', label: 'Want to change order' },
            { value: 'unavailable', label: 'Items unavailable' },
            { value: 'other', label: 'Other reason' },
        ]
    },
    bookingStatus: {
        pending: { label: 'Pending Approval', color: '#D97706', bg: '#FEF3C7', icon: 'clock' },
        confirmed: { label: 'Confirmed', color: '#10B981', bg: '#D1FAE5', icon: 'check' },
        cancelled: { label: 'Cancelled', color: '#EF4444', bg: '#FEE2E2', icon: 'x' },
        completed: { label: 'Completed', color: '#6B7280', bg: '#F3F4F6', icon: 'check' },
        extended: { label: 'Extended', color: '#3B82F6', bg: '#DBEAFE', icon: 'clock' },
        rejected: { label: 'Rejected', color: '#DC2626', bg: '#FEE2E2', icon: 'x' },
    },
    hospitalityStatus: {
        none: { label: 'N/A', color: '#9CA3AF', bg: '#F3F4F6', icon: '-' },
        pending: { label: 'Pending', color: '#D97706', bg: '#FEF3C7', icon: 'clock' },
        approved: { label: 'Approved', color: '#059669', bg: '#D1FAE5', icon: 'check' },
        rejected: { label: 'Rejected', color: '#DC2626', bg: '#FEE2E2', icon: 'x' },
        delivered: { label: 'Delivered', color: '#2563EB', bg: '#DBEAFE', icon: 'gift' },
        cancelled: { label: 'Cancelled', color: '#EF4444', bg: '#FEE2E2', icon: 'x' },
    },
};

let _sb = null;
function initSupabase() {
    if (_sb) return _sb;
    if (typeof supabase === 'undefined') { console.error('Supabase not loaded'); return null; }
    _sb = supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
        auth: { autoRefreshToken: true, persistSession: true, detectSessionInUrl: true }
    });
    return _sb;
}
function getSupabase() { return _sb || initSupabase(); }

// =============================================
// Security Utils
// =============================================
const Security = {
    // Sanitize input - remove dangerous characters
    sanitizeInput: function(str) {
        if (!str) return '';
        return String(str)
            .replace(/[<>]/g, '')
            .replace(/javascript:/gi, '')
            .replace(/on\w+\s*=/gi, '')
            .trim();
    },
    // Sanitize for SQL-like injection prevention
    sanitizeForQuery: function(str) {
        if (!str) return '';
        return String(str)
            .replace(/['";\\]/g, '')
            .replace(/--/g, '')
            .replace(/\/\*/g, '')
            .trim();
    },
    // Validate UUID format
    isValidUUID: function(str) {
        if (!str) return false;
        return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(str);
    },
    // Rate limiter for actions
    _actionTimestamps: {},
    rateLimit: function(actionKey, cooldownMs) {
        if (!cooldownMs) cooldownMs = 2000;
        var now = Date.now();
        var last = this._actionTimestamps[actionKey] || 0;
        if (now - last < cooldownMs) return false;
        this._actionTimestamps[actionKey] = now;
        return true;
    },
    // Validate URL
    isValidURL: function(str) {
        if (!str) return true; // empty is ok
        try { new URL(str); return true; } catch(e) { return false; }
    },
    // CSP nonce for inline scripts (future use)
    nonce: function() {
        var arr = new Uint8Array(16);
        crypto.getRandomValues(arr);
        return Array.from(arr, function(b) { return b.toString(16).padStart(2, '0'); }).join('');
    }
};

// =============================================
// Permissions
// =============================================
const Permissions = {
    has: function(userRole, permission, profile) {
        if (profile && profile.custom_permissions) {
            try {
                var perms = typeof profile.custom_permissions === 'string'
                    ? JSON.parse(profile.custom_permissions) : profile.custom_permissions;
                if (perms[permission] === true) return true;
                if (perms[permission] === false) return false;
            } catch(e) {}
        }
        var allowed = APP_CONFIG.permissions[permission];
        return allowed ? allowed.indexOf(userRole) !== -1 : false;
    },
    canManageBookings: function(role, profile) { return this.has(role, 'cancel_any_booking', profile); },
    canManageHospitality: function(role, profile) { return this.has(role, 'approve_hospitality', profile); },
    canDeliverHospitality: function(role, profile) { return this.has(role, 'deliver_hospitality', profile); },
    canManageRooms: function(role, profile) { return this.has(role, 'manage_rooms', profile); },
    canManageUsers: function(role, profile) { return this.has(role, 'manage_users', profile); },
    canApproveBookings: function(role, profile) { return this.has(role, 'approve_booking', profile); },
    canRejectBookings: function(role, profile) { return this.has(role, 'reject_booking', profile); },
    canViewAllBookings: function(role, profile) { return this.has(role, 'view_all_bookings', profile); },
    canViewActivityLog: function(role, profile) { return this.has(role, 'view_activity_log', profile); },
    canExportData: function(role, profile) { return this.has(role, 'export_data', profile); },
    canExtendAnyBooking: function(role, profile) { return this.has(role, 'extend_any_booking', profile); },
    canCancelAnyHospitality: function(role, profile) { return this.has(role, 'cancel_any_hospitality', profile); },
    canViewHospitalityAnalytics: function(role, profile) { return this.has(role, 'view_hospitality_analytics', profile); },

    // ========== GET BOOKING APPROVERS (admin + manager) ==========
    getBookingApprovers: async function() {
        var sb = getSupabase();
        console.log('[Permissions] ========== FETCHING BOOKING APPROVERS ==========');

        var { data: allUsers, error } = await sb.from('profiles')
            .select('id, full_name, email, role, custom_permissions, is_active')
            .eq('is_active', true);

        if (error || !allUsers) {
            console.error('[Permissions] Error fetching users:', error);
            return [];
        }

        var approvers = [];
        var allowed = APP_CONFIG.permissions.approve_booking || [];

        for (var i = 0; i < allUsers.length; i++) {
            var u = allUsers[i];
            var isApprover = allowed.indexOf(u.role) !== -1;

            // Custom permissions override
            if (u.custom_permissions) {
                try {
                    var perms = typeof u.custom_permissions === 'string'
                        ? JSON.parse(u.custom_permissions) : u.custom_permissions;
                    if (perms.approve_booking === true) isApprover = true;
                    else if (perms.approve_booking === false) isApprover = false;
                } catch(e) {}
            }

            if (isApprover && u.email) {
                approvers.push({
                    id: u.id,
                    full_name: u.full_name || 'Administrator',
                    email: u.email,
                    role: u.role,
                    is_active: u.is_active
                });
            }
        }

        console.log('[Permissions] Booking approvers found:', approvers.length);
        return approvers;
    },
    
    // ========== GET HOSPITALITY APPROVERS ==========
    getHospitalityApprovers: async function() {
        var sb = getSupabase();
        console.log('[Permissions] ========== FETCHING HOSPITALITY APPROVERS ==========');
        
        var { data: allUsers, error } = await sb.from('profiles')
            .select('id, full_name, email, role, custom_permissions, is_active')
            .eq('is_active', true);
        
        if (error) {
            console.error('[Permissions] ❌ Error fetching users:', error);
            return [];
        }

        if (!allUsers) {
            console.warn('[Permissions] ❌ No users found');
            return [];
        }

        console.log('[Permissions] Total active users:', allUsers.length);
        
        var approvers = [];

        for (var i = 0; i < allUsers.length; i++) {
            var u = allUsers[i];
            var isApprover = false;
            var approverType = '';

            // 1️⃣ Check role-based permission (admin can approve by default)
            var allowed = APP_CONFIG.permissions.approve_hospitality || [];
            if (allowed.indexOf(u.role) !== -1) {
                isApprover = true;
                approverType = 'role: ' + u.role;
                console.log('[Permissions] ✅ Found approver:', u.full_name, '-', approverType);
            }
            
            // 2️⃣ Check custom permissions (can override role)
            if (u.custom_permissions) {
                try {
                    var perms = typeof u.custom_permissions === 'string' 
                        ? JSON.parse(u.custom_permissions) 
                        : u.custom_permissions;
                    
                    if (perms.approve_hospitality === true) {
                        isApprover = true;
                        approverType = 'custom permission';
                        console.log('[Permissions] ✅ Found approver:', u.full_name, '-', approverType);
                    } else if (perms.approve_hospitality === false && allowed.indexOf(u.role) !== -1) {
                        // Explicitly denied despite role
                        isApprover = false;
                        console.log('[Permissions] ⛔ Approver explicitly denied:', u.full_name);
                    }
                } catch(e) {
                    console.warn('[Permissions] ⚠️ Error parsing custom permissions for', u.full_name, ':', e.message);
                }
            }

            if (isApprover) {
                approvers.push({
                    id: u.id,
                    full_name: u.full_name || 'Administrator',
                    email: u.email,
                    role: u.role,
                    is_active: u.is_active
                });
            }
        }

        console.log('[Permissions] Final approvers count:', approvers.length);
        if (approvers.length > 0) {
            console.log('[Permissions] Approvers:', approvers.map(a => a.full_name + ' (' + a.email + ')').join(', '));
        } else {
            console.warn('[Permissions] ⚠️ NO APPROVERS FOUND - Hospitality requests will NOT be sent');
        }
        console.log('[Permissions] ========== END FETCH APPROVERS ==========');

        return approvers;
    }
};

// =============================================
// Toast, Loading, Modal
// =============================================
const Toast = {
    container: null,
    init: function() { if (this.container) return; this.container = document.createElement('div'); this.container.className = 'toast-container'; document.body.appendChild(this.container); },
    show: function(type, title, msg, dur) {
        if (!dur) dur = APP_CONFIG.notifications.toastDuration; this.init();
        var icons = { success: '✅', error: '❌', warning: '⚠️', info: 'ℹ️' };
        var t = document.createElement('div'); t.className = 'toast toast-' + type;
        t.innerHTML = '<span class="toast-icon">' + (icons[type] || icons.info) + '</span><div class="toast-content"><div class="toast-title">' + Utils.escapeHtml(title) + '</div><div class="toast-message">' + Utils.escapeHtml(msg) + '</div></div><button class="toast-close" onclick="Toast.remove(this.parentElement)">&times;</button><div class="toast-progress"></div>';
        this.container.appendChild(t);
        var timer = setTimeout(function() { Toast.remove(t); }, dur); t._timer = timer;
        if (this.container.querySelectorAll('.toast').length > 5) this.remove(this.container.querySelector('.toast'));
    },
    remove: function(t) { if (!t || t._removing) return; t._removing = true; clearTimeout(t._timer); t.classList.add('removing'); setTimeout(function() { if (t.parentNode) t.remove(); }, 300); },
    success: function(t, m) { this.show('success', t, m); },
    error: function(t, m) { this.show('error', t, m); },
    warning: function(t, m) { this.show('warning', t, m); },
    info: function(t, m) { this.show('info', t, m); },
};

const Loading = {
    show: function(msg) { if (!msg) msg = 'Loading...'; this.hide(); var o = document.createElement('div'); o.className = 'loading-overlay'; o.id = 'loadingOverlay'; o.innerHTML = '<div class="spinner"></div><div class="loading-text">' + Utils.escapeHtml(msg) + '</div>'; document.body.appendChild(o); },
    hide: function() { var el = document.getElementById('loadingOverlay'); if (el) el.remove(); },
    buttonStart: function(btn, text) { if (!btn) return; btn.disabled = true; btn.setAttribute('data-ot', btn.innerHTML); btn.classList.add('btn-loading'); btn.innerHTML = '<span class="btn-text">' + (text || 'Loading...') + '</span>'; },
    buttonStop: function(btn) { if (!btn) return; btn.disabled = false; btn.classList.remove('btn-loading'); var o = btn.getAttribute('data-ot'); if (o) { btn.innerHTML = o; btn.removeAttribute('data-ot'); } }
};

const Modal = {
    show: function(id) { var m = document.getElementById(id); if (!m) return; m.style.display = 'flex'; requestAnimationFrame(function() { requestAnimationFrame(function() { m.classList.add('active'); }); }); document.body.style.overflow = 'hidden'; m.addEventListener('click', function handler(e) { if (e.target === m) { Modal.hide(id); m.removeEventListener('click', handler); } }); },
    hide: function(id) { var m = document.getElementById(id); if (!m) return; m.classList.remove('active'); document.body.style.overflow = ''; setTimeout(function() { if (!m.classList.contains('active')) m.style.display = 'none'; }, 350); },
    confirm: function(title, msg, onConfirm, opts) {
        if (!opts) opts = {}; var existing = document.getElementById('confirmModal'); if (existing) existing.remove();
        var bc = (opts.type === 'danger') ? 'btn-danger' : 'btn-primary';
        var o = document.createElement('div'); o.className = 'modal-overlay active'; o.id = 'confirmModal';
        o.innerHTML = '<div class="modal modal-sm"><div class="modal-body" style="text-align:center;padding:36px 24px;"><div style="font-size:3rem;margin-bottom:12px;">' + (opts.type === 'danger' ? '⚠️' : '&#10067;') + '</div><h3 style="margin-bottom:8px;">' + Utils.escapeHtml(title) + '</h3><p style="color:var(--text-secondary);font-size:.9rem;margin-bottom:24px;line-height:1.6;white-space:pre-line;">' + Utils.escapeHtml(msg) + '</p><div style="display:flex;gap:10px;justify-content:center;"><button class="btn btn-secondary" id="cCancel">' + (opts.cancelText || 'Cancel') + '</button><button class="btn ' + bc + '" id="cOk">' + (opts.confirmText || 'Confirm') + '</button></div></div></div>';
        document.body.appendChild(o); document.body.style.overflow = 'hidden';
        var close = function() { o.remove(); document.body.style.overflow = ''; };
        document.getElementById('cCancel').onclick = close;
        document.getElementById('cOk').onclick = function() { close(); if (typeof onConfirm === 'function') onConfirm(); };
        o.addEventListener('click', function(e) { if (e.target === o) close(); });
    },
    confirmWithReason: function(title, msg, reasons, onConfirm, opts) {
        if (!opts) opts = {}; var existing = document.getElementById('reasonModal'); if (existing) existing.remove();
        var bc = (opts.type === 'danger') ? 'btn-danger' : 'btn-primary';
        var reasonHtml = '';
        if (reasons && reasons.length) {
            reasonHtml = '<div style="text-align:left;margin-bottom:16px;">' +
                '<label class="form-label">Reason <span class="required">*</span></label>' +
                '<select class="form-control form-select" id="reasonSelect"><option value="">Select a reason...</option>' +
                reasons.map(function(r) { return '<option value="' + Utils.escapeHtml(r.value) + '">' + Utils.escapeHtml(r.label) + '</option>'; }).join('') + '</select>' +
                '<textarea class="form-control" id="reasonDetail" placeholder="Additional notes (optional)..." rows="2" style="margin-top:8px;" maxlength="500"></textarea></div>';
        }
        var o = document.createElement('div'); o.className = 'modal-overlay active'; o.id = 'reasonModal';
        o.innerHTML = '<div class="modal modal-sm"><div class="modal-body" style="padding:36px 24px;"><div style="text-align:center;"><div style="font-size:3rem;margin-bottom:12px;">' + (opts.type === 'danger' ? '⚠️' : '&#10067;') + '</div><h3 style="margin-bottom:8px;">' + Utils.escapeHtml(title) + '</h3><p style="color:var(--text-secondary);font-size:.9rem;margin-bottom:20px;line-height:1.6;white-space:pre-line;">' + Utils.escapeHtml(msg) + '</p></div>' + reasonHtml + '<div style="display:flex;gap:10px;justify-content:center;"><button class="btn btn-secondary" id="rCancel">' + (opts.cancelText || 'Cancel') + '</button><button class="btn ' + bc + '" id="rOk">' + (opts.confirmText || 'Confirm') + '</button></div></div></div>';
        document.body.appendChild(o); document.body.style.overflow = 'hidden';
        var close = function() { o.remove(); document.body.style.overflow = ''; };
        document.getElementById('rCancel').onclick = close;
        document.getElementById('rOk').onclick = function() {
            var sel = document.getElementById('reasonSelect'), det = document.getElementById('reasonDetail');
            if (reasons && reasons.length && sel && !sel.value) { Toast.warning('Required', 'Please select a reason'); return; }
            var selectedLabel = sel && sel.value ? sel.options[sel.selectedIndex].textContent : '';
            var detailText = det ? Security.sanitizeInput(det.value.trim()) : '';
            var fullReason = selectedLabel + (detailText ? ': ' + detailText : '');
            close(); if (typeof onConfirm === 'function') onConfirm(fullReason, sel ? sel.value : '');
        };
        o.addEventListener('click', function(e) { if (e.target === o) close(); });
    },
    prompt: function(title, msg, placeholder, onSubmit, opts) {
        if (!opts) opts = {}; var existing = document.getElementById('promptModal'); if (existing) existing.remove();
        var o = document.createElement('div'); o.className = 'modal-overlay active'; o.id = 'promptModal';
        o.innerHTML = '<div class="modal modal-sm"><div class="modal-body" style="padding:28px 24px;"><h3 style="margin-bottom:8px;">' + Utils.escapeHtml(title) + '</h3><p style="color:var(--text-secondary);font-size:.88rem;margin-bottom:16px;">' + Utils.escapeHtml(msg) + '</p><div class="form-group"><input type="' + (opts.inputType || 'text') + '" class="form-control" id="promptInput" placeholder="' + Utils.escapeHtml(placeholder || '') + '" maxlength="500"></div><div style="display:flex;gap:10px;justify-content:flex-end;"><button class="btn btn-secondary" id="pCancel">Cancel</button><button class="btn btn-primary" id="pOk">' + (opts.submitText || 'Submit') + '</button></div></div></div>';
        document.body.appendChild(o); document.body.style.overflow = 'hidden';
        var close = function() { o.remove(); document.body.style.overflow = ''; };
        document.getElementById('pCancel').onclick = close;
        document.getElementById('pOk').onclick = function() { var val = Security.sanitizeInput(document.getElementById('promptInput').value); close(); if (typeof onSubmit === 'function') onSubmit(val); };
        o.addEventListener('click', function(e) { if (e.target === o) close(); });
    }
};

// =============================================
// Utils
// =============================================
const Utils = {
    formatDate: function(d) { if (!d) return ''; try { var date = new Date(d + (d.indexOf('T') >= 0 ? '' : 'T00:00:00')); return isNaN(date.getTime()) ? d : date.toLocaleDateString('en-US', { year:'numeric', month:'long', day:'numeric', weekday:'short' }); } catch(e) { return d; } },
    formatDateShort: function(d) { if (!d) return ''; try { var date = new Date(d + (d.indexOf('T') >= 0 ? '' : 'T00:00:00')); return isNaN(date.getTime()) ? d : date.toLocaleDateString('en-US', { year:'numeric', month:'short', day:'numeric' }); } catch(e) { return d; } },
    formatDateFromTimestamp: function(ts) { if (!ts) return ''; try { var date = new Date(ts); return isNaN(date.getTime()) ? '' : date.toLocaleDateString('en-US', { year:'numeric', month:'long', day:'numeric' }); } catch(e) { return ''; } },
    formatTime: function(t) { if (!t) return ''; var p = t.split(':'), h = parseInt(p[0]), m = p[1]; return (h === 0 ? 12 : h > 12 ? h - 12 : h) + ':' + m + ' ' + (h >= 12 ? 'PM' : 'AM'); },
    formatRelativeTime: function(d) { if (!d) return ''; try { var diff = Date.now() - new Date(d).getTime(), mins = Math.floor(diff / 60000); if (mins < 1) return 'Just now'; if (mins < 60) return mins + 'm ago'; var hrs = Math.floor(diff / 3600000); if (hrs < 24) return hrs + 'h ago'; var days = Math.floor(diff / 86400000); if (days < 7) return days + 'd ago'; return this.formatDateShort(d); } catch(e) { return ''; } },
    getTodayDate: function() { var n = new Date(); return n.getFullYear() + '-' + String(n.getMonth()+1).padStart(2,'0') + '-' + String(n.getDate()).padStart(2,'0'); },
    getCurrentTime: function() { var n = new Date(); return String(n.getHours()).padStart(2,'0') + ':' + String(n.getMinutes()).padStart(2,'0'); },
    generateTimeSlots: function(sH, eH, iv) { if (sH === undefined) sH = APP_CONFIG.booking.startHour; if (eH === undefined) eH = APP_CONFIG.booking.endHour; if (iv === undefined) iv = APP_CONFIG.booking.timeSlotMinutes; var s = []; for (var h = sH; h < eH; h++) for (var m = 0; m < 60; m += iv) { var t = String(h).padStart(2,'0') + ':' + String(m).padStart(2,'0'); s.push({ value:t, label:this.formatTime(t) }); } var lt = String(eH).padStart(2,'0') + ':00'; s.push({ value:lt, label:this.formatTime(lt) }); return s; },
    isWorkingDay: function(dateStr) { var d = new Date(dateStr + 'T00:00:00'); return APP_CONFIG.booking.workingDays.indexOf(d.getDay()) !== -1; },
    generateRecurringDates: function(startDate, recurrenceType, endDate) { var dates = [], current = new Date(startDate + 'T00:00:00'), end = new Date(endDate + 'T00:00:00'); var maxDates = 365; while (current <= end && dates.length < maxDates) { var dateStr = current.toISOString().split('T')[0]; if (APP_CONFIG.booking.workingDays.indexOf(current.getDay()) !== -1) { dates.push(dateStr); } switch(recurrenceType) { case 'daily': current.setDate(current.getDate()+1); break; case 'weekly': current.setDate(current.getDate()+7); break; case 'biweekly': current.setDate(current.getDate()+14); break; case 'monthly': current.setMonth(current.getMonth()+1); break; default: return dates; } } return dates; },
    calculateDuration: function(start, end) { if (!start || !end) return ''; var sp = start.split(':'), ep = end.split(':'); var mins = (parseInt(ep[0])*60+parseInt(ep[1])) - (parseInt(sp[0])*60+parseInt(sp[1])); if (mins <= 0) return ''; var h = Math.floor(mins/60), m = mins%60; return h === 0 ? m + ' min' : m === 0 ? h + 'h' : h + 'h ' + m + 'm'; },
    isValidSQUEmail: function(e) { if (!e) return false; var email = e.trim().toLowerCase(); for (var i = 0; i < APP_CONFIG.allowedDomains.length; i++) { if (email.endsWith(APP_CONFIG.allowedDomains[i])) return true; } return false; },
    getEmailDomainHint: function() { return APP_CONFIG.allowedDomains.join(' or '); },
    escapeHtml: function(t) { if (!t) return ''; var d = document.createElement('div'); d.textContent = String(t); return d.innerHTML; },
    truncate: function(t, max) { if (!max) max = 50; return (!t || t.length <= max) ? (t || '') : t.substring(0, max) + '...'; },
    getInitials: function(n) { if (!n) return '?'; return n.split(' ').filter(function(w){return w;}).map(function(w){return w[0];}).slice(0,2).join('').toUpperCase(); },
    getStatusBadge: function(s) { var c = APP_CONFIG.bookingStatus[s] || APP_CONFIG.bookingStatus.confirmed; return '<span class="badge" style="background:'+c.bg+';color:'+c.color+';"><span class="badge-dot" style="background:'+c.color+';"></span> '+c.label+'</span>'; },
    getRoleBadge: function(r) { var c = APP_CONFIG.roles[r] || APP_CONFIG.roles.user; return '<span class="badge" style="background:'+c.color+'15;color:'+c.color+';">'+c.label+'</span>'; },
    getHospitalityBadge: function(s) { var c = APP_CONFIG.hospitalityStatus[s] || APP_CONFIG.hospitalityStatus.none; return '<span class="badge" style="background:'+c.bg+';color:'+c.color+';">'+c.label+'</span>'; },
    generateGoogleCalendarLink: function(b) {
        var s = (b.booking_date||'').replace(/-/g,'') + 'T' + (b.start_time||'').replace(/:/g,'') + '00';
        var e = (b.booking_date||'').replace(/-/g,'') + 'T' + (b.end_time||'').replace(/:/g,'') + '00';
        return 'https://calendar.google.com/calendar/render?' + new URLSearchParams({ action:'TEMPLATE', text:b.title||'Meeting', dates:s+'/'+e, details:b.description||'', location:(b.room_name||'')+' - '+APP_CONFIG.university, ctz:'Asia/Muscat' }).toString();
    },
    debounce: function(fn, w) { if (!w) w = 300; var t; return function() { var a = arguments, self = this; clearTimeout(t); t = setTimeout(function() { fn.apply(self, a); }, w); }; },
    exportToCSV: function(data, fn) {
        if (!data || !data.length) return;
        var h = Object.keys(data[0]), rows = ['\uFEFF' + h.join(',')];
        for (var i = 0; i < data.length; i++) { var row = []; for (var j = 0; j < h.length; j++) row.push('"' + String(data[i][h[j]]||'').replace(/"/g,'""') + '"'); rows.push(row.join(',')); }
        var blob = new Blob([rows.join('\n')], { type:'text/csv;charset=utf-8;' });
        var l = document.createElement('a'); l.href = URL.createObjectURL(blob); l.download = fn || 'export.csv'; l.click();
    },
    storage: {
        set: function(k,v) { try { localStorage.setItem('con_'+k, JSON.stringify(v)); } catch(e){} },
        get: function(k,d) { try { var i = localStorage.getItem('con_'+k); return i ? JSON.parse(i) : (d||null); } catch(e) { return d||null; } },
        clear: function() { Object.keys(localStorage).filter(function(k){return k.indexOf('con_')===0;}).forEach(function(k){localStorage.removeItem(k);}); }
    }
};

// =============================================
// Email Service - v3.2 FIXED for hosting
// KEY FIX: Proper send method, no-cors, duplicate prevention
// =============================================
const EmailService = {
    _sentTracker: {},
    _sending: false,

    _resetTracker: function() {
        this._sentTracker = {};
        console.log('[Email] Tracker reset');
    },

    _getKey: function(action, email) {
        return action + '::' + (email || '').toLowerCase().trim();
    },

    _send: function(payload) {
        var primaryEmail = '';
        if (payload.user && payload.user.email) primaryEmail = payload.user.email;
        else if (payload.recipients && payload.recipients.length) primaryEmail = payload.recipients[0].email;
        else if (payload.attendees && payload.attendees.length) primaryEmail = payload.attendees[0].email;

        var key = this._getKey(payload.action, primaryEmail);

        // Check for duplicate within same session
        if (this._sentTracker[key]) {
            console.log('[Email] ⏭️ SKIPPED duplicate:', payload.action, primaryEmail);
            return Promise.resolve({ success: true, method: 'skipped_duplicate' });
        }
        this._sentTracker[key] = true;

        // Clear tracker entry after 30 seconds (longer for production)
        var self = this;
        setTimeout(function() { delete self._sentTracker[key]; }, 30000);

        console.log('[Email] 📨 Sending:', payload.action, 'to:', primaryEmail);

        return new Promise(function(resolve) {
            var jsonStr = JSON.stringify(payload);

            // Method 1: Try fetch with no-cors (works on hosting)
            var sendViaFetch = function() {
                return fetch(APPS_SCRIPT_URL, {
                    method: 'POST',
                    mode: 'no-cors',
                    headers: { 'Content-Type': 'text/plain;charset=UTF-8' },
                    body: jsonStr
                }).then(function() {
                    console.log('[Email] ✅ Sent via fetch:', payload.action);
                    resolve({ success: true, method: 'fetch' });
                }).catch(function(err) {
                    console.warn('[Email] Fetch attempt failed:', err.message);
                    throw err;
                });
            };

            // Method 2: Fallback with sendBeacon
            var sendViaBeacon = function() {
                try {
                    var blob = new Blob([jsonStr], { type: 'text/plain;charset=UTF-8' });
                    var sent = navigator.sendBeacon(APPS_SCRIPT_URL, blob);
                    console.log('[Email] ✅ Beacon sent:', payload.action, 'Result:', sent);
                    resolve({ success: sent, method: 'beacon' });
                } catch(e) {
                    console.warn('[Email] ❌ Beacon failed:', e.message);
                    resolve({ success: false, method: 'beacon_failed' });
                }
            };

            // Method 3: Image pixel fallback (for very restrictive environments)
            var sendViaImage = function() {
                try {
                    var encoded = encodeURIComponent(btoa(jsonStr));
                    var img = new Image();
                    img.onload = function() { 
                        console.log('[Email] ✅ Image loaded');
                        resolve({ success: true, method: 'image' }); 
                    };
                    img.onerror = function() { 
                        console.log('[Email] ✅ Image fire-and-forget');
                        resolve({ success: true, method: 'image_fire_forget' }); 
                    };
                    img.src = APPS_SCRIPT_URL + '?data=' + encoded + '&t=' + Date.now();
                    // Auto-resolve after 3s regardless
                    setTimeout(function() { resolve({ success: true, method: 'image_timeout' }); }, 3000);
                } catch(e) {
                    console.warn('[Email] ❌ Image failed:', e.message);
                    resolve({ success: false, method: 'image_failed' });
                }
            };

            // Execute: try fetch first, fallback to beacon, then image
            sendViaFetch().catch(function(err) {
                console.warn('[Email] 🔄 Fetch failed, trying beacon:', err.message);
                sendViaBeacon();
            });

            // Safety timeout - always resolve after 8 seconds
            setTimeout(function() {
                resolve({ success: true, method: 'timeout_safety' });
            }, 8000);
        });
    },

    sendBookingConfirmation: function(bData, profile) {
        return this._send({
            action: 'sendBookingConfirmation',
            booking: bData,
            user: { email: profile.email, name: profile.full_name || profile.name || '' },
            calendarLink: Utils.generateGoogleCalendarLink(bData),
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    // ========== Booking Approval Request (to admins/managers) ==========
    sendBookingApprovalRequest: async function(bData, excludeUserId) {
        try {
            var approvers = await Permissions.getBookingApprovers();
            var recipients = [];
            for (var i = 0; i < approvers.length; i++) {
                if (approvers[i].id !== excludeUserId && approvers[i].email) {
                    recipients.push({
                        name: approvers[i].full_name,
                        email: approvers[i].email,
                        role: approvers[i].role
                    });
                }
            }
            if (recipients.length === 0) {
                console.warn('[Email] No booking approvers found');
                return { success: false, reason: 'no_approvers' };
            }
            var result = await this._send({
                action: 'sendBookingApprovalRequest',
                booking: bData,
                recipients: recipients,
                designer: APP_CONFIG.designer,
                appName: APP_CONFIG.university
            });
            return Object.assign({ recipientCount: recipients.length, recipients: recipients }, result);
        } catch (e) {
            console.error('[Email] Booking approval request error:', e);
            return { success: false, error: e.message };
        }
    },

    // ========== Booking Approval Update (to booker) ==========
    sendBookingApprovalUpdate: function(bData, status, handledBy, notes) {
        // Add `user` key so _send can extract primaryEmail for dedup tracking
        var bookerEmail = bData.booker_email || bData.organizer_email || bData.organizerEmail || '';
        var bookerName  = bData.booker_name  || bData.organizer_name  || bData.organizerName  || '';
        return this._send({
            action: 'sendBookingApprovalUpdate',
            booking: bData,
            user: { email: bookerEmail, name: bookerName },
            status: status,        // 'approved' | 'rejected' | 'pending'
            handledBy: handledBy || '',
            notes: notes || '',
            calendarLink: status === 'approved' ? Utils.generateGoogleCalendarLink(bData) : '',
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    sendInvitation: function(bData, attendees) {
        if (!attendees || !attendees.length) return Promise.resolve({ success: true });
        return this._send({
            action: 'sendInvitation',
            booking: bData,
            attendees: attendees,
            calendarLink: Utils.generateGoogleCalendarLink(bData),
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    sendCancellation: function(bData, recipients) {
        if (!recipients || !recipients.length) return Promise.resolve({ success: true });
        return this._send({
            action: 'sendCancellation',
            booking: bData,
            recipients: recipients,
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    sendCancellationToAll: async function(bData, bookingId, cancelledBy) {
        var sb = getSupabase();
        var allRecipients = [];

        if (bData.booker_email) {
            allRecipients.push({ email: bData.booker_email, name: bData.booker_name || '' });
        }

        if (bookingId) {
            try {
                var invRes = await sb.from('booking_invitations').select('email, name').eq('booking_id', bookingId);
                if (invRes.data) {
                    for (var i = 0; i < invRes.data.length; i++) {
                        if (invRes.data[i].email) {
                            allRecipients.push({ email: invRes.data[i].email, name: invRes.data[i].name || '' });
                        }
                    }
                }
            } catch(e) { console.warn('[Email] Failed to get invitees:', e); }
        }

        // Deduplicate by email
        var seen = {};
        var unique = [];
        for (var j = 0; j < allRecipients.length; j++) {
            var em = allRecipients[j].email.toLowerCase().trim();
            if (!seen[em]) {
                seen[em] = true;
                unique.push(allRecipients[j]);
            }
        }

        if (unique.length === 0) return;

        return this._send({
            action: 'sendCancellation',
            booking: {
                title: bData.title || '',
                room_name: bData.room_name || '',
                booking_date: bData.booking_date || bData.date || '',
                start_time: bData.start_time || bData.startTime || '',
                end_time: bData.end_time || bData.endTime || '',
                reason: bData.reason || 'Cancelled',
                cancelled_by: cancelledBy || '',
                hospitality_requested: bData.hospitality_requested || false
            },
            recipients: unique,
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    sendHospitalityUpdate: function(bData, status, handledBy, notes) {
        return this._send({
            action: 'sendHospitalityUpdate',
            booking: {
                title: bData.title || '',
                booker_name: bData.booker_name || bData.organizer_name || '',
                booker_email: bData.booker_email || bData.organizer_email || '',
                room_name: bData.room_name || '',
                booking_date: bData.booking_date || '',
                start_time: bData.start_time || '',
                end_time: bData.end_time || '',
                hospitality_details: bData.hospitality_details || ''
            },
            status: status,
            handledBy: handledBy || '',
            notes: notes || '',
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    },

    sendHospitalityRequest: function(bData, recipients) {
        console.log('[Email] 🔔 Preparing hospitality request...');
        console.log('[Email] Recipients count:', recipients ? recipients.length : 0);
        
        if (!recipients || !recipients.length) {
            console.warn('[Email] ⚠️ No recipients provided for hospitality request');
            return Promise.resolve({ success: false, reason: 'no_recipients' });
        }

        var payload = {
            action: 'sendHospitalityRequest',
            booking: {
                id: bData.booking_id || '',
                title: bData.title || '',
                description: bData.description || '',
                room_name: bData.room_name || '',
                room_location: bData.room_location || '',
                booking_date: bData.booking_date || bData.date || '',
                start_time: bData.start_time || bData.startTime || '',
                end_time: bData.end_time || bData.endTime || '',
                hospitality_details: bData.hospitality_details || '',
                attendees_count: bData.attendees_count || 1,
                booker_name: bData.booker_name || bData.organizer_name || '',
                booker_email: bData.booker_email || bData.organizer_email || ''
            },
            recipients: recipients,
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        };

        console.log('[Email] 📦 Hospitality payload prepared for', recipients.length, 'recipients');

        return this._send(payload).then(function(result) {
            console.log('[Email] 📨 Hospitality request send result:', result);
            return result;
        }).catch(function(err) {
            console.error('[Email] ❌ Hospitality request send error:', err);
            return { success: false, error: err.message };
        });
    },

    sendHospitalityRequestToApprovers: async function(bData, excludeUserId) {
        try {
            console.log('[Hospitality] ========== GETTING APPROVERS FOR REQUEST ==========');
            console.log('[Hospitality] Booking Title:', bData.title);
            console.log('[Hospitality] Excluding User ID:', excludeUserId);
            
            var approvers = await Permissions.getHospitalityApprovers();
            
            console.log('[Hospitality] Approvers found:', approvers.length);

            if (!approvers || approvers.length === 0) {
                console.warn('[Hospitality] ❌ NO APPROVERS CONFIGURED');
                return { 
                    success: false, 
                    reason: 'no_approvers',
                    message: 'No hospitality approvers configured in the system'
                };
            }

            var recipients = [];
            for (var i = 0; i < approvers.length; i++) {
                var u = approvers[i];
                if (u.id !== excludeUserId && u.email && u.email.trim()) {
                    recipients.push({
                        name: u.full_name || 'Administrator',
                        email: u.email,
                        role: u.role,
                        id: u.id
                    });
                }
            }

            console.log('[Hospitality] Recipients after filtering:', recipients.length);
            if (recipients.length > 0) {
                console.log('[Hospitality] Recipients list:', recipients.map(r => r.name + ' (' + r.email + ')').join(', '));
            }

            if (recipients.length === 0) {
                console.warn('[Hospitality] ❌ NO VALID EMAIL RECIPIENTS');
                return { 
                    success: false, 
                    reason: 'no_valid_recipients',
                    message: 'No approvers with valid email addresses'
                };
            }

            console.log('[Hospitality] 📨 Sending hospitality requests to approvers...');
            var result = await this.sendHospitalityRequest(bData, recipients);
            
            console.log('[Hospitality] 📊 Send result:', result);
            console.log('[Hospitality] ========== END APPROVERS PROCESS ==========');

            if (!result || !result.success) {
                console.error('[Hospitality] ❌ Send failed:', result);
                return { 
                    success: false, 
                    reason: 'send_failed',
                    message: 'Failed to send hospitality request'
                };
            }

            return { 
                success: true, 
                recipientCount: recipients.length,
                recipients: recipients,
                message: 'Hospitality request sent to ' + recipients.length + ' approver(s)'
            };
            
        } catch (e) {
            console.error('[Hospitality] ❌ ERROR:', e);
            return { 
                success: false, 
                error: e.message,
                message: 'Error sending hospitality request'
            };
        }
    },

    sendHospitalityToHosts: async function(bData, excludeUserId) {
        var sb = getSupabase();
        var hostsRes = await sb.from('profiles').select('id, full_name, email').eq('role', 'host').eq('is_active', true);
        var recipients = (hostsRes.data || [])
            .filter(function(u) { return u.email && u.id !== excludeUserId; })
            .map(function(u) { return { name: u.full_name, email: u.email, role: 'host' }; });
        if (recipients.length === 0) {
            console.log('[Email] No hosts found for hospitality notification');
            return;
        }
        return this.sendHospitalityRequest(bData, recipients);
    },

    // ========== COMPREHENSIVE: Notify booker + all approvers about hospitality status changes ==========
    sendHospitalityUpdateToAll: async function(bData, status, handledBy, notes) {
        try {
            EmailService._resetTracker();
            
            // 1. Notify the booker
            if (bData.booker_email) {
                console.log('[Email] Notifying booker about hospitality', status);
                await this.sendHospitalityUpdate(bData, status, handledBy, notes);
            }

            // 2. Notify all approvers (so they know the status changed)
            var approvers = await Permissions.getHospitalityApprovers();
            if (approvers && approvers.length > 0) {
                for (var i = 0; i < approvers.length; i++) {
                    var approver = approvers[i];
                    // Skip the person who handled it (they already know)
                    if (approver.email === bData.booker_email) continue;
                    console.log('[Email] Notifying approver:', approver.full_name, 'about hospitality', status);
                    await this._send({
                        action: 'sendHospitalityUpdate',
                        booking: {
                            title: bData.title || '',
                            booker_name: bData.booker_name || '',
                            booker_email: approver.email,
                            room_name: bData.room_name || '',
                            booking_date: bData.booking_date || '',
                            start_time: bData.start_time || '',
                            end_time: bData.end_time || '',
                            hospitality_details: bData.hospitality_details || ''
                        },
                        status: status,
                        handledBy: handledBy || '',
                        notes: notes || '',
                        designer: APP_CONFIG.designer,
                        appName: APP_CONFIG.university
                    });
                }
            }
        } catch(e) {
            console.warn('[Email] sendHospitalityUpdateToAll failed:', e);
        }
    },

    // ========== Send cancellation to ALL relevant parties (booker + invitees + approvers if hospitality) ==========
    sendCancellationToAllParties: async function(bData, bookingId, cancelledBy) {
        var sb = getSupabase();
        var allRecipients = [];

        // Add booker
        if (bData.booker_email) {
            allRecipients.push({ email: bData.booker_email, name: bData.booker_name || '' });
        }

        // Add invitees
        if (bookingId) {
            try {
                var invRes = await sb.from('booking_invitations').select('email, name').eq('booking_id', bookingId);
                if (invRes.data) {
                    for (var i = 0; i < invRes.data.length; i++) {
                        if (invRes.data[i].email) {
                            allRecipients.push({ email: invRes.data[i].email, name: invRes.data[i].name || '' });
                        }
                    }
                }
            } catch(e) { console.warn('[Email] Failed to get invitees:', e); }
        }

        // Add hospitality approvers if hospitality was requested
        if (bData.hospitality_requested) {
            try {
                var approvers = await Permissions.getHospitalityApprovers();
                if (approvers) {
                    for (var j = 0; j < approvers.length; j++) {
                        allRecipients.push({ email: approvers[j].email, name: approvers[j].full_name || '' });
                    }
                }
            } catch(e) { console.warn('[Email] Failed to get approvers:', e); }
        }

        // Deduplicate by email
        var seen = {};
        var unique = [];
        for (var k = 0; k < allRecipients.length; k++) {
            var em = allRecipients[k].email.toLowerCase().trim();
            if (!seen[em]) {
                seen[em] = true;
                unique.push(allRecipients[k]);
            }
        }

        if (unique.length === 0) return;

        return this._send({
            action: 'sendCancellation',
            booking: {
                title: bData.title || '',
                room_name: bData.room_name || '',
                booking_date: bData.booking_date || bData.date || '',
                start_time: bData.start_time || bData.startTime || '',
                end_time: bData.end_time || bData.endTime || '',
                reason: bData.reason || 'Cancelled',
                cancelled_by: cancelledBy || '',
                hospitality_requested: bData.hospitality_requested || false
            },
            recipients: unique,
            designer: APP_CONFIG.designer,
            appName: APP_CONFIG.university
        });
    }
};

// =============================================
// BookingActions - with rate limiting and proper email flow
// =============================================
const BookingActions = {
    cancelBooking: function(bookingId, booking, currentUser, onSuccess) {
        if (!Security.rateLimit('cancel_' + bookingId, 3000)) {
            Toast.warning('Please Wait', 'Processing previous request...');
            return;
        }

        var hasActiveHosp = booking && booking.hospitality_requested &&
            ['pending','approved'].indexOf(booking.hospitality_status) !== -1;
        var msg = 'Are you sure you want to cancel this booking?\nAll invitees will be notified via email.';
        if (hasActiveHosp) msg += '\n\nNote: Active hospitality (' + booking.hospitality_status + ') will also be cancelled.';

        Modal.confirmWithReason('Cancel Booking', msg, APP_CONFIG.cancellationReasons.booking,
            async function(reason) {
                Loading.show('Cancelling...');
                try {
                    var res = await getSupabase().rpc('cancel_booking', { p_booking_id: bookingId, p_reason: reason || 'Cancelled' });
                    Loading.hide();
                    if (res.error || !(res.data && res.data.success)) {
                        Toast.error('Error', (res.data && res.data.message) || (res.error && res.error.message) || 'Failed');
                        return;
                    }
                    Toast.success('Cancelled', 'Booking cancelled successfully.');

                    // Reset tracker ONCE before sending all emails for this action
                    EmailService._resetTracker();

                    // Send cancellation email to ALL (booker + invitees)
                    var emailData = {
                        title: booking.title || '',
                        room_name: booking.room_name || '',
                        booking_date: booking.booking_date || booking.date || '',
                        start_time: booking.start_time || booking.startTime || '',
                        end_time: booking.end_time || booking.endTime || '',
                        reason: reason,
                        booker_email: booking.booker_email || '',
                        booker_name: booking.booker_name || '',
                        hospitality_requested: booking.hospitality_requested || false
                    };
                    await EmailService.sendCancellationToAll(emailData, bookingId, currentUser ? currentUser.full_name : '');

                    // If hospitality was active, send separate notification
                    if (hasActiveHosp && booking.booker_email) {
                        await EmailService.sendHospitalityUpdate(emailData, 'cancelled', currentUser ? currentUser.full_name : '', 'Cancelled due to booking cancellation');
                    }

                    if (typeof onSuccess === 'function') onSuccess();
                } catch(err) { Loading.hide(); Toast.error('Error', err.message); }
            },
            { confirmText: 'Yes, Cancel', cancelText: 'Keep', type: 'danger' }
        );
    },
    cancelHospitality: function(bookingId, bookingTitle, onSuccess) {
        if (!Security.rateLimit('cancel_hosp_' + bookingId, 3000)) {
            Toast.warning('Please Wait', 'Processing previous request...');
            return;
        }
        Modal.confirmWithReason('Cancel Hospitality',
            'Cancel hospitality for "' + bookingTitle + '"?\nThe booking remains active.',
            APP_CONFIG.cancellationReasons.hospitality,
            async function(reason) {
                Loading.show('Cancelling hospitality...');
                var res = await getSupabase().rpc('cancel_hospitality', { p_booking_id: bookingId, p_reason: reason || 'Cancelled' });
                Loading.hide();
                if (res.data && res.data.success) { Toast.success('Done', 'Hospitality cancelled.'); if (typeof onSuccess === 'function') onSuccess(); }
                else Toast.error('Error', (res.data && res.data.message) || 'Failed');
            },
            { type: 'danger', confirmText: 'Cancel Hospitality', cancelText: 'Keep' }
        );
    }
};

// =============================================
// Sidebar
// =============================================
const Sidebar = {
    toggle: function() { var sb = document.getElementById('sidebar'); if (sb) sb.classList.toggle('active'); var ov = document.getElementById('sidebarOverlay'); if (ov) ov.classList.toggle('active'); },
    close: function() { var sb = document.getElementById('sidebar'); if (sb) sb.classList.remove('active'); var ov = document.getElementById('sidebarOverlay'); if (ov) ov.classList.remove('active'); },
    render: function(page, profile) {
        var role = (profile && profile.role) || 'user';
        var canMngBookings = Permissions.canManageBookings(role, profile);
        var canMngRooms    = Permissions.canManageRooms(role, profile);
        var canApproveBk   = Permissions.canApproveBookings(role, profile);
        var canViewAll     = Permissions.canViewAllBookings(role, profile);
        var canViewLog     = Permissions.canViewActivityLog(role, profile);
        var isAdmin        = Permissions.canManageUsers(role, profile);
        var canHosp        = Permissions.canManageHospitality(role, profile) || Permissions.canDeliverHospitality(role, profile);
        var canManage      = canMngBookings || canMngRooms || canApproveBk || canViewLog || isAdmin;

        var hospSection = '';
        if (canHosp) {
            var hl = Permissions.canManageHospitality(role, profile) ? 'Hospitality Management' : 'My Preparations';
            hospSection = '<div class="nav-section"><div class="nav-section-title">Hospitality</div><div class="nav-item"><a href="hospitality.html" class="nav-link '+(page==='hospitality'?'active':'')+'"><span class="nav-icon">&#9749;</span><span>'+hl+'</span></a></div></div>';
        }
        var mgmtSection = '';
        if (canManage) {
            mgmtSection = '<div class="nav-section"><div class="nav-section-title">Management</div>';
            if (canApproveBk) mgmtSection += '<div class="nav-item"><a href="pending-approvals.html" class="nav-link '+(page==='pending-approvals'?'active':'')+'"><span class="nav-icon">⏳</span><span>Pending Approvals</span></a></div>';
            if (canMngRooms) mgmtSection += '<div class="nav-item"><a href="manage-rooms.html" class="nav-link '+(page==='manage-rooms'?'active':'')+'"><span class="nav-icon">&#127970;</span><span>Manage Rooms</span></a></div>';
            if (isAdmin) mgmtSection += '<div class="nav-item"><a href="manage-users.html" class="nav-link '+(page==='manage-users'?'active':'')+'"><span class="nav-icon">&#128101;</span><span>Manage Users</span></a></div>';
            if (canViewLog) mgmtSection += '<div class="nav-item"><a href="activity-log.html" class="nav-link '+(page==='activity-log'?'active':'')+'"><span class="nav-icon">&#128221;</span><span>Activity Log</span></a></div>';
            mgmtSection += '</div>';
        }
        return '<div class="sidebar-overlay" id="sidebarOverlay" onclick="Sidebar.close()"></div>' +
        '<aside class="sidebar" id="sidebar"><div class="sidebar-header"><div class="sidebar-logo"><img src="'+SQU_LOGO+'" alt="Logo" onerror="this.parentElement.innerHTML=\'&#127973;\'"></div>' +
        '<div class="sidebar-title"><h2>'+APP_CONFIG.appName+'</h2><span>'+APP_CONFIG.universityShort+'</span></div></div>' +
        '<nav class="sidebar-nav">' +
        '<div class="nav-section"><div class="nav-section-title">Main</div><div class="nav-item"><a href="dashboard.html" class="nav-link '+(page==='dashboard'?'active':'')+'"><span class="nav-icon">&#128202;</span><span>Dashboard</span></a></div><div class="nav-item"><a href="calendar.html" class="nav-link '+(page==='calendar'?'active':'')+'"><span class="nav-icon">&#128197;</span><span>Calendar</span></a></div><div class="nav-item"><a href="analytics.html" class="nav-link '+(page==='analytics'?'active':'')+'"><span class="nav-icon">&#128200;</span><span>Analytics</span></a></div></div>' +
        '<div class="nav-section"><div class="nav-section-title">Bookings</div><div class="nav-item"><a href="book-room.html" class="nav-link '+(page==='book-room'?'active':'')+'"><span class="nav-icon">&#10133;</span><span>Book a Room</span></a></div><div class="nav-item"><a href="my-bookings.html" class="nav-link '+(page==='my-bookings'?'active':'')+'"><span class="nav-icon">&#128203;</span><span>My Bookings</span></a></div><div class="nav-item"><a href="my-hospitality.html" class="nav-link '+(page==='my-hospitality'?'active':'')+'"><span class="nav-icon">&#9749;</span><span>My Hospitality</span></a></div>' +
        (canViewAll ? '<div class="nav-item"><a href="all-bookings.html" class="nav-link '+(page==='all-bookings'?'active':'')+'"><span class="nav-icon">&#128218;</span><span>All Bookings</span></a></div>' : '') + '</div>' +
        hospSection + mgmtSection +
        '<div class="nav-section"><div class="nav-section-title">Account</div><div class="nav-item"><a href="profile.html" class="nav-link '+(page==='profile'?'active':'')+'"><span class="nav-icon">👤</span><span>Profile</span></a></div></div>' +
        '</nav><div class="sidebar-footer"><div class="sidebar-user" onclick="window.location.href=\'profile.html\'"><div class="sidebar-avatar">'+Utils.getInitials(profile?profile.full_name:'')+'</div><div class="sidebar-user-info"><div class="sidebar-user-name">'+Utils.escapeHtml(profile?profile.full_name:'User')+'</div><div class="sidebar-user-role">'+((APP_CONFIG.roles[role]||{}).label||'User')+'</div></div></div><button class="sidebar-logout" onclick="Auth.logout()">&#128682; Sign Out</button></div></aside>';
    }
};

const Header = {
    render: function(title, subtitle) {
        return '<header class="top-header"><div class="header-left"><button class="sidebar-toggle" onclick="Sidebar.toggle()">&#9776;</button><div class="page-title-header"><h2>'+Utils.escapeHtml(title)+'</h2>'+(subtitle?'<p>'+Utils.escapeHtml(subtitle)+'</p>':'')+'</div></div>' +
        '<div class="header-right"><button class="header-btn" onclick="NotificationsPanel.toggle()" title="Notifications">&#128276;<span class="notification-dot d-none" id="notifDot"></span></button><button class="header-btn" onclick="window.location.href=\'book-room.html\'" title="New Booking">&#10133;</button></div></header>';
    }
};

// =============================================
// Notifications Panel
// =============================================
const NotificationsPanel = {
    isOpen: false,
    toggle: function() { this.isOpen ? this.close() : this.open(); },
    open: async function() {
        var p = document.getElementById('notificationsPanel');
        if (!p) { p = document.createElement('div'); p.className='notifications-panel'; p.id='notificationsPanel'; document.body.appendChild(p);
            var ov = document.createElement('div'); ov.className='sidebar-overlay'; ov.id='notifOverlay'; ov.onclick=function(){NotificationsPanel.close();}; document.body.appendChild(ov); }
        p.classList.add('active'); var ov2 = document.getElementById('notifOverlay'); if(ov2)ov2.classList.add('active'); this.isOpen = true; await this.load();
    },
    close: function() { var p=document.getElementById('notificationsPanel'); if(p)p.classList.remove('active'); var ov=document.getElementById('notifOverlay'); if(ov)ov.classList.remove('active'); this.isOpen=false; },
    load: async function() {
        var p = document.getElementById('notificationsPanel'); if(!p)return;
        var sb = getSupabase(); var res = await sb.auth.getUser(); var user = res.data.user; if(!user)return;
        var nRes = await sb.from('notifications').select('*').eq('user_id', user.id).order('created_at',{ascending:false}).limit(50);
        var n = nRes.data || [];
        var iconMap = { booking:'&#128197;', success:'✅', warning:'⚠️', cancellation:'❌', info:'ℹ️' };
        var content = n.length ? n.map(function(x) {
            return '<div class="notification-item"><div class="notification-icon-wrapper '+Utils.escapeHtml(x.type)+'">'+(iconMap[x.type]||'&#128276;')+'</div><div class="notification-content"><div class="notification-title">'+Utils.escapeHtml(x.title)+'</div><div class="notification-text">'+Utils.escapeHtml(x.message)+'</div><div class="notification-time">'+Utils.formatRelativeTime(x.created_at)+'</div></div><button class="btn btn-xs btn-ghost" onclick="NotificationsPanel.markRead(\''+Utils.escapeHtml(x.id)+'\')" title="Dismiss">&times;</button></div>';
        }).join('') : '<div class="empty-state" style="padding:40px"><div class="empty-state-icon">&#128276;</div><p>No notifications</p></div>';
        p.innerHTML = '<div class="modal-header"><h3 class="modal-title">Notifications</h3><div style="display:flex;gap:8px;">'+(n.length?'<button class="btn btn-xs btn-ghost" onclick="NotificationsPanel.markAllRead()">Clear all</button>':'')+'<button class="modal-close" onclick="NotificationsPanel.close()">&times;</button></div></div><div style="overflow-y:auto;flex:1;">'+content+'</div>';
        this.updateBadge(n.length);
    },
    markRead: async function(id) { if (!Security.isValidUUID(id)) return; await getSupabase().from('notifications').delete().eq('id',id); await this.load(); },
    markAllRead: async function() { var sb=getSupabase(); var res=await sb.auth.getUser(); if(res.data.user) await sb.from('notifications').delete().eq('user_id',res.data.user.id); await this.load(); Toast.success('Done','Cleared'); },
    updateBadge: function(c) { var d=document.getElementById('notifDot'); if(d)d.classList.toggle('d-none',c===0); },
    checkUnread: async function() { try { var sb=getSupabase(); var res=await sb.auth.getUser(); if(!res.data.user)return; var cRes=await sb.from('notifications').select('*',{count:'exact',head:true}).eq('user_id',res.data.user.id); this.updateBadge(cRes.count||0); } catch(e){} },
    cleanupOldNotifications: async function() { try { var sb=getSupabase(); var res=await sb.auth.getUser(); if(!res.data.user)return; await sb.from('notifications').delete().eq('user_id',res.data.user.id).lt('created_at',new Date(Date.now()-7*86400000).toISOString()); } catch(e){} }
};

// =============================================
// Protected Page Init
// =============================================
async function initProtectedPage(pageName, pageTitle, pageSubtitle) {
    var sb = initSupabase(); if(!sb) { window.location.href='login.html'; return null; }
    var sessionRes = await sb.auth.getSession(); var session = sessionRes.data.session;
    if(!session) { window.location.href='login.html'; return null; }
    var profileRes = await sb.from('profiles').select('*').eq('id',session.user.id).single();
    var profile = profileRes.data;
    if(profileRes.error||!profile) { await sb.auth.signOut(); window.location.href='login.html'; return null; }
    if(!profile.is_active) { Toast.error('Disabled','Account disabled'); await sb.auth.signOut(); setTimeout(function(){window.location.href='login.html';},2000); return null; }
    await sb.from('profiles').update({last_login:new Date().toISOString()}).eq('id',profile.id);
    var sc = document.getElementById('sidebarContainer'); if(sc)sc.innerHTML=Sidebar.render(pageName,profile);
    var hc = document.getElementById('headerContainer'); if(hc)hc.innerHTML=Header.render(pageTitle,pageSubtitle||'');
    setTimeout(function(){NotificationsPanel.checkUnread();},1000);
    setTimeout(function(){NotificationsPanel.cleanupOldNotifications();},3000);
    setInterval(function(){NotificationsPanel.checkUnread();},30000);
    return { session:session, profile:profile, supabase:sb };
}

function checkPermission(uRole,rRole) { var h={user:1,host:2,manager:3,admin:4}; return (h[uRole]||0)>=(h[rRole]||999); }

// =============================================
// requireRole — Now respects custom_permissions
// =============================================
// If `r` is one of: 'manager', 'admin' — we map it to the equivalent
// permission set. A user passes if EITHER their role passes the hierarchy
// check OR they have at least one matching custom permission granted.
// This means custom_permissions can grant page-level access to lower roles.
function requireRole(p, r) {
    // First: standard role hierarchy
    if (checkPermission(p.role, r)) return true;

    // Then: custom_permissions override
    // Map a "role requirement" to the page-level permissions that grant access
    var roleToPerms = {
        manager: ['view_all_bookings','cancel_any_booking','approve_booking',
                  'reject_booking','manage_rooms','view_activity_log','export_data',
                  'extend_any_booking','approve_hospitality','deliver_hospitality'],
        admin:   ['manage_users','reset_user_password']
    };
    var perms = roleToPerms[r] || [];
    for (var i = 0; i < perms.length; i++) {
        if (Permissions.has(p.role, perms[i], p)) return true;
    }

    Toast.error('Access Denied', 'No permission');
    setTimeout(function(){ window.location.href='dashboard.html'; }, 1500);
    return false;
}

// =============================================
// requirePermission — preferred granular gate
// =============================================
// Use this for new code. Pass a single permission key OR an array (any-match).
function requirePermission(p, permission) {
    var keys = Array.isArray(permission) ? permission : [permission];
    for (var i = 0; i < keys.length; i++) {
        if (Permissions.has(p.role, keys[i], p)) return true;
    }
    Toast.error('Access Denied', 'You do not have permission to access this page.');
    setTimeout(function(){ window.location.href='dashboard.html'; }, 1500);
    return false;
}

// Convenience: silent permission check (no redirect, no toast)
function hasPermission(p, permission) {
    if (!p) return false;
    var keys = Array.isArray(permission) ? permission : [permission];
    for (var i = 0; i < keys.length; i++) {
        if (Permissions.has(p.role, keys[i], p)) return true;
    }
    return false;
}

var RealtimeManager = {
    channels: [],
    subscribeToBookings: function(cb) { var sb=getSupabase(); if(!sb)return; var ch=sb.channel('bk-'+Date.now()).on('postgres_changes',{event:'*',schema:'public',table:'bookings'},function(p){if(typeof cb==='function')cb(p);}).subscribe(); this.channels.push(ch); },
    subscribeToNotifications: function(userId) { var sb=getSupabase(); if(!sb)return; var ch=sb.channel('n-'+userId).on('postgres_changes',{event:'INSERT',schema:'public',table:'notifications',filter:'user_id=eq.'+userId},function(){NotificationsPanel.checkUnread();}).subscribe(); this.channels.push(ch); },
    unsubscribeAll: function() { var sb=getSupabase(); for(var i=0;i<this.channels.length;i++){if(sb)sb.removeChannel(this.channels[i]);} this.channels=[]; }
};

console.log('%c'+APP_CONFIG.appNameFull+' v'+APP_CONFIG.version,'color:#6366F1;font-weight:bold;font-size:14px;');
console.log('%cDesigned by: '+APP_CONFIG.designer,'color:#8B5CF6;font-size:12px;');