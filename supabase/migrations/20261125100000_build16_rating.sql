-- Build 16, part D1 (request R38): the lead rating, Hot, Warm or Cold, from three questions: fit, timing and
-- contact (docs/leads-visits-quotes.md, section 2). The lead score (dots) stays filled for Build 15 phones.

-- ============================================================ 1. the columns
-- rating: hot, warm, cold, not_fit, or null for a lead nobody has talked to yet (New).
-- rating_why: {why: [...], risks: [...], ask: [...]}: the reasons in words, the risks shown but not counted,
--   and while the fit is not confirmed the keys still to ask (own_house, monthly_bill, decides_by).
-- last_talk_at: the last real conversation: a Connected call, a meeting, a WhatsApp reply.
alter table public.leads
  add column if not exists rating text check (rating in ('hot', 'warm', 'cold', 'not_fit')),
  add column if not exists rating_why jsonb not null default '{}'::jsonb,
  add column if not exists last_talk_at timestamptz;

-- ============================================================ 2. the numbers, in Settings, Sales (crm.rating)
update public.settings
   set value = value || jsonb_build_object('rating', jsonb_build_object(
         'bill_min', 2500, 'hot_decides_within_days', 15, 'hot_talk_within_days', 7,
         'cold_decides_after_days', 60, 'cold_no_answer_tries', 3, 'cold_quiet_days', 21))
 where key = 'crm' and not (value ? 'rating');

alter function private.setting_spec(text) rename to setting_spec_b15;

create function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 3. the refresh: the dots as before, then the rating
-- The rule, in this order: Not a fit; New (no conversation yet, no rating); Cold (decides after 60 days or
-- only asking, 3 unanswered tries in a row, or 21 days with no talk); Hot (fit confirmed, a talk in the last 7
-- days and at least one buying sign); Warm (everything else). Risks are shown under the rating, never counted.
-- It runs after every action that refreshes the lead, and every night (arka-lead-dots), so a lead nobody
-- spoke to turns from Hot to Warm and from Warm to Cold by itself.
create or replace function private.lead_refresh(p_lead uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  c          jsonb := coalesce(private.crm()->'dots', '{}');
  r          jsonb := coalesce(private.crm()->'rating', '{}');
  v_bill     numeric := coalesce((c->>'bill_min')::numeric, 2500);
  v_tries    int := coalesce((c->>'no_answer_tries')::int, 3);
  v_soon     int := coalesce((c->>'decides_within_days')::int, 30);
  v_late     int := coalesce((c->>'decides_after_days')::int, 60);
  r_bill     numeric := coalesce((r->>'bill_min')::numeric, 2500);
  r_hot_days int := coalesce((r->>'hot_decides_within_days')::int, 15);
  r_talk     int := coalesce((r->>'hot_talk_within_days')::int, 7);
  r_cold     int := coalesce((r->>'cold_decides_after_days')::int, 60);
  r_tries    int := coalesce((r->>'cold_no_answer_tries')::int, 3);
  r_quiet    int := coalesce((r->>'cold_quiet_days')::int, 21);
  v_today    date := private.local_day(now());
  l          public.leads%rowtype;
  v_survey   text;
  v_calls    text[];
  v_rcalls   text[];
  v_tags     text[];
  v_talked   timestamptz;
  v_talk     timestamptz;
  v_grey     boolean;
  v_visit    boolean;
  adds       text[] := '{}';
  takes      text[] := '{}';
  v_rating   text;
  why        text[] := '{}';
  risks      text[] := '{}';
  asks       text[] := '{}';
  signs      text[] := '{}';
begin
  select * into l from public.leads where id = p_lead;
  if not found then return; end if;
  select result into v_survey from public.surveys where lead_id = p_lead order by done_at desc limit 1;
  v_grey := l.status = 'not_a_fit' or l.fit is not distinct from 'not_a_fit' or l.own_house is false
            or v_survey is not distinct from 'not_feasible';
  select coalesce(array_agg(result order by at desc), '{}') into v_calls
    from (select result, at from public.timeline where lead_id = p_lead and kind = 'call' order by at desc limit v_tries) x;
  select max(at) into v_talked from public.timeline where lead_id = p_lead and kind = 'call' and result = 'talked';
  select coalesce(array_agg(distinct tg), '{}') into v_tags from public.timeline, unnest(tags) tg where lead_id = p_lead;

  -- the dots, as in Build 14 and 15
  if not v_grey then
    if l.own_house then adds := adds || 'Own house'::text; end if;
    if l.monthly_bill >= v_bill then adds := adds || ('Bill of ₹' || to_char(v_bill, 'FM999,999') || ' a month or more'); end if;
    if l.decides_by <= v_today + v_soon then adds := adds || ('Decides within ' || v_soon || ' days'); end if;
    if v_calls[1] = 'talked' then adds := adds || 'Answered the last call'::text; end if;
    if 'replied_whatsapp' = any (v_tags) then adds := adds || 'Replied on WhatsApp'::text; end if;
    if 'asked_quote_or_visit' = any (v_tags) then adds := adds || 'Asked for the quote or the visit'::text; end if;
    if l.source = 'referral' or l.referrer_customer_id is not null or l.referrer_name is not null then
      adds := adds || 'Came by referral'::text;
    end if;
    if v_survey in ('feasible', 'feasible_with_fixes') then adds := adds || 'Roof feasible'::text; end if;
    if l.temperature = 'hot' and v_survey is not null then adds := adds || 'Marked Hot after the visit'::text; end if;

    if (cardinality(v_calls) >= v_tries and v_calls <@ array['no_answer', 'busy', 'switched_off'])
       or exists (select 1 from public.timeline where lead_id = p_lead and 'not_answering' = any (tags)
                   and at > coalesce(v_talked, '-infinity')) then
      takes := takes || ('No answer on ' || v_tries || ' tries in a row');
    end if;
    if 'price' = any (v_tags) then takes := takes || 'Said the price is too high'::text; end if;
    if 'comparing' = any (v_tags) then takes := takes || 'Comparing 3 vendors'::text; end if;
    if l.pay_way = 'bank_loan' and not l.loan_precheck_done then takes := takes || 'Wants a loan, pre-check not done'::text; end if;
    if l.decides_by >= v_today + v_late then takes := takes || ('Decides after ' || v_late || ' days or more'); end if;
  end if;

  -- the rating (Build 16)
  select max(at) into v_talk from public.timeline
   where lead_id = p_lead
     and ((kind = 'call' and result = 'talked') or (kind in ('visit', 'survey') and result = 'met') or 'replied_whatsapp' = any (tags));
  select coalesce(array_agg(result order by at desc), '{}') into v_rcalls
    from (select result, at from public.timeline where lead_id = p_lead and kind = 'call' order by at desc limit r_tries) x;
  v_visit := exists (select 1 from public.survey_bookings b where b.lead_id = p_lead and b.status in ('pencilled', 'confirmed', 'met', 'done'));

  if v_grey or l.status = 'disqualified' then
    v_rating := 'not_fit';
  elsif v_talk is not null then
    if 'price' = any (v_tags) then risks := risks || 'Said the price is too high'::text; end if;
    if 'comparing' = any (v_tags) then risks := risks || 'Comparing other installers'::text; end if;
    if l.pay_way = 'bank_loan' and not coalesce(l.loan_precheck_done, false) then risks := risks || 'Wants a loan, pre-check not done'::text; end if;
    if 'decider_absent' = any (v_tags) then risks := risks || 'The one who decides was not there'::text; end if;
    if l.own_house is null then asks := asks || 'own_house'::text; end if;
    if l.monthly_bill is null then asks := asks || 'monthly_bill'::text; end if;
    if l.decides_by is null then asks := asks || 'decides_by'::text; end if;

    if l.decides_by >= v_today + r_cold or 'only_asking' = any (v_tags) then
      v_rating := 'cold';
      why := why || (case when 'only_asking' = any (v_tags) then 'Only asking' else 'Decides after ' || r_cold || ' days' end);
    elsif cardinality(v_rcalls) >= r_tries and v_rcalls <@ array['no_answer', 'busy', 'switched_off'] then
      v_rating := 'cold';
      why := why || ('No answer on ' || r_tries || ' tries in a row');
    elsif v_talk < now() - make_interval(days => r_quiet) then
      v_rating := 'cold';
      why := why || ('No talk for ' || r_quiet || ' days');
    else
      if l.decides_by <= v_today + r_hot_days then signs := signs || ('Decides by ' || to_char(l.decides_by, 'FMDD Mon')); end if;
      if 'asked_quote_or_visit' = any (v_tags) then signs := signs || 'Asked for the visit or the quote'::text; end if;
      if v_visit then signs := signs || 'A visit is booked or done'::text; end if;
      if l.temperature = 'hot' then signs := signs || 'Ready to book'::text; end if;
      if l.own_house is true and l.monthly_bill >= r_bill and v_talk >= now() - make_interval(days => r_talk)
         and cardinality(signs) > 0 then
        v_rating := 'hot';
      else
        v_rating := 'warm';
      end if;
      if l.own_house then why := why || 'Own house'::text; end if;
      if l.monthly_bill is not null then why := why || ('Bill ₹' || to_char(l.monthly_bill, 'FM9,99,999') || ' a month'); end if;
      why := why || signs;
    end if;
  end if;

  update public.leads set
    dots = case when v_grey then 0 else greatest(0, least(5, cardinality(adds) - cardinality(takes))) end,
    dots_why = jsonb_build_object('adds', to_jsonb(adds), 'takes', to_jsonb(takes), 'grey', v_grey),
    rating = v_rating,
    rating_why = jsonb_build_object('why', to_jsonb(why), 'risks', to_jsonb(risks), 'ask', to_jsonb(asks)),
    last_talk_at = v_talk
  where id = p_lead;
end $$;

-- ============================================================ 4. the Leads list: the same columns, then the rating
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
       l.rating, l.rating_why, l.last_talk_at
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- ============================================================ 5. every open lead gets its rating now
select private.leads_refresh_all();

-- ============================================================ 6. grants: every private function stays closed to staff
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname = any (array['setting_spec', 'setting_spec_b15', 'lead_refresh'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
