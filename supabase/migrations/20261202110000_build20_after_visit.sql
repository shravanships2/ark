-- Build 20, section 25 of docs/leads-visits-quotes.md (requests R86 and R87, approved and locked 1 Dec 2026,
-- 10:56 pm; built at request R89): after the visit, the feedback call, one owner, cover calls.
--   Part 1. Visit feedback: a task of the telecaller's made by Arka when a meeting ends; one result.
--   Part 2. One owner: the brief is worked out by the app from what the calls collect (no new data).
--   Part 3. The cover call: one call by the telecaller on an executive's follow-up, through the cover that leave
--           cover already uses (tasks.cover_id): by itself when a follow-up is 2 working days late (3 a day for
--           each executive), or asked by the executive (2 open). Her logged call closes the follow-up and the next
--           action goes back to the executive (next_step_owner): the lead never changes hands.
--   Part 4. Give up the lead, in place of Take it.
-- The weekly spot checks stay only for typed talks. lead_hand_back keeps its signature: Try once asks a cover call,
-- Take it gives the lead up.

-- ============================================================ 1. kinds
alter table public.tasks drop constraint if exists tasks_kind_check;
alter table public.tasks add constraint tasks_kind_check check (kind = any (array[
  'first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'visit', 'assign_visit',
  'quote', 'help_request', 'site_check', 'collection', 'cheque_bounced', 'job_step', 'document', 'fix',
  'cancel_paperwork', 'stock_return', 'refund', 'service', 'other', 'whatsapp', 'meeting', 'find_number',
  'issue', 'check', 'message', 'collect_booking', 'visit_feedback']));

alter table public.timeline drop constraint if exists timeline_kind_check;
alter table public.timeline add constraint timeline_kind_check check (kind = any (array[
  'created', 'details', 'call', 'visit', 'note', 'stage', 'status', 'assigned', 'help', 'survey',
  'site_check', 'requirement', 'quote', 'task', 'won', 'step', 'person', 'document', 'payment', 'loan',
  'cancel', 'ticket', 'whatsapp', 'office_visit', 'enquiry', 'reminder', 'next_action',
  'issue', 'wait', 'given', 'trip', 'message', 'feedback']));

-- the cover of a task: why (leave, late, asked), when it started, who asked, and why he asked
alter table public.tasks
  add column if not exists cover_kind text check (cover_kind in ('leave', 'late', 'asked')),
  add column if not exists cover_at timestamptz,
  add column if not exists cover_by uuid references public.staff (id),
  add column if not exists cover_reason text check (cover_reason in ('at_site', 'no_pickup', 'asked_office'));

create or replace function private.concern_word(p text) returns text
language sql immutable as $$
  select case p when 'price' then 'price' when 'trust' then 'trust' when 'money' then 'loan or money' when 'family' then 'family to decide'
                when 'technical' then 'technical' when 'other' then 'other' end
$$;

create or replace function private.cover_word(p text) returns text
language sql immutable as $$
  select case p when 'at_site' then 'at a site all day' when 'no_pickup' then 'does not pick up my calls'
                when 'asked_office' then 'asked for the office' end
$$;

create or replace function private.vf() returns jsonb
language sql stable security definer set search_path = public as $$
  select '{"on": true, "due_before": "16:00", "next_day_by": "13:00", "tries": 3, "try_days": 2, "concern_days": 2}'::jsonb
         || coalesce(private.crm()->'visit_feedback', '{}'::jsonb)
$$;

create or replace function private.cover_settings() returns jsonb
language sql stable security definer set search_path = public as $$
  select '{"per_day": 3, "asked_open": 2}'::jsonb || coalesce(private.crm()->'cover', '{}'::jsonb)
$$;

-- Who makes the feedback call and the cover calls for an executive: the lead's telecaller, else the one who takes new
-- leads (Settings, Sales), else whoever watches the sales team, else the CEO; never the executive himself.
create or replace function private.office_caller(p_lead uuid, p_exec uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select l.telecaller_id from public.leads l join public.staff s on s.id = l.telecaller_id and s.active
      where l.id = p_lead and l.telecaller_id is distinct from p_exec),
    (select s.id from public.staff s where s.active and s.id is distinct from p_exec
        and s.id = private.as_uuid(private.crm()->>'default_telecaller')),
    (select s.id from public.staff s where s.active and s.id is distinct from p_exec and private.can(s.id, 'leads.watch')
      order by s.name, s.id limit 1),
    case when private.ceo() is distinct from p_exec then private.ceo() end)
$$;

-- ============================================================ 2. Part 1: the feedback call after a visit
create table public.visit_feedback (
  id                uuid primary key default gen_random_uuid(),
  booking_id        uuid not null unique references public.survey_bookings (id) on delete cascade,
  lead_id           uuid not null references public.leads (id) on delete cascade,
  executive_id      uuid references public.staff (id),
  caller_id         uuid not null references public.staff (id),
  task_id           uuid references public.tasks (id) on delete set null,
  made_at           timestamptz not null,
  due_at            timestamptz not null,
  tries             int not null default 0 check (tries >= 0),
  result            text check (result in ('went_well', 'concern', 'did_not_happen', 'not_reached', 'booked', 'closed')),
  concern           text check (concern in ('price', 'trust', 'money', 'family', 'technical', 'other')),
  note              text,
  call_id           uuid references public.call_records (id) on delete set null,
  done_by           uuid references public.staff (id),
  done_at           timestamptz,
  concern_closed_at timestamptz,
  decision          text check (decision in ('happened', 'not_happened')),
  decided_by        uuid references public.staff (id),
  decided_at        timestamptz,
  check (result is distinct from 'concern' or concern is not null)
);
create index visit_feedback_lead on public.visit_feedback (lead_id, made_at desc);
create index visit_feedback_open on public.visit_feedback (caller_id) where result is null;

alter table public.visit_feedback enable row level security;
revoke all on public.visit_feedback from anon, authenticated;
grant select on public.visit_feedback to authenticated;
-- those who work the lead see it; a visit the customer says did not happen only the caller and the CEO see (and View
-- everything, read only), until the CEO decides
create policy visit_feedback_read on public.visit_feedback for select to authenticated using (
  public.has_right('view.all') or public.has_right('leads.all') or caller_id = public.current_staff_id()
  or (public.can_see_lead(lead_id) and (result is distinct from 'did_not_happen' or decision is not null)));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'visit_feedback') then
    alter publication supabase_realtime add table public.visit_feedback;
  end if;
end
$do$;

-- When a meeting ends (End the meeting, or the 8:30 pm close): one feedback call, due the same working day when the
-- meeting ended before 4 pm, else by 1 pm the next working day. Not for a closed lead.
create or replace function private.visit_feedback_make() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  vf       jsonb := private.vf();
  s        jsonb := private.att_settings();
  l        public.leads%rowtype;
  v_caller uuid;
  v_day    date;
  v_due    timestamptz;
  v_task   uuid;
begin
  if new.meeting_ended_at is null or old.meeting_ended_at is not null then return new; end if;
  if coalesce((vf->>'on')::boolean, true) is false then return new; end if;
  if exists (select 1 from public.visit_feedback where booking_id = new.id) then return new; end if;
  select * into l from public.leads where id = new.lead_id;
  if not found or l.status not in ('open', 'later') then return new; end if;
  v_caller := private.office_caller(new.lead_id, new.executive_id);
  if v_caller is null then return new; end if;
  v_day := private.local_day(new.meeting_ended_at);
  if private.is_working_day(v_day, s) and new.meeting_ended_at < private.local_at(v_day, (vf->>'due_before')::time) then
    v_due := private.local_at(v_day, coalesce(s->>'office_end', '19:00')::time);
  else
    v_due := private.local_at(private.working_day_from(v_day + 1), (vf->>'next_day_by')::time);
  end if;
  v_task := private.task_new(new.executive_id, new.meeting_ended_at, 'visit_feedback', 'Visit feedback', v_due, v_caller,
              p_lead => new.lead_id, p_reason => 'Visit by ' || coalesce(private.staff_name(new.executive_id), 'the office')
                                                || ', ' || private.day_words(v_day),
              p_ref_table => 'survey_bookings', p_ref_id => new.id);
  insert into public.visit_feedback (booking_id, lead_id, executive_id, caller_id, task_id, made_at, due_at)
  values (new.id, new.lead_id, new.executive_id, v_caller, v_task, new.meeting_ended_at, v_due);
  return new;
end $$;

create trigger survey_bookings_feedback after update of meeting_ended_at on public.survey_bookings
  for each row execute function private.visit_feedback_make();

-- A booking needs no feedback call: the lead won closes it; a lead closed otherwise closes it too.
create or replace function private.visit_feedback_lead_closed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('won', 'lost', 'not_a_fit') then
    update public.tasks set status = 'cancelled', outcome = case when new.status = 'won' then 'Booked' else 'The lead closed' end,
           done_at = now()
     where lead_id = new.id and kind = 'visit_feedback' and status = 'open';
    update public.visit_feedback set result = case when new.status = 'won' then 'booked' else 'closed' end, done_at = now()
     where lead_id = new.id and result is null;
  end if;
  return new;
end $$;

create trigger leads_feedback_closed after update of status on public.leads
  for each row execute function private.visit_feedback_lead_closed();

-- A Connected talk with the customer after the feedback call closes the concern it raised.
create or replace function private.concern_close() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.lead_id is not null and new.kind = 'call' and new.result = 'talked' then
    update public.visit_feedback set concern_closed_at = new.at
     where lead_id = new.lead_id and result = 'concern' and concern_closed_at is null and done_at < new.at;
  end if;
  return new;
end $$;

create trigger timeline_concern_close after insert on public.timeline
  for each row execute function private.concern_close();

-- She picks one result. Went well: one line. Has a concern: pinned on the lead, the executive's next follow-up due the
-- next working day at the latest. Did not happen: to the CEO only. No answer: a try; after 3 tries in 2 working
-- days, Not reached. p_call: the call from the call log (it and its conversation are logged).
create or replace function private.visit_feedback_record(p_by uuid, p_at timestamptz, p_feedback uuid, p_result text,
  p_concern text default null, p_note text default null, p_call uuid default null) returns public.visit_feedback
language plpgsql security definer set search_path = public as $$
declare
  vf     jsonb := private.vf();
  f      public.visit_feedback%rowtype;
  t      public.tasks%rowtype;
  l      public.leads%rowtype;
  u      public.tasks%rowtype;
  v_note text := nullif(btrim(left(coalesce(p_note, ''), 200)), '');
  v_head uuid;
  v_line bigint;
  v_by   timestamptz;
  v_soon timestamptz;
  v_word text;
  v_exec uuid;
begin
  select * into f from public.visit_feedback where id = p_feedback for update;
  if not found then raise exception 'not_found'; end if;
  select * into t from public.tasks where id = f.task_id;
  perform private.need(f.caller_id = p_by or t.cover_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(f.result is null, 'feedback_done');
  perform private.need(p_result in ('went_well', 'concern', 'did_not_happen', 'no_answer'), 'invalid_value');
  perform private.need(p_result <> 'concern' or p_concern in ('price', 'trust', 'money', 'family', 'technical', 'other'), 'concern_required');
  perform private.need(p_result <> 'concern' or p_concern <> 'other' or v_note is not null, 'note_required');
  select * into l from public.leads where id = f.lead_id;
  if p_call is not null then
    select coalesce(c.conversation_id, c.id) into v_head from public.call_records c
     where c.id = p_call and (c.lead_id is null or c.lead_id = f.lead_id);
    perform private.need(v_head is not null, 'not_found');
  end if;

  if p_result = 'no_answer' then
    f.tries := f.tries + 1;
    if f.tries >= (vf->>'tries')::int
       or p_at >= private.local_at(private.working_days_after(private.local_day(f.made_at), (vf->>'try_days')::int) + 1, '00:00') then
      update public.visit_feedback set tries = f.tries, result = 'not_reached', done_by = p_by, done_at = p_at
       where id = f.id returning * into f;
      perform private.task_close(p_by, p_at, f.task_id, 'done', 'Not reached after ' || f.tries || ' tries');
      v_line := private.log_event(p_by, p_at, 'feedback', 'Visit feedback: not reached after ' || f.tries || ' tries',
                  p_lead => f.lead_id, p_result => 'not_reached', p_ref_table => 'visit_feedback', p_ref_id => f.id,
                  p_detail => jsonb_build_object('feedback', 'not_reached', 'booking_id', f.booking_id, 'tries', f.tries));
    else
      update public.visit_feedback set tries = f.tries where id = f.id returning * into f;
      update public.tasks set due_at = private.office_add(p_at, 120) where id = f.task_id and status = 'open';
      v_line := private.log_event(p_by, p_at, 'feedback', 'Visit feedback: no answer, try ' || f.tries,
                  p_lead => f.lead_id, p_result => 'no_answer', p_ref_table => 'visit_feedback', p_ref_id => f.id,
                  p_detail => jsonb_build_object('feedback', 'no_answer', 'booking_id', f.booking_id, 'tries', f.tries),
                  p_verified => v_head is not null);
    end if;
    if v_head is not null then
      update public.call_records set status = case when status = 'to_log' then 'logged' else status end,
             timeline_id = coalesce(timeline_id, v_line), lead_id = coalesce(lead_id, f.lead_id), task_id = coalesce(task_id, f.task_id)
       where id = v_head or conversation_id = v_head;
    end if;
    return f;
  end if;

  update public.visit_feedback set result = p_result, concern = case when p_result = 'concern' then p_concern end, note = v_note,
         call_id = v_head, done_by = p_by, done_at = p_at
   where id = f.id returning * into f;
  if p_result = 'did_not_happen' then
    -- to the CEO only, until he decides: no line on the lead
    perform private.task_close(p_by, p_at, f.task_id, 'done', 'To the CEO');
    perform private.notify(p_by, private.ceo(), 'task', 'Visit not confirmed: ' || l.name,
              'The customer says the visit by ' || coalesce(private.staff_name(f.executive_id), 'the executive')
              || ' of ' || private.day_words(private.local_day(f.made_at)) || ' did not happen' || coalesce(': ' || v_note, '.'),
              'leads', f.lead_id);
  else
    v_word := case when p_result = 'went_well' then 'went well' else 'concern, ' || private.concern_word(p_concern) end;
    v_line := private.log_event(p_by, p_at, 'feedback', 'Visit feedback by ' || private.staff_name(p_by) || ': ' || v_word,
                p_lead => f.lead_id, p_note => v_note, p_result => p_result, p_ref_table => 'visit_feedback', p_ref_id => f.id,
                p_detail => jsonb_build_object('feedback', p_result, 'concern', p_concern, 'booking_id', f.booking_id),
                p_verified => v_head is not null);
    perform private.task_close(p_by, p_at, f.task_id, 'done',
              case when p_result = 'went_well' then 'Went well' else 'Concern: ' || private.concern_word(p_concern) end);
    if p_result = 'concern' then
      v_exec := coalesce(l.owner_id, f.executive_id);
      v_by := private.next_working_day_end(p_at);
      v_soon := private.local_at(private.working_day_from(private.local_day(p_at) + 1), '11:00');
      select * into u from public.tasks x
       where x.lead_id = f.lead_id and x.status = 'open' and x.kind = any (private.follow_up_kinds() || array['collect_booking'])
       order by x.due_at, x.id limit 1;
      if found then
        if u.due_at > v_by then
          update public.tasks set due_at = v_soon, due_first = least(coalesce(due_first, v_soon), v_soon),
                 reason = 'Concern: ' || private.concern_word(p_concern)
           where id = u.id;
        end if;
      elsif v_exec is not null and l.status in ('open', 'later') then
        perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || l.name, v_soon, v_exec, p_lead => f.lead_id,
                  p_reason => 'Concern: ' || private.concern_word(p_concern));
      end if;
      perform private.notify(p_by, v_exec, 'task', 'Concern: ' || private.concern_word(p_concern) || ', ' || l.name,
                coalesce(v_note, 'From the visit feedback call'), 'leads', f.lead_id);
    end if;
  end if;
  if v_head is not null then
    update public.call_records set status = 'logged', timeline_id = coalesce(timeline_id, v_line),
           lead_id = coalesce(lead_id, f.lead_id), task_id = coalesce(task_id, f.task_id)
     where id = v_head or conversation_id = v_head;
  end if;
  return f;
end $$;

create or replace function public.visit_feedback_record(p_feedback uuid, p_result text, p_concern text default null,
  p_note text default null, p_call uuid default null) returns public.visit_feedback
language sql security definer set search_path = public as $$
  select * from private.visit_feedback_record(public.current_staff_id(), now(), p_feedback, p_result, p_concern, p_note, p_call)
$$;

-- The CEO decides a visit the customer says did not happen. Not happened: one line on the lead, the executive is told,
-- the scorecard counts it. Happened: nothing more is shown.
create or replace function private.visit_dispute_decide(p_by uuid, p_at timestamptz, p_feedback uuid, p_happened boolean,
  p_note text default null) returns public.visit_feedback
language plpgsql security definer set search_path = public as $$
declare
  f public.visit_feedback%rowtype;
begin
  perform private.need(private.can(p_by, 'leads.all'), 'not_allowed');
  select * into f from public.visit_feedback where id = p_feedback for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(f.result = 'did_not_happen', 'invalid_value');
  perform private.need(f.decision is null, 'decided_already');
  perform private.need(p_happened is not null, 'invalid_value');
  update public.visit_feedback set decision = case when p_happened then 'happened' else 'not_happened' end, decided_by = p_by,
         decided_at = p_at
   where id = f.id returning * into f;
  if not p_happened then
    perform private.log_event(p_by, p_at, 'feedback', 'Visit of ' || private.day_words(private.local_day(f.made_at))
              || ' by ' || coalesce(private.staff_name(f.executive_id), 'the executive') || ' marked as not done by '
              || private.staff_name(p_by), p_lead => f.lead_id, p_note => nullif(btrim(p_note), ''), p_result => 'not_happened',
              p_ref_table => 'visit_feedback', p_ref_id => f.id,
              p_detail => jsonb_build_object('feedback', 'not_happened', 'booking_id', f.booking_id));
    perform private.notify(p_by, f.executive_id, 'task', 'Visit marked as not done',
              (select name from public.leads where id = f.lead_id) || ', ' || private.day_words(private.local_day(f.made_at))
              || coalesce(': ' || nullif(btrim(p_note), ''), ''), 'leads', f.lead_id);
  end if;
  return f;
end $$;

create or replace function public.visit_dispute_decide(p_feedback uuid, p_happened boolean, p_note text default null)
returns public.visit_feedback
language sql security definer set search_path = public as $$
  select * from private.visit_dispute_decide(public.current_staff_id(), now(), p_feedback, p_happened, p_note)
$$;

-- ============================================================ 3. Part 3: the cover call
-- The cover ends with its time (apply_cover clears it); its kind stays on the task for the scorecard.

-- Asked by the executive: one of his follow-ups goes on the office caller's day until p_until, with why.
create or replace function private.cover_ask(p_by uuid, p_at timestamptz, p_task uuid, p_why text, p_until timestamptz)
returns public.tasks
language plpgsql security definer set search_path = public as $$
declare
  c    jsonb := private.cover_settings();
  t    public.tasks%rowtype;
  v_to uuid;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.owner_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(t.status = 'open' and t.lead_id is not null
                       and t.kind = any (private.follow_up_kinds() || array['collect_booking']), 'invalid_value');
  perform private.need(t.cover_id is null or t.cover_until <= p_at, 'covered_already');
  perform private.need(p_why in ('at_site', 'no_pickup', 'asked_office'), 'invalid_value');
  perform private.need(p_until > p_at, 'date_in_past');
  perform private.need(p_until <= private.local_at(private.working_days_after(private.local_day(p_at), 3) + 1, '00:00'), 'too_far');
  perform private.need((select count(*) from public.tasks x where x.owner_id = t.owner_id and x.status = 'open' and x.cover_kind = 'asked'
                          and x.cover_id is not null and x.cover_until > p_at) < (c->>'asked_open')::int, 'covers_full');
  v_to := private.office_caller(t.lead_id, t.owner_id);
  perform private.need(v_to is not null, 'not_allowed');
  update public.tasks set cover_id = v_to, cover_until = p_until, cover_kind = 'asked', cover_at = p_at, cover_by = p_by,
         cover_reason = p_why, due_at = least(due_at, p_until - interval '1 minute')
   where id = t.id returning * into t;
  perform private.log_event(p_by, p_at, 'help', 'Cover call asked by ' || private.staff_name(p_by) || ': ' || private.cover_word(p_why)
            || ', by ' || private.day_words(private.local_day(p_until)) || ' ' || private.clock(p_until),
            p_lead => t.lead_id, p_ref_table => 'tasks', p_ref_id => t.id,
            p_detail => jsonb_build_object('cover', 'asked', 'reason', p_why, 'to', v_to, 'until', p_until));
  perform private.notify(p_by, v_to, 'task', 'Cover call: ' || (select name from public.leads where id = t.lead_id),
            private.staff_name(p_by) || ': ' || private.cover_word(p_why) || '. By ' || private.day_words(private.local_day(p_until))
            || ' ' || private.clock(p_until) || '.', 'leads', t.lead_id);
  return t;
end $$;

create or replace function public.cover_ask(p_task uuid, p_why text, p_until timestamptz) returns public.tasks
language sql security definer set search_path = public as $$
  select * from private.cover_ask(public.current_staff_id(), now(), p_task, p_why, p_until)
$$;

-- By itself, each working morning: for each executive, up to 3 of his follow-ups 2 working days late (or more) go on
-- the office caller's day as cover calls until the end of the day; the oldest first, one not covered before first.
-- The rest stay on Needs attention.
create or replace function private.covers_late(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  c       jsonb := private.cover_settings();
  v_today date := private.local_day(p_at);
  v_end   timestamptz := private.local_at(v_today + 1, '00:00');
  o       record;
  x       record;
  v_n     int;
  v_got   int := 0;
  v_names text;
begin
  if not private.fu_on() or (c->>'per_day')::int <= 0 or not private.is_working_day(v_today, private.att_settings()) then return 0; end if;
  for o in select distinct t.owner_id from public.tasks t join public.leads l on l.id = t.lead_id
            where t.status = 'open' and t.kind = any (private.follow_up_kinds() || array['collect_booking'])
              and t.waits_on is null and t.owner_id is not null and t.due_at < p_at and l.status in ('open', 'later')
              and private.working_days_after(private.local_day(private.task_due_day(t.due_at, t.due_first)), (f->>'rescue_after_days')::int) <= v_today loop
    v_n := (c->>'per_day')::int - (select count(*)::int from public.tasks y where y.owner_id = o.owner_id and y.cover_kind = 'late'
                                      and y.cover_at >= private.local_at(v_today, '00:00'));
    continue when v_n <= 0;
    for x in select t.id, t.lead_id from public.tasks t join public.leads l on l.id = t.lead_id
              where t.owner_id = o.owner_id and t.status = 'open' and t.kind = any (private.follow_up_kinds() || array['collect_booking'])
                and t.waits_on is null and t.due_at < p_at and l.status in ('open', 'later')
                and (t.cover_id is null or t.cover_until <= p_at)
                and private.working_days_after(private.local_day(private.task_due_day(t.due_at, t.due_first)), (f->>'rescue_after_days')::int) <= v_today
              order by (t.cover_kind = 'late') nulls first, private.task_due_day(t.due_at, t.due_first), t.id
              limit v_n loop
      update public.tasks set cover_id = private.office_caller(x.lead_id, o.owner_id), cover_until = v_end, cover_kind = 'late',
             cover_at = p_at, cover_by = null, cover_reason = null
       where id = x.id and private.office_caller(x.lead_id, o.owner_id) is not null;
      if found then v_got := v_got + 1; end if;
    end loop;
  end loop;
  if v_got > 0 then
    for o in select t.cover_id as to_staff, count(*)::int as n,
                    string_agg(distinct private.staff_name(t.owner_id), ', ') as names
               from public.tasks t where t.cover_kind = 'late' and t.cover_at = p_at group by t.cover_id loop
      perform private.notify(null, o.to_staff, 'task', 'Late with the team',
                o.n || case when o.n = 1 then ' follow-up' else ' follow-ups' end || ' 2 working days late (' || o.names
                || '): cover calls today.', null, null);
    end loop;
  end if;
  return v_got;
end $$;

-- The daily job of Build 19 keeps its marks and notices, in the words of the cover calls, and then makes the covers.
create or replace function private.follow_ups_rescue(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  f       jsonb := private.fu();
  v_today date := private.local_day(p_at);
  v_ids   uuid[];
  v_own   uuid[];
  o       record;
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
  for o in select u.owner_id, count(*)::int as n from unnest(v_own) u(owner_id) group by u.owner_id loop
    perform private.notify(null, o.owner_id, 'task', 'Late 2 working days',
              o.n || case when o.n = 1 then ' follow-up is' else ' follow-ups are' end || ' 2 working days late. The office makes cover calls on some today.',
              null, null);
  end loop;
  perform private.covers_late(p_at);
  return cardinality(v_ids);
end $$;

-- ============================================================ 4. Part 4: Give up the lead
-- Rare and on purpose: the lead goes to the office caller, with a call to give it to another executive or keep it; the
-- CEO is told of each one.
create or replace function private.lead_give_up(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_note text default null)
returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  l      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_note text := nullif(btrim(left(coalesce(p_note, ''), 300)), '');
  v_to   uuid;
  v_why  text;
begin
  perform private.need(l.status in ('open', 'later'), 'lead_closed');
  perform private.need(p_reason in ('too_far', 'wants_other', 'long_leave', 'other'), 'invalid_value');
  perform private.need(p_reason <> 'other' or v_note is not null, 'reason_required');
  perform private.need(l.owner_id = p_by
                       or exists (select 1 from public.tasks x where x.lead_id = p_lead and x.status = 'open' and x.owner_id = p_by
                                     and x.kind = any (private.follow_up_kinds() || array['collect_booking', 'meeting'])),
                       'not_allowed');
  v_to := private.office_caller(p_lead, p_by);
  perform private.need(v_to is not null, 'not_allowed');
  v_why := case p_reason when 'too_far' then 'too far' when 'wants_other' then 'the customer wants someone else'
                         when 'long_leave' then 'on long leave' else v_note end
           || case when p_reason <> 'other' and v_note is not null then ': ' || v_note else '' end;
  perform private.tasks_cancel(p_by, p_at, 'Given up by ' || private.staff_name(p_by), p_lead => p_lead,
            p_kinds => private.follow_up_kinds() || array['collect_booking', 'meeting']);
  perform private.lead_assign(p_by, p_at, p_lead, v_to, null, 'Given up: ' || v_why);
  perform private.task_new(p_by, p_at, 'follow_up', 'Give to an executive', private.office_time(p_at + interval '10 minutes'), v_to,
            p_lead => p_lead, p_reason => 'Given up by ' || private.staff_name(p_by) || ': ' || v_why);
  perform private.log_event(p_by, p_at, 'help', 'Given up by ' || private.staff_name(p_by) || ': ' || v_why, p_lead => p_lead,
            p_detail => jsonb_build_object('give_up', p_reason, 'to', v_to));
  perform private.notify(p_by, v_to, 'lead_moved', 'Given up: ' || l.name, private.staff_name(p_by) || ': ' || v_why, 'leads', p_lead);
  if private.ceo() is distinct from v_to then
    perform private.notify(p_by, private.ceo(), 'lead_moved', 'Given up: ' || l.name, private.staff_name(p_by) || ': ' || v_why
              || '. With ' || private.staff_name(v_to) || ' now.', 'leads', p_lead);
  end if;
  select * into l from public.leads where id = p_lead;
  return l;
end $$;

create or replace function public.lead_give_up(p_lead uuid, p_reason text, p_note text default null) returns public.leads
language sql security definer set search_path = public as $$
  select * from private.lead_give_up(public.current_staff_id(), now(), p_lead, p_reason, p_note)
$$;

-- Old phones: Hand back keeps its signature. Take it gives the lead up; Try once asks a cover call on the open
-- follow-up (until the end of the next working day), or, with none open, the help request as before.
alter function private.lead_hand_back(uuid, timestamptz, uuid, text, text, text) rename to lead_hand_back_b19;
create function private.lead_hand_back(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_how text default 'take',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v_task uuid;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  l      public.leads%rowtype;
begin
  perform private.need(p_how in ('take', 'try'), 'invalid_value');
  perform private.need(p_reason in ('cant_reach', 'wants_other', 'language', 'too_far', 'too_busy', 'other'), 'invalid_value');
  perform private.need(p_reason <> 'other' or v_note is not null, 'reason_required');
  if p_how = 'take' then
    return private.lead_give_up(p_by, p_at, p_lead,
             case p_reason when 'too_far' then 'too_far' when 'wants_other' then 'wants_other' else 'other' end,
             case when p_reason in ('too_far', 'wants_other') then v_note
                  when p_reason = 'other' then v_note
                  else private.hand_back_word(p_reason) || coalesce(': ' || v_note, '') end);
  end if;
  select x.id into v_task from public.tasks x
   where x.lead_id = p_lead and x.status = 'open' and x.owner_id = p_by
     and x.kind = any (private.follow_up_kinds() || array['collect_booking'])
   order by (x.cover_id is null or x.cover_until <= p_at) desc, x.due_at limit 1;
  if v_task is null then
    return private.lead_hand_back_b19(p_by, p_at, p_lead, p_reason, p_how, p_note);
  end if;
  perform private.cover_ask(p_by, p_at, v_task, case when p_reason = 'too_busy' then 'at_site' when p_reason = 'cant_reach' then 'no_pickup'
                                                     else 'asked_office' end, private.next_working_day_end(p_at));
  select * into l from public.leads where id = p_lead;
  return l;
end $$;

-- ============================================================ 5. spot checks only for typed talks (section 25, decision 6)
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
    for x in select t.id, t.lead_id, t.at
               from public.timeline t join public.leads l on l.id = t.lead_id
              where t.by_staff = s.id and t.at >= p_at - interval '7 days' and t.at < p_at
                and t.kind = 'call' and t.result = 'talked' and t.verified is not true
                and l.status in ('open', 'later', 'won')
                and not exists (select 1 from public.spot_checks c where c.timeline_id = t.id)
                and not exists (select 1 from public.spot_checks c where c.lead_id = t.lead_id and c.picked_at > p_at - interval '30 days')
              order by random() limit v_n loop
      insert into public.spot_checks (lead_id, timeline_id, staff_id, checker_id, what, happened_at, picked_at)
      values (x.lead_id, x.id, s.id, v_chk, 'call', x.at, p_at)
      on conflict (timeline_id) do nothing;
      v_got := v_got + 1;
    end loop;
  end loop;
  if v_got > 0 then
    perform private.notify(null, c.checker_id, 'task', 'Spot checks', count(*) || ' typed talks to check this week', 'spot_checks', null)
       from public.spot_checks c where c.picked_at = p_at group by c.checker_id;
  end if;
  return v_got;
end $$;

-- ============================================================ 6. Needs attention: the concern still open, the visit disputed
alter function private.needs_attention(uuid, uuid, timestamptz) rename to needs_attention_b19;
create function private.needs_attention(p_viewer uuid, p_staff uuid, p_at timestamptz)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language sql stable security definer set search_path = public as $$
  select * from (
    select n.kind, n.lead_id, n.lead_name, n.task_id, n.call_id, n.owner_id, n.owner_name, n.due_at, n.late_minutes,
           case when n.kind = 'attempt_overdue' and n.task_id is not null
                then n.detail || jsonb_build_object('covered', exists (select 1 from public.tasks t where t.id = n.task_id
                                                                        and t.cover_id is not null and t.cover_until > p_at))
                else n.detail end
      from private.needs_attention_b19(p_viewer, p_staff, p_at) n
    union all
    select 'concern_open', f.lead_id, l.name, null::uuid, null::uuid, coalesce(l.owner_id, f.executive_id),
           private.staff_name(coalesce(l.owner_id, f.executive_id)), f.done_at,
           greatest(0, floor(extract(epoch from (p_at - f.done_at)) / 60))::int,
           jsonb_build_object('words', 'Concern: ' || private.concern_word(f.concern) || ', since '
                                       || private.day_words(private.local_day(f.done_at)), 'feedback_id', f.id, 'concern', f.concern,
                              'note', f.note)
      from public.visit_feedback f join public.leads l on l.id = f.lead_id
     where f.result = 'concern' and f.concern_closed_at is null and l.status in ('open', 'later')
       and private.working_days_after(private.local_day(f.done_at), (private.vf()->>'concern_days')::int) <= private.local_day(p_at)
       and private.can(p_viewer, 'leads.all')
       and (p_staff is null or coalesce(l.owner_id, f.executive_id) = p_staff)
    union all
    select 'visit_disputed', f.lead_id, l.name, null::uuid, null::uuid, f.executive_id, private.staff_name(f.executive_id),
           f.done_at, greatest(0, floor(extract(epoch from (p_at - f.done_at)) / 60))::int,
           jsonb_build_object('words', 'The customer says the visit of ' || private.day_words(private.local_day(f.made_at))
                                       || ' did not happen', 'feedback_id', f.id, 'note', f.note, 'booking_id', f.booking_id)
      from public.visit_feedback f join public.leads l on l.id = f.lead_id
     where f.result = 'did_not_happen' and f.decision is null and private.can(p_viewer, 'leads.all')
       and (p_staff is null or f.executive_id = p_staff)) x
   order by x.kind, x.due_at nulls last, x.lead_name
$$;

-- ============================================================ 7. the scorecard: covers asked, covers for being late, visits disputed
drop function if exists public.scorecard(date, date);
alter function private.scorecard(uuid, timestamptz, timestamptz, timestamptz) rename to scorecard_b19;

create function private.scorecard(p_viewer uuid, p_from timestamptz, p_to timestamptz, p_at timestamptz)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int, handed_back int, covers_asked int, covers_late int, visits_disputed int)
language sql stable security definer set search_path = public as $$
  select b.staff_id, b.name, b.due, b.on_time, b.moved_by_us, b.late_now, b.calls, b.typed, b.first_calls, b.first_call_minutes,
    b.visits, b.closed_lost, b.closed_later, b.spot_checked, b.spot_flagged,
    b.handed_back + (select count(*)::int from public.timeline x where x.by_staff = b.staff_id and x.kind = 'help'
                       and x.detail ? 'give_up' and x.at >= p_from and x.at < p_to),
    (select count(*)::int from public.tasks t where t.cover_kind = 'asked' and t.cover_by = b.staff_id
       and t.cover_at >= p_from and t.cover_at < p_to),
    (select count(*)::int from public.tasks t where t.cover_kind = 'late' and t.owner_id = b.staff_id
       and t.cover_at >= p_from and t.cover_at < p_to),
    (select count(*)::int from public.visit_feedback f where f.executive_id = b.staff_id and f.decision = 'not_happened'
       and f.decided_at >= p_from and f.decided_at < p_to)
    from private.scorecard_b19(p_viewer, p_from, p_to, p_at) b
$$;

create function public.scorecard(p_from date default null, p_to date default null)
returns table (staff_id uuid, name text, due int, on_time int, moved_by_us int, late_now int, calls int, typed int,
               first_calls int, first_call_minutes int, visits int, closed_lost int, closed_later int, spot_checked int,
               spot_flagged int, handed_back int, covers_asked int, covers_late int, visits_disputed int)
language sql stable security definer set search_path = public as $$
  select * from private.scorecard(public.current_staff_id(),
           private.local_at(coalesce(p_from, private.local_day(now()) - 7), '00:00'),
           private.local_at(coalesce(p_to, private.local_day(now()) - 1) + 1, '00:00'), now())
$$;

-- ============================================================ 8. the morning job makes the covers too
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('arka-covers-late', '0 5 * * 1-6', 'select private.covers_late()');   -- 10:30 am IST, after the rescue
  end if;
end
$do$;

-- ============================================================ 9. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('visit_feedback_record', 'visit_dispute_decide', 'cover_ask', 'lead_give_up', 'scorecard')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname in ('concern_word', 'cover_word', 'vf', 'cover_settings', 'office_caller',
              'visit_feedback_make', 'visit_feedback_lead_closed', 'concern_close', 'visit_feedback_record', 'visit_dispute_decide',
              'cover_ask', 'covers_late', 'follow_ups_rescue', 'lead_give_up', 'lead_hand_back', 'lead_hand_back_b19',
              'spot_checks_pick', 'needs_attention', 'needs_attention_b19', 'scorecard', 'scorecard_b19')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
