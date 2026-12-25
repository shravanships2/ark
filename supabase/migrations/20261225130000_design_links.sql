-- The design link (request R96, 25 Dec 2026; the suryax repository's docs/design-link-solution.md).
--
-- SuryaX 6.20 sends the customer a link in place of a file: a page that draws the roof in 3D, shows the sun, the
-- shade and the units, and takes the customer's approval or the change he asks for. This migration is where the
-- page's design, its openings and its approval are kept.
--
-- The rules in plain words:
--   * A link belongs to one design of one roof plan. The same design gives the same link, also when the plan was saved
--     again with a change the page does not show (a phone number, a note). A changed design gives a new link with the
--     next number (Design 1, Design 2); the old link keeps its old design (Shravan, 18 Dec: yes to all five points)
--     and says that a newer one is there. A link does not expire; whoever works the
--     lead can switch it off.
--   * The code in the link is 10 letters and digits that nobody can guess, without 0, 1, I, L and O. It is also the
--     design code printed on the documents.
--   * The page needs no login. It gets the design by its code and nothing else: no phone number, no address (SuryaX
--     leaves them out). An unknown or switched off code answers nothing.
--   * Each sitting of the customer is one opening. The page says which part is on the screen and for how long, so the
--     executive sees what the family looked at. Whoever made the link and whoever owns the lead are told of the first
--     opening, and of another one once 12 hours are over.
--   * Approve this design: the name typed, with a signature if he draws one, the time from the server. What was
--     approved never changes: its design is kept as it was. Only the newest design of a plan can be approved.
--     An approval given on paper or on WhatsApp is written by whoever works the lead, with his name on it.
--   * A change asked for is kept with its words and the spot shown on the roof. The next design of the plan answers it.
--   * The address of the page is typed once, on one phone, by whoever may change Settings; every phone of the team gets
--     it with its login check.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private that takes
-- the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the tables
create table public.design_links (
  code          text primary key check (code ~ '^[2-9A-HJKMNP-Z]{10}$'),
  plan_id       text not null references public.roof_plans (id) on delete cascade,
  lead_id       uuid not null references public.leads (id) on delete cascade,
  rev           int not null check (rev >= 1),                -- the design's number for the customer: 1, 2, 3 of a plan
  plan_version  int not null check (plan_version >= 1),       -- the newest version of the plan it shows
  mark          text,                                         -- a fingerprint of the design as it is drawn, made by SuryaX
  app_version   text,
  made_by       uuid not null references public.staff (id),
  made_at       timestamptz not null,
  sent_at       timestamptz,                                  -- when it last went to the customer, and who sent it
  sent_by       uuid references public.staff (id),
  off_at        timestamptz,                                  -- switched off
  off_by        uuid references public.staff (id),
  opened        int not null default 0,                       -- sittings
  first_opened  timestamptz,
  last_opened   timestamptz,
  seen_at       timestamptz,                                  -- the last sign of an open page
  seconds       int not null default 0,                       -- how long the page was on a screen, all sittings
  parts         jsonb not null default '{}'::jsonb check (jsonb_typeof(parts) = 'object'),   -- seconds of each part
  told_at       timestamptz,                                  -- when the staff were last told of an opening
  approved_at   timestamptz,
  approved_name text,
  approved_how  text check (approved_how in ('link', 'visit', 'paper', 'whatsapp')),
  approved_by   uuid references public.staff (id),            -- who wrote an approval that did not come by the link
  unique (plan_id, rev),
  unique (plan_id, plan_version),
  check ((approved_at is null) = (approved_how is null))
);
create index design_links_lead on public.design_links (lead_id, made_at desc);
create index design_links_made_by on public.design_links (made_by, made_at desc);

-- What the page draws, and the signature: apart from the link, so the live feed never carries them.
create table public.design_pages (
  code   text primary key references public.design_links (code) on delete cascade,
  design jsonb not null check (jsonb_typeof(design) = 'object'),
  sign   jsonb
);

-- One row a sitting. The number is made by the page; nothing about the person or the phone is kept.
create table public.design_visits (
  code     text not null references public.design_links (code) on delete cascade,
  visit    uuid not null,
  first_at timestamptz not null,
  last_at  timestamptz not null,
  seconds  int not null default 0,
  primary key (code, visit)
);

create table public.design_requests (
  id      bigint generated always as identity primary key,
  code    text not null references public.design_links (code) on delete cascade,
  lead_id uuid not null references public.leads (id) on delete cascade,
  at      timestamptz not null,
  name    text,
  text    text not null,
  pin     jsonb,                                              -- the spot shown on the roof, in the plan's millimetres
  done_at timestamptz,
  done_by uuid references public.staff (id)
);
create index design_requests_code on public.design_requests (code, at desc);

alter table public.design_links enable row level security;
alter table public.design_pages enable row level security;
alter table public.design_visits enable row level security;
alter table public.design_requests enable row level security;
revoke all on public.design_links, public.design_pages, public.design_visits, public.design_requests from anon, authenticated;
grant select on public.design_links, public.design_pages, public.design_visits, public.design_requests to authenticated;
create policy design_links_read on public.design_links for select to authenticated using (
  public.has_right('view.all') or public.can_see_lead(lead_id));
create policy design_requests_read on public.design_requests for select to authenticated using (
  public.has_right('view.all') or public.can_see_lead(lead_id));
-- the design and the sittings: whoever sees the link (the row security of design_links decides)
create policy design_pages_read on public.design_pages for select to authenticated using (
  public.has_right('view.all') or exists (select 1 from public.design_links l where l.code = design_pages.code));
create policy design_visits_read on public.design_visits for select to authenticated using (
  public.has_right('view.all') or exists (select 1 from public.design_links l where l.code = design_visits.code));

do $do$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['design_links', 'design_requests'] loop
      if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end
$do$;

-- ============================================================ 2. the parts used below
-- A code of 10 from 31 letters and digits. The bytes are those of a random uuid that are random (its 7th and 9th
-- carry its version and variant).
create or replace function private.design_code() returns text
language sql volatile security definer set search_path = public as $$
  select string_agg(substr('23456789ABCDEFGHJKMNPQRSTUVWXYZ', 1 + get_byte(u.b, k) % 31, 1), '' order by k)
    from (select decode(replace(gen_random_uuid()::text, '-', ''), 'hex') as b) u,
         unnest(array[0, 1, 2, 3, 4, 5, 7, 9, 10, 11]) k
$$;

-- The newest design of the same plan that is switched on, when it is newer than this one (else null).
create or replace function private.design_newer(l public.design_links) returns public.design_links
language sql stable security definer set search_path = public as $$
  select n from public.design_links n
   where n.plan_id = l.plan_id and n.rev > l.rev and n.off_at is null
   order by n.rev desc limit 1
$$;

-- A signature as the page draws it: { w, h, s: [[x, y, x, y, ...], ...] }, the strokes of a finger. None is fine.
create or replace function private.design_sign_ok(p_sign jsonb) returns boolean
language sql immutable as $$
  select p_sign is null or jsonb_typeof(p_sign) = 'null'
      or (jsonb_typeof(p_sign) = 'object' and coalesce(jsonb_typeof(p_sign->'s') = 'array', false) and octet_length(p_sign::text) <= 60000)
$$;

-- A link as the staff see it. viewing: the page is on a screen now (it says so every half minute). p_full: with the
-- signature.
create or replace function private.design_state(l public.design_links, p_full boolean default false) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'code', l.code, 'plan_id', l.plan_id, 'lead_id', l.lead_id, 'rev', l.rev, 'plan_version', l.plan_version, 'mark', l.mark,
    'made_at', l.made_at, 'made_by', (select name from public.staff where id = l.made_by),
    'sent_at', l.sent_at, 'sent_by', (select name from public.staff where id = l.sent_by), 'off', l.off_at is not null,
    'viewing', coalesce(l.seen_at > now() - interval '75 seconds', false), 'opened', l.opened, 'first_opened', l.first_opened, 'last_opened', l.last_opened, 'seen_at', l.seen_at,
    'seconds', l.seconds, 'parts', l.parts,
    'approved', case when l.approved_at is not null then jsonb_build_object('at', l.approved_at, 'name', l.approved_name,
        'how', l.approved_how, 'by', (select name from public.staff where id = l.approved_by))
      || case when p_full then jsonb_build_object('sign', (select g.sign from public.design_pages g where g.code = l.code)) else '{}'::jsonb end end,
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'at', q.at, 'name', q.name, 'text', q.text, 'pin', q.pin,
                    'done_at', q.done_at) order by q.at desc, q.id desc), '[]'::jsonb) from public.design_requests q where q.code = l.code))
$$;

-- The same link as the customer's page sees it, without the design.
create or replace function private.design_public(l public.design_links, p_at timestamptz) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'code', l.code, 'rev', l.rev, 'made_at', l.made_at, 'now', p_at,
    'approved', case when l.approved_at is not null then jsonb_build_object('at', l.approved_at, 'name', l.approved_name, 'how', l.approved_how) end,
    'newer', (select jsonb_build_object('code', n.code, 'rev', n.rev, 'made_at', n.made_at) from private.design_newer(l) n where n.code is not null),
    'asked', (select coalesce(jsonb_agg(jsonb_build_object('at', q.at, 'text', q.text, 'done', q.done_at is not null) order by q.at desc, q.id desc), '[]'::jsonb)
                from public.design_requests q where q.code = l.code))
$$;

-- Tells whoever made the link and whoever owns the lead (one notice each), but not the person who did it himself (p_not).
create or replace function private.design_tell(l public.design_links, p_kind text, p_title text, p_body text, p_not uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare v_to uuid;
begin
  for v_to in select distinct s.id from public.staff s
               where s.active and s.id is distinct from p_not
                 and (s.id = l.made_by or s.id = (select owner_id from public.leads where id = l.lead_id)) loop
    perform private.notify(null, v_to, p_kind, p_title || ': ' || coalesce((select name from public.leads where id = l.lead_id), 'a lead'),
                           p_body, 'leads', l.lead_id);
  end loop;
end $$;

-- ============================================================ 3. the staff's side
-- The link of a plan as Arka has it now. p_version is the plan's version on the phone: a phone behind Arka, or with
-- changes not synced yet, is refused (stale_version, the newest version in the detail) and syncs first.
create or replace function private.design_link_make(p_by uuid, p_at timestamptz, p_plan text, p_version int, p_design jsonb, p_app text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  r      public.roof_plans;
  l      public.design_links;
  v_mark text := nullif(left(btrim(coalesce(p_design->>'mark', '')), 40), '');
  v_rev  int;
  v_code text;
begin
  perform private.suryax_need(p_by);
  perform private.need(p_design is not null and jsonb_typeof(p_design) = 'object', 'invalid_value');
  perform private.need(octet_length(p_design::text) <= 900000, 'design_too_big');
  select * into r from public.roof_plans where id = p_plan for update;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, r.lead_id) in ('full', 'site'), 'not_allowed');
  if coalesce(p_version, 0) <> r.version then
    raise exception 'stale_version' using detail = r.version::text;
  end if;
  select * into l from public.design_links where plan_id = r.id order by rev desc limit 1;
  if found and (l.plan_version = r.version or l.mark = v_mark) then
    -- the same design: its link again. Its page takes what the phone sends now (the company's lines, a better picture),
    -- never once it is approved
    if l.approved_at is null then
      update public.design_pages set design = p_design where code = l.code;
      update public.design_links set app_version = nullif(btrim(coalesce(p_app, '')), ''), plan_version = r.version, mark = v_mark, off_at = null, off_by = null
       where code = l.code returning * into l;
    elsif l.off_at is not null then
      update public.design_links set off_at = null, off_by = null where code = l.code returning * into l;
    end if;
    return private.design_state(l, true);
  end if;
  select coalesce(max(rev), 0) + 1 into v_rev from public.design_links where plan_id = r.id;
  loop
    v_code := private.design_code();
    exit when not exists (select 1 from public.design_links where code = v_code);
  end loop;
  insert into public.design_links (code, plan_id, lead_id, rev, plan_version, mark, app_version, made_by, made_at)
  values (v_code, r.id, r.lead_id, v_rev, r.version, v_mark, nullif(btrim(coalesce(p_app, '')), ''), p_by, p_at)
  returning * into l;
  insert into public.design_pages (code, design) values (v_code, p_design);
  -- the new design answers what was asked on the ones before it
  update public.design_requests set done_at = p_at, done_by = p_by
   where done_at is null and code in (select code from public.design_links where plan_id = r.id and rev < v_rev);
  perform private.log_event(p_by, p_at, 'document', 'Design link made: Design ' || v_rev, p_lead => r.lead_id,
            p_detail => jsonb_build_object('design', v_code, 'rev', v_rev, 'plan', r.id));
  return private.design_state(l, true);
end $$;

create or replace function public.design_link_make(p_plan text, p_version int, p_design jsonb, p_app text default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_link_make(public.current_staff_id(), now(), p_plan, p_version, p_design, p_app)
$$;

-- The links of one plan, the newest design first, with the signature. For whoever sees the lead.
create or replace function private.design_links_of(p_by uuid, p_plan text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v_lead uuid;
begin
  perform private.suryax_need(p_by);
  select lead_id into v_lead from public.roof_plans where id = p_plan;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, v_lead) is not null or private.can(p_by, 'view.all'), 'not_allowed');
  return (select coalesce(jsonb_agg(private.design_state(l, true) order by l.rev desc), '[]'::jsonb) from public.design_links l where l.plan_id = p_plan);
end $$;

create or replace function public.design_links_of(p_plan text) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.design_links_of(public.current_staff_id(), p_plan)
$$;

-- The newest link of each plan the person made a link of or works on, the one with news first. For SuryaX's Home.
create or replace function private.design_links_mine(p_by uuid, p_limit int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  perform private.suryax_need(p_by);
  select coalesce(jsonb_agg(x.j order by x.news desc), '[]'::jsonb) into v
    from (select private.design_state(l) || jsonb_build_object('lead_code', d.code, 'lead_name', d.name) as j,
                 greatest(l.made_at, l.last_opened, l.approved_at, (select max(q.at) from public.design_requests q where q.code = l.code)) as news
            from public.design_links l join public.leads d on d.id = l.lead_id
           where l.rev = (select max(m.rev) from public.design_links m where m.plan_id = l.plan_id)
             and (l.made_by = p_by or private.lead_access(p_by, l.lead_id) in ('full', 'site'))
           order by 2 desc
           limit greatest(1, least(coalesce(p_limit, 100), 300))) x;
  return v;
end $$;

create or replace function public.design_links_mine(p_limit int default 100) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.design_links_mine(public.current_staff_id(), p_limit)
$$;

-- One link, locked, for a change by whoever works the lead.
create or replace function private.design_link_for(p_by uuid, p_code text) returns public.design_links
language plpgsql security definer set search_path = public as $$
declare l public.design_links;
begin
  perform private.suryax_need(p_by);
  select * into l from public.design_links where code = upper(btrim(coalesce(p_code, ''))) for update;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, l.lead_id) in ('full', 'site'), 'not_allowed');
  return l;
end $$;

-- It went to the customer (SuryaX says so when it opens his chat with it). The lead's log keeps the first time.
create or replace function private.design_link_sent(p_by uuid, p_at timestamptz, p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l public.design_links := private.design_link_for(p_by, p_code);
begin
  if l.sent_at is null then
    perform private.log_event(p_by, p_at, 'document', 'Design link sent: Design ' || l.rev, p_lead => l.lead_id,
              p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id));
  end if;
  update public.design_links set sent_at = p_at, sent_by = p_by where code = l.code returning * into l;
  return private.design_state(l, true);
end $$;

create or replace function public.design_link_sent(p_code text) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_link_sent(public.current_staff_id(), now(), p_code)
$$;

create or replace function private.design_link_off(p_by uuid, p_at timestamptz, p_code text, p_off boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l public.design_links := private.design_link_for(p_by, p_code);
begin
  if coalesce(p_off, true) = (l.off_at is not null) then return private.design_state(l, true); end if;
  update public.design_links set off_at = case when coalesce(p_off, true) then p_at end, off_by = case when coalesce(p_off, true) then p_by end
   where code = l.code returning * into l;
  perform private.log_event(p_by, p_at, 'document', 'Design link of Design ' || l.rev || case when l.off_at is null then ' switched on' else ' switched off' end,
            p_lead => l.lead_id, p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id));
  return private.design_state(l, true);
end $$;

create or replace function public.design_link_off(p_code text, p_off boolean default true) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_link_off(public.current_staff_id(), now(), p_code, p_off)
$$;

-- An approval that did not come by the link: given at the visit on the executive's phone (with the customer's
-- signature when he draws one), on the paper form, or by a WhatsApp reply. Written with the name of whoever writes it.
-- p_how null takes such an approval back (written on the wrong plan); one given by the customer on the page stays.
create or replace function private.design_link_approve(p_by uuid, p_at timestamptz, p_code text, p_how text, p_name text, p_sign jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  l      public.design_links := private.design_link_for(p_by, p_code);
  v_name text := nullif(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]+', ' ', 'g')), '');
begin
  perform private.need(l.approved_how is distinct from 'link', 'approved_by_client');
  if p_how is null then
    if l.approved_at is null then return private.design_state(l, true); end if;
    update public.design_links set approved_at = null, approved_name = null, approved_how = null, approved_by = null where code = l.code returning * into l;
    update public.design_pages set sign = null where code = l.code;
    perform private.log_event(p_by, p_at, 'document', 'Approval of Design ' || l.rev || ' taken back', p_lead => l.lead_id,
              p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id));
    return private.design_state(l, true);
  end if;
  perform private.need(p_how in ('visit', 'paper', 'whatsapp'), 'invalid_value');
  perform private.need(v_name is null or length(v_name) <= 80, 'invalid_value');
  perform private.need(private.design_sign_ok(p_sign), 'invalid_value');
  perform private.need((private.design_newer(l)).code is null, 'replaced');
  if l.approved_at is not null then return private.design_state(l, true); end if;
  update public.design_links set approved_at = p_at, approved_how = p_how, approved_by = p_by,
         approved_name = coalesce(v_name, (select name from public.leads where id = l.lead_id))
   where code = l.code returning * into l;
  update public.design_pages set sign = p_sign where code = l.code;
  perform private.log_event(p_by, p_at, 'document', 'Design ' || l.rev || ' approved '
            || case p_how when 'paper' then 'on paper' when 'whatsapp' then 'on WhatsApp' else 'at the visit' end
            || coalesce(' by ' || l.approved_name, ''), p_lead => l.lead_id,
            p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id, 'how', p_how, 'signed', p_sign is not null));
  perform private.design_tell(l, 'design_approved', 'Design approved', 'Design ' || l.rev
            || case p_how when 'paper' then ' approved on paper' when 'whatsapp' then ' approved on WhatsApp' else ' approved at the visit' end
            || coalesce(', recorded by ' || (select name from public.staff where id = p_by), '') || '.', p_by);
  return private.design_state(l, true);
end $$;

create or replace function public.design_link_approve(p_code text, p_how text, p_name text default null, p_sign jsonb default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_link_approve(public.current_staff_id(), now(), p_code, p_how, p_name, p_sign)
$$;

-- A change the customer asked for: done (answered, or not to be made), or open again.
create or replace function private.design_request_done(p_by uuid, p_at timestamptz, p_id bigint, p_done boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_code text;
  l      public.design_links;
begin
  perform private.suryax_need(p_by);
  select code into v_code from public.design_requests where id = p_id;
  perform private.need(found, 'not_found');
  l := private.design_link_for(p_by, v_code);
  update public.design_requests set done_at = case when coalesce(p_done, true) then coalesce(done_at, p_at) end,
         done_by = case when coalesce(p_done, true) then coalesce(done_by, p_by) end where id = p_id;
  return private.design_state(l, true);
end $$;

create or replace function public.design_request_done(p_id bigint, p_done boolean default true) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_request_done(public.current_staff_id(), now(), p_id, p_done)
$$;

-- ============================================================ 4. the customer's page (no login)
-- The design of a code, and one opening counted for a sitting (p_visit, a number the page makes; without it, a look by
-- the staff, nothing is counted). Null for a code that is unknown or switched off.
create or replace function private.design_page(p_at timestamptz, p_code text, p_visit uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  l     public.design_links;
  v_new boolean := false;
begin
  select * into l from public.design_links where code = upper(btrim(coalesce(p_code, ''))) and off_at is null;
  if not found then return null; end if;
  if p_visit is not null and l.opened < 5000 then
    insert into public.design_visits as v (code, visit, first_at, last_at) values (l.code, p_visit, p_at, p_at)
    on conflict (code, visit) do update set last_at = excluded.last_at
    returning (v.first_at = p_at and v.seconds = 0) into v_new;
    update public.design_links set opened = opened + case when v_new then 1 else 0 end, first_opened = coalesce(first_opened, p_at),
           last_opened = p_at, seen_at = p_at
     where code = l.code returning * into l;
    if v_new and (l.told_at is null or l.told_at < p_at - interval '12 hours') then
      if l.told_at is null then
        perform private.log_event(null, p_at, 'document', 'Design ' || l.rev || ' opened by the customer', p_lead => l.lead_id,
                  p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id));
      end if;
      perform private.design_tell(l, 'design_opened', case when l.told_at is null then 'Design opened' else 'Design opened again' end,
                'Design ' || l.rev || ' is open on the customer''s screen now.');
      update public.design_links set told_at = p_at where code = l.code returning * into l;
    end if;
  end if;
  return private.design_public(l, p_at) || jsonb_build_object('design', (select design from public.design_pages where code = l.code));
end $$;

create or replace function public.design_page(p_code text, p_visit uuid default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_page(now(), p_code, p_visit)
$$;

-- Every half minute while the page is on a screen: which part is on it (a short word of the page's own, at most 16 of
-- them) and for how long. Never more seconds than have passed since the last call. Answers how the link stands now, so an approval given on another phone of the family
-- shows here too; null when the link was switched off meanwhile.
create or replace function private.design_page_seen(p_at timestamptz, p_code text, p_visit uuid, p_part text, p_seconds int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  l public.design_links;
  v public.design_visits;
  n int;
begin
  select * into l from public.design_links where code = upper(btrim(coalesce(p_code, ''))) and off_at is null;
  if not found then return null; end if;
  select * into v from public.design_visits where code = l.code and visit = p_visit for update;
  if found then
    n := greatest(0, least(coalesce(p_seconds, 0), 60, ceil(extract(epoch from (p_at - v.last_at)))::int + 2));
    update public.design_visits set last_at = p_at, seconds = seconds + n where code = l.code and visit = p_visit;
    update public.design_links set seen_at = p_at, last_opened = p_at, seconds = seconds + n,
           parts = case when n > 0 and p_part ~ '^[a-z]{2,12}$' and (parts ? p_part or (select count(*) from jsonb_object_keys(parts)) < 16)
                        then jsonb_set(parts, array[p_part], to_jsonb(coalesce((parts->>p_part)::int, 0) + n)) else parts end
     where code = l.code returning * into l;
  end if;
  return private.design_public(l, p_at);
end $$;

create or replace function public.design_page_seen(p_code text, p_visit uuid, p_part text default null, p_seconds int default 0) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_page_seen(now(), p_code, p_visit, p_part, p_seconds)
$$;

-- The customer approves the design he sees. The first approval stands: a second one answers with it.
create or replace function private.design_page_approve(p_at timestamptz, p_code text, p_name text, p_sign jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  l      public.design_links;
  v_name text := btrim(regexp_replace(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]+', ' ', 'g'), '\s+', ' ', 'g'));
begin
  select * into l from public.design_links where code = upper(btrim(coalesce(p_code, ''))) and off_at is null for update;
  perform private.need(found, 'not_found');
  if l.approved_at is not null then return private.design_public(l, p_at); end if;
  perform private.need((private.design_newer(l)).code is null, 'replaced');
  perform private.need(length(v_name) between 2 and 80, 'invalid_value');
  perform private.need(private.design_sign_ok(p_sign), 'invalid_value');
  update public.design_links set approved_at = p_at, approved_name = v_name, approved_how = 'link', approved_by = null
   where code = l.code returning * into l;
  update public.design_pages set sign = p_sign where code = l.code;
  perform private.log_event(null, p_at, 'document', 'Design ' || l.rev || ' approved on the design link by ' || v_name, p_lead => l.lead_id,
            p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id, 'how', 'link', 'signed', p_sign is not null));
  perform private.design_tell(l, 'design_approved', 'Design approved', 'Design ' || l.rev || ' approved by ' || v_name || '.');
  return private.design_public(l, p_at);
end $$;

create or replace function public.design_page_approve(p_code text, p_name text, p_sign jsonb default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_page_approve(now(), p_code, p_name, p_sign)
$$;

-- The customer asks for a change: his words, and the spot on the roof when he showed one. At most 20 on a link.
create or replace function private.design_page_request(p_at timestamptz, p_code text, p_text text, p_name text, p_pin jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  l      public.design_links;
  v_text text := btrim(regexp_replace(coalesce(p_text, ''), '[\u0001-\u0008\u000B-\u001F\u007F]+', ' ', 'g'));
  v_name text := nullif(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]+', ' ', 'g')), '');
begin
  select * into l from public.design_links where code = upper(btrim(coalesce(p_code, ''))) and off_at is null for update;
  perform private.need(found, 'not_found');
  perform private.need(length(v_text) between 2 and 1000 and (v_name is null or length(v_name) <= 80), 'invalid_value');
  if jsonb_typeof(p_pin) = 'null' then p_pin := null; end if;
  perform private.need(p_pin is null or (jsonb_typeof(p_pin) = 'object' and octet_length(p_pin::text) <= 1000), 'invalid_value');
  perform private.need((select count(*) from public.design_requests where code = l.code) < 20, 'too_many');
  insert into public.design_requests (code, lead_id, at, name, text, pin) values (l.code, l.lead_id, p_at, v_name, v_text, p_pin);
  perform private.log_event(null, p_at, 'document', 'Change to Design ' || l.rev || ' asked for on the design link' || coalesce(' by ' || v_name, ''),
            p_lead => l.lead_id, p_note => v_text, p_detail => jsonb_build_object('design', l.code, 'rev', l.rev, 'plan', l.plan_id));
  perform private.design_tell(l, 'design_change', 'Change requested', left(v_text, 160));
  return private.design_public(l, p_at);
end $$;

create or replace function public.design_page_request(p_code text, p_text text, p_name text default null, p_pin jsonb default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.design_page_request(now(), p_code, p_text, p_name, p_pin)
$$;

-- ============================================================ 5. the address of the page, once for the whole team
-- The host the links are made with ("suryax-design.example.workers.dev", later the company's own), kept in the setting
-- 'suryax'. Blank takes it away: each phone then uses what was typed on it.
create or replace function private.design_host(p_by uuid, p_at timestamptz, p_host text) returns text
language plpgsql security definer set search_path = public as $$
declare v_host text := lower(btrim(coalesce(p_host, '')));
begin
  perform private.suryax_need(p_by);
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  perform private.need(v_host = '' or (length(v_host) <= 200 and v_host ~ '^[a-z0-9]([a-z0-9-]*[a-z0-9])?([.][a-z0-9]([a-z0-9-]*[a-z0-9])?)+$'), 'invalid_value');
  insert into public.settings as x (key, value, updated_at, updated_by) values ('suryax', jsonb_build_object('design_page', v_host), p_at, p_by)
  on conflict (key) do update set value = x.value || excluded.value, updated_at = p_at, updated_by = p_by;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'settings.updated', 'settings', jsonb_build_object('key', 'suryax', 'changed', jsonb_build_array('design_page')));
  return nullif(v_host, '');
end $$;

create or replace function public.design_host(p_host text) returns text
language sql security definer set search_path = public as $$
  select private.design_host(public.current_staff_id(), now(), p_host)
$$;

-- The login check of SuryaX (request R94) also says the address, and whether the person may change it.
create or replace function private.suryax_me(p_by uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('staff_id', s.id, 'name', s.name, 'phone', s.phone, 'active', s.active,
                            'use', private.can(s.id, 'suryax.use'), 'settings', private.can(s.id, 'settings.edit'),
                            'design_page', coalesce((select value->>'design_page' from public.settings where key = 'suryax'), ''))
    from public.staff s where s.id = p_by
$$;

-- ============================================================ 6. the three notices ring on the phone
create or replace function private.push_kinds() returns text[]
language sql immutable as $$
  select array['new_lead', 'missed_call', 'time_to_leave', 'quote_request', 'dial', 'site_check',
               'design_opened', 'design_approved', 'design_change']
$$;

-- ============================================================ 7. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('design_link_make', 'design_links_of', 'design_links_mine', 'design_link_sent',
              'design_link_off', 'design_link_approve', 'design_request_done', 'design_host')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  -- the customer's page has no login: the code in the link is what opens it
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('design_page', 'design_page_seen', 'design_page_approve', 'design_page_request')
  loop
    execute format('revoke execute on function %s from public', f);
    execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('design_code', 'design_newer', 'design_sign_ok', 'design_state', 'design_public', 'design_tell',
              'design_link_make', 'design_links_of', 'design_links_mine', 'design_link_for', 'design_link_sent', 'design_link_off', 'design_link_approve',
              'design_request_done', 'design_page', 'design_page_seen', 'design_page_approve', 'design_page_request', 'design_host', 'suryax_me',
              'push_kinds')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
