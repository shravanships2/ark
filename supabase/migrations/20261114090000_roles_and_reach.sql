-- Arka Build 15 (db-platform, contract 4.1 with 4.4 and 4.5): the roles and their reach, the customers list,
-- places and the location trail.
--
-- The rules in plain words:
--   * The Operations manager (role key manager) runs the Jobs section and all the money on jobs: every job
--     and step, reopening a step, loan jobs and their files, the customer's documents, verifying, reversing
--     and refunding money, approving attendance, giving tasks and planning trips. The leads are no longer
--     his (Bharat, 13 Nov 2026).
--   * Shravan works under one login. The "Shravan (Manager)" login hands its open work to the CEO and is
--     archived, as staff_archive does it.
--   * View everything (view.all) reads every record and changes none. Every select policy made before this
--     build, on the tables and on the storage buckets, also lets its holder read. Notifications stay with
--     the person they are for: a push is a message to someone, not a record of the work, and the app rings
--     for every notification it can read. No function's permission check counts view.all, so every change
--     stays refused. The reads that check rights themselves open to it where this part owns them; the others
--     are listed in SCHEMA.md for their owners.
--   * The customers list: one row per won lead, with its job, the money due, open tickets and referrals.
--   * Places (an office, the DISCOM offices, bank branches) name the stops of the location trail (note 46):
--     tracked people only, from check-in to check-out; stops, not dots; kept 7 days; a checked-in phone that
--     sends nothing for 20 minutes is flagged to those who approve attendance, once an hour.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the Operations manager's rights
-- Exactly the rights of 13 Nov 2026 (contract 4.1), kept in the catalogue's order as role_save keeps them. He
-- loses Every lead and Give leads; he gains all the money, refunds, the attendance approval, loan jobs and
-- their files, the customer's documents and Give tasks and plan trips.
update public.roles r set rights = array(
    select k.key from public.rights k
     where k.key = any (array['jobs.all', 'jobs.reopen', 'jobs.loans', 'loans.files', 'documents.view', 'customers.edit',
                              'money.all', 'money.view', 'money.refund', 'attendance.view_all', 'attendance.approve', 'tasks.give'])
     order by array_position(array['leads', 'jobs', 'money', 'team'], k.area), k.position)
 where r.key = 'manager';

-- ============================================================ 2. one login for Shravan
-- Retires a second login of the CEO's. Its open work goes to the CEO, the first active holder of the owner
-- role by name: the open and Nurture leads it owns or calls for (each with an assigned line), its open tasks,
-- the job steps it still has to do, the dues it collects, its open tickets, visits, technical checks and the
-- help asked of it; a recipe step that named it goes back to its role. Then the login is archived (inactive,
-- archived_at, archived_by the CEO): this is staff_archive done in the CEO's name, so nobody needs to be
-- signed in. Returns the archived row; a row already archived is returned as it is. owner_needed when nobody
-- else active holds the owner role.
create or replace function private.staff_retire_to_ceo(p_staff uuid, p_at timestamptz default now()) returns public.staff
language plpgsql security definer set search_path = public as $$
declare
  s     public.staff%rowtype;
  v_ceo uuid;
begin
  select * into s from public.staff where id = p_staff;
  if not found then raise exception 'not_found'; end if;
  if not s.active then return s; end if;
  select o.id into v_ceo
    from public.staff o join public.staff_roles sr on sr.staff_id = o.id join public.roles k on k.id = sr.role_id
   where o.active and o.id <> p_staff and k.key = 'owner'
   order by o.name, o.id limit 1;
  perform private.need(v_ceo is not null, 'owner_needed');
  return private.staff_archive(v_ceo, p_at, p_staff, s.name, v_ceo);
end $$;

-- The "Shravan (Manager)" login (Bharat, 13 Nov 2026: Shravan has the CEO login only).
select private.staff_retire_to_ceo(s.id, now())
  from public.staff s
 where s.name = 'Shravan (Manager)' and s.active
   and exists (select 1 from public.staff o join public.staff_roles sr on sr.staff_id = o.id join public.roles k on k.id = sr.role_id
                where o.active and o.id <> s.id and k.key = 'owner');

-- ============================================================ 3. View everything reads every record
-- Every select policy there was before this build (listed from pg_policies), each as it was with View
-- everything in front: "or the person holds view.all". The check runs once per query, not once per row.
-- Left as they are: notif_read (each person's own pushes), the write policies, and the server's own checks
-- of the selfie and lead-file uploads (role postgres).

-- People, roles and Settings (everyone in the team reads these already; View everything is said here too).
alter policy roles_read       on public.roles        using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy staff_read       on public.staff        using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy sr_read          on public.staff_roles  using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy staff_rights_read on public.staff_rights using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy rights_read      on public.rights       using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy settings_read    on public.settings     using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy holidays_read    on public.holidays     using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy customers_read   on public.customers    using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy stage_names_read on public.stage_names  using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy recipe_read      on public.job_step_recipe using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
alter policy log_read         on public.activity_log using ((select public.has_right('view.all')) or (public.has_right('people.manage')));

-- Attendance and the old location points.
alter policy att_days_read on public.attendance_days using ((select public.has_right('view.all'))
  or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));
alter policy att_req_read on public.attendance_requests using ((select public.has_right('view.all'))
  or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));
alter policy att_adj_read on public.attendance_adjustments using ((select public.has_right('view.all'))
  or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));
alter policy loc_read on public.location_points using ((select public.has_right('view.all'))
  or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));

-- Leads and everything on them.
alter policy leads_read        on public.leads                using ((select public.has_right('view.all')) or (public.can_see_lead(id)));
alter policy lead_helpers_read on public.lead_helpers         using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy bookings_read     on public.survey_bookings      using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy surveys_read      on public.surveys              using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy site_checks_read  on public.site_checks          using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy req_lines_read    on public.requirement_lines    using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy req_versions_read on public.requirement_versions using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id)));
alter policy quotes_read       on public.quotes               using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id, true)));
alter policy enquiries_read    on public.enquiries            using ((select public.has_right('view.all')) or (public.can_see_lead(lead_id, true)));
alter policy call_records_read on public.call_records using ((select public.has_right('view.all'))
  or (staff_id = public.current_staff_id() or public.has_right('leads.all')
      or (lead_id is not null and public.can_see_lead(lead_id, true))));

-- Jobs, documents, money and service.
alter policy jobs_read          on public.jobs              using ((select public.has_right('view.all')) or (public.can_see_job(id)));
alter policy job_history_read   on public.job_stage_history using ((select public.has_right('view.all')) or (public.can_see_job(job_id)));
alter policy job_people_read    on public.job_people        using ((select public.has_right('view.all')) or (public.can_see_job(job_id)));
alter policy job_steps_read     on public.job_steps         using ((select public.has_right('view.all')) or (public.can_see_job(job_id)));
alter policy documents_read     on public.documents         using ((select public.has_right('view.all')) or (public.can_see_documents(job_id, folder)));
alter policy pay_steps_read     on public.payment_steps     using ((select public.has_right('view.all')) or (public.can_see_money(job_id)));
alter policy collections_read   on public.collections       using ((select public.has_right('view.all')) or (public.can_see_money(job_id)));
alter policy loans_read         on public.loans             using ((select public.has_right('view.all')) or (public.can_see_money(job_id)));
alter policy cancellations_read on public.job_cancellations using ((select public.has_right('view.all')) or (public.can_see_money(job_id)));
alter policy tickets_read       on public.service_tickets   using ((select public.has_right('view.all')) or (public.can_see_job(job_id)));

-- Tasks, help requests and the timeline.
alter policy tasks_read        on public.tasks        using ((select public.has_right('view.all')) or (public.can_see_task(id)));
alter policy task_helpers_read on public.task_helpers using ((select public.has_right('view.all')) or (public.can_see_task(task_id)));
alter policy help_read on public.help_requests using ((select public.has_right('view.all'))
  or (from_staff = public.current_staff_id() or to_staff = public.current_staff_id()
      or (lead_id is not null and public.can_see_lead(lead_id, true)) or (job_id is not null and public.can_see_job(job_id))));
alter policy timeline_read on public.timeline using ((select public.has_right('view.all'))
  or ((lead_id is not null and public.can_see_lead(lead_id, true))
      or (job_id is not null and public.can_see_job(job_id) and (kind <> 'payment' or public.can_see_money(job_id)))));

-- The storage buckets (Supabase Storage, when it exists): selfies, profile photos, lead files and job files.
-- View everything reads every file in each bucket; uploading stays with the rules as they were.
do $do$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    alter policy selfies_read on storage.objects using (
      (bucket_id = 'selfies' and (select public.has_right('view.all')))
      or (bucket_id = 'selfies' and ((storage.foldername(name))[1] = public.current_staff_id()::text
                                     or public.has_right('attendance.view_all'))));
    alter policy profile_photos_read on storage.objects using (
      (bucket_id = 'profile-photos' and (select public.has_right('view.all')))
      or (bucket_id = 'profile-photos' and public.current_staff_id() is not null));
    alter policy lead_files_read on storage.objects using (
      (bucket_id = 'lead-files' and (select public.has_right('view.all')))
      or (bucket_id = 'lead-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_see_lead(((storage.foldername(name))[1])::uuid, true) end));
    alter policy job_files_read on storage.objects using (
      (bucket_id = 'job-files' and (select public.has_right('view.all')))
      or (bucket_id = 'job-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        when (storage.foldername(name))[2] = 'money' then public.can_see_money(((storage.foldername(name))[1])::uuid)
        else public.can_see_job(((storage.foldername(name))[1])::uuid) end));
  end if;
end
$do$;

-- The two attendance reads that check rights themselves: View everything reads everyone's month and streak,
-- as Everyone's attendance does (the rest as before).
create or replace function public.attendance_month_report(p_month date, p_until date default null)
returns table (staff_id uuid, name text, present_days int, late_days int, late_minutes int, excused_days int,
               early_approved_minutes int, early_unapproved_minutes int, absent_days int, auto_check_outs int)
language sql stable set search_path = public as $$
  with s as (select private.att_settings() as v),
  bounds as (
    select date_trunc('month', p_month)::date as m0,
           least((date_trunc('month', p_month) + interval '1 month - 1 day')::date,
                 coalesce(p_until, private.att_today((select v from s)))) as m1),
  working as (
    select g::date as day from bounds, generate_series(bounds.m0, bounds.m1, interval '1 day') g
     where private.is_working_day(g::date, (select v from s))),
  days as (select * from public.attendance_days_effective e, bounds
            where e.day between bounds.m0 and bounds.m1)
  select st.id, st.name,
         count(d.*) filter (where d.check_in_at is not null)::int,
         count(d.*) filter (where d.late_minutes_final > 0)::int,
         coalesce(sum(d.late_minutes_final), 0)::int,
         count(d.*) filter (where d.excused)::int,
         coalesce(sum(d.early_minutes_approved), 0)::int,
         coalesce(sum(d.early_unapproved_final), 0)::int,
         ((select count(*) from working w)
           - count(d.*) filter (where d.check_in_at is not null and d.day in (select day from working)))::int,
         count(d.*) filter (where d.auto_check_out)::int
    from public.staff st
    left join days d on d.staff_id = st.id
   where st.tracked and st.active
     and (st.id = public.current_staff_id() or public.has_right('attendance.view_all') or public.has_right('view.all'))
   group by st.id, st.name
   order by st.name
$$;

create or replace function public.attendance_on_time_streak(p_staff uuid default null, p_today date default null)
returns int language plpgsql stable set search_path = public as $$
declare
  s     jsonb := private.att_settings();
  who   uuid := coalesce(p_staff, public.current_staff_id());
  d     date := coalesce(p_today, private.att_today(s));
  n     int := 0;
  rec   record;
  guard int := 0;
begin
  if who <> public.current_staff_id() and not (public.has_right('attendance.view_all') or public.has_right('view.all')) then
    raise exception 'not_allowed';
  end if;
  -- today counts only once checked in
  if not exists (select 1 from public.attendance_days where staff_id = who and day = d and check_in_at is not null) then
    d := d - 1;
  end if;
  loop
    guard := guard + 1;
    exit when guard > 400;
    if not private.is_working_day(d, s) then d := d - 1; continue; end if;
    select * into rec from public.attendance_days_effective where staff_id = who and day = d;
    exit when not found or rec.check_in_at is null or rec.late_minutes_final > 0;
    n := n + 1;
    d := d - 1;
  end loop;
  return n;
end $$;

-- ============================================================ 4. the customers list (sprint 3a)
-- One row per won lead: the lead's id is the customer's id in the app. It reads as the person (security
-- invoker), so each row holds only what that person may see. The won leads come from the leads the person
-- sees and from the jobs the person sees, so the Operations manager and the document coordinator, who see no
-- leads, still have every customer of their jobs; their contact details then come from the customer record
-- made at Won, and whoever sees the lead reads the lead's own, newer ones. The job is the lead's latest (a
-- lead has one job today), with its stage and state; jobs counts the lead's jobs. money_due is what the
-- customer owes now on those jobs (due and unpaid, cancelled jobs left out), null for someone who does not
-- see their money. won_at is the lead's Won (the booking, for someone who does not see the lead);
-- last_activity_at the newest key event on the lead (as the Leads list counts it) or any line on its jobs;
-- referred_leads the leads the customer brought (a count for everyone); open_tickets the open service
-- tickets on its jobs.
create view public.customer_list with (security_invoker = true) as
with won as (
  select l.id as lead_id from public.leads l where l.status = 'won'
  union
  select j.lead_id from public.jobs j
)
select w.lead_id,
       coalesce(l.name, c.name) as name,
       coalesce(l.phones[1], c.phones[1]) as phone,
       coalesce(l.area, c.area) as area,
       coalesce(l.address, c.address) as address,
       coalesce(j.discom, l.discom, c.discom) as discom,
       coalesce(l.consumer_no, c.consumer_no) as consumer_no,
       coalesce(j.pay_way, l.pay_way) as pay_way,
       j.id as job_id,
       j.job_no,
       j.stage,
       (select n.label from public.stage_names n where n.pipeline = 'job' and n.key = j.stage) as stage_name,
       j.state,
       (select count(*)::int from public.jobs x where x.lead_id = w.lead_id) as jobs,
       m.money_due,
       coalesce(l.won_at, j.booked_at) as won_at,
       greatest(
         (select max(t.at) from public.timeline t
           where t.lead_id = w.lead_id
             and t.kind in ('created', 'enquiry', 'call', 'visit', 'office_visit', 'whatsapp', 'survey', 'site_check',
                            'quote', 'note', 'status', 'assigned', 'stage', 'won', 'help')
             and not (t.kind = 'call' and coalesce(t.detail->>'try', 'false') = 'true')),
         (select max(t.at) from public.timeline t join public.jobs x on x.id = t.job_id where x.lead_id = w.lead_id))
         as last_activity_at,
       coalesce((select r.leads from public.customer_referrals r where r.customer_id = c.id), 0) as referred_leads,
       (select count(*)::int from public.service_tickets k join public.jobs x on x.id = k.job_id
         where x.lead_id = w.lead_id and k.status = 'open') as open_tickets
  from won w
  left join public.leads l on l.id = w.lead_id
  left join lateral (select x.* from public.jobs x where x.lead_id = w.lead_id order by x.booked_at desc, x.id desc limit 1) j on true
  left join public.customers c on c.id = coalesce(j.customer_id, l.customer_id)
  left join lateral (
    select case when count(*) > 0 then coalesce(sum(greatest(ps.amount_due - ps.amount_paid, 0))
                                                  filter (where ps.payer = 'customer' and ps.is_due and x.state <> 'cancelled'), 0)
           end::numeric(12, 2) as money_due
      from public.payment_steps ps join public.jobs x on x.id = ps.job_id
     where x.lead_id = w.lead_id) m on true;

revoke all on public.customer_list from anon, authenticated;
grant select on public.customer_list to authenticated;

-- ============================================================ 5. places (to name the stops of the trail)
-- The places Arka knows besides customers' sites and the office pin of Settings: an office, the Torrent and
-- DVVNL offices, bank branches and any other. Settings adds and changes them (place_save); a place taken out
-- of use (active false) keeps its name on the stops it already named. Who added or changed one is in the
-- activity log.
create table public.places (
  id        uuid primary key default gen_random_uuid(),
  kind      text not null check (kind in ('office', 'discom', 'bank', 'other')),
  name      text not null check (length(btrim(name)) between 1 and 80),
  lat       double precision not null check (lat between -90 and 90),
  lng       double precision not null check (lng between -180 and 180),
  radius_m  int not null default 150 check (radius_m between 50 and 1000),
  active    boolean not null default true
);

-- Adds a place (p_place null) or changes one: its kind, name, pin, radius (50 m to 1 km, as the office pin)
-- and whether it is in use (null keeps it). Settings only.
create or replace function private.place_save(p_by uuid, p_at timestamptz, p_place uuid, p_kind text, p_name text,
  p_lat double precision, p_lng double precision, p_radius_m int, p_active boolean default true) returns public.places
language plpgsql security definer set search_path = public as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  p      public.places%rowtype;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  perform private.need(p_kind in ('office', 'discom', 'bank', 'other'), 'invalid_value');
  perform private.need(length(v_name) between 1 and 80, 'name_required');
  perform private.need(p_lat between -90 and 90 and p_lng between -180 and 180, 'invalid_value');
  perform private.need(p_radius_m between 50 and 1000, 'radius_invalid');
  if p_place is null then
    insert into public.places (kind, name, lat, lng, radius_m, active)
    values (p_kind, v_name, p_lat, p_lng, p_radius_m, coalesce(p_active, true))
    returning * into p;
  else
    update public.places set kind = p_kind, name = v_name, lat = p_lat, lng = p_lng, radius_m = p_radius_m,
                             active = coalesce(p_active, active)
     where id = p_place
    returning * into p;
    if not found then raise exception 'not_found'; end if;
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, case when p_place is null then 'place.added' else 'place.changed' end, 'places', p.id,
          jsonb_build_object('name', p.name, 'kind', p.kind, 'radius_m', p.radius_m, 'active', p.active));
  return p;
end $$;

-- ============================================================ 6. the location trail (note 46)
-- A stop: the person stayed within about 100 m for 5 minutes (the phone decides), with where, the arrival
-- and the leaving. Kept 7 days (settings.attendance.trail_days), deleted each night.
create table public.location_stops (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff(id),
  day         date not null,                        -- the office day of the arrival
  lat         double precision not null,
  lng         double precision not null,
  place_name  text not null,
  place_kind  text not null check (place_kind in ('office', 'discom', 'bank', 'other', 'site', 'area')),
  place_id    uuid references public.places(id) on delete set null,
  lead_id     uuid references public.leads(id) on delete set null,
  arrived_at  timestamptz not null,
  left_at     timestamptz not null,
  check (left_at >= arrived_at),
  unique (staff_id, arrived_at)                     -- the same stop sent again is saved once
);
create index location_stops_day_idx on public.location_stops (staff_id, day);

-- The last position each tracked person's phone sent: when Arka got it (last_at, the server's clock) and
-- where the phone said the person was then. One row per person.
create table public.staff_location (
  staff_id    uuid primary key references public.staff(id),
  last_at     timestamptz not null,
  lat         double precision not null,
  lng         double precision not null,
  place_name  text not null
);

-- The words for where the phone was: the nearest active place whose radius holds it (its own name); else the
-- office pin of Settings ("Office, Sanjay Place"); else the nearest lead's site within 100 m ("Site: Ritu
-- Agrawal, Kamla Nagar"); else the area the phone found ("Sikandra"); with no area, how far from the office
-- ("2.4 km from the office"), or "Phone location" until the pin is set.
create or replace function private.stop_place(p_lat double precision, p_lng double precision, p_area text)
returns table (place_name text, place_kind text, place_id uuid, lead_id uuid)
language plpgsql stable security definer set search_path = public as $$
declare
  s      jsonb := private.att_settings();
  v_olat double precision := (s->'office'->>'lat')::double precision;
  v_olng double precision := (s->'office'->>'lng')::double precision;
  v_area text := nullif(btrim(left(coalesce(p_area, ''), 80)), '');
  p      public.places%rowtype;
  l      record;
begin
  select * into p from public.places x
   where x.active and private.distance_m(p_lat, p_lng, x.lat, x.lng) <= x.radius_m
   order by private.distance_m(p_lat, p_lng, x.lat, x.lng), x.name, x.id limit 1;
  if found then
    return query select p.name, p.kind, p.id, null::uuid;
    return;
  end if;
  if v_olat is not null and v_olng is not null
     and private.distance_m(p_lat, p_lng, v_olat, v_olng) <= coalesce((s->'office'->>'radius_m')::int, 150) then
    return query select private.place_words(p_lat, p_lng, null, s), 'office'::text, null::uuid, null::uuid;
    return;
  end if;
  -- a lead's site: a box of about 150 m first, then the real distance
  select x.id, x.name, x.area into l from public.leads x
   where x.lat between p_lat - 0.0015 and p_lat + 0.0015 and x.lng between p_lng - 0.0015 and p_lng + 0.0015
     and private.distance_m(p_lat, p_lng, x.lat, x.lng) <= 100
   order by private.distance_m(p_lat, p_lng, x.lat, x.lng), x.created_at desc, x.id limit 1;
  if found then
    return query select left('Site: ' || l.name || coalesce(', ' || nullif(btrim(l.area), ''), ''), 120), 'site'::text,
                        null::uuid, l.id;
    return;
  end if;
  return query select coalesce(v_area,
                               case when v_olat is not null and v_olng is not null
                                    then round((private.distance_m(p_lat, p_lng, v_olat, v_olng) / 1000)::numeric, 1)
                                         || ' km from the office'
                                    else 'Phone location' end),
                      'area'::text, null::uuid, null::uuid;
end $$;

-- Whether a point the phone sent has the shape it should: an object with lat and lng on the map, each time
-- key a time, and the area (if any) as text.
create or replace function private.trail_point_ok(e jsonb, p_times text[]) returns boolean
language plpgsql stable as $$
declare k text;
begin
  if jsonb_typeof(e) is distinct from 'object' or jsonb_typeof(e->'lat') is distinct from 'number'
     or jsonb_typeof(e->'lng') is distinct from 'number' then
    return false;
  end if;
  if (e->>'lat')::numeric not between -90 and 90 or (e->>'lng')::numeric not between -180 and 180 then return false; end if;
  if coalesce(jsonb_typeof(e->'area'), 'null') not in ('string', 'null') then return false; end if;
  foreach k in array p_times loop
    if jsonb_typeof(e->k) is distinct from 'string' or private.as_moment(e->>k) is null then return false; end if;
  end loop;
  return true;
end $$;

-- The phone's batch: its closed stops [{lat, lng, arrived_at, left_at, area}] and where it is now {lat, lng,
-- at} (area may come too). Only a tracked person who is checked in sends one (not_tracked, not_checked_in);
-- the phone sends its last batch before the check-out. A stop keeps within today's check-in: one that began
-- before it starts at the check-in, one that ended before it is left out, one that ends ahead of the
-- server's clock ends now; the same stop sent again is saved once. A malformed batch saves nothing
-- (invalid_value, detail p_stops[i] or p_now). A batch with a position (where it is now, else its newest stop,
-- each taken after the check-in) becomes the person's last seen at the server's clock. Returns how many new
-- stops were saved.
create or replace function private.location_sync(p_staff uuid, p_at timestamptz, p_stops jsonb, p_now jsonb default null)
returns int
language plpgsql security definer set search_path = public as $$
declare
  me      public.staff%rowtype;
  d       public.attendance_days%rowtype;
  v_stops jsonb := case when p_stops is null or jsonb_typeof(p_stops) = 'null' then '[]'::jsonb else p_stops end;
  v_now   jsonb := case when p_now is null or jsonb_typeof(p_now) = 'null' then null else p_now end;
  e       jsonb;
  i       int := 0;
  v_from  timestamptz;
  v_to    timestamptz;
  v_place record;
  v_one   int;
  v_n     int := 0;
  v_last  timestamptz;
  v_lat   double precision;
  v_lng   double precision;
  v_name  text;
begin
  select * into me from public.staff where id = p_staff and active;
  if not found then raise exception 'not_staff'; end if;
  if not me.tracked then raise exception 'not_tracked'; end if;
  select * into d from public.attendance_days
   where staff_id = p_staff and day = private.local_day(p_at) and check_in_at is not null and check_out_at is null;
  if not found then raise exception 'not_checked_in'; end if;
  if jsonb_typeof(v_stops) is distinct from 'array' then raise exception 'invalid_value' using detail = 'p_stops'; end if;
  if jsonb_array_length(v_stops) > 200 then raise exception 'invalid_value' using detail = 'p_stops'; end if;
  for e in select x from jsonb_array_elements(v_stops) x loop
    if not private.trail_point_ok(e, array['arrived_at', 'left_at'])
       or private.as_moment(e->>'left_at') < private.as_moment(e->>'arrived_at') then
      raise exception 'invalid_value' using detail = 'p_stops[' || i || ']';
    end if;
    i := i + 1;
  end loop;
  if v_now is not null and not private.trail_point_ok(v_now, array['at']) then
    raise exception 'invalid_value' using detail = 'p_now';
  end if;

  for e in select x from jsonb_array_elements(v_stops) x order by private.as_moment(x->>'arrived_at'), private.as_moment(x->>'left_at') loop
    v_from := greatest(private.as_moment(e->>'arrived_at'), d.check_in_at);
    v_to := least(private.as_moment(e->>'left_at'), p_at);
    continue when v_to < v_from;
    select * into v_place from private.stop_place((e->>'lat')::double precision, (e->>'lng')::double precision, e->>'area');
    insert into public.location_stops (staff_id, day, lat, lng, place_name, place_kind, place_id, lead_id, arrived_at, left_at)
    values (p_staff, private.local_day(v_from), (e->>'lat')::double precision, (e->>'lng')::double precision,
            v_place.place_name, v_place.place_kind, v_place.place_id, v_place.lead_id, v_from, v_to)
    on conflict (staff_id, arrived_at) do nothing;
    get diagnostics v_one = row_count;
    v_n := v_n + v_one;
    if v_last is null or v_to >= v_last then
      v_last := v_to;
      v_lat := (e->>'lat')::double precision;
      v_lng := (e->>'lng')::double precision;
      v_name := v_place.place_name;
    end if;
  end loop;

  -- where the phone is now, when the fix was taken after the check-in (an old fix from before is left out)
  if v_now is not null and least(private.as_moment(v_now->>'at'), p_at) >= d.check_in_at then
    v_lat := (v_now->>'lat')::double precision;
    v_lng := (v_now->>'lng')::double precision;
    v_name := (select x.place_name from private.stop_place(v_lat, v_lng, v_now->>'area') x);
  end if;

  if v_name is not null then
    insert into public.staff_location as x (staff_id, last_at, lat, lng, place_name)
    values (p_staff, p_at, v_lat, v_lng, v_name)
    on conflict (staff_id) do update set last_at = excluded.last_at, lat = excluded.lat, lng = excluded.lng,
                                         place_name = excluded.place_name
     where excluded.last_at >= x.last_at;
  end if;
  return v_n;
end $$;

-- Every active tracked person, for the CEO's "last seen" lines and the silent check: when and where they were
-- last seen (the later of the phone's last position and today's check-in), whether they are checked in now,
-- and whether a checked-in phone is silent: nothing for 20 minutes since the later of the check-in and the
-- phone's last position (heard_at).
create or replace function private.trail_people(p_at timestamptz)
returns table (staff_id uuid, name text, last_at timestamptz, place_name text, checked_in boolean, silent boolean,
               heard_at timestamptz, check_in_at timestamptz)
language sql stable security definer set search_path = public as $$
  select x.id, x.name,
         case when d.check_in_at is not null and (l.last_at is null or l.last_at < d.check_in_at) then d.check_in_at else l.last_at end,
         case when d.check_in_at is not null and (l.last_at is null or l.last_at < d.check_in_at) then d.check_in_place else l.place_name end,
         d.check_in_at is not null and d.check_out_at is null,
         d.check_in_at is not null and d.check_out_at is null
           and greatest(d.check_in_at, coalesce(l.last_at, d.check_in_at)) < p_at - interval '20 minutes',
         case when d.check_in_at is not null and d.check_out_at is null then greatest(d.check_in_at, coalesce(l.last_at, d.check_in_at)) end,
         d.check_in_at
    from public.staff x
    left join public.staff_location l on l.staff_id = x.id
    left join public.attendance_days d on d.staff_id = x.id and d.day = private.local_day(p_at) and d.check_in_at is not null
   where x.active and x.tracked
   order by x.name, x.id
$$;

-- Each night: the stops older than the trail days (7) are deleted, with the old location points and a last
-- seen older than that. The check-in and check-out on the attendance record stay. Returns the stops deleted.
create or replace function private.trail_prune(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_cut  date := private.local_day(p_at) - greatest(1, coalesce((private.att_settings()->>'trail_days')::int, 7));
  v_from timestamptz := private.local_at(v_cut, '00:00');
  n      int;
begin
  delete from public.location_stops where day < v_cut;
  get diagnostics n = row_count;
  delete from public.location_points where at < v_from;
  delete from public.staff_location where last_at < v_from;
  return n;
end $$;

-- Every 10 minutes: each checked-in tracked phone that is silent gives one phone_silent notification an hour
-- to each active holder of attendance.approve (never to the person themselves). Returns how many were sent.
create or replace function private.phone_silent_check(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  s    jsonb := private.att_settings();
  p    record;
  v_to uuid;
  n    int := 0;
begin
  for p in select * from private.trail_people(p_at) t where t.silent loop
    for v_to in select y.id from public.staff y
                 where y.active and y.id <> p.staff_id and private.can(y.id, 'attendance.approve') order by y.name, y.id loop
      continue when exists (select 1 from public.notifications z
                             where z.to_staff = v_to and z.kind = 'phone_silent' and z.ref_id = p.staff_id
                               and z.created_at > p_at - interval '1 hour' and z.created_at <= p_at);
      insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id, created_at)
      values (v_to, 'phone_silent', 'Phone silent: ' || p.name,
              'Nothing from the phone since ' || case when p.heard_at = p.check_in_at then 'the check-in at ' else '' end
              || to_char(p.heard_at at time zone private.att_tz(s), 'FMHH12:MI am') || ' ('
              || private.fmt_minutes(floor(extract(epoch from (p_at - p.heard_at)) / 60)::int) || '), while checked in.',
              'staff', p.staff_id, p_at);
      n := n + 1;
    end loop;
  end loop;
  return n;
end $$;

-- The trail is kept 7 days (Bharat, 13 Nov 2026; the plan said 90), unless Settings already says otherwise.
update public.settings set value = value || '{"trail_days": 7}'::jsonb
 where key = 'attendance' and coalesce((value->>'trail_days')::int, 90) = 90;

-- ============================================================ 7. row security on the new tables
alter table public.places         enable row level security;
alter table public.location_stops enable row level security;
alter table public.staff_location enable row level security;

-- Everyone in the team reads the places; the trail is read by the person, by Everyone's attendance and by
-- View everything. Nobody writes them directly.
create policy places_read on public.places for select to authenticated
  using ((select public.has_right('view.all')) or (public.current_staff_id() is not null));
create policy location_stops_read on public.location_stops for select to authenticated
  using ((select public.has_right('view.all')) or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));
create policy staff_location_read on public.staff_location for select to authenticated
  using ((select public.has_right('view.all')) or (staff_id = public.current_staff_id() or public.has_right('attendance.view_all')));

revoke all on public.places, public.location_stops, public.staff_location from anon, authenticated;
grant select on public.places, public.location_stops, public.staff_location to authenticated;

-- ============================================================ 8. what the app calls
create or replace function public.place_save(p_place uuid, p_kind text, p_name text, p_lat double precision,
  p_lng double precision, p_radius_m int, p_active boolean default true) returns public.places
language sql security definer set search_path = public as $$
  select * from private.place_save(public.current_staff_id(), now(), p_place, p_kind, p_name, p_lat, p_lng, p_radius_m, p_active)
$$;

create or replace function public.location_sync(p_stops jsonb, p_now jsonb default null) returns int
language sql security definer set search_path = public as $$
  select private.location_sync(public.current_staff_id(), now(), p_stops, p_now)
$$;

-- A person's day as stops, in order: your own, or anyone's with Everyone's attendance or View everything.
-- A null person is yourself, a null day today.
create or replace function public.location_day(p_staff uuid, p_day date) returns setof public.location_stops
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if coalesce(p_staff, v_me) <> v_me and not (private.can(v_me, 'attendance.view_all') or private.can(v_me, 'view.all')) then
    raise exception 'not_allowed';
  end if;
  return query select * from public.location_stops
                where staff_id = coalesce(p_staff, v_me) and day = coalesce(p_day, private.local_day(now()))
                order by arrived_at, id;
end $$;

-- One "last seen" line per tracked person, for Everyone's attendance and View everything.
create or replace function public.team_last_seen()
returns table (staff_id uuid, name text, last_at timestamptz, place_name text, checked_in boolean, silent boolean)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if not (private.can(v_me, 'attendance.view_all') or private.can(v_me, 'view.all')) then raise exception 'not_allowed'; end if;
  return query select t.staff_id, t.name, t.last_at, t.place_name, t.checked_in, t.silent from private.trail_people(now()) t;
end $$;

-- ============================================================ 9. the nightly and ten-minute jobs (Supabase pg_cron)
-- The nightly trail job takes the place of the foundation's 90-day one.
do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    if exists (select 1 from cron.job where jobname = 'arka-trail-90-days') then
      perform cron.unschedule('arka-trail-90-days');
    end if;
    perform cron.schedule('arka-trail-nightly', '0 22 * * *', 'select private.trail_prune()');            -- 3:30 am IST
    perform cron.schedule('arka-phone-silent', '*/10 * * * *', 'select private.phone_silent_check()');   -- checked-in phones only
  end if;
end
$do$;

-- ============================================================ 10. the live feed: the new tables
do $do$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['places', 'location_stops', 'staff_location'] loop
      if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end
$do$;

-- ============================================================ 11. grants
-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['place_save', 'location_sync', 'location_day', 'team_last_seen',
              'attendance_month_report', 'attendance_on_time_streak'])
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname <> all (array['att_settings', 'att_tz', 'att_today', 'att_actual_late',
              'att_counted_late', 'att_early', 'is_working_day', 'distance_m'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
