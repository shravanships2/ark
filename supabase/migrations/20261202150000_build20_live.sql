-- Build 20, piece G (request R90; docs/attendance-leave-and-live.md, sections 2 and 3): live location.
--
-- Step 1, the base. Each tracked office phone keeps a location service of its own that runs at any hour (R89) and
-- survives a swipe. It signs its calls with a device key made on the phone: the phone sends the key once, when the
-- person signs in, and the database keeps only its SHA-256 (the key is never in the code or a doc). The service
-- sends one point every 10 minutes (attendance.trail_minutes) with its accuracy, speed, heading, battery and
-- Android's mocked flag; its stops while checked in; and what the phone says of itself (location on, allowed all
-- the time, the battery setting, notices). A point taken inside the check-in moves Last seen and keeps the phone
-- from Silent; a point taken outside it is read only with location.live.
--
-- Step 2, live, for the CEO only: the right location.live (the owner role; view.all never counts for it), one
-- switch, Live location (attendance.live_on, off; changed only with that right), the map's two-minute request that
-- wakes the phones it covers through the server function push (a data push, nothing to see on the phone), one
-- live position a person (the newest; in the live feed), and a row each time he watches.
--
-- The check every 15 minutes of the design is the server's: a tracked phone quiet for 15 minutes gets a wake push,
-- at any hour, which starts its service again when Android stopped it.

-- ============================================================ 1. the right
insert into public.rights (key, area, position, label, detail)
select 'location.live', 'team', coalesce(max(position), 0) + 1, 'Live location',
       'See the office phones live on the map, also after check-out, and switch Live location on or off'
  from public.rights where area = 'team'
on conflict (key) do nothing;
update public.roles set rights = rights || 'location.live'::text where key = 'owner' and not ('location.live' = any (rights));

-- ============================================================ 2. the settings: the trail's step, the switch
-- trail_minutes is a setting like the others (settings.edit); live_on is not in the spec, so only live_switch
-- (location.live) changes it.
alter function private.setting_spec(text) rename to setting_spec_b20g;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'attendance' then private.setting_spec_b20g(p_key) || '{"trail_minutes": {"t": "int", "min": 5, "max": 60}}'::jsonb
    else private.setting_spec_b20g(p_key) end
$$;
update public.settings set value = value || '{"trail_minutes": 10}'::jsonb where key = 'attendance' and not value ? 'trail_minutes';
update public.settings set value = value || '{"live_on": false}'::jsonb where key = 'attendance' and not value ? 'live_on';

-- ============================================================ 3. the phones' keys
-- One key a phone, made when Arka is first opened on it, moved to whoever signs in there; one key a person (a new
-- phone's key ends the old one's). key_hash is the SHA-256 of the key, never readable from the app. state: what
-- the phone said of itself last (location_on, always, battery_ok, notices: true or false).
create table if not exists public.device_keys (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff (id) on delete cascade,
  key_hash    text not null unique check (key_hash ~ '^[0-9a-f]{64}$'),
  made_at     timestamptz not null default now(),
  used_at     timestamptz,
  revoked_at  timestamptz,
  state       jsonb not null default '{}' check (jsonb_typeof(state) = 'object'),
  state_at    timestamptz
);
create index if not exists device_keys_staff on public.device_keys (staff_id);
alter table public.device_keys enable row level security;
revoke all on public.device_keys from anon, authenticated;
grant select (id, staff_id, made_at, used_at, revoked_at, state, state_at) on public.device_keys to authenticated;
create policy device_keys_read on public.device_keys for select to authenticated
  using ((select public.has_right('view.all')) or staff_id = public.current_staff_id()
         or public.has_right('attendance.view_all') or public.has_right('location.live'));

-- ============================================================ 4. the 10-minute points
-- The trail's points go into location_points as kind track, with what live needs. after_hours: taken outside the
-- person's check-in (before it, after the check-out, or on a day without one): read only with location.live.
alter table public.location_points add column if not exists speed real;
alter table public.location_points add column if not exists heading real;
alter table public.location_points add column if not exists mocked boolean not null default false;
alter table public.location_points add column if not exists after_hours boolean not null default false;
create unique index if not exists location_points_track_once on public.location_points (staff_id, at) where kind = 'track';

alter policy loc_read on public.location_points using (
  (not after_hours and ((select public.has_right('view.all')) or staff_id = public.current_staff_id() or public.has_right('attendance.view_all')))
  or public.has_right('location.live'));

-- ============================================================ 5. live: positions, watches, wakes
-- One row a person: the newest position the phone sent while it was watched.
create table if not exists public.live_positions (
  staff_id    uuid primary key references public.staff (id) on delete cascade,
  at          timestamptz not null,
  lat         double precision not null check (lat between -90 and 90),
  lng         double precision not null check (lng between -180 and 180),
  accuracy_m  real,
  speed       real,
  heading     real,
  battery     smallint,
  mocked      boolean not null default false,
  updated_at  timestamptz not null default now()
);
alter table public.live_positions enable row level security;
revoke all on public.live_positions from anon, authenticated;
grant select on public.live_positions to authenticated;
create policy live_positions_read on public.live_positions for select to authenticated using (public.has_right('location.live'));

-- Each time he watches: who, whom (null: every office phone), from when to when. The map renews it each minute
-- while it is open; a pause of more than two minutes starts a new row. No screen shows it.
create table if not exists public.live_watches (
  id          uuid primary key default gen_random_uuid(),
  watcher     uuid not null references public.staff (id) on delete cascade,
  staff_id    uuid references public.staff (id) on delete cascade,
  started_at  timestamptz not null,
  until       timestamptz not null,
  check (until >= started_at)
);
create index if not exists live_watches_until on public.live_watches (until);
alter table public.live_watches enable row level security;
revoke all on public.live_watches from anon, authenticated;
grant select on public.live_watches to authenticated;
create policy live_watches_read on public.live_watches for select to authenticated using (public.has_right('location.live'));

-- A wake for a phone: the server function push sends it as a data push, which starts the phone's location service
-- when Android stopped it (from his map, or after 15 quiet minutes). Kept a day; nobody reads it from the app.
create table if not exists public.live_wakes (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff (id) on delete cascade,
  made_at     timestamptz not null default now(),
  pushed_at   timestamptz,
  why         text not null default 'live' check (why in ('live', 'quiet'))
);
create index if not exists live_wakes_staff on public.live_wakes (staff_id, made_at);
alter table public.live_wakes enable row level security;
revoke all on public.live_wakes from anon, authenticated;
grant select on public.live_wakes to authenticated;
create policy live_wakes_read on public.live_wakes for select to authenticated using (public.has_right('location.live'));

-- ============================================================ 6. helpers
create or replace function private.key_hash(p_key text) returns text
language sql immutable as $$
  select encode(sha256(convert_to(p_key, 'UTF8')), 'hex')
$$;

-- The person of a device key, or null (a wrong or ended key, or a person no longer active).
create or replace function private.device_staff(p_key text) returns uuid
language sql stable security definer set search_path = public as $$
  select k.staff_id from public.device_keys k join public.staff s on s.id = k.staff_id and s.active
   where k.revoked_at is null and length(coalesce(p_key, '')) between 32 and 200 and k.key_hash = private.key_hash(p_key)
   limit 1
$$;

-- When someone with location.live stops watching this person (Live location on), or null.
create or replace function private.live_until(p_staff uuid, p_at timestamptz) returns timestamptz
language sql stable security definer set search_path = public as $$
  select max(w.until) from public.live_watches w
   where w.until > p_at and (w.staff_id is null or w.staff_id = p_staff)
     and coalesce((private.att_settings()->>'live_on')::boolean, false)
     and private.can(w.watcher, 'location.live')
$$;

-- Whether the person was checked in at that moment (at or after the check-in, not after the check-out).
create or replace function private.checked_in_at(p_staff uuid, p_at timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.attendance_days d
                  where d.staff_id = p_staff and d.day = private.local_day(p_at) and d.check_in_at is not null
                    and d.check_in_at <= p_at and (d.check_out_at is null or d.check_out_at >= p_at))
$$;

-- What the phone said it is not set up for, in the words People and Settings show; empty when it is ready.
create or replace function private.phone_missing(p_state jsonb) returns text[]
language sql immutable as $$
  select array_remove(array[
    case when p_state->>'location_on' = 'false' then 'Location is off' end,
    case when p_state->>'always' = 'false' then 'Location is not allowed all the time' end,
    case when p_state->>'battery_ok' = 'false' then 'Battery setting is restricted' end,
    case when p_state->>'notices' = 'false' then 'Notices are off' end
  ], null)
$$;

-- A position as the phone sends it: {lat, lng, at, acc, speed, heading, battery, mocked}, at within two days
-- back and five minutes ahead of the server's clock; the numbers numbers and mocked true or false when given.
create or replace function private.live_point_ok(e jsonb, p_at timestamptz) returns boolean
language plpgsql stable as $$
declare v_at timestamptz;
begin
  if jsonb_typeof(e) is distinct from 'object' or jsonb_typeof(e->'lat') is distinct from 'number'
     or jsonb_typeof(e->'lng') is distinct from 'number' or jsonb_typeof(e->'at') is distinct from 'string' then
    return false;
  end if;
  if (e->>'lat')::numeric not between -90 and 90 or (e->>'lng')::numeric not between -180 and 180 then return false; end if;
  v_at := private.as_moment(e->>'at');
  if v_at is null or v_at < p_at - interval '2 days' or v_at > p_at + interval '5 minutes' then return false; end if;
  if coalesce(jsonb_typeof(e->'acc'), 'number') not in ('number', 'null') or coalesce(jsonb_typeof(e->'speed'), 'number') not in ('number', 'null')
     or coalesce(jsonb_typeof(e->'heading'), 'number') not in ('number', 'null') or coalesce(jsonb_typeof(e->'battery'), 'number') not in ('number', 'null')
     or coalesce(jsonb_typeof(e->'mocked'), 'boolean') not in ('boolean', 'null') then
    return false;
  end if;
  return true;
end $$;

-- The service's stops, as location_sync takes them, within today's check-in: a stop that began before it starts at
-- it, one that ends after the check-out (the last stop, sent just after it) ends at it, one ahead of the server's
-- clock ends now; the same stop sent again is saved once. No check-in today: nothing is saved. Returns the new ones.
create or replace function private.trail_stops(p_staff uuid, p_at timestamptz, p_stops jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare
  d       public.attendance_days%rowtype;
  v_stops jsonb := case when p_stops is null or jsonb_typeof(p_stops) = 'null' then '[]'::jsonb else p_stops end;
  e       jsonb;
  i       int := 0;
  v_from  timestamptz;
  v_to    timestamptz;
  v_place record;
  v_one   int;
  v_n     int := 0;
begin
  if jsonb_typeof(v_stops) is distinct from 'array' or jsonb_array_length(v_stops) > 200 then
    raise exception 'invalid_value' using detail = 'p_stops';
  end if;
  for e in select x from jsonb_array_elements(v_stops) x loop
    if not private.trail_point_ok(e, array['arrived_at', 'left_at'])
       or private.as_moment(e->>'left_at') < private.as_moment(e->>'arrived_at') then
      raise exception 'invalid_value' using detail = 'p_stops[' || i || ']';
    end if;
    i := i + 1;
  end loop;
  if i = 0 then return 0; end if;
  select * into d from public.attendance_days where staff_id = p_staff and day = private.local_day(p_at) and check_in_at is not null;
  if not found then return 0; end if;
  for e in select x from jsonb_array_elements(v_stops) x order by private.as_moment(x->>'arrived_at'), private.as_moment(x->>'left_at') loop
    v_from := greatest(private.as_moment(e->>'arrived_at'), d.check_in_at);
    v_to := least(private.as_moment(e->>'left_at'), p_at, coalesce(d.check_out_at, p_at));
    continue when v_to < v_from;
    select * into v_place from private.stop_place((e->>'lat')::double precision, (e->>'lng')::double precision, e->>'area');
    insert into public.location_stops (staff_id, day, lat, lng, place_name, place_kind, place_id, lead_id, arrived_at, left_at)
    values (p_staff, private.local_day(v_from), (e->>'lat')::double precision, (e->>'lng')::double precision,
            v_place.place_name, v_place.place_kind, v_place.place_id, v_place.lead_id, v_from, v_to)
    on conflict (staff_id, arrived_at) do nothing;
    get diagnostics v_one = row_count;
    v_n := v_n + v_one;
  end loop;
  return v_n;
end $$;

-- ============================================================ 7. the phone's key
-- At sign-in on Android: the phone's key (made on the phone, at least 32 characters) now signs for you. It ends
-- your key on any other phone. The key itself is not kept, only its hash. Returns the key's row id.
create or replace function public.device_key_register(p_key text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  v_hash text;
  v_id   uuid;
begin
  perform private.need(me is not null, 'not_allowed');
  perform private.need(length(coalesce(p_key, '')) between 32 and 200, 'invalid_value');
  v_hash := private.key_hash(p_key);
  update public.device_keys set revoked_at = now() where staff_id = me and revoked_at is null and key_hash <> v_hash;
  insert into public.device_keys as k (staff_id, key_hash) values (me, v_hash)
  on conflict (key_hash) do update set staff_id = excluded.staff_id, revoked_at = null,
         made_at = case when k.staff_id = excluded.staff_id then k.made_at else now() end,
         state = case when k.staff_id = excluded.staff_id then k.state else '{}'::jsonb end,
         state_at = case when k.staff_id = excluded.staff_id then k.state_at end
  returning id into v_id;
  return v_id;
end $$;

-- Ends your key on this phone (nothing happens for a key that is not yours).
create or replace function public.device_key_drop(p_key text) returns void
language sql security definer set search_path = public as $$
  update public.device_keys set revoked_at = now()
   where key_hash = private.key_hash(coalesce(p_key, '')) and staff_id = public.current_staff_id() and revoked_at is null
$$;

-- ============================================================ 8. what the location service sends
-- The service's call, signed with the phone's key (it may run while nobody is signed in on the screen):
--   p_points  the 10-minute points since its last call (at most 300), kept 7 days as the trail;
--   p_stops   its closed stops while checked in (as location_sync takes them, at most 200);
--   p_live    the position now while it is watched (not kept: only the newest is);
--   p_state   what the phone says of itself, when it changed.
-- Returns what the service needs: whether it is watched now (live, until), the trail's step in minutes, and
-- whether its person is checked in (for the stops). A wrong or ended key: not_allowed (the service stops). A
-- person no longer tracked: not_tracked. A malformed call saves nothing (invalid_value, detail where).
create or replace function private.location_push(p_at timestamptz, p_key text, p_points jsonb, p_stops jsonb, p_live jsonb, p_state jsonb)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me       uuid := private.device_staff(p_key);
  s        public.staff%rowtype;
  v_pts    jsonb := case when p_points is null or jsonb_typeof(p_points) = 'null' then '[]'::jsonb else p_points end;
  v_live   jsonb := case when p_live is null or jsonb_typeof(p_live) = 'null' then null else p_live end;
  v_state  jsonb := case when p_state is null or jsonb_typeof(p_state) = 'null' then null else p_state end;
  e        jsonb;
  i        int := 0;
  v_at     timestamptz;
  v_in     boolean;
  v_last   jsonb;
  v_lastat timestamptz;
  v_seen   jsonb;
  v_seenat timestamptz;
  v_until  timestamptz;
  v_stops  int := 0;
  v_saved  int := 0;
  v_one    int;
  v_miss   text[];
  v_ceo    uuid;
begin
  if me is null then raise exception 'not_allowed'; end if;
  select * into s from public.staff where id = me;
  if not s.tracked then raise exception 'not_tracked'; end if;
  if jsonb_typeof(v_pts) is distinct from 'array' or jsonb_array_length(v_pts) > 300 then
    raise exception 'invalid_value' using detail = 'p_points';
  end if;
  for e in select x from jsonb_array_elements(v_pts) x loop
    if not private.live_point_ok(e, p_at) then raise exception 'invalid_value' using detail = 'p_points[' || i || ']'; end if;
    i := i + 1;
  end loop;
  if v_live is not null and not private.live_point_ok(v_live, p_at) then raise exception 'invalid_value' using detail = 'p_live'; end if;
  if v_state is not null and jsonb_typeof(v_state) is distinct from 'object' then raise exception 'invalid_value' using detail = 'p_state'; end if;

  -- the stops first: they check their own shape
  v_stops := private.trail_stops(me, p_at, p_stops);

  for e in select x from jsonb_array_elements(v_pts) x order by private.as_moment(x->>'at') loop
    v_at := least(private.as_moment(e->>'at'), p_at);
    v_in := private.checked_in_at(me, v_at);
    insert into public.location_points (staff_id, at, lat, lng, accuracy_m, battery, kind, speed, heading, mocked, after_hours)
    values (me, v_at, (e->>'lat')::double precision, (e->>'lng')::double precision, (e->>'acc')::real,
            least(100, greatest(0, round((e->>'battery')::numeric)))::smallint, 'track', (e->>'speed')::real,
            (e->>'heading')::real, coalesce((e->>'mocked')::boolean, false), not v_in)
    on conflict (staff_id, at) where kind = 'track' do nothing;
    get diagnostics v_one = row_count;
    v_saved := v_saved + v_one;
    if v_lastat is null or v_at >= v_lastat then v_lastat := v_at; v_last := e; end if;
    if v_in and (v_seenat is null or v_at >= v_seenat) then v_seenat := v_at; v_seen := e; end if;
  end loop;

  -- Last seen: the newest point inside the check-in, at the time it was taken
  if v_seen is not null then
    insert into public.staff_location as x (staff_id, last_at, lat, lng, place_name)
    values (me, v_seenat, (v_seen->>'lat')::double precision, (v_seen->>'lng')::double precision,
            (select p.place_name from private.stop_place((v_seen->>'lat')::double precision, (v_seen->>'lng')::double precision, null) p))
    on conflict (staff_id) do update set last_at = excluded.last_at, lat = excluded.lat, lng = excluded.lng, place_name = excluded.place_name
     where excluded.last_at >= x.last_at;
  end if;

  -- while he watches, the newest position is the live one
  v_until := private.live_until(me, p_at);
  if v_live is not null and (v_lastat is null or least(private.as_moment(v_live->>'at'), p_at) >= v_lastat) then
    v_lastat := least(private.as_moment(v_live->>'at'), p_at);
    v_last := v_live;
  end if;
  if v_until is not null and v_last is not null then
    insert into public.live_positions as x (staff_id, at, lat, lng, accuracy_m, speed, heading, battery, mocked, updated_at)
    values (me, v_lastat, (v_last->>'lat')::double precision, (v_last->>'lng')::double precision, (v_last->>'acc')::real,
            (v_last->>'speed')::real, (v_last->>'heading')::real, least(100, greatest(0, round((v_last->>'battery')::numeric)))::smallint,
            coalesce((v_last->>'mocked')::boolean, false), p_at)
    on conflict (staff_id) do update set at = excluded.at, lat = excluded.lat, lng = excluded.lng, accuracy_m = excluded.accuracy_m,
           speed = excluded.speed, heading = excluded.heading, battery = excluded.battery, mocked = excluded.mocked,
           updated_at = excluded.updated_at
     where excluded.at >= x.at;
  end if;

  update public.device_keys
     set used_at = case when used_at is null or used_at < p_at - interval '1 minute' then p_at else used_at end,
         state = coalesce(v_state, state),
         state_at = case when v_state is null then state_at else p_at end
   where key_hash = private.key_hash(p_key)
     and (used_at is null or used_at < p_at - interval '1 minute' or v_state is not null);

  -- a phone not ready while its person is checked in: one notice a day to the CEO (check-in still works)
  if v_state is not null then
    v_miss := private.phone_missing(v_state);
    v_ceo := private.ceo();
    if cardinality(v_miss) > 0 and v_ceo is not null and v_ceo <> me and private.checked_in_at(me, p_at)
       and not exists (select 1 from public.notifications z where z.to_staff = v_ceo and z.kind = 'phone_not_ready' and z.ref_id = me
                         and private.local_day(z.created_at) = private.local_day(p_at)) then
      insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id, created_at)
      values (v_ceo, 'phone_not_ready', 'Phone not ready: ' || s.name, array_to_string(v_miss, ', ') || '.', 'staff', me, p_at);
    end if;
  end if;

  return jsonb_build_object('live', v_until is not null, 'until', v_until,
                            'step', coalesce((private.att_settings()->>'trail_minutes')::int, 10),
                            'checked_in', exists (select 1 from public.attendance_days d where d.staff_id = me and d.day = private.local_day(p_at)
                                                    and d.check_in_at is not null and d.check_out_at is null),
                            'saved', v_saved, 'stops', v_stops);
end $$;

create or replace function public.location_push(p_key text, p_points jsonb default '[]', p_stops jsonb default '[]',
                                                p_live jsonb default null, p_state jsonb default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.location_push(now(), p_key, p_points, p_stops, p_live, p_state)
$$;

-- ============================================================ 9. his side: the switch, the map's request
create or replace function private.live_switch(p_by uuid, p_at timestamptz, p_on boolean) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  perform private.need(private.can(p_by, 'location.live'), 'not_allowed');
  perform private.need(p_on is not null, 'invalid_value');
  update public.settings set value = value || jsonb_build_object('live_on', p_on), updated_at = p_at, updated_by = p_by
   where key = 'attendance';
  if not p_on then
    -- off: nothing stays live, and the watches end now
    delete from public.live_positions;
    update public.live_watches set until = greatest(started_at, p_at) where until > p_at;
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'settings.updated', 'settings', jsonb_build_object('key', 'attendance', 'changed', jsonb_build_array('live_on'), 'live_on', p_on));
  return p_on;
end $$;

-- The map's request: the person (null: every office phone) is watched for two more minutes; a phone whose live
-- position is older than a minute gets a wake (at most one a minute), sent at once through the server function.
create or replace function private.live_watch(p_by uuid, p_at timestamptz, p_staff uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  w       public.live_watches%rowtype;
  v_until timestamptz := p_at + interval '2 minutes';
  n       int;
begin
  perform private.need(private.can(p_by, 'location.live'), 'not_allowed');
  if not coalesce((private.att_settings()->>'live_on')::boolean, false) then raise exception 'live_off'; end if;
  perform private.need(p_staff is null or exists (select 1 from public.staff where id = p_staff and active and tracked), 'invalid_value');
  select * into w from public.live_watches
   where watcher = p_by and staff_id is not distinct from p_staff and until >= p_at - interval '2 minutes'
   order by until desc limit 1;
  if found then
    update public.live_watches set until = greatest(until, v_until) where id = w.id;
  else
    insert into public.live_watches (watcher, staff_id, started_at, until) values (p_by, p_staff, p_at, v_until);
  end if;
  insert into public.live_wakes (staff_id, made_at, why)
  select s.id, p_at, 'live' from public.staff s
   where s.active and s.tracked and (p_staff is null or s.id = p_staff)
     and exists (select 1 from public.device_keys k where k.staff_id = s.id and k.revoked_at is null)
     and not exists (select 1 from public.live_positions l where l.staff_id = s.id and l.updated_at > p_at - interval '1 minute')
     and not exists (select 1 from public.live_wakes x where x.staff_id = s.id and x.made_at > p_at - interval '1 minute');
  get diagnostics n = row_count;
  if n > 0 then perform private.push_kick(); end if;
  return jsonb_build_object('until', v_until, 'woken', n);
end $$;

-- The map closed: his watch ends now (the phones fall back to the trail at their next call).
create or replace function private.live_unwatch(p_by uuid, p_at timestamptz, p_staff uuid) returns void
language sql security definer set search_path = public as $$
  update public.live_watches set until = greatest(started_at, p_at)
   where watcher = p_by and staff_id is not distinct from p_staff and until > p_at
$$;

create or replace function public.live_switch(p_on boolean) returns boolean
language sql security definer set search_path = public as $$
  select private.live_switch(public.current_staff_id(), now(), p_on)
$$;

create or replace function public.live_watch(p_staff uuid default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.live_watch(public.current_staff_id(), now(), p_staff)
$$;

create or replace function public.live_unwatch(p_staff uuid default null) returns void
language sql security definer set search_path = public as $$
  select private.live_unwatch(public.current_staff_id(), now(), p_staff)
$$;

-- ============================================================ 10. what the screens read
-- Each office phone's newest position, for the map's pins. Those who see attendance get Last seen, as the list says
-- it: the newest position inside the check-in (or the check-in itself). With location.live: the newest position
-- at any hour, and the live one when it is newer (live: it came in the last two minutes). checked_in, silent and
-- silent_since as the list says them; place_name: the words for where the position is; here_since: since when the
-- phone has been within 150 m of it; missing: what the phone is not set up for; state_at: when it last said.
create or replace function private.location_latest(p_me uuid, p_at timestamptz)
returns table (staff_id uuid, name text, phone text, at timestamptz, lat double precision, lng double precision, accuracy_m real,
               speed real, heading real, battery smallint, mocked boolean, live boolean, after_hours boolean, checked_in boolean,
               checked_out_at timestamptz, silent boolean, silent_since timestamptz, place_name text, here_since timestamptz,
               missing text[], state_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_variable
declare
  v_live boolean := private.can(p_me, 'location.live');
  v_on   boolean := coalesce((private.att_settings()->>'live_on')::boolean, false);
  t      record;
  l      public.staff_location%rowtype;
  d      public.attendance_days%rowtype;
  x      public.location_points%rowtype;
  lp     public.live_positions%rowtype;
  k      public.device_keys%rowtype;
begin
  if p_me is null then raise exception 'not_staff'; end if;
  if not (v_live or private.can(p_me, 'attendance.view_all') or private.can(p_me, 'view.all')) then raise exception 'not_allowed'; end if;
  for t in select * from private.trail_people(p_at) loop
    staff_id := t.staff_id; name := t.name; checked_in := t.checked_in; silent := t.silent;
    silent_since := case when t.silent then t.heard_at end;
    phone := (select y.phone from public.staff y where y.id = t.staff_id);
    select * into d from public.attendance_days a where a.staff_id = t.staff_id and a.day = private.local_day(p_at) and a.check_in_at is not null;
    checked_out_at := case when found then d.check_out_at end;
    at := null; lat := null; lng := null; accuracy_m := null; speed := null; heading := null; battery := null;
    mocked := false; live := false; after_hours := false; place_name := t.place_name; here_since := null;

    -- Last seen: the phone's newest position inside the check-in, else the check-in
    select * into l from public.staff_location s where s.staff_id = t.staff_id;
    if found and (d.check_in_at is null or l.last_at >= d.check_in_at) then
      at := l.last_at; lat := l.lat; lng := l.lng; place_name := l.place_name;
    elsif d.check_in_at is not null and d.check_in_lat is not null and not (d.check_in_lat = 0 and d.check_in_lng = 0) then
      at := d.check_in_at; lat := d.check_in_lat; lng := d.check_in_lng; place_name := coalesce(d.check_in_place, t.place_name);
    end if;
    -- the newest point the caller may read: its accuracy, speed and battery; with location.live it may be newer
    select * into x from public.location_points p
     where p.staff_id = t.staff_id and p.kind = 'track' and p.at > p_at - interval '7 days' and (v_live or not p.after_hours)
     order by p.at desc limit 1;
    if found then
      if v_live and (at is null or x.at > at) then
        at := x.at; lat := x.lat; lng := x.lng; after_hours := x.after_hours;
        place_name := (select q.place_name from private.stop_place(x.lat, x.lng, null) q);
      end if;
      if at is not null and x.at <= at + interval '1 minute' and x.at >= at - interval '15 minutes' then
        accuracy_m := x.accuracy_m; speed := x.speed; heading := x.heading; battery := x.battery; mocked := x.mocked;
      end if;
    end if;
    -- live, when he watches and the phone answered
    if v_live and v_on then
      select * into lp from public.live_positions p where p.staff_id = t.staff_id;
      if found and (at is null or lp.at >= at) then
        at := lp.at; lat := lp.lat; lng := lp.lng; accuracy_m := lp.accuracy_m; speed := lp.speed; heading := lp.heading;
        battery := lp.battery; mocked := lp.mocked; live := lp.updated_at > p_at - interval '2 minutes';
        after_hours := not private.checked_in_at(t.staff_id, lp.at);
        place_name := (select q.place_name from private.stop_place(lp.lat, lp.lng, null) q);
      end if;
    end if;
    if at is not null then
      here_since := (select min(p.at) from public.location_points p
                      where p.staff_id = t.staff_id and p.kind = 'track' and p.at <= at and p.at > at - interval '12 hours'
                        and (v_live or not p.after_hours)
                        and p.at > coalesce((select max(q.at) from public.location_points q
                                              where q.staff_id = t.staff_id and q.kind = 'track' and q.at <= at
                                                and q.at > at - interval '12 hours' and (v_live or not q.after_hours)
                                                and private.distance_m(q.lat, q.lng, lat, lng) > 150), '-infinity'::timestamptz));
    end if;
    select * into k from public.device_keys y where y.staff_id = t.staff_id and y.revoked_at is null order by y.made_at desc limit 1;
    missing := case when found then private.phone_missing(k.state) else '{}'::text[] end;
    state_at := case when found then k.state_at end;
    return next;
  end loop;
end $$;

create or replace function public.location_latest()
returns table (staff_id uuid, name text, phone text, at timestamptz, lat double precision, lng double precision, accuracy_m real,
               speed real, heading real, battery smallint, mocked boolean, live boolean, after_hours boolean, checked_in boolean,
               checked_out_at timestamptz, silent boolean, silent_since timestamptz, place_name text, here_since timestamptz,
               missing text[], state_at timestamptz)
language sql stable security definer set search_path = public as $$
  select * from private.location_latest(public.current_staff_id(), now())
$$;

-- A person's points of a day, in order, for the map's dotted path: your own and, for those who see attendance, the
-- ones taken inside the check-in; with location.live every point.
create or replace function public.location_trail(p_staff uuid, p_day date)
returns table (at timestamptz, lat double precision, lng double precision, accuracy_m real, speed real, battery smallint,
               mocked boolean, after_hours boolean)
language plpgsql stable security definer set search_path = public as $$
declare
  v_me   uuid := public.current_staff_id();
  v_who  uuid := coalesce(p_staff, v_me);
  v_live boolean;
  v_day  date := coalesce(p_day, private.local_day(now()));
begin
  if v_me is null then raise exception 'not_staff'; end if;
  v_live := private.can(v_me, 'location.live');
  if v_who <> v_me and not (v_live or private.can(v_me, 'attendance.view_all') or private.can(v_me, 'view.all')) then
    raise exception 'not_allowed';
  end if;
  return query select x.at, x.lat, x.lng, x.accuracy_m, x.speed, x.battery, x.mocked, x.after_hours
                 from public.location_points x
                where x.staff_id = v_who and x.kind = 'track' and x.at >= private.local_at(v_day, '00:00')
                  and x.at < private.local_at(v_day + 1, '00:00') and (v_live or not x.after_hours)
                order by x.at;
end $$;

-- Each office phone and whether it is set up (Settings, Location; People): ready when it has said so and lacks
-- nothing; missing: what it lacks, in words; state_at: when it last said; has_key: Arka of Build 20 or later was
-- signed in there.
create or replace function public.office_phones()
returns table (staff_id uuid, name text, has_key boolean, ready boolean, missing text[], state_at timestamptz, used_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if not (private.can(v_me, 'location.live') or private.can(v_me, 'attendance.view_all') or private.can(v_me, 'view.all')) then
    raise exception 'not_allowed';
  end if;
  return query
  select s.id, s.name, k.id is not null,
         k.id is not null and k.state_at is not null and cardinality(private.phone_missing(k.state)) = 0,
         coalesce(private.phone_missing(k.state), '{}'::text[]), k.state_at, k.used_at
    from public.staff s
    left join lateral (select y.* from public.device_keys y where y.staff_id = s.id and y.revoked_at is null
                        order by y.made_at desc limit 1) k on true
   where s.active and s.tracked
   order by s.name, s.id;
end $$;

-- ============================================================ 11. the push: wakes go with the notices
create or replace function private.wake_pending(p_at timestamptz, p_limit int default 100)
returns table (id uuid, staff_id uuid, tokens text[])
language sql stable security definer set search_path = public as $$
  select w.id, w.staff_id, array(select d.token from public.push_devices d where d.staff_id = w.staff_id and d.platform = 'android')
    from public.live_wakes w
   where w.pushed_at is null and w.made_at > p_at - interval '5 minutes'
     and exists (select 1 from public.push_devices d where d.staff_id = w.staff_id and d.platform = 'android')
   order by w.made_at
   limit greatest(1, least(coalesce(p_limit, 100), 500))
$$;

-- A tracked phone with a key that has sent nothing for 15 minutes: one wake each 15 minutes, at any hour (the
-- check of the design's layer 2, done from the server). Returns how many.
create or replace function private.wake_quiet(p_at timestamptz) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into public.live_wakes (staff_id, made_at, why)
  select s.id, p_at, 'quiet' from public.staff s
    join lateral (select y.* from public.device_keys y where y.staff_id = s.id and y.revoked_at is null
                   order by y.made_at desc limit 1) k on true
   where s.active and s.tracked and coalesce(k.used_at, k.made_at) < p_at - interval '15 minutes'
     and exists (select 1 from public.push_devices d where d.staff_id = s.id and d.platform = 'android')
     and not exists (select 1 from public.live_wakes x where x.staff_id = s.id and x.made_at > p_at - interval '15 minutes');
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.push_due(p_token text, p_limit int default 100) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform private.hook_check('push', p_token);
  perform private.push_time_to_leave(now());
  return jsonb_build_object('push', coalesce((select jsonb_agg(to_jsonb(p)) from private.push_pending(now(), p_limit) p), '[]'::jsonb),
                            'wake', coalesce((select jsonb_agg(to_jsonb(w)) from private.wake_pending(now(), p_limit) w), '[]'::jsonb));
end $$;

-- push_done takes the wakes sent too (a new last argument with a default: the server function's old call still fits).
drop function if exists public.push_done(text, uuid[], text[]);
create or replace function public.push_done(p_token text, p_ids uuid[], p_gone text[] default '{}', p_wakes uuid[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  perform private.hook_check('push', p_token);
  update public.notifications set pushed_at = now() where id = any (coalesce(p_ids, '{}')) and pushed_at is null;
  get diagnostics n = row_count;
  update public.live_wakes set pushed_at = now() where id = any (coalesce(p_wakes, '{}')) and pushed_at is null;
  delete from public.push_devices where token = any (coalesce(p_gone, '{}'));
  return jsonb_build_object('sent', n);
end $$;

-- Each minute (the job arka-push), and at once after a wake: a call to the function when something waits.
create or replace function private.push_kick() returns bigint
language plpgsql security definer set search_path = public as $$
declare
  h     private.hooks%rowtype;
  v_url text;
  v_id  bigint;
begin
  perform private.push_time_to_leave(now());
  if not exists (select 1 from private.push_pending(now(), 1)) and not exists (select 1 from private.wake_pending(now(), 1)) then
    return null;
  end if;
  select * into h from private.hooks where name = 'push';
  if not found then return null; end if;
  v_url := h.url;
  if v_url is null and to_regclass('vault.decrypted_secrets') is not null then
    execute $q$select rtrim(decrypted_secret, '/') || '/functions/v1/push' from vault.decrypted_secrets
                where name = 'project_url' limit 1$q$ into v_url;
  end if;
  if v_url is null or to_regprocedure('net.http_post(text, jsonb, jsonb, jsonb, integer)') is null then return null; end if;
  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 30000)'
     into v_id using v_url, '{"action": "send"}'::jsonb, jsonb_build_object('Content-Type', 'application/json', 'x-arka-token', h.token);
  return v_id;
end $$;

-- ============================================================ 12. every 10 minutes: quiet phones, silent phones
-- The job arka-phone-silent, as before. At any hour: a wake for each tracked phone quiet for 15 minutes. In office
-- hours: a checked-in tracked phone silent for 20 minutes gives one phone_silent notice a day to each active holder
-- of attendance.approve (never to the person; R89, decision 4). Returns the notices sent.
create or replace function private.phone_silent_check(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  s    jsonb := private.att_settings();
  p    record;
  v_to uuid;
  n    int := 0;
  v_t  time := (p_at at time zone private.att_tz(s))::time;
begin
  if private.wake_quiet(p_at) > 0 then perform private.push_kick(); end if;
  if v_t < coalesce((s->>'office_start')::time, '10:00'::time) or v_t > coalesce((s->>'office_end')::time, '19:00'::time) then
    return 0;
  end if;
  for p in select * from private.trail_people(p_at) t where t.silent loop
    for v_to in select y.id from public.staff y
                 where y.active and y.id <> p.staff_id and private.can(y.id, 'attendance.approve') order by y.name, y.id loop
      continue when exists (select 1 from public.notifications z
                             where z.to_staff = v_to and z.kind = 'phone_silent' and z.ref_id = p.staff_id
                               and private.local_day(z.created_at) = private.local_day(p_at) and z.created_at <= p_at);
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

-- The nightly prune keeps the wakes a day and a live position no longer than the trail; the points go with the
-- trail days, as before.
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
  delete from public.live_positions where at < v_from;
  delete from public.live_wakes where made_at < p_at - interval '1 day';
  delete from public.live_watches where until < v_from;
  return n;
end $$;

-- ============================================================ 13. the live feed: the live positions
do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public'
                       and tablename = 'live_positions') then
    alter publication supabase_realtime add table public.live_positions;
  end if;
end
$do$;

-- ============================================================ 14. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('device_key_register', 'device_key_drop', 'live_switch', 'live_watch',
              'live_unwatch', 'location_latest', 'location_trail', 'office_phones')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  -- the location service has no session: it signs with the phone's key
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'location_push'
  loop
    execute format('revoke execute on function %s from public', f);
    execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('push_due', 'push_done')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('setting_spec', 'setting_spec_b20g', 'key_hash', 'device_staff', 'live_until',
              'checked_in_at', 'phone_missing', 'live_point_ok', 'trail_stops', 'location_push', 'live_switch', 'live_watch',
              'live_unwatch', 'location_latest', 'wake_pending', 'wake_quiet', 'push_kick', 'phone_silent_check', 'trail_prune')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
