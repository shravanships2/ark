-- Build 20 (docs/attendance-leave-and-live.md, section 1; approved 1 Dec 2026, request R89, its five defaults standing):
-- leave. Anyone asks for leave for themselves; those who approve attendance approve or decline it, never their own, and
-- put anyone else on leave at once. From a day to a day (up to attendance.leave_max_days, 15), or a half day (first or
-- second); the reason is a pick (Sick, Personal, Family, Out of town).
--
-- An approved leave: the day counts as Leave, not absent, and nothing counts late or early on it; a half day moves that
-- day's office hours for the person (a first half starts it at the middle of the office day, a second half ends it
-- there). The person's calls due that day go to cover from the start of the day, to their backup in People, else the
-- lead's office caller (Anjali's backup is the CEO, decision 5). A leave asked for a day that has begun is covered at
-- once, before anyone approves it, so no customer waits. The visits of those days are listed at the approval
-- (leave_visits). The pickers read leaves_ahead for their On leave tag. Checking in ends only an absence cover, never a
-- cover call the executive asked for or one made for a follow-up 2 working days late.

-- ============================================================ 1. the table
create table public.leaves (
  id           uuid primary key default gen_random_uuid(),
  staff_id     uuid not null references public.staff (id),
  from_day     date not null,
  to_day       date not null,
  part         text not null default 'full' check (part in ('full', 'first_half', 'second_half')),
  reason       text not null check (reason in ('sick', 'personal', 'family', 'out_of_town')),
  note         text,
  status       text not null default 'pending' check (status in ('pending', 'approved', 'declined', 'cancelled')),
  asked_by     uuid not null references public.staff (id),
  asked_at     timestamptz not null,
  decided_by   uuid references public.staff (id),
  decided_at   timestamptz,
  cancelled_by uuid references public.staff (id),
  cancelled_at timestamptz,
  check (to_day >= from_day),
  check (part = 'full' or from_day = to_day)
);
create index leaves_staff_days_idx on public.leaves (staff_id, from_day, to_day);
create index leaves_status_idx on public.leaves (status, from_day);

alter table public.leaves enable row level security;
revoke all on public.leaves from anon;
revoke insert, update, delete on public.leaves from authenticated;
grant select on public.leaves to authenticated;
-- the person's own, and everyone's for those who approve or see everyone's attendance (and View everything, read only)
create policy leaves_read on public.leaves for select to authenticated using (
  public.has_right('view.all') or staff_id = public.current_staff_id()
  or public.has_right('attendance.approve') or public.has_right('attendance.view_all'));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'leaves') then
    alter publication supabase_realtime add table public.leaves;
  end if;
end
$do$;

-- ============================================================ 2. the setting: the longest leave in one request
alter function private.setting_spec(text) rename to setting_spec_b20;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'attendance' then private.setting_spec_b20(p_key) || '{"leave_max_days": {"t": "int", "min": 1, "max": 31}}'::jsonb
    else private.setting_spec_b20(p_key) end
$$;
update public.settings set value = value || '{"leave_max_days": 15}'::jsonb where key = 'attendance' and not value ? 'leave_max_days';

-- ============================================================ 3. helpers
-- The middle of the office day (10 am to 7 pm: 2:30 pm), where a half day of leave starts or ends.
create or replace function private.leave_midpoint(s jsonb) returns time
language sql immutable as $$
  select (coalesce((s->>'office_start')::time, '10:00'::time)
          + (coalesce((s->>'office_end')::time, '19:00'::time) - coalesce((s->>'office_start')::time, '10:00'::time)) / 2)::time
$$;

-- The office hours of a day with leave in it: a first half starts the day at the middle, a second half ends it there.
create or replace function private.leave_hours(s jsonb, p_part text) returns jsonb
language sql immutable as $$
  select case p_part
    when 'first_half' then s || jsonb_build_object('office_start', to_char(private.leave_midpoint(s), 'HH24:MI'))
    when 'second_half' then s || jsonb_build_object('office_end', to_char(private.leave_midpoint(s), 'HH24:MI'))
    else s end
$$;

-- The part of a day a person is on leave: full, first_half, second_half, or null. Approved leaves only, unless
-- p_pending (the cover counts a leave asked and not decided yet). A full day wins over a half; two halves are a full day.
create or replace function private.leave_part(p_staff uuid, p_day date, p_pending boolean default false) returns text
language sql stable security definer set search_path = public as $$
  select case when bool_or(x.part = 'full') or (bool_or(x.part = 'first_half') and bool_or(x.part = 'second_half')) then 'full'
              when bool_or(x.part = 'first_half') then 'first_half'
              when bool_or(x.part = 'second_half') then 'second_half' end
    from public.leaves x
   where x.staff_id = p_staff and p_day between x.from_day and x.to_day
     and (x.status = 'approved' or (p_pending and x.status = 'pending'))
$$;

-- On leave at a moment: a full day, or the half of the day the moment falls in (a leave asked and not decided yet
-- counts: nobody gives a call to someone who said they are not in).
create or replace function private.on_leave(p_staff uuid, p_at timestamptz default now()) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(case private.leave_part(p_staff, private.local_day(p_at), true)
           when 'full' then true
           when 'first_half' then p_at < private.local_at(private.local_day(p_at), private.leave_midpoint(private.att_settings()))
           when 'second_half' then p_at >= private.local_at(private.local_day(p_at), private.leave_midpoint(private.att_settings()))
         end, false)
$$;

-- "Mon 7 Dec to Wed 9 Dec · Sick", "Mon 7 Dec, first half · Family: the note".
create or replace function private.leave_words(v public.leaves) returns text
language sql stable set search_path = public as $$
  select case when v.from_day = v.to_day then to_char(v.from_day, 'Dy FMDD Mon')
              else to_char(v.from_day, 'Dy FMDD Mon') || ' to ' || to_char(v.to_day, 'Dy FMDD Mon') end
         || case v.part when 'first_half' then ', first half' when 'second_half' then ', second half' else '' end
         || ' · ' || case v.reason when 'sick' then 'Sick' when 'personal' then 'Personal' when 'family' then 'Family'
                                   else 'Out of town' end
         || coalesce(': ' || v.note, '')
$$;

-- The checks of a new leave: from today on, at most leave_max_days days, a half only for one day, a reason from the
-- list, and no other leave (asked or approved) on those days (a first half and a second half of one day may stand).
create or replace function private.leave_check(p_staff uuid, p_from date, p_to date, p_part text, p_reason text, p_at timestamptz)
returns void language plpgsql stable security definer set search_path = public as $$
declare
  s jsonb := private.att_settings();
begin
  perform private.need(p_from is not null and p_to is not null and p_to >= p_from, 'invalid_value');
  perform private.need(p_from >= private.local_day(p_at), 'date_in_past');
  perform private.need(p_to - p_from + 1 <= coalesce((s->>'leave_max_days')::int, 15), 'leave_too_long');
  perform private.need(p_part in ('full', 'first_half', 'second_half'), 'invalid_value');
  perform private.need(p_part = 'full' or p_from = p_to, 'half_one_day');
  perform private.need(p_reason in ('sick', 'personal', 'family', 'out_of_town'), 'invalid_value');
  perform private.need(not exists (
    select 1 from public.leaves x
     where x.staff_id = p_staff and x.status in ('pending', 'approved') and x.from_day <= p_to and x.to_day >= p_from
       and not (x.from_day = x.to_day and p_from = p_to and x.part <> 'full' and p_part <> 'full' and x.part <> p_part)),
    'leave_overlaps');
end $$;

-- ============================================================ 4. the office caller and the new lead's telecaller skip leave
-- As in Build 20's section 25, and nobody on leave: the lead's telecaller, else the one who takes new leads, else the
-- telecaller's backup (Anjali's is the CEO), else whoever watches the sales team, else the CEO; never the executive.
drop function private.office_caller(uuid, uuid);
create function private.office_caller(p_lead uuid, p_exec uuid, p_at timestamptz default now()) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select l.telecaller_id from public.leads l join public.staff s on s.id = l.telecaller_id and s.active
      where l.id = p_lead and l.telecaller_id is distinct from p_exec and not private.on_leave(s.id, p_at)),
    (select s.id from public.staff s where s.active and s.id is distinct from p_exec and not private.on_leave(s.id, p_at)
        and s.id = private.as_uuid(private.crm()->>'default_telecaller')),
    (select b.id from public.leads l join public.staff t on t.id = l.telecaller_id join public.staff b on b.id = t.backup_id and b.active
      where l.id = p_lead and b.id is distinct from p_exec and not private.on_leave(b.id, p_at)),
    (select s.id from public.staff s where s.active and s.id is distinct from p_exec and private.can(s.id, 'leads.watch')
        and not private.on_leave(s.id, p_at)
      order by s.name, s.id limit 1),
    case when private.ceo() is distinct from p_exec then private.ceo() end)
$$;

-- The telecaller of a new lead (as before), never someone on leave: when everyone who takes new leads is on leave, the
-- default telecaller's backup, else the CEO (decision 5). With nobody taking new leads the person adding it keeps it.
create or replace function private.lead_telecaller(p_by uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    case when private.can(p_by, 'leads.new') then p_by end,
    (select s.id from public.staff s
      where s.id = private.as_uuid(private.crm()->>'default_telecaller') and s.active and private.can(s.id, 'leads.new')
        and not private.on_leave(s.id)),
    (select s.id from public.staff s
      where s.active and private.can(s.id, 'leads.new') and not private.on_leave(s.id)
      order by (select count(*) from public.leads l where l.telecaller_id = s.id and l.owner_id is null and l.status = 'open'),
               s.name, s.id
      limit 1),
    case when exists (select 1 from public.staff s where s.active and private.can(s.id, 'leads.new')) then
      coalesce((select b.id from public.staff t join public.staff b on b.id = t.backup_id and b.active
                 where t.id = private.as_uuid(private.crm()->>'default_telecaller') and not private.on_leave(b.id)),
               private.ceo()) end)
$$;

-- Who covers a person on leave on a lead: their backup in People, when active and not on leave; else the lead's office
-- caller (never the person); else the CEO.
create or replace function private.leave_coverer(p_staff uuid, p_lead uuid, p_at timestamptz default now()) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select b.id from public.staff x join public.staff b on b.id = x.backup_id
      where x.id = p_staff and b.active and b.id <> p_staff and not private.on_leave(b.id, p_at)),
    case when p_lead is not null then private.office_caller(p_lead, p_staff, p_at) end,
    case when private.ceo() is distinct from p_staff then private.ceo() end)
$$;

-- ============================================================ 5. the cover from the start of the day
-- Every 15 minutes on working days (as before). First, the people on leave today (approved, or asked and not decided):
-- their calls due by the end of their leave that day go to cover now, each to the person's backup, else the lead's
-- office caller, one notice a day to each who covers. Then, as before, someone tracked with a backup who is not on leave
-- and has not checked in an hour after the office opens. A cover asked for, or made for a late follow-up, is left alone.
create or replace function private.apply_cover(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_today date := private.local_day(p_at);
  v_start time := coalesce((s->>'office_start')::time, '10:00');
  v_mid   timestamptz := private.local_at(private.local_day(p_at), private.leave_midpoint(private.att_settings()));
  v_end   timestamptz := private.local_at(v_today + 1, '00:00');
  p       record;
  t       record;
  v_until timestamptz;
  v_to    uuid;
  v_n     int;
  n       int := 0;
begin
  update public.tasks set cover_id = null, cover_until = null where cover_id is not null and cover_until <= p_at;
  if not private.is_working_day(v_today, s) then return 0; end if;

  for p in select x.id, x.name, private.leave_part(x.id, v_today, true) as part
             from public.staff x where x.active and private.leave_part(x.id, v_today, true) is not null loop
    continue when p.part = 'second_half' and p_at < v_mid;
    v_until := case when p.part = 'first_half' then v_mid else v_end end;
    continue when v_until <= p_at;
    for t in select tk.id, tk.lead_id from public.tasks tk
              where tk.owner_id = p.id and tk.status = 'open'
                and tk.kind = any (private.follow_up_kinds() || array['call_before_visit', 'collect_booking'])
                and tk.due_at < v_until
                and (tk.cover_id is null or tk.cover_until <= p_at or tk.cover_kind = 'leave') loop
      v_to := private.leave_coverer(p.id, t.lead_id, p_at);
      continue when v_to is null;
      update public.tasks set cover_id = v_to, cover_until = v_until, cover_kind = 'leave', cover_at = p_at, cover_by = null,
             cover_reason = null
       where id = t.id and (cover_id is distinct from v_to or cover_until is distinct from v_until);
      continue when not found;
      n := n + 1;
      if not exists (select 1 from public.notifications where to_staff = v_to and kind = 'covering' and ref_id = p.id
                      and private.local_day(created_at) = v_today) then
        insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id, created_at)
        values (v_to, 'covering', 'Cover calls for ' || p.name, p.name || ' is on leave: their calls due today are on your My Day.',
                'staff', p.id, p_at);
      end if;
    end loop;
  end loop;

  if p_at < private.local_at(v_today, v_start) + interval '60 minutes' then return n; end if;
  for p in select x.id, x.name, x.backup_id from public.staff x join public.staff b on b.id = x.backup_id
            where x.active and x.tracked and b.active and private.leave_part(x.id, v_today, true) is null
              and not private.on_leave(b.id, p_at)
              and not exists (select 1 from public.attendance_days d where d.staff_id = x.id and d.day = v_today and d.check_in_at is not null) loop
    update public.tasks set cover_id = p.backup_id, cover_until = v_end, cover_kind = 'leave', cover_at = p_at, cover_by = null,
           cover_reason = null
     where owner_id = p.id and status = 'open'
       and kind in ('first_call', 'follow_up', 'call_back', 'understand_call', 'call_before_visit', 'whatsapp')
       and due_at < v_end and cover_id is distinct from p.backup_id
       and (cover_id is null or cover_until <= p_at or cover_kind = 'leave');
    get diagnostics v_n = row_count;
    if v_n > 0 then
      n := n + v_n;
      if not exists (select 1 from public.notifications where to_staff = p.backup_id and kind = 'covering' and ref_id = p.id
                      and private.local_day(created_at) = v_today) then
        insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
        values (p.backup_id, 'covering', 'Covering for ' || p.name || ' today',
                p.name || ' has not checked in: their calls due today are on your My Day until they do.', 'staff', p.id);
      end if;
    end if;
  end loop;
  return n;
end $$;

-- ============================================================ 6. the day's numbers with leave in it
-- Late and early again for one person's day, by the office hours of that day's leave: nothing on a full day of leave,
-- late from the middle of the day after a first half, early until the middle before a second half. An excused day, a
-- declined away check-in and an approved early leave count as before.
create or replace function private.leave_recount(p_staff uuid, p_day date) returns void
language plpgsql security definer set search_path = public as $$
declare
  s      jsonb := private.att_settings();
  v_part text := private.leave_part(p_staff, p_day);
  sd     jsonb := private.leave_hours(s, v_part);
  v_work boolean := private.is_working_day(p_day, s) and v_part is distinct from 'full';
  d      public.attendance_days%rowtype;
  v_late int;
  v_early int;
  v_ok   boolean;
begin
  select * into d from public.attendance_days where staff_id = p_staff and day = p_day for update;
  if not found then return; end if;
  if d.check_in_at is not null then
    v_late := case when v_work then private.att_actual_late(d.check_in_at, sd) else 0 end;
    update public.attendance_days set late_actual_minutes = v_late,
           late_counted_minutes = case
             when d.excused or not v_work then 0
             when d.away and d.away_status = 'declined' then greatest(coalesce((s->>'late_counts_minutes')::int, 120), v_late)
             else private.att_counted_late(v_late, sd) end
     where id = d.id;
  end if;
  if d.check_out_at is not null then
    v_early := case when v_work then private.att_early(d.check_out_at, sd) else 0 end;
    v_ok := exists (select 1 from public.attendance_requests r
                     where r.staff_id = p_staff and r.day = p_day and r.kind = 'early_leave' and r.status = 'approved'
                       and (r.at_time is null or r.at_time <= (d.check_out_at at time zone private.att_tz(s))::time));
    update public.attendance_days set early_minutes_approved = case when v_ok then v_early else 0 end,
           early_minutes_unapproved = case when v_ok then 0 else v_early end
     where id = d.id;
  end if;
end $$;

-- What an approved (or shortened) leave does at once: the days already kept counted again, and the cover today.
create or replace function private.leave_after(p_at timestamptz, v public.leaves) returns void
language plpgsql security definer set search_path = public as $$
declare
  d date;
begin
  for d in select x.day from public.attendance_days x where x.staff_id = v.staff_id and x.day between v.from_day and v.to_day loop
    perform private.leave_recount(v.staff_id, d);
  end loop;
  if private.local_day(p_at) between v.from_day and v.to_day then perform private.apply_cover(p_at); end if;
end $$;

-- Check-in (as before), by the office hours of a day with leave in it; it ends only an absence cover.
create or replace function private.check_in(p_staff uuid, p_at timestamptz, p_lat double precision, p_lng double precision,
                                            p_place text, p_selfie_path text)
returns public.attendance_days
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  me      public.staff%rowtype;
  v_day   date := private.att_today(s, p_at);
  v_part  text := private.leave_part(p_staff, v_day);
  sd      jsonb := private.leave_hours(s, v_part);
  v_away  boolean;
  v_status text;
  -- a day off has no office hours, nor has a full day of leave
  v_actual int := case when private.is_working_day(v_day, s) and v_part is distinct from 'full' then private.att_actual_late(p_at, sd) else 0 end;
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
     v_away, v_status, v_actual, case when v_part = 'full' then 0 else private.att_counted_late(v_actual, sd) end)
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

  -- An absence cover (leave, or not checked in) ends when the person checks in; a cover call asked for, or made for a
  -- follow-up 2 working days late, stays until its time.
  update public.tasks set cover_id = null, cover_until = null
   where owner_id = p_staff and status = 'open' and cover_id is not null and (cover_kind is null or cover_kind = 'leave');

  insert into public.location_points (staff_id, at, lat, lng, kind) values (p_staff, p_at, p_lat, p_lng, 'check_in');
  perform private.late_day_notices(p_staff, v_day);
  return v_row;
end $$;

-- Check-out (as before), by the office hours of a day with leave in it.
create or replace function private.check_out(p_staff uuid, p_at timestamptz, p_lat double precision, p_lng double precision, p_place text)
returns public.attendance_days
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_day   date := private.att_today(s, p_at);
  v_part  text := private.leave_part(p_staff, v_day);
  sd      jsonb := private.leave_hours(s, v_part);
  v_early int := case when private.is_working_day(v_day, s) and v_part is distinct from 'full' then private.att_early(p_at, sd) else 0 end;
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

-- ============================================================ 7. asking, putting, deciding, calling off
create or replace function private.leave_ask(p_by uuid, p_at timestamptz, p_from date, p_to date, p_reason text,
  p_part text default 'full', p_note text default null) returns public.leaves
language plpgsql security definer set search_path = public as $$
declare
  me public.staff%rowtype;
  v  public.leaves%rowtype;
  o  uuid;
begin
  select * into me from public.staff where id = p_by and active;
  if not found then raise exception 'not_staff'; end if;
  perform private.leave_check(p_by, p_from, p_to, coalesce(p_part, 'full'), p_reason, p_at);
  insert into public.leaves (staff_id, from_day, to_day, part, reason, note, asked_by, asked_at)
  values (p_by, p_from, p_to, coalesce(p_part, 'full'), p_reason, nullif(btrim(left(coalesce(p_note, ''), 300)), ''), p_by, p_at)
  returning * into v;
  for o in select s.id from public.staff s where s.active and s.id <> p_by and private.can(s.id, 'attendance.approve') loop
    perform private.notify(p_by, o, 'attendance_request', 'Leave: ' || me.name, private.leave_words(v), 'leaves', v.id);
  end loop;
  -- asked for a day that has begun: the cover starts now, before anyone approves it
  if v.from_day <= private.local_day(p_at) then perform private.apply_cover(p_at); end if;
  return v;
end $$;

create or replace function private.leave_put(p_by uuid, p_at timestamptz, p_staff uuid, p_from date, p_to date, p_reason text,
  p_part text default 'full', p_note text default null) returns public.leaves
language plpgsql security definer set search_path = public as $$
declare
  v public.leaves%rowtype;
begin
  perform private.need(private.can(p_by, 'attendance.approve'), 'not_allowed');
  perform private.need(p_staff is distinct from p_by, 'not_allowed');   -- nobody approves their own leave
  perform private.need(exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  perform private.leave_check(p_staff, p_from, p_to, coalesce(p_part, 'full'), p_reason, p_at);
  insert into public.leaves (staff_id, from_day, to_day, part, reason, note, status, asked_by, asked_at, decided_by, decided_at)
  values (p_staff, p_from, p_to, coalesce(p_part, 'full'), p_reason, nullif(btrim(left(coalesce(p_note, ''), 300)), ''), 'approved',
          p_by, p_at, p_by, p_at)
  returning * into v;
  perform private.notify(p_by, p_staff, 'attendance_decision', 'On leave: ' || private.leave_words(v), 'By ' || private.staff_name(p_by),
            'leaves', v.id);
  perform private.leave_after(p_at, v);
  return v;
end $$;

create or replace function private.leave_decide(p_by uuid, p_at timestamptz, p_leave uuid, p_approve boolean) returns public.leaves
language plpgsql security definer set search_path = public as $$
declare
  v public.leaves%rowtype;
begin
  perform private.need(private.can(p_by, 'attendance.approve'), 'not_allowed');
  select * into v from public.leaves where id = p_leave for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(v.staff_id is distinct from p_by, 'not_allowed');
  perform private.need(v.status = 'pending', 'leave_not_pending');
  perform private.need(p_approve is not null, 'invalid_value');
  update public.leaves set status = case when p_approve then 'approved' else 'declined' end, decided_by = p_by, decided_at = p_at
   where id = v.id returning * into v;
  perform private.notify(p_by, v.staff_id, 'attendance_decision',
            case when p_approve then 'Leave approved: ' else 'Leave declined: ' end || private.leave_words(v),
            'By ' || private.staff_name(p_by), 'leaves', v.id);
  -- declined: a cover already started today stays for today; the day counts as the rules say
  if p_approve then perform private.leave_after(p_at, v); end if;
  return v;
end $$;

-- Called off by the person, or by someone who approves attendance. A leave that has begun is shortened to yesterday: a
-- day of leave taken stays on the record. Today's leave cover ends with it.
create or replace function private.leave_cancel(p_by uuid, p_at timestamptz, p_leave uuid) returns public.leaves
language plpgsql security definer set search_path = public as $$
declare
  v       public.leaves%rowtype;
  v_today date := private.local_day(p_at);
  d       date;
begin
  select * into v from public.leaves where id = p_leave for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(v.staff_id = p_by or private.can(p_by, 'attendance.approve'), 'not_allowed');
  perform private.need(v.status in ('pending', 'approved'), 'leave_not_pending');
  perform private.need(v.to_day >= v_today, 'date_in_past');
  if v.from_day < v_today then
    update public.leaves set to_day = v_today - 1, part = 'full' where id = v.id returning * into v;
  else
    update public.leaves set status = 'cancelled', cancelled_by = p_by, cancelled_at = p_at where id = v.id returning * into v;
  end if;
  if private.leave_part(v.staff_id, v_today, true) is null then
    update public.tasks set cover_id = null, cover_until = null
     where owner_id = v.staff_id and status = 'open' and cover_kind = 'leave' and cover_until > p_at;
  end if;
  for d in select x.day from public.attendance_days x where x.staff_id = v.staff_id and x.day >= v_today loop
    perform private.leave_recount(v.staff_id, d);
  end loop;
  if v.staff_id <> p_by then
    perform private.notify(p_by, v.staff_id, 'attendance_decision', 'Leave called off: ' || private.leave_words(v),
              'By ' || private.staff_name(p_by), 'leaves', v.id);
  end if;
  return v;
end $$;

create or replace function public.leave_ask(p_from date, p_to date, p_reason text, p_part text default 'full', p_note text default null)
returns public.leaves language sql security definer set search_path = public as $$
  select * from private.leave_ask(public.current_staff_id(), now(), p_from, p_to, p_reason, p_part, p_note)
$$;

create or replace function public.leave_put(p_staff uuid, p_from date, p_to date, p_reason text, p_part text default 'full',
  p_note text default null) returns public.leaves language sql security definer set search_path = public as $$
  select * from private.leave_put(public.current_staff_id(), now(), p_staff, p_from, p_to, p_reason, p_part, p_note)
$$;

create or replace function public.leave_decide(p_leave uuid, p_approve boolean) returns public.leaves
language sql security definer set search_path = public as $$
  select * from private.leave_decide(public.current_staff_id(), now(), p_leave, p_approve)
$$;

create or replace function public.leave_cancel(p_leave uuid) returns public.leaves
language sql security definer set search_path = public as $$
  select * from private.leave_cancel(public.current_staff_id(), now(), p_leave)
$$;

-- The visits booked on the days of a leave, for the approver to move or give to someone else (the person, those who
-- approve attendance, and View everything).
create or replace function public.leave_visits(p_leave uuid)
returns table (booking_id uuid, lead_id uuid, lead_name text, visit_at timestamptz, status text)
language sql stable security definer set search_path = public as $$
  select b.id, b.lead_id, l.name, b.visit_at, b.status
    from public.leaves v
    join public.survey_bookings b on b.executive_id = v.staff_id
    join public.leads l on l.id = b.lead_id
   where v.id = p_leave and b.status in ('pencilled', 'confirmed')
     and private.local_day(b.visit_at) between v.from_day and v.to_day
     and (v.staff_id = public.current_staff_id() or private.can(public.current_staff_id(), 'attendance.approve')
          or private.can(public.current_staff_id(), 'view.all'))
   order by b.visit_at
$$;

-- Who is on leave from today on (approved, up to 30 days ahead), for the On leave tag wherever a person is picked: the
-- days and the half, never the reason.
create or replace function public.leaves_ahead() returns table (staff_id uuid, from_day date, to_day date, part text)
language sql stable security definer set search_path = public as $$
  select x.staff_id, x.from_day, x.to_day, x.part from public.leaves x
   where public.current_staff_id() is not null and x.status = 'approved'
     and x.to_day >= private.local_day(now()) and x.from_day <= private.local_day(now()) + 30
   order by x.from_day, x.staff_id
$$;

-- ============================================================ 8. the month: leave days, never absent
-- As before, with the full days and the half days of approved leave at the end; a full day of leave is never absent.
-- It runs as the database (the leave rules are private) and keeps its own rows rule: the person's own row, or everyone's
-- for those who see everyone's attendance and View everything.
drop function public.attendance_month_report(date, date);
create function public.attendance_month_report(p_month date, p_until date default null)
returns table (staff_id uuid, name text, present_days int, late_days int, late_minutes int, excused_days int,
               early_approved_minutes int, early_unapproved_minutes int, absent_days int, auto_check_outs int,
               leave_days int, half_leave_days int)
language sql stable security definer set search_path = public as $$
  with s as (select private.att_settings() as v),
  bounds as (
    select date_trunc('month', p_month)::date as m0,
           least((date_trunc('month', p_month) + interval '1 month - 1 day')::date,
                 coalesce(p_until, private.att_today((select v from s)))) as m1),
  working as (
    select g::date as day from bounds, generate_series(bounds.m0, bounds.m1, interval '1 day') g
     where private.is_working_day(g::date, (select v from s))),
  days as (select * from public.attendance_days_effective e, bounds
            where e.day between bounds.m0 and bounds.m1),
  leave as (select st.id as staff_id, w.day, private.leave_part(st.id, w.day) as part
              from public.staff st cross join working w
             where st.tracked and st.active and private.leave_part(st.id, w.day) is not null)
  select st.id, st.name,
         count(d.*) filter (where d.check_in_at is not null)::int,
         count(d.*) filter (where d.late_minutes_final > 0)::int,
         coalesce(sum(d.late_minutes_final), 0)::int,
         count(d.*) filter (where d.excused)::int,
         coalesce(sum(d.early_minutes_approved), 0)::int,
         coalesce(sum(d.early_unapproved_final), 0)::int,
         ((select count(*) from working w)
           - count(d.*) filter (where d.check_in_at is not null and d.day in (select day from working))
           - (select count(*) from leave x where x.staff_id = st.id and x.part = 'full'
                and not exists (select 1 from days y where y.staff_id = st.id and y.day = x.day and y.check_in_at is not null)))::int,
         count(d.*) filter (where d.auto_check_out)::int,
         (select count(*) from leave x where x.staff_id = st.id and x.part = 'full')::int,
         (select count(*) from leave x where x.staff_id = st.id and x.part <> 'full')::int
    from public.staff st
    left join days d on d.staff_id = st.id
   where st.tracked and st.active
     and (st.id = public.current_staff_id() or public.has_right('attendance.view_all') or public.has_right('view.all'))
   group by st.id, st.name
   order by st.name
$$;

-- ============================================================ 9. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('leave_ask', 'leave_put', 'leave_decide', 'leave_cancel', 'leave_visits',
              'leaves_ahead', 'attendance_month_report')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('setting_spec', 'setting_spec_b20', 'leave_midpoint', 'leave_hours',
              'leave_part', 'on_leave', 'leave_words', 'leave_check', 'office_caller', 'lead_telecaller', 'leave_coverer',
              'apply_cover', 'leave_recount', 'leave_after', 'check_in', 'check_out', 'leave_ask', 'leave_put', 'leave_decide',
              'leave_cancel')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
