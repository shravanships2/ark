// drive: tests the Google Drive connection, for Settings (sprint 3a, docs/build-15.md 4.1).
//
// The app calls it with supabase.functions.invoke('drive', body: {action}).
//   status   which of the connection's secrets are set: yes or no for each, never a value. Any signed-in
//            person of the team.
//   test     uploads a small text file to the Drive folder and returns its link. Only someone whose role
//            has the settings.edit right.
// The secrets (set in GitHub, passed on by the database workflow, never in code or chat):
//   GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET   the OAuth client made for Arka
//   GOOGLE_REFRESH_TOKEN                     the refresh token of developerstgreen@gmail.com
//   DRIVE_FOLDER_ID                          the folder Arka writes into
// The steps to make them are in docs/ACCOUNTS.md.
//
// Answers: status {"ready", "missing", "secrets"}; test {"id", "name", "link"}; errors {"error": code}
// with not_logged_in, not_allowed, secrets_missing, invalid_grant, google_auth_failed, folder_not_found,
// upload_failed, unknown_action, bad_request.
//
// It is deployed with the gateway's token check off and checks the caller here, as staff-admin does.
import { createClient } from 'npm:@supabase/supabase-js@2';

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
const SECRET_NAMES = ['GOOGLE_CLIENT_ID', 'GOOGLE_CLIENT_SECRET', 'GOOGLE_REFRESH_TOKEN', 'DRIVE_FOLDER_ID'] as const;
type SecretName = (typeof SECRET_NAMES)[number];
const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const UPLOAD_URL =
  'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&supportsAllDrives=true&fields=id,name,webViewLink';
const IST_OFFSET_MS = 330 * 60 * 1000;

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

function readSecrets(): Record<SecretName, string> {
  const out = {} as Record<SecretName, string>;
  for (const n of SECRET_NAMES) out[n] = (Deno.env.get(n) ?? '').trim();
  return out;
}

// A short-lived access token from the refresh token.
async function accessToken(s: Record<SecretName, string>): Promise<{ token?: string; error?: string }> {
  let res: Response;
  try {
    res = await fetch(TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        client_id: s.GOOGLE_CLIENT_ID,
        client_secret: s.GOOGLE_CLIENT_SECRET,
        refresh_token: s.GOOGLE_REFRESH_TOKEN,
        grant_type: 'refresh_token',
      }),
    });
  } catch {
    return { error: 'google_auth_failed' };
  }
  const body = (await res.json().catch(() => ({}))) as Record<string, unknown>;
  if (res.ok && typeof body.access_token === 'string') return { token: body.access_token };
  // invalid_grant: the refresh token was withdrawn or has expired, and a new one has to be made
  return { error: body.error === 'invalid_grant' ? 'invalid_grant' : 'google_auth_failed' };
}

// One small text file into the folder, in a single request (Drive's multipart upload).
async function uploadTest(
  token: string,
  folder: string,
  by: string,
): Promise<{ file?: { id: string; name: string; link: string }; error?: string }> {
  const now = new Date();
  const ist = new Date(now.getTime() + IST_OFFSET_MS).toISOString().slice(0, 16).replace('T', ' ');
  const name = `Arka Drive test ${ist}.txt`;
  const text = `Arka reached this folder.\r\nTested by ${by} on ${ist} (India time).\r\nThis file can be deleted.\r\n`;
  const boundary = `arka${crypto.randomUUID().replaceAll('-', '')}`;
  const body = [
    `--${boundary}`,
    'Content-Type: application/json; charset=UTF-8',
    '',
    JSON.stringify({ name, parents: [folder], mimeType: 'text/plain' }),
    `--${boundary}`,
    'Content-Type: text/plain; charset=UTF-8',
    '',
    text,
    `--${boundary}--`,
    '',
  ].join('\r\n');
  let res: Response;
  try {
    res = await fetch(UPLOAD_URL, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': `multipart/related; boundary=${boundary}` },
      body,
    });
  } catch {
    return { error: 'upload_failed' };
  }
  const out = (await res.json().catch(() => ({}))) as Record<string, unknown>;
  if (res.ok && typeof out.id === 'string') {
    return {
      file: {
        id: out.id,
        name: typeof out.name === 'string' ? out.name : name,
        link: typeof out.webViewLink === 'string' ? out.webViewLink : `https://drive.google.com/file/d/${out.id}/view`,
      },
    };
  }
  if (res.status === 404) return { error: 'folder_not_found' };
  if (res.status === 401) return { error: 'google_auth_failed' };
  console.error('drive upload refused', res.status);
  return { error: 'upload_failed' };
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!SUPABASE_URL || !ANON_KEY) return reply(500, { error: 'not_configured' });

  // 1. Who is asking. Checked with the caller's own login.
  const authHeader = req.headers.get('Authorization') ?? '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : '';
  if (!token) return reply(401, { error: 'not_logged_in' });
  const asCaller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: caller, error: callerError } = await asCaller.auth.getUser(token);
  if (callerError || !caller.user) return reply(401, { error: 'not_logged_in' });

  // 2. What they asked for.
  let input: { action?: unknown };
  try {
    input = await req.json();
  } catch {
    return reply(400, { error: 'bad_request' });
  }
  const secrets = readSecrets();
  const missing = SECRET_NAMES.filter((n) => !secrets[n]);

  if (input.action === 'status') {
    const set: Record<string, boolean> = {};
    for (const n of SECRET_NAMES) set[n] = Boolean(secrets[n]);
    return reply(200, { ready: missing.length === 0, missing, secrets: set });
  }
  if (input.action !== 'test') return reply(400, { error: 'unknown_action' });

  // 3. The test: Settings only.
  const { data: allowed, error: rightError } = await asCaller.rpc('has_right', { p_right: 'settings.edit' });
  if (rightError || allowed !== true) return reply(403, { error: 'not_allowed' });
  if (missing.length > 0) return reply(409, { error: 'secrets_missing', missing });

  const { data: me } = await asCaller.from('staff').select('name').eq('auth_user_id', caller.user.id).maybeSingle();
  const by = typeof me?.name === 'string' && me.name ? me.name : 'Arka';

  const access = await accessToken(secrets);
  if (!access.token) return reply(502, { error: access.error ?? 'google_auth_failed' });
  const done = await uploadTest(access.token, secrets.DRIVE_FOLDER_ID, by);
  if (!done.file) return reply(502, { error: done.error ?? 'upload_failed' });
  return reply(200, done.file);
});
