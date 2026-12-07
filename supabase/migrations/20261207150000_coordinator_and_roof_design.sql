-- Request R95 (7 Dec 2026, 2:52 pm). Three things for the roof design work.
--
-- 1. The Project Coordinator. The role that does the technical survey and leads the installation is named
--    Project Coordinator (its key stays installation_lead: the Jobs rules use it), and its person is Rajkumar,
--    in place of the sample name Saurav. He has Use SuryaX.
-- 2. The technical survey and SuryaX. Whoever is asked for a technical survey of a lead (site access) picks
--    that lead in SuryaX, reads its facts and saves the roof plan on it. His surveys come first in his list.
-- 3. The design PDF. When SuryaX shares the design PDF, the drive function keeps one PDF per plan in Google
--    Drive and writes its link on the plan, for the lead page to open. Arka's database keeps the link only.

-- ============================================================ 1. the Project Coordinator
update public.roles set name = 'Project Coordinator' where key = 'installation_lead';

update public.staff set name = 'Rajkumar'
 where name = 'Saurav' and not exists (select 1 from public.staff where name = 'Rajkumar');

insert into public.staff_rights (staff_id, right_key)
select s.id, 'suryax.use'
  from public.staff s
  join public.staff_roles sr on sr.staff_id = s.id
  join public.roles r on r.id = sr.role_id and r.key = 'installation_lead'
 where s.active
on conflict do nothing;

-- ============================================================ 2. the plan's PDF
alter table public.roof_plans
  add column if not exists pdf_file    text,                             -- the file's id in Google Drive
  add column if not exists pdf_version int,                              -- the plan's version the PDF shows
  add column if not exists pdf_by      uuid references public.staff (id);
create index if not exists roof_plans_pdf_by on public.roof_plans (pdf_by) where pdf_by is not null;

-- The table shows a plan to whoever sees the lead at any level: the technical surveyor too.
drop policy if exists roof_plans_read on public.roof_plans;
create policy roof_plans_read on public.roof_plans for select to authenticated using (
  public.has_right('view.all') or public.can_see_lead(lead_id));

-- ============================================================ 3. the leads to pick from, with the surveys
-- The leads the person works (full access) and the leads he surveys (site access), open, in Nurture or won.
-- His work of today comes first, the earliest first: a visit of his, or a technical survey asked of him. Then
-- his other open surveys by their time, then by the next action, then the newest.
create or replace function private.suryax_leads(p_by uuid, p_at timestamptz, p_query text, p_limit int) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_q      text := nullif(trim(coalesce(p_query, '')), '');
  v_digits text := regexp_replace(coalesce(p_query, ''), '\D', '', 'g');
  v_day    date := private.local_day(p_at);
  v_out    jsonb;
begin
  perform private.suryax_need(p_by);
  select coalesce(jsonb_agg(x.j order by x.today nulls last, x.survey nulls last, x.next_at nulls last, x.updated_at desc), '[]'::jsonb) into v_out
    from (select jsonb_build_object('id', l.id, 'code', l.code, 'name', l.name, 'phone', l.phones[1], 'area', l.area,
                                    'address', l.address, 'stage', l.stage, 'status', l.status, 'visit_today', v.visit,
                                    'survey_at', sc.survey,
                                    'plans', (select count(*) from public.roof_plans p where p.lead_id = l.id)) as j,
                 least(v.visit, case when private.local_day(sc.survey) = v_day then sc.survey end) as today,
                 sc.survey, l.next_step_at as next_at, l.updated_at
            from public.leads l
            left join lateral (select min(b.visit_at) as visit from public.survey_bookings b
                                where b.lead_id = l.id and b.executive_id = p_by and private.local_day(b.visit_at) = v_day
                                  and b.status in ('pencilled', 'confirmed', 'met', 'done')) v on true
            left join lateral (select min(c.check_at) as survey from public.site_checks c
                                where c.lead_id = l.id and c.installer_id = p_by and c.status = 'asked') sc on true
           where l.status in ('open', 'later', 'won')
             and private.lead_access(p_by, l.id) in ('full', 'site')
             and (v_q is null or l.code ilike '%' || v_q || '%' or l.name ilike '%' || v_q || '%'
                  or (length(v_digits) >= 3 and (l.code like '%' || v_digits
                      or exists (select 1 from unnest(l.phones) ph where ph like '%' || v_digits || '%'))))
           order by least(v.visit, case when private.local_day(sc.survey) = v_day then sc.survey end) nulls last,
                    sc.survey nulls last, l.next_step_at nulls last, l.updated_at desc
           limit greatest(1, least(coalesce(p_limit, 40), 100))) x;
  return v_out;
end $$;

-- One lead's facts for a plan, for whoever sees the lead at any level. works: he may save a plan on it (he
-- works the lead, or surveys it). survey: the technical survey asked of him and still open, with what to
-- look at. Each plan carries its PDF link.
create or replace function private.suryax_lead(p_by uuid, p_lead uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  perform private.suryax_need(p_by);
  perform private.need(exists (select 1 from public.leads where id = p_lead), 'not_found');
  perform private.need(private.lead_access(p_by, p_lead) is not null, 'not_allowed');
  select jsonb_build_object(
           'id', l.id, 'code', l.code, 'name', l.name, 'phones', to_jsonb(l.phones), 'address', l.address, 'area', l.area,
           'lat', l.lat, 'lng', l.lng, 'floors', l.floors, 'discom', l.discom, 'sanctioned_kw', l.sanctioned_kw,
           'phase', l.phase, 'roof_type', l.roof_type, 'stage', l.stage, 'status', l.status,
           'works', private.lead_access(p_by, l.id) in ('full', 'site'),
           'survey', (select jsonb_build_object('id', c.id, 'check_at', c.check_at, 'what', to_jsonb(c.what), 'note', c.note,
                                    'asked_by', (select name from public.staff where id = c.asked_by))
                        from public.site_checks c
                       where c.lead_id = l.id and c.installer_id = p_by and c.status = 'asked'
                       order by c.check_at limit 1),
           'requirement', (select jsonb_build_object('line', r.id, 'version', r.version, 'name', r.name,
                                    'system_kw', r.system_kw, 'system_type', r.system_type, 'panel_brand', r.panel_brand,
                                    'panel_watt', r.panel_watt, 'panel_count', r.panel_count,
                                    'structure_material', r.structure_material, 'structure_mounting', r.structure_mounting,
                                    'structure_height', r.structure_height)
                             from public.requirement_lines r where r.lead_id = l.id and r.active
                            order by r.updated_at desc limit 1),
           'plans', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'version', p.version, 'title', p.title,
                                    'summary', p.summary, 'updated_at', p.updated_at,
                                    'updated_by', (select name from public.staff where id = p.updated_by),
                                    'pdf_link', p.pdf_link, 'pdf_at', p.pdf_at, 'pdf_version', p.pdf_version)
                                    order by p.updated_at desc), '[]'::jsonb)
                       from public.roof_plans p where p.lead_id = l.id))
    into v from public.leads l where l.id = p_lead;
  return v;
end $$;

-- ============================================================ 4. saving and reading: the surveyor too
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
  perform private.need(private.lead_access(p_by, p_lead) in ('full', 'site'), 'not_allowed');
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

create or replace function private.roof_plan_get(p_by uuid, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.roof_plans;
begin
  perform private.suryax_need(p_by);
  select * into r from public.roof_plans where id = p_id;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, r.lead_id) is not null or private.can(p_by, 'view.all'), 'not_allowed');
  return jsonb_build_object('id', r.id, 'lead_id', r.lead_id, 'version', r.version, 'plan', r.plan, 'summary', r.summary,
           'title', r.title, 'updated_at', r.updated_at, 'pdf_link', r.pdf_link, 'pdf_at', r.pdf_at, 'pdf_version', r.pdf_version,
           'code', (select code from public.leads where id = r.lead_id), 'lead_name', (select name from public.leads where id = r.lead_id),
           'updated_by', (select name from public.staff where id = r.updated_by));
end $$;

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
           where (p.made_by = p_by or p.updated_by = p_by or private.lead_access(p_by, p.lead_id) in ('full', 'site'))
           order by p.updated_at desc
           limit greatest(1, least(coalesce(p_limit, 200), 500))) x;
  return v;
end $$;

-- ============================================================ 5. the design PDF's link
-- Asked by the drive function, as the person, before it uploads a PDF: may he, and what is the file called.
-- Answers the lead's code and name, the plan's version and the file already kept for this plan (the next
-- PDF replaces it: one PDF per plan).
create or replace function private.roof_plan_pdf_ready(p_by uuid, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.roof_plans;
begin
  perform private.suryax_need(p_by);
  select * into r from public.roof_plans where id = p_id;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, r.lead_id) in ('full', 'site'), 'not_allowed');
  return jsonb_build_object('id', r.id, 'lead_id', r.lead_id, 'version', r.version, 'pdf_file', r.pdf_file,
           'code', (select code from public.leads where id = r.lead_id), 'name', (select name from public.leads where id = r.lead_id));
end $$;

create or replace function public.roof_plan_pdf_ready(p_id text) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.roof_plan_pdf_ready(public.current_staff_id(), p_id)
$$;

-- Writes the PDF's link on the plan: a Google Drive address only. p_version is the plan's version the PDF
-- shows (the newest when not given). The plan itself and its version do not change.
create or replace function private.roof_plan_pdf_set(p_by uuid, p_at timestamptz, p_id text, p_link text, p_file text, p_version int)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.roof_plans;
begin
  perform private.suryax_need(p_by);
  select * into r from public.roof_plans where id = p_id for update;
  perform private.need(found, 'not_found');
  perform private.need(private.lead_access(p_by, r.lead_id) in ('full', 'site'), 'not_allowed');
  perform private.need(coalesce(p_link, '') ~ '^https://(drive|docs)\.google\.com/[^[:space:]]{8,}$' and length(p_link) <= 500, 'invalid_value');
  perform private.need(p_file is null or p_file ~ '^[A-Za-z0-9_-]{10,200}$', 'invalid_value');
  perform private.need(p_version is null or (p_version >= 1 and p_version <= r.version), 'invalid_value');
  update public.roof_plans
     set pdf_link = p_link, pdf_file = coalesce(p_file, pdf_file), pdf_at = p_at, pdf_version = coalesce(p_version, r.version), pdf_by = p_by
   where id = p_id
  returning * into r;
  return jsonb_build_object('id', r.id, 'lead_id', r.lead_id, 'version', r.version, 'pdf_link', r.pdf_link, 'pdf_at', r.pdf_at,
           'pdf_version', r.pdf_version);
end $$;

create or replace function public.roof_plan_pdf_set(p_id text, p_link text, p_file text default null, p_version int default null)
returns jsonb
language sql security definer set search_path = public as $$
  select private.roof_plan_pdf_set(public.current_staff_id(), now(), p_id, p_link, p_file, p_version)
$$;

-- ============================================================ 6. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('roof_plan_pdf_ready', 'roof_plan_pdf_set')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('suryax_leads', 'suryax_lead', 'roof_plan_save', 'roof_plan_get',
              'roof_plans_mine', 'roof_plan_pdf_ready', 'roof_plan_pdf_set')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
