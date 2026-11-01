-- Arka foundation (sprint 3a): people, roles and rights, settings, customers, attendance with its rules,
-- the location trail and notifications. Supabase (Postgres 15+). Times are stored in UTC; office rules use
-- the timezone in settings (Asia/Kolkata).
--
-- Rules carried from the requirements doc (Module 7, Attendance):
--   office 10:00 am to 7:00 pm; on time until 10:10 (10 minutes of grace)
--   after 10:10 a check-in counts 2 hours late, or the real time when someone is more than 2 hours late
--   excused when Shravan accepts a reason, in person or in the app: no late hours that day
--   a check-in away from the office waits for approval; declined, it counts as a late check-in
--   leaving before 7 pm needs approved early leave; otherwise the hours to 7 pm count as unapproved early leave
--   a forgotten check-out closes at 7 pm as auto; Shravan can add or remove hours with a note
--   the owner is not tracked; notice at the 3rd late day in a month, alert to the owner from the 5th
-- Every number lives in settings, so Shravan can change it without a new build.

-- gen_random_uuid() is built into Postgres 13 and later; no extension needed.

create schema if not exists private;  -- internal functions, not exposed through the API

-- ============================================================ people, roles, rights
-- Rights are plain keys; a role holds a list of them. Starting roles are seeded in seed.sql and stay editable.
--   people.manage        add people, give roles, edit roles
--   settings.edit        change Settings
--   attendance.view_all  see everyone's attendance (owner, manager, telecaller)
--   attendance.approve   approve requests, excuse a day, adjust hours (owner)
--   customers.edit       add and edit customers
--   leads.all, leads.assign, team.follow, jobs.cancel, money.refund, discount.unlimited, site_checks.do
create table public.roles (
  id          uuid primary key default gen_random_uuid(),
  key         text not null unique,
  name        text not null,
  rights      text[] not null default '{}',
  is_system   boolean not null default false,
  created_at  timestamptz not null default now()
);

create table public.staff (
  id                 uuid primary key default gen_random_uuid(),
  auth_user_id       uuid unique,                       -- auth.users.id once the login exists
  name               text not null,
  phone              text unique,
  photo_path         text,
  tracked            boolean not null default true,     -- attendance and location; false for the owner
  away_preapproved   boolean not null default false,    -- standing approval, e.g. the installation team on sites
  active             boolean not null default true,
  created_at         timestamptz not null default now()
);

create table public.staff_roles (
  staff_id  uuid not null references public.staff(id) on delete cascade,
  role_id   uuid not null references public.roles(id) on delete restrict,
  primary key (staff_id, role_id)
);

create table public.settings (
  key         text primary key,
  value       jsonb not null,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references public.staff(id)
);

create table public.holidays (
  day   date primary key,
  name  text not null
);

-- Who is calling: the staff row of the signed-in user.
create or replace function public.current_staff_id() returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s where s.auth_user_id = auth.uid() and s.active
$$;

create or replace function public.has_right(p_right text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from public.staff s
    join public.staff_roles sr on sr.staff_id = s.id
    join public.roles r on r.id = sr.role_id
    where s.auth_user_id = auth.uid() and s.active and p_right = any (r.rights)
  )
$$;

-- ============================================================ customers
create table public.customers (
  id               uuid primary key default gen_random_uuid(),
  name             text not null,
  phones           text[] not null default '{}',
  address          text,
  area             text,
  lat              double precision,
  lng              double precision,
  consumer_no      text,
  discom           text check (discom in ('Torrent Power', 'DVVNL')),
  category         text,
  sanctioned_kw    numeric(6, 2),
  phase            text check (phase in ('single', 'three')),
  whatsapp_opt_in  boolean not null default false,
  created_at       timestamptz not null default now(),
  created_by       uuid references public.staff(id)
);
create index customers_phones_idx on public.customers using gin (phones);

-- ============================================================ attendance
create table public.attendance_days (
  id                         uuid primary key default gen_random_uuid(),
  staff_id                   uuid not null references public.staff(id),
  day                        date not null,
  check_in_at                timestamptz,
  check_in_lat               double precision,
  check_in_lng               double precision,
  check_in_place             text,
  check_in_selfie_path       text,
  away                       boolean not null default false,
  away_status                text check (away_status in ('pending', 'approved', 'declined')),
  away_decided_by            uuid references public.staff(id),
  away_decided_at            timestamptz,
  late_actual_minutes        int not null default 0,   -- minutes after office start, for information
  late_counted_minutes       int not null default 0,   -- what salary counts, after grace, rules and decisions
  excused                    boolean not null default false,
  excused_reason             text,
  excused_by                 uuid references public.staff(id),
  check_out_at               timestamptz,
  check_out_lat              double precision,
  check_out_lng              double precision,
  check_out_place            text,
  auto_check_out             boolean not null default false,
  early_minutes_approved     int not null default 0,
  early_minutes_unapproved   int not null default 0,
  unique (staff_id, day)
);

create table public.attendance_requests (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff(id),
  kind        text not null check (kind in ('late', 'early_leave', 'away')),
  day         date not null,
  at_time     time,           -- early leave: leaving from; late: expected arrival
  place       text,           -- away: where they will check in
  reason      text not null check (length(btrim(reason)) > 0),
  status      text not null default 'pending' check (status in ('pending', 'approved', 'declined')),
  decided_by  uuid references public.staff(id),
  decided_at  timestamptz,
  created_at  timestamptz not null default now()
);
create index attendance_requests_open_idx on public.attendance_requests (status, day);

create table public.attendance_adjustments (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff(id),
  day         date not null,
  field       text not null check (field in ('late', 'early_leave')),
  minutes     int not null check (minutes <> 0),   -- plus adds, minus removes
  note        text not null check (length(btrim(note)) > 0),
  by_staff    uuid not null references public.staff(id),
  created_at  timestamptz not null default now()
);

-- Location while checked in: kept 90 days (pruned by the nightly job), then only day summaries remain.
create table public.location_points (
  id        bigint generated always as identity primary key,
  staff_id  uuid not null references public.staff(id),
  at        timestamptz not null,
  lat       double precision not null,
  lng       double precision not null,
  accuracy_m real,
  battery   smallint,
  kind      text not null default 'track' check (kind in ('track', 'check_in', 'check_out', 'visit', 'call_before_visit', 'not_at_home'))
);
create index location_points_staff_at_idx on public.location_points (staff_id, at);

create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  to_staff    uuid not null references public.staff(id),
  kind        text not null,
  title       text not null,
  body        text not null default '',
  ref_table   text,
  ref_id      uuid,
  created_at  timestamptz not null default now(),
  read_at     timestamptz
);
create index notifications_to_idx on public.notifications (to_staff, created_at desc);

create table public.activity_log (
  id          bigint generated always as identity primary key,
  at          timestamptz not null default now(),
  by_staff    uuid references public.staff(id),
  action      text not null,
  ref_table   text,
  ref_id      uuid,
  detail      jsonb not null default '{}'
);

-- ============================================================ rule helpers (pure, testable)
create or replace function private.att_settings() returns jsonb
language sql stable set search_path = public as $$
  select coalesce((select value from public.settings where key = 'attendance'), '{}'::jsonb)
$$;

create or replace function private.att_tz(s jsonb) returns text
language sql immutable as $$ select coalesce(s->>'timezone', 'Asia/Kolkata') $$;

-- Great-circle distance in metres.
create or replace function private.distance_m(lat1 double precision, lng1 double precision, lat2 double precision, lng2 double precision)
returns double precision language sql immutable as $$
  select 2 * 6371000 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2)))
$$;

-- Minutes after office start (never negative).
create or replace function private.att_actual_late(p_at timestamptz, s jsonb) returns int
language sql immutable as $$
  select greatest(0, floor(extract(epoch from (
    (p_at at time zone private.att_tz(s))::time - coalesce((s->>'office_start')::time, '10:00'::time))) / 60)::int)
$$;

-- What salary counts: 0 within grace; otherwise the fixed block, or the real time when it is longer.
create or replace function private.att_counted_late(p_actual int, s jsonb) returns int
language sql immutable as $$
  select case
    when p_actual <= coalesce((s->>'grace_minutes')::int, 10) then 0
    else greatest(coalesce((s->>'late_counts_minutes')::int, 120), p_actual)
  end
$$;

-- Minutes before office end at check-out.
create or replace function private.att_early(p_at timestamptz, s jsonb) returns int
language sql immutable as $$
  select greatest(0, ceil(extract(epoch from (
    coalesce((s->>'office_end')::time, '19:00'::time) - (p_at at time zone private.att_tz(s))::time)) / 60)::int)
$$;

create or replace function private.att_today(s jsonb, p_at timestamptz default now()) returns date
language sql stable as $$ select (p_at at time zone private.att_tz(s))::date $$;

create or replace function private.is_working_day(p_day date, s jsonb) returns boolean
language sql stable set search_path = public as $$
  select not (extract(dow from p_day)::int = any (
           case when s ? 'weekly_off' then array(select jsonb_array_elements_text(s->'weekly_off'))::int[]
                else array[0] end))
     and not exists (select 1 from public.holidays h where h.day = p_day)
$$;

-- ============================================================ attendance actions (time is explicit for tests;
-- the public functions below always pass now())
create or replace function private.check_in(p_staff uuid, p_at timestamptz, p_lat double precision, p_lng double precision,
                                            p_place text, p_selfie_path text)
returns public.attendance_days
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  me      public.staff%rowtype;
  v_day   date := private.att_today(s, p_at);
  v_away  boolean;
  v_status text;
  v_actual int := case when private.is_working_day(v_day, s) then private.att_actual_late(p_at, s) else 0 end;  -- a day off has no office hours
  v_ok    boolean;
  v_row   public.attendance_days%rowtype;
  v_office_lat double precision := (s->'office'->>'lat')::double precision;
  v_office_lng double precision := (s->'office'->>'lng')::double precision;
  v_radius int := coalesce((s->'office'->>'radius_m')::int, 150);
begin
  select * into me from public.staff where id = p_staff and active;
  if not found then raise exception 'not_staff'; end if;
  if not me.tracked then raise exception 'not_tracked'; end if;
  -- The selfie must sit in the person's own folder and have been uploaded in the last 15 minutes.
  if p_selfie_path is null or p_selfie_path not like p_staff::text || '/%' then raise exception 'selfie_required'; end if;
  if to_regclass('storage.objects') is not null then
    execute $q$select exists (select 1 from storage.objects
                               where bucket_id = 'selfies' and name = $1
                                 and coalesce(updated_at, created_at) > $2 - interval '15 minutes')$q$
      into v_ok using p_selfie_path, p_at;
    if not v_ok then raise exception 'selfie_required'; end if;
  end if;
  if p_lat is null or p_lng is null then raise exception 'location_required'; end if;
  if exists (select 1 from public.attendance_days where staff_id = p_staff and day = v_day and check_in_at is not null) then
    raise exception 'already_checked_in';
  end if;

  -- Until the office pin is set in Settings nobody counts as away.
  v_away := v_office_lat is not null
            and private.distance_m(p_lat, p_lng, v_office_lat, v_office_lng) > v_radius;
  -- The place is labelled here, so the phone needs no paid map service.
  p_place := coalesce(nullif(btrim(p_place), ''), case
    when v_office_lat is null then 'Phone location'
    when not v_away then coalesce(s->'office'->>'name', 'Office')
    else 'Away, ' || round((private.distance_m(p_lat, p_lng, v_office_lat, v_office_lng) / 1000)::numeric, 1) || ' km from the office' end);
  v_status := case
    when not v_away then null
    when me.away_preapproved then 'approved'
    when exists (select 1 from public.attendance_requests r
                 where r.staff_id = p_staff and r.day = v_day and r.kind = 'away' and r.status = 'approved') then 'approved'
    else 'pending' end;

  insert into public.attendance_days as d
    (staff_id, day, check_in_at, check_in_lat, check_in_lng, check_in_place, check_in_selfie_path,
     away, away_status, late_actual_minutes, late_counted_minutes)
  values
    (p_staff, v_day, p_at, p_lat, p_lng, p_place, p_selfie_path,
     v_away, v_status, v_actual, private.att_counted_late(v_actual, s))
  on conflict (staff_id, day) do update set
     check_in_at = excluded.check_in_at, check_in_lat = excluded.check_in_lat, check_in_lng = excluded.check_in_lng,
     check_in_place = excluded.check_in_place, check_in_selfie_path = excluded.check_in_selfie_path,
     away = excluded.away, away_status = excluded.away_status, late_actual_minutes = excluded.late_actual_minutes,
     late_counted_minutes = case when d.excused then 0 else excluded.late_counted_minutes end
  returning * into v_row;

  -- A late reason approved in the app before the check-in excuses the day.
  if not v_row.excused and exists (select 1 from public.attendance_requests r
             where r.staff_id = p_staff and r.day = v_day and r.kind = 'late' and r.status = 'approved') then
    update public.attendance_days
       set excused = true, excused_reason = 'Late reason approved in the app', late_counted_minutes = 0
     where id = v_row.id
    returning * into v_row;
  end if;

  -- An away check-in that nobody approved in advance becomes a request, so it reaches the approvers.
  if v_status = 'pending' and not exists (select 1 from public.attendance_requests r
       where r.staff_id = p_staff and r.day = v_day and r.kind = 'away' and r.status = 'pending') then
    insert into public.attendance_requests (staff_id, kind, day, place, reason)
    values (p_staff, 'away', v_day, p_place, 'Checked in away from the office');
  end if;

  insert into public.location_points (staff_id, at, lat, lng, kind) values (p_staff, p_at, p_lat, p_lng, 'check_in');
  perform private.late_day_notices(p_staff, v_day);
  return v_row;
end $$;

create or replace function private.check_out(p_staff uuid, p_at timestamptz, p_lat double precision, p_lng double precision, p_place text)
returns public.attendance_days
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_day   date := private.att_today(s, p_at);
  v_early int := case when private.is_working_day(v_day, s) then private.att_early(p_at, s) else 0 end;
  v_ok    boolean;
  v_row   public.attendance_days%rowtype;
begin
  select * into v_row from public.attendance_days
   where staff_id = p_staff and day = v_day and check_in_at is not null and check_out_at is null
   for update;
  if not found then raise exception 'not_checked_in'; end if;

  -- Approved early leave covers a check-out at or after the time it was approved for.
  v_ok := exists (select 1 from public.attendance_requests r
                  where r.staff_id = p_staff and r.day = v_day and r.kind = 'early_leave' and r.status = 'approved'
                    and (r.at_time is null or r.at_time <= (p_at at time zone private.att_tz(s))::time));

  update public.attendance_days set
    check_out_at = p_at, check_out_lat = p_lat, check_out_lng = p_lng, check_out_place = p_place,
    early_minutes_approved = case when v_ok then v_early else 0 end,
    early_minutes_unapproved = case when v_ok then 0 else v_early end
  where id = v_row.id
  returning * into v_row;

  insert into public.location_points (staff_id, at, lat, lng, kind) values (p_staff, p_at, coalesce(p_lat, 0), coalesce(p_lng, 0), 'check_out');
  return v_row;
end $$;

-- Closes every day still open at office end, from the last place the phone saw. Run by pg_cron hourly
-- from 7 pm; a check-in made after office end is left for the person to close.
create or replace function private.auto_check_out(p_at timestamptz default now())
returns int
language plpgsql security definer set search_path = public as $$
declare
  s      jsonb := private.att_settings();
  v_day  date := private.att_today(s, p_at);
  v_end  timestamptz := (v_day + coalesce((s->>'office_end')::time, '19:00'::time)) at time zone private.att_tz(s);
  n      int;
begin
  if p_at < v_end then return 0; end if;
  update public.attendance_days d set
    check_out_at = v_end,
    auto_check_out = true,
    check_out_lat = lp.lat, check_out_lng = lp.lng,
    check_out_place = 'Last seen ' || to_char(lp.at at time zone private.att_tz(s), 'FMHH12:MI am')
  from (select distinct on (staff_id) staff_id, lat, lng, at
          from public.location_points
         where at <= v_end and at >= v_end - interval '1 day'
         order by staff_id, at desc) lp
  where d.day = v_day and d.check_in_at is not null and d.check_in_at < v_end
    and d.check_out_at is null and lp.staff_id = d.staff_id;
  get diagnostics n = row_count;
  -- Anyone open with no location point at all still closes.
  update public.attendance_days d set check_out_at = v_end, auto_check_out = true
   where d.day = v_day and d.check_in_at is not null and d.check_in_at < v_end and d.check_out_at is null;
  return n;
end $$;

create or replace function private.decide_request(p_by uuid, p_request uuid, p_approve boolean)
returns public.attendance_requests
language plpgsql security definer set search_path = public as $$
declare
  s     jsonb := private.att_settings();
  r     public.attendance_requests%rowtype;
  d     public.attendance_days%rowtype;
begin
  select * into r from public.attendance_requests where id = p_request for update;
  if not found or r.status <> 'pending' then raise exception 'request_not_pending'; end if;
  if r.staff_id = p_by then raise exception 'not_allowed'; end if;   -- nobody decides their own request
  update public.attendance_requests
     set status = case when p_approve then 'approved' else 'declined' end, decided_by = p_by, decided_at = now()
   where staff_id = r.staff_id and day = r.day and kind = r.kind and status = 'pending';
  r.status := case when p_approve then 'approved' else 'declined' end;
  r.decided_by := p_by;
  r.decided_at := now();

  select * into d from public.attendance_days where staff_id = r.staff_id and day = r.day for update;
  if found then
    if r.kind = 'away' and d.away then
      update public.attendance_days set
        away_status = case when p_approve then 'approved' else 'declined' end,
        away_decided_by = p_by, away_decided_at = now(),
        late_counted_minutes = case
          when p_approve or d.excused then d.late_counted_minutes
          else greatest(coalesce((s->>'late_counts_minutes')::int, 120), d.late_actual_minutes) end
      where id = d.id;
    elsif r.kind = 'late' and p_approve then
      update public.attendance_days set excused = true, excused_reason = r.reason, excused_by = p_by, late_counted_minutes = 0
       where id = d.id;
    elsif r.kind = 'early_leave' and p_approve and d.check_out_at is not null
          and (r.at_time is null or r.at_time <= (d.check_out_at at time zone private.att_tz(s))::time) then
      update public.attendance_days set
        early_minutes_approved = d.early_minutes_approved + d.early_minutes_unapproved,
        early_minutes_unapproved = 0
      where id = d.id;
    end if;
  end if;

  insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
  values (r.staff_id, 'attendance_decision',
          case when p_approve then 'Approved' else 'Declined' end || ': ' ||
          case r.kind when 'late' then 'coming late' when 'early_leave' then 'leaving early' else 'checking in away' end,
          to_char(r.day, 'Dy DD Mon'), 'attendance_requests', r.id);
  perform private.late_day_notices(r.staff_id, r.day);
  return r;
end $$;

create or replace function private.excuse_day(p_by uuid, p_staff uuid, p_day date, p_reason text)
returns public.attendance_days
language plpgsql security definer set search_path = public as $$
declare v_row public.attendance_days%rowtype;
begin
  if coalesce(btrim(p_reason), '') = '' then raise exception 'reason_required'; end if;
  if p_staff = p_by then raise exception 'not_allowed'; end if;   -- nobody excuses their own day
  insert into public.attendance_days as d (staff_id, day, excused, excused_reason, excused_by)
  values (p_staff, p_day, true, p_reason, p_by)
  on conflict (staff_id, day) do update set excused = true, excused_reason = excluded.excused_reason,
                                             excused_by = excluded.excused_by, late_counted_minutes = 0
  returning * into v_row;
  return v_row;
end $$;

-- "5, 12 and 30 Oct" from a list of days in one month.
create or replace function private.day_list(p_days date[]) returns text
language sql immutable as $$
  select case
    when coalesce(array_length(p_days, 1), 0) = 0 then ''
    when array_length(p_days, 1) = 1 then to_char(p_days[1], 'FMDD Mon')
    else (select string_agg(to_char(d, 'FMDD'), ', ') from unnest(p_days[1:array_length(p_days, 1) - 1]) d)
         || ' and ' || to_char(p_days[array_length(p_days, 1)], 'FMDD Mon')
  end
$$;

-- "6 hours", "2 h 40 m", "40 minutes".
create or replace function private.fmt_minutes(p int) returns text
language sql immutable as $$
  select case
    when p < 60 then p || ' minutes'
    when p % 60 = 0 then (p / 60) || case when p = 60 then ' hour' else ' hours' end
    else (p / 60) || ' h ' || (p % 60) || ' m'
  end
$$;

-- Notice at the 3rd late day of a month (to the person and the owner); alert to the owner from the 5th.
create or replace function private.late_day_notices(p_staff uuid, p_day date)
returns void
language plpgsql security definer set search_path = public as $$
declare
  s        jsonb := private.att_settings();
  v_notice int := coalesce((s->>'notice_after_late_days')::int, 3);
  v_alert  int := coalesce((s->>'alert_after_late_days')::int, 5);
  v_days   int;
  v_mins   int;
  v_name   text;
  v_list   text;
  v_owner  uuid;
begin
  select count(*), coalesce(sum(late_counted_minutes), 0),
         private.day_list(array_agg(day order by day))
    into v_days, v_mins, v_list
    from public.attendance_days
   where staff_id = p_staff and late_counted_minutes > 0
     and date_trunc('month', day) = date_trunc('month', p_day::timestamp);
  if v_days < v_notice then return; end if;
  -- one notice per count reached, so a re-run does not repeat it
  if exists (select 1 from public.notifications where to_staff = p_staff and kind = 'late_notice'
              and ref_table = 'late_days' and body like v_days || ' late days%'
              and date_trunc('month', created_at) = date_trunc('month', now())) then
    return;
  end if;
  select name into v_name from public.staff where id = p_staff;
  insert into public.notifications (to_staff, kind, title, body, ref_table)
  values (p_staff, 'late_notice', 'A plain word on this month',
          v_days || ' late days this month: ' || v_list || ', ' || private.fmt_minutes(v_mins) || ' in all.', 'late_days');
  for v_owner in
    select distinct s2.id from public.staff s2 join public.staff_roles sr on sr.staff_id = s2.id join public.roles r on r.id = sr.role_id
     where s2.active and 'attendance.approve' = any (r.rights)
  loop
    insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
    values (v_owner, case when v_days >= v_alert then 'late_alert' else 'late_notice' end,
            v_name || ': ' || v_days || ' late days this month',
            v_list || ', ' || private.fmt_minutes(v_mins) || ' in all.', 'staff', p_staff);
  end loop;
end $$;

-- A new request (coming late, leaving early, away) goes to everyone who approves attendance.
create or replace function private.notify_request() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_name  text;
  v_owner uuid;
begin
  select name into v_name from public.staff where id = new.staff_id;
  for v_owner in
    select distinct s2.id from public.staff s2 join public.staff_roles sr on sr.staff_id = s2.id join public.roles r on r.id = sr.role_id
     where s2.active and s2.id <> new.staff_id and 'attendance.approve' = any (r.rights)
  loop
    insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
    values (v_owner, 'attendance_request',
            v_name || ': ' || case new.kind when 'late' then 'coming late' when 'early_leave' then 'leaving early'
                                            else 'away from the office' end,
            to_char(new.day, 'Dy DD Mon') || ', ' || new.reason, 'attendance_requests', new.id);
  end loop;
  return null;
end $$;

create trigger attendance_request_notify after insert on public.attendance_requests
  for each row when (new.status = 'pending') execute function private.notify_request();

-- ============================================================ public API (what the apps call)
create or replace function public.attendance_check_in(p_lat double precision, p_lng double precision, p_place text, p_selfie_path text)
returns public.attendance_days language sql security definer set search_path = public as $$
  select private.check_in(public.current_staff_id(), now(), p_lat, p_lng, p_place, p_selfie_path)
$$;

create or replace function public.attendance_check_out(p_lat double precision, p_lng double precision, p_place text)
returns public.attendance_days language sql security definer set search_path = public as $$
  select private.check_out(public.current_staff_id(), now(), p_lat, p_lng, p_place)
$$;

create or replace function public.attendance_decide(p_request uuid, p_approve boolean)
returns public.attendance_requests language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('attendance.approve') then raise exception 'not_allowed'; end if;
  return private.decide_request(public.current_staff_id(), p_request, p_approve);
end $$;

create or replace function public.attendance_excuse(p_staff uuid, p_day date, p_reason text)
returns public.attendance_days language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('attendance.approve') then raise exception 'not_allowed'; end if;
  return private.excuse_day(public.current_staff_id(), p_staff, p_day, p_reason);
end $$;

create or replace function public.attendance_adjust(p_staff uuid, p_day date, p_field text, p_minutes int, p_note text)
returns public.attendance_adjustments language plpgsql security definer set search_path = public as $$
declare v public.attendance_adjustments%rowtype;
begin
  if not public.has_right('attendance.approve') or p_staff = public.current_staff_id() then raise exception 'not_allowed'; end if;
  insert into public.attendance_adjustments (staff_id, day, field, minutes, note, by_staff)
  values (p_staff, p_day, p_field, p_minutes, p_note, public.current_staff_id())
  returning * into v;
  insert into public.activity_log (by_staff, action, ref_table, ref_id, detail)
  values (public.current_staff_id(), 'attendance.adjust', 'attendance_adjustments', v.id,
          jsonb_build_object('staff', p_staff, 'day', p_day, 'field', p_field, 'minutes', p_minutes));
  return v;
end $$;

-- Effective day values with Shravan's adjustments applied (never below zero).
create or replace view public.attendance_days_effective with (security_invoker = true) as
select d.*,
       greatest(0, d.late_counted_minutes + coalesce(a.late, 0))            as late_minutes_final,
       greatest(0, d.early_minutes_unapproved + coalesce(a.early, 0))       as early_unapproved_final
from public.attendance_days d
left join (select staff_id, day,
                  sum(minutes) filter (where field = 'late')        as late,
                  sum(minutes) filter (where field = 'early_leave') as early
             from public.attendance_adjustments group by staff_id, day) a
       on a.staff_id = d.staff_id and a.day = d.day;

-- Month totals for the salary sheet, one row per tracked person (row security applies: own row, or all for view_all).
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
     and (st.id = public.current_staff_id() or public.has_right('attendance.view_all'))
   group by st.id, st.name
   order by st.name
$$;

-- On-time streak: working days in a row, back from today, with a check-in and no late hours.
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
  if who <> public.current_staff_id() and not public.has_right('attendance.view_all') then raise exception 'not_allowed'; end if;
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

-- ============================================================ row security
alter table public.roles                  enable row level security;
alter table public.staff                  enable row level security;
alter table public.staff_roles            enable row level security;
alter table public.settings               enable row level security;
alter table public.holidays               enable row level security;
alter table public.customers              enable row level security;
alter table public.attendance_days        enable row level security;
alter table public.attendance_requests    enable row level security;
alter table public.attendance_adjustments enable row level security;
alter table public.location_points        enable row level security;
alter table public.notifications          enable row level security;
alter table public.activity_log           enable row level security;

create policy roles_read   on public.roles       for select to authenticated using (public.current_staff_id() is not null);
create policy roles_write  on public.roles       for all    to authenticated using (public.has_right('people.manage')) with check (public.has_right('people.manage'));
create policy staff_read   on public.staff       for select to authenticated using (public.current_staff_id() is not null);
create policy staff_write  on public.staff       for all    to authenticated using (public.has_right('people.manage')) with check (public.has_right('people.manage'));
create policy sr_read      on public.staff_roles for select to authenticated using (public.current_staff_id() is not null);
create policy sr_write     on public.staff_roles for all    to authenticated using (public.has_right('people.manage')) with check (public.has_right('people.manage'));
create policy settings_read  on public.settings  for select to authenticated using (public.current_staff_id() is not null);
create policy settings_write on public.settings  for all    to authenticated using (public.has_right('settings.edit')) with check (public.has_right('settings.edit'));
create policy holidays_read  on public.holidays  for select to authenticated using (public.current_staff_id() is not null);
create policy holidays_write on public.holidays  for all    to authenticated using (public.has_right('settings.edit')) with check (public.has_right('settings.edit'));

create policy customers_read   on public.customers for select to authenticated using (public.current_staff_id() is not null);
create policy customers_insert on public.customers for insert to authenticated with check (public.has_right('customers.edit'));
create policy customers_update on public.customers for update to authenticated using (public.has_right('customers.edit')) with check (public.has_right('customers.edit'));

-- Attendance rows change only through the functions above; people read their own, or everyone's with the right.
create policy att_days_read on public.attendance_days for select to authenticated
  using (staff_id = public.current_staff_id() or public.has_right('attendance.view_all'));
create policy att_req_read on public.attendance_requests for select to authenticated
  using (staff_id = public.current_staff_id() or public.has_right('attendance.view_all'));
create policy att_req_ask on public.attendance_requests for insert to authenticated
  with check (staff_id = public.current_staff_id() and status = 'pending' and decided_by is null);
create policy att_adj_read on public.attendance_adjustments for select to authenticated
  using (staff_id = public.current_staff_id() or public.has_right('attendance.view_all'));

-- Location: only your own points, and only while you are checked in.
create policy loc_read on public.location_points for select to authenticated
  using (staff_id = public.current_staff_id() or public.has_right('attendance.view_all'));
create policy loc_write on public.location_points for insert to authenticated
  with check (staff_id = public.current_staff_id() and exists (
    select 1 from public.attendance_days d
     where d.staff_id = public.current_staff_id() and d.check_in_at is not null and d.check_out_at is null
       and d.day = private.att_today(private.att_settings())));

create policy notif_read   on public.notifications for select to authenticated using (to_staff = public.current_staff_id());
create policy notif_update on public.notifications for update to authenticated using (to_staff = public.current_staff_id()) with check (to_staff = public.current_staff_id());
create policy log_read     on public.activity_log  for select to authenticated using (public.has_right('people.manage'));

-- ============================================================ grants
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;          -- only the pure rule helpers below are executable
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.att_settings(), private.att_tz(jsonb), private.att_today(jsonb, timestamptz),
  private.is_working_day(date, jsonb), private.distance_m(double precision, double precision, double precision, double precision),
  private.att_actual_late(timestamptz, jsonb), private.att_counted_late(int, jsonb), private.att_early(timestamptz, jsonb)
  to authenticated;
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;   -- people mark their own as read, nothing else

-- Tables and functions made by later migrations start closed: no function is open to everyone, and
-- signed-out visitors (anon) get nothing in public. Each migration grants what it needs.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon;
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;

-- ============================================================ the 7 pm auto check-out and the 90-day trail (Supabase pg_cron)
do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    -- hourly from 7 pm to 11 pm IST; each run closes only days whose office end has passed
    perform cron.schedule('arka-auto-check-out', '30 13-17 * * *', 'select private.auto_check_out()');
    perform cron.schedule('arka-trail-90-days', '0 22 * * *',
                          $$delete from public.location_points where at < now() - interval '90 days'$$);      -- 3:30 am IST
  end if;
end
$do$;

-- ============================================================ check-in selfies (Supabase Storage, private)
-- Interim home for the selfie until the Google Drive upload test in this sprint; one small photo a person a day.
-- Path: <staff id>/<yyyy-mm-dd>.jpg. People upload only into their own folder; attendance.view_all can look.
do $do$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('selfies', 'selfies', false, 2097152, array['image/jpeg']) on conflict (id) do nothing;
    -- check-in confirms the selfie exists; this lets the server's own role look, whatever its row-security settings
    create policy selfies_server_check on storage.objects for select to postgres using (bucket_id = 'selfies');
    create policy selfies_upload on storage.objects for insert to authenticated
      with check (bucket_id = 'selfies' and (storage.foldername(name))[1] = public.current_staff_id()::text);
    create policy selfies_replace on storage.objects for update to authenticated
      using (bucket_id = 'selfies' and (storage.foldername(name))[1] = public.current_staff_id()::text);
    create policy selfies_read on storage.objects for select to authenticated
      using (bucket_id = 'selfies' and ((storage.foldername(name))[1] = public.current_staff_id()::text
                                        or public.has_right('attendance.view_all')));
  end if;
end
$do$;
