-- Build 16, part D3 (request R38): closing a lead with a reason (docs/leads-visits-quotes.md, section 13).
-- The person picks what happened from a list in Settings; the reason files the lead as Lost, Nurture or
-- Disqualified and asks the one or two facts it needs. lead_mark_lost and lead_mark_later stay as they are
-- for old phones; a reason typed there that matches a label in the list is counted under it.

-- ============================================================ 1. on the lead: the reason's key and its facts
-- close_reason keeps the reason in words (as before); close_reason_key is the list's key, so closes can be
-- counted; close_facts holds what the reason asked: budget, installer, price, why_bought (price, brand,
-- known_person, faster), until, bank, paper (registry, itr, both), which, what, words.
alter table public.leads
  add column if not exists close_reason_key text,
  add column if not exists close_facts jsonb not null default '{}'::jsonb;

-- ============================================================ 2. the reasons, in Settings, Sales (crm.close_reasons)
-- A map by key: the group, the words, how it closes (pick: the person picks, for Other), the facts it asks,
-- the order, and retired (kept on old leads, no longer offered).
update public.settings
   set value = value || jsonb_build_object('close_reasons', $j${"price_over_budget": {"group": "price", "label": "The price is above their budget", "closes": "lost", "asks": ["budget"], "order": 10}, "lower_price_elsewhere": {"group": "price", "label": "Got a lower price from another installer", "closes": "lost", "asks": ["installer", "price"], "order": 20}, "bought_elsewhere": {"group": "competitor", "label": "Bought from another installer", "closes": "lost", "asks": ["installer", "price", "why_bought"], "order": 30}, "postponed": {"group": "timing", "label": "The plan is postponed", "closes": "nurture", "asks": ["until"], "order": 40}, "construction_first": {"group": "timing", "label": "House construction or repair comes first", "closes": "nurture", "asks": ["until"], "order": 50}, "not_interested": {"group": "interest", "label": "Not interested any more", "closes": "lost", "asks": [], "order": 60}, "only_asking": {"group": "interest", "label": "Was only asking", "closes": "lost", "asks": [], "order": 70}, "loan_not_approved": {"group": "finance", "label": "The bank did not approve the loan", "closes": "lost", "asks": ["bank"], "order": 80}, "loan_papers_missing": {"group": "finance", "label": "Papers missing for a loan", "closes": "lost", "asks": ["paper"], "order": 90}, "money_not_now": {"group": "finance", "label": "Cannot arrange the money now", "closes": "nurture", "asks": ["until"], "order": 100}, "rented_house": {"group": "eligibility", "label": "Rented house, or no right to the roof", "closes": "disqualified", "asks": [], "order": 110}, "connection_problem": {"group": "eligibility", "label": "A connection problem that cannot be fixed", "closes": "disqualified", "asks": ["which"], "order": 120}, "bill_too_low": {"group": "eligibility", "label": "The bill is too low to gain from solar", "closes": "disqualified", "asks": [], "order": 130}, "roof_not_feasible": {"group": "site", "label": "The roof is not feasible", "closes": "disqualified", "asks": [], "order": 140}, "outside_area": {"group": "site", "label": "Outside our service area", "closes": "disqualified", "asks": [], "order": 150}, "not_reachable": {"group": "contact", "label": "Not reachable after every try", "closes": "lost", "asks": [], "order": 160}, "wrong_number": {"group": "contact", "label": "Wrong number, a duplicate or a fake enquiry", "closes": "disqualified", "asks": [], "order": 170}, "we_were_late": {"group": "our_side", "label": "We were late, or we missed the visit", "closes": "lost", "asks": [], "order": 180}, "not_offered": {"group": "our_side", "label": "We do not offer what they want", "closes": "lost", "asks": ["what"], "order": 190}, "other": {"group": "other", "label": "Other", "closes": "pick", "asks": ["words"], "order": 200}}$j$::jsonb)
 where key = 'crm' and not (value ? 'close_reasons');

-- The settings check (as before, Build 15), with three more kinds of value: bool, enum and strings.
create or replace function private.setting_check(p_path text, p_spec jsonb, p_v jsonb) returns void
language plpgsql stable security definer set search_path = public as $$
declare
  t    text := p_spec->>'t';
  n    numeric;
  prev numeric;
  e    jsonb;
  k    text;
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
  -- Build 16 (D3): a yes or no, one value of a list, and some values of a list
  elsif t = 'bool' then
    if jsonb_typeof(p_v) is distinct from 'boolean' then raise exception 'invalid_value' using detail = p_path; end if;
  elsif t = 'enum' then
    if jsonb_typeof(p_v) is distinct from 'string' or not ((p_spec->'values') ? (p_v #>> '{}')) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'strings' then
    if jsonb_typeof(p_v) is distinct from 'array'
       or exists (select 1 from jsonb_array_elements(p_v) x where jsonb_typeof(x) <> 'string' or not ((p_spec->'values') ? (x #>> '{}'))) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'obj' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if not (p_spec->'keys' ? k) then raise exception 'unknown_setting' using detail = p_path || '.' || k; end if;
    end loop;
    for k in select jsonb_object_keys(p_spec->'keys') loop
      if not (p_v ? k) then
        continue when coalesce((p_spec->'keys'->k->>'optional')::boolean, false);
        raise exception 'invalid_value' using detail = p_path || '.' || k;
      end if;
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

create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365},
      "hot_quiet_minutes": {"t": "int", "min": 30, "max": 14400, "optional": true}}},
    "loan_precheck": {"t": "obj", "keys": {"max_age": {"t": "int", "min": 18, "max": 100}}}}$j$::jsonb || $j${"close_reasons": {"t": "map", "pattern": "^[a-z][a-z0-9_]{1,39}$", "val": {"t": "obj", "keys": {"group": {"t": "enum", "values": ["price", "competitor", "timing", "interest", "finance", "eligibility", "site", "contact", "our_side", "other"]}, "label": {"t": "text", "max": 80, "required": true}, "closes": {"t": "enum", "values": ["lost", "nurture", "disqualified", "pick"]}, "asks": {"t": "strings", "values": ["budget", "installer", "price", "why_bought", "until", "bank", "paper", "which", "what", "words"]}, "order": {"t": "int", "min": 0, "max": 9999}, "retired": {"t": "bool", "optional": true}}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 3. a reason typed by an old phone, counted when it matches
-- When the words change and the key does not come with them, the key is the reason whose label matches the
-- words (case does not matter), or none.
create or replace function private.lead_close_key_fill() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.close_reason is distinct from old.close_reason and new.close_reason_key is not distinct from old.close_reason_key then
    new.close_reason_key := (select r.key from jsonb_each(coalesce(private.crm()->'close_reasons', '{}')) r
                              where lower(r.value->>'label') = lower(btrim(new.close_reason)) limit 1);
    if new.close_reason_key is null then new.close_facts := '{}'; end if;
  end if;
  return new;
end $$;

drop trigger if exists leads_close_key_fill on public.leads;
create trigger leads_close_key_fill before update of close_reason on public.leads
  for each row execute function private.lead_close_key_fill();

-- ============================================================ 4. closing with a reason
-- p_reason: a key of crm.close_reasons that is not retired. p_facts: only the facts that reason asks, each
-- checked (until, a day after today, for a Nurture reason, is a must; Other must be typed, words, and says
-- how it closes, closes: lost, nurture or disqualified). The lead closes through lead_mark_lost or
-- lead_mark_later with the reason's words (Other: the typed words), then keeps the key and the facts; the
-- installer and the price fill competitor and competitor_price as before.
create or replace function private.lead_close(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_facts jsonb default '{}',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  r       jsonb := private.crm()->'close_reasons'->p_reason;
  f       jsonb := coalesce(p_facts, '{}');
  v_asks  text[];
  v_bad   text;
  v_close text;
  v_words text;
  v_until date;
begin
  perform private.need(nullif(btrim(coalesce(p_reason, '')), '') is not null, 'reason_required');
  if r is null or coalesce((r->>'retired')::boolean, false) then raise exception 'unknown_reason' using detail = p_reason; end if;
  perform private.need(jsonb_typeof(f) = 'object', 'invalid_value');
  select coalesce(array_agg(x), '{}') into v_asks from jsonb_array_elements_text(coalesce(r->'asks', '[]')) x;
  select string_agg(k, ', ') into v_bad from jsonb_object_keys(f) k where k <> all (v_asks || array['closes']);
  if v_bad is not null then raise exception 'invalid_value' using detail = v_bad; end if;
  if (f ? 'budget' and jsonb_typeof(f->'budget') <> 'number') or (f->>'budget')::numeric < 0 then raise exception 'invalid_value' using detail = 'budget'; end if;
  if (f ? 'price' and jsonb_typeof(f->'price') <> 'number') or (f->>'price')::numeric < 0 then raise exception 'invalid_value' using detail = 'price'; end if;
  if f ? 'why_bought' and (f->>'why_bought') not in ('price', 'brand', 'known_person', 'faster') then raise exception 'invalid_value' using detail = 'why_bought'; end if;
  if f ? 'paper' and (f->>'paper') not in ('registry', 'itr', 'both') then raise exception 'invalid_value' using detail = 'paper'; end if;
  if length(f->>'installer') > 80 or length(f->>'bank') > 80 or length(f->>'which') > 120 or length(f->>'what') > 120 or length(f->>'words') > 200 then
    raise exception 'invalid_value' using detail = 'facts';
  end if;
  v_close := case when r->>'closes' = 'pick' then f->>'closes' else r->>'closes' end;
  if v_close is null or v_close not in ('lost', 'nurture', 'disqualified') then raise exception 'invalid_value' using detail = 'closes'; end if;
  v_words := case when r->>'closes' = 'pick' then nullif(btrim(f->>'words'), '') else r->>'label' end;
  perform private.need(v_words is not null, 'reason_required');
  if v_close = 'nurture' then
    v_until := private.as_date(f->>'until');
    perform private.need(v_until is not null and v_until > private.local_day(p_at), 'date_required');
    perform private.lead_mark_later(p_by, p_at, p_lead, v_until, v_words);
  else
    perform private.lead_mark_lost(p_by, p_at, p_lead, v_words, p_note, nullif(btrim(f->>'installer'), ''),
              (f->>'price')::numeric, v_close = 'disqualified');
  end if;
  update public.leads set close_reason_key = p_reason, close_facts = f - 'closes' where id = p_lead;
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

create or replace function public.lead_close(p_lead uuid, p_reason text, p_facts jsonb default '{}', p_note text default null)
returns public.leads
language sql security definer set search_path = public as $$
  select * from private.lead_close(public.current_staff_id(), now(), p_lead, p_reason, p_facts, p_note)
$$;

-- The installers named before, most named first, so the second time the name is a pick: for whoever works
-- leads. At most 30.
create or replace function public.close_installers() returns text[]
language plpgsql stable security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.new')) then raise exception 'not_allowed'; end if;
  return (select coalesce(array_agg(name order by n desc, name), '{}') from (
            select btrim(competitor) as name, count(*) as n from public.leads
             where nullif(btrim(competitor), '') is not null group by btrim(competitor) order by count(*) desc, btrim(competitor) limit 30) x);
end $$;

-- ============================================================ 5. the Leads list: as before, then the close's key and facts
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
       l.close_reason_key, l.close_facts
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- ============================================================ 6. grants: the public functions for staff, every private one closed
revoke execute on function public.lead_close(uuid, text, jsonb, text) from public, anon;
grant execute on function public.lead_close(uuid, text, jsonb, text) to authenticated;
revoke execute on function public.close_installers() from public, anon;
grant execute on function public.close_installers() to authenticated;
revoke execute on function private.setting_check(text, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.lead_close_key_fill() from public, anon, authenticated;
revoke execute on function private.lead_close(uuid, timestamptz, uuid, text, jsonb, text) from public, anon, authenticated;
