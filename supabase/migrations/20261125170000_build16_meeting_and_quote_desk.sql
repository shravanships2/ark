-- Build 16, parts F2 and Step 2 C (request R39, R40): the end of the meeting and the quote desk
-- (docs/leads-visits-quotes.md, sections 6, 7 and 15). The meeting ends with its two musts, the
-- requirement and the photos (the one way out: the customer did not allow photos, with a reason), how
-- ready the customer is, and what comes next: the quote now (made at the site, the price typed by hand
-- until the price list), by the executive later, or by the office; a technical survey; booked; closed.
-- The office's quote is a quote request: it lands on the quote desk (whoever holds quotes.desk, the CEO
-- by default), due by 7 pm when asked before 4 pm, else by noon the next working day; the desk makes it
-- or gives it to anyone who makes quotes. Asked, Being made, Ready, Sent; a late one shows in Needs
-- attention.

-- ============================================================ 1. the right: the quote desk
insert into public.rights (key, area, position, label, detail)
select 'quotes.desk', 'leads', coalesce(max(position), 0) + 1, 'Quote desk',
       'Quote requests from the field come to you: make them, or give them to anyone who makes quotes'
  from public.rights where area = 'leads'
on conflict (key) do nothing;
update public.roles set rights = rights || 'quotes.desk'::text where key = 'owner' and not ('quotes.desk' = any (rights));

-- ============================================================ 2. quote requests
-- state: asked (on the desk or with the maker), making (Being made), ready (made, the asker sends it),
-- sent, cancelled. send_by: who sends the finished quote, the asker (the default) or the maker.
create table if not exists public.quote_requests (
  id            uuid primary key default gen_random_uuid(),
  lead_id       uuid not null references public.leads (id) on delete cascade,
  booking_id    uuid references public.survey_bookings (id) on delete set null,
  asked_by      uuid not null references public.staff (id),
  asked_at      timestamptz not null,
  maker_id      uuid references public.staff (id),
  assigned_by   uuid references public.staff (id),
  assigned_at   timestamptz,
  due_at        timestamptz not null,
  state         text not null default 'asked' check (state in ('asked', 'making', 'ready', 'sent', 'cancelled')),
  urgent        boolean not null default false,
  budget        numeric check (budget is null or budget >= 0),
  send_by       text not null default 'asker' check (send_by in ('asker', 'maker')),
  note          text,
  quote_id      uuid references public.quotes (id) on delete set null,
  task_id       uuid references public.tasks (id) on delete set null,
  done_at       timestamptz,
  cancel_reason text,
  updated_at    timestamptz not null default now()
);
create index if not exists quote_requests_lead on public.quote_requests (lead_id);
create index if not exists quote_requests_open on public.quote_requests (maker_id, due_at) where state in ('asked', 'making');

alter table public.quote_requests enable row level security;
revoke all on public.quote_requests from anon, authenticated;
grant select on public.quote_requests to authenticated;
create policy quote_requests_read on public.quote_requests for select to authenticated using (
  asked_by = public.current_staff_id() or maker_id = public.current_staff_id()
  or public.has_right('quotes.desk') or public.has_right('leads.all') or public.has_right('view.all')
  or public.can_see_lead(lead_id));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quote_requests') then
    alter publication supabase_realtime add table public.quote_requests;
  end if;
end
$do$;

-- The quote desk: the first active person holding quotes.desk (the CEO's role has it), else the CEO.
create or replace function private.quote_desk_owner() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select s.id from public.staff s where s.active and private.can(s.id, 'quotes.desk')
      order by (s.id = private.ceo()) desc, s.name, s.id limit 1),
    private.ceo())
$$;

-- Due: asked before 4 pm on a working day, by 7 pm that day; else by noon the next working day.
create or replace function private.quote_request_due(p_at timestamptz) returns timestamptz
language sql stable as $$
  select case when private.working_day_from(private.local_day(p_at)) = private.local_day(p_at)
                   and p_at < private.local_at(private.local_day(p_at), '16:00')
              then private.local_at(private.local_day(p_at), '19:00')
              else private.local_at(private.working_day_from(private.local_day(p_at) + 1), '12:00') end
$$;

-- A quote request from whoever works the lead: the note, the customer's budget, urgent (due within 2
-- office hours), who sends the finished quote. One open request a lead.
create or replace function private.quote_request_add(p_by uuid, p_at timestamptz, p_lead uuid, p_data jsonb default '{}',
  p_booking uuid default null) returns public.quote_requests
language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  d      jsonb := coalesce(p_data, '{}');
  v_desk uuid := private.quote_desk_owner();
  v_due  timestamptz := private.quote_request_due(p_at);
  v_task uuid;
  r      public.quote_requests%rowtype;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  perform private.need(not exists (select 1 from public.quote_requests x where x.lead_id = p_lead and x.state in ('asked', 'making')),
                       'request_open');
  perform private.need(coalesce(d->>'send_by', 'asker') in ('asker', 'maker'), 'invalid_value');
  perform private.need((d->>'budget') is null or (d->>'budget')::numeric >= 0, 'invalid_value');
  perform private.need(v_desk is not null, 'no_quote_desk');
  if coalesce((d->>'urgent')::boolean, false) then v_due := least(v_due, private.office_add(p_at, 120)); end if;
  insert into public.quote_requests (lead_id, booking_id, asked_by, asked_at, maker_id, due_at, urgent, budget, send_by, note)
  values (p_lead, p_booking, p_by, p_at, v_desk, v_due, coalesce((d->>'urgent')::boolean, false), (d->>'budget')::numeric,
          coalesce(d->>'send_by', 'asker'), nullif(btrim(d->>'note'), ''))
  returning * into r;
  v_task := private.quote_task(p_by, p_at, p_lead, v_desk, v_due);
  update public.tasks set ref_table = 'quote_requests', ref_id = r.id, due_at = v_due,
         reason = 'Quote request from ' || private.staff_name(p_by)
   where id = v_task;
  update public.quote_requests set task_id = v_task where id = r.id returning * into r;
  perform private.log_event(p_by, p_at, 'quote', 'Quote request to ' || private.staff_name(v_desk) || ', due '
            || private.day_words(private.local_day(v_due)) || ' at ' || private.clock(v_due), p_lead => p_lead, p_note => r.note,
            p_ref_table => 'quote_requests', p_ref_id => r.id);
  perform private.lead_refresh(p_lead);
  return r;
end $$;

create or replace function public.quote_request_add(p_lead uuid, p_data jsonb default '{}', p_booking uuid default null)
returns public.quote_requests
language sql security definer set search_path = public as $$
  select private.quote_request_add(public.current_staff_id(), now(), p_lead, p_data, p_booking)
$$;

-- Who may move a request on: the quote desk, Every lead, or its maker (for Being made).
create or replace function private.quote_request_for(p_by uuid, p_request uuid, p_maker_too boolean default false)
returns public.quote_requests
language plpgsql stable security definer set search_path = public as $$
declare r public.quote_requests%rowtype;
begin
  select * into r from public.quote_requests where id = p_request;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.can(p_by, 'quotes.desk') or private.can(p_by, 'leads.all')
                       or (p_maker_too and r.maker_id = p_by), 'not_allowed');
  perform private.need(r.state in ('asked', 'making'), 'request_not_open');
  return r;
end $$;

-- Give the request to anyone who makes quotes, with a new due time if wanted.
create or replace function public.quote_request_assign(p_request uuid, p_to uuid, p_due timestamptz default null,
  p_note text default null) returns public.quote_requests
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  r  public.quote_requests%rowtype := private.quote_request_for(me, p_request);
begin
  perform private.need(exists (select 1 from public.staff s where s.id = p_to and s.active), 'not_found');
  perform private.need(private.can(p_to, 'quotes.make') or private.can(p_to, 'leads.all') or private.can(p_to, 'quotes.desk'), 'not_a_maker');
  perform private.need(p_due is null or p_due > now(), 'invalid_value');
  update public.quote_requests set maker_id = p_to, assigned_by = me, assigned_at = now(), due_at = coalesce(p_due, due_at),
         state = 'asked', note = coalesce(nullif(btrim(p_note), ''), note), updated_at = now()
   where id = p_request returning * into r;
  update public.tasks set owner_id = p_to, due_at = r.due_at,
         reason = 'Quote request from ' || private.staff_name(r.asked_by) || ', given by ' || private.staff_name(me)
   where id = r.task_id and status = 'open';
  perform private.log_event(me, now(), 'quote', 'Quote request given to ' || private.staff_name(p_to) || ' by ' || private.staff_name(me)
            || ', due ' || private.day_words(private.local_day(r.due_at)) || ' at ' || private.clock(r.due_at), p_lead => r.lead_id,
            p_note => nullif(btrim(p_note), ''), p_ref_table => 'quote_requests', p_ref_id => r.id);
  return r;
end $$;

-- Being made: the maker says he is on it.
create or replace function public.quote_request_start(p_request uuid) returns public.quote_requests
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  r  public.quote_requests%rowtype := private.quote_request_for(me, p_request, true);
begin
  update public.quote_requests set state = 'making', updated_at = now() where id = p_request returning * into r;
  return r;
end $$;

-- Called off by its asker, the desk or Every lead, with the reason; its task goes too.
create or replace function public.quote_request_cancel(p_request uuid, p_reason text) returns public.quote_requests
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  r  public.quote_requests%rowtype;
begin
  select * into r from public.quote_requests where id = p_request;
  if not found then raise exception 'not_found'; end if;
  perform private.need(r.asked_by = me or private.can(me, 'quotes.desk') or private.can(me, 'leads.all'), 'not_allowed');
  perform private.need(r.state in ('asked', 'making'), 'request_not_open');
  perform private.need(nullif(btrim(p_reason), '') is not null, 'reason_required');
  update public.quote_requests set state = 'cancelled', cancel_reason = btrim(p_reason), done_at = now(), updated_at = now()
   where id = p_request returning * into r;
  perform private.task_close(me, now(), r.task_id, 'cancelled', 'Quote request called off: ' || btrim(p_reason));
  perform private.log_event(me, now(), 'quote', 'Quote request called off: ' || btrim(p_reason), p_lead => r.lead_id,
            p_ref_table => 'quote_requests', p_ref_id => r.id);
  return r;
end $$;

-- ============================================================ 3. a quote made for an open request
-- Made and sent by the maker: Sent. Made, not sent: Ready, and when the asker sends it his task "Send the
-- quote" (closed when the quote goes, as every quote task is).
create or replace function private.quote_requests_follow() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r  public.quote_requests%rowtype;
  me uuid := public.current_staff_id();
begin
  if tg_op = 'INSERT' then
    select * into r from public.quote_requests where lead_id = new.lead_id and state in ('asked', 'making') order by asked_at desc limit 1;
    if not found then return new; end if;
    update public.quote_requests set quote_id = new.id, state = case when new.status = 'sent' then 'sent' else 'ready' end,
           done_at = now(), updated_at = now() where id = r.id;
    if new.status <> 'sent' and r.send_by = 'asker' then
      perform private.task_close(me, now(), r.task_id, 'done', 'Quote made: ' || coalesce(new.quote_no, ''));
      perform private.task_new(me, now(), 'quote', 'Send the quote: ' || (select name from public.leads where id = new.lead_id), now(),
                r.asked_by, p_lead => new.lead_id, p_reason => 'Made by ' || coalesce(private.staff_name(me), 'the office'),
                p_ref_table => 'quote_requests', p_ref_id => r.id);
    end if;
  elsif new.status = 'sent' and old.status is distinct from 'sent' then
    for r in update public.quote_requests set state = 'sent', updated_at = now() where quote_id = new.id and state = 'ready' returning * loop
      update public.tasks set status = 'done', outcome = 'Quote sent', done_by = me, done_at = now() where ref_id = r.id and status = 'open';
    end loop;
  end if;
  return new;
end $$;

drop trigger if exists quotes_requests_follow on public.quotes;
create trigger quotes_requests_follow after insert or update of status on public.quotes
  for each row execute function private.quote_requests_follow();

-- ============================================================ 4. photos not allowed: the quote is an estimate
alter table public.surveys
  add column if not exists no_photos_reason text check (no_photos_reason in ('price_first', 'roof_locked', 'another_day', 'other')),
  add column if not exists no_photos_words text,
  add column if not exists ready text check (ready in ('ready', 'needs_time', 'not_now'));

create or replace function private.quote_estimate_fill() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.surveys s where s.lead_id = new.lead_id and s.no_photos_reason is not null
              and s.done_at = (select max(x.done_at) from public.surveys x where x.lead_id = new.lead_id)) then
    new.is_estimate := true;
  end if;
  return new;
end $$;

drop trigger if exists quotes_estimate_fill on public.quotes;
create trigger quotes_estimate_fill before insert on public.quotes for each row execute function private.quote_estimate_fill();

-- ============================================================ 5. End the meeting
-- p_data: photos {group: [paths]} (the musts: house_front 1, roof_corners 2, meter_bill 1) or no_photos
-- {reason: price_first | roof_locked | another_day | other, words}; ready (ready, needs_time, not_now) and
-- decides_on (a date, with needs_time); quote: now | me | office (quote_note, budget, urgent, send_by for
-- office); close (true: not interested or not a fit, no musts, the close follows); notes; result (the
-- executive's view: feasible, feasible_with_fixes, not_feasible; feasible by default).
-- The requirement must be saved and the photos in, unless close. A meeting Arka closed at 8:30 pm takes
-- its result here too. Returns {survey, quote, request, task}.
create or replace function public.meeting_end(p_booking uuid, p_data jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me      uuid := public.current_staff_id();
  d       jsonb := coalesce(p_data, '{}');
  b       public.survey_bookings%rowtype;
  v       public.leads%rowtype;
  s       public.surveys%rowtype;
  r       public.quote_requests%rowtype;
  v_close boolean := coalesce((d->>'close')::boolean, false);
  v_quote text := nullif(d->>'quote', '');
  v_ready text := nullif(d->>'ready', '');
  v_on    date := nullif(d->>'decides_on', '')::date;
  v_next  timestamptz;
  v_np    text := nullif(d->'no_photos'->>'reason', '');
  v_task  uuid;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(b.executive_id = me or private.can(me, 'leads.assign') or private.can(me, 'leads.all'), 'not_allowed');
  perform private.need(b.meeting_started_at is not null, 'meeting_not_started');
  perform private.need(b.status in ('pencilled', 'confirmed') or (b.status = 'met' and not exists (select 1 from public.surveys x where x.booking_id = b.id)),
                       'visit_not_open');
  perform private.need(v_quote is null or v_quote in ('now', 'me', 'office'), 'invalid_value');
  perform private.need(v_ready is null or v_ready in ('ready', 'needs_time', 'not_now'), 'invalid_value');
  perform private.need(v_np is null or v_np in ('price_first', 'roof_locked', 'another_day', 'other'), 'invalid_value');
  if not v_close then
    perform private.need(exists (select 1 from public.requirement_lines q where q.lead_id = b.lead_id and q.active), 'requirement_required');
    perform private.need((v_np is not null and (v_np <> 'other' or nullif(btrim(d->'no_photos'->>'words'), '') is not null))
                         or (jsonb_array_length(coalesce(d->'photos'->'house_front', '[]')) >= 1
                             and jsonb_array_length(coalesce(d->'photos'->'roof_corners', '[]')) >= 2
                             and jsonb_array_length(coalesce(d->'photos'->'meter_bill', '[]')) >= 1), 'photos_required');
  end if;
  if b.meeting_ended_at is null then
    update public.survey_bookings set meeting_ended_at = now(), status = 'met', updated_at = now() where id = b.id returning * into b;
    perform private.log_event(me, now(), 'survey', 'Meeting ended, ' || greatest(1, round(extract(epoch from (now() - b.meeting_started_at)) / 60))::int || ' min'
              || case when b.verified then ', verified' else ', not verified' end, p_lead => b.lead_id, p_result => 'met',
              p_ref_table => 'survey_bookings', p_ref_id => b.id);
  end if;
  if v_ready = 'needs_time' and v_on is not null then
    perform private.need(v_on >= private.local_day(now()), 'invalid_value');
    update public.leads set decides_by = v_on where id = b.lead_id;
    v_next := private.local_at(private.working_day_from(v_on), '11:00');
  elsif v_ready = 'not_now' then
    v_next := private.local_at(private.working_day_from(private.local_day(now()) + 30), '11:00');
  end if;
  if v_close or (v_quote is null and v_next is null) then
    v_next := coalesce(v_next, private.office_add(now(), 60));
  end if;
  -- the office's quote first: its task is the next step survey_record looks for
  if v_quote = 'office' then
    r := private.quote_request_add(me, now(), b.lead_id,
           jsonb_strip_nulls(jsonb_build_object('note', d->>'quote_note', 'budget', d->'budget', 'urgent', d->'urgent',
                                                'send_by', d->>'send_by')), b.id);
  end if;
  s := private.survey_record(me, now(), b.id,
         jsonb_strip_nulls(jsonb_build_object('result', coalesce(nullif(d->>'result', ''), 'feasible'),
           'keen', case v_ready when 'ready' then 'hot' when 'needs_time' then 'warm' when 'not_now' then 'cold' end,
           'notes', nullif(btrim(d->>'notes'), ''), 'photos', coalesce(d->'photos', '{}'::jsonb))),
         case when v_quote in ('now', 'me') then 'me' else 'none' end, v_next);
  update public.surveys set no_photos_reason = case when v_close then null else v_np end,
         no_photos_words = case when v_close or v_np is null then null else nullif(btrim(d->'no_photos'->>'words'), '') end,
         ready = v_ready
   where id = s.id returning * into s;
  if v_np is not null and not v_close then
    perform private.log_event(me, now(), 'survey', 'No photos: the customer did not allow them ('
              || case v_np when 'price_first' then 'wants the price first' when 'roof_locked' then 'the roof is locked or cannot be reached'
                           when 'another_day' then 'asked us to come another day' else btrim(d->'no_photos'->>'words') end || ')',
              p_lead => b.lead_id, p_ref_table => 'surveys', p_ref_id => s.id);
  end if;
  select id into v_task from public.tasks where lead_id = b.lead_id and kind = 'quote' and status = 'open' limit 1;
  return jsonb_build_object('survey', s.id, 'quote', v_quote, 'request', r.id, 'task', v_task);
end $$;

-- ============================================================ 6. Needs attention: a late quote request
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

-- ============================================================ 7. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('quote_request_add', 'quote_request_assign', 'quote_request_start',
              'quote_request_cancel', 'meeting_end')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.quote_desk_owner() from public, anon, authenticated;
revoke execute on function private.quote_request_due(timestamptz) from public, anon, authenticated;
revoke execute on function private.quote_request_add(uuid, timestamptz, uuid, jsonb, uuid) from public, anon, authenticated;
revoke execute on function private.quote_request_for(uuid, uuid, boolean) from public, anon, authenticated;
revoke execute on function private.quote_requests_follow() from public, anon, authenticated;
revoke execute on function private.quote_estimate_fill() from public, anon, authenticated;
revoke execute on function private.needs_attention(uuid, uuid, timestamptz) from public, anon, authenticated;
