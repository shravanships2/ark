-- Build 16, part E1 (request R38): Progress in place of the stage line (docs/leads-visits-quotes.md,
-- section 3). Each fact stands alone: whether the customer was reached, whether the executive's visit is
-- done, the technical survey when one is asked, the quote, the booking. A quote sent before the visit says
-- so, and the visit keeps its own answer. The stage stays, as "the furthest point reached", with the words
-- Visit booked and Visit done.

-- ============================================================ 1. the stage words
update public.stage_names set label = 'Visit booked' where pipeline = 'lead' and key = 'survey_booked';
update public.stage_names set label = 'Visit done' where pipeline = 'lead' and key = 'survey_done';

-- ============================================================ 2. the visit's own answer
-- done: a visit met or done (or a survey recorded); booked: one pencilled or confirmed; not_there: the last
-- one the customer was not there for (couldnt_meet); not_booked otherwise. F1 adds the steps in between.
create or replace function private.lead_visit_state(p_lead uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when exists (select 1 from public.survey_bookings b where b.lead_id = p_lead and b.status in ('met', 'done'))
      or exists (select 1 from public.surveys s where s.lead_id = p_lead) then 'done'
    when exists (select 1 from public.survey_bookings b where b.lead_id = p_lead and b.status in ('pencilled', 'confirmed')) then 'booked'
    when (select b.status from public.survey_bookings b where b.lead_id = p_lead and b.status <> 'cancelled'
           order by b.visit_at desc limit 1) = 'couldnt_meet' then 'not_there'
    else 'not_booked' end
$$;

-- When the visit was done: the first survey recorded, else the first visit met or done.
create or replace function private.lead_visit_done_at(p_lead uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select coalesce((select min(s.done_at) from public.surveys s where s.lead_id = p_lead),
                  (select min(b.visit_at) from public.survey_bookings b where b.lead_id = p_lead and b.status in ('met', 'done')))
$$;

-- Whether the latest quote out (sent or booked) went before the visit was done (or with no visit done).
create or replace function private.lead_quote_before_visit(p_lead uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select q.sent_at < coalesce(private.lead_visit_done_at(p_lead), 'infinity'::timestamptz)
                     from public.quotes q where q.lead_id = p_lead and q.status in ('sent', 'booked') and q.sent_at is not null
                    order by q.version desc limit 1), false)
$$;

-- ============================================================ 3. Progress, one line per fact
-- Returns {contact, visit, survey (null unless a technical survey was asked), quote, booking}, each with its
-- state and the facts its line says:
--   contact: not_reached {tries} | connected {at, by}
--   visit: not_booked | booked {at, status, by} | done {at, by} | not_there {at, by}
--   survey: asked {at, by} | done {at, by, result}
--   quote: not_asked | to_make {by, due} | sent {no, amount, valid_until, at, before_visit}
--   booking: open {decides_by} | won {at}
-- For whoever may open the lead.
create or replace function public.lead_progress(p_lead uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  l      public.leads%rowtype;
  t      public.timeline%rowtype;
  b      public.survey_bookings%rowtype;
  c      public.site_checks%rowtype;
  q      public.quotes%rowtype;
  k      public.tasks%rowtype;
  v_vis  text := private.lead_visit_state(p_lead);
  v_cont jsonb;
  v_visj jsonb;
  v_surv jsonb;
  v_quot jsonb;
begin
  select * into l from public.leads where id = p_lead;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(me, p_lead) is not null, 'not_allowed');
  select * into t from public.timeline where lead_id = p_lead and kind in ('call', 'whatsapp_call') and result = 'talked' order by at limit 1;
  v_cont := case when t.id is not null
    then jsonb_build_object('state', 'connected', 'at', t.at, 'by', private.staff_name(t.by_staff))
    else jsonb_build_object('state', 'not_reached', 'tries',
           (select count(*) from public.timeline x where x.lead_id = p_lead and x.kind in ('call', 'whatsapp_call'))) end;
  if v_vis = 'booked' then
    select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed') order by visit_at limit 1;
    v_visj := jsonb_build_object('state', 'booked', 'at', b.visit_at, 'status', b.status, 'by', private.staff_name(b.executive_id));
  elsif v_vis = 'done' then
    select * into b from public.survey_bookings where lead_id = p_lead and status in ('met', 'done') order by visit_at limit 1;
    v_visj := jsonb_build_object('state', 'done', 'at', private.lead_visit_done_at(p_lead),
                'by', private.staff_name(coalesce(b.executive_id, (select s.done_by from public.surveys s where s.lead_id = p_lead order by s.done_at limit 1))));
  elsif v_vis = 'not_there' then
    select * into b from public.survey_bookings where lead_id = p_lead and status = 'couldnt_meet' order by visit_at desc limit 1;
    v_visj := jsonb_build_object('state', 'not_there', 'at', b.visit_at, 'by', private.staff_name(b.executive_id));
  else
    v_visj := jsonb_build_object('state', 'not_booked');
  end if;
  select * into c from public.site_checks where lead_id = p_lead and status <> 'cancelled' order by check_at desc limit 1;
  if c.id is not null then
    v_surv := jsonb_build_object('state', c.status, 'at', c.check_at, 'by', private.staff_name(c.installer_id), 'result', c.result);
  end if;
  select * into q from public.quotes where lead_id = p_lead and status in ('sent', 'booked') order by version desc limit 1;
  if q.id is not null then
    v_quot := jsonb_build_object('state', 'sent', 'no', q.quote_no, 'amount', q.price - q.discount, 'valid_until', q.valid_until,
                'at', q.sent_at, 'before_visit', private.lead_quote_before_visit(p_lead));
  else
    select * into k from public.tasks where lead_id = p_lead and kind = 'quote' and status = 'open' order by due_at limit 1;
    v_quot := case when k.id is not null then jsonb_build_object('state', 'to_make', 'by', private.staff_name(k.owner_id), 'due', k.due_at)
                   else jsonb_build_object('state', 'not_asked') end;
  end if;
  return jsonb_build_object('contact', v_cont, 'visit', v_visj, 'survey', v_surv, 'quote', v_quot,
           'booking', case when l.status = 'won' then jsonb_build_object('state', 'won', 'at', l.won_at)
                           else jsonb_build_object('state', 'open', 'decides_by', l.decides_by) end);
end $$;

-- ============================================================ 4. the Leads list: as before, then the visit's answer
-- The list runs as the person (security invoker), so it reads the two facts through a public function that
-- answers only for a lead the person may open.
create or replace function public.lead_visit_facts(p_lead uuid) returns table (visit_state text, quote_before_visit boolean)
language sql stable security definer set search_path = public as $$
  select private.lead_visit_state(p_lead), private.lead_quote_before_visit(p_lead)
   where private.lead_access(public.current_staff_id(), p_lead) is not null
$$;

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
       vf.visit_state, coalesce(vf.quote_before_visit, false) as quote_before_visit
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true
  left join lateral public.lead_visit_facts(l.id) vf on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- ============================================================ 5. grants
revoke execute on function public.lead_progress(uuid) from public, anon;
revoke execute on function public.lead_visit_facts(uuid) from public, anon;
grant execute on function public.lead_visit_facts(uuid) to authenticated;
grant execute on function public.lead_progress(uuid) to authenticated;
revoke execute on function private.lead_visit_state(uuid) from public, anon, authenticated;
revoke execute on function private.lead_visit_done_at(uuid) from public, anon, authenticated;
revoke execute on function private.lead_quote_before_visit(uuid) from public, anon, authenticated;
