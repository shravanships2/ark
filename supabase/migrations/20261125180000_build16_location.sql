-- Build 16, part F3 (request R35, R36): the site's location (docs/leads-visits-quotes.md, section 16).
-- The pin (leads.lat, leads.lng) gets a way in before the first visit: pasted or shared from what the
-- customer sent on WhatsApp, checked (outside India refused, far from the office warned in the app), with
-- where it came from and who set it. A pasted pin is a guide: reached within the radius it is confirmed at
-- the site; found wrong at the meeting, the executive moves it to where he is in one tap, and a move of more
-- than 1 km is kept for the CEO's list. A confirmed pin is replaced only with a clear yes.

-- ============================================================ 1. where the pin came from
-- pin_source: pasted, shared (Share to Arka), typed (coordinates typed in), site (set at the visit).
alter table public.leads
  add column if not exists pin_source text check (pin_source in ('pasted', 'shared', 'typed', 'site')),
  add column if not exists pin_text text,
  add column if not exists pin_set_by uuid references public.staff (id),
  add column if not exists pin_set_at timestamptz,
  add column if not exists pin_confirmed_at timestamptz;
-- pin_moved_m: how far the executive moved the pin at this visit (more than 1 km goes to the CEO's list).
alter table public.survey_bookings add column if not exists pin_moved_m int;

-- ============================================================ 2. Settings: the far-away warning
update public.settings set value = value || jsonb_build_object('location', jsonb_build_object('far_km', 60))
 where key = 'crm' and not (value ? 'location');
-- Ask on WhatsApp: a saved message that asks for the location of the house, sent while at home.
update public.settings
   set value = jsonb_set(value, '{whatsapp,location_ask}',
         to_jsonb('Namaste {name}, this is {staff} from {company}. Please send the location of the house where the solar goes: in WhatsApp tap the pin, then Location, then Send your current location, while you are at home.'::text))
 where key = 'crm' and value ? 'whatsapp' and not (value->'whatsapp' ? 'location_ask');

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
 || $j${"location": {"t": "obj", "keys": {"far_km": {"t": "int", "min": 5, "max": 500}}},
    "whatsapp": {"t": "obj", "keys": {"intro": {"t": "text", "max": 1000, "required": true},
                 "bill_ask": {"t": "text", "max": 1000, "required": true}, "documents_list": {"t": "text", "max": 1000, "required": true},
                 "visit_confirm": {"t": "text", "max": 1000, "required": true}, "quote_follow_up": {"t": "text", "max": 1000, "required": true},
                 "nurture": {"t": "text", "max": 1000, "required": true}, "referral_ask": {"t": "text", "max": 1000, "required": true},
                 "location_ask": {"t": "text", "max": 1000, "optional": true}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 3. set the location
-- From whoever works the lead: the pin (outside India refused: outside_india), where it came from and the
-- text as pasted. A pin confirmed at the site is replaced only with p_replace (pin_confirmed otherwise).
create or replace function public.lead_set_location(p_lead uuid, p_lat double precision, p_lng double precision,
  p_source text default 'pasted', p_text text default null, p_replace boolean default false) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  l  public.leads%rowtype := private.lead_for_work(me, p_lead, false);
begin
  perform private.need(p_source in ('pasted', 'shared', 'typed'), 'invalid_value');
  perform private.need(p_lat is not null and p_lng is not null, 'invalid_value');
  perform private.need(p_lat between 6 and 37.5 and p_lng between 68 and 97.5, 'outside_india');
  if l.pin_confirmed_at is not null and not coalesce(p_replace, false) then raise exception 'pin_confirmed'; end if;
  update public.leads set lat = p_lat, lng = p_lng, pin_source = p_source, pin_text = nullif(left(btrim(p_text), 500), ''),
         pin_set_by = me, pin_set_at = now(), pin_confirmed_at = null, updated_at = now()
   where id = p_lead returning * into l;
  perform private.log_event(me, now(), 'details', 'Location set by ' || private.staff_name(me)
            || case p_source when 'shared' then ', shared from the customer''s message' when 'typed' then ', typed in' else ', from the customer' end,
            p_lead => p_lead, p_detail => jsonb_build_object('lat', p_lat, 'lng', p_lng, 'source', p_source));
  return l;
end $$;

-- ============================================================ 4. the visit: confirmed at the site, or moved there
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
      -- Build 16 (F3): a pasted pin reached within the radius is confirmed at the site
      if v_dist <= coalesce((private.crm()->'visit'->>'reach_radius_m')::int, 200) and l.pin_confirmed_at is null then
        update public.leads set pin_confirmed_at = now(), updated_at = now() where id = l.id;
      end if;
    else
      update public.leads set lat = p_lat, lng = p_lng, pin_source = 'site', pin_set_by = me, pin_set_at = now(),
             pin_confirmed_at = now(), updated_at = now() where id = l.id;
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

-- The pin was wrong: the executive moves it to where he reached, at the meeting; the move is kept on the
-- visit (pin_moved_m), and more than 1 km shows in the CEO's list.
create or replace function public.visit_move_pin(p_booking uuid) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  b      public.survey_bookings%rowtype;
  l      public.leads%rowtype;
  v_dist int;
begin
  select * into b from public.survey_bookings where id = p_booking;
  if not found then raise exception 'not_found'; end if;
  perform private.need(b.executive_id = me or private.can(me, 'leads.all'), 'not_allowed');
  perform private.need(b.reached_lat is not null and b.reached_lng is not null, 'not_reached');
  select * into l from public.leads where id = b.lead_id;
  v_dist := case when l.lat is null then null else round(private.distance_m(l.lat, l.lng, b.reached_lat, b.reached_lng)) end;
  update public.leads set lat = b.reached_lat, lng = b.reached_lng, pin_source = 'site', pin_set_by = me, pin_set_at = now(),
         pin_confirmed_at = now(), updated_at = now() where id = l.id;
  update public.survey_bookings set pin_moved_m = v_dist, reached_distance_m = 0, updated_at = now() where id = b.id returning * into b;
  perform private.log_event(me, now(), 'details', 'Location moved to the site by ' || private.staff_name(me)
            || coalesce(', ' || v_dist || ' m from the pin before', ''), p_lead => l.id, p_ref_table => 'survey_bookings', p_ref_id => b.id,
            p_detail => jsonb_build_object('old_lat', l.lat, 'old_lng', l.lng, 'moved_m', v_dist));
  return b;
end $$;

-- ============================================================ 5. the lead list carries the location's facts (appended)
create or replace view public.lead_list with (security_invoker = true) as
select l.id, l.customer_id, l.name, l.phones, l.second_contact_name, l.second_contact_phone, l.address, l.area, l.lat, l.lng, l.source,
       l.campaign, l.ad, l.utm, l.referrer_customer_id, l.referrer_name, l.form_answers, l.own_house, l.name_on_bill, l.names_match,
       l.monthly_bill, l.monthly_units, l.discom, l.consumer_no, l.connection_type, l.sanctioned_kw, l.phase, l.roof_type,
       l.shadow_free_sqft, l.floors, l.pay_way, l.loan_bank, l.customer_age, l.aadhaar_mobile_linked, l.running_emis,
       l.loan_precheck_done, l.decider, l.decides_by, l.wanted_by, l.wants, l.fit, l.suggested_kw, l.owner_id, l.telecaller_id,
       l.stage, l.status, l.temperature, l.dots, l.dots_why, l.dots_word, l.next_step, l.next_step_at, l.next_step_owner,
       l.close_reason, l.competitor, l.competitor_price, l.revive_on, l.won_at, l.created_at, l.created_by, l.updated_at,
       l.bill_photo_path, l.worry,
       o.name as owner_name, t.name as telecaller_name,
       (select label from public.stage_names where pipeline = 'lead' and key = l.stage) as stage_label,
       exists (select 1 from public.help_requests h where h.lead_id = l.id and h.status = 'open') as help_open,
       g.next_task_id, g.next_action, g.next_kind, g.next_reason, coalesce(g.next_is_late, false) as next_is_late, g.next_cadence,
       g.next_cadence_step, g.next_cadence_of, coalesce(g.next_tries, 0) as next_tries, coalesce(g.enquiries, 0) as enquiries,
       g.last_source, g.last_activity_at, g.visit_id, g.visit_at, g.visit_status, g.quote_no, g.quote_valid_until, g.access,
       case when l.status in ('open', 'later') then array_remove(array[
         case when l.monthly_bill is null and l.monthly_units is null then 'monthly_bill' end,
         case when l.own_house is null then 'own_house' end,
         case when l.sanctioned_kw is null then 'sanctioned_kw' end,
         case when l.discom is null then 'discom' end,
         case when l.pay_way = 'not_asked' then 'pay_way' end,
         case when nullif(btrim(l.decider), '') is null then 'decider' end,
         case when l.decides_by is null then 'decides_by' end], null) else '{}'::text[] end as missing,
       m.check_id, m.check_at, m.check_owner_name, coalesce(m.check_late, false) as check_late, m.next_owner_name,
       l.landmark, l.best_time, l.files_erased_at,
       l.rating, l.rating_why, l.last_talk_at,
       l.size_wanted_kw, l.system_type, l.structure, l.registry, l.bill_same_name, l.applicant_over_age, l.itr, l.precheck,
       l.decides_when, l.first_call_at,
       l.close_reason_key, l.close_facts,
       vf.visit_state, coalesce(vf.quote_before_visit, false) as quote_before_visit,
       l.pin_source, l.pin_text, l.pin_set_by, l.pin_set_at, l.pin_confirmed_at
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true
  left join lateral public.lead_visit_facts(l.id) vf on true;
grant select on public.lead_list to authenticated;

-- ============================================================ 6. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('lead_set_location', 'visit_move_pin', 'visit_reach')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
