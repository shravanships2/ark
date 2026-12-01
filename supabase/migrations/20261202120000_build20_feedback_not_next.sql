-- Build 20 (docs/leads-visits-quotes.md, section 25): the feedback call after a visit is the office's call, never the
-- lead's next action. The lead's next step, the Leads list, and whoever gets a repeat enquiry or a reminder all skip
-- it, as the app does. The bodies are those of 20261114110000_leads_and_quotes.sql with that one condition added.

create or replace function private.lead_next_step(p_lead uuid) returns void
language sql security definer set search_path = public as $$
  update public.leads l set (next_step, next_step_at, next_step_owner) =
    (select t.title, t.due_at, t.owner_id from public.tasks t
      where t.lead_id = l.id and t.status = 'open' and t.kind <> 'visit_feedback'
      order by t.kind = 'site_check', t.due_at, t.id limit 1)
   where l.id = p_lead
$$;

create or replace function private.next_action_owner(p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce((select t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open' and t.owner_id is not null
                      and t.kind not in ('site_check', 'visit_feedback')
                    order by t.due_at, t.id limit 1), l.owner_id, l.telecaller_id)
    from public.leads l where l.id = p_lead
$$;

create or replace function private.lead_remind(p_by uuid, p_at timestamptz, p_lead uuid, p_note text default null)
returns public.timeline language plpgsql security definer set search_path = public as $$
declare
  v    public.leads%rowtype;
  t    public.tasks%rowtype;
  v_to uuid;
  v_id bigint;
  r    public.timeline%rowtype;
begin
  select * into v from public.leads where id = p_lead;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(p_by, p_lead) in ('full', 'watch'), 'not_allowed');
  perform private.need(v.status in ('open', 'later'), 'lead_closed');
  perform private.need(not exists (select 1 from public.timeline where lead_id = p_lead and kind = 'reminder' and by_staff = p_by
                                    and at > p_at - interval '1 hour'), 'reminded_recently');
  select * into t from public.tasks where lead_id = p_lead and status = 'open' and kind <> 'visit_feedback'
   order by kind = 'site_check', due_at, id limit 1;
  v_to := coalesce(t.owner_id, v.owner_id, v.telecaller_id);
  v_id := private.log_event(p_by, p_at, 'reminder', 'Reminder from ' || private.staff_name(p_by) || ' to ' || private.staff_name(v_to),
            p_lead => p_lead, p_note => p_note, p_ref_table => case when t.id is not null then 'tasks' end, p_ref_id => t.id,
            p_detail => jsonb_build_object('to', v_to, 'task_id', t.id));
  perform private.notify(p_by, v_to, 'reminder', 'Reminder: ' || v.name,
            coalesce(nullif(btrim(p_note), ''), coalesce(t.title || ', due ' || private.when_words(t.due_at, p_at), 'Give it a next action'))
            || ' (from ' || private.staff_name(p_by) || ')', 'leads', p_lead);
  select * into r from public.timeline where id = v_id;
  return r;
end $$;

create or replace function public.lead_summary(p_lead uuid)
returns table (next_task_id uuid, next_action text, next_kind text, next_reason text, next_is_late boolean, next_cadence text,
               next_cadence_step int, next_cadence_of int, next_tries int, enquiries int, last_source text,
               last_activity_at timestamptz, visit_id uuid, visit_at timestamptz, visit_status text, quote_no text,
               quote_valid_until date, access text)
language sql stable security definer set search_path = public as $$
  with a as (select coalesce(private.lead_access(public.current_staff_id(), p_lead),
                             case when private.can(public.current_staff_id(), 'view.all') then 'view' end) as access),
  n as (select t.* from public.tasks t where t.lead_id = p_lead and t.status = 'open' and t.kind <> 'visit_feedback'
         order by t.kind = 'site_check', t.due_at, t.id limit 1),
  b as (select s.* from public.survey_bookings s where s.lead_id = p_lead
         order by s.status in ('pencilled', 'confirmed', 'met') desc, s.visit_at desc limit 1),
  q as (select x.* from public.quotes x where x.lead_id = p_lead and x.status in ('sent', 'booked') order by x.version desc limit 1),
  e as (select count(*)::int as n,
               (select y.source from public.enquiries y where y.lead_id = p_lead order by y.created_at desc, y.id desc limit 1) as last
          from public.enquiries x where x.lead_id = p_lead)
  select case when ok then n.id end, case when ok then n.action end, case when ok then n.kind end, case when ok then n.reason end,
         case when ok then n.due_at < now() end, case when ok then n.cadence end, case when ok then n.cadence_step end,
         case when ok then n.cadence_of end, case when ok then coalesce(n.tries, 0) end, case when ok then e.n end,
         case when ok then e.last end, case when ok then private.last_activity(p_lead) end, case when ok then b.id end,
         case when ok then b.visit_at end, case when ok then b.status end, case when ok then q.quote_no end,
         case when ok then q.valid_until end, a.access
    from (select a.access, coalesce(a.access in ('full', 'watch', 'view'), false) as ok from a) a
    left join n on true left join b on true left join q on true left join e on true
$$;

create or replace function public.lead_more(p_lead uuid)
returns table (check_id uuid, check_at timestamptz, check_owner_name text, check_late boolean, next_owner_name text)
language sql stable security definer set search_path = public as $$
  with a as (select coalesce(private.lead_access(public.current_staff_id(), p_lead) in ('full', 'watch'), false)
                    or private.can(public.current_staff_id(), 'view.all') as ok),
  c as (select x.* from public.site_checks x where x.lead_id = p_lead and x.status = 'asked' order by x.check_at, x.id limit 1),
  n as (select t.* from public.tasks t where t.lead_id = p_lead and t.status = 'open' and t.kind <> 'visit_feedback'
         order by t.kind = 'site_check', t.due_at, t.id limit 1)
  select case when a.ok then c.id end, case when a.ok then c.check_at end,
         case when a.ok and c.id is not null then private.staff_name(c.installer_id) end,
         case when a.ok and c.id is not null then c.check_at < now() end,
         case when a.ok and n.id is not null then case when n.owner_id is null then 'Office queue' else private.staff_name(n.owner_id) end end
    from a left join c on true left join n on true
$$;

-- the leads with a feedback call open take their next step again
select private.lead_next_step(x.lead_id)
  from (select distinct t.lead_id from public.tasks t where t.kind = 'visit_feedback' and t.status = 'open' and t.lead_id is not null) x;
