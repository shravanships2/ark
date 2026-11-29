-- Build 18, part F (request R68): follow-ups that cannot be gamed (docs/leads-visits-quotes.md, section 21).
-- A follow-up keeps the day it was due and late counts from it; four ways to move (the customer asked, after a
-- conversation; my day is full, once, to the next working day; waiting on our side, which wakes when the work is
-- done; not reachable is a try, never a move); a try counts only when Arka sees it (a typed No answer is kept as
-- a note and moves no date; typed lines go back 24 hours at most); our silence never cools a lead; Not now and
-- the customer's own close reasons need a conversation in the last 7 days; the eight picks of where the customer
-- stands and Collect the booking; the rescue call after 2 working days late; spot checks and the scorecard.
-- One switch in Settings (crm.follow_ups.on, on by default) turns the rules off and Arka works as before.

-- ============================================================ 1. the numbers (Settings, Sales: crm.follow_ups)
update public.settings
   set value = value || jsonb_build_object('follow_ups', '{"on": true, "customer_window_hours": 24, "customer_max_days": 30,
     "typed_back_hours": 24, "conversation_days": 7, "rescue_after_days": 2, "spot_checks_per_week": 2,
     "collect_booking_days": 3, "customer_asks_risk": 3}'::jsonb)
 where key = 'crm' and not (value ? 'follow_ups');

alter function private.setting_spec(text) rename to setting_spec_b17;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'crm' then private.setting_spec_b17(p_key) || $j${
      "follow_ups": {"t": "obj", "keys": {"on": {"t": "bool"},
        "customer_window_hours": {"t": "int", "min": 1, "max": 72}, "customer_max_days": {"t": "int", "min": 7, "max": 90},
        "typed_back_hours": {"t": "int", "min": 1, "max": 168}, "conversation_days": {"t": "int", "min": 1, "max": 30},
        "rescue_after_days": {"t": "int", "min": 1, "max": 10}, "spot_checks_per_week": {"t": "int", "min": 0, "max": 10},
        "collect_booking_days": {"t": "int", "min": 1, "max": 14}, "customer_asks_risk": {"t": "int", "min": 2, "max": 10}}}}$j$::jsonb
    else private.setting_spec_b17(p_key) end
$$;

-- The rules with their defaults (a key missing in Settings takes its default).
create or replace function private.fu() returns jsonb
language sql stable security definer set search_path = public as $$
  select '{"on": true, "customer_window_hours": 24, "customer_max_days": 30, "typed_back_hours": 24, "conversation_days": 7,
           "rescue_after_days": 2, "spot_checks_per_week": 2, "collect_booking_days": 3, "customer_asks_risk": 3}'::jsonb
         || coalesce(private.crm()->'follow_ups', '{}'::jsonb)
$$;

create or replace function private.fu_on() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((private.fu()->>'on')::boolean, true)
$$;

-- ============================================================ 2. small helpers
-- The working day p_n working days after p_day.
create or replace function private.working_days_after(p_day date, p_n int) returns date
language plpgsql stable security definer set search_path = public as $$
declare v date := p_day;
begin
  for i in 1 .. greatest(coalesce(p_n, 0), 0) loop
    v := private.working_day_from(v + 1);
  end loop;
  return v;
end $$;

-- The end of the next working day after p_at (midnight that night): the furthest "my day is full" goes.
create or replace function private.next_working_day_end(p_at timestamptz) returns timestamptz
language sql stable security definer set search_path = public as $$
  select private.local_at(private.working_day_from(private.local_day(p_at) + 1) + 1, '00:00')
$$;

-- The day a follow-up was due: the day the cadence, the customer or a try set, never a move (rule 1). With
-- the rules off, the time it shows.
create or replace function private.task_due_day(p_due timestamptz, p_first timestamptz) returns timestamptz
language sql stable security definer set search_path = public as $$
  select case when private.fu_on() then least(coalesce(p_first, p_due), p_due) else p_due end
$$;

-- A conversation with the customer since p_since: a Connected call (in the call log, or logged), a visit or an
-- office visit, the customer met at the survey, or a WhatsApp from the customer.
create or replace function private.spoke_since(p_lead uuid, p_since timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.timeline x
                  where x.lead_id = p_lead and x.at >= p_since
                    and ((x.kind = 'call' and x.result in ('talked', 'call_back'))
                         or (x.kind = 'visit' and coalesce(x.result, 'met') = 'met') or x.kind = 'office_visit'
                         or (x.kind = 'survey' and x.result = 'met')
                         or (x.kind = 'whatsapp' and (x.detail->>'from' = 'customer' or 'replied_whatsapp' = any (x.tags)))))
      or exists (select 1 from public.call_records c
                  where c.lead_id = p_lead and c.seconds > 0 and c.direction in ('incoming', 'outgoing') and c.started_at >= p_since)
$$;

-- A move in words, for the line on the lead.
create or replace function private.move_words(p text) returns text
language sql immutable as $$
  select case p when 'customer' then 'the customer asked' when 'mine' then 'my day is full' when 'waiting' then 'waiting on our side'
                when 'give' then 'given' else 'moved' end
$$;

-- ============================================================ 3. tasks: the day it was due, the moves, what it waits on
alter table public.tasks
  add column if not exists due_first timestamptz,                                   -- the day it was due (rule 1)
  add column if not exists moved_by_us int not null default 0 check (moved_by_us >= 0),             -- my day is full
  add column if not exists moved_by_customer int not null default 0 check (moved_by_customer >= 0), -- the customer asked
  add column if not exists waits_on uuid references public.tasks (id) on delete set null,          -- waiting on our side
  add column if not exists rescued_at timestamptz;                                  -- the rescue call was asked

alter table public.tasks drop constraint if exists tasks_kind_check;
alter table public.tasks add constraint tasks_kind_check check (kind = any (array[
  'first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'visit', 'assign_visit',
  'quote', 'help_request', 'site_check', 'collection', 'cheque_bounced', 'job_step', 'document', 'fix',
  'cancel_paperwork', 'stock_return', 'refund', 'service', 'other', 'whatsapp', 'meeting', 'find_number',
  'issue', 'check', 'message', 'collect_booking']));

-- The day it was due: the first time it was set; a follow-up moved before today keeps the time it had first.
update public.tasks t
   set due_first = coalesce((select min((x.detail->>'from')::timestamptz) from public.timeline x
                              where x.kind = 'next_action' and x.ref_table = 'tasks' and x.ref_id = t.id
                                and jsonb_typeof(x.detail->'from') = 'string'), t.due_at)
 where t.due_first is null and t.status = 'open';
update public.tasks set due_first = due_at where due_first is null;

create or replace function private.task_due_first() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.due_first := coalesce(new.due_first, new.due_at);
  return new;
end $$;

drop trigger if exists tasks_due_first on public.tasks;
create trigger tasks_due_first before insert on public.tasks for each row execute function private.task_due_first();

-- Waiting on our side: when the quote or the technical check is done (or cancelled), the follow-ups waiting on it
-- wake up, due in 10 minutes of office time, with that time as the day they are due; their owner is told.
create or replace function private.task_wake_waiting() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  w    record;
  v_at timestamptz := private.office_time(now() + interval '10 minutes');
begin
  if new.status <> 'open' and old.status = 'open' then
    for w in update public.tasks x set waits_on = null, due_at = v_at, due_first = v_at,
                    reason = case new.kind when 'quote' then 'The quote is ready' else 'The technical check is done' end
              where x.waits_on = new.id and x.status = 'open'
              returning x.id, x.owner_id, x.title loop
      perform private.notify(new.done_by, w.owner_id, 'task', w.title,
                case new.kind when 'quote' then 'The quote is ready: follow up now' else 'The technical check is done: follow up now' end,
                'tasks', w.id);
    end loop;
  end if;
  return new;
end $$;

drop trigger if exists tasks_wake_waiting on public.tasks;
create trigger tasks_wake_waiting after update of status on public.tasks
  for each row when (old.status = 'open' and new.status <> 'open' and new.kind in ('quote', 'site_check'))
  execute function private.task_wake_waiting();

-- ============================================================ 4. moving a follow-up (rule 2)
-- p_kind: customer (the customer asked for a day: a conversation in the last 24 hours, up to 30 days, and that day
-- is the new due day), mine (my day is full: once for each follow-up, to the next working day; the due day
-- stays), waiting (waiting on our side: the lead's open quote or technical check; it wakes when that is done),
-- not_reachable (refused: it is a try, made from the phone), give (another person, the same time: not a move).
-- Old phones send no kind: their reason picks it (Customer asked, Not reachable, My schedule, Waiting on a
-- document). With the rules off, a move is as before.
drop function if exists public.task_move(uuid, timestamptz, text, uuid);
drop function if exists private.task_move(uuid, timestamptz, uuid, timestamptz, text, uuid);

create function private.task_move(p_by uuid, p_at timestamptz, p_task uuid, p_to timestamptz, p_reason text,
  p_owner uuid default null, p_kind text default null) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  v_on    boolean := private.fu_on();
  t       public.tasks%rowtype;
  v_old   public.tasks%rowtype;
  w       public.tasks%rowtype;
  v_owner uuid;
  v_kind  text;
  v_why   text := nullif(btrim(coalesce(p_reason, '')), '');
  v_to    timestamptz := p_to;
  v_due   timestamptz;
  v_late  int;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(t.lead_id is not null and t.kind not in ('site_check', 'help_request')
                       and t.ref_table is distinct from 'survey_bookings', 'use_its_action');
  perform private.need(t.owner_id = p_by or (t.cover_id = p_by and t.cover_until > p_at)
                       or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_by)
                       or private.can(p_by, 'leads.assign') or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(private.lead_access(p_by, t.lead_id) = 'full', 'not_allowed');
  perform private.need(p_kind is null or p_kind in ('customer', 'mine', 'waiting', 'not_reachable', 'give'), 'invalid_value');
  v_kind := coalesce(p_kind, case lower(coalesce(v_why, ''))
                               when 'customer asked' then 'customer' when 'not reachable' then 'not_reachable'
                               when 'waiting on a document' then 'waiting' else 'mine' end);
  if p_kind is not null then
    v_why := coalesce(v_why, case v_kind when 'customer' then 'Customer asked' when 'mine' then 'My day is full'
                                         when 'waiting' then 'Waiting on our side' when 'give' then 'Given' end);
  end if;
  perform private.need(v_why is not null, 'reason_required');
  if not v_on and v_kind <> 'give' then perform private.need(p_to > p_at, 'next_step_in_past'); end if;
  v_owner := coalesce(p_owner, t.owner_id);
  if v_owner is distinct from t.owner_id then
    perform private.need(private.can(p_by, 'leads.assign'), 'not_allowed');
    perform private.need(exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
  end if;
  v_old := t;
  v_due := private.task_due_day(t.due_at, t.due_first);

  -- the same follow-up, the same time, another person: a hand-over, not a move; its late minutes so far stay
  -- with the one who held it (on the line)
  if v_kind = 'give' or (v_on and v_owner is distinct from t.owner_id and p_to is not distinct from t.due_at) then
    perform private.need(v_owner is distinct from t.owner_id, 'invalid_value');
    v_late := case when v_due < p_at then floor(extract(epoch from (p_at - v_due)) / 60)::int end;
    update public.tasks set owner_id = v_owner, reason = v_why, cover_id = null, cover_until = null
     where id = t.id returning * into t;
    perform private.log_event(p_by, p_at, 'next_action', 'Next action given to ' || private.staff_name(v_owner) || ' by '
              || private.staff_name(p_by) || ', due ' || private.day_words(private.local_day(t.due_at)) || ', ' || private.clock(t.due_at),
              p_lead => t.lead_id, p_ref_table => 'tasks', p_ref_id => t.id,
              p_detail => jsonb_build_object('task_id', t.id, 'kind', 'give', 'reason', v_why, 'owner_from', v_old.owner_id,
                                             'owner_to', v_owner, 'late_minutes', v_late));
    perform private.notify(p_by, v_owner, 'task', t.title, 'Given to you by ' || private.staff_name(p_by) || ': ' || v_why,
              'tasks', t.id);
    return t;
  end if;

  if v_on then
    perform private.need(v_kind <> 'not_reachable', 'try_instead');
    if v_kind = 'waiting' then
      select * into w from public.tasks x
       where x.lead_id = t.lead_id and x.status = 'open' and x.kind in ('quote', 'site_check') and x.id <> t.id
       order by x.due_at, x.id limit 1;
      perform private.need(w.id is not null, 'nothing_to_wait_on');
      v_to := greatest(w.due_at, p_at + interval '10 minutes');
    else
      perform private.need(p_to > p_at, 'next_step_in_past');
    end if;
    if v_kind = 'customer' then
      perform private.need(private.spoke_since(t.lead_id, p_at - make_interval(hours => (f->>'customer_window_hours')::int)),
                           'talk_first');
      perform private.need(p_to <= p_at + make_interval(days => (f->>'customer_max_days')::int), 'nurture_instead');
    elsif v_kind = 'mine' then
      perform private.need(t.moved_by_us = 0, 'moved_already');
      perform private.need(p_to < private.next_working_day_end(p_at), 'too_far');
    end if;
  end if;

  update public.tasks set due_at = v_to, owner_id = v_owner, moved = moved + 1, reason = v_why,
         due_first = case when v_on and v_kind = 'customer' then v_to else due_first end,
         moved_by_us = moved_by_us + case when v_kind = 'mine' then 1 else 0 end,
         moved_by_customer = moved_by_customer + case when v_kind = 'customer' then 1 else 0 end,
         waits_on = case when v_on and v_kind = 'waiting' then w.id end,
         cover_id = case when v_owner is distinct from t.owner_id or v_to >= t.cover_until then null else cover_id end,
         cover_until = case when v_owner is distinct from t.owner_id or v_to >= t.cover_until then null else cover_until end
   where id = t.id returning * into t;
  perform private.log_event(p_by, p_at, 'next_action', 'Next action moved by ' || private.staff_name(p_by)
            || case when v_on then ' (' || private.move_words(v_kind) || ')' else '' end || ': '
            || private.day_words(private.local_day(v_old.due_at)) || ', ' || private.clock(v_old.due_at) || ' to '
            || case when t.waits_on is not null
                    then 'when the ' || case w.kind when 'quote' then 'quote is ready' else 'technical check is done' end
                    else private.day_words(private.local_day(v_to)) || ', ' || private.clock(v_to) end
            || case when v_owner is distinct from v_old.owner_id then ', given to ' || private.staff_name(v_owner) else '' end,
            p_lead => t.lead_id, p_ref_table => 'tasks', p_ref_id => t.id,
            p_detail => jsonb_build_object('task_id', t.id, 'from', v_old.due_at, 'to', v_to, 'reason', v_why, 'kind', v_kind,
                                           'due_first', t.due_first, 'waits_on', t.waits_on,
                                           'owner_from', v_old.owner_id, 'owner_to', v_owner));
  if v_owner is distinct from v_old.owner_id then
    perform private.notify(p_by, v_owner, 'task', t.title, 'Given to you by ' || private.staff_name(p_by) || ': ' || v_why,
              'tasks', t.id);
  end if;
  return t;
end $$;

create function public.task_move(p_task uuid, p_at timestamptz, p_reason text, p_owner uuid default null, p_kind text default null)
returns public.tasks
language sql security definer set search_path = public as $$
  select * from private.task_move(public.current_staff_id(), now(), p_task, p_at, p_reason, p_owner, p_kind)
$$;

-- ============================================================ 5. where the customer stands: eight picks (a must on a Connected call)
create or replace function private.said_values() returns text[]
language sql immutable as $$
  select array['ready_to_book', 'wants_visit', 'wants_quote', 'thinking', 'family_money', 'comparing', 'call_later', 'not_interested']
$$;

create or replace function private.said_word(p text) returns text
language sql immutable as $$
  select case p when 'ready_to_book' then 'ready to book' when 'wants_visit' then 'wants a visit'
                when 'wants_quote' then 'wants a quote or a new price' when 'thinking' then 'thinking it over'
                when 'family_money' then 'waiting on family or money' when 'comparing' then 'comparing other installers'
                when 'call_later' then 'call later' when 'not_interested' then 'not interested' end
$$;

-- The proposal for the new picks: ready to book, Collect the booking (the day is picked, within 3 days); wants a
-- quote or a new price, the quote (Revise when one is out); waiting on family or money, a call in 2 days;
-- comparing, a call the next day; thinking it over, a call on the day they decide (asked when not known; more
-- than 30 days away, Nurture until then). The rest as before (Build 16).
alter function private.proposal_for(uuid, timestamptz, uuid, text, uuid, text) rename to proposal_for_b16;
create function private.proposal_for(p_by uuid, p_at timestamptz, p_lead uuid, p_result text, p_task uuid,
  p_said text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  l       public.leads%rowtype;
  v_today date := private.local_day(p_at);
  v_owner uuid;
  v_at    timestamptz;
begin
  if p_result = 'talked' and p_said in ('ready_to_book', 'wants_quote', 'family_money', 'comparing')
     or (p_result = 'talked' and p_said = 'thinking' and private.fu_on()) then
    select * into l from public.leads where id = p_lead;
    if not found or l.status in ('lost', 'not_a_fit', 'won') then return '{}'::jsonb; end if;
    v_owner := private.next_step_owner(p_by, p_lead);
    if p_said = 'ready_to_book' then
      return private.proposal('collect_booking', null, v_owner, null, null, null, 'Collect the booking',
               'Ready to book: collect the booking amount with its receipt within ' || (f->>'collect_booking_days') || ' days');
    elsif p_said = 'wants_quote' then
      return private.quote_proposal(p_by, p_at, p_lead,
               case when exists (select 1 from public.quotes q where q.lead_id = p_lead and q.status in ('sent', 'booked'))
                    then 'Revise the quote' else 'Make the quote' end,
               'Wants a quote or a new price: the quote is next');
    elsif p_said = 'family_money' then
      v_at := private.contact_time(p_lead, private.follow_up_on(v_today + 2), p_at, 'call', true, true);
      return private.proposal('call', v_at, v_owner, null, null, null, 'Call again in 2 days',
               'Waiting on family or money: the next call ' || private.when_words(v_at, p_at) || ', in office hours');
    elsif p_said = 'comparing' then
      v_at := private.contact_time(p_lead, private.follow_up_on(v_today + 1), p_at, 'call', true, true);
      return private.proposal('call', v_at, v_owner, null, null, null, 'Call tomorrow',
               'Comparing other installers: the next call ' || private.when_words(v_at, p_at) || ', in office hours');
    else
      if l.decides_by is not null and l.decides_by > v_today then
        if l.decides_by > v_today + (f->>'customer_max_days')::int then
          return jsonb_build_object('close', 'nurture', 'until', l.decides_by,
                   'why', 'Decides on ' || private.day_words(l.decides_by) || ', more than ' || (f->>'customer_max_days')
                          || ' days away: Nurture until then');
        end if;
        v_at := private.contact_time(p_lead, private.follow_up_on(l.decides_by), p_at, 'call', true, true);
        return private.proposal('call', v_at, v_owner, null, null, null, 'Call on the day they decide',
                 'Thinking it over, decides by ' || private.day_words(l.decides_by) || ': the call ' || private.when_words(v_at, p_at));
      end if;
      return private.proposal('call', null, v_owner, null, null, null, 'Call on the day they decide',
               'Thinking it over: ask the day they will decide, and call that day');
    end if;
  end if;
  return private.proposal_for_b16(p_by, p_at, p_lead, p_result, p_task, p_said);
end $$;

-- ============================================================ 6. logging an outcome (rules 3 and 5, and Collect the booking)
-- Before the log of Build 15: a typed line goes back 24 hours at most; a typed No answer, Busy or Switched off
-- is kept as a note and moves no date; a dated next action is 30 days away at most (then Nurture), and past the
-- next working day it needs a conversation in the last 24 hours, unless it is the day the plan proposed; Not now
-- and Lost need a conversation in the last 7 days, unless Arka proposed the close (the tries ran out, or Cold
-- after the quote's follow-ups). What the customer said adds its sign or risk (ready to book, waiting on family
-- or money, comparing). Collect the booking: a day within 3 days, closed only by Won.
alter function private.lead_log(uuid, timestamptz, uuid, text, text, text, text[], jsonb, jsonb, uuid, uuid, boolean)
  rename to lead_log_b15;
create function private.lead_log(p_by uuid, p_at timestamptz, p_lead uuid, p_kind text, p_result text default null,
  p_note text default null, p_tags text[] default '{}', p_details jsonb default '{}', p_next jsonb default null,
  p_task uuid default null, p_call uuid default null, p_need_next boolean default true) returns public.timeline
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  v_on    boolean := private.fu_on();
  d       jsonb := coalesce(p_details, '{}');
  v_said  text;
  v_tags  text[] := coalesce(p_tags, '{}');
  v_call  boolean := p_kind in ('call', 'whatsapp_call');
  v_conv  boolean;
  v_given timestamptz;
  v_type  text;
  v_close text;
  v_next  timestamptz;
  v_prop  jsonb;
  v_def   uuid;
  v_owner uuid;
  v_new   uuid;
  l       public.leads%rowtype;
  r       public.timeline%rowtype;
begin
  if jsonb_typeof(d) = 'object' and jsonb_typeof(d->'said') = 'string' then v_said := d->>'said'; end if;
  if jsonb_typeof(p_next) = 'object' then
    v_type := p_next->>'type';
    v_close := p_next->>'close';
  end if;
  if v_said in ('ready_to_book', 'family_money', 'comparing') and not (v_said = any (v_tags)) then
    v_tags := v_tags || v_said;
  end if;

  if v_on and jsonb_typeof(d) = 'object' then
    if jsonb_typeof(d->'at') = 'string' then
      v_given := private.as_moment(d->>'at');
      perform private.need(v_given is null or v_given >= p_at - make_interval(hours => (f->>'typed_back_hours')::int), 'too_far_back');
    end if;
    if v_call and p_call is null and p_result in ('no_answer', 'busy', 'switched_off') then
      r := private.lead_log_b15(p_by, p_at, p_lead, 'note', null, coalesce(nullif(btrim(p_note), ''), private.call_word(p_result)),
             v_tags, d - 'said', null, null, null, false);
      update public.timeline
         set summary = 'Typed ' || case when p_kind = 'whatsapp_call' then 'WhatsApp call' else 'call' end || ' by '
                       || private.staff_name(p_by) || ': ' || private.call_word(p_result) || ', not counted as a try',
             detail = detail || jsonb_build_object('typed_try', p_result, 'kind', p_kind)
       where id = r.id returning * into r;
      return r;
    end if;
    v_conv := coalesce(v_call and p_result in ('talked', 'call_back'), false) or p_kind in ('site_visit', 'office_visit')
              or coalesce(p_kind = 'whatsapp' and (d->>'from' = 'customer' or 'replied_whatsapp' = any (v_tags)), false);
    select * into l from public.leads where id = p_lead;
    if v_type in ('call', 'whatsapp', 'office_meeting', 'collect_booking') and jsonb_typeof(p_next->'at') = 'string' then
      v_next := private.as_moment(p_next->>'at');
      if v_next is not null and v_next > p_at then
        perform private.need(l.status is distinct from 'open' or v_next <= p_at + make_interval(days => (f->>'customer_max_days')::int),
                             'nurture_instead');
        if v_next >= private.next_working_day_end(p_at) and not v_conv
           and not private.spoke_since(p_lead, p_at - make_interval(hours => (f->>'customer_window_hours')::int)) then
          v_prop := private.proposal_for(p_by, p_at, p_lead, case when v_call then p_result end, p_task, v_said);
          perform private.need(coalesce(p_next->>'proposed', 'false') = 'true' and jsonb_typeof(v_prop->'at') = 'string'
                               and v_next <= (v_prop->>'at')::timestamptz + interval '1 hour', 'talk_first');
        end if;
      end if;
    end if;
    if v_close in ('nurture', 'lost') and not v_conv
       and not private.spoke_since(p_lead, p_at - make_interval(days => (f->>'conversation_days')::int)) then
      v_prop := coalesce(v_prop, private.proposal_for(p_by, p_at, p_lead, case when v_call then p_result end, p_task, v_said));
      perform private.need(v_prop ? 'close', 'talk_first');
    end if;
  end if;

  if v_type = 'collect_booking' then
    select * into l from public.leads where id = p_lead;
    if not found then raise exception 'not_found'; end if;
    perform private.need(l.status in ('open', 'later'), 'lead_closed');
    perform private.need(jsonb_typeof(p_next->'at') = 'string', 'due_required');
    v_next := private.as_moment(p_next->>'at');
    perform private.need(v_next is not null, 'invalid_value');
    perform private.need(v_next > p_at, 'next_step_in_past');
    perform private.need(v_next < private.local_at(private.local_day(p_at) + (f->>'collect_booking_days')::int + 1, '00:00'), 'too_far');
    v_def := private.next_step_owner(p_by, p_lead);
    v_owner := case when jsonb_typeof(p_next->'owner') = 'string' then private.as_uuid(p_next->>'owner') else v_def end;
    perform private.need(v_owner is not null, 'invalid_value');
    perform private.need(v_owner is not distinct from v_def or v_owner = p_by or private.can(p_by, 'leads.assign'), 'not_allowed');
    perform private.need(exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
    r := private.lead_log_b15(p_by, p_at, p_lead, p_kind, p_result, p_note, v_tags, d, null, p_task, p_call, false);
    v_new := private.task_new(p_by, p_at, 'collect_booking', 'Collect the booking: ' || l.name, v_next, v_owner, p_lead => p_lead,
               p_reason => coalesce(nullif(btrim(p_next->>'reason'), ''), 'Ready to book: the booking amount with its receipt'));
    update public.timeline set next_step_at = v_next where id = r.id returning * into r;
    perform private.lead_refresh(p_lead);
    return r;
  end if;
  -- Collect the booking is never closed by a log: a new next action or a close replaces it (cancelled, not done)
  if p_task is not null and exists (select 1 from public.tasks where id = p_task and kind = 'collect_booking' and status = 'open') then
    r := private.lead_log_b15(p_by, p_at, p_lead, p_kind, p_result, p_note, v_tags, d, p_next, null, p_call, p_need_next);
    if p_next is not null then
      update public.tasks set status = 'cancelled', outcome = 'Not booked yet: ' || r.summary, done_by = p_by, done_at = p_at
       where id = p_task and status = 'open';
    end if;
    return r;
  end if;
  return private.lead_log_b15(p_by, p_at, p_lead, p_kind, p_result, p_note, v_tags, d, p_next, p_task, p_call, p_need_next);
end $$;

-- ============================================================ 7. Not now and the customer's reasons need a conversation (rule 5)
-- The close reasons that quote the customer (the groups price, competitor, timing, interest and finance) need a
-- conversation in the last 7 days; the reasons Arka or the facts prove (eligibility, site, contact, our side,
-- other) do not. Old phones: Nurture and Lost (not Disqualified) need one too.
alter function private.lead_close(uuid, timestamptz, uuid, text, jsonb, text) rename to lead_close_b16;
create function private.lead_close(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_facts jsonb default '{}',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and (private.crm()->'close_reasons'->p_reason->>'group') in ('price', 'competitor', 'timing', 'interest', 'finance')
     and private.lead_access(p_by, p_lead) = 'full' then
    perform private.need(private.spoke_since(p_lead, p_at - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_close_b16(p_by, p_at, p_lead, p_reason, p_facts, p_note);
end $$;

create or replace function public.lead_mark_later(p_lead uuid, p_until date, p_reason text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and private.lead_access(public.current_staff_id(), p_lead) = 'full' then
    perform private.need(private.spoke_since(p_lead, now() - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_mark_later(public.current_staff_id(), now(), p_lead, p_until, p_reason);
end $$;

create or replace function public.lead_mark_lost(p_lead uuid, p_reason text, p_note text default null, p_competitor text default null,
  p_competitor_price numeric default null, p_not_a_fit boolean default false) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if private.fu_on() and not coalesce(p_not_a_fit, false) and private.lead_access(public.current_staff_id(), p_lead) = 'full' then
    perform private.need(private.spoke_since(p_lead, now() - make_interval(days => (private.fu()->>'conversation_days')::int)),
                         'talk_first');
  end if;
  return private.lead_mark_lost(public.current_staff_id(), now(), p_lead, p_reason, p_note, p_competitor, p_competitor_price,
                                p_not_a_fit);
end $$;

-- ============================================================ 8. Collect the booking: closed only by Won
-- The Done tick refuses it; Won closes it (Booked); Nurture, Lost and Disqualified cancel it.
alter function private.task_done(uuid, timestamptz, uuid, text) rename to task_done_b14;
create function private.task_done(p_by uuid, p_at timestamptz, p_task uuid, p_outcome text) returns public.tasks
language plpgsql security definer set search_path = public as $$
begin
  perform private.need(not exists (select 1 from public.tasks where id = p_task and kind = 'collect_booking'), 'use_its_action');
  return private.task_done_b14(p_by, p_at, p_task, p_outcome);
end $$;

create or replace function private.collect_booking_follow() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.tasks
     set status = case when new.status = 'won' then 'done' else 'cancelled' end,
         outcome = case new.status when 'won' then 'Booked' when 'later' then 'Nurture' else 'Lead closed' end,
         done_at = now()
   where lead_id = new.id and kind = 'collect_booking' and status = 'open';
  return new;
end $$;

drop trigger if exists leads_collect_booking_follow on public.leads;
create trigger leads_collect_booking_follow after update of status on public.leads
  for each row when (new.status is distinct from old.status and new.status <> 'open')
  execute function private.collect_booking_follow();

-- ============================================================ 9. the rating: our silence never cools a lead (rule 4)
-- The quiet days count from the last try: a lead cools from Hot, or turns Cold for no talk, only when someone tried
-- after the quiet days and the customer did not answer. Tries Arka did not see are not counted. Two more risks:
-- waiting on family or money, and the customer asking to move the follow-up 3 times; ready to book is a sign.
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
  v_on       boolean := private.fu_on();
  v_tried    timestamptz;
  v_asks_n   int;
begin
  select * into l from public.leads where id = p_lead;
  if not found then return; end if;
  select result into v_survey from public.surveys where lead_id = p_lead order by done_at desc limit 1;
  v_grey := l.status = 'not_a_fit' or l.fit is not distinct from 'not_a_fit' or l.own_house is false
            or v_survey is not distinct from 'not_feasible';
  select coalesce(array_agg(result order by at desc), '{}') into v_calls
    from (select result, at from public.timeline where lead_id = p_lead and kind = 'call'
             and (not v_on or verified is not false or coalesce(result, '') not in ('no_answer', 'busy', 'switched_off'))
           order by at desc limit v_tries) x;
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
  -- Build 18: the last try Arka saw after that talk, with no answer (the quiet days count from it)
  select max(at) into v_tried from public.timeline
   where lead_id = p_lead and kind = 'call' and result in ('no_answer', 'busy', 'switched_off') and verified is not false
     and at > coalesce(v_talk, '-infinity');
  select coalesce(array_agg(result order by at desc), '{}') into v_rcalls
    from (select result, at from public.timeline where lead_id = p_lead and kind = 'call'
             and (not v_on or verified is not false or coalesce(result, '') not in ('no_answer', 'busy', 'switched_off'))
           order by at desc limit r_tries) x;
  v_visit := exists (select 1 from public.survey_bookings b where b.lead_id = p_lead and b.status in ('pencilled', 'confirmed', 'met', 'done'));

  if v_grey or l.status = 'disqualified' then
    v_rating := 'not_fit';
  elsif v_talk is not null then
    if 'price' = any (v_tags) then risks := risks || 'Said the price is too high'::text; end if;
    if 'comparing' = any (v_tags) then risks := risks || 'Comparing other installers'::text; end if;
    if 'family_money' = any (v_tags) then risks := risks || 'Waiting on family or money'::text; end if;
    select coalesce(sum(x.moved_by_customer), 0)::int into v_asks_n from public.tasks x where x.lead_id = p_lead;
    if v_on and v_asks_n >= coalesce((private.fu()->>'customer_asks_risk')::int, 3) then
      risks := risks || ('Asked to move the follow-up ' || v_asks_n || ' times');
    end if;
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
    elsif v_talk < now() - make_interval(days => r_quiet)
          and (not v_on or v_tried >= v_talk + make_interval(days => r_quiet)) then
      v_rating := 'cold';
      why := why || ('No talk for ' || r_quiet || ' days');
    else
      if l.decides_by <= v_today + r_hot_days then signs := signs || ('Decides by ' || to_char(l.decides_by, 'FMDD Mon')); end if;
      if 'asked_quote_or_visit' = any (v_tags) then signs := signs || 'Asked for the visit or the quote'::text; end if;
      if v_visit then signs := signs || 'A visit is booked or done'::text; end if;
      if l.temperature = 'hot' or 'ready_to_book' = any (v_tags) then signs := signs || 'Ready to book'::text; end if;
      if l.own_house is true and l.monthly_bill >= r_bill
         and (v_talk >= now() - make_interval(days => r_talk)
              or (v_on and (v_tried is null or v_tried < v_talk + make_interval(days => r_talk))))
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

-- ============================================================ 10. Needs attention: late from the day it was due (rule 1)
-- A follow-up shows late once the time it shows has passed, and the late minutes count from the day it was due;
-- a follow-up waiting on our side is not late (its work is); Collect the booking is late like a follow-up.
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
    select 'attempt_overdue', t.lead_id, l.name, t.id, null, t.owner_id, private.task_due_day(t.due_at, t.due_first),
           jsonb_build_object('words', t.title || coalesce(' (' || t.reason || ')', ''), 'due_at', t.due_at,
                              'moved_by_us', t.moved_by_us, 'rescued_at', t.rescued_at)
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

-- ============================================================ 11. the rescue call: 2 working days late
-- A follow-up 2 working days past its due day: a help request to the one who watches the sales team (Anjali; her
-- own late follow-ups go to the CEO), once, and its owner is told. Hourly; only follow-ups due in the last 30 days.
create or replace function private.follow_ups_rescue(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  f    jsonb := private.fu();
  t    record;
  v_to uuid;
  v_n  int := 0;
begin
  if not private.fu_on() then return 0; end if;
  for t in select x.id, x.lead_id, x.owner_id, x.title, private.task_due_day(x.due_at, x.due_first) as due
             from public.tasks x join public.leads l on l.id = x.lead_id
            where x.status = 'open' and x.kind = any (private.follow_up_kinds() || array['collect_booking'])
              and x.waits_on is null and x.rescued_at is null and x.owner_id is not null and x.due_at < p_at
              and l.status in ('open', 'later')
              and private.task_due_day(x.due_at, x.due_first) > p_at - interval '30 days'
              and private.working_days_after(private.local_day(private.task_due_day(x.due_at, x.due_first)),
                                             (f->>'rescue_after_days')::int) <= private.local_day(p_at)
              and not exists (select 1 from public.help_requests h where h.lead_id = x.lead_id and h.status = 'open')
            order by x.due_at, x.id limit 200 loop
    v_to := case when private.can(t.owner_id, 'leads.watch') then private.ceo()
                 else coalesce((select s.id from public.staff s where s.active and s.id <> t.owner_id and private.can(s.id, 'leads.watch')
                                 order by s.name, s.id limit 1), private.ceo()) end;
    continue when v_to is null or v_to = t.owner_id;
    begin
      perform private.help_ask(t.owner_id, p_at, t.lead_id, 'Rescue call: ' || t.title || ', late since '
                || private.day_words(private.local_day(t.due)) || '. Please call the customer.', '{}', v_to);
    exception when others then
      continue;
    end;
    update public.tasks set rescued_at = p_at where id = t.id;
    perform private.notify(null, t.owner_id, 'task', t.title, 'Late since ' || private.day_words(private.local_day(t.due)) || ': '
              || private.staff_name(v_to) || ' will call the customer', 'tasks', t.id);
    v_n := v_n + 1;
  end loop;
  return v_n;
end $$;

-- ============================================================ 12. spot checks (every Monday)
-- Arka picks 2 Connected calls or visits of each person who works leads, from the last 7 days, at random; the one
-- who watches the sales team calls those customers and picks Confirmed, Nobody came or called, Not happy, or Not
-- reached. Anything but Confirmed and Not reached goes to the CEO. Not a task on the lead: the lead's next action
-- stays what it is.
create table if not exists public.spot_checks (
  id          uuid primary key default gen_random_uuid(),
  lead_id     uuid not null references public.leads (id) on delete cascade,
  timeline_id bigint references public.timeline (id) on delete set null,
  staff_id    uuid not null references public.staff (id),
  checker_id  uuid not null references public.staff (id),
  what        text not null check (what in ('call', 'visit')),
  happened_at timestamptz not null,
  picked_at   timestamptz not null,
  result      text check (result in ('confirmed', 'nobody_came', 'not_happy', 'not_reached')),
  note        text,
  done_by     uuid references public.staff (id),
  done_at     timestamptz,
  unique (timeline_id)
);
create index if not exists spot_checks_open on public.spot_checks (checker_id, picked_at) where done_at is null;
create index if not exists spot_checks_staff on public.spot_checks (staff_id, picked_at desc);

alter table public.spot_checks enable row level security;
revoke all on public.spot_checks from anon, authenticated;
grant select on public.spot_checks to authenticated;
drop policy if exists spot_checks_read on public.spot_checks;
create policy spot_checks_read on public.spot_checks for select to authenticated using (
  checker_id = public.current_staff_id() or public.has_right('leads.all') or public.has_right('view.all')
  or public.has_right('leads.watch'));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'spot_checks') then
    alter publication supabase_realtime add table public.spot_checks;
  end if;
end
$do$;

create or replace function private.spot_word(p text) returns text
language sql immutable as $$
  select case p when 'confirmed' then 'confirmed' when 'nobody_came' then 'nobody came or called' when 'not_happy' then 'not happy'
                when 'not_reached' then 'not reached' end
$$;

create or replace function private.spot_checks_pick(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_n   int := coalesce((private.fu()->>'spot_checks_per_week')::int, 2);
  s     record;
  x     record;
  v_chk uuid;
  v_got int := 0;
begin
  if v_n <= 0 or not private.fu_on() then return 0; end if;
  for s in select st.id from public.staff st
            where st.active and private.works_leads(st.id) and st.id is distinct from private.ceo() order by st.name, st.id loop
    v_chk := coalesce((select c.id from public.staff c where c.active and c.id <> s.id and private.can(c.id, 'leads.watch')
                        order by c.name, c.id limit 1), private.ceo());
    continue when v_chk is null or v_chk = s.id;
    for x in select t.id, t.lead_id, t.at, t.kind
               from public.timeline t join public.leads l on l.id = t.lead_id
              where t.by_staff = s.id and t.at >= p_at - interval '7 days' and t.at < p_at
                and ((t.kind = 'call' and t.result = 'talked') or (t.kind = 'visit' and coalesce(t.result, 'met') = 'met')
                     or (t.kind = 'survey' and t.result = 'met'))
                and l.status in ('open', 'later', 'won')
                and not exists (select 1 from public.spot_checks c where c.timeline_id = t.id)
                and not exists (select 1 from public.spot_checks c where c.lead_id = t.lead_id and c.picked_at > p_at - interval '30 days')
              order by random() limit v_n loop
      insert into public.spot_checks (lead_id, timeline_id, staff_id, checker_id, what, happened_at, picked_at)
      values (x.lead_id, x.id, s.id, v_chk, case when x.kind = 'call' then 'call' else 'visit' end, x.at, p_at)
      on conflict (timeline_id) do nothing;
      v_got := v_got + 1;
    end loop;
  end loop;
  if v_got > 0 then
    perform private.notify(null, c.checker_id, 'task', 'Spot checks', count(*) || ' to call this week', 'spot_checks', null)
       from public.spot_checks c where c.picked_at = p_at group by c.checker_id;
  end if;
  return v_got;
end $$;

create or replace function private.spot_check_done(p_by uuid, p_at timestamptz, p_check uuid, p_result text, p_note text default null)
returns public.spot_checks
language plpgsql security definer set search_path = public as $$
declare c public.spot_checks%rowtype;
begin
  select * into c from public.spot_checks where id = p_check for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.checker_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(c.done_at is null, 'check_done');
  perform private.need(p_result in ('confirmed', 'nobody_came', 'not_happy', 'not_reached'), 'invalid_value');
  perform private.need(p_result in ('confirmed', 'not_reached') or nullif(btrim(p_note), '') is not null, 'note_required');
  update public.spot_checks set result = p_result, note = nullif(btrim(p_note), ''), done_by = p_by, done_at = p_at
   where id = c.id returning * into c;
  perform private.log_event(p_by, p_at, 'note', 'Spot check by ' || private.staff_name(p_by) || ' of the ' || c.what || ' by '
            || private.staff_name(c.staff_id) || ' on ' || private.day_words(private.local_day(c.happened_at)) || ': '
            || private.spot_word(p_result), p_lead => c.lead_id, p_note => c.note, p_ref_table => 'spot_checks', p_ref_id => c.id,
            p_detail => jsonb_build_object('spot_check', c.id, 'result', p_result, 'staff_id', c.staff_id));
  if p_result in ('nobody_came', 'not_happy') then
    perform private.notify(p_by, private.ceo(), 'task', 'Spot check: ' || (select name from public.leads where id = c.lead_id),
              'The ' || c.what || ' by ' || private.staff_name(c.staff_id) || ': ' || private.spot_word(p_result)
              || coalesce('. ' || c.note, ''), 'leads', c.lead_id);
  end if;
  return c;
end $$;

create or replace function public.spot_check_done(p_check uuid, p_result text, p_note text default null) returns public.spot_checks
language sql security definer set search_path = public as $$
  select * from private.spot_check_done(public.current_staff_id(), now(), p_check, p_result, p_note)
$$;

-- The checks waiting, with the lead and the person checked (for the checker, the CEO and the watchers).
create or replace function public.spot_checks_open() returns table (id uuid, lead_id uuid, lead_name text, phone text, staff_id uuid,
  staff_name text, what text, happened_at timestamptz, picked_at timestamptz)
language sql stable security definer set search_path = public as $$
  select c.id, c.lead_id, l.name, l.phones[1], c.staff_id, private.staff_name(c.staff_id), c.what, c.happened_at, c.picked_at
    from public.spot_checks c join public.leads l on l.id = c.lead_id
   where c.done_at is null and c.checker_id = public.current_staff_id()
   order by c.picked_at, l.name
$$;

-- ============================================================ 13. the scorecard (every Monday, for the CEO and the watchers)
-- Per person who works leads, for a span: follow-ups due, done by their due day, moved by us, late now, calls and
-- the typed ones, first calls and their speed, visits met, leads closed (Lost, Nurture), spot checks and the ones
-- flagged. Everyone else sees only their own row.
create or replace function private.scorecard(p_viewer uuid, p_from timestamptz, p_to timestamptz, p_at timestamptz)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int)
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
       and ((x.kind = 'call' and x.verified is false) or x.detail ? 'typed_try')),
    (select count(*)::int from public.tasks t where t.kind = 'first_call' and t.status = 'done' and t.done_by = s.id
       and t.done_at >= p_from and t.done_at < p_to),
    (select (percentile_cont(0.5) within group (order by extract(epoch from (t.done_at - t.created_at)) / 60))::int
       from public.tasks t where t.kind = 'first_call' and t.status = 'done' and t.done_by = s.id
        and t.done_at >= p_from and t.done_at < p_to),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.at >= p_from and x.at < p_to
       and ((x.kind = 'visit' and coalesce(x.result, 'met') = 'met') or (x.kind = 'survey' and x.result = 'met'))),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'status' and x.at >= p_from and x.at < p_to
       and x.detail->>'status' in ('lost', 'not_a_fit')),
    (select count(*)::int from public.timeline x where x.by_staff = s.id and x.kind = 'status' and x.at >= p_from and x.at < p_to
       and x.detail->>'status' = 'later'),
    (select count(*)::int from public.spot_checks c where c.staff_id = s.id and c.done_at >= p_from and c.done_at < p_to
       and c.result in ('confirmed', 'nobody_came', 'not_happy')),
    (select count(*)::int from public.spot_checks c where c.staff_id = s.id and c.done_at >= p_from and c.done_at < p_to
       and c.result in ('nobody_came', 'not_happy'))
    from public.staff s
   where s.active and private.works_leads(s.id)
     and (s.id = p_viewer or private.can(p_viewer, 'leads.all') or private.can(p_viewer, 'view.all') or private.can(p_viewer, 'leads.watch'))
   order by s.name, s.id
$$;

-- p_from, p_to: days (p_to included); by default the last 7 days to yesterday.
create or replace function public.scorecard(p_from date default null, p_to date default null)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int)
language sql stable security definer set search_path = public as $$
  select * from private.scorecard(public.current_staff_id(),
           private.local_at(coalesce(p_from, private.local_day(now()) - 7), '00:00'),
           private.local_at(coalesce(p_to, private.local_day(now()) - 1) + 1, '00:00'), now())
$$;

-- ============================================================ 14. the scheduled runs (Supabase pg_cron)
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('arka-follow-ups-rescue', '23 * * * *', 'select private.follow_ups_rescue()');   -- hourly
    perform cron.schedule('arka-spot-checks', '37 4 * * 1', 'select private.spot_checks_pick()');          -- Monday 10:07 am IST
  end if;
end
$do$;

-- ============================================================ 15. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('task_move', 'lead_mark_later', 'lead_mark_lost', 'spot_check_done',
              'spot_checks_open', 'scorecard')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('setting_spec', 'setting_spec_b17', 'fu', 'fu_on', 'working_days_after',
              'next_working_day_end', 'task_due_day', 'spoke_since', 'move_words', 'task_due_first', 'task_wake_waiting',
              'task_move', 'said_values', 'said_word', 'proposal_for', 'proposal_for_b16', 'lead_log', 'lead_log_b15',
              'lead_close', 'lead_close_b16', 'task_done', 'task_done_b14', 'collect_booking_follow', 'lead_refresh',
              'needs_attention', 'follow_ups_rescue', 'spot_word', 'spot_checks_pick', 'spot_check_done', 'scorecard')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
