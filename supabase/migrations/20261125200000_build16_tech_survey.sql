-- Build 16, Step 2 D (request R39): the technical survey (docs/leads-visits-quotes.md, section 8). It grows out
-- of the technical check: asked from the lead page or the end of a meeting, done by whoever holds
-- site_checks.do (Saurav), who gets it with a push. The visit takes the same steps as the site visit (on the
-- way, reached, checked against the site's pin), and a guided form keeps what he found on the roof, the
-- structure, the places, the cable, earthing, the meter and the access, with photos by group. The result
-- stays as it is: feasible, feasible with changes, not feasible, could not survey.

-- ============================================================ 1. the survey's steps and form
alter table public.site_checks
  add column if not exists left_at timestamptz,
  add column if not exists left_lat double precision,
  add column if not exists left_lng double precision,
  add column if not exists reached_distance_m int,
  add column if not exists form jsonb not null default '{}';

-- Whoever does the survey moves it on: its installer, or Every lead; open only.
create or replace function private.site_check_for(p_by uuid, p_check uuid) returns public.site_checks
language plpgsql stable security definer set search_path = public as $$
declare c public.site_checks%rowtype;
begin
  select * into c from public.site_checks where id = p_check;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.installer_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(c.status = 'asked', 'invalid_value');
  return c;
end $$;

-- On the way: the time and the place.
create or replace function public.site_check_leave(p_check uuid, p_lat double precision default null, p_lng double precision default null)
returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  c  public.site_checks%rowtype := private.site_check_for(me, p_check);
begin
  update public.site_checks set left_at = coalesce(left_at, now()), left_lat = coalesce(p_lat, left_lat), left_lng = coalesce(p_lng, left_lng)
   where id = p_check returning * into c;
  perform private.log_event(me, now(), 'site_check', 'On the way for the technical survey', p_lead => c.lead_id,
            p_ref_table => 'site_checks', p_ref_id => c.id);
  return c;
end $$;

-- Reached: checked against the site's pin; with no pin, this place becomes it.
create or replace function public.site_check_reach(p_check uuid, p_lat double precision default null, p_lng double precision default null)
returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  c      public.site_checks%rowtype := private.site_check_for(me, p_check);
  l      public.leads%rowtype;
  v_dist int;
begin
  select * into l from public.leads where id = c.lead_id;
  if p_lat is not null and p_lng is not null then
    if l.lat is not null and l.lng is not null then
      v_dist := round(private.distance_m(l.lat, l.lng, p_lat, p_lng));
    else
      update public.leads set lat = p_lat, lng = p_lng, pin_source = 'site', pin_set_by = me, pin_set_at = now(),
             pin_confirmed_at = now(), updated_at = now() where id = l.id;
    end if;
  end if;
  update public.site_checks set reached_at = coalesce(reached_at, now()), reached_lat = coalesce(p_lat, reached_lat),
         reached_lng = coalesce(p_lng, reached_lng), reached_distance_m = coalesce(v_dist, reached_distance_m),
         left_at = coalesce(left_at, now())
   where id = p_check returning * into c;
  perform private.log_event(me, now(), 'site_check', 'Reached the site for the technical survey' || coalesce(', ' || v_dist || ' m from the pin', ''),
            p_lead => c.lead_id, p_ref_table => 'site_checks', p_ref_id => c.id);
  return c;
end $$;

-- The guided form: the keys it knows, merged into what is saved (unknown_answer otherwise). Photos by
-- group in form.photos.
create or replace function public.site_check_survey(p_check uuid, p_form jsonb) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  me        uuid := public.current_staff_id();
  c         public.site_checks%rowtype := private.site_check_for(me, p_check);
  v_keys    text[] := array['roof_type', 'roof_length_ft', 'roof_width_ft', 'direction', 'building_height_ft', 'parapet_height_ft',
                            'shade', 'roof_objects', 'structure_needed', 'inverter_spot', 'board_spot', 'cable_route', 'cable_length_m',
                            'earthing', 'phase', 'sanctioned_kw', 'meter_distance_m', 'stairs', 'lifting_path', 'fits_kw', 'notes', 'photos'];
  v_unknown text;
begin
  perform private.need(jsonb_typeof(coalesce(p_form, '{}')) = 'object', 'invalid_value');
  select string_agg(k, ', ') into v_unknown from jsonb_object_keys(coalesce(p_form, '{}')) k where k <> all (v_keys);
  if v_unknown is not null then raise exception 'unknown_answer' using detail = v_unknown; end if;
  perform private.need((p_form->'photos') is null or private.survey_photos_ok(c.lead_id, p_form->'photos'), 'invalid_value');
  update public.site_checks set form = form || jsonb_strip_nulls(p_form) where id = p_check returning * into c;
  return c;
end $$;

-- ============================================================ 2. a new survey reaches its technician with a push
create or replace function private.site_check_ring() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform private.notify(new.asked_by, new.installer_id, 'site_check',
            'Technical survey: ' || (select name from public.leads where id = new.lead_id),
            'Asked by ' || coalesce(private.staff_name(new.asked_by), 'the office') || ' for ' || private.day_words(private.local_day(new.check_at))
            || ' at ' || private.clock(new.check_at), 'site_checks', new.id);
  return new;
end $$;

drop trigger if exists site_checks_ring on public.site_checks;
create trigger site_checks_ring after insert on public.site_checks for each row execute function private.site_check_ring();

create or replace function private.push_kinds() returns text[]
language sql immutable as $$
  select array['new_lead', 'missed_call', 'time_to_leave', 'quote_request', 'dial', 'site_check']
$$;

-- ============================================================ 3. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('site_check_leave', 'site_check_reach', 'site_check_survey')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.site_check_for(uuid, uuid) from public, anon, authenticated;
revoke execute on function private.site_check_ring() from public, anon, authenticated;
revoke execute on function private.push_kinds() from public, anon, authenticated;
