-- Build 19 (request R72): the next action, redesigned (docs/leads-visits-quotes.md, sections 23 and 24).
-- Arka plans, people report: the plan decides the type of the next step, the person decides when within the limits,
-- and anything else is a move, and counted. A call shorter than the minimum talk time is a try, never Connected; a
-- site visit is a talk only through the visit flow; an office visit only when the person was checked in at the
-- office that day; a typed talk (a WhatsApp call, the customer's WhatsApp) sets the customer's day but cannot close
-- the lead. A replacement keeps the day the old follow-up was due. Hand back to Anjali (Take it, or Try once) takes
-- the place of Help; the rescue help requests of Build 18 give way to her list "Late with the team" (a notice once
-- a day, no help requests). Old phones keep working: every signature stays, the new function is new.

-- ============================================================ 1. the numbers: the minimum talk time (Settings, Sales)
-- It is already in Settings since Build 14 (crm.calls.min_talk_seconds, 20 seconds); the rules read it from there.
-- The rules with their defaults, the minimum talk time among them (from crm.calls).
create or replace function private.fu() returns jsonb
language sql stable security definer set search_path = public as $$
  select '{"on": true, "customer_window_hours": 24, "customer_max_days": 30, "typed_back_hours": 24, "conversation_days": 7,
           "rescue_after_days": 2, "spot_checks_per_week": 2, "collect_booking_days": 3, "customer_asks_risk": 3}'::jsonb
         || coalesce(private.crm()->'follow_ups', '{}'::jsonb)
         || jsonb_build_object('min_talk_seconds', coalesce((private.crm()->'calls'->>'min_talk_seconds')::int, 20))
$$;

-- ============================================================ 2. what counts as a talk
-- Checked in at the office that day (inside the office radius, not away).
create or replace function private.at_office(p_staff uuid, p_day date) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.attendance_days a
                  where a.staff_id = p_staff and a.day = p_day and a.check_in_at is not null and not a.away)
$$;

-- A talk with the customer since p_since, the kind that lets the customer set a day: a Connected call (from the
-- call log, or typed), the visit met through the visit flow, an office visit while checked in at the office, the
-- customer's WhatsApp, or a call in the call log at least the minimum talk time. A typed site visit is a note.
create or replace function private.spoke_since(p_lead uuid, p_since timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.timeline x
                  where x.lead_id = p_lead and x.at >= p_since
                    and ((x.kind = 'call' and x.result in ('talked', 'call_back'))
                         or (x.kind in ('visit', 'survey') and x.result = 'met')
                         or (x.kind = 'office_visit' and coalesce(x.detail->>'checked_in', 'false') = 'true')
                         or (x.kind = 'whatsapp' and (x.detail->>'from' = 'customer' or 'replied_whatsapp' = any (x.tags)))))
      or exists (select 1 from public.call_records c
                  where c.lead_id = p_lead and c.direction in ('incoming', 'outgoing') and c.started_at >= p_since
                    and c.seconds >= coalesce((private.fu()->>'min_talk_seconds')::int, 20))
$$;

-- A talk Arka saw, the kind that lets the lead close (Not now, Lost): a Connected call from the call log, the visit
-- met through the visit flow, an office visit while checked in at the office, or a call in the call log at least
-- the minimum talk time. Typed talks are counted, and spot checked, but do not close a lead.
create or replace function private.spoke_proven_since(p_lead uuid, p_since timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.timeline x
                  where x.lead_id = p_lead and x.at >= p_since
                    and ((x.kind = 'call' and x.result in ('talked', 'call_back') and x.verified is true)
                         or (x.kind in ('visit', 'survey') and x.result = 'met')
                         or (x.kind = 'office_visit' and coalesce(x.detail->>'checked_in', 'false') = 'true')))
      or exists (select 1 from public.call_records c
                  where c.lead_id = p_lead and c.direction in ('incoming', 'outgoing') and c.started_at >= p_since
                    and c.seconds >= coalesce((private.fu()->>'min_talk_seconds')::int, 20))
$$;

-- ============================================================ 3. logging an outcome: the plan decides the next step
-- Before the log of Build 18:
--   a call from the call log shorter than the minimum talk time cannot be Connected (too_short);
--   an office visit is a talk only when the person was checked in at the office that day (marked on the line);
--   a typed site visit is not a talk;
--   Not now and Lost need a talk Arka saw in the last 7 days, unless the plan proposed the close (typed talks do not
--   close a lead);
--   past the next working day the day comes from the plan or from the customer after a talk;
--   the type of the next step is the plan's, or after a talk a call, an office meeting, the quote or Collect the
--   booking; a WhatsApp is never a next action unless the plan says so; anyone else needs leads.all (plan_decides);
--   a next action that replaces a follow-up without an outcome Arka saw (a note, our WhatsApp) keeps the day the old
--   one was due and is a move by us: once, to the next working day.
alter function private.lead_log(uuid, timestamptz, uuid, text, text, text, text[], jsonb, jsonb, uuid, uuid, boolean)
  rename to lead_log_b18;
create function private.lead_log(p_by uuid, p_at timestamptz, p_lead uuid, p_kind text, p_result text default null,
  p_note text default null, p_tags text[] default '{}', p_details jsonb default '{}', p_next jsonb default null,
  p_task uuid default null, p_call uuid default null, p_need_next boolean default true) returns public.timeline
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  d       jsonb := coalesce(p_details, '{}');
  v_tags  text[] := coalesce(p_tags, '{}');
  v_call  boolean := p_kind in ('call', 'whatsapp_call');
  v_said  text;
  v_type  text;
  v_close text;
  v_next  timestamptz;
  v_secs  int;
  v_head  uuid;
  v_office boolean := false;
  v_conv  boolean;
  v_proof boolean;
  v_prop  jsonb;
  v_pclose jsonb;
  t       public.tasks%rowtype;
  v_carry boolean := false;
  v_due   timestamptz;
  v_new   uuid;
  r       public.timeline%rowtype;
begin
  -- with the rules off, and for a typed No answer (Build 18 keeps it as a note), the log of Build 18
  if not private.fu_on() or (v_call and p_call is null and p_result in ('no_answer', 'busy', 'switched_off')) then
    return private.lead_log_b18(p_by, p_at, p_lead, p_kind, p_result, p_note, p_tags, p_details, p_next, p_task, p_call, p_need_next);
  end if;
  if jsonb_typeof(d) = 'object' and jsonb_typeof(d->'said') = 'string' then v_said := d->>'said'; end if;
  if jsonb_typeof(p_next) = 'object' then
    v_type := p_next->>'type';
    v_close := p_next->>'close';
  end if;

  -- a call from the call log shorter than the minimum talk time is a try: never Connected; a call back asked in a
  -- few seconds is kept, but it is not a talk
  if p_call is not null and p_result in ('talked', 'call_back') then
    select coalesce(c.conversation_id, c.id) into v_head from public.call_records c where c.id = p_call;
    select c.seconds + coalesce((select sum(g.seconds) from public.call_records g where g.conversation_id = c.id), 0)
      into v_secs from public.call_records c where c.id = v_head;
    perform private.need(p_result = 'call_back' or coalesce(v_secs, 0) >= (f->>'min_talk_seconds')::int, 'too_short');
  end if;

  if p_kind = 'office_visit' then v_office := private.at_office(p_by, private.local_day(p_at)); end if;
  v_conv := coalesce(v_call and p_result in ('talked', 'call_back')
                     and (p_call is null or coalesce(v_secs, 0) >= (f->>'min_talk_seconds')::int), false)
            or (p_kind = 'office_visit' and v_office)
            or coalesce(p_kind = 'whatsapp' and (d->>'from' = 'customer' or 'replied_whatsapp' = any (v_tags)), false);
  v_proof := coalesce(p_call is not null and p_result in ('talked', 'call_back') and v_secs >= (f->>'min_talk_seconds')::int, false)
             or (p_kind = 'office_visit' and v_office);

  -- Not now and Lost: a talk Arka saw, or the plan's own close (worked out without what was typed)
  if v_close in ('nurture', 'lost') and not v_proof
     and not private.spoke_proven_since(p_lead, p_at - make_interval(days => (f->>'conversation_days')::int)) then
    v_pclose := private.proposal_for(p_by, p_at, p_lead, case when p_call is not null then p_result end, p_task,
                                     case when p_call is not null then v_said end);
    perform private.need(v_pclose ? 'close', 'talk_first');
  end if;

  -- past the next working day: the day the plan proposed, or the customer's after a talk
  if v_type in ('call', 'whatsapp', 'office_meeting', 'collect_booking') and jsonb_typeof(p_next->'at') = 'string' then
    v_next := private.as_moment(p_next->>'at');
    if v_next is not null and v_next > p_at and v_next >= private.next_working_day_end(p_at) and not v_conv
       and not private.spoke_since(p_lead, p_at - make_interval(hours => (f->>'customer_window_hours')::int)) then
      v_prop := private.proposal_for(p_by, p_at, p_lead, case when v_call then p_result end, p_task, v_said);
      perform private.need(coalesce(p_next->>'proposed', 'false') = 'true' and jsonb_typeof(v_prop->'at') = 'string'
                           and v_next <= (v_prop->>'at')::timestamptz + interval '1 hour', 'talk_first');
    end if;
  end if;

  -- the type of the next step is the plan's
  if v_type is not null and not private.can(p_by, 'leads.all') then
    v_prop := coalesce(v_prop, private.proposal_for(p_by, p_at, p_lead, case when v_call then p_result end, p_task, v_said));
    if v_prop ? 'type' and v_type is distinct from v_prop->>'type' then
      perform private.need(v_conv and v_type in ('call', 'office_meeting', 'quote', 'collect_booking'), 'plan_decides');
    end if;
  end if;

  -- a replacement without an outcome Arka saw keeps the old day and is a move by us, once
  if v_type is not null and p_task is not null and p_call is null and not v_conv then
    select * into t from public.tasks x
     where x.id = p_task and x.lead_id = p_lead and x.status = 'open'
       and x.kind = any (private.follow_up_kinds() || array['collect_booking']);
    if found and not (p_kind = 'whatsapp' and t.kind = 'whatsapp') then
      perform private.need(t.moved_by_us = 0, 'moved_already');
      perform private.need(v_next is null or v_next < private.next_working_day_end(p_at), 'too_far');
      v_carry := true;
      v_due := private.task_due_day(t.due_at, t.due_first);
    end if;
  end if;

  r := private.lead_log_b18(p_by, p_at, p_lead, p_kind, p_result, p_note, p_tags, p_details, p_next, p_task, p_call, p_need_next);

  -- the office visit: was the person at the office (a talk), or typed from elsewhere (a note)
  if p_kind = 'office_visit' then
    update public.timeline set detail = coalesce(detail, '{}'::jsonb) || jsonb_build_object('checked_in', v_office)
     where id = r.id returning * into r;
  elsif p_kind = 'site_visit' then
    update public.timeline set detail = coalesce(detail, '{}'::jsonb) || jsonb_build_object('typed', true)
     where id = r.id returning * into r;
  end if;

  if v_carry then
    select x.id into v_new from public.tasks x
     where x.lead_id = p_lead and x.status = 'open' and x.id <> t.id and x.created_at = p_at
       and x.kind = any (private.follow_up_kinds() || array['collect_booking', 'meeting'])
     order by x.due_at desc, x.id limit 1;
    if v_new is not null then
      update public.tasks set due_first = least(v_due, due_at), moved_by_us = t.moved_by_us + 1, moved = t.moved + 1
       where id = v_new;
      perform private.log_event(p_by, p_at, 'next_action', 'Next action moved by ' || private.staff_name(p_by)
                || ' (my day is full): keeps its day, ' || private.day_words(private.local_day(v_due)) || ', ' || private.clock(v_due),
                p_lead => p_lead, p_ref_table => 'tasks', p_ref_id => v_new,
                p_detail => jsonb_build_object('task_id', v_new, 'from', t.due_at, 'kind', 'mine', 'reason', 'Replaced',
                                               'due_first', least(v_due, (select due_at from public.tasks where id = v_new)),
                                               'replaces', t.id));
    end if;
  end if;
  return r;
end $$;

-- ============================================================ 4. closing: a talk Arka saw (typed talks do not close)
create or replace function private.lead_close(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_facts jsonb default '{}',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and (private.crm()->'close_reasons'->p_reason->>'group') in ('price', 'competitor', 'timing', 'interest', 'finance')
     and private.lead_access(p_by, p_lead) = 'full' then
    perform private.need(private.spoke_proven_since(p_lead, p_at - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_close_b16(p_by, p_at, p_lead, p_reason, p_facts, p_note);
end $$;

create or replace function public.lead_mark_later(p_lead uuid, p_until date, p_reason text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and private.lead_access(public.current_staff_id(), p_lead) = 'full' then
    perform private.need(private.spoke_proven_since(p_lead, now() - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_mark_later(public.current_staff_id(), now(), p_lead, p_until, p_reason);
end $$;

create or replace function public.lead_mark_lost(p_lead uuid, p_reason text, p_note text default null, p_competitor text default null,
  p_competitor_price numeric default null, p_not_a_fit boolean default false) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and not coalesce(p_not_a_fit, false) and private.lead_access(public.current_staff_id(), p_lead) = 'full' then
    perform private.need(private.spoke_proven_since(p_lead, now() - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_mark_lost(public.current_staff_id(), now(), p_lead, p_reason, p_note, p_competitor, p_competitor_price,
                                p_not_a_fit);
end $$;

-- ============================================================ 5. Hand back to Anjali (in place of Help)
-- Take it: the lead is hers at once, with a call on her day and the reason; his follow-ups on it close. Try once:
-- she makes one round of calls (a help request asking it) and the lead stays his; his follow-ups wait on her, and
-- what she gets comes back to him as his next step. To the lead's telecaller, else the one who watches the sales
-- team, else the CEO; never to yourself. Counted on the scorecard.
alter table public.help_requests drop constraint if exists help_requests_asks_check;
alter table public.help_requests add constraint help_requests_asks_check check (asks <@ array['try_office_number',
  'remind_take_call', 'find_visit_time', 'check_interest', 'other', 'try_once']);

create or replace function private.hand_back_word(p text) returns text
language sql immutable as $$
  select case p when 'cant_reach' then 'can''t reach them' when 'wants_other' then 'the customer wants someone else'
                when 'language' then 'language' when 'too_far' then 'too far' when 'too_busy' then 'too busy' end
$$;

create or replace function private.hand_back_to(p_by uuid, p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select case when x.v is distinct from p_by then x.v when private.ceo() is distinct from p_by then private.ceo() end
    from (select coalesce((select l.telecaller_id from public.leads l join public.staff s on s.id = l.telecaller_id and s.active
                            where l.id = p_lead),
                          (select s.id from public.staff s where s.active and s.id <> p_by and private.can(s.id, 'leads.watch')
                            order by s.name, s.id limit 1),
                          private.ceo()) as v) x
$$;

create or replace function private.lead_hand_back(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_how text default 'take',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  l      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_to   uuid;
  v_why  text;
  v_line text;
  h      public.help_requests%rowtype;
begin
  perform private.need(l.status in ('open', 'later'), 'lead_closed');
  perform private.need(p_how in ('take', 'try'), 'invalid_value');
  perform private.need(p_reason in ('cant_reach', 'wants_other', 'language', 'too_far', 'too_busy', 'other'), 'invalid_value');
  perform private.need(p_reason <> 'other' or v_note is not null, 'reason_required');
  perform private.need(l.owner_id = p_by
                       or exists (select 1 from public.tasks x where x.lead_id = p_lead and x.status = 'open' and x.owner_id = p_by
                                     and x.kind = any (private.follow_up_kinds() || array['collect_booking', 'meeting'])),
                       'not_allowed');
  v_to := private.hand_back_to(p_by, p_lead);
  perform private.need(v_to is not null, 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = v_to and active), 'not_staff');
  v_why := case when p_reason = 'other' then v_note else private.hand_back_word(p_reason) || coalesce(': ' || v_note, '') end;
  v_line := 'Handed back to ' || private.staff_name(v_to) || ' by ' || private.staff_name(p_by) || ': ' || v_why
            || case when p_how = 'take' then ' (take it)' else ' (try once)' end;
  if p_how = 'take' then
    perform private.tasks_cancel(p_by, p_at, 'Handed back to ' || private.staff_name(v_to), p_lead => p_lead,
              p_kinds => private.follow_up_kinds() || array['collect_booking', 'meeting']);
    perform private.lead_assign(p_by, p_at, p_lead, v_to, null, 'Handed back: ' || v_why);
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || l.name, private.office_time(p_at + interval '10 minutes'), v_to,
              p_lead => p_lead, p_reason => 'Handed back by ' || private.staff_name(p_by) || ': ' || v_why);
    perform private.notify(p_by, v_to, 'lead_moved', 'Handed back: ' || l.name, private.staff_name(p_by) || ': ' || v_why,
              'leads', p_lead);
    perform private.log_event(p_by, p_at, 'help', v_line, p_lead => p_lead, p_note => v_note,
              p_detail => jsonb_build_object('hand_back', p_how, 'reason', p_reason, 'to', v_to));
  else
    perform private.need(not exists (select 1 from public.help_requests x where x.lead_id = p_lead and x.status = 'open'),
                         'help_already_open');
    perform private.tasks_cancel(p_by, p_at, 'Handed back to ' || private.staff_name(v_to) || ' to try once', p_lead => p_lead,
              p_kinds => private.follow_up_kinds());
    h := private.help_ask(p_by, p_at, p_lead, 'Try once: ' || v_why || '. One round of calls; what you get goes back to '
           || private.staff_name(p_by) || '.', array['try_once'], v_to);
    update public.timeline set summary = v_line,
           detail = coalesce(detail, '{}'::jsonb) || jsonb_build_object('hand_back', p_how, 'reason', p_reason, 'to', v_to)
     where kind = 'help' and ref_table = 'help_requests' and ref_id = h.id;
  end if;
  select * into l from public.leads where id = p_lead;
  return l;
end $$;

create or replace function public.lead_hand_back(p_lead uuid, p_reason text, p_how text default 'take', p_note text default null)
returns public.leads
language sql security definer set search_path = public as $$
  select * from private.lead_hand_back(public.current_staff_id(), now(), p_lead, p_reason, p_how, p_note)
$$;

-- ============================================================ 6. Late with the team, in place of the rescue help requests
-- The rescue help requests Build 18 made (8 at once on the first run, note 95) close; their tasks go.
with r as (
  update public.help_requests h
     set status = 'closed', outcome = 'back_to_owner', outcome_note = 'Replaced by Late with the team', closed_at = now()
   where h.status = 'open' and h.message like 'Rescue call:%'
  returning h.task_id)
update public.tasks t set status = 'cancelled', outcome = 'Replaced by Late with the team', done_at = now()
  from r where t.id = r.task_id and t.status = 'open';

-- Once a day: the follow-ups that turned 2 working days late since the day before are marked, their owners are told
-- and the one who watches the sales team (Anjali; her own go to the CEO) gets one notice; they show on her list Late
-- with the team (Needs attention, take_back), where she takes them back or reminds. No help requests.
create or replace function private.follow_ups_rescue(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  v_today date := private.local_day(p_at);
  v_ids   uuid[];
  v_own   uuid[];
  o       record;
  w       record;
begin
  if not private.fu_on() then return 0; end if;
  with late as (
    update public.tasks x set rescued_at = p_at
      from public.leads l
     where l.id = x.lead_id and x.status = 'open' and x.kind = any (private.follow_up_kinds() || array['collect_booking'])
       and x.waits_on is null and x.rescued_at is null and x.owner_id is not null and x.due_at < p_at
       and l.status in ('open', 'later')
       and private.working_days_after(private.local_day(private.task_due_day(x.due_at, x.due_first)), (f->>'rescue_after_days')::int)
           between v_today - 2 and v_today
    returning x.id, x.owner_id)
  select coalesce(array_agg(late.id), '{}'), coalesce(array_agg(late.owner_id), '{}') into v_ids, v_own from late;
  if cardinality(v_ids) = 0 then return 0; end if;
  for o in select u.owner_id, count(*)::int as n,
                  case when private.can(u.owner_id, 'leads.watch') then private.ceo()
                       else coalesce((select s.id from public.staff s where s.active and s.id <> u.owner_id and private.can(s.id, 'leads.watch')
                                       order by s.name, s.id limit 1), private.ceo()) end as watcher
             from unnest(v_own) u(owner_id) group by u.owner_id loop
    perform private.notify(null, o.owner_id, 'task', 'Late 2 working days',
              o.n || case when o.n = 1 then ' follow-up is' else ' follow-ups are' end || ' 2 working days late. '
              || coalesce(private.staff_name(o.watcher), 'The office') || ' sees '
              || case when o.n = 1 then 'it' else 'them' end || ' in Late with the team.', null, null);
  end loop;
  for w in select x.watcher, sum(x.n)::int as n, string_agg(private.staff_name(x.owner_id), ', ' order by private.staff_name(x.owner_id)) as names
             from (select u.owner_id, count(*)::int as n,
                          case when private.can(u.owner_id, 'leads.watch') then private.ceo()
                               else coalesce((select s.id from public.staff s where s.active and s.id <> u.owner_id and private.can(s.id, 'leads.watch')
                                               order by s.name, s.id limit 1), private.ceo()) end as watcher
                     from unnest(v_own) u(owner_id) group by u.owner_id) x
            where x.watcher is not null and x.watcher <> x.owner_id
            group by x.watcher loop
    perform private.notify(null, w.watcher, 'task', 'Late with the team',
              w.n || case when w.n = 1 then ' follow-up' else ' follow-ups' end || ' turned 2 working days late (' || w.names
              || '). Take back or remind.', null, null);
  end loop;
  return cardinality(v_ids);
end $$;

do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('arka-follow-ups-rescue', '43 4 * * 1-6', 'select private.follow_ups_rescue()');   -- 10:13 am IST
  end if;
end
$do$;

-- Needs attention: a follow-up 2 working days late carries take_back (Late with the team).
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
           coalesce((private.crm()->'rating'->>'hot_quiet_minutes')::int, 540) as hot_quiet,
           coalesce((private.fu()->>'rescue_after_days')::int, 2) as rescue,
           private.fu_on() as fu_on),
  items as (
    select 'first_call_late'::text as kind, t.lead_id, l.name as lead_name, t.id as task_id, null::uuid as call_id, t.owner_id,
           t.due_at, jsonb_build_object('words', t.title) as detail
      from public.tasks t join public.leads l on l.id = t.lead_id, sla
     where t.status = 'open' and t.kind = 'first_call' and l.status = 'open'
       and p_at > private.office_due(t.created_at, sla.first_call)
    union all
    select 'attempt_overdue', t.lead_id, l.name, t.id, null, t.owner_id, private.task_due_day(t.due_at, t.due_first),
           jsonb_build_object('words', t.title || coalesce(' (' || t.reason || ')', ''), 'due_at', t.due_at,
                              'moved_by_us', t.moved_by_us, 'rescued_at', t.rescued_at,
                              'take_back', sla.fu_on and private.working_days_after(
                                 private.local_day(private.task_due_day(t.due_at, t.due_first)), sla.rescue) <= private.local_day(p_at))
      from public.tasks t join public.leads l on l.id = t.lead_id, sla
     where t.status = 'open' and t.kind in ('understand_call', 'follow_up', 'call_back', 'whatsapp', 'find_number', 'collect_booking')
       and t.waits_on is null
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
       and t.ref_table is distinct from 'quote_requests'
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
    select 'quote_request_late', r.lead_id, l.name, r.task_id, null, r.maker_id, r.due_at,
           jsonb_build_object('words', 'Quote request from ' || private.staff_name(r.asked_by) || ', due '
                                       || private.day_words(private.local_day(r.due_at)) || ' at ' || private.clock(r.due_at),
                              'request_id', r.id, 'state', r.state)
      from public.quote_requests r join public.leads l on l.id = r.lead_id
     where r.state in ('asked', 'making') and r.due_at < p_at and l.status in ('open', 'later')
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

-- ============================================================ 7. the scorecard: handed back, and visits through the visit flow
drop function if exists public.scorecard(date, date);
drop function if exists private.scorecard(uuid, timestamptz, timestamptz, timestamptz);

create function private.scorecard(p_viewer uuid, p_from timestamptz, p_to timestamptz, p_at timestamptz)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int, handed_back int)
language sql stable security definer set search_path = public as $$
  select s.id, s.name,
    (select count(*)::int from public.tasks t where t.owner_id = s.id and t.kind = any (private.follow_up_kinds())
       and private.task_due_day(t.due_at, t.due_first) >= p_from and private.task_due_day(t.due_at, t.due_first) < p_to),
    (select count(*)::int from public.tasks t where t.owner_id = s.id and t.kind = any (private.follow_up_kinds())
       and private.task_due_day(t.due_at, t.due_first) >= p_from and private.task_due_day(t.due_at, t.due_first) < p_to
       and t.status = 'done'
       and t.done_at < private.local_at(private.local_day(private.task_due_day(t.due_at, t.due_first)) + 1, '00:00')),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'next_action' and x.detail->>'kind' = 'mine'
       and x.at >= p_from and x.at < p_to),
    (select count(*)::int from public.tasks t join public.leads l on l.id = t.lead_id
      where t.owner_id = s.id and t.status = 'open' and t.kind = any (private.follow_up_kinds() || array['collect_booking'])
        and t.waits_on is null and l.status in ('open', 'later') and t.due_at < p_at),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.at >= p_from and x.at < p_to
       and ((x.kind = 'call' and coalesce(x.detail->>'try', 'false') <> 'true') or x.detail ? 'typed_try')),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.at >= p_from and x.at < p_to
       and ((x.kind = 'call' and x.verified is false) or x.detail ? 'typed_try'
            or (x.kind = 'visit' and coalesce(x.detail->>'typed', 'false') = 'true')
            or (x.kind = 'office_visit' and coalesce(x.detail->>'checked_in', 'true') = 'false'))),
    (select count(*)::int from public.tasks t where t.kind = 'first_call' and t.status = 'done' and t.done_by = s.id
       and t.done_at >= p_from and t.done_at < p_to),
    (select (percentile_cont(0.5) within group (order by extract(epoch from (t.done_at - t.created_at)) / 60))::int
       from public.tasks t where t.kind = 'first_call' and t.status = 'done' and t.done_by = s.id
        and t.done_at >= p_from and t.done_at < p_to),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.at >= p_from and x.at < p_to
       and x.kind in ('visit', 'survey') and x.result = 'met'),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'status' and x.at >= p_from and x.at < p_to
       and x.detail->>'status' in ('lost', 'not_a_fit')),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'status' and x.at >= p_from and x.at < p_to
       and x.detail->>'status' = 'later'),
    (select count(*)::int from public.spot_checks c where c.staff_id = s.id and c.done_at >= p_from and c.done_at < p_to
       and c.result in ('confirmed', 'nobody_came', 'not_happy')),
    (select count(*)::int from public.spot_checks c where c.staff_id = s.id and c.done_at >= p_from and c.done_at < p_to
       and c.result in ('nobody_came', 'not_happy')),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'help' and x.detail ? 'hand_back'
       and x.at >= p_from and x.at < p_to)
    from public.staff s
   where s.active and private.works_leads(s.id)
     and (s.id = p_viewer or private.can(p_viewer, 'leads.all') or private.can(p_viewer, 'view.all') or private.can(p_viewer, 'leads.watch'))
   order by s.name, s.id
$$;

-- p_from, p_to: days (p_to included); by default the last 7 days to yesterday.
create function public.scorecard(p_from date default null, p_to date default null)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int, handed_back int)
language sql stable security definer set search_path = public as $$
  select * from private.scorecard(public.current_staff_id(),
           private.local_at(coalesce(p_from, private.local_day(now()) - 7), '00:00'),
           private.local_at(coalesce(p_to, private.local_day(now()) - 1) + 1, '00:00'), now())
$$;

-- ============================================================ 8. names: Shravan, the role stays on People (section 23)
update public.staff set name = 'Shravan' where name = 'Shravan (CEO)' and active
   and not exists (select 1 from public.staff x where x.name = 'Shravan' and x.active);

-- ============================================================ 9. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('lead_hand_back', 'lead_mark_later', 'lead_mark_lost', 'scorecard')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('fu', 'at_office', 'spoke_since',
              'spoke_proven_since', 'lead_log', 'lead_log_b18', 'lead_close', 'hand_back_word', 'hand_back_to', 'lead_hand_back',
              'follow_ups_rescue', 'needs_attention', 'scorecard')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
