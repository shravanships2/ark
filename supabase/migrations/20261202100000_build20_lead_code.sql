-- Build 20, request R89, note 151: "a proper lead code number ... with maybe alphabet and numbers, that are not hard,
-- and we can easily find by them too"; at 11:47 pm: "have code like agra or up or something like some one letter".
-- Every lead gets a code: two letters for the place and a running number, AG1042. The letters are a setting
-- (Settings, Sales: crm.lead_code_letters, AG for Agra); the number is one series for all leads, so the number alone
-- names one lead. Given when the lead is made, never changed, never given again. The leads there are today are
-- numbered in the order they came, from AG1001.

create sequence private.lead_code_seq start 1001;

alter table public.leads add column code text;

with o as (select id, row_number() over (order by created_at, id) as n from public.leads)
update public.leads l set code = 'AG' || (1000 + o.n)::text from o where o.id = l.id;

select setval('private.lead_code_seq', 1001 + (select count(*) from public.leads), false);

alter table public.leads alter column code set not null;
create unique index leads_code_key on public.leads (code);
-- the number alone is unique too: the letters can change in Settings, the series goes on
create unique index leads_code_number_key on public.leads ((substring(code from '[0-9]+$')));

create or replace function private.lead_code_letters() returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(upper(left(regexp_replace(coalesce((select value->>'lead_code_letters' from public.settings where key = 'crm'), ''),
                                                    '[^A-Za-z]', '', 'g'), 3)), ''), 'AG')
$$;

create or replace function private.lead_code_fill() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if new.code is null or btrim(new.code) = '' then
      new.code := private.lead_code_letters() || nextval('private.lead_code_seq')::text;
    end if;
  elsif new.code is distinct from old.code then
    new.code := old.code;   -- a code never changes
  end if;
  return new;
end $$;

create trigger leads_code before insert or update of code on public.leads
  for each row execute function private.lead_code_fill();

revoke execute on function private.lead_code_letters() from public, anon, authenticated;
revoke execute on function private.lead_code_fill() from public, anon, authenticated;

-- Settings, Sales: the letters, and the numbers of section 25 that come next in this build (the feedback call after
-- a visit and the cover calls; docs/leads-visits-quotes.md, section 25)
alter function private.setting_spec(text) rename to setting_spec_b18;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'crm' then private.setting_spec_b18(p_key) || $j${
      "lead_code_letters": {"t": "text", "max": 3, "required": true},
      "visit_feedback": {"t": "obj", "keys": {"on": {"t": "bool"}, "due_before": {"t": "time"}, "next_day_by": {"t": "time"},
        "tries": {"t": "int", "min": 1, "max": 6}, "try_days": {"t": "int", "min": 1, "max": 5},
        "concern_days": {"t": "int", "min": 1, "max": 10}}},
      "cover": {"t": "obj", "keys": {"per_day": {"t": "int", "min": 0, "max": 10}, "asked_open": {"t": "int", "min": 0, "max": 10}}}}$j$::jsonb
    else private.setting_spec_b18(p_key) end
$$;
revoke execute on function private.setting_spec_b18(text) from public, anon, authenticated;

update public.settings set value = value || '{"lead_code_letters": "AG",
  "visit_feedback": {"on": true, "due_before": "16:00", "next_day_by": "13:00", "tries": 3, "try_days": 2, "concern_days": 2},
  "cover": {"per_day": 3, "asked_open": 2}}'::jsonb
 where key = 'crm';

-- the lead list carries the code (added at the end, so the view keeps its columns)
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
       l.pin_source, l.pin_text, l.pin_set_by, l.pin_set_at, l.pin_confirmed_at,
       l.quote_file_no,
       l.code
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true
  left join lateral public.lead_visit_facts(l.id) vf on true;
