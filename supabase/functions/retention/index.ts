// retention: erases the documents and photos of leads that never booked, 12 months after their last
// activity (note 36, docs/build-15.md 4.3). The database picks the leads and clears its own records
// (retention_due, retention_done); this function deletes the files, because only the Storage API removes
// a file for good.
//
// The database's nightly job calls it (pg_cron through pg_net) with the header x-arka-token, a token only
// the database knows. Nobody else can run it: the token is checked by the database itself.
//
// On every call the function first tells the database its own address (retention_hook), so the nightly
// job knows where to call. That address comes from the project's own settings, never from the caller, so
// a call with no token does that and nothing else. The database workflow makes one such call after each
// deploy.
//
// POST. Answers {"leads", "files", "failed"} for a run, or {"error": code}.
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

function defaultKey(listName: string, legacyName: string): string {
  try {
    const list = JSON.parse(Deno.env.get(listName) ?? '{}') as Record<string, unknown>;
    if (typeof list.default === 'string' && list.default) return list.default;
  } catch {
    // not set on this project; use the legacy key
  }
  return Deno.env.get(legacyName) ?? '';
}

const SUPABASE_URL = (Deno.env.get('SUPABASE_URL') ?? '').replace(/\/+$/, '');
const SERVICE_KEY = defaultKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');
const BUCKET = 'lead-files';
const PER_RUN = 25; // leads a night; the list is short, and the rest wait for the next night
const PAGE = 1000; // files listed at a time
const CHUNK = 100; // files deleted at a time
const MAX_DEPTH = 3; // <lead id>/<folder>/<file> is 2 deep; one more for safety

type DueLead = { lead_id: string; folder: string; paths: string[] };

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

// Every file under a lead's folder, the ones the database does not know of too.
async function filesUnder(admin: SupabaseClient, folder: string): Promise<string[]> {
  const found: string[] = [];
  const walk = async (dir: string, depth: number): Promise<void> => {
    for (let offset = 0; ; offset += PAGE) {
      const { data, error } = await admin.storage.from(BUCKET).list(dir, { limit: PAGE, offset });
      if (error) throw error;
      for (const entry of data ?? []) {
        const path = `${dir}/${entry.name}`;
        if (!entry.id) {
          if (depth < MAX_DEPTH) await walk(path, depth + 1); // a folder
        } else {
          found.push(path);
        }
      }
      if (!data || data.length < PAGE) return;
    }
  };
  await walk(folder, 1);
  return found;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== 'POST') return reply(405, { error: 'post_only' });
  if (!SUPABASE_URL || !SERVICE_KEY) return reply(500, { error: 'not_configured' });
  const admin = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });

  // 1. Where this function lives, for the nightly job.
  const { error: hookError } = await admin.rpc('retention_hook', { p_url: `${SUPABASE_URL}/functions/v1/retention` });
  if (hookError) console.error('retention_hook failed', hookError.message);

  // 2. Only the database's own job goes further.
  const token = req.headers.get('x-arka-token') ?? '';
  if (!token) return reply(401, { error: 'not_allowed' });
  const { data: due, error: dueError } = await admin.rpc('retention_due', { p_token: token, p_limit: PER_RUN });
  if (dueError) {
    const refused = dueError.message === 'not_allowed';
    if (!refused) console.error('retention_due failed', dueError.message);
    return reply(refused ? 401 : 500, { error: refused ? 'not_allowed' : 'retention_failed' });
  }
  const leads = ((due as { leads?: DueLead[] } | null)?.leads ?? []).filter(
    (l) => typeof l.lead_id === 'string' && typeof l.folder === 'string' && l.folder.length > 0,
  );

  // 3. Each lead: delete its files, then let the database clear its records. A lead whose files could
  // not be deleted is left as it is and tried again the next night.
  let erased = 0;
  let files = 0;
  let failed = 0;
  for (const lead of leads) {
    try {
      const paths = new Set<string>(Array.isArray(lead.paths) ? lead.paths.filter((p) => p.startsWith(`${lead.folder}/`)) : []);
      for (const p of await filesUnder(admin, lead.folder)) paths.add(p);
      const all = [...paths];
      for (let i = 0; i < all.length; i += CHUNK) {
        const { error } = await admin.storage.from(BUCKET).remove(all.slice(i, i + CHUNK));
        if (error) throw error;
      }
      const { error: doneError } = await admin.rpc('retention_done', { p_token: token, p_lead: lead.lead_id, p_files: all.length });
      if (doneError) throw doneError;
      erased += 1;
      files += all.length;
    } catch (e) {
      failed += 1;
      console.error('retention: a lead was left for the next night', lead.lead_id, e instanceof Error ? e.message : String(e));
    }
  }
  return reply(200, { leads: erased, files, failed });
});
