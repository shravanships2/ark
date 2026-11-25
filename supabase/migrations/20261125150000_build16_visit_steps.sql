-- Build 16, part F1 (request R38): the site visit step by step (docs/leads-visits-quotes.md, sections 4
-- and 5): confirm before leaving, on the way, reached (checked against the site's pin), the meeting with
-- the customer's code or without it (a reason and a photo), the wait when nobody is home, running late,
-- handing a visit to someone else, and the end. The code itself waits for the WhatsApp updates number: its
-- switch, crm.visit_code.on, is off, and visit_code_check answers code_off until then.

-- ============================================================ 1. the visit's steps on the booking
-- confirm_result: the call before leaving (confirmed, other_time, no_answer, go_anyway, not_reachable),
-- confirm_tries its unanswered tries. left_*: Start the trip, with the place. reached_distance_m: how far
-- from the site's pin at I have reached. code_state: off (the switch is off), sent, ok, skipped;
-- code_skip_reason: why there was no code (no_whatsapp, phone_away, not_arrived, refused, no_network,
-- code_off). proof_path: the photo at the site when there was no code. meeting_started_at, meeting_ended_at:
-- the meeting clock. verified: the code and the place. wait_started_at: Customer not here. moves_by_customer
-- and moves_by_us: counted apart. missed_reason: not_reachable or not_there. late_minutes: the last Running
-- late. handed_from: the executive before a hand-over.
alter table public.survey_bookings
  add column if not exists confirm_result text check (confirm_result in ('confirmed', 'other_time', 'no_answer', 'go_anyway', 'not_reachable')),
  add column if not exists confirm_tries int not null default 0,
  add column if not exists left_at timestamptz,
  add column if not exists left_lat double precision,
  add column if not exists left_lng double precision,
  add column if not exists reached_distance_m int,
  add column if not exists code_state text check (code_state in ('off', 'sent', 'ok', 'skipped')),
  add column if not exists code_skip_reason text check (code_skip_reason in ('no_whatsapp', 'phone_away', 'not_arrived', 'refused', 'no_network', 'code_off')),
  add column if not exists proof_path text,
  add column if not exists meeting_started_at timestamptz,
  add column if not exists meeting_ended_at timestamptz,
  add column if not exists verified boolean,
  add column if not exists wait_started_at timestamptz,
  add column if not exists moves_by_customer int not null default 0,
  add column if not exists moves_by_us int not null default 0,
  add column if not exists missed_reason text check (missed_reason in ('not_reachable', 'not_there')),
  add column if not exists late_minutes int,
  add column if not exists handed_from uuid references public.staff(id);

-- ============================================================ 2. the numbers and the code's switch, in Settings, Sales
update public.settings
   set value = value || jsonb_build_object('visit_code', jsonb_build_object('on', false, 'surveys', false),
                                           'visit', jsonb_build_object('wait_minutes', 15, 'reach_radius_m', 200))
 where key = 'crm' and not (value ? 'visit_code');

create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365},
      "hot_quiet_minutes": {"t": "int", "min": 30, "max": 14400, "optional": true}}},
    "loan_precheck": {"t": "obj", "keys": {"max_age": {"t": "int", "min": 18, "max": 100}}}}$j$::jsonb || $j${"close_reasons": {"t": "map", "pattern": "^[a-z][a-z0-9_]{1,39}$", "val": {"t": "obj", "keys": {"group": {"t": "enum", "values": ["price", "competitor", "timing", "interest", "finance", "eligibility", "site", "contact", "our_side", "other"]}, "label": {"t": "text", "max": 80, "required": true}, "closes": {"t": "enum", "values": ["lost", "nurture", "disqualified", "pick"]}, "asks": {"t": "strings", "values": ["budget", "installer", "price", "why_bought", "until", "bank", "paper", "which", "what", "words"]}, "order": {"t": "int", "min": 0, "max": 9999}, "retired": {"t": "bool", "optional": true}}}}}$j$::jsonb
 || $j${"visit_code": {"t": "obj", "keys": {"on": {"t": "bool"}, "surveys": {"t": "bool"}}},
    "visit": {"t": "obj", "keys": {"wait_minutes": {"t": "int", "min": 5, "max": 60}, "reach_radius_m": {"t": "int", "min": 50, "max": 2000}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 3. who may move a visit on
-- The visit's executive, or whoever gives leads out or sees every lead; the lead open or in Nurture.
create or replace function private.visit_for(p_by uuid, p_booking uuid) returns public.survey_bookings
language plpgsql stable security definer set search_path = public as $$
declare b public.survey_bookings%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking;
  if not found then raise exception 'not_found'; end if;
  perform private.need(b.executive_id = p_by or private.can(p_by, 'leads.assign') or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(exists (select 1 from public.leads l where l.id = b.lead_id and l.status in ('open', 'later')), 'lead_closed');
  if b.status not in ('pencilled', 'confirmed') then raise exception 'visit_not_open'; end if;
  return b;
end $$;

-- A call for whoever works the lead, due now in office time, to book the visit again.
create or replace function private.visit_rebook_call(p_by uuid, p_at timestamptz, p_booking uuid, p_why text) returns void
language plpgsql security definer set search_path = public as $$
declare b public.survey_bookings%rowtype; l public.leads%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking;
  select * into l from public.leads where id = b.lead_id;
  perform private.task_new(p_by, p_at, 'call_back', 'Book the visit again: ' || l.name, private.office_time(p_at + interval '10 minutes'),
            coalesce(l.owner_id, l.telecaller_id), p_lead => l.id, p_reason => p_why, p_ref_table => 'survey_bookings', p_ref_id => b.id);
end $$;

-- ============================================================ 4. the steps
-- Confirm (the call before leaving): confirmed; no_answer (a try counted; the visit stays); go_anyway;
-- not_reachable (the visit goes back to be booked again: Couldn't meet, a call for whoever works the lead
-- today); other_time (moved to the day and slot given, counted as moved by the customer).
create or replace function public.visit_confirm(p_booking uuid, p_result text, p_day date default null, p_slot text default null,
  p_time time default null, p_reason text default null) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
  l  public.leads%rowtype;
begin
  perform private.need(p_result in ('confirmed', 'other_time', 'no_answer', 'go_anyway', 'not_reachable'), 'invalid_value');
  select * into l from public.leads where id = b.lead_id;
  if p_result = 'confirmed' then
    update public.survey_bookings set status = 'confirmed', confirm_result = 'confirmed', confirmed_by = coalesce(confirmed_by, me),
           confirmed_at = coalesce(confirmed_at, now()), updated_at = now() where id = p_booking;
    perform private.log_event(me, now(), 'survey', 'Visit confirmed on the call: ' || l.name, p_lead => l.id, p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  elsif p_result = 'no_answer' then
    update public.survey_bookings set confirm_result = 'no_answer', confirm_tries = confirm_tries + 1, updated_at = now() where id = p_booking;
    perform private.log_event(me, now(), 'call', 'No answer before the visit', p_lead => l.id, p_result => 'no_answer');
  elsif p_result = 'go_anyway' then
    update public.survey_bookings set confirm_result = 'go_anyway', updated_at = now() where id = p_booking;
  elsif p_result = 'not_reachable' then
    update public.survey_bookings set confirm_result = 'not_reachable', status = 'couldnt_meet', missed_reason = 'not_reachable',
           outcome_note = 'Not reachable before the visit', updated_at = now() where id = p_booking;
    perform private.visit_rebook_call(me, now(), p_booking, 'Not reachable before the visit');
    perform private.log_event(me, now(), 'survey', 'Visit not done: not reachable before leaving', p_lead => l.id, p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  else
    perform private.need(p_day is not null and p_slot is not null, 'date_required');
    perform private.survey_move(me, now(), p_booking, p_day, p_slot, p_time, b.executive_id, coalesce(nullif(btrim(p_reason), ''), 'The customer asked for another time'));
    update public.survey_bookings set confirm_result = 'other_time', moves_by_customer = moves_by_customer + 1, updated_at = now() where id = p_booking;
  end if;
  perform private.lead_refresh(l.id);
  select * into b from public.survey_bookings where id = p_booking;
  return b;
end $$;

-- Start the trip: the time and the place; one trip at a time for the executive.
create or replace function public.visit_leave(p_booking uuid, p_lat double precision default null, p_lng double precision default null)
returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  if exists (select 1 from public.survey_bookings x where x.executive_id = b.executive_id and x.id <> p_booking
              and x.left_at is not null and x.meeting_ended_at is null and x.status in ('pencilled', 'confirmed')) then
    raise exception 'trip_open';
  end if;
  update public.survey_bookings set left_at = coalesce(left_at, now()), left_lat = coalesce(p_lat, left_lat), left_lng = coalesce(p_lng, left_lng),
         updated_at = now() where id = p_booking returning * into b;
  perform private.log_event(me, now(), 'survey', 'On the way to the visit', p_lead => b.lead_id, p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  return b;
end $$;

-- I have reached: the place, checked against the site's pin (crm.visit.reach_radius_m, 200 m); with no pin
-- yet, this place becomes it. The code is sent when its switch is on (it waits for the WhatsApp number).
create or replace function public.visit_reach(p_booking uuid, p_lat double precision default null, p_lng double precision default null)
returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  b      public.survey_bookings%rowtype := private.visit_for(me, p_booking);
  l      public.leads%rowtype;
  v_dist int;
  v_on   boolean := coalesce((private.crm()->'visit_code'->>'on')::boolean, false);
begin
  select * into l from public.leads where id = b.lead_id;
  if p_lat is not null and p_lng is not null then
    if l.lat is not null and l.lng is not null then
      v_dist := round(private.distance_m(l.lat, l.lng, p_lat, p_lng));
    else
      update public.leads set lat = p_lat, lng = p_lng, updated_at = now() where id = l.id;
    end if;
  end if;
  update public.survey_bookings set reached_at = coalesce(reached_at, now()), reached_lat = coalesce(p_lat, reached_lat),
         reached_lng = coalesce(p_lng, reached_lng), reached_distance_m = coalesce(v_dist, reached_distance_m),
         left_at = coalesce(left_at, now()), code_state = case when v_on then 'sent' else 'off' end, updated_at = now()
   where id = p_booking returning * into b;
  perform private.log_event(me, now(), 'survey', 'Reached the site' || coalesce(', ' || v_dist || ' m from the pin', ''),
            p_lead => l.id, p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  return b;
end $$;

-- The customer's code: code_off while its switch is off (until the WhatsApp updates number).
create or replace function public.visit_code_check(p_booking uuid, p_code text) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  if not coalesce((private.crm()->'visit_code'->>'on')::boolean, false) then raise exception 'code_off'; end if;
  raise exception 'code_off' using detail = 'the code is sent by the WhatsApp server function, not connected yet';
end $$;

-- The meeting without the code: the reason and a photo at the site; Not verified. While the switch is off
-- the reason is code_off and only the photo is needed.
create or replace function public.visit_start_without_code(p_booking uuid, p_reason text, p_photo text) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  perform private.need(b.reached_at is not null, 'not_reached');
  perform private.need(p_reason in ('no_whatsapp', 'phone_away', 'not_arrived', 'refused', 'no_network', 'code_off'), 'invalid_value');
  perform private.need(nullif(btrim(coalesce(p_photo, '')), '') is not null, 'proof_required');
  update public.survey_bookings set meeting_started_at = coalesce(meeting_started_at, now()), code_state = case when code_state = 'off' then 'off' else 'skipped' end,
         code_skip_reason = p_reason, proof_path = p_photo, verified = false, wait_started_at = null, updated_at = now()
   where id = p_booking returning * into b;
  perform private.log_event(me, now(), 'survey', 'Meeting started, not verified', p_lead => b.lead_id, p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  return b;
end $$;

-- Customer not here: the wait clock starts (crm.visit.wait_minutes, 15).
create or replace function public.visit_wait(p_booking uuid) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  perform private.need(b.reached_at is not null, 'not_reached');
  perform private.need(b.meeting_started_at is null, 'meeting_started');
  update public.survey_bookings set wait_started_at = coalesce(wait_started_at, now()), updated_at = now() where id = p_booking returning * into b;
  return b;
end $$;

-- The end: met (the meeting ends; F2 adds its musts and results) or not_there (after the wait: Couldn't
-- meet, proved by the place and the time, with a call to book it again today).
create or replace function public.visit_end(p_booking uuid, p_result text, p_note text default null) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  b      public.survey_bookings%rowtype := private.visit_for(me, p_booking);
  v_wait int := coalesce((private.crm()->'visit'->>'wait_minutes')::int, 15);
begin
  perform private.need(p_result in ('met', 'not_there'), 'invalid_value');
  if p_result = 'met' then
    perform private.need(b.meeting_started_at is not null, 'meeting_not_started');
    update public.survey_bookings set meeting_ended_at = now(), status = 'met', outcome_note = nullif(btrim(p_note), ''), updated_at = now()
     where id = p_booking returning * into b;
    perform private.log_event(me, now(), 'survey', 'Meeting ended, ' || greatest(1, round(extract(epoch from (now() - b.meeting_started_at)) / 60))::int || ' min'
              || case when b.verified then ', verified' else ', not verified' end, p_lead => b.lead_id, p_result => 'met',
              p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  else
    perform private.need(b.wait_started_at is not null and b.wait_started_at <= now() - make_interval(mins => v_wait), 'wait_not_over');
    update public.survey_bookings set status = 'couldnt_meet', missed_reason = 'not_there', outcome_note = coalesce(nullif(btrim(p_note), ''), 'The customer was not there'),
           updated_at = now() where id = p_booking returning * into b;
    perform private.visit_rebook_call(me, now(), p_booking, 'The customer was not there');
    perform private.log_event(me, now(), 'survey', 'Visit not done: the customer was not there', p_lead => b.lead_id, p_result => 'couldnt_meet',
              p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  end if;
  perform private.lead_refresh(b.lead_id);
  return b;
end $$;

-- Running late: the minutes, said to the customer (by WhatsApp once the number is connected).
create or replace function public.visit_late(p_booking uuid, p_minutes int) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  perform private.need(p_minutes between 5 and 240, 'invalid_value');
  update public.survey_bookings set late_minutes = p_minutes, updated_at = now() where id = p_booking returning * into b;
  perform private.log_event(me, now(), 'survey', 'Running ' || p_minutes || ' min late for the visit', p_lead => b.lead_id,
            p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  return b;
end $$;

-- Cannot go: the visit goes to another executive with the reason, counted as moved by us.
create or replace function public.visit_hand_over(p_booking uuid, p_to uuid, p_reason text) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  b  public.survey_bookings%rowtype := private.visit_for(me, p_booking);
begin
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_to is distinct from b.executive_id and exists (select 1 from public.staff s where s.id = p_to and s.active), 'not_staff');
  update public.survey_bookings set handed_from = executive_id, executive_id = p_to, moves_by_us = moves_by_us + 1, left_at = null,
         updated_at = now() where id = p_booking returning * into b;
  perform private.log_event(me, now(), 'survey', 'Visit given to ' || private.staff_name(p_to) || ': ' || btrim(p_reason), p_lead => b.lead_id,
            p_ref_table => 'survey_bookings', p_ref_id => p_booking);
  return b;
end $$;

-- ============================================================ 5. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('visit_confirm', 'visit_leave', 'visit_reach', 'visit_code_check',
              'visit_start_without_code', 'visit_wait', 'visit_end', 'visit_late', 'visit_hand_over')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.visit_for(uuid, uuid) from public, anon, authenticated;
revoke execute on function private.visit_rebook_call(uuid, timestamptz, uuid, text) from public, anon, authenticated;
