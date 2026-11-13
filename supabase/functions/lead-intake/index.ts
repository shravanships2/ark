// lead-intake: takes an enquiry from the website or from Make.com (Meta lead forms) and puts it in Arka,
// as a new lead with the telecaller or as a repeat enquiry on the open lead with that number
// (sprint 3b, docs/build-15.md 4.3). The database does the work (public.lead_intake).
//
// POST, JSON body: {name, phone, area, source, campaign, ad, utm, form}. Only the phone is needed.
//   source   website (the default), meta_form, whatsapp, indiamart, justdial and the other lead sources
//   utm      the ad's tags, as an object: {"utm_source": "facebook", "utm_campaign": "..."}
//   form     the form's answers, as an object
// Answers {"lead_id", "repeat", "enquiry_id"}, or {"error": code}.
//
// The sender proves itself with the header x-arka-token, equal to the secret LEAD_INTAKE_TOKEN. Until that
// secret is set the function is off (503 intake_off). The token is for a server only (the website's own
// server, or Make.com): a token placed in a web page can be read by anyone, so no browser access (CORS)
// is given here.
import { createClient } from 'npm:@supabase/supabase-js@2';

// Supabase gives every function its project's keys: the secret keys on new projects (a JSON list, the
// 'default' entry), the service_role key on older ones.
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
const SERVICE_KEY = defaultKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');
const INTAKE_TOKEN = (Deno.env.get('LEAD_INTAKE_TOKEN') ?? '').trim();
const MAX_BODY = 20000; // characters; a form is a few hundred
const MAX_TEXT = 200; // characters kept of each text field
const TEXT_KEYS = ['name', 'phone', 'area', 'source', 'campaign', 'ad'] as const;
const OBJECT_KEYS = ['utm', 'form'] as const;

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

// Compares two secrets without showing, by the time it takes, how much of a guess was right.
async function sameSecret(a: string, b: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [ha, hb] = await Promise.all([
    crypto.subtle.digest('SHA-256', enc.encode(a)),
    crypto.subtle.digest('SHA-256', enc.encode(b)),
  ]);
  const x = new Uint8Array(ha);
  const y = new Uint8Array(hb);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!INTAKE_TOKEN) return reply(503, { error: 'intake_off' });
  if (!SUPABASE_URL || !SERVICE_KEY) return reply(500, { error: 'not_configured' });

  const sent = req.headers.get('x-arka-token') ?? '';
  if (!sent || !(await sameSecret(sent, INTAKE_TOKEN))) return reply(401, { error: 'not_allowed' });

  const raw = await req.text();
  if (raw.length > MAX_BODY) return reply(413, { error: 'too_large' });
  let input: unknown;
  try {
    input = JSON.parse(raw);
  } catch {
    return reply(400, { error: 'bad_request' });
  }
  if (typeof input !== 'object' || input === null || Array.isArray(input)) return reply(400, { error: 'bad_request' });
  const src = input as Record<string, unknown>;

  // Only the keys the database reads go on. A phone sent as a number becomes text.
  const p: Record<string, unknown> = {};
  for (const k of TEXT_KEYS) {
    const v = src[k];
    if (typeof v === 'string' && v.trim()) p[k] = v.trim().slice(0, MAX_TEXT);
    else if (typeof v === 'number' && Number.isFinite(v)) p[k] = String(v);
  }
  for (const k of OBJECT_KEYS) {
    const v = src[k];
    if (typeof v === 'object' && v !== null && !Array.isArray(v)) p[k] = v;
  }
  if (typeof p.phone !== 'string') return reply(422, { error: 'phone_required' });

  const admin = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await admin.rpc('lead_intake', { p });
  if (error) {
    // The database refuses with a code (phone_invalid, invalid_value); anything else is ours to look at.
    const refused = /^[a-z_]+$/.test(error.message);
    if (!refused) console.error('lead_intake failed', error.message);
    return reply(refused ? 422 : 500, { error: refused ? error.message : 'intake_failed' });
  }
  return reply(200, (data ?? {}) as Record<string, unknown>);
});
