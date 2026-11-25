// maps-link: opens a short map link (maps.app.goo.gl, goo.gl/maps) and returns the pin behind it, for
// Paste location and Share to Arka (Build 16, part F3; docs/leads-visits-quotes.md, section 16). Long links,
// plus codes and coordinates are read in the app itself; only a short link needs the server, so the reader
// is fixed in one place with no new build.
//
// POST {"url": "https://maps.app.goo.gl/..."} with the caller's login. Answers {"url": <the long link>,
// "lat": n, "lng": n}, or {"url": ..., "lat": null} when the long link carries no pin, or an error:
// not_logged_in, bad_request, not_a_map_link, link_failed.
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
const SHORT_HOSTS = ['maps.app.goo.gl', 'goo.gl', 'g.co'];

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

// The pin in a long Google Maps link: @lat,lng; q= or query= or destination= lat,lng; !3dlat!4dlng.
export function pinIn(link: string): { lat: number; lng: number } | null {
  const text = decodeURIComponent(link);
  const forms = [
    /!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)/,
    /[?&](?:q|query|destination|ll|center)=(-?\d{1,2}\.\d+),\s*(-?\d{1,3}\.\d+)/,
    /@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)/,
    /\/place\/(-?\d{1,2}\.\d+),\s*(-?\d{1,3}\.\d+)/,
  ];
  for (const f of forms) {
    const m = text.match(f);
    if (m) {
      const lat = Number(m[1]);
      const lng = Number(m[2]);
      if (Math.abs(lat) <= 90 && Math.abs(lng) <= 180) return { lat, lng };
    }
  }
  return null;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!SUPABASE_URL || !ANON_KEY) return reply(500, { error: 'not_configured' });

  const authHeader = req.headers.get('Authorization') ?? '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : '';
  if (!token) return reply(401, { error: 'not_logged_in' });
  const asCaller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: caller, error: callerError } = await asCaller.auth.getUser(token);
  if (callerError || !caller.user) return reply(401, { error: 'not_logged_in' });

  let url: URL;
  try {
    const input = (await req.json()) as { url?: unknown };
    if (typeof input.url !== 'string') return reply(400, { error: 'bad_request' });
    url = new URL(input.url.trim());
  } catch {
    return reply(400, { error: 'bad_request' });
  }
  if (url.protocol !== 'https:' || !SHORT_HOSTS.includes(url.hostname)) return reply(400, { error: 'not_a_map_link' });

  // Follow the redirects by hand, at most 6, staying on https.
  let at = url.toString();
  try {
    for (let hop = 0; hop < 6; hop++) {
      const res = await fetch(at, { redirect: 'manual', headers: { 'User-Agent': 'Mozilla/5.0 (Arka)' } });
      const next = res.headers.get('location');
      await res.body?.cancel();
      if (!next || res.status < 300 || res.status >= 400) break;
      const resolved = new URL(next, at);
      if (resolved.protocol !== 'https:') break;
      at = resolved.toString();
      if (pinIn(at)) break;
    }
  } catch {
    return reply(502, { error: 'link_failed' });
  }
  const pin = pinIn(at);
  return reply(200, { url: at, lat: pin?.lat ?? null, lng: pin?.lng ?? null });
});
