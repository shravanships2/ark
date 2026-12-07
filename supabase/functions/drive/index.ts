// drive: the Google Drive connection. It tests it for Settings (sprint 3a, docs/build-15.md 4.1) and, since
// request R95 (7 Dec 2026), keeps the roof design PDFs of SuryaX: one PDF per plan, private to the Drive
// account, its link written on the plan. Arka's database holds no PDF, only the link.
//
// The app calls it with supabase.functions.invoke('drive', body: {action}).
//   status        which of the connection's secrets are set: yes or no for each, never a value. Any signed-in
//                 person of the team.
//   test          uploads a small text file to the Drive folder and returns its link. Only someone whose role
//                 has the settings.edit right.
//   roof_pdf_get  {action, plan}: the PDF of a roof plan, as bytes, for whoever sees the plan's lead (the row
//                 security of roof_plans decides). Arka opens it on the lead page.
// SuryaX sends a PDF as the request's body:
//   POST drive?action=roof_pdf&plan=<plan id>&version=<n>, Content-Type application/pdf.
//   Whoever may save the plan (roof_plan_pdf_ready decides). The PDF goes into the folder "Roof designs" of
//   the Drive folder, named by the lead's code and name; the next PDF of the same plan replaces the file. Then
//   roof_plan_pdf_set writes the link. Answers {id, name, link, version}.
// It answers the browser's preflight, because SuryaX is a web view.
// The secrets (set in GitHub, passed on by the database workflow, never in code or chat):
//   GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET   the OAuth client made for Arka
//   GOOGLE_REFRESH_TOKEN                     the refresh token of developerstgreen@gmail.com
//   DRIVE_FOLDER_ID                          the folder Arka writes into
// The steps to make them are in docs/ACCOUNTS.md.
//
// Answers: status {"ready", "missing", "secrets"}; test {"id", "name", "link"}; errors {"error": code}
// with not_logged_in, not_allowed, secrets_missing, invalid_grant, google_auth_failed, folder_not_found,
// upload_failed, unknown_action, bad_request; for the roof PDFs also not_found, suryax_off, not_staff,
// not_a_pdf, too_big, no_pdf, download_failed, link_not_saved.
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
const FILES_URL = 'https://www.googleapis.com/drive/v3/files';
const UPLOAD_BASE = 'https://www.googleapis.com/upload/drive/v3/files';
const FILE_FIELDS = 'uploadType=multipart&supportsAllDrives=true&fields=id,name,webViewLink';
const ROOF_FOLDER = 'Roof designs';
const MAX_PDF = 12 * 1024 * 1024;
// SuryaX runs in a web view: the browser asks first (OPTIONS) and reads the answer only with these.
const CORS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Max-Age': '86400',
};

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', ...CORS } });
}

// The code a database function refused with (private.need raises it as the message).
function refusal(error: { message?: string } | null): string {
  const m = (error?.message ?? '').trim();
  return /^[a-z_]{3,40}$/.test(m) ? m : 'not_allowed';
}

// A file name Drive and Windows both take.
function cleanName(text: string): string {
  return text.replace(/[\\/:*?"<>|\u0000-\u001f]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 120);
}

// The folder "Roof designs" inside the Drive folder: found, or made once.
async function roofFolder(token: string, parent: string): Promise<{ id?: string; error?: string }> {
  const q = `name = '${ROOF_FOLDER}' and '${parent}' in parents and mimeType = 'application/vnd.google-apps.folder' and trashed = false`;
  try {
    const find = await fetch(
      `${FILES_URL}?q=${encodeURIComponent(q)}&fields=files(id)&pageSize=1&supportsAllDrives=true&includeItemsFromAllDrives=true`,
      { headers: { Authorization: `Bearer ${token}` } },
    );
    if (find.status === 404) return { error: 'folder_not_found' };
    if (find.status === 401) return { error: 'google_auth_failed' };
    const found = (await find.json().catch(() => ({}))) as { files?: { id?: string }[] };
    const id = found.files?.[0]?.id;
    if (find.ok && typeof id === 'string' && id) return { id };
    const make = await fetch(`${FILES_URL}?supportsAllDrives=true&fields=id`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: ROOF_FOLDER, parents: [parent], mimeType: 'application/vnd.google-apps.folder' }),
    });
    const made = (await make.json().catch(() => ({}))) as { id?: string };
    if (make.ok && typeof made.id === 'string') return { id: made.id };
    return { error: make.status === 404 ? 'folder_not_found' : 'upload_failed' };
  } catch {
    return { error: 'upload_failed' };
  }
}

// One PDF: a new file in the folder, or new content for the file this plan already has.
async function uploadPdf(
  token: string,
  folder: string,
  name: string,
  pdf: Uint8Array,
  replace: string | null,
): Promise<{ file?: { id: string; name: string; link: string }; error?: string; gone?: boolean }> {
  const boundary = `arka${crypto.randomUUID().replaceAll('-', '')}`;
  const meta = replace ? { name } : { name, parents: [folder], mimeType: 'application/pdf' };
  const enc = new TextEncoder();
  const head = enc.encode(
    [`--${boundary}`, 'Content-Type: application/json; charset=UTF-8', '', JSON.stringify(meta), `--${boundary}`,
      'Content-Type: application/pdf', '', ''].join('\r\n'),
  );
  const tail = enc.encode(`\r\n--${boundary}--\r\n`);
  const body = new Uint8Array(head.length + pdf.length + tail.length);
  body.set(head, 0);
  body.set(pdf, head.length);
  body.set(tail, head.length + pdf.length);
  let res: Response;
  try {
    res = await fetch(replace ? `${UPLOAD_BASE}/${encodeURIComponent(replace)}?${FILE_FIELDS}` : `${UPLOAD_BASE}?${FILE_FIELDS}`, {
      method: replace ? 'PATCH' : 'POST',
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
  // the file this plan had was deleted in Drive: the caller makes a new one
  if (replace && res.status === 404) return { gone: true };
  if (res.status === 404) return { error: 'folder_not_found' };
  if (res.status === 401) return { error: 'google_auth_failed' };
  console.error('drive pdf upload refused', res.status);
  return { error: 'upload_failed' };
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
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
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

  const secrets = readSecrets();
  const missing = SECRET_NAMES.filter((n) => !secrets[n]);

  // 2a. A roof design PDF from SuryaX: the PDF is the body, the plan is in the address.
  const url = new URL(req.url);
  if (url.searchParams.get('action') === 'roof_pdf') {
    const plan = url.searchParams.get('plan') ?? '';
    const version = Number.parseInt(url.searchParams.get('version') ?? '', 10);
    if (!/^[A-Za-z0-9_-]{4,80}$/.test(plan)) return reply(400, { error: 'bad_request' });
    // may this person save this plan, and what is the file called
    const { data: ready, error: readyError } = await asCaller.rpc('roof_plan_pdf_ready', { p_id: plan });
    if (readyError || !ready) {
      const code = refusal(readyError);
      return reply(code === 'not_found' ? 404 : 403, { error: code });
    }
    if (missing.length > 0) return reply(409, { error: 'secrets_missing', missing });
    const pdf = new Uint8Array(await req.arrayBuffer().catch(() => new ArrayBuffer(0)));
    if (pdf.length > MAX_PDF) return reply(413, { error: 'too_big' });
    if (pdf.length < 200 || new TextDecoder().decode(pdf.slice(0, 5)) !== '%PDF-') return reply(400, { error: 'not_a_pdf' });

    const access = await accessToken(secrets);
    if (!access.token) return reply(502, { error: access.error ?? 'google_auth_failed' });
    const info = ready as { code?: string; name?: string; version?: number; pdf_file?: string | null };
    const name = `${cleanName([info.code, info.name, 'roof design'].filter(Boolean).join(' '))}.pdf`;
    let done: { file?: { id: string; name: string; link: string }; error?: string; gone?: boolean } = info.pdf_file
      ? await uploadPdf(access.token, '', name, pdf, info.pdf_file)
      : { gone: true };
    if (done.gone) {
      const folder = await roofFolder(access.token, secrets.DRIVE_FOLDER_ID);
      if (!folder.id) return reply(502, { error: folder.error ?? 'upload_failed' });
      done = await uploadPdf(access.token, folder.id, name, pdf, null);
    }
    if (!done.file) return reply(502, { error: done.error ?? 'upload_failed' });
    const shown = Number.isFinite(version) && version >= 1 && version <= (info.version ?? 0) ? version : null;
    const { data: saved, error: saveError } = await asCaller.rpc('roof_plan_pdf_set', {
      p_id: plan, p_link: done.file.link, p_file: done.file.id, p_version: shown,
    });
    if (saveError || !saved) return reply(500, { error: 'link_not_saved', detail: refusal(saveError) });
    return reply(200, { ...done.file, version: (saved as { pdf_version?: number }).pdf_version ?? shown });
  }

  // 2b. What they asked for.
  let input: { action?: unknown; plan?: unknown };
  try {
    input = await req.json();
  } catch {
    return reply(400, { error: 'bad_request' });
  }

  // The PDF of a roof plan, for whoever sees its lead: the table's row security answers that.
  if (input.action === 'roof_pdf_get') {
    if (typeof input.plan !== 'string' || !/^[A-Za-z0-9_-]{4,80}$/.test(input.plan)) return reply(400, { error: 'bad_request' });
    const { data: row, error: rowError } = await asCaller.from('roof_plans').select('id, pdf_file').eq('id', input.plan).maybeSingle();
    if (rowError || !row) return reply(404, { error: 'not_found' });
    if (typeof row.pdf_file !== 'string' || !row.pdf_file) return reply(404, { error: 'no_pdf' });
    if (missing.length > 0) return reply(409, { error: 'secrets_missing', missing });
    const access = await accessToken(secrets);
    if (!access.token) return reply(502, { error: access.error ?? 'google_auth_failed' });
    let file: Response;
    try {
      file = await fetch(`${FILES_URL}/${encodeURIComponent(row.pdf_file)}?alt=media&supportsAllDrives=true`, {
        headers: { Authorization: `Bearer ${access.token}` },
      });
    } catch {
      return reply(502, { error: 'download_failed' });
    }
    if (!file.ok) return reply(file.status === 404 ? 404 : 502, { error: file.status === 404 ? 'no_pdf' : 'download_failed' });
    // octet-stream: the app's client hands such an answer over as bytes
    return new Response(file.body, { status: 200, headers: { 'Content-Type': 'application/octet-stream', 'Cache-Control': 'no-store', ...CORS } });
  }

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
