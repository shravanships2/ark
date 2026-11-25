-- Build 16, part F1, the rest (request R39): the visit across the day (docs/leads-visits-quotes.md,
-- sections 4 and 11). A move of a visit says who asked for it, counted apart, and two moves by the customer
-- show as a risk on the lead. The call before leaving closes itself once the visit is confirmed or the trip
-- starts. A meeting left open closes at 8:30 pm as "No result given" and shows in Needs attention until its
-- result is given. The visit bar and one row per visit in My Day are in the app.

-- ============================================================ 1. a meeting closed by Arka
-- left_open: the meeting was never ended; Arka closed it at 8:30 pm with no result given.
alter table public.survey_bookings add column if not exists left_open boolean not null default false;

-- ============================================================ 2. the call before leaving follows the visit
create or replace function private.visit_tasks_follow() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  t record;
begin
  if (new.confirm_result in ('confirmed', 'go_anyway') and new.confirm_result is distinct from old.confirm_result)
     or (new.left_at is not null and old.left_at is null) then
    for t in select id from public.tasks where ref_id = new.id and kind = 'call_before_visit' and status = 'open' loop
      perform private.task_close(public.current_staff_id(), now(), t.id, 'done',
                                 case when new.left_at is not null and old.left_at is null then 'Left for the visit'
                                      when new.confirm_result = 'go_anyway' then 'No answer, went anyway'
                                      else 'Confirmed on the call' end);
    end loop;
  end if;
  return new;
end $$;

drop trigger if exists survey_bookings_tasks_follow on public.survey_bookings;
create trigger survey_bookings_tasks_follow after update of confirm_result, left_at on public.survey_bookings
  for each row execute function private.visit_tasks_follow();

-- ============================================================ 3. a move says who asked for it
-- p_by: customer (the default) or us. Rights as survey_move.
create or replace function public.visit_move(p_booking uuid, p_day date, p_slot text, p_time time default null,
  p_executive uuid default null, p_reason text default null, p_by text default 'customer') returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  b public.survey_bookings%rowtype;
begin
  perform private.need(p_by in ('customer', 'us'), 'invalid_value');
  b := private.survey_move(public.current_staff_id(), now(), p_booking, p_day, p_slot, p_time, p_executive,
         coalesce(nullif(btrim(p_reason), ''), case when p_by = 'customer' then 'The customer asked for another time' end));
  update public.survey_bookings
     set moves_by_customer = moves_by_customer + case when p_by = 'customer' then 1 else 0 end,
         moves_by_us = moves_by_us + case when p_by = 'us' then 1 else 0 end,
         confirm_result = case when p_by = 'customer' then 'other_time' else confirm_result end,
         updated_at = now()
   where id = b.id returning * into b;
  perform private.lead_refresh(b.lead_id);
  return b;
end $$;

-- ============================================================ 4. 8:30 pm: a meeting left open closes
create or replace function private.visits_close_open(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  r record;
  n int := 0;
begin
  for r in select id, lead_id from public.survey_bookings
            where meeting_started_at is not null and meeting_ended_at is null and status in ('pencilled', 'confirmed')
              and meeting_started_at <= p_at loop
    update public.survey_bookings set meeting_ended_at = p_at, status = 'met', left_open = true,
           outcome_note = coalesce(outcome_note, 'No result given'), updated_at = now()
     where id = r.id;
    perform private.log_event(null, p_at, 'survey', 'Meeting left open: closed at 8:30 pm, no result given', p_lead => r.lead_id,
              p_result => 'met', p_ref_table => 'survey_bookings', p_ref_id => r.id);
    perform private.lead_refresh(r.lead_id);
    n := n + 1;
  end loop;
  return n;
end $$;

do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('arka-visits-close', '0 15 * * *', 'select private.visits_close_open()');   -- 8:30 pm IST
  end if;
end
$do$;

-- ============================================================ 5. the rating: two moves by the customer are a risk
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
    if (select coalesce(sum(b.moves_by_customer), 0) from public.survey_bookings b where b.lead_id = p_lead) >= 2 then
      risks := risks || 'Moved the visit 2 times'::text;
    end if;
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

-- ============================================================ 6. Needs attention: a meeting left open with no result
create or replace function private.needs_attention(p_viewer uuid, p_staff uuid, p_at timestamptz)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language sql stable security definer set search_path = public as $$
  with sla as (
    select coalesce((private.crm()->'sla'->>'first_call_minutes')::int, 30) as first_call,
           coalesce((private.crm()->'sla'->>'attempt_overdue_minutes')::int, 120) as overdue,
           coalesce((private.crm()->'sla'->>'outcome_missing_minutes')::int, 30) as outcome,
           coalesce((private.crm()->'sla'->>'quote_late_minutes')::int, 540) as quote_late,
           coalesce((private.crm()->'sla'->>'check_late_minutes')::int, 540) as check_late,
           coalesce((private.crm()->'rating'->>'hot_quiet_minutes')::int, 540) as hot_quiet),
  items as (
    select 'first_call_late'::text as kind, t.lead_id, l.name as lead_name, t.id as task_id, null::uuid as call_id, t.owner_id,
           t.due_at, jsonb_build_object('words', t.title) as detail
      from public.tasks t join public.leads l on l.id = t.lead_id, sla
     where t.status = 'open' and t.kind = 'first_call' and l.status = 'open'
       and p_at > private.office_due(t.created_at, sla.first_call)
    union all
    select 'attempt_overdue', t.lead_id, l.name, t.id, null, t.owner_id, t.due_at,
           jsonb_build_object('words', t.title || coalesce(' (' || t.reason || ')', ''))
      from public.tasks t join public.leads l on l.id = t.lead_id, sla
     where t.status = 'open' and t.kind in ('understand_call', 'follow_up', 'call_back', 'whatsapp', 'find_number')
       and l.status in ('open', 'later') and t.due_at + make_interval(mins => sla.overdue) < p_at
    union all
    select 'outcome_missing', c.lead_id, l.name, c.task_id, c.id, c.staff_id, c.started_at + make_interval(secs => c.seconds),
           jsonb_build_object('words', 'Spoke ' || private.talk_time(c.seconds) || ', no outcome yet')
      from public.call_records c join public.leads l on l.id = c.lead_id, sla
     where c.status = 'to_log' and c.conversation_id is null
       and c.started_at + make_interval(secs => c.seconds) + make_interval(mins => sla.outcome) < p_at
    union all
    select 'survey_unassigned', b.lead_id, l.name,
           (select x.id from public.tasks x where x.ref_id = b.id and x.kind = 'assign_visit' and x.status = 'open' limit 1),
           null, b.booked_by, b.assign_by,
           jsonb_build_object('words', 'Visit ' || private.visit_when(b) || ', no executive yet')
      from public.survey_bookings b join public.leads l on l.id = b.lead_id
     where b.executive_id is null and b.status in ('pencilled', 'confirmed') and b.assign_by < p_at and l.status in ('open', 'later')
    union all
    select 'quote_late', t.lead_id, l.name, t.id, null, t.owner_id, t.due_at, jsonb_build_object('words', t.title)
      from public.tasks t join public.leads l on l.id = t.lead_id, sla
     where t.status = 'open' and t.kind = 'quote' and l.status in ('open', 'later')
       and private.office_add(t.due_at, sla.quote_late) < p_at
    union all
    select 'check_late', c.lead_id, l.name,
           (select x.id from public.tasks x where x.ref_id = c.id and x.kind = 'site_check' and x.status = 'open' limit 1),
           null, c.installer_id, c.check_at,
           jsonb_build_object('words', 'Technical check, due ' || private.day_words(private.local_day(c.check_at)) || ' at '
                                       || private.clock(c.check_at))
      from public.site_checks c join public.leads l on l.id = c.lead_id, sla
     where c.status = 'asked' and l.status in ('open', 'later') and private.office_add(c.check_at, sla.check_late) < p_at
    union all
    select 'no_next_action', l.id, l.name, null, null, coalesce(l.owner_id, l.telecaller_id),
           coalesce((select max(x.done_at) from public.tasks x where x.lead_id = l.id), l.updated_at),
           jsonb_build_object('words', 'No next action')
      from public.leads l
     where l.status = 'open' and not exists (select 1 from public.tasks x where x.lead_id = l.id and x.status = 'open')
    union all
    select 'hot_quiet', h.id, h.name, null, null, h.worker, private.office_add(h.touched, sla.hot_quiet),
           jsonb_build_object('words', 'Hot, no touch since ' || private.day_words(private.local_day(h.touched)) || ' at '
                                       || private.clock(h.touched), 'touched_at', h.touched)
      from (select l.id, l.name, coalesce(l.owner_id, l.telecaller_id) as worker,
                   coalesce(private.lead_last_contact(l.id), l.created_at) as touched
              from public.leads l
             where l.status = 'open' and l.rating = 'hot') h, sla
     where private.office_add(h.touched, sla.hot_quiet) < p_at
    union all
    select 'visit_no_result', b.lead_id, l.name,
           (select x.id from public.tasks x where x.ref_id = b.id and x.kind = 'visit' and x.status = 'open' limit 1),
           null, b.executive_id, b.meeting_ended_at,
           jsonb_build_object('words', 'Meeting of ' || private.day_words(private.local_day(b.meeting_started_at))
                                       || ' left open, no result given', 'booking_id', b.id)
      from public.survey_bookings b join public.leads l on l.id = b.lead_id
     where b.left_open and l.status in ('open', 'later')
       and not exists (select 1 from public.surveys s where s.booking_id = b.id)
    union all
    select 'unlogged_calls', null, null, null, null, c.staff_id, null, jsonb_build_object('count', count(*)::int)
      from public.call_records c
     where c.status = 'unlogged' and c.conversation_id is null and private.local_day(c.started_at) = private.local_day(p_at)
     group by c.staff_id)
  select i.kind, i.lead_id, i.lead_name, i.task_id, i.call_id, i.owner_id,
         case when i.owner_id is null then 'Office queue' else private.staff_name(i.owner_id) end,
         i.due_at, greatest(0, floor(extract(epoch from (p_at - coalesce(i.due_at, p_at))) / 60))::int, i.detail
    from items i
   where (p_staff is null or i.owner_id = p_staff)
     and (private.can(p_viewer, 'leads.all') or private.can(p_viewer, 'view.all')
          or i.owner_id = p_viewer
          or (i.owner_id is not null and private.can(p_viewer, 'leads.watch') and private.works_leads(i.owner_id))
          or (i.kind = 'check_late' and private.can(p_viewer, 'leads.watch')
              and exists (select 1 from public.leads x where x.id = i.lead_id and private.works_leads(coalesce(x.owner_id, x.telecaller_id)))))
   order by i.kind, i.due_at nulls last, i.lead_name
$$;

-- ============================================================ 7. grants
revoke execute on function public.visit_move(uuid, date, text, time, uuid, text, text) from public, anon;
grant execute on function public.visit_move(uuid, date, text, time, uuid, text, text) to authenticated;
revoke execute on function private.visit_tasks_follow() from public, anon, authenticated;
revoke execute on function private.visits_close_open(timestamptz) from public, anon, authenticated;
revoke execute on function private.lead_refresh(uuid) from public, anon, authenticated;
revoke execute on function private.needs_attention(uuid, uuid, timestamptz) from public, anon, authenticated;
