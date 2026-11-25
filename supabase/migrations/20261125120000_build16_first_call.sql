-- Build 16, part D2 (request R38): the first call form (docs/leads-visits-quotes.md, section 12). The first
-- real conversation is the lead's qualification: the need, the home, the money (with the loan pre-check)
-- and the decision, filled while the telecaller talks and saved as she types.

-- ============================================================ 1. the new answers on the lead
-- size_wanted_kw: the size the customer asks for. system_type: on_grid, hybrid, off_grid. structure, only
-- when they mention it: hot_dip (hot-dip galvanised), zam (zinc, aluminium and magnesium coated),
-- pre_galvanised. The loan pre-check: registry (own_name: in the applicant's name; family_name: in a family
-- member's name; none), bill_same_name (the bill in the registry's name), applicant_over_age (at or over the
-- age limit in Settings, crm.loan_precheck.max_age, 55), itr (files income tax returns; asked only with no
-- registry). precheck: Arka's result once the taps are in, {verdict: fine | note | no, notes: [...]}, for a
-- bank loan only. decides_when: what she tapped (this_month, one_to_three_months, later); it sets
-- decides_by. first_call_at: when the first call ended with the form.
alter table public.leads
  add column if not exists size_wanted_kw numeric check (size_wanted_kw > 0 and size_wanted_kw <= 500),
  add column if not exists system_type text check (system_type in ('on_grid', 'hybrid', 'off_grid')),
  add column if not exists structure text check (structure in ('hot_dip', 'zam', 'pre_galvanised')),
  add column if not exists registry text check (registry in ('own_name', 'family_name', 'none')),
  add column if not exists bill_same_name boolean,
  add column if not exists applicant_over_age boolean,
  add column if not exists itr boolean,
  add column if not exists precheck jsonb,
  add column if not exists decides_when text check (decides_when in ('this_month', 'one_to_three_months', 'later')),
  add column if not exists first_call_at timestamptz;

-- ============================================================ 2. the pre-check's rule, in Settings, Sales
update public.settings
   set value = value || jsonb_build_object('loan_precheck', jsonb_build_object('max_age', 55))
 where key = 'crm' and not (value ? 'loan_precheck');

create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365},
      "hot_quiet_minutes": {"t": "int", "min": 30, "max": 14400, "optional": true}}},
    "loan_precheck": {"t": "obj", "keys": {"max_age": {"t": "int", "min": 18, "max": 100}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- The pre-check's result in words (section 12): Loan looks fine (the registry and the bill in one name, under
-- the age limit); Loan possible, with a note for each thing to handle; Loan will not work with no registry
-- and no ITR. Null until the taps it needs are in.
create or replace function private.loan_precheck(p_registry text, p_bill_same boolean, p_over_age boolean, p_itr boolean)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_age   int := coalesce((private.crm()->'loan_precheck'->>'max_age')::int, 55);
  v_notes text[] := '{}';
begin
  if p_registry is null or p_bill_same is null or p_over_age is null or (p_registry = 'none' and p_itr is null) then
    return null;
  end if;
  if p_registry = 'none' and not p_itr then
    return jsonb_build_object('verdict', 'no', 'notes',
             to_jsonb(array['No registry and no ITR: offer own funds, or a co-applicant who has the papers']));
  end if;
  if p_over_age then v_notes := v_notes || (v_age || ' or more: a co-applicant may be needed'); end if;
  if not p_bill_same then v_notes := v_notes || 'Bill in another name: a name correction after booking'::text; end if;
  if p_registry = 'family_name' then v_notes := v_notes || 'Registry in a family member''s name: that person joins as co-applicant'::text; end if;
  if p_registry = 'none' then v_notes := v_notes || 'No registry: the loan goes on the ITR'::text; end if;
  return jsonb_build_object('verdict', case when cardinality(v_notes) = 0 then 'fine' else 'note' end, 'notes', to_jsonb(v_notes));
end $$;

-- Whatever path changes a lead (the form, Details, an import), the pre-check and the decision day follow:
-- for a bank loan the result is worked out again and, once it has one, the pre-check counts as done (the
-- rating's risk "loan with no pre-check" goes); the decision tapped sets decides_by (this month: its last
-- day; 1 to 3 months: in 45 days; later: in 120 days), unless a day is given in the same change.
create or replace function private.lead_answers_fill() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_today date := private.local_day(now());
begin
  new.precheck := case when new.pay_way = 'bank_loan'
                       then private.loan_precheck(new.registry, new.bill_same_name, new.applicant_over_age, new.itr) end;
  if new.precheck is not null then new.loan_precheck_done := true; end if;
  if new.decides_when is not null
     and (tg_op = 'INSERT' or new.decides_when is distinct from old.decides_when)
     and (tg_op = 'INSERT' or new.decides_by is not distinct from old.decides_by) then
    new.decides_by := case new.decides_when
      when 'this_month' then (date_trunc('month', v_today) + interval '1 month - 1 day')::date
      when 'one_to_three_months' then v_today + 45
      else v_today + 120 end;
  end if;
  return new;
end $$;

drop trigger if exists leads_answers_fill on public.leads;
create trigger leads_answers_fill before insert or update of pay_way, registry, bill_same_name, applicant_over_age, itr, decides_when
  on public.leads for each row execute function private.lead_answers_fill();

-- ============================================================ 3. the fields staff may type: as before, with the answers
create or replace function private.lead_apply(p_lead uuid, p_at timestamptz, p_details jsonb) returns text[]
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['name', 'phones', 'second_contact_name', 'second_contact_phone', 'address', 'area', 'lat', 'lng',
    'own_house', 'name_on_bill', 'names_match', 'monthly_bill', 'monthly_units', 'discom', 'consumer_no', 'connection_type',
    'sanctioned_kw', 'phase', 'roof_type', 'shadow_free_sqft', 'floors', 'pay_way', 'loan_bank', 'customer_age',
    'aadhaar_mobile_linked', 'running_emis', 'loan_precheck_done', 'decider', 'decides_by', 'wanted_by', 'wants', 'temperature',
    'worry', 'landmark', 'best_time',
    'size_wanted_kw', 'system_type', 'structure', 'registry', 'bill_same_name', 'applicant_over_age', 'itr', 'decides_when'];
  v_in   jsonb;
  v_old  jsonb := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  v_new  jsonb;
  k      text;
begin
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in
    from jsonb_each(coalesce(p_details, '{}')) where key = any (v_keys);
  if v_in ? 'phones' then
    v_in := jsonb_set(v_in, '{phones}', (select to_jsonb(array_agg(distinct private.clean_phone(p)))
                                          from jsonb_array_elements_text(v_in->'phones') p));
  end if;
  if nullif(v_in->>'second_contact_phone', '') is not null then
    v_in := jsonb_set(v_in, '{second_contact_phone}', to_jsonb(private.clean_phone(v_in->>'second_contact_phone')));
  end if;
  foreach k in array array['worry', 'landmark', 'best_time'] loop
    if v_in ? k then v_in := jsonb_set(v_in, array[k], coalesce(to_jsonb(nullif(btrim(v_in->>k), '')), 'null'::jsonb)); end if;
  end loop;
  if length(v_in->>'landmark') > 200 then raise exception 'invalid_value' using detail = 'landmark'; end if;
  if length(v_in->>'best_time') > 80 then raise exception 'invalid_value' using detail = 'best_time'; end if;
  -- the answers' own lists, said plainly instead of a constraint's message
  if (v_in->>'system_type') is not null and (v_in->>'system_type') not in ('on_grid', 'hybrid', 'off_grid') then
    raise exception 'invalid_value' using detail = 'system_type'; end if;
  if (v_in->>'structure') is not null and (v_in->>'structure') not in ('hot_dip', 'zam', 'pre_galvanised') then
    raise exception 'invalid_value' using detail = 'structure'; end if;
  if (v_in->>'registry') is not null and (v_in->>'registry') not in ('own_name', 'family_name', 'none') then
    raise exception 'invalid_value' using detail = 'registry'; end if;
  if (v_in->>'decides_when') is not null and (v_in->>'decides_when') not in ('this_month', 'one_to_three_months', 'later') then
    raise exception 'invalid_value' using detail = 'decides_when'; end if;
  if (v_in->>'size_wanted_kw') is not null and ((v_in->>'size_wanted_kw')::numeric <= 0 or (v_in->>'size_wanted_kw')::numeric > 500) then
    raise exception 'invalid_value' using detail = 'size_wanted_kw'; end if;
  if v_in = '{}' then return '{}'; end if;
  execute format('update public.leads l set (%s) = (select %s from jsonb_populate_record(l, $1) r), updated_at = $2 where l.id = $3',
                 array_to_string(v_keys, ', '), (select string_agg('r.' || k2, ', ') from unnest(v_keys) k2))
    using v_in, p_at, p_lead;
  v_new := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  return (select coalesce(array_agg(k2 order by k2), '{}') from unnest(v_keys) k2 where v_old->k2 is distinct from v_new->k2);
end $$;

-- ============================================================ 4. the first call form
-- The answers in one line for Activity: "First call: bill ₹4,200 a month, 4 kW on-grid, single phase, own
-- house, bank loan (loan looks fine), decides this month, who decides: With family".
create or replace function private.first_call_words(p_lead uuid) returns text
language sql stable security definer set search_path = public as $$
  select 'First call: ' || coalesce(nullif(array_to_string(array_remove(array[
      case when l.monthly_bill is not null then 'bill ₹' || to_char(l.monthly_bill, 'FM9,99,999') || ' a month' end,
      case when l.size_wanted_kw is not null or l.system_type is not null then btrim(
        coalesce(case when l.size_wanted_kw = trunc(l.size_wanted_kw) then trunc(l.size_wanted_kw)::text
                      else trim(trailing '0' from l.size_wanted_kw::text) end || ' kW ', '')
        || coalesce(case l.system_type when 'on_grid' then 'on-grid' when 'hybrid' then 'hybrid' when 'off_grid' then 'off-grid' end, '')) end,
      case l.phase when 'single' then 'single phase' when 'three' then 'three phase' end,
      case l.structure when 'hot_dip' then 'hot-dip galvanised structure' when 'zam' then 'ZAM structure'
                       when 'pre_galvanised' then 'pre-galvanised structure' end,
      case l.own_house when true then 'own house' when false then 'not their own house' end,
      case l.pay_way when 'own_funds' then 'own funds' when 'not_decided' then 'payment not decided'
                     when 'bank_loan' then 'bank loan' || coalesce(' (' || case l.precheck->>'verdict'
                       when 'fine' then 'loan looks fine' when 'note' then 'loan possible, with a note'
                       when 'no' then 'loan will not work' end || ')', '') end,
      case l.decides_when when 'this_month' then 'decides this month' when 'one_to_three_months' then 'decides in 1 to 3 months'
                          when 'later' then 'decides later' end,
      'who decides: ' || nullif(btrim(l.decider), '')], null), ', '), ''), 'nothing asked yet')
    from public.leads l where l.id = p_lead
$$;

-- Saves the answers as she types (p_end null): only the lead's fields change, nothing is logged. With p_end
-- the call ends: the musts must be in (the bill, own house, how they pay, when they decide; a house that is
-- not their own is enough on its own), the lead gets first_call_at, its answers go on Activity, and the
-- Connected call is logged with its ending as lead_log does (p_end: kind, a call or a WhatsApp call; note,
-- tags, said, next, task, call).
-- An ending that closes the lead (Nurture, Lost, Disqualified in p_end.next.close) needs no musts.
-- Returns {saved, precheck, missing, line}.
create or replace function private.lead_first_call(p_by uuid, p_at timestamptz, p_lead uuid, p_answers jsonb,
  p_end jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_keys    text[] := array['monthly_bill', 'size_wanted_kw', 'system_type', 'phase', 'structure', 'own_house', 'pay_way',
                            'registry', 'bill_same_name', 'applicant_over_age', 'itr', 'decides_when', 'decider'];
  v         public.leads%rowtype := private.lead_for_work(p_by, p_lead, true);
  a         jsonb := coalesce(p_answers, '{}');
  v_unknown text;
  v_missing text[];
  v_closes  boolean;
  v_tags    text[];
  r         public.timeline%rowtype;
begin
  perform private.need(jsonb_typeof(a) = 'object', 'invalid_value');
  perform private.need(p_end is null or jsonb_typeof(p_end) = 'object', 'invalid_value');
  select string_agg(k, ', ') into v_unknown from jsonb_object_keys(a) k where k <> all (v_keys);
  if v_unknown is not null then raise exception 'unknown_answer' using detail = v_unknown; end if;
  if (a->>'pay_way') is not null and (a->>'pay_way') not in ('own_funds', 'bank_loan', 'not_decided', 'not_asked') then
    raise exception 'invalid_value' using detail = 'pay_way'; end if;
  if (a->>'phase') is not null and (a->>'phase') not in ('single', 'three') then
    raise exception 'invalid_value' using detail = 'phase'; end if;
  if (a->>'monthly_bill') is not null and (a->>'monthly_bill')::numeric < 0 then
    raise exception 'invalid_value' using detail = 'monthly_bill'; end if;
  if length(a->>'decider') > 120 then raise exception 'invalid_value' using detail = 'decider'; end if;
  perform private.lead_apply(p_lead, p_at, a);
  select * into v from public.leads where id = p_lead;
  v_missing := case when v.own_house is false then '{}'::text[] else array_remove(array[
      case when v.monthly_bill is null and v.monthly_units is null then 'monthly_bill' end,
      case when v.own_house is null then 'own_house' end,
      case when v.pay_way = 'not_asked' then 'pay_way' end,
      case when v.decides_by is null then 'decides_by' end], null) end;
  if p_end is null then
    perform private.lead_refresh(p_lead);
    return jsonb_build_object('saved', true, 'precheck', v.precheck, 'missing', to_jsonb(v_missing), 'line', null);
  end if;
  v_closes := coalesce(p_end->'next'->>'close', '') <> '';
  if cardinality(v_missing) > 0 and not v_closes then
    raise exception 'answers_required' using detail = array_to_string(v_missing, ', ');
  end if;
  update public.leads set first_call_at = coalesce(first_call_at, p_at) where id = p_lead;
  perform private.log_event(p_by, p_at, 'details', private.first_call_words(p_lead), p_lead => p_lead);
  select coalesce(array_agg(x), '{}') into v_tags from jsonb_array_elements_text(coalesce(p_end->'tags', '[]')) x;
  r := private.lead_log(p_by, p_at, p_lead, case when p_end->>'kind' = 'whatsapp_call' then 'whatsapp_call' else 'call' end,
         'talked', p_end->>'note', v_tags,
         jsonb_strip_nulls(jsonb_build_object('said', p_end->>'said')), p_end->'next',
         (p_end->>'task')::uuid, (p_end->>'call')::uuid, true);
  select * into v from public.leads where id = p_lead;
  return jsonb_build_object('saved', true, 'precheck', v.precheck, 'missing', to_jsonb(v_missing), 'line', to_jsonb(r));
end $$;

create or replace function public.lead_first_call(p_lead uuid, p_answers jsonb, p_end jsonb default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.lead_first_call(public.current_staff_id(), now(), p_lead, p_answers, p_end)
$$;

-- ============================================================ 5. the Leads list: as before, then the answers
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
       l.decides_when, l.first_call_at
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- ============================================================ 6. grants: the public function for staff, every private one closed
revoke execute on function public.lead_first_call(uuid, jsonb, jsonb) from public, anon;
grant execute on function public.lead_first_call(uuid, jsonb, jsonb) to authenticated;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.loan_precheck(text, boolean, boolean, boolean) from public, anon, authenticated;
revoke execute on function private.lead_answers_fill() from public, anon, authenticated;
revoke execute on function private.lead_apply(uuid, timestamptz, jsonb) from public, anon, authenticated;
revoke execute on function private.first_call_words(uuid) from public, anon, authenticated;
revoke execute on function private.lead_first_call(uuid, timestamptz, uuid, jsonb, jsonb) from public, anon, authenticated;
