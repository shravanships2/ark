-- Build 16, part D1 (request R38): what the rating changes on Needs attention (docs/leads-visits-quotes.md,
-- section 2): a Hot lead nobody has touched for one working day shows there, in the name of whoever works it.
-- A touch is anything done towards the customer: a call (answered or not), a WhatsApp, a visit or a meeting.
-- The limit is crm.rating.hot_quiet_minutes, in office minutes (540 is one working day, as quote_late).
-- The order inside the queues (Hot first, Warm second, Cold last) is the app's; the follow-up days after a
-- quote by rating wait for Step 2, with the quotes.

-- ============================================================ 1. the limit, in Settings, Sales (crm.rating)
update public.settings
   set value = jsonb_set(value, '{rating,hot_quiet_minutes}', '540'::jsonb)
 where key = 'crm' and value ? 'rating' and not (value->'rating' ? 'hot_quiet_minutes');

create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365},
      "hot_quiet_minutes": {"t": "int", "min": 30, "max": 14400, "optional": true}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 2. the last contact with the customer
-- Not lead_last_touch (Build 15, the erasure's "anything a person did"): only what reached towards the
-- customer. The latest of: a call record on the lead (any result, logged or not) and a call, WhatsApp, visit,
-- survey or meeting on its timeline by a member of staff. Null when nobody ever reached out.
create function private.lead_last_contact(p_lead uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select greatest(
    (select max(c.started_at) from public.call_records c where c.lead_id = p_lead),
    (select max(t.at) from public.timeline t
      where t.lead_id = p_lead and t.by_staff is not null
        and t.kind in ('call', 'whatsapp', 'whatsapp_call', 'visit', 'survey', 'site_visit', 'office_visit', 'meeting')))
$$;

-- ============================================================ 3. Needs attention: as before, with hot_quiet
-- hot_quiet: an open lead rated Hot with no touch for crm.rating.hot_quiet_minutes of office time since its
-- last touch (or since it was made), in the name of whoever works it: the owner, else the telecaller. Its
-- due_at is when the limit passed; detail.touched_at the last touch.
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

-- ============================================================ 4. grants: every private function stays closed to staff
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.lead_last_contact(uuid) from public, anon, authenticated;
revoke execute on function private.needs_attention(uuid, uuid, timestamptz) from public, anon, authenticated;
