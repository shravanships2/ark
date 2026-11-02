-- Arka Build 14 (db-jobs, contract 4.4): archiving and deleting a person, the office pin and the check-in
-- place words, and Settings saved through one checked function.
--
-- The rules in plain words:
--   * Someone who leaves is archived, never lost: their name stays on every line of history, they drop out
--     of every picker, and their open work (leads, tasks and what the tasks act on) goes to the person named
--     to take it over (note 4). Archiving takes the person's name typed to confirm. A person is deleted only
--     when nothing anywhere names them (added by mistake).
--   * The office pin and its radius are set in Settings from where the phone is (note 7). A check-in inside
--     the radius reads the office's name ("Office, Sanjay Place"); away, it reads the area the phone found
--     and the distance ("Away, Sikandra, 2.4 km from the office").
--   * Settings change only through settings_update, which checks every known value and refuses unknown keys.

-- ============================================================ 1. archived people
alter table public.staff
  add column archived_at timestamptz,
  add column archived_by uuid references public.staff(id);

-- What a person still has open: leads they own or call for, open tasks, and the records those tasks act on
-- (steps to do, dues they collect, tickets, visits, technical checks, help asked of them).
create or replace function private.staff_open_work(p_staff uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'leads', (select count(*) from public.leads where (owner_id = p_staff or telecaller_id = p_staff) and status in ('open', 'later')),
    'tasks', (select count(*) from public.tasks where owner_id = p_staff and status = 'open'),
    'steps', (select count(*) from public.job_steps s join public.jobs j on j.id = s.job_id
               where s.owner_id = p_staff and s.status = 'todo' and j.state <> 'cancelled'),
    'dues', (select count(*) from public.payment_steps ps join public.jobs j on j.id = ps.job_id
              where ps.collector_id = p_staff and ps.amount_paid < ps.amount_due and j.state <> 'cancelled'),
    'tickets', (select count(*) from public.service_tickets where owner_id = p_staff and status = 'open'),
    'visits', (select count(*) from public.survey_bookings where executive_id = p_staff and status in ('pencilled', 'confirmed', 'met')),
    'checks', (select count(*) from public.site_checks where installer_id = p_staff and status = 'asked'),
    'help', (select count(*) from public.help_requests where to_staff = p_staff and status = 'open'))
$$;

-- Archive: the person's name typed to confirm; never yourself, never the last owner. Their open work goes
-- to p_to (handover_required when there is any and nobody is named): their open and Nurture leads (as owner
-- or telecaller, with an assigned line on each), their open tasks, the steps they still have to do, the dues
-- they collect, their open tickets, visits and technical checks, and help asked of them. A recipe step that
-- named them goes back to its role. Then they are inactive: no login, out of every picker, name kept.
create or replace function private.staff_archive(p_by uuid, p_at timestamptz, p_staff uuid, p_name_typed text, p_to uuid default null)
returns public.staff
language plpgsql security definer set search_path = public as $$
declare
  s      public.staff%rowtype;
  v_work jsonb;
  v_any  boolean;
  l      record;
  v_from text;
  v_to   text;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  select * into s from public.staff where id = p_staff for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(lower(btrim(coalesce(p_name_typed, ''))) = lower(btrim(s.name)), 'name_mismatch');
  perform private.need(p_staff is distinct from p_by, 'keep_your_own');
  perform private.need(s.active, 'not_staff');
  perform private.need(not private.has_role(p_staff, array['owner'])
                       or exists (select 1 from public.staff o join public.staff_roles sr on sr.staff_id = o.id
                                    join public.roles r on r.id = sr.role_id
                                   where o.active and o.id <> p_staff and r.key = 'owner'), 'owner_needed');
  v_work := private.staff_open_work(p_staff);
  v_any := exists (select 1 from jsonb_each_text(v_work) w where w.value::int > 0);
  perform private.need(not v_any or p_to is not null, 'handover_required');
  if p_to is not null then
    perform private.need(p_to <> p_staff, 'invalid_value');
    perform private.need(exists (select 1 from public.staff where id = p_to and active), 'not_staff');
    v_from := s.name;
    v_to := private.staff_name(p_to);
    for l in select id, owner_id from public.leads
              where (owner_id = p_staff or telecaller_id = p_staff) and status in ('open', 'later') for update loop
      update public.leads set owner_id = case when owner_id = p_staff then p_to else owner_id end,
             telecaller_id = case when telecaller_id = p_staff then p_to else telecaller_id end, updated_at = p_at
       where id = l.id;
      perform private.log_event(p_by, p_at, 'assigned', 'Given to ' || v_to || ' by ' || private.staff_name(p_by) || ': '
                || v_from || ' was archived', p_lead => l.id,
                p_detail => jsonb_build_object('from', p_staff, 'to', p_to, 'archived', true));
    end loop;
    update public.tasks set owner_id = p_to where owner_id = p_staff and status = 'open';
    update public.job_steps s2 set owner_id = p_to from public.jobs j
     where j.id = s2.job_id and s2.owner_id = p_staff and s2.status = 'todo' and j.state <> 'cancelled';
    update public.payment_steps ps set collector_id = p_to from public.jobs j
     where j.id = ps.job_id and ps.collector_id = p_staff and ps.amount_paid < ps.amount_due and j.state <> 'cancelled';
    update public.service_tickets set owner_id = p_to where owner_id = p_staff and status = 'open';
    update public.survey_bookings set executive_id = p_to, updated_at = p_at
     where executive_id = p_staff and status in ('pencilled', 'confirmed', 'met');
    update public.site_checks set installer_id = p_to where installer_id = p_staff and status = 'asked';
    insert into public.lead_helpers (lead_id, staff_id, added_by, added_at)
    select h.lead_id, p_to, p_by, p_at from public.help_requests h where h.to_staff = p_staff and h.status = 'open' and h.lead_id is not null
    on conflict do nothing;
    update public.help_requests set to_staff = p_to where to_staff = p_staff and status = 'open';
    if v_any then
      perform private.notify(p_by, p_to, 'task', 'Work handed over from ' || v_from,
                (v_work->>'leads') || ' leads, ' || (v_work->>'tasks') || ' tasks', 'staff', p_staff);
    end if;
  end if;
  update public.job_step_recipe set staff_id = null where staff_id = p_staff;
  -- leave cover (contract 4.2, once that migration has made the columns): nobody covers for them, they
  -- cover for nobody, and nobody keeps them as a backup
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tasks' and column_name = 'cover_id') then
    execute 'update public.tasks set cover_id = null, cover_until = null where cover_id = $1 and status = ''open''' using p_staff;
  end if;
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'staff' and column_name = 'backup_id') then
    execute 'update public.staff set backup_id = null where backup_id = $1' using p_staff;
  end if;
  update public.staff set active = false, archived_at = p_at, archived_by = p_by where id = p_staff returning * into s;
  perform private.team_guard(p_by);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.archived', 'staff', p_staff, jsonb_build_object('name', s.name, 'to', p_to, 'work', v_work));
  return s;
end $$;

-- Back to active, with their roles; the work handed over stays where it went.
create or replace function private.staff_restore(p_by uuid, p_at timestamptz, p_staff uuid) returns public.staff
language plpgsql security definer set search_path = public as $$
declare s public.staff%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  update public.staff set active = true, archived_at = null, archived_by = null where id = p_staff returning * into s;
  if not found then raise exception 'not_found'; end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.restored', 'staff', p_staff, jsonb_build_object('name', s.name));
  return s;
end $$;

-- Whether any row anywhere names the person (every foreign key to staff), apart from their own roles and
-- person rights, which go with them.
create or replace function private.staff_has_history(p_staff uuid) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare
  r record;
  v boolean;
begin
  for r in select c.conrelid::regclass as tbl, a.attname as col
             from pg_constraint c
             join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any (c.conkey)
            where c.contype = 'f' and c.confrelid = 'public.staff'::regclass
              and c.conrelid <> 'public.staff_roles'::regclass
              and not (c.conrelid::regclass::text in ('staff_rights', 'public.staff_rights') and a.attname = 'staff_id') loop
    execute format('select exists (select 1 from %s where %I = $1)', r.tbl, r.col) into v using p_staff;
    if v then return true; end if;
  end loop;
  return false;
end $$;

-- Delete: only for someone added by mistake, with no work and no history at all (has_history: archive
-- instead). Their name typed to confirm; never yourself. The login, if one was made, stays in Supabase
-- Authentication with nobody to sign in as.
create or replace function private.staff_delete(p_by uuid, p_at timestamptz, p_staff uuid, p_name_typed text) returns void
language plpgsql security definer set search_path = public as $$
declare s public.staff%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  select * into s from public.staff where id = p_staff for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(lower(btrim(coalesce(p_name_typed, ''))) = lower(btrim(s.name)), 'name_mismatch');
  perform private.need(p_staff is distinct from p_by, 'keep_your_own');
  perform private.need(not private.staff_has_history(p_staff), 'has_history');
  if to_regclass('public.staff_rights') is not null then
    execute 'delete from public.staff_rights where staff_id = $1' using p_staff;
  end if;
  delete from public.staff where id = p_staff;
  perform private.team_guard(p_by);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.deleted', 'staff', p_staff, jsonb_build_object('name', s.name, 'phone', s.phone));
end $$;

-- ============================================================ 2. the office pin and the check-in place words
-- Set from where the phone is, with a radius of 50 m to 1 km and a name ("Office, Sanjay Place").
create or replace function private.office_set(p_by uuid, p_at timestamptz, p_lat double precision, p_lng double precision,
  p_radius_m int, p_name text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_office jsonb;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  perform private.need(p_radius_m between 50 and 1000, 'radius_invalid');
  perform private.need(length(btrim(coalesce(p_name, ''))) between 1 and 80, 'name_required');
  perform private.need(p_lat between -90 and 90 and p_lng between -180 and 180, 'invalid_value');
  v_office := jsonb_build_object('lat', p_lat, 'lng', p_lng, 'radius_m', p_radius_m, 'name', btrim(p_name));
  insert into public.settings as x (key, value, updated_at, updated_by) values ('attendance', jsonb_build_object('office', v_office), p_at, p_by)
  on conflict (key) do update set value = x.value || jsonb_build_object('office', v_office), updated_at = p_at, updated_by = p_by;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'settings.office', 'settings', v_office);
  return v_office;
end $$;

-- The words for a check-in or check-out place: inside the office radius, the office's name (with "Office, "
-- in front when the name does not start with it); away, "Away, <area the phone found>, 2.4 km from the
-- office", or without an area "Away, 2.4 km from the office". Until the pin is set: the area, else
-- "Phone location".
create or replace function private.place_words(p_lat double precision, p_lng double precision, p_area text, s jsonb) returns text
language sql stable as $$
  with o as (
    select (s->'office'->>'lat')::double precision as lat, (s->'office'->>'lng')::double precision as lng,
           coalesce((s->'office'->>'radius_m')::int, 150) as radius,
           coalesce(nullif(btrim(s->'office'->>'name'), ''), 'Office') as name,
           nullif(btrim(left(coalesce(p_area, ''), 80)), '') as area)
  select case
    when o.lat is null or o.lng is null or p_lat is null or p_lng is null then coalesce(o.area, 'Phone location')
    when private.distance_m(p_lat, p_lng, o.lat, o.lng) <= o.radius then
      case when o.name ~* '^office\M' then o.name else 'Office, ' || o.name end
    else 'Away, ' || coalesce(o.area || ', ', '') || round((private.distance_m(p_lat, p_lng, o.lat, o.lng) / 1000)::numeric, 1)
         || ' km from the office' end
  from o
$$;

-- Check-in (as before), with the place in words: the phone sends the area it found in p_place. Checking in
-- also ends any leave cover on the person's open tasks (contract 4.2: cover_id and cover_until on tasks,
-- once that migration has made them).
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
  v_area  text := nullif(btrim(p_place), '');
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
  -- The place is labelled here, so the phone needs no paid map service: it sends only the area it found.
  p_place := private.place_words(p_lat, p_lng, v_area, s);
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

  -- An away check-in that nobody approved in advance becomes a request, so it reaches the approvers; it
  -- names the area the phone found.
  if v_status = 'pending' and not exists (select 1 from public.attendance_requests r
       where r.staff_id = p_staff and r.day = v_day and r.kind = 'away' and r.status = 'pending') then
    insert into public.attendance_requests (staff_id, kind, day, place, reason)
    values (p_staff, 'away', v_day, coalesce(v_area, p_place), 'Checked in away from the office');
  end if;

  -- Leave cover ends when the person checks in.
  if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'tasks' and column_name = 'cover_id') then
    execute 'update public.tasks set cover_id = null, cover_until = null where owner_id = $1 and status = ''open'' and cover_id is not null'
      using p_staff;
  end if;

  insert into public.location_points (staff_id, at, lat, lng, kind) values (p_staff, p_at, p_lat, p_lng, 'check_in');
  perform private.late_day_notices(p_staff, v_day);
  return v_row;
end $$;

-- Check-out (as before), with the place in the same words.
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
    check_out_at = p_at, check_out_lat = p_lat, check_out_lng = p_lng,
    check_out_place = private.place_words(p_lat, p_lng, nullif(btrim(p_place), ''), s),
    early_minutes_approved = case when v_ok then v_early else 0 end,
    early_minutes_unapproved = case when v_ok then 0 else v_early end
  where id = v_row.id
  returning * into v_row;

  insert into public.location_points (staff_id, at, lat, lng, kind) values (p_staff, p_at, coalesce(p_lat, 0), coalesce(p_lng, 0), 'check_out');
  return v_row;
end $$;

-- ============================================================ 3. Settings, checked
-- The company's details for receipts: blank until someone types them (never invented).
insert into public.settings (key, value) values
 ('company', '{"name": "ST Green Energy", "address": "", "phone": "", "email": "", "gstin": ""}'::jsonb)
on conflict (key) do nothing;

-- What each setting holds, as a shape the checker walks: int and num with a range, time (HH:MM), text up to
-- a length, days (a rising list of whole numbers), weekdays (days off, 0 is Sunday), slot (a start and an
-- end time), obj (exactly these keys), map (any keys of a pattern, each the same shape), staff_or_null,
-- email, gstin, tz (a time zone), office (the pin). The crm keys of contract 4.2 are here too, so they are
-- checked by key and type whether or not the database holds them yet.
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case p_key
  when 'crm' then $j${
    "first_call_minutes": {"t": "int", "min": 1, "max": 1440},
    "first_task_minutes": {"t": "int", "min": 1, "max": 1440},
    "follow_up_time": {"t": "time"},
    "quote_due_time": {"t": "time"},
    "slots": {"t": "obj", "keys": {"morning": {"t": "slot"}, "afternoon": {"t": "slot"}, "evening": {"t": "slot"}}},
    "visits_per_slot": {"t": "int", "min": 1, "max": 20},
    "assign_morning_by": {"t": "time"},
    "assign_later_by": {"t": "time"},
    "call_before_visit_minutes": {"t": "int", "min": 0, "max": 600},
    "not_reachable_days": {"t": "int", "min": 1, "max": 365},
    "units_per_kw_day": {"t": "num", "min": 1, "max": 10},
    "sqft_per_kw": {"t": "num", "min": 10, "max": 500},
    "dots": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
             "decides_within_days": {"t": "int", "min": 1, "max": 365}, "no_answer_tries": {"t": "int", "min": 1, "max": 20},
             "decides_after_days": {"t": "int", "min": 1, "max": 730}}},
    "discount_limits": {"t": "map", "pattern": "^[a-z][a-z0-9_]{0,39}$", "val": {"t": "num", "min": 0, "max": 1000000}},
    "default_telecaller": {"t": "staff_or_null"},
    "quote_valid_days": {"t": "int", "min": 1, "max": 90},
    "calls": {"t": "obj", "keys": {"min_talk_seconds": {"t": "int", "min": 0, "max": 600},
              "redial_minutes": {"t": "int", "min": 0, "max": 240}, "settle_time": {"t": "time"}}},
    "cadences": {"t": "obj", "keys": {
      "speed_to_lead": {"t": "obj", "keys": {"retry_hours": {"t": "days", "min": 0, "max": 72}, "days": {"t": "days", "min": 1, "max": 90},
                        "nurture_days": {"t": "int", "min": 1, "max": 365}, "rounds": {"t": "int", "min": 1, "max": 10}}},
      "qualification": {"t": "obj", "keys": {"days": {"t": "days", "min": 1, "max": 90}}},
      "visit_confirmation": {"t": "obj", "keys": {"minutes_before": {"t": "int", "min": 0, "max": 600},
                             "retry_minutes": {"t": "int", "min": 1, "max": 240}}},
      "proposal": {"t": "obj", "keys": {"days": {"t": "days", "min": 1, "max": 90}}},
      "nurture": {"t": "obj", "keys": {"whatsapp_days_before": {"t": "int", "min": 0, "max": 30}}}}},
    "limits": {"t": "obj", "keys": {"attempts_per_day": {"t": "int", "min": 1, "max": 20}, "min_gap_minutes": {"t": "int", "min": 0, "max": 600},
               "whatsapp_quiet_from": {"t": "time"}, "whatsapp_quiet_to": {"t": "time"}}},
    "sla": {"t": "obj", "keys": {"first_call_minutes": {"t": "int", "min": 1, "max": 1440},
            "attempt_overdue_minutes": {"t": "int", "min": 1, "max": 1440}, "outcome_missing_minutes": {"t": "int", "min": 1, "max": 1440}}},
    "whatsapp": {"t": "obj", "keys": {"intro": {"t": "text", "max": 1000, "required": true},
                 "bill_ask": {"t": "text", "max": 1000, "required": true}, "documents_list": {"t": "text", "max": 1000, "required": true},
                 "visit_confirm": {"t": "text", "max": 1000, "required": true}, "quote_follow_up": {"t": "text", "max": 1000, "required": true},
                 "nurture": {"t": "text", "max": 1000, "required": true}, "referral_ask": {"t": "text", "max": 1000, "required": true}}}
  }$j$::jsonb
  when 'operations' then $j${
    "cash_plan": {"t": "obj", "sum": 100, "keys": {"booking": {"t": "num", "min": 0, "max": 100},
                  "before_dispatch": {"t": "num", "min": 0, "max": 100}, "after_installation": {"t": "num", "min": 0, "max": 100}}},
    "bank_first_percent": {"t": "num", "min": 1, "max": 100},
    "capacity_tolerance_percent": {"t": "num", "min": 0, "max": 50},
    "portal_age_amber_days": {"t": "int", "min": 1, "max": 365},
    "portal_age_red_days": {"t": "int", "min": 1, "max": 365},
    "ticket_days": {"t": "obj", "keys": {"complaint": {"t": "int", "min": 1, "max": 365}, "portal_complaint": {"t": "int", "min": 1, "max": 365},
                    "inspection_defect": {"t": "int", "min": 1, "max": 365}, "amc_visit": {"t": "int", "min": 1, "max": 365},
                    "first_bill_check": {"t": "int", "min": 1, "max": 365}}}
  }$j$::jsonb
  when 'attendance' then $j${
    "timezone": {"t": "tz"},
    "office_start": {"t": "time"},
    "office_end": {"t": "time"},
    "grace_minutes": {"t": "int", "min": 0, "max": 120},
    "late_counts_minutes": {"t": "int", "min": 0, "max": 600},
    "notice_after_late_days": {"t": "int", "min": 1, "max": 31},
    "alert_after_late_days": {"t": "int", "min": 1, "max": 31},
    "weekly_off": {"t": "weekdays"},
    "office": {"t": "office"},
    "location_every_minutes": {"t": "int", "min": 1, "max": 60},
    "trail_days": {"t": "int", "min": 1, "max": 365}
  }$j$::jsonb
  when 'company' then $j${
    "name": {"t": "text", "max": 200, "required": true},
    "address": {"t": "text", "max": 500},
    "phone": {"t": "text", "max": 40},
    "email": {"t": "email"},
    "gstin": {"t": "gstin"}
  }$j$::jsonb
  end
$$;

-- Checks one value against its shape; the error's detail is the key path (calls.min_talk_seconds).
create or replace function private.setting_check(p_path text, p_spec jsonb, p_v jsonb) returns void
language plpgsql stable security definer set search_path = public as $$
declare
  t    text := p_spec->>'t';
  n    numeric;
  prev numeric;
  e    jsonb;
  k    text;
  v_s  text;
begin
  if t in ('int', 'num') then
    if jsonb_typeof(p_v) is distinct from 'number' then raise exception 'invalid_value' using detail = p_path; end if;
    n := (p_v #>> '{}')::numeric;
    if (t = 'int' and n <> trunc(n)) or n < (p_spec->>'min')::numeric or n > (p_spec->>'max')::numeric then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'time' then
    if jsonb_typeof(p_v) is distinct from 'string' or (p_v #>> '{}') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'text' then
    if jsonb_typeof(p_v) is distinct from 'string' or length(p_v #>> '{}') > coalesce((p_spec->>'max')::int, 1000)
       or (coalesce((p_spec->>'required')::boolean, false) and btrim(p_v #>> '{}') = '') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t in ('days', 'weekdays') then
    if jsonb_typeof(p_v) is distinct from 'array' or (t = 'days' and jsonb_array_length(p_v) = 0) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
    prev := null;
    for e in select x from jsonb_array_elements(p_v) x loop
      if jsonb_typeof(e) <> 'number' then raise exception 'invalid_value' using detail = p_path; end if;
      n := (e #>> '{}')::numeric;
      if n <> trunc(n) or (prev is not null and n <= prev)
         or n < (case when t = 'weekdays' then 0 else (p_spec->>'min')::numeric end)
         or n > (case when t = 'weekdays' then 6 else (p_spec->>'max')::numeric end) then
        raise exception 'invalid_value' using detail = p_path;
      end if;
      prev := n;
    end loop;
    if t = 'weekdays' and jsonb_array_length(p_v) > 6 then raise exception 'invalid_value' using detail = p_path; end if;
  elsif t = 'slot' then
    if jsonb_typeof(p_v) is distinct from 'array' or jsonb_array_length(p_v) <> 2
       or jsonb_typeof(p_v->0) <> 'string' or jsonb_typeof(p_v->1) <> 'string'
       or (p_v->>0) !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or (p_v->>1) !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       or (p_v->>0)::time >= (p_v->>1)::time then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'obj' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if not (p_spec->'keys' ? k) then raise exception 'unknown_setting' using detail = p_path || '.' || k; end if;
    end loop;
    for k in select jsonb_object_keys(p_spec->'keys') loop
      if not (p_v ? k) then raise exception 'invalid_value' using detail = p_path || '.' || k; end if;
      perform private.setting_check(p_path || '.' || k, p_spec->'keys'->k, p_v->k);
    end loop;
    if p_spec ? 'sum' and (select sum((x.value #>> '{}')::numeric) from jsonb_each(p_v) x) <> (p_spec->>'sum')::numeric then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'map' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if k !~ (p_spec->>'pattern') then raise exception 'invalid_value' using detail = p_path || '.' || k; end if;
      perform private.setting_check(p_path || '.' || k, p_spec->'val', p_v->k);
    end loop;
  elsif t = 'staff_or_null' then
    if jsonb_typeof(p_v) = 'null' then return; end if;
    if jsonb_typeof(p_v) is distinct from 'string'
       or (p_v #>> '{}') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or not exists (select 1 from public.staff where id = (p_v #>> '{}')::uuid and active) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'email' then
    if jsonb_typeof(p_v) is distinct from 'string' or length(p_v #>> '{}') > 200
       or ((p_v #>> '{}') <> '' and (p_v #>> '{}') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'gstin' then
    if jsonb_typeof(p_v) is distinct from 'string'
       or ((p_v #>> '{}') <> '' and upper(p_v #>> '{}') !~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][0-9A-Z]Z[0-9A-Z]$') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'tz' then
    if jsonb_typeof(p_v) is distinct from 'string' or not exists (select 1 from pg_timezone_names where name = p_v #>> '{}') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'office' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if k not in ('lat', 'lng', 'radius_m', 'name') then raise exception 'unknown_setting' using detail = p_path || '.' || k; end if;
    end loop;
    if jsonb_typeof(p_v->'lat') not in ('number', 'null') or jsonb_typeof(p_v->'lng') not in ('number', 'null')
       or (jsonb_typeof(p_v->'lat') = 'number') <> (jsonb_typeof(p_v->'lng') = 'number')
       or (p_v->>'lat')::numeric not between -90 and 90 or (p_v->>'lng')::numeric not between -180 and 180 then
      raise exception 'invalid_value' using detail = p_path;
    end if;
    if jsonb_typeof(p_v->'radius_m') is distinct from 'number' or (p_v->>'radius_m')::numeric not between 50 and 1000
       or (p_v->>'radius_m')::numeric <> trunc((p_v->>'radius_m')::numeric) then
      raise exception 'radius_invalid' using detail = p_path || '.radius_m';
    end if;
    if jsonb_typeof(p_v->'name') is distinct from 'string' or length(btrim(p_v->>'name')) not between 1 and 80 then
      raise exception 'name_required' using detail = p_path || '.name';
    end if;
  else
    raise exception 'unknown_setting' using detail = p_path;
  end if;
end $$;

-- Saves part of a setting (crm, operations, attendance, company): the top-level keys of p_patch replace
-- the ones stored (a nested group is sent whole), the others stay. Every key is checked against its shape:
-- unknown_setting for a setting or key Arka does not know, invalid_value (detail: the key path) for a value
-- out of its range or kind; a few values are checked against each other (office end after start, red after
-- amber, the alert after the notice). Returns the whole setting as saved.
create or replace function private.settings_update(p_by uuid, p_at timestamptz, p_key text, p_patch jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_spec jsonb := private.setting_spec(p_key);
  v_old  jsonb;
  v_new  jsonb;
  k      text;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  if v_spec is null then raise exception 'unknown_setting' using detail = coalesce(p_key, ''); end if;
  if jsonb_typeof(p_patch) is distinct from 'object' then raise exception 'invalid_value' using detail = p_key; end if;
  for k in select jsonb_object_keys(p_patch) loop
    if not (v_spec ? k) then raise exception 'unknown_setting' using detail = k; end if;
    perform private.setting_check(k, v_spec->k, p_patch->k);
  end loop;
  select value into v_old from public.settings where key = p_key for update;
  v_new := coalesce(v_old, '{}') || p_patch;
  if p_key = 'attendance' and (p_patch ? 'office_start' or p_patch ? 'office_end')
     and coalesce(v_new->>'office_start', '10:00')::time >= coalesce(v_new->>'office_end', '19:00')::time then
    raise exception 'invalid_value' using detail = case when p_patch ? 'office_end' then 'office_end' else 'office_start' end;
  end if;
  if p_key = 'attendance' and (p_patch ? 'notice_after_late_days' or p_patch ? 'alert_after_late_days')
     and coalesce((v_new->>'alert_after_late_days')::int, 5) < coalesce((v_new->>'notice_after_late_days')::int, 3) then
    raise exception 'invalid_value' using detail = 'alert_after_late_days';
  end if;
  if p_key = 'operations' and (p_patch ? 'portal_age_amber_days' or p_patch ? 'portal_age_red_days')
     and coalesce((v_new->>'portal_age_red_days')::int, 60) < coalesce((v_new->>'portal_age_amber_days')::int, 45) then
    raise exception 'invalid_value' using detail = 'portal_age_red_days';
  end if;
  insert into public.settings as x (key, value, updated_at, updated_by) values (p_key, v_new, p_at, p_by)
  on conflict (key) do update set value = excluded.value, updated_at = p_at, updated_by = p_by;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'settings.updated', 'settings', jsonb_build_object('key', p_key, 'changed', (select jsonb_agg(x) from jsonb_object_keys(p_patch) x)));
  return v_new;
end $$;

-- ============================================================ 4. what the app calls
create or replace function public.staff_archive(p_staff uuid, p_name_typed text, p_to uuid default null) returns public.staff
language sql security definer set search_path = public as $$
  select * from private.staff_archive(public.current_staff_id(), now(), p_staff, p_name_typed, p_to)
$$;

create or replace function public.staff_restore(p_staff uuid) returns public.staff
language sql security definer set search_path = public as $$
  select * from private.staff_restore(public.current_staff_id(), now(), p_staff)
$$;

create or replace function public.staff_delete(p_staff uuid, p_name_typed text) returns void
language sql security definer set search_path = public as $$
  select private.staff_delete(public.current_staff_id(), now(), p_staff, p_name_typed)
$$;

create or replace function public.office_set(p_lat double precision, p_lng double precision, p_radius_m int, p_name text) returns jsonb
language sql security definer set search_path = public as $$
  select private.office_set(public.current_staff_id(), now(), p_lat, p_lng, p_radius_m, p_name)
$$;

create or replace function public.settings_update(p_key text, p_patch jsonb) returns jsonb
language sql security definer set search_path = public as $$
  select private.settings_update(public.current_staff_id(), now(), p_key, p_patch)
$$;

-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['staff_archive', 'staff_restore', 'staff_delete', 'office_set',
              'settings_update'])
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
