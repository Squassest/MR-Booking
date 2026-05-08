/**
 * SQU Meeting Room Booking System v6.0
 * Authentication System - Full English
 * Added: @student.squ.edu.om support, admin password reset
 * Designed by: Hisham Al Haimli
 */

const Auth = {
    async login(email, password) {
        if (!email || !password) return { success: false, message: 'Please enter email and password' };
        if (!Utils.isValidSQUEmail(email)) return { success: false, message: 'Only ' + Utils.getEmailDomainHint() + ' email addresses are allowed' };
        const sb = getSupabase(); if (!sb) return { success: false, message: 'Connection error' };
        const { data, error } = await sb.auth.signInWithPassword({ email: email.trim().toLowerCase(), password });
        if (error) {
            const msgs = { 'Invalid login credentials': 'Invalid email or password', 'Email not confirmed': 'Please verify your email first', 'Too many requests': 'Too many attempts. Please wait.' };
            return { success: false, message: msgs[error.message] || 'Login failed: ' + error.message };
        }
        if (!data.user || !data.session) return { success: false, message: 'Login failed. Please try again.' };
        const { data: profile } = await sb.from('profiles').select('*').eq('id', data.user.id).single();
        if (profile && !profile.is_active) { await sb.auth.signOut(); return { success: false, message: 'Your account has been disabled. Contact admin.' }; }
        if (profile) await sb.from('profiles').update({ last_login: new Date().toISOString() }).eq('id', data.user.id);
        return { success: true, message: 'Login successful', user: data.user, session: data.session, profile };
    },
    async register(formData) {
        const { email, password, confirmPassword, fullName, phone, department } = formData;
        const errors = [];
        if (!fullName || fullName.trim().length < 3) errors.push('Full name is required (min 3 characters)');
        if (!email) errors.push('Email is required');
        else if (!Utils.isValidSQUEmail(email)) errors.push('Only ' + Utils.getEmailDomainHint() + ' email addresses are allowed');
        if (!password) errors.push('Password is required');
        else if (password.length < 6) errors.push('Password must be at least 6 characters');
        if (password !== confirmPassword) errors.push('Passwords do not match');
        if (errors.length) return { success: false, message: errors.join('. ') };
        const sb = getSupabase(); if (!sb) return { success: false, message: 'Connection error' };
        const { data, error } = await sb.auth.signUp({
            email: email.trim().toLowerCase(), password,
            options: { data: { full_name: fullName.trim(), phone: phone?.trim() || '', department: department?.trim() || '' },
                emailRedirectTo: window.location.origin + '/login.html' }
        });
        if (error) {
            const msgs = { 'User already registered': 'This email is already registered', 'Password should be at least 6 characters': 'Password must be at least 6 characters' };
            return { success: false, message: msgs[error.message] || 'Registration failed: ' + error.message };
        }
        return { success: true, message: !data.session ? 'Account created! Please check your email to verify.' : 'Account created successfully!', needsConfirmation: !data.session, user: data.user };
    },
    async logout() {
        try { RealtimeManager.unsubscribeAll(); Utils.storage.clear(); const sb = getSupabase(); if (sb) await sb.auth.signOut(); } catch (e) {}
        window.location.href = 'login.html';
    },
    async resetPassword(email) {
        if (!email) return { success: false, message: 'Please enter your email' };
        if (!Utils.isValidSQUEmail(email)) return { success: false, message: 'Only ' + Utils.getEmailDomainHint() + ' emails allowed' };
        const sb = getSupabase(); const { error } = await sb.auth.resetPasswordForEmail(email.trim().toLowerCase(), { redirectTo: window.location.origin + '/login.html?reset=true' });
        return error ? { success: false, message: 'Failed to send reset link' } : { success: true, message: 'Password reset link sent to your email' };
    },
    async updatePassword(newPassword) {
        if (!newPassword || newPassword.length < 6) return { success: false, message: 'Password must be at least 6 characters' };
        const { error } = await getSupabase().auth.updateUser({ password: newPassword });
        return error ? { success: false, message: 'Failed to update password' } : { success: true, message: 'Password updated successfully' };
    },
    // Admin: reset another user's password via Supabase Admin API (RPC)
    async adminResetUserPassword(userId, newPassword) {
        if (!newPassword || newPassword.length < 6) return { success: false, message: 'Password must be at least 6 characters' };
        const { data, error } = await getSupabase().rpc('admin_reset_user_password', {
            p_user_id: userId,
            p_new_password: newPassword
        });
        if (error) return { success: false, message: error.message };
        return data || { success: false, message: 'Unknown error' };
    },
    async getSession() { const sb = getSupabase(); if (!sb) return null; const { data: { session } } = await sb.auth.getSession(); return session; },
    async getCurrentUser() { const sb = getSupabase(); if (!sb) return null; const { data: { user } } = await sb.auth.getUser(); return user; },
    async getProfile() { const user = await this.getCurrentUser(); if (!user) return null; const { data } = await getSupabase().from('profiles').select('*').eq('id', user.id).single(); return data; },
    async updateProfile(updates) {
        const user = await this.getCurrentUser(); if (!user) return { success: false, message: 'Please login first' };
        const allowed = ['full_name', 'phone', 'department', 'job_title'];
        const clean = {}; for (const k of allowed) { if (updates[k] !== undefined) clean[k] = typeof updates[k] === 'string' ? updates[k].trim() : updates[k]; }
        if (!Object.keys(clean).length) return { success: false, message: 'No data to update' };
        const { error } = await getSupabase().from('profiles').update(clean).eq('id', user.id);
        return error ? { success: false, message: 'Failed to update profile' } : { success: true, message: 'Profile updated successfully' };
    },
    async redirectIfLoggedIn(to) { if (!to) to = 'dashboard.html'; const s = await this.getSession(); if (s) { window.location.href = to; return true; } return false; },
};

function showFieldError(fieldId, message) {
    const field = document.getElementById(fieldId); if (!field) return;
    field.classList.add('error');
    const existing = field.closest('.input-wrapper')?.parentElement.querySelector('.form-error') || field.parentElement.querySelector('.form-error');
    if (existing) existing.remove();
    const err = document.createElement('div'); err.className = 'form-error'; err.innerHTML = '⚠️ ' + message;
    (field.closest('.input-wrapper') || field).parentElement.appendChild(err);
}
function clearFieldError(fieldId) {
    const field = document.getElementById(fieldId); if (!field) return; field.classList.remove('error');
    const err = (field.closest('.input-wrapper') || field).parentElement.querySelector('.form-error'); if (err) err.remove();
}
function clearFormErrors(form) { if (!form) return; form.querySelectorAll('.error').forEach(function(e) { e.classList.remove('error'); }); form.querySelectorAll('.form-error').forEach(function(e) { e.remove(); }); }
function togglePassword(fieldId) { var f = document.getElementById(fieldId); if (!f) return; var btn = f.parentElement.querySelector('.password-toggle'); f.type = f.type === 'password' ? 'text' : 'password'; if (btn) btn.textContent = f.type === 'password' ? 'Show' : 'Hide'; }
function updatePasswordStrength(password) {
    var bar = document.getElementById('passwordStrength'), txt = document.getElementById('passwordStrengthText'); if (!bar) return;
    var s = 0; if (password.length >= 6) s++; if (password.length >= 8) s++; if (/[A-Z]/.test(password)) s++; if (/[0-9]/.test(password)) s++; if (/[^A-Za-z0-9]/.test(password)) s++;
    var labels = ['', 'Weak', 'Fair', 'Good', 'Strong', 'Very Strong'];
    var colors = ['', '#EF4444', '#F59E0B', '#3B82F6', '#10B981', '#059669'];
    bar.style.width = (s / 5) * 100 + '%'; bar.style.background = colors[s] || '';
    if (txt) { txt.textContent = password ? labels[s] || '' : ''; txt.style.color = colors[s] || ''; }
}

function initLoginPage() {
    initSupabase(); var form = document.getElementById('loginForm'); if (!form) return;
    Auth.redirectIfLoggedIn();
    form.addEventListener('submit', async function(e) {
        e.preventDefault(); clearFormErrors(form);
        var email = document.getElementById('loginEmail')?.value;
        var password = document.getElementById('loginPassword')?.value;
        var btn = form.querySelector('button[type="submit"]');
        var hasErr = false;
        if (!email) { showFieldError('loginEmail', 'Email is required'); hasErr = true; }
        else if (!Utils.isValidSQUEmail(email)) { showFieldError('loginEmail', 'Only ' + Utils.getEmailDomainHint() + ' emails allowed'); hasErr = true; }
        if (!password) { showFieldError('loginPassword', 'Password is required'); hasErr = true; }
        if (hasErr) return;
        Loading.buttonStart(btn, 'Signing in...');
        var result = await Auth.login(email, password);
        if (result.success) { Toast.success('Welcome!', result.message); setTimeout(function() { window.location.href = 'dashboard.html'; }, 800); }
        else { Toast.error('Login Failed', result.message); Loading.buttonStop(btn); }
    });
    document.getElementById('forgotPasswordLink')?.addEventListener('click', function(e) { e.preventDefault(); showForgotModal(); });
}

function initRegisterPage() {
    initSupabase(); var form = document.getElementById('registerForm'); if (!form) return;
    Auth.redirectIfLoggedIn();
    form.addEventListener('submit', async function(e) {
        e.preventDefault(); clearFormErrors(form);
        var formData = { fullName: document.getElementById('regFullName')?.value, email: document.getElementById('regEmail')?.value,
            phone: document.getElementById('regPhone')?.value || '', department: document.getElementById('regDepartment')?.value || '',
            password: document.getElementById('regPassword')?.value, confirmPassword: document.getElementById('regConfirmPassword')?.value };
        var btn = form.querySelector('button[type="submit"]');
        var hasErr = false;
        if (!formData.fullName || formData.fullName.trim().length < 3) { showFieldError('regFullName', 'Full name required (min 3 chars)'); hasErr = true; }
        if (!formData.email) { showFieldError('regEmail', 'Email is required'); hasErr = true; }
        else if (!Utils.isValidSQUEmail(formData.email)) { showFieldError('regEmail', 'Only ' + Utils.getEmailDomainHint() + ' emails allowed'); hasErr = true; }
        if (!formData.password) { showFieldError('regPassword', 'Password is required'); hasErr = true; }
        else if (formData.password.length < 6) { showFieldError('regPassword', 'Min 6 characters'); hasErr = true; }
        if (formData.password && formData.confirmPassword && formData.password !== formData.confirmPassword) { showFieldError('regConfirmPassword', 'Passwords do not match'); hasErr = true; }
        if (hasErr) return;
        Loading.buttonStart(btn, 'Creating account...');
        var result = await Auth.register(formData);
        if (result.success) {
            if (result.needsConfirmation) {
                var container = form.closest('.auth-card');
                container.innerHTML = '<div style="text-align:center;padding:20px 0;">' +
                    '<div style="font-size:3.5rem;margin-bottom:16px;">✉️</div>' +
                    '<h2 style="margin-bottom:10px;">Check Your Email</h2>' +
                    '<p style="color:var(--text-secondary);margin-bottom:8px;">A verification link has been sent to:</p>' +
                    '<p style="font-weight:700;color:var(--primary);font-size:1.05rem;margin-bottom:20px;">' + Utils.escapeHtml(formData.email) + '</p>' +
                    '<div style="background:var(--info-light);border-radius:var(--radius-md);padding:14px;margin-bottom:20px;text-align:left;">' +
                    '<p style="color:#1E40AF;font-size:.83rem;line-height:1.7;">' +
                    '• Open your email and click the verification link<br>' +
                    '• Check spam/junk folder if not found<br>' +
                    '• After verification, you can sign in</p></div>' +
                    '<a href="login.html" class="btn btn-primary btn-block">Go to Sign In</a></div>';
            } else { Toast.success('Welcome!', result.message); setTimeout(function() { window.location.href = 'dashboard.html'; }, 800); }
        } else { Toast.error('Registration Failed', result.message); Loading.buttonStop(btn); }
    });

    var emailInput = document.getElementById('regEmail');
    if (emailInput) emailInput.addEventListener('blur', function() {
        if (this.value && !Utils.isValidSQUEmail(this.value)) showFieldError('regEmail', 'Only ' + Utils.getEmailDomainHint() + ' emails allowed');
        else clearFieldError('regEmail');
    });

    var confirmInput = document.getElementById('regConfirmPassword');
    if (confirmInput) confirmInput.addEventListener('blur', function() {
        var pw = document.getElementById('regPassword')?.value;
        if (this.value && pw && this.value !== pw) showFieldError('regConfirmPassword', 'Passwords do not match');
        else clearFieldError('regConfirmPassword');
    });

    document.getElementById('regPassword')?.addEventListener('input', function() { updatePasswordStrength(this.value); });
}

function showForgotModal() {
    document.getElementById('forgotPasswordModal')?.remove();
    var ov = document.createElement('div'); ov.className = 'modal-overlay active'; ov.id = 'forgotPasswordModal';
    ov.innerHTML = '<div class="modal modal-sm"><div class="modal-header"><h3 class="modal-title">Reset Password</h3><button class="modal-close" onclick="document.getElementById(\'forgotPasswordModal\').remove()">&times;</button></div>' +
        '<div class="modal-body"><p style="color:var(--text-secondary);font-size:.88rem;margin-bottom:16px;">Enter your university email to receive a reset link.</p>' +
            '<div class="form-group"><label class="form-label">Email</label><div class="input-wrapper"><input type="email" class="form-control has-icon" id="forgotEmail" placeholder="example@squ.edu.om"><span class="input-icon">✉️</span></div>' +
            '<span class="form-hint">Accepts ' + Utils.getEmailDomainHint() + '</span></div></div>' +
        '<div class="modal-footer"><button class="btn btn-secondary" onclick="document.getElementById(\'forgotPasswordModal\').remove()">Cancel</button>' +
            '<button class="btn btn-primary" id="forgotSubmitBtn" onclick="handleForgotPassword()">Send Reset Link</button></div></div>';
    document.body.appendChild(ov);
    ov.addEventListener('click', function(e) { if (e.target === ov) ov.remove(); });
}

async function handleForgotPassword() {
    var email = document.getElementById('forgotEmail')?.value;
    if (!email) { Toast.warning('Required', 'Please enter your email'); return; }
    if (!Utils.isValidSQUEmail(email)) { Toast.warning('Invalid', 'Only ' + Utils.getEmailDomainHint() + ' emails allowed'); return; }
    var btn = document.getElementById('forgotSubmitBtn'); Loading.buttonStart(btn);
    var result = await Auth.resetPassword(email);
    if (result.success) { Toast.success('Sent', result.message); document.getElementById('forgotPasswordModal')?.remove(); }
    else { Toast.error('Error', result.message); Loading.buttonStop(btn); }
}

document.addEventListener('DOMContentLoaded', function() {
    initSupabase();
    var page = window.location.pathname.split('/').pop() || 'index.html';
    if (page === 'login.html') initLoginPage();
    else if (page === 'register.html') initRegisterPage();
});