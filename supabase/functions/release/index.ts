// The newest test build for the in-app update (note 48, request R72). The repository is private, so the app cannot
// read its releases on GitHub's public API; this function reads the "Latest test build" release with a read-only
// token (RELEASES_TOKEN, from the repository secrets) and gives a signed-in staff member the release in GitHub's own
// shape, each file's download link swapped for a short-lived signed one. The download itself comes straight from
// GitHub, so nothing large passes through Supabase.
import { createClient } from 'npm:@supabase/supabase-js@2';

function defaultKey(listName: string, legacyName: string): string {
  try {
    const list = JSON.parse(Deno.env.get(listName) ?? '{}') as Record<string, unknown>;
    if (typeof list.default === 'string' && list.default) return list.default;
  } catch {
    // the list is not set: use the older single key
  }
  return Deno.env.get(legacyName) ?? '';
}

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const ANON_KEY = defaultKey('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY');
const TOKEN = Deno.env.get('RELEASES_TOKEN') ?? '';
const REPO = 'shravanships2/ark';
const TAG = 'test-latest';

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

function github(path: string, accept = 'application/vnd.github+json'): Promise<Response> {
  return fetch(`https://api.github.com/repos/${REPO}${path}`, {
    headers: { Authorization: `Bearer ${TOKEN}`, Accept: accept, 'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'arka-release' },
    redirect: 'manual',
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'GET' && req.method !== 'POST') return reply(405, { error: 'get_only' });
  if (!SUPABASE_URL || !ANON_KEY) return reply(500, { error: 'not_configured' });
  if (!TOKEN) return reply(503, { error: 'not_set_up' });

  // only someone signed in to Arka gets a build
  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) return reply(401, { error: 'not_logged_in' });
  const asCaller = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: who, error: whoError } = await asCaller.auth.getUser(authHeader.slice(7));
  if (whoError || !who?.user) return reply(401, { error: 'not_logged_in' });

  const res = await github(`/releases/tags/${TAG}`);
  if (res.status !== 200) return reply(502, { error: 'github', status: res.status });
  const release = await res.json() as Record<string, unknown>;
  const assets = Array.isArray(release.assets) ? release.assets as Record<string, unknown>[] : [];
  const signed = await Promise.all(assets.map(async (a) => {
    const r = await github(`/releases/assets/${a.id}`, 'application/octet-stream');
    const url = r.headers.get('Location');
    await r.body?.cancel();
    return url ? { ...a, browser_download_url: url } : null;
  }));
  return reply(200, {
    tag_name: release.tag_name,
    name: release.name,
    body: release.body,
    published_at: release.published_at,
    assets: signed.filter((a) => a !== null),
  });
});
