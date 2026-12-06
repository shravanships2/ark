-- SuryaX on Arka's leads (request R94, 7 Dec 2026; the suryax repository's docs/arka-link-solution.md).
--
-- SuryaX is ST Green's roof design app (the Roof Planner until 5.4, its own repository shravanships2/suryax).
-- From version 6.0 it works on Arka's leads and keeps its plans here, so a roof design is found from the lead and
-- survives a lost or reset phone.
--
-- The rules in plain words:
--   * SuryaX opens only for a person with the person right Use SuryaX (suryax.use). The admin (People and roles)
--     switches it on the person's page; the login is the person's Arka login (Shravan, 7 Dec: "I'm the admin and
--     I'll add the employees by making their account for them, only then they can use this app"). Everyone who
--     holds People and roles today gets it, so the admin can start.
--   * The executive picks the lead in SuryaX from the leads he works (full access), his visits of today first.
--     SuryaX takes the lead's facts and its newest active requirement (size, panel, structure) to start the plan,
--     and the lead's code is the plan's ST Green ID.
--   * A plan belongs to one lead. Each save sends the whole plan; the newest is kept, with its version counted.
--     A save made from an older version than the newest is refused (stale_version, the newest version in the
--     detail), so one phone never overwrites another phone's work: SuryaX then keeps both.
--   * Whoever sees the lead (full or watch, and View everything) reads its plans; whoever works it saves them.
--     SuryaX deletes nothing here.
--   * Only the plan is kept, no PDF or video (Shravan, 7 Dec: the space). pdf_link is for a link to the design
--     PDF kept elsewhere, when there is one; the PDF and the video are made again from the plan at any time.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private that
-- takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the right, switched on for one person
insert into public.rights (key, area, position, label, detail, scope)
select 'suryax.use', 'team', coalesce(max(position), 0) + 1, 'Use SuryaX',
       'Log in to SuryaX, the roof design app, and keep roof designs on the leads you work', 'person'
  from public.rights where area = 'team'
on conflict (key) do nothing;

insert into public.staff_rights (staff_id, right_key)
select s.id, 'suryax.use' from public.staff s
 where s.active and private.can(s.id, 'people.manage')
on conflict do nothing;

-- ============================================================ 2. the plans
create table public.roof_plans (
  id          text primary key check (id ~ '^[A-Za-z0-9_-]{4,80}$'),   -- the plan's own id in SuryaX
  lead_id     uuid not null references public.leads (id) on delete cascade,
  version     int not null default 1 check (version >= 1),           -- 1 on the first save, one more each save
  plan        jsonb not null,                                        -- the plan as SuryaX keeps it, without the map picture
  summary     jsonb not null default '{}'::jsonb,                    -- for lists and the lead page (SCHEMA.md)
  title       text,                                                  -- the customer's name as written in the plan
  app_version text,                                                  -- the SuryaX that saved it
  pdf_link    text,                                                  -- a link to the design PDF kept elsewhere, if any
  pdf_at      timestamptz,
  made_by     uuid not null references public.staff (id),
  made_at     timestamptz not null,
  updated_by  uuid not null references public.staff (id),
  updated_at  timestamptz not null
);
create index roof_plans_lead on public.roof_plans (lead_id, updated_at desc);
create index roof_plans_updated_by on public.roof_plans (updated_by, updated_at desc);

alter table public.roof_plans enable row level security;
revoke all on public.roof_plans from anon, authenticated;
grant select on public.roof_plans to authenticated;
create policy roof_plans_read on public.roof_plans for select to authenticated using (
  public.has_right('view.all') or public.can_see_lead(lead_id, true));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'roof_plans') then
    alter publication supabase_realtime add table public.roof_plans;
  end if;
end
$do$;

-- ============================================================ 3. who may use SuryaX
create or replace function private.suryax_need(p_by uuid) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  perform private.need(p_by is not null and exists (select 1 from public.staff where id = p_by and active), 'not_staff');
  perform private.need(private.can(p_by, 'suryax.use'), 'suryax_off');
end $$;

-- The signed-in person as SuryaX needs them: the name for "Prepared by", and whether SuryaX is open to them.
-- Null for a login with no person in the team.
create or replace function private.suryax_me(p_by uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('staff_id', s.id, 'name', s.name, 'phone', s.phone, 'active', s.active,
                            'use', private.can(s.id, 'suryax.use'))
    from public.staff s where s.id = p_by
$$;

create or replace function public.suryax_me() returns jsonb
language sql stable security definer set search_path = public as $$
  select private.suryax_me(public.current_staff_id())
$$;

-- ============================================================ 4. the leads to pick from
-- The leads the person works (full access) that are open, in Nurture or won: his visits of today first (the
-- earliest first), then by the next action, then the newest. p_query finds a lead by its code (with or without
-- the letters), its name, or three or more digits of a phone number.
create or replace function private.suryax_leads(p_by uuid, p_at timestamptz, p_query text, p_limit int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_q      text := nullif(trim(coalesce(p_query, '')), '');
  v_digits text := regexp_replace(coalesce(p_query, ''), '\D', '', 'g');
  v_day    date := private.local_day(p_at);
  v_out    jsonb;
begin
  perform private.suryax_need(p_by);
  select coalesce(jsonb_agg(x.j order by x.visit nulls last, x.next_at nulls last, x.updated_at desc), '[]'::jsonb) into v_out
    from (select jsonb_build_object('id', l.id, 'code', l.code, 'name', l.name, 'phone', l.phones[1], 'area', l.area,
                                    'address', l.address, 'stage', l.stage, 'status', l.status, 'visit_today', v.visit,
                                    'plans', (select count(*) from public.roof_plans p where p.lead_id = l.id)) as j,
                 v.visit, l.next_step_at as next_at, l.updated_at
            from public.leads l
            left join lateral (select min(b.visit_at) as visit from public.survey_bookings b
                                where b.lead_id = l.id and b.executive_id = p_by and private.local_day(b.visit_at) = v_day
                                  and b.status in ('pencilled', 'confirmed', 'met', 'done')) v on true
           where l.status in ('open', 'later', 'won')
             and private.lead_access(p_by, l.id) = 'full'
             and (v_q is null or l.code ilike '%' || v_q || '%' or l.name ilike '%' || v_q || '%'
                  or (length(v_digits) >= 3 and (l.code like '%' || v_digits
                      or exists (select 1 from unnest(l.phones) ph where ph like '%' || v_digits || '%'))))
           order by v.visit nulls last, l.next_step_at nulls last, l.updated_at desc
           limit greatest(1, least(coalesce(p_limit, 40), 100))) x;
  return v_out;
end $$;

create or replace function public.suryax_leads(p_query text default null, p_limit int default 40) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.suryax_leads(public.current_staff_id(), now(), p_query, p_limit)
$$;

-- One lead's facts for a plan: name, phones, address, place, floors, the connection, its newest active
-- requirement line (size, panel, structure), and the plans already on it. Full or watch access.
create or replace function private.suryax_lead(p_by uuid, p_lead uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  perform private.suryax_need(p_by);
  perform private.need(exists (select 1 from public.leads where id = p_lead), 'not_found');
  perform private.need(private.lead_access(p_by, p_lead) in ('full', 'watch'), 'not_allowed');
  select jsonb_build_object(
           'id', l.id, 'code', l.code, 'name', l.name, 'phones', to_jsonb(l.phones), 'address', l.address, 'area', l.area,
           'lat', l.lat, 'lng', l.lng, 'floors', l.floors, 'discom', l.discom, 'sanctioned_kw', l.sanctioned_kw,
           'phase', l.phase, 'roof_type', l.roof_type, 'stage', l.stage, 'status', l.status,
           'works', private.lead_access(p_by, l.id) = 'full',
           'requirement', (select jsonb_build_object('line', r.id, 'version', r.version, 'name', r.name,
                                    'system_kw', r.system_kw, 'system_type', r.system_type, 'panel_brand', r.panel_brand,
                                    'panel_watt', r.panel_watt, 'panel_count', r.panel_count,
                                    'structure_material', r.structure_material, 'structure_mounting', r.structure_mounting,
                                    'structure_height', r.structure_height)
                             from public.requirement_lines r where r.lead_id = l.id and r.active
                            order by r.updated_at desc limit 1),
           'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'version', p.version, 'title', p.title,
                                    'summary', p.summary, 'updated_at', p.updated_at,
                                    'updated_by', (select name from public.staff where id = p.updated_by))
                                    order by p.updated_at desc), '[]'::jsonb)
                       from public.roof_plans p where p.lead_id = l.id))
    into v from public.leads l where l.id = p_lead;
  return v;
end $$;

create or replace function public.suryax_lead(p_lead uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.suryax_lead(public.current_staff_id(), p_lead)
$$;

-- ============================================================ 5. saving and reading a plan
-- Saves the whole plan on the lead. p_base is the version the phone started from: 0 for a plan the database
-- does not have yet. A plan saved on another lead stays there (other_lead); a save from an older version is
-- refused with stale_version and the newest version in the detail. Plans bigger than 1.5 MB are refused.
create or replace function private.roof_plan_save(p_by uuid, p_at timestamptz, p_id text, p_lead uuid, p_base int,
  p_plan jsonb, p_summary jsonb, p_title text, p_app text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.roof_plans;
begin
  perform private.suryax_need(p_by);
  perform private.need(p_id ~ '^[A-Za-z0-9_-]{4,80}$', 'invalid_value');
  perform private.need(p_plan is not null and jsonb_typeof(p_plan) = 'object', 'invalid_value');
  perform private.need(p_summary is null or jsonb_typeof(p_summary) = 'object', 'invalid_value');
  perform private.need(octet_length(p_plan::text) <= 1500000, 'plan_too_big');
  perform private.need(exists (select 1 from public.leads where id = p_lead), 'not_found');
  perform private.need(private.lead_access(p_by, p_lead) = 'full', 'not_allowed');
  select * into r from public.roof_plans where id = p_id for update;
  if not found then
    insert into public.roof_plans (id, lead_id, version, plan, summary, title, app_version, made_by, made_at, updated_by, updated_at)
    values (p_id, p_lead, 1, p_plan, coalesce(p_summary, '{}'::jsonb), nullif(trim(coalesce(p_title, '')), ''),
            nullif(trim(coalesce(p_app, '')), ''), p_by, p_at, p_by, p_at)
    returning * into r;
  else
    perform private.need(r.lead_id = p_lead, 'other_lead');
    if coalesce(p_base, 0) <> r.version then
      raise exception 'stale_version' using detail = r.version::text;
    end if;
    update public.roof_plans
       set version = r.version + 1, plan = p_plan, summary = coalesce(p_summary, '{}'::jsonb),
           title = nullif(trim(coalesce(p_title, '')), ''), app_version = nullif(trim(coalesce(p_app, '')), ''),
           updated_by = p_by, updated_at = p_at
     where id = p_id
    returning * into r;
  end if;
  return jsonb_build_object('id', r.id, 'lead_id', r.lead_id, 'version', r.version, 'updated_at', r.updated_at);
end $$;

create or replace function public.roof_plan_save(p_id text, p_lead uuid, p_base int, p_plan jsonb,
  p_summary jsonb default '{}'::jsonb, p_title text default null, p_app text default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.roof_plan_save(public.current_staff_id(), now(), p_id, p_lead, p_base, p_plan, p_summary, p_title, p_app)
$$;

-- One plan, whole, to open it on another phone: with the lead's code and name and who saved it last.
create or replace function private.roof_plan_get(p_by uuid, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.roof_plans;
begin
  perform private.suryax_need(p_by);
  select * into r from public.roof_plans where id = p_id;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, r.lead_id) in ('full', 'watch') or private.can(p_by, 'view.all'), 'not_allowed');
  return jsonb_build_object('id', r.id, 'lead_id', r.lead_id, 'version', r.version, 'plan', r.plan, 'summary', r.summary,
           'title', r.title, 'updated_at', r.updated_at,
           'code', (select code from public.leads where id = r.lead_id), 'lead_name', (select name from public.leads where id = r.lead_id),
           'updated_by', (select name from public.staff where id = r.updated_by));
end $$;

create or replace function public.roof_plan_get(p_id text) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.roof_plan_get(public.current_staff_id(), p_id)
$$;

-- The plans of a person, newest first, without the plans themselves: those they made or saved last, and those on
-- the leads they work. For a new or reset phone (SuryaX, Plans in Arka).
create or replace function private.roof_plans_mine(p_by uuid, p_limit int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  perform private.suryax_need(p_by);
  select coalesce(jsonb_agg(x.j order by x.updated_at desc), '[]'::jsonb) into v
    from (select jsonb_build_object('id', p.id, 'lead_id', p.lead_id, 'code', l.code, 'lead_name', l.name, 'version', p.version,
                                    'title', p.title, 'summary', p.summary, 'updated_at', p.updated_at,
                                    'updated_by', (select name from public.staff where id = p.updated_by)) as j,
                 p.updated_at
            from public.roof_plans p join public.leads l on l.id = p.lead_id
           where (p.made_by = p_by or p.updated_by = p_by or private.lead_access(p_by, p.lead_id) = 'full')
           order by p.updated_at desc
           limit greatest(1, least(coalesce(p_limit, 200), 500))) x;
  return v;
end $$;

create or replace function public.roof_plans_mine(p_limit int default 200) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.roof_plans_mine(public.current_staff_id(), p_limit)
$$;

-- ============================================================ 6. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('suryax_me', 'suryax_leads', 'suryax_lead', 'roof_plan_save',
              'roof_plan_get', 'roof_plans_mine')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('suryax_need', 'suryax_me', 'suryax_leads', 'suryax_lead',
              'roof_plan_save', 'roof_plan_get', 'roof_plans_mine')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
