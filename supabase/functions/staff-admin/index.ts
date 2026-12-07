// staff-admin: makes and looks after staff logins, for the People screen.
// Only someone whose role has the people.manage right can use it (Shravan, as owner).
//
// The app calls it with supabase.functions.invoke('staff-admin', body: {action, staff_id, password?}).
//   create_login   makes the login for a staff member who has a phone number and no login yet
//   set_password   sets a new password, and moves the login to the person's current phone number
//                  (a forgotten password, or a new phone)
// Both make the password themselves when none is sent, and return it once so Shravan can pass it on.
// It is temporary: the person chooses their own at the next login (user_metadata.temp_password).
//   turn_off       stops the login and marks the person inactive (someone who left)
//   turn_on        lets the login in again
//
// It is deployed with the gateway's token check off and checks the caller here instead, by asking
// Supabase Auth whose token it is. That works with both the legacy and the new API keys.
import { createClient } from 'npm:@supabase/supabase-js@2';

// Supabase gives every function its project's keys. New projects have the publishable and secret keys
// (JSON lists, the 'default' entry); older ones the anon and service_role keys, which are being retired.
function defaultKey(listName: string, legacyName: string): string {
  try {
    const list = JSON.parse(Deno.env.get(listName) ?? '{}') as Record<string, unknown>;
    if (typeof list.default === 'string' && list.default) return list.default;
  } catch {
    // not set on this project; use the legacy key
  }
  return Deno.env.get(legacyName) ?? '';
}

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const ANON_KEY = defaultKey('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY');
const SERVICE_KEY = defaultKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');
const LOGIN_DOMAIN = 'staff.stgreenenergy.in';
const MIN_PASSWORD = 8;
const FOREVER = '876000h'; // about 100 years: how Supabase Auth writes a block with no end date

type Action = 'create_login' | 'set_password' | 'turn_off' | 'turn_on';
const ACTIONS: readonly string[] = ['create_login', 'set_password', 'turn_off', 'turn_on'];

// Easy to read out on a call: "arka" and six digits. Since request R95 (7 Dec 2026) it is the person's
// password until whoever manages people sets another: nobody changes their own, so no login is marked as
// holding a temporary password any more.
function makePassword(): string {
  const n = crypto.getRandomValues(new Uint32Array(1))[0] % 900000;
  return `arka${100000 + n}`;
}

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!SUPABASE_URL || !ANON_KEY || !SERVICE_KEY) return reply(500, { error: 'not_configured' });

  const authHeader = req.headers.get('Authorization') ?? '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : '';
  if (!token) return reply(401, { error: 'not_logged_in' });

  // 1. Who is asking, and may they manage people? Checked with the caller's own login.
  const asCaller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: caller, error: callerError } = await asCaller.auth.getUser(token);
  if (callerError || !caller.user) return reply(401, { error: 'not_logged_in' });
  const { data: allowed, error: rightError } = await asCaller.rpc('has_right', { p_right: 'people.manage' });
  if (rightError || allowed !== true) return reply(403, { error: 'not_allowed' });

  // 2. What they asked for.
  let input: { action?: unknown; staff_id?: unknown; password?: unknown };
  try {
    input = await req.json();
  } catch {
    return reply(400, { error: 'bad_request' });
  }
  if (typeof input.action !== 'string' || !ACTIONS.includes(input.action) || typeof input.staff_id !== 'string') {
    return reply(400, { error: 'bad_request' });
  }
  const action = input.action as Action;
  const sent = typeof input.password === 'string' ? input.password : '';
  if (sent && sent.length < MIN_PASSWORD) return reply(400, { error: 'password_too_short', min: MIN_PASSWORD });
  const password = sent || makePassword();

  // 3. Do it with the service key, which only this function holds.
  const admin = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: staff, error: staffError } = await admin
    .from('staff')
    .select('id, name, phone, auth_user_id, active')
    .eq('id', input.staff_id)
    .maybeSingle();
  if (staffError) return reply(500, { error: 'database', detail: staffError.message });
  if (!staff) return reply(404, { error: 'no_such_staff' });

  const { data: by } = await asCaller.rpc('current_staff_id');
  const log = (what: string) =>
    admin.from('activity_log').insert({
      by_staff: by ?? null,
      action: `login.${what}`,
      ref_table: 'staff',
      ref_id: staff.id,
      detail: { name: staff.name },
    });
  // a forgotten-password request is answered once a new password exists
  const closeRequests = () =>
    admin
      .from('notifications')
      .update({ read_at: new Date().toISOString() })
      .eq('kind', 'password_reset')
      .eq('ref_id', staff.id)
      .is('read_at', null);

  if (action === 'create_login') {
    if (staff.auth_user_id) return reply(409, { error: 'login_exists' });
    if (!staff.phone) return reply(400, { error: 'phone_missing' });
    const { data, error } = await admin.auth.admin.createUser({
      email: `${staff.phone}@${LOGIN_DOMAIN}`,
      password,
      email_confirm: true,
      user_metadata: { name: staff.name, temp_password: false },
    });
    if (error || !data.user) return reply(400, { error: 'login_not_made', detail: error?.message });
    // The database links a new login to its staff row by the phone number; this makes sure of it.
    await admin.from('staff').update({ auth_user_id: data.user.id }).eq('id', staff.id).is('auth_user_id', null);
    await closeRequests();
    await log('created');
    return reply(200, { ok: true, password });
  }

  if (!staff.auth_user_id) return reply(400, { error: 'no_login_yet' });
  if (action === 'turn_off' && staff.auth_user_id === caller.user.id) return reply(400, { error: 'not_your_own' });
  if (action === 'set_password' && !staff.phone) return reply(400, { error: 'phone_missing' });

  const attributes =
    action === 'set_password'
      ? { password, email: `${staff.phone}@${LOGIN_DOMAIN}`, email_confirm: true, user_metadata: { temp_password: false } }
      : action === 'turn_off'
        ? { ban_duration: FOREVER }
        : { ban_duration: 'none' };
  const { error } = await admin.auth.admin.updateUserById(staff.auth_user_id, attributes);
  if (error) return reply(400, { error: 'login_not_changed', detail: error.message });
  if (action !== 'set_password') {
    await admin.from('staff').update({ active: action === 'turn_on' }).eq('id', staff.id);
  }
  if (action === 'set_password') await closeRequests();
  await log(action === 'set_password' ? 'password_set' : action === 'turn_off' ? 'turned_off' : 'turned_on');
  return reply(200, action === 'set_password' ? { ok: true, password } : { ok: true });
});
