-- Arka Build 14 (db-leads, contract 4.2): calls, follow-ups and the queues.
--
-- The rules in plain words:
--   * One way to record what happened on a lead (lead_log): a call (verified when it came from the phone's
--     call log), a WhatsApp call or chat, a site or office visit, or a note, with the next action or a close.
--   * Follow-ups run on cadences: speed to lead for a new lead, qualification after the first contact, the
--     visit confirmation, the proposal follow-ups after a quote (until the quote's valid-until day, then a
--     re-quote), and Nurture. After each outcome the cadence proposes the next action; changing it needs a
--     reason. Times keep to office hours, days off, a few attempts a day an hour apart, and no WhatsApp at
--     night.
--   * The phone's call log reaches the database only for the numbers of leads and customers the person sees
--     (calls_sync); calls are never recorded. A real conversation waits for its outcome; unanswered and short
--     calls are tries, folded into one line a day; a missed call from a customer opens a call back at once.
--   * A repeat enquiry joins its lead; a Lost, Disqualified or Nurture lead opens again with the telecaller.
--   * Needs attention lists what broke its time limit. A backup covers an absent person's calls for the day.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. Settings: the sales numbers (merged, kept)
insert into public.settings (key, value) values ('crm', '{}'::jsonb) on conflict (key) do nothing;
update public.settings set value = $j${
    "default_telecaller": null,
    "quote_valid_days": 15,
    "calls": {"min_talk_seconds": 20, "redial_minutes": 15, "settle_time": "20:30"},
    "cadences": {
      "speed_to_lead": {"retry_hours": [1, 3], "days": [1, 3, 7], "nurture_days": 30, "rounds": 2},
      "qualification": {"days": [2, 5, 10]},
      "visit_confirmation": {"minutes_before": 60, "retry_minutes": 10},
      "proposal": {"days": [1, 3, 7, 15]},
      "nurture": {"whatsapp_days_before": 2}
    },
    "limits": {"attempts_per_day": 3, "min_gap_minutes": 60, "whatsapp_quiet_from": "21:00", "whatsapp_quiet_to": "08:00"},
    "sla": {"first_call_minutes": 30, "attempt_overdue_minutes": 120, "outcome_missing_minutes": 30},
    "whatsapp": {
      "intro": "Namaste {name}, this is {staff} from {company}. Thank you for asking about rooftop solar under PM Surya Ghar. When is a good time to talk?",
      "bill_ask": "Namaste {name}, please send a photo of your latest electricity bill here. It shows the right system size for your home and your subsidy. Thank you, {staff}, {company}.",
      "documents_list": "Namaste {name}, for your solar application please keep these ready: Aadhaar card, PAN card, the latest electricity bill, the bank passbook or a cancelled cheque, and access to the roof. Thank you, {staff}, {company}.",
      "visit_confirm": "Namaste {name}, your site visit with {company} is on {visit}. {staff} will call before coming. Please reply here if the time does not suit you.",
      "quote_follow_up": "Namaste {name}, your quote {quote_no} from {company} is valid until {valid_until}. Any questions, just reply here and we will call you. {staff}",
      "nurture": "Namaste {name}, this is {staff} from {company}. The PM Surya Ghar subsidy for rooftop solar is still open. Shall we plan a visit to your roof?",
      "referral_ask": "Namaste {name}, thank you for choosing {company}. Do your neighbours or relatives want solar too? Send us their name and number and we will take good care of them. {staff}"
    }
  }$j$::jsonb || value, updated_at = now()
 where key = 'crm';

-- ============================================================ 2. the new columns
alter table public.leads
  add column bill_photo_path text,   -- the electricity bill photo in lead-files: <lead id>/<name>.jpg
  add column worry text;             -- the customer's main worry, in the words of whoever asked

alter table public.staff
  add column backup_id uuid references public.staff(id) check (backup_id is distinct from id);   -- covers their calls when away

alter table public.quotes add column valid_until date;   -- the last day the price holds (sent day plus quote_valid_days)
update public.quotes q set valid_until = (q.sent_at at time zone private.att_tz(private.att_settings()))::date
                                         + coalesce((private.crm()->>'quote_valid_days')::int, 15)
 where q.sent_at is not null and q.valid_until is null;

alter table public.tasks
  add column action text check (action in ('call', 'whatsapp', 'site_visit', 'office_meeting', 'quote', 'other')),
  add column cadence text check (cadence in ('speed_to_lead', 'qualification', 'visit_confirmation', 'proposal', 'nurture')),
  add column cadence_step int check (cadence_step > 0),
  add column cadence_of int check (cadence_of > 0),
  add column tries int not null default 0 check (tries >= 0),   -- unanswered tries counted from the call log
  add column moved int not null default 0 check (moved >= 0),   -- how many times it was moved (task_move)
  add column call_id uuid;                                      -- the call that closed it

-- ============================================================ 3. the new kinds
-- Tasks: a WhatsApp to send, an office meeting, a working number to find.
alter table public.tasks drop constraint tasks_kind_check;
alter table public.tasks add constraint tasks_kind_check check (kind in ('first_call', 'understand_call', 'follow_up', 'call_back',
  'call_before_visit', 'visit', 'assign_visit', 'quote', 'help_request', 'site_check', 'collection', 'cheque_bounced', 'job_step',
  'document', 'fix', 'cancel_paperwork', 'stock_return', 'refund', 'service', 'other', 'whatsapp', 'meeting', 'find_number'));
-- the My Day filters take the new kinds: a WhatsApp and a number to find are contact, an office meeting a visit
alter table public.tasks drop column filter_group;
alter table public.tasks add column filter_group text generated always as (case
  when kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'help_request', 'whatsapp',
                'find_number') then 'calls'
  when kind in ('visit', 'assign_visit', 'site_check', 'meeting') then 'visits'
  when kind = 'quote' then 'quotes'
  when kind in ('collection', 'cheque_bounced', 'refund') then 'money'
  else 'other' end) stored;

-- Timeline: a WhatsApp chat, an office visit, a repeat enquiry, a reminder and a moved next action. Calls
-- gain the result missed (a call from the customer that nobody answered).
alter table public.timeline drop constraint timeline_kind_check;
alter table public.timeline add constraint timeline_kind_check check (kind in ('created', 'details', 'call', 'visit', 'note', 'stage',
  'status', 'assigned', 'help', 'survey', 'site_check', 'requirement', 'quote', 'task', 'won', 'step', 'person', 'document',
  'payment', 'loan', 'cancel', 'ticket', 'whatsapp', 'office_visit', 'enquiry', 'reminder', 'next_action'));

-- ============================================================ 4. calls from the phone's call log, and enquiries
-- One call log entry of a lead's or a customer's number (never what was said). status: to_log (a real
-- conversation waiting for its outcome), try (unanswered, or under the talk line), missed (the customer
-- called and nobody answered), grouped (a redial in the conversation of an earlier call, which carries the
-- outcome), logged, unlogged (the day ended without an outcome).
create table public.call_records (
  id               uuid primary key default gen_random_uuid(),
  staff_id         uuid not null references public.staff(id),
  lead_id          uuid references public.leads(id) on delete cascade,
  job_id           uuid references public.jobs(id) on delete cascade,
  task_id          uuid references public.tasks(id) on delete set null,
  phone            text not null check (phone ~ '^[0-9]{10}$'),
  direction        text not null check (direction in ('outgoing', 'incoming', 'missed', 'rejected')),
  started_at       timestamptz not null,
  seconds          int not null default 0 check (seconds >= 0),
  sim              text,
  source           text not null check (source in ('arka', 'dialpad')),
  device_id        text not null,
  status           text not null check (status in ('to_log', 'try', 'missed', 'grouped', 'logged', 'unlogged')),
  conversation_id  uuid references public.call_records(id) on delete set null,
  timeline_id      bigint references public.timeline(id) on delete set null,
  created_at       timestamptz not null default now(),
  unique (staff_id, device_id)
);
create index call_records_staff_idx on public.call_records (staff_id, phone, started_at desc);
create index call_records_lead_idx on public.call_records (lead_id, started_at desc);
create index call_records_status_idx on public.call_records (status, started_at);
create index call_records_conversation_idx on public.call_records (conversation_id);

alter table public.tasks add constraint tasks_call_id_fkey foreign key (call_id) references public.call_records(id) on delete set null;

-- Every enquiry that brought a lead: the first (made with the lead) and each repeat one.
create table public.enquiries (
  id                    uuid primary key default gen_random_uuid(),
  lead_id               uuid not null references public.leads(id) on delete cascade,
  source                text not null check (source in ('website', 'ivr', 'whatsapp', 'call', 'walk_in', 'camp', 'referral',
                                                        'meta_form', 'indiamart', 'justdial', 'list', 'old_crm', 'other')),
  campaign              text,
  ad                    text,
  utm                   jsonb not null default '{}',
  referrer_customer_id  uuid references public.customers(id),
  referrer_name         text,
  form_answers          jsonb not null default '{}',
  note                  text,
  created_by            uuid references public.staff(id),
  created_at            timestamptz not null default now()
);
create index enquiries_lead_idx on public.enquiries (lead_id, created_at desc);

insert into public.enquiries (lead_id, source, campaign, ad, utm, referrer_customer_id, referrer_name, form_answers, created_by, created_at)
select l.id, l.source, l.campaign, l.ad, l.utm, l.referrer_customer_id, l.referrer_name, l.form_answers, l.created_by, l.created_at
  from public.leads l
 where not exists (select 1 from public.enquiries e where e.lead_id = l.id);

alter table public.call_records enable row level security;
alter table public.enquiries enable row level security;
create policy call_records_read on public.call_records for select to authenticated using (
     staff_id = public.current_staff_id() or public.has_right('leads.all')
  or (lead_id is not null and public.can_see_lead(lead_id, true)));
create policy enquiries_read on public.enquiries for select to authenticated using (public.can_see_lead(lead_id, true));
revoke all on public.call_records, public.enquiries from anon, authenticated;
grant select on public.call_records, public.enquiries to authenticated;

-- ============================================================ 5. helpers: kinds, words, office time
-- A time or a date sent by the app, or null when it is not one (the caller answers invalid_value).
create or replace function private.as_moment(p text) returns timestamptz
language plpgsql stable as $$
declare v timestamptz;
begin
  v := p::timestamptz;
  return case when isfinite(v) then v end;
exception when others then
  return null;
end $$;

create or replace function private.as_date(p text) returns date
language plpgsql stable as $$
declare v date;
begin
  v := p::date;
  return case when isfinite(v) then v end;
exception when others then
  return null;
end $$;

-- What a lead task is about, from its kind.
create or replace function private.task_action(p_kind text) returns text
language sql immutable as $$
  select case
    when p_kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'find_number') then 'call'
    when p_kind = 'whatsapp' then 'whatsapp'
    when p_kind in ('visit', 'assign_visit', 'site_check') then 'site_visit'
    when p_kind = 'meeting' then 'office_meeting'
    when p_kind = 'quote' then 'quote'
    else 'other' end
$$;

-- A whole-number list from Settings, or the default when it is not one.
create or replace function private.int_list(p jsonb, p_default int[]) returns int[]
language sql immutable as $$
  select case when jsonb_typeof(p) = 'array' and jsonb_array_length(p) > 0
              then array(select (x #>> '{}')::numeric::int from jsonb_array_elements(p) x) else p_default end
$$;

-- How many steps a cadence has (Settings, crm.cadences).
create or replace function private.cadence_length(p_cadence text) returns int
language sql stable set search_path = public as $$
  select case p_cadence
    when 'speed_to_lead' then 1 + cardinality(private.int_list(private.crm()->'cadences'->'speed_to_lead'->'retry_hours', '{1,3}'))
                                + cardinality(private.int_list(private.crm()->'cadences'->'speed_to_lead'->'days', '{1,3,7}'))
    when 'qualification' then cardinality(private.int_list(private.crm()->'cadences'->'qualification'->'days', '{2,5,10}'))
    when 'visit_confirmation' then 2
    when 'proposal' then cardinality(private.int_list(private.crm()->'cadences'->'proposal'->'days', '{1,3,7,15}'))
    when 'nurture' then 2 end
$$;

-- Every lead task says what it is about; a first call is step 1 of speed to lead and the call before a
-- visit step 1 of its confirmation, wherever they are made.
create or replace function private.task_defaults() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.lead_id is not null and new.action is null then new.action := private.task_action(new.kind); end if;
  if new.lead_id is not null and new.cadence is null then
    if new.kind = 'first_call' then
      new.cadence := 'speed_to_lead'; new.cadence_step := 1; new.cadence_of := private.cadence_length('speed_to_lead');
    elsif new.kind = 'call_before_visit' then
      new.cadence := 'visit_confirmation'; new.cadence_step := 1; new.cadence_of := 2;
    end if;
  end if;
  return new;
end $$;

create trigger tasks_defaults before insert on public.tasks for each row execute function private.task_defaults();

update public.tasks set action = private.task_action(kind) where lead_id is not null and action is null;
update public.tasks set cadence = 'speed_to_lead', cadence_step = 1, cadence_of = private.cadence_length('speed_to_lead')
 where lead_id is not null and kind = 'first_call' and status = 'open' and cadence is null;
update public.tasks set cadence = 'visit_confirmation', cadence_step = 1, cadence_of = 2
 where lead_id is not null and kind = 'call_before_visit' and status = 'open' and cadence is null;

-- Every lead keeps the enquiry that brought it, however the lead was made.
create or replace function private.lead_first_enquiry() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.enquiries (lead_id, source, campaign, ad, utm, referrer_customer_id, referrer_name, form_answers, created_by, created_at)
  values (new.id, new.source, new.campaign, new.ad, new.utm, new.referrer_customer_id, new.referrer_name, new.form_answers,
          new.created_by, new.created_at);
  return null;
end $$;

create trigger leads_first_enquiry after insert on public.leads for each row execute function private.lead_first_enquiry();

-- The words of a call result, in the glossary's terms (talked is Connected).
create or replace function private.call_word(p text) returns text
language sql immutable as $$
  select case p when 'talked' then 'Connected' when 'no_answer' then 'No answer' when 'busy' then 'Busy'
    when 'switched_off' then 'Switched off' when 'call_back' then 'Call back requested' when 'wrong_number' then 'Wrong number'
    when 'missed' then 'Missed call' else coalesce(p, 'Call') end
$$;

-- Talk time as people say it: "45 s", "6 min".
create or replace function private.talk_time(p_seconds int) returns text
language sql immutable as $$
  select case when coalesce(p_seconds, 0) < 60 then coalesce(p_seconds, 0) || ' s' else round(p_seconds / 60.0)::int || ' min' end
$$;

-- "11:00 am", on the office clock; "Fri 6 Nov".
create or replace function private.clock(p_at timestamptz) returns text
language sql stable as $$ select to_char(p_at at time zone private.att_tz(private.att_settings()), 'FMHH12:MI am') $$;

create or replace function private.day_words(p_day date) returns text
language sql immutable as $$ select to_char(p_day, 'Dy FMDD Mon') $$;

-- When, from now, in a few words: "in 25 minutes", "in 1 hour", "today at 4:00 pm", "tomorrow at 11:00 am",
-- "on Fri 6 Nov at 11:00 am".
create or replace function private.when_words(p_at timestamptz, p_now timestamptz) returns text
language sql stable as $$
  select case
    when private.local_day(p_at) = private.local_day(p_now) and m < 60 then 'in ' || greatest(m, 1) || ' minutes'
    when private.local_day(p_at) = private.local_day(p_now) and m % 60 = 0 and m <= 240
      then 'in ' || (m / 60) || case when m = 60 then ' hour' else ' hours' end
    when private.local_day(p_at) = private.local_day(p_now) then 'today at ' || private.clock(p_at)
    when private.local_day(p_at) = private.local_day(p_now) + 1 then 'tomorrow at ' || private.clock(p_at)
    else 'on ' || private.day_words(private.local_day(p_at)) || ' at ' || private.clock(p_at) end
  from (select ceil(extract(epoch from (p_at - p_now)) / 60)::int as m) x
$$;

-- The day itself when it is a working day, else the next one (Settings, attendance: days off, holidays).
create or replace function private.working_day_from(p_day date) returns date
language plpgsql stable set search_path = public as $$
declare
  s     jsonb := private.att_settings();
  v_day date := p_day;
  guard int := 0;
begin
  while not private.is_working_day(v_day, s) and guard < 60 loop v_day := v_day + 1; guard := guard + 1; end loop;
  return v_day;
end $$;

-- The first moment at or after p_at inside office hours on a working day.
create or replace function private.office_time(p_at timestamptz) returns timestamptz
language plpgsql stable set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_start time := coalesce((s->>'office_start')::time, '10:00');
  v_end   time := coalesce((s->>'office_end')::time, '19:00');
  v_local timestamp := p_at at time zone private.att_tz(s);
  v_day   date := v_local::date;
begin
  if private.is_working_day(v_day, s) and v_local::time >= v_start and v_local::time < v_end then return p_at; end if;
  if private.is_working_day(v_day, s) and v_local::time < v_start then return private.local_at(v_day, v_start); end if;
  return private.local_at(private.working_day_from(v_day + 1), v_start);
end $$;

-- The follow-up time (Settings, crm.follow_up_time) on a day, or on the next working day.
create or replace function private.follow_up_on(p_day date) returns timestamptz
language sql stable as $$
  select private.local_at(private.working_day_from(p_day), coalesce((private.crm()->>'follow_up_time')::time, '11:00'))
$$;

-- The next contact time near p_want that keeps the limits (Settings, crm.limits): at least 10 minutes ahead,
-- in office hours on a working day; for calls, an hour after the last attempt and at most 3 attempts a day
-- (p_limits); no WhatsApp in the quiet hours. p_logging: an attempt is being logged now.
create or replace function private.contact_time(p_lead uuid, p_want timestamptz, p_now timestamptz, p_type text,
  p_limits boolean default true, p_logging boolean default false) returns timestamptz
language plpgsql stable security definer set search_path = public as $$
declare
  lim     jsonb := coalesce(private.crm()->'limits', '{}');
  v_gap   int := coalesce((lim->>'min_gap_minutes')::int, 60);
  v_max   int := coalesce((lim->>'attempts_per_day')::int, 3);
  v_from  time := coalesce((lim->>'whatsapp_quiet_from')::time, '21:00');
  v_to    time := coalesce((lim->>'whatsapp_quiet_to')::time, '08:00');
  v_tz    text := private.att_tz(private.att_settings());
  v       timestamptz := greatest(coalesce(p_want, p_now), p_now + interval '10 minutes');
  v_last  timestamptz;
  v_t     time;
  v_n     int;
  guard   int := 0;
begin
  if p_limits and p_type = 'call' then
    v_last := (select max(at) from public.timeline where lead_id = p_lead and kind = 'call' and coalesce(result, '') <> 'missed');
    if p_logging then v_last := greatest(coalesce(v_last, p_now), p_now); end if;
    if v_last is not null then v := greatest(v, v_last + make_interval(mins => v_gap)); end if;
  end if;
  loop
    guard := guard + 1;
    exit when guard > 20;
    v := private.office_time(v);
    if p_type = 'whatsapp' then
      v_t := (v at time zone v_tz)::time;
      if v_from > v_to and v_t >= v_from then
        v := private.local_at(private.local_day(v) + 1, v_to); continue;
      elsif (v_from > v_to and v_t < v_to) or (v_from < v_to and v_t >= v_from and v_t < v_to) then
        v := private.local_at(private.local_day(v), v_to); continue;
      end if;
    end if;
    if p_limits and p_type = 'call' then
      v_n := (select count(*) from public.timeline where lead_id = p_lead and kind = 'call' and coalesce(result, '') <> 'missed'
                 and private.local_day(at) = private.local_day(v))
             + case when p_logging and private.local_day(p_now) = private.local_day(v) then 1 else 0 end;
      if v_n >= v_max then
        v := private.local_at(private.local_day(v) + 1, coalesce((private.crm()->>'follow_up_time')::time, '11:00'));
        continue;
      end if;
    end if;
    exit;
  end loop;
  return v;
end $$;

-- A day attempt at another time of day than the last try: the afternoon after a morning try, else the
-- follow-up time.
create or replace function private.other_time(p_lead uuid) returns time
language sql stable security definer set search_path = public as $$
  select case when extract(hour from (max(t.at) at time zone private.att_tz(private.att_settings()))) < 13
              then coalesce((private.crm()->'slots'->'evening'->>0)::time, '16:00')
              else coalesce((private.crm()->>'follow_up_time')::time, '11:00') end
    from public.timeline t where t.lead_id = p_lead and t.kind = 'call'
$$;

-- Outcomes logged on a lead's calls since a moment (tries and missed calls left out); only the unanswered
-- ones with p_unanswered.
create or replace function private.attempts_since(p_lead uuid, p_since timestamptz, p_unanswered boolean) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.timeline
   where lead_id = p_lead and kind = 'call' and at > p_since and result is not null and result <> 'missed'
     and coalesce(detail->>'try', 'false') <> 'true'
     and (not p_unanswered or result in ('no_answer', 'busy', 'switched_off'))
$$;

-- When the lead's current round of speed to lead began: it came in, or it was opened again.
create or replace function private.round_start(p_lead uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select greatest(l.created_at, (select max(t.at) from public.timeline t
                                  where t.lead_id = l.id and t.kind = 'status' and t.detail->>'to' = 'open'))
    from public.leads l where l.id = p_lead
$$;

-- The newest key event on a lead (what the Activity tab shows by default; tries left out).
create or replace function private.last_activity(p_lead uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select max(at) from public.timeline
   where lead_id = p_lead and kind in ('created', 'enquiry', 'call', 'visit', 'office_visit', 'whatsapp', 'survey', 'site_check',
                                       'quote', 'note', 'status', 'assigned', 'stage', 'won', 'help')
     and not (kind = 'call' and coalesce(detail->>'try', 'false') = 'true')
$$;

-- A task with no push (the event has its own: a new lead, a missed call, an enquiry).
create or replace function private.task_quiet(p_by uuid, p_at timestamptz, p_kind text, p_title text, p_due timestamptz,
  p_owner uuid, p_lead uuid, p_reason text) returns uuid
language sql security definer set search_path = public as $$
  insert into public.tasks (kind, title, reason, lead_id, owner_id, due_at, created_by, created_at)
  select p_kind, p_title, p_reason, p_lead, coalesce(p_owner, l.owner_id, l.telecaller_id), p_due, p_by, p_at
    from public.leads l where l.id = p_lead
  returning id
$$;

-- The person who has a lead's next action: the owner of its earliest open task, else whoever works it.
create or replace function private.next_action_owner(p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce((select t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open' and t.owner_id is not null
                    order by t.due_at, t.id limit 1), l.owner_id, l.telecaller_id)
    from public.leads l where l.id = p_lead
$$;

-- ============================================================ 6. the lead rules that change with the cadences
-- The fields staff may type on a lead (as before, with the customer's main worry).
create or replace function private.lead_apply(p_lead uuid, p_at timestamptz, p_details jsonb) returns text[]
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['name', 'phones', 'second_contact_name', 'second_contact_phone', 'address', 'area', 'lat', 'lng',
    'own_house', 'name_on_bill', 'names_match', 'monthly_bill', 'monthly_units', 'discom', 'consumer_no', 'connection_type',
    'sanctioned_kw', 'phase', 'roof_type', 'shadow_free_sqft', 'floors', 'pay_way', 'loan_bank', 'customer_age',
    'aadhaar_mobile_linked', 'running_emis', 'loan_precheck_done', 'decider', 'decides_by', 'wanted_by', 'wants', 'temperature',
    'worry'];
  v_in   jsonb;
  v_old  jsonb := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  v_new  jsonb;
begin
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in
    from jsonb_each(coalesce(p_details, '{}')) where key = any (v_keys);
  if v_in ? 'phones' then
    v_in := jsonb_set(v_in, '{phones}', (select to_jsonb(array_agg(distinct private.clean_phone(p)))
                                          from jsonb_array_elements_text(v_in->'phones') p));
  end if;
  if nullif(v_in->>'second_contact_phone', '') is not null then
    v_in := jsonb_set(v_in, '{second_contact_phone}', to_jsonb(private.clean_phone(v_in->>'second_contact_phone')));
  end if;
  if v_in ? 'worry' then v_in := jsonb_set(v_in, '{worry}', to_jsonb(nullif(btrim(v_in->>'worry'), ''))); end if;
  if v_in = '{}' then return '{}'; end if;
  execute format('update public.leads l set (%s) = (select %s from jsonb_populate_record(l, $1) r), updated_at = $2 where l.id = $3',
                 array_to_string(v_keys, ', '), (select string_agg('r.' || k, ', ') from unnest(v_keys) k))
    using v_in, p_at, p_lead;
  v_new := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  return (select coalesce(array_agg(k order by k), '{}') from unnest(v_keys) k where v_old->k is distinct from v_new->k);
end $$;

-- The lead's next action is its earliest open task (by time, then made first).
create or replace function private.lead_next_step(p_lead uuid) returns void
language sql security definer set search_path = public as $$
  update public.leads l set (next_step, next_step_at, next_step_owner) =
    (select t.title, t.due_at, t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open'
      order by t.due_at, t.id limit 1)
   where l.id = p_lead
$$;

-- A Nurture lead comes back to follow-up when someone books, quotes or wins it, or the customer is reached.
create or replace function private.lead_reopen(p_by uuid, p_at timestamptz, p_lead uuid, p_why text) returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.leads set status = 'open', revive_on = null, updated_at = p_at where id = p_lead and status = 'later';
  if found then
    perform private.log_event(p_by, p_at, 'status', 'Back from Nurture: ' || p_why, p_lead => p_lead,
              p_detail => jsonb_build_object('from', 'later', 'to', 'open'));
  end if;
end $$;

-- Nurture until a date (the glossary's word for Later): the follow-ups stop; a WhatsApp check-in goes a
-- couple of days before (Settings, crm.cadences.nurture) and a call is due on the date at the follow-up time,
-- the two steps of the Nurture cadence, for whoever works the lead.
create or replace function private.lead_mark_later(p_by uuid, p_at timestamptz, p_lead uuid, p_until date,
  p_reason text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_why  text := nullif(btrim(p_reason), '');
  v_call timestamptz;
  v_wa   timestamptz;
  v_task uuid;
begin
  perform private.need(p_until > private.local_day(p_at), 'date_required');
  update public.leads set status = 'later', revive_on = p_until, close_reason = v_why, updated_at = p_at where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Nurture until ' || to_char(p_until, 'FMDD Mon'), p_lead => p_lead,
            p_kinds => private.follow_up_kinds());
  v_call := private.follow_up_on(p_until);
  v_wa := private.follow_up_on(p_until - coalesce((private.crm()->'cadences'->'nurture'->>'whatsapp_days_before')::int, 2));
  if v_wa > p_at and v_wa < v_call then
    v_task := private.task_new(p_by, p_at, 'whatsapp', 'WhatsApp ' || v.name, v_wa, v.owner_id, p_lead => p_lead,
                p_reason => 'Nurture: a check-in before the call on ' || private.day_words(p_until));
    update public.tasks set cadence = 'nurture', cadence_step = 1, cadence_of = 2 where id = v_task;
  end if;
  v_task := private.task_new(p_by, p_at, 'call_back', 'Call back: ' || v.name, v_call, v.owner_id, p_lead => p_lead,
              p_reason => coalesce(v_why, 'Nurture until today'));
  update public.tasks set cadence = 'nurture', cadence_step = 2, cadence_of = 2 where id = v_task;
  perform private.log_event(p_by, p_at, 'status', 'Nurture until ' || to_char(p_until, 'FMDD Mon YYYY') || coalesce(': ' || v_why, ''),
            p_lead => p_lead, p_detail => jsonb_build_object('status', 'later', 'stage', v.stage, 'until', p_until));
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- Lost, or Disqualified (the glossary's word for Not a fit), with the reason: as before, in the new words.
create or replace function private.lead_mark_lost(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text,
  p_note text default null, p_competitor text default null, p_competitor_price numeric default null,
  p_not_a_fit boolean default false) returns public.leads
language plpgsql security definer set search_path = public as $$
declare v public.leads%rowtype := private.lead_for_work(p_by, p_lead);
begin
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.leads set status = case when p_not_a_fit then 'not_a_fit' else 'lost' end, close_reason = btrim(p_reason),
         competitor = coalesce(p_competitor, competitor), competitor_price = coalesce(p_competitor_price, competitor_price),
         revive_on = null, updated_at = p_at
   where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Lead closed', p_lead => p_lead);
  update public.survey_bookings set status = 'cancelled', outcome_note = 'Lead closed', updated_at = p_at
   where lead_id = p_lead and status in ('pencilled', 'confirmed');
  update public.site_checks set status = 'cancelled' where lead_id = p_lead and status = 'asked';
  update public.help_requests set status = 'closed', outcome = 'lost', closed_by = p_by, closed_at = p_at
   where lead_id = p_lead and status = 'open';
  update public.quotes set status = 'lost' where lead_id = p_lead and status = 'sent';
  perform private.log_event(p_by, p_at, 'status', case when p_not_a_fit then 'Disqualified: ' else 'Lost: ' end || btrim(p_reason),
            p_lead => p_lead, p_note => p_note,
            p_detail => jsonb_build_object('status', case when p_not_a_fit then 'not_a_fit' else 'lost' end,
                                           'competitor', p_competitor, 'competitor_price', p_competitor_price));
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- What a sent quote does: it holds for quote_valid_days from the day sent; the lead moves to Quote sent;
-- the quotation task closes once every active line has a sent quote from its latest version; and the
-- proposal follow-ups start for whoever works the lead: the first on day 1 at the follow-up time (step 1),
-- in place of any other follow-up.
create or replace function private.quote_went(p_by uuid, p_at timestamptz, p_quote uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  q      public.quotes%rowtype;
  v      public.leads%rowtype;
  v_days int[] := private.int_list(private.crm()->'cadences'->'proposal'->'days', '{1,3,7,15}');
  v_task uuid;
begin
  update public.quotes set valid_until = private.local_day(coalesce(sent_at, p_at)) + coalesce((private.crm()->>'quote_valid_days')::int, 15)
   where id = p_quote returning * into q;
  perform private.lead_reopen(p_by, p_at, q.lead_id, 'a quote went');
  perform private.lead_to_stage(p_by, p_at, q.lead_id, 'quote_sent');
  if not exists (select 1 from public.requirement_lines l where l.lead_id = q.lead_id and l.active
                  and not exists (select 1 from public.quotes x where x.line_id = l.id and x.line_version = l.version
                                   and x.status in ('sent', 'booked'))) then
    update public.tasks set status = 'done', outcome = 'Every quote sent', done_by = p_by, done_at = p_at
     where lead_id = q.lead_id and kind = 'quote' and status = 'open';
  end if;
  select * into v from public.leads where id = q.lead_id;
  perform private.tasks_cancel(p_by, p_at, 'Replaced by the follow-ups after the quote', p_lead => v.id,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'whatsapp']);
  v_task := private.task_new(p_by, p_at, 'follow_up', 'Quote follow-up: ' || v.name,
              private.follow_up_on(private.local_day(p_at) + v_days[1]), null, p_lead => v.id,
              p_reason => 'Day ' || v_days[1] || ' after the quote' || coalesce(' ' || q.quote_no, ''));
  update public.tasks set cadence = 'proposal', cadence_step = 1, cadence_of = cardinality(v_days) where id = v_task;
end $$;

-- Done, with an outcome. Calls, WhatsApps, meetings and numbers to find close through lead_log; help
-- requests, visits, site checks, job steps, collections and service tickets through their own actions.
-- The owner, a helper or today's cover closes it, or Every lead (lead tasks) and Every job (job tasks); a
-- lead task needs someone who works the lead.
create or replace function private.task_done(p_by uuid, p_at timestamptz, p_task uuid, p_outcome text) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(length(btrim(coalesce(p_outcome, ''))) > 0, 'outcome_required');
  perform private.need(t.owner_id = p_by
                       or (t.cover_id = p_by and t.cover_until > p_at)
                       or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_by)
                       or (t.lead_id is not null and private.can(p_by, 'leads.all'))
                       or (t.job_id is not null and private.can(p_by, 'jobs.all')), 'not_allowed');
  perform private.need(t.lead_id is null or private.lead_access(p_by, t.lead_id) = 'full', 'not_allowed');
  perform private.need(t.filter_group <> 'calls'
                       and t.kind not in ('assign_visit', 'site_check', 'job_step', 'collection', 'service', 'meeting')
                       and not (t.kind = 'visit' and t.ref_id is not null), 'use_its_action');
  perform private.task_close(p_by, p_at, t.id, 'done', p_outcome);
  perform private.log_event(p_by, p_at, 'task', 'Done by ' || private.staff_name(p_by) || ': ' || t.title, p_lead => t.lead_id,
            p_job => t.job_id, p_note => p_outcome, p_ref_table => 'tasks', p_ref_id => t.id);
  select * into t from public.tasks where id = p_task;
  return t;
end $$;

-- A technical check moves with the installer's new time and reason, or by whoever works the lead (as before;
-- the person who asked for it no longer moves it once the lead is not theirs to work).
create or replace function private.site_check_move(p_by uuid, p_at timestamptz, p_check uuid, p_check_at timestamptz,
  p_reason text default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  c     public.site_checks%rowtype;
  v_old timestamptz;
begin
  select * into c from public.site_checks where id = p_check for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.status = 'asked', 'check_not_open');
  perform private.need(p_by = c.installer_id or private.lead_access(p_by, c.lead_id) = 'full', 'not_allowed');
  perform private.need(p_by <> c.installer_id or length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_check_at > p_at, 'date_in_past');
  v_old := c.check_at;
  update public.site_checks set check_at = p_check_at where id = c.id returning * into c;
  update public.tasks set due_at = p_check_at where ref_id = c.id and status = 'open';
  perform private.log_event(p_by, p_at, 'site_check', 'Technical check moved to '
            || to_char(p_check_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am')
            || ' by ' || private.staff_name(p_by), p_lead => c.lead_id, p_note => p_reason, p_ref_table => 'site_checks',
            p_ref_id => c.id, p_detail => jsonb_build_object('from', v_old, 'to', p_check_at));
  perform private.notify(p_by, case when p_by = c.installer_id then c.asked_by else c.installer_id end, 'site_check_moved',
            'Technical check moved: ' || (select name from public.leads where id = c.lead_id),
            to_char(p_check_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am')
            || coalesce('. ' || nullif(btrim(p_reason), ''), ''), 'site_checks', c.id);
  return c;
end $$;

-- ============================================================ 7. what the cadence proposes next
-- One proposal: the next action's type, time, owner and cadence step, with its label and why.
create or replace function private.proposal(p_type text, p_at timestamptz, p_owner uuid, p_cadence text, p_step int, p_of int,
  p_label text, p_why text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('type', p_type, 'at', p_at, 'owner', p_owner,
           'owner_name', case when p_owner is not null then private.staff_name(p_owner) end,
           'cadence', p_cadence, 'step', p_step, 'of', p_of, 'label', p_label, 'why', p_why)
$$;

-- The quote task of a lead as the next action: the open one (its time and owner, the office queue too),
-- else one due by the quote time.
create or replace function private.quote_proposal(p_by uuid, p_at timestamptz, p_lead uuid, p_label text, p_why text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where lead_id = p_lead and kind = 'quote' and status = 'open' order by due_at, id limit 1;
  if found then
    return private.proposal('quote', greatest(t.due_at, private.office_time(p_at + interval '10 minutes')), t.owner_id, null, null, null,
             p_label, p_why || case when t.owner_id is null then ', from the office queue' else '' end);
  end if;
  return private.proposal('quote', greatest(private.quote_due(p_at), private.office_time(p_at + interval '10 minutes')),
           private.next_step_owner(p_by, p_lead), null, null, null, p_label, p_why);
end $$;

-- The cadence by stage and status: Nurture for a Nurture lead; speed to lead while New; qualification
-- while Contacted; the visit confirmation (the visit's own tasks) once a survey is booked; the quote task
-- after the survey; the proposal follow-ups after a quote, ending at its valid-until day with a re-quote.
-- No-answer results take the next attempt; Connected takes the next step of the stage; a call back takes
-- the time the customer gave (the app asks); a wrong number makes a task to find the right one. When a
-- cadence runs out it closes: Nurture with a date, or Lost (not reachable) after the speed to lead rounds.
create or replace function private.proposal_for(p_by uuid, p_at timestamptz, p_lead uuid, p_result text, p_task uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  c        jsonb := private.crm();
  cd       jsonb := coalesce(private.crm()->'cadences', '{}');
  l        public.leads%rowtype;
  t        public.tasks%rowtype;
  b        public.survey_bookings%rowtype;
  q        public.quotes%rowtype;
  v_today  date := private.local_day(p_at);
  v_owner  uuid := private.next_step_owner(p_by, p_lead);
  v_worker uuid;
  v_noans  boolean := coalesce(p_result in ('no_answer', 'busy', 'switched_off'), false);
  v_log    boolean := p_result is not null;
  v_status text;
  v_k      int;
  v_next   int;
  v_of     int;
  v_base   timestamptz;
  v_hours  int[];
  v_days   int[];
  v_want   timestamptz;
  v_at     timestamptz;
  v_day    date;
  v_valid  date;
  v_rounds int;
  v_qno    text;
  v_why    text;
  v_try    text := case when p_result is null then 'Next try' else private.call_word(p_result) || ': next try' end;
begin
  select * into l from public.leads where id = p_lead;
  if not found or l.status in ('lost', 'not_a_fit', 'won') then return '{}'::jsonb; end if;
  if p_task is not null then select * into t from public.tasks where id = p_task and lead_id = p_lead; end if;
  v_worker := coalesce(l.owner_id, l.telecaller_id, v_owner);
  v_status := l.status;

  if p_result = 'call_back' then
    return private.proposal('call', null, v_owner, t.cadence, t.cadence_step, t.cadence_of, 'Call back requested',
             'The customer asked to be called back: pick the time they gave');
  elsif p_result = 'wrong_number' then
    v_at := private.contact_time(p_lead, private.office_due(p_at, coalesce((c->>'first_task_minutes')::int, 60)), p_at, 'call', false, false);
    return private.proposal('call', v_at, v_owner, null, null, null, 'Find the right number',
             'Wrong number: find the right one from the enquiry, the second contact or the referrer');
  end if;

  -- Nurture: a WhatsApp a couple of days before the date, then a call on it. Reached, the lead goes back to
  -- its stage; no answer on or after the date, back to the cadence of its stage.
  if v_status = 'later' and coalesce(p_result, '') <> 'talked' then
    if l.revive_on is not null and (not v_noans or v_today < l.revive_on) then
      v_k := case when t.cadence = 'nurture' then t.cadence_step else 0 end;
      v_want := private.follow_up_on(l.revive_on - coalesce((cd->'nurture'->>'whatsapp_days_before')::int, 2));
      if v_k < 1 and not v_log and v_want > p_at + interval '10 minutes' then
        return private.proposal('whatsapp', private.contact_time(p_lead, v_want, p_at, 'whatsapp', false, false), v_owner,
                 'nurture', 1, 2, 'Nurture: WhatsApp 1 of 2',
                 'Nurture until ' || private.day_words(l.revive_on) || ': a short check-in before the call');
      end if;
      v_at := private.contact_time(p_lead, private.follow_up_on(l.revive_on), p_at, 'call', true, v_log);
      return private.proposal('call', v_at, v_owner, 'nurture', 2, 2, 'Nurture: call 2 of 2',
               case when v_log then v_try else 'The Nurture call' end || ' ' || private.when_words(v_at, p_at)
               || ', in office hours');
    end if;
    v_status := 'open';
  end if;

  -- Connected: the next step of the stage
  if p_result = 'talked' then
    if l.stage in ('new', 'contacted') then
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Connected: book the survey visit while the customer is keen');
    elsif l.stage = 'survey_booked' then
      select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
       order by visit_at limit 1;
      if found then
        return private.proposal('site_visit', b.visit_at, coalesce(b.executive_id, v_owner), null, null, null, 'The survey visit',
                 'Connected: the visit ' || private.when_words(b.visit_at, p_at) || ' goes ahead');
      end if;
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Connected: no visit is booked, book one');
    elsif l.stage = 'survey_done' then
      return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'Connected: the quote is next');
    end if;
  end if;

  if l.stage = 'new' then
    -- speed to lead: the first call within minutes, retries after 1 and 3 hours, then on day 1, 3 and 7
    v_hours := private.int_list(cd->'speed_to_lead'->'retry_hours', '{1,3}');
    v_days := private.int_list(cd->'speed_to_lead'->'days', '{1,3,7}');
    v_of := 1 + cardinality(v_hours) + cardinality(v_days);
    v_base := private.round_start(p_lead);
    v_k := case when t.cadence = 'speed_to_lead' then t.cadence_step
                else private.attempts_since(p_lead, v_base, true) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    if v_next > v_of then
      v_rounds := 1 + (select count(*)::int from public.timeline where lead_id = p_lead and kind = 'status'
                        and detail->>'status' = 'later' and detail->>'stage' = 'new');
      if v_rounds >= coalesce((cd->'speed_to_lead'->>'rounds')::int, 2) then
        return jsonb_build_object('close', 'lost', 'why', 'Not reachable: no answer in ' || v_of || ' tries, ' || v_rounds || ' rounds');
      end if;
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'Not reached in ' || v_of || ' tries: try again on ' || private.day_words(v_day));
    end if;
    v_want := case
      when v_next = 1 then private.office_due(v_base, coalesce((c->>'first_call_minutes')::int, 5))
      when v_next <= 1 + cardinality(v_hours) then v_base + make_interval(hours => v_hours[v_next - 1])
      else private.local_at(private.working_day_from(private.local_day(v_base) + v_days[v_next - 1 - cardinality(v_hours)]),
                            private.other_time(p_lead)) end;
    v_at := private.contact_time(p_lead, v_want, p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'speed_to_lead', v_next, v_of, 'First contact, try ' || v_next || ' of ' || v_of,
             v_try || ' ' || private.when_words(v_at, p_at) || ', in office hours');

  elsif l.stage = 'contacted' then
    -- qualification: day 2, 5 and 10 after the first contact, until a survey is booked
    v_days := private.int_list(cd->'qualification'->'days', '{2,5,10}');
    v_of := cardinality(v_days);
    v_base := coalesce((select max(at) from public.timeline where lead_id = p_lead and kind = 'stage' and detail->>'to' = 'contacted'),
                       (select max(at) from public.timeline where lead_id = p_lead and kind = 'call' and result = 'talked'),
                       l.updated_at);
    v_k := case when t.cadence = 'qualification' then t.cadence_step
                else private.attempts_since(p_lead, v_base, true) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    if v_next > v_of then
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'No answer on ' || v_of || ' qualifying calls: try again on ' || private.day_words(v_day));
    end if;
    v_at := private.contact_time(p_lead, private.follow_up_on(private.local_day(v_base) + v_days[v_next]), p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'qualification', v_next, v_of, 'Qualifying call ' || v_next || ' of ' || v_of,
             v_try || ' ' || private.when_words(v_at, p_at) || ', in office hours');

  elsif l.stage = 'survey_booked' then
    -- the visit confirmation: the call before the visit, once more after a few minutes, then the visit itself
    select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
     order by visit_at limit 1;
    if not found then
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit', 'No visit is booked: book one');
    end if;
    v_owner := coalesce(b.executive_id, v_owner);
    v_k := case when t.cadence = 'visit_confirmation' then t.cadence_step else case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    v_want := case v_next
      when 1 then b.visit_at - make_interval(mins => coalesce((cd->'visit_confirmation'->>'minutes_before')::int, 60))
      when 2 then p_at + make_interval(mins => coalesce((cd->'visit_confirmation'->>'retry_minutes')::int, 10)) end;
    if v_next > 2 or v_want >= b.visit_at then
      return private.proposal('site_visit', b.visit_at, v_owner, null, null, null, 'The survey visit',
               case when v_noans then 'No answer before the visit: go as booked, the visit outcome takes over'
                    else 'The visit ' || private.when_words(b.visit_at, p_at) || ' carries the lead' end);
    end if;
    v_at := greatest(v_want, p_at + interval '1 minute');
    v_at := case when v_next = 2 then v_at else private.contact_time(p_lead, v_at, p_at, 'call', false, false) end;
    return private.proposal('call', v_at, v_owner, 'visit_confirmation', v_next, 2, 'Confirm the visit, try ' || v_next || ' of 2',
             v_try || ' ' || private.when_words(v_at, p_at) || ', before the visit ' || private.when_words(b.visit_at, p_at));

  elsif l.stage = 'survey_done' then
    return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'Survey done: the quote is next');

  elsif l.stage = 'quote_sent' then
    -- the proposal follow-ups on day 1, 3, 7 and 15 after the quote, while it is valid; then a re-quote
    select * into q from public.quotes where lead_id = p_lead and status in ('sent', 'booked') order by version desc limit 1;
    if not found then
      return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'No quote is out yet: make it');
    end if;
    v_qno := coalesce(q.quote_no, 'Quote ' || q.version);
    v_valid := q.valid_until;
    if v_valid is not null and v_valid < v_today then
      return private.quote_proposal(p_by, p_at, p_lead, 'Re-quote', v_qno || ' expired on ' || private.day_words(v_valid) || ': re-quote');
    end if;
    v_days := private.int_list(cd->'proposal'->'days', '{1,3,7,15}');
    v_of := cardinality(v_days);
    v_k := case when t.cadence = 'proposal' then t.cadence_step
                else private.attempts_since(p_lead, q.sent_at, false) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    v_day := case when v_next <= v_of then private.local_day(q.sent_at) + v_days[v_next] end;
    -- the customer's own decision date, ahead and while the quote holds, is the day to follow up
    if p_result = 'talked' and v_day is not null and l.decides_by > v_today and (v_valid is null or l.decides_by <= v_valid) then
      v_day := l.decides_by;
      v_why := 'Decides by ' || private.day_words(l.decides_by) || ': follow up that day';
    end if;
    if v_day is null or (v_valid is not null and v_day > v_valid) then
      v_at := greatest(private.follow_up_on(coalesce(v_valid, v_today) + 1), private.office_time(p_at + interval '10 minutes'));
      return private.proposal('quote', v_at, v_worker, null, null, null, 'Re-quote',
               'Follow-ups done; ' || v_qno || case when v_valid is not null then ' holds until ' || private.day_words(v_valid) else '' end
               || ': re-quote after it');
    end if;
    v_at := private.contact_time(p_lead, private.follow_up_on(v_day), p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'proposal', v_next, v_of, 'Follow-up ' || v_next || ' of ' || v_of || ' after the quote',
             coalesce(v_why, case when p_result = 'talked' then 'Connected: the next follow-up' else v_try end
                             || ' ' || private.when_words(v_at, p_at) || ', in office hours'));
  end if;
  return '{}'::jsonb;
end $$;

-- What the cadence proposes after this outcome, for someone who works the lead (open or Nurture).
create or replace function private.lead_next_proposal(p_by uuid, p_at timestamptz, p_lead uuid, p_result text default null,
  p_task uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v public.leads%rowtype;
begin
  select * into v from public.leads where id = p_lead;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(p_by, p_lead) = 'full', 'not_allowed');
  if v.status in ('lost', 'not_a_fit', 'won') then raise exception 'lead_closed'; end if;
  perform private.need(p_result is null or p_result in ('talked', 'no_answer', 'busy', 'switched_off', 'call_back', 'wrong_number'),
                       'invalid_value');
  perform private.need(p_task is null or exists (select 1 from public.tasks where id = p_task and lead_id = p_lead), 'not_found');
  return private.proposal_for(p_by, p_at, p_lead, p_result, p_task);
end $$;

-- ============================================================ 8. the one way to record what happened
-- lead_log: a call (verified with p_call, one of your call records; else typed by hand), a WhatsApp call
-- (never verified) or chat, a site or office visit, or a note. The call's answers fill the lead's fields (one
-- details line). p_task is the task it answers, closed with the outcome. p_next is the next action (a task of
-- its type, taking the proposal's cadence step; a changed proposal needs a reason) or a close (Nurture, Lost,
-- Disqualified); a visit is booked first with survey_book. An open lead is left with an open task.
-- p_details.at (in the past, up to 7 days) puts the line where it happened.
create or replace function private.lead_log(p_by uuid, p_at timestamptz, p_lead uuid, p_kind text, p_result text default null,
  p_note text default null, p_tags text[] default '{}', p_details jsonb default '{}', p_next jsonb default null,
  p_task uuid default null, p_call uuid default null, p_need_next boolean default true) returns public.timeline
language plpgsql security definer set search_path = public as $$
declare
  v         public.leads%rowtype := private.lead_for_work(p_by, p_lead, false);
  d         jsonb := coalesce(p_details, '{}');
  v_call    boolean := p_kind in ('call', 'whatsapp_call');
  v_result  text := case when p_kind in ('call', 'whatsapp_call') then p_result end;
  v_note    text := nullif(btrim(p_note), '');
  v_tags    text[] := coalesce(p_tags, '{}');
  v_sent    jsonb;
  v_got     jsonb;
  v_at      timestamptz := p_at;
  v_given   timestamptz;
  t         public.tasks%rowtype;
  cr        public.call_records%rowtype;
  v_secs    int;
  v_calls   int;
  v_answers jsonb;
  v_fields  text[];
  v_prop    jsonb := '{}';
  v_detail  jsonb;
  v_summary text;
  v_kind    text;
  v_line    bigint;
  v_type    text;
  v_close   text;
  v_next_at timestamptz;
  v_owner   uuid;
  v_default uuid;
  v_tkind   text;
  v_new     uuid;
  v_reason  text;
  v_metby   uuid;
  r         public.timeline%rowtype;
begin
  perform private.need(p_kind in ('call', 'whatsapp_call', 'whatsapp', 'site_visit', 'office_visit', 'note'), 'invalid_value');
  if v_call then
    perform private.need(p_result is not null, 'result_required');
    perform private.need(p_result in ('talked', 'no_answer', 'busy', 'switched_off', 'call_back', 'wrong_number'), 'invalid_value');
  end if;
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  v_sent := case when jsonb_typeof(d->'sent') = 'array' then d->'sent' end;
  v_got := case when jsonb_typeof(d->'received') = 'array' then d->'received' end;
  perform private.need((d->'sent' is null or v_sent is not null) and (d->'received' is null or v_got is not null)
                       and coalesce(d->>'from', 'us') in ('us', 'customer'), 'invalid_value');
  if p_kind in ('note', 'whatsapp') then
    perform private.need(v_note is not null or cardinality(v_tags) > 0 or jsonb_array_length(coalesce(v_sent, '[]')) > 0
                         or jsonb_array_length(coalesce(v_got, '[]')) > 0, 'note_required');
  end if;
  if jsonb_typeof(d->'met_by') <> 'null' then
    v_metby := case when jsonb_typeof(d->'met_by') = 'string' then private.as_uuid(d->>'met_by') end;
    perform private.need(exists (select 1 from public.staff where id = v_metby), 'invalid_value');
  end if;
  -- when it happened: a line logged later sits where it happened, up to 7 days back
  if jsonb_typeof(d->'at') <> 'null' then
    v_given := case when jsonb_typeof(d->'at') = 'string' then private.as_moment(d->>'at') end;
    perform private.need(v_given <= p_at + interval '5 minutes' and v_given >= p_at - interval '7 days', 'invalid_value');
    v_at := least(v_given, p_at);
  end if;

  -- the call from the call log: yours, not yet logged; a redial logs its whole conversation
  if p_call is not null then
    perform private.need(p_kind = 'call', 'invalid_value');
    select * into cr from public.call_records where id = p_call for update;
    if not found then raise exception 'not_found'; end if;
    perform private.need(cr.staff_id = p_by, 'call_not_yours');
    if cr.conversation_id is not null then
      select * into cr from public.call_records where id = cr.conversation_id for update;
    end if;
    perform private.need(cr.status not in ('logged', 'grouped'), 'call_logged');
    perform private.need(cr.status <> 'missed', 'invalid_value');
    perform private.need(cr.lead_id is null or cr.lead_id = p_lead, 'not_found');
    v_secs := cr.seconds + coalesce((select sum(g.seconds) from public.call_records g where g.conversation_id = cr.id), 0);
    v_calls := 1 + (select count(*) from public.call_records g where g.conversation_id = cr.id);
    if v_given is null then v_at := least(cr.started_at, p_at); end if;
  end if;

  -- the task it answers
  if p_task is not null then
    select * into t from public.tasks where id = p_task and lead_id = p_lead for update;
    if not found then raise exception 'not_found'; end if;
    perform private.need(not (t.kind in ('help_request', 'site_check', 'assign_visit') or (t.kind = 'visit' and t.ref_id is not null)),
                         'use_its_action');
  elsif cr.task_id is not null then
    select * into t from public.tasks where id = cr.task_id and lead_id = p_lead and status = 'open' for update;
  elsif p_kind in ('whatsapp', 'office_visit') then
    -- a chat or an office visit answers your own WhatsApp or office meeting due by today, when something else
    -- (the next action given, or another open task) still carries the lead
    select * into t from public.tasks x
     where x.lead_id = p_lead and x.status = 'open' and x.kind = case p_kind when 'whatsapp' then 'whatsapp' else 'meeting' end
       and (x.owner_id = p_by or (x.cover_id = p_by and x.cover_until > p_at))
       and x.due_at < private.local_at(private.local_day(p_at) + 1, '00:00')
       and (p_next is not null or exists (select 1 from public.tasks o where o.lead_id = p_lead and o.status = 'open' and o.id <> x.id))
     order by x.due_at, x.id limit 1 for update;
  end if;

  -- the next action, checked before anything is written
  if p_next is not null then
    perform private.need(jsonb_typeof(p_next) = 'object', 'invalid_value');
    perform private.need(v.status not in ('lost', 'not_a_fit', 'won'), 'lead_closed');
    v_type := p_next->>'type';
    v_close := p_next->>'close';
    if v_type = 'site_visit' then raise exception 'use_its_action'; end if;
    if v_close is not null then
      perform private.need(v_close in ('nurture', 'lost', 'disqualified') and v_type is null, 'invalid_value');
      perform private.need(v_close <> 'nurture' or private.as_date(p_next->>'until') > private.local_day(p_at), 'date_required');
      perform private.need(v_close = 'nurture' or length(btrim(coalesce(p_next->>'reason', ''))) > 0, 'reason_required');
    else
      perform private.need(v_type in ('call', 'whatsapp', 'office_meeting', 'quote'), 'invalid_value');
      perform private.need(jsonb_typeof(p_next->'at') = 'string', 'due_required');
      v_next_at := private.as_moment(p_next->>'at');
      perform private.need(v_next_at is not null, 'invalid_value');
      perform private.need(v_next_at > p_at, 'next_step_in_past');
      perform private.need(coalesce(p_next->>'proposed', 'false') = 'true' or nullif(btrim(p_next->>'reason'), '') is not null,
                           'reason_required');
      v_default := case when v_type = 'quote'
                        then coalesce((select x.owner_id from public.tasks x where x.lead_id = p_lead and x.kind = 'quote' and x.status = 'open'
                                        order by x.due_at limit 1),
                                      case when exists (select 1 from public.tasks x where x.lead_id = p_lead and x.kind = 'quote' and x.status = 'open')
                                           then null else private.next_step_owner(p_by, p_lead) end)
                        else private.next_step_owner(p_by, p_lead) end;
      v_owner := case when jsonb_typeof(p_next->'owner') = 'string' then private.as_uuid(p_next->>'owner') else v_default end;
      perform private.need(jsonb_typeof(p_next->'owner') is distinct from 'string' or v_owner is not null, 'invalid_value');
      perform private.need(v_owner is not distinct from v_default or v_owner = p_by or private.can(p_by, 'leads.assign'), 'not_allowed');
      perform private.need(v_owner is null or exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
    end if;
  end if;

  -- the answers given on the call: the lead's fields, as lead_update applies them, in one details line
  v_answers := case when jsonb_typeof(d->'answers') = 'object' then d->'answers' else '{}'::jsonb end;
  if v_answers <> '{}'::jsonb then
    v_fields := private.lead_apply(p_lead, p_at, v_answers);
    if cardinality(v_fields) > 0 then
      perform private.log_event(p_by, v_at, 'details', 'Details from the ' || case when v_call then 'call' else 'log' end || ' by '
                || private.staff_name(p_by) || ': ' || replace(array_to_string(v_fields, ', '), '_', ' '), p_lead => p_lead,
                p_detail => jsonb_build_object('fields', v_fields, 'answers', v_answers));
    end if;
  end if;

  -- what the cadence proposes after this outcome: the step the new next action takes
  if v_type is not null then
    v_prop := private.proposal_for(p_by, p_at, p_lead, v_result, t.id);
  end if;

  -- the line
  v_kind := case p_kind when 'call' then 'call' when 'whatsapp_call' then 'call' when 'whatsapp' then 'whatsapp'
                        when 'site_visit' then 'visit' when 'office_visit' then 'office_visit' else 'note' end;
  v_summary := case
    when v_call then case when p_kind = 'whatsapp_call' then 'WhatsApp call by ' else 'Call by ' end || private.staff_name(p_by)
                     || ': ' || private.call_word(p_result)
    when p_kind = 'whatsapp' and d->>'from' = 'customer' then 'WhatsApp from ' || v.name || ', logged by ' || private.staff_name(p_by)
    when p_kind = 'whatsapp' and jsonb_array_length(coalesce(v_sent, '[]')) > 0 then 'WhatsApp by ' || private.staff_name(p_by) || ': sent '
         || (select string_agg(case x when 'brochure' then 'the brochure' when 'quote' then 'the quote' when 'bill_ask' then 'the bill ask'
                                      when 'documents_list' then 'the documents list' when 'visit_confirm' then 'the visit time'
                                      when 'nurture' then 'a check-in' when 'referral_ask' then 'the referral ask'
                                      when 'intro' then 'the introduction' else replace(x, '_', ' ') end, ', ')
               from jsonb_array_elements_text(v_sent) x)
    when p_kind = 'whatsapp' then 'WhatsApp chat by ' || private.staff_name(p_by)
    when p_kind = 'site_visit' then 'Site visit by ' || private.staff_name(p_by) || coalesce(': met ' || nullif(btrim(d->>'met'), ''), '')
    when p_kind = 'office_visit' then 'Office visit' || coalesce(': ' || nullif(btrim(d->>'met'), '') || ' came', '') || ', logged by '
         || private.staff_name(p_by)
    else 'Note by ' || private.staff_name(p_by) end;
  v_detail := jsonb_strip_nulls(jsonb_build_object('kind', p_kind, 'met', d->'met', 'met_by', d->'met_by', 'at', d->'at',
                'from', d->'from', 'received', v_got, 'sent', v_sent,
                'answers', case when v_answers <> '{}'::jsonb then v_answers end));
  if cr.id is not null then
    v_detail := v_detail || jsonb_build_object('call_id', cr.id, 'seconds', v_secs, 'calls', v_calls, 'direction', cr.direction,
                                               'source', cr.source);
  end if;
  v_line := private.log_event(p_by, v_at, v_kind, v_summary, p_lead => p_lead, p_note => v_note, p_result => v_result,
              p_tags => v_tags, p_next_at => v_next_at, p_ref_table => case when t.id is not null then 'tasks' end, p_ref_id => t.id,
              p_detail => v_detail, p_verified => case when v_call then cr.id is not null end);

  -- the task it answers closes with the outcome; the call and the rest of its conversation are logged
  if t.id is not null and t.status = 'open' then
    perform private.task_close(p_by, p_at, t.id, 'done',
              case when v_call then private.call_word(p_result)
                   else case p_kind when 'whatsapp' then 'WhatsApp chat' when 'site_visit' then 'Site visit'
                                    when 'office_visit' then 'Office visit' else 'Note' end end
              || coalesce(': ' || v_note, ''));
    if cr.id is not null then update public.tasks set call_id = cr.id where id = t.id; end if;
  end if;
  if cr.id is not null then
    update public.call_records set status = 'logged', timeline_id = v_line, lead_id = coalesce(lead_id, p_lead),
           task_id = coalesce(task_id, t.id)
     where id = cr.id or conversation_id = cr.id;
  end if;

  -- Connected (or met) on a New lead: Contacted. A Nurture lead comes back with a call on or after its date
  -- (as before); its Nurture steps end. Before the date it stays Nurture unless the next action says otherwise
  -- (booking a visit, a quote or Won bring it back too).
  if v.status = 'open' and ((v_call and p_result = 'talked') or p_kind in ('site_visit', 'office_visit')) then
    perform private.lead_to_stage(p_by, p_at, p_lead, 'contacted');
  end if;
  if v.status = 'later' and v_call and private.local_day(p_at) >= v.revive_on then
    perform private.lead_reopen(p_by, p_at, p_lead, 'the call on the call-back date');
    update public.tasks set status = 'cancelled', outcome = 'Back from Nurture', done_by = p_by, done_at = p_at
     where lead_id = p_lead and status = 'open' and cadence = 'nurture';
  end if;

  -- the next action
  if v_close = 'nurture' then
    perform private.lead_mark_later(p_by, p_at, p_lead, private.as_date(p_next->>'until'), p_next->>'reason');
  elsif v_close = 'lost' then
    perform private.lead_mark_lost(p_by, p_at, p_lead, p_next->>'reason', nullif(btrim(p_next->>'note'), ''));
  elsif v_close = 'disqualified' then
    perform private.lead_mark_lost(p_by, p_at, p_lead, p_next->>'reason', null, null, null, true);
  elsif v_type is not null then
    v_reason := coalesce(nullif(btrim(p_next->>'reason'), ''), v_note, nullif(v_prop->>'why', ''),
                         case when v_result is not null then private.call_word(v_result) end);
    if v_type = 'quote' then
      v_new := private.quote_task(p_by, p_at, p_lead, v_owner, v_next_at);
    else
      v_tkind := case v_type when 'call' then case p_result when 'call_back' then 'call_back' when 'wrong_number' then 'find_number'
                                                          else 'follow_up' end
                             when 'whatsapp' then 'whatsapp' else 'meeting' end;
      v_new := private.task_new(p_by, p_at, v_tkind,
                 case v_tkind when 'find_number' then 'Find the right number: ' || v.name when 'whatsapp' then 'WhatsApp ' || v.name
                              when 'meeting' then 'Office meeting: ' || v.name else 'Call ' || v.name end,
                 v_next_at, v_owner, p_lead => p_lead, p_reason => v_reason);
      if v_type in ('call', 'whatsapp') and nullif(v_prop->>'cadence', '') is not null then
        update public.tasks set cadence = v_prop->>'cadence', cadence_step = (v_prop->>'step')::int, cadence_of = (v_prop->>'of')::int
         where id = v_new;
      end if;
    end if;
  end if;

  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  if p_need_next then
    perform private.need(v.status <> 'open' or exists (select 1 from public.tasks where lead_id = p_lead and status = 'open'),
                         'next_step_required');
  end if;
  select * into r from public.timeline where id = v_line;
  return r;
end $$;

-- Build 13 phones: the outcome sheet and the note, now through lead_log (a call at p_next_at is taken as the
-- person's own time, so no reason is asked). A note may leave a lead without a next action, as before.
create or replace function private.lead_log_call(p_by uuid, p_at timestamptz, p_lead uuid, p_result text,
  p_note text default null, p_tags text[] default '{}', p_next_at timestamptz default null, p_task uuid default null)
returns public.timeline language sql security definer set search_path = public as $$
  select * from private.lead_log(p_by, p_at, p_lead, 'call', p_result, p_note, p_tags, '{}'::jsonb,
           case when p_next_at is not null then jsonb_build_object('type', 'call', 'at', p_next_at, 'proposed', true) end,
           p_task, null::uuid, true)
$$;

create or replace function private.lead_add_note(p_by uuid, p_at timestamptz, p_lead uuid, p_note text,
  p_tags text[] default '{}', p_next_at timestamptz default null) returns public.timeline
language sql security definer set search_path = public as $$
  select * from private.lead_log(p_by, p_at, p_lead, 'note', null, p_note, p_tags, '{}'::jsonb,
           case when p_next_at is not null then jsonb_build_object('type', 'call', 'at', p_next_at, 'proposed', true) end,
           null::uuid, null::uuid, false)
$$;

-- ============================================================ 9. the next action, reminders, enquiries, reopening
-- Move a follow-up to another time with a reason (or to another person with Give leads), counted in moved,
-- with a next_action line. Visit tasks move with their visit (survey_move), checks and help their own way.
create or replace function private.task_move(p_by uuid, p_at timestamptz, p_task uuid, p_to timestamptz, p_reason text,
  p_owner uuid default null) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare
  t       public.tasks%rowtype;
  v_old   public.tasks%rowtype;
  v_owner uuid;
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
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_to > p_at, 'next_step_in_past');
  v_owner := coalesce(p_owner, t.owner_id);
  if v_owner is distinct from t.owner_id then
    perform private.need(private.can(p_by, 'leads.assign'), 'not_allowed');
    perform private.need(exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
  end if;
  v_old := t;
  update public.tasks set due_at = p_to, owner_id = v_owner, moved = moved + 1, reason = btrim(p_reason),
         cover_id = case when v_owner is distinct from t.owner_id or p_to >= t.cover_until then null else cover_id end,
         cover_until = case when v_owner is distinct from t.owner_id or p_to >= t.cover_until then null else cover_until end
   where id = t.id returning * into t;
  perform private.log_event(p_by, p_at, 'next_action', 'Next action moved by ' || private.staff_name(p_by) || ': '
            || private.day_words(private.local_day(v_old.due_at)) || ', ' || private.clock(v_old.due_at) || ' to '
            || private.day_words(private.local_day(p_to)) || ', ' || private.clock(p_to)
            || case when v_owner is distinct from v_old.owner_id then ', given to ' || private.staff_name(v_owner) else '' end,
            p_lead => t.lead_id, p_ref_table => 'tasks', p_ref_id => t.id,
            p_detail => jsonb_build_object('task_id', t.id, 'from', v_old.due_at, 'to', p_to, 'reason', btrim(p_reason),
                                           'owner_from', v_old.owner_id, 'owner_to', v_owner));
  if v_owner is distinct from v_old.owner_id then
    perform private.notify(p_by, v_owner, 'task', t.title, 'Given to you by ' || private.staff_name(p_by) || ': ' || btrim(p_reason),
              'tasks', t.id);
  end if;
  return t;
end $$;

-- Remind whoever has the next action (a watcher's way to act): a reminder push and a reminder line, once
-- an hour per person and lead.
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
  select * into t from public.tasks where lead_id = p_lead and status = 'open' order by due_at, id limit 1;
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

-- Every lead with this number (the last 10 digits), newest first, for the card on Add a lead: even the ones
-- the person cannot open, with whose it is and how far it got.
create or replace function private.lead_find_by_phone(p_by uuid, p_phone text)
returns table (lead_id uuid, name text, area text, stage text, status text, owner_id uuid, owner_name text, telecaller_name text,
               can_open boolean, last_activity_at timestamptz, job_no text)
language plpgsql stable security definer set search_path = public as $$
declare v_phone text := right(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), 10);
begin
  perform private.need(v_phone ~ '^[6-9][0-9]{9}$', 'phone_invalid');
  return query
  select l.id, l.name, l.area, l.stage, l.status, l.owner_id, o.name, tc.name, private.lead_access(p_by, l.id) is not null,
         private.last_activity(l.id), (select j.job_no from public.jobs j where j.lead_id = l.id order by j.booked_at limit 1)
    from public.leads l
    left join public.staff o on o.id = l.owner_id
    left join public.staff tc on tc.id = l.telecaller_id
   where v_phone = any (l.phones)
   order by l.created_at desc, l.id;
end $$;

-- A repeat enquiry joins its open or Nurture lead (a closed one is opened again with lead_reopen): the
-- enquiry is kept with its source, whoever has the next action gets a call back due in the first call time
-- (unless a call is due sooner), an enquiry push and an enquiry line.
create or replace function private.lead_add_enquiry(p_by uuid, p_at timestamptz, p_lead uuid, p_source text,
  p_details jsonb default '{}', p_note text default null) returns public.enquiries
language plpgsql security definer set search_path = public as $$
declare
  v     public.leads%rowtype;
  d     jsonb := coalesce(p_details, '{}');
  e     public.enquiries%rowtype;
  v_to  uuid;
  v_due timestamptz := private.office_due(p_at, coalesce((private.crm()->>'first_call_minutes')::int, 5));
begin
  select * into v from public.leads where id = p_lead for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(v.status in ('open', 'later'), 'lead_closed');
  perform private.need(p_source in ('website', 'ivr', 'whatsapp', 'call', 'walk_in', 'camp', 'referral', 'meta_form', 'indiamart',
                                    'justdial', 'list', 'old_crm', 'other'), 'invalid_value');
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  perform private.need(private.as_uuid(d->>'referrer_customer_id') is null
                       or exists (select 1 from public.customers where id = private.as_uuid(d->>'referrer_customer_id')), 'invalid_value');
  insert into public.enquiries (lead_id, source, campaign, ad, utm, referrer_customer_id, referrer_name, form_answers, note,
                                created_by, created_at)
  values (p_lead, p_source, nullif(btrim(d->>'campaign'), ''), nullif(btrim(d->>'ad'), ''),
          case when jsonb_typeof(d->'utm') = 'object' then d->'utm' else '{}' end,
          private.as_uuid(d->>'referrer_customer_id'), nullif(btrim(d->>'referrer_name'), ''),
          case when jsonb_typeof(d->'form_answers') = 'object' then d->'form_answers' else '{}' end,
          nullif(btrim(p_note), ''), p_by, p_at)
  returning * into e;
  v_to := private.next_action_owner(p_lead);
  if not exists (select 1 from public.tasks where lead_id = p_lead and status = 'open'
                  and kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'find_number') and due_at <= v_due) then
    perform private.task_quiet(p_by, p_at, 'call_back', 'Call back: ' || v.name, v_due, v_to, p_lead,
              'Enquiry again from ' || private.word(p_source));
  end if;
  perform private.log_event(p_by, p_at, 'enquiry', 'Enquiry again from ' || private.word(p_source) || ', added by ' || private.staff_name(p_by),
            p_lead => p_lead, p_note => p_note, p_ref_table => 'enquiries', p_ref_id => e.id,
            p_detail => jsonb_strip_nulls(jsonb_build_object('source', p_source, 'enquiry_id', e.id, 'campaign', e.campaign, 'ad', e.ad,
                                                             'referrer_name', e.referrer_name)));
  perform private.notify(p_by, v_to, 'enquiry', 'Enquiry again: ' || v.name,
            'From ' || private.word(p_source) || coalesce('. ' || nullif(btrim(p_note), ''), '') || '. Call back now.', 'leads', p_lead);
  perform private.lead_refresh(p_lead);
  return e;
end $$;

-- A Lost, Disqualified or Nurture lead opens again (New leads, Give leads or Every lead), with the reason:
-- no owner, back with the telecaller, the waiting follow-ups replaced by a first call (a new round of speed
-- to lead) and a new_lead push. With p_source the new enquiry that brought it back is kept.
create or replace function private.lead_open_again(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text,
  p_source text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype;
  v_tele uuid;
  v_from text;
  e      public.enquiries%rowtype;
begin
  select * into v from public.leads where id = p_lead for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(v.status in ('lost', 'not_a_fit', 'later'), 'lead_not_closed');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_source is null or p_source in ('website', 'ivr', 'whatsapp', 'call', 'walk_in', 'camp', 'referral',
                         'meta_form', 'indiamart', 'justdial', 'list', 'old_crm', 'other'), 'invalid_value');
  v_from := v.status;
  v_tele := case when private.can(p_by, 'leads.new') then p_by
                 when v.telecaller_id is not null and private.can(v.telecaller_id, 'leads.new') then v.telecaller_id
                 else coalesce(private.lead_telecaller(p_by), v.telecaller_id, p_by) end;
  update public.leads set status = 'open', owner_id = null, telecaller_id = v_tele, close_reason = null, revive_on = null,
         updated_at = p_at
   where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Opened again', p_lead => p_lead, p_kinds => private.follow_up_kinds());
  if p_source is not null then
    insert into public.enquiries (lead_id, source, note, created_by, created_at)
    values (p_lead, p_source, btrim(p_reason), p_by, p_at) returning * into e;
    perform private.log_event(p_by, p_at, 'enquiry', 'Enquiry again from ' || private.word(p_source) || ', added by '
              || private.staff_name(p_by), p_lead => p_lead, p_ref_table => 'enquiries', p_ref_id => e.id,
              p_detail => jsonb_build_object('source', p_source, 'enquiry_id', e.id));
  end if;
  perform private.log_event(p_by, p_at, 'status', 'Opened again by ' || private.staff_name(p_by) || ': ' || btrim(p_reason),
            p_lead => p_lead, p_detail => jsonb_strip_nulls(jsonb_build_object('from', v_from, 'to', 'open', 'reason', btrim(p_reason),
                                                                             'source', p_source, 'telecaller', v_tele)));
  perform private.task_quiet(p_by, p_at, 'first_call', 'First call: ' || v.name,
            private.office_due(p_at, coalesce((private.crm()->>'first_call_minutes')::int, 5)), v_tele, p_lead,
            'Opened again: ' || btrim(p_reason));
  perform private.notify(p_by, v_tele, 'new_lead', 'Opened again: ' || v.name, btrim(p_reason) || '. Call now.', 'leads', p_lead);
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- The electricity bill photo, already uploaded to lead-files at <lead id>/<name>.jpg; null takes it off.
create or replace function private.lead_set_bill(p_by uuid, p_at timestamptz, p_lead uuid, p_path text) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype := private.lead_for_work(p_by, p_lead, false);
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
  v_ok   boolean;
begin
  if v_path is not null then
    perform private.need(v_path like p_lead::text || '/%' and v_path ~ '^[0-9a-f-]{36}/[A-Za-z0-9_-]+\.jpg$', 'invalid_value');
    if to_regclass('storage.objects') is not null then
      execute 'select exists (select 1 from storage.objects where bucket_id = ''lead-files'' and name = $1)' into v_ok using v_path;
      perform private.need(v_ok, 'file_required');
    end if;
  end if;
  update public.leads set bill_photo_path = v_path, updated_at = p_at where id = p_lead returning * into v;
  perform private.log_event(p_by, p_at, 'details', case when v_path is null then 'Bill photo taken off by ' else 'Bill photo added by ' end
            || private.staff_name(p_by), p_lead => p_lead, p_detail => jsonb_build_object('fields', array['bill_photo_path']));
  return v;
end $$;

-- ============================================================ 10. calls from the phone's call log
-- A call as calls_sync answers it.
create or replace function private.call_json(p_call uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('device_id', c.device_id, 'call_id', c.id, 'lead_id', c.lead_id, 'lead_name', coalesce(l.name, cu.name),
           'status', c.status, 'seconds', c.seconds, 'direction', c.direction, 'started_at', c.started_at)
    from public.call_records c
    left join public.leads l on l.id = c.lead_id
    left join public.jobs j on j.id = c.job_id
    left join public.customers cu on cu.id = j.customer_id
   where c.id = p_call
$$;

-- Saves the phone's call log entries for the numbers of leads and customers the person sees (any other
-- number is left out, never stored). Each new entry (by its device id) gets its lead (the one given, else
-- the lead of the number, else a customer's job) and its status: a conversation at or above the talk line
-- is to_log, other outgoing and short calls are tries, missed and rejected calls from the customer missed.
-- A call within the redial time after the person's previous call with the number joins its conversation
-- (grouped; the first call waits for the outcome when either qualifies). A try from the dialpad adds one
-- folded call line and counts on the person's open call task; a missed call adds its own line, a call back
-- for whoever has the next action (unless one is open) and a missed_call push.
create or replace function private.calls_sync(p_by uuid, p_at timestamptz, p_calls jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  c        jsonb := coalesce(private.crm()->'calls', '{}');
  v_min    int := coalesce((c->>'min_talk_seconds')::int, 20);
  v_redial int := coalesce((c->>'redial_minutes')::int, 15);
  e        jsonb;
  v_out    jsonb := '[]';
  cr       public.call_records%rowtype;
  prev     public.call_records%rowtype;
  v_first  public.call_records%rowtype;
  l        public.leads%rowtype;
  t        public.tasks%rowtype;
  v_phone  text;
  v_dir    text;
  v_start  timestamptz;
  v_secs   int;
  v_arka   boolean;
  v_lead   uuid;
  v_job    uuid;
  v_task   uuid;
  v_status text;
  v_line   bigint;
  v_to     uuid;
begin
  perform private.need(p_by is not null and exists (select 1 from public.staff where id = p_by and active), 'not_staff');
  perform private.need(jsonb_typeof(p_calls) = 'array' and jsonb_array_length(p_calls) <= 500, 'invalid_value');
  for e in select x from jsonb_array_elements(p_calls) x loop
    perform private.need(jsonb_typeof(e) = 'object' and nullif(btrim(e->>'device_id'), '') is not null
                         and e->>'direction' in ('outgoing', 'incoming', 'missed', 'rejected')
                         and jsonb_typeof(e->'started_at') = 'string' and private.as_moment(e->>'started_at') is not null
                         and coalesce(jsonb_typeof(e->'seconds'), 'null') in ('number', 'null'), 'invalid_value');
  end loop;
  for e in select x from jsonb_array_elements(p_calls) x order by private.as_moment(x->>'started_at'), x->>'device_id' loop
    select * into cr from public.call_records where staff_id = p_by and device_id = btrim(e->>'device_id');
    if found then
      v_out := v_out || jsonb_build_array(private.call_json(cr.id));
      continue;
    end if;
    v_phone := right(regexp_replace(coalesce(e->>'phone', ''), '\D', '', 'g'), 10);
    v_dir := e->>'direction';
    v_start := private.as_moment(e->>'started_at');
    v_secs := least(86400, greatest(0, coalesce(round((e->>'seconds')::numeric)::int, 0)));
    v_arka := coalesce(e->'from_arka' = 'true'::jsonb, false);
    -- the lead or the customer's job of the number: the person sees it, and the number is its own
    v_lead := null; v_job := null; v_task := null;
    if length(v_phone) = 10 then
      select x.id into v_lead from public.leads x
       where x.id = private.as_uuid(e->>'lead_id') and (v_phone = any (x.phones) or x.second_contact_phone = v_phone)
         and private.lead_access(p_by, x.id) in ('full', 'watch');
      if v_lead is null then
        select x.id into v_lead from public.leads x
         where (v_phone = any (x.phones) or x.second_contact_phone = v_phone) and x.status in ('open', 'later')
           and private.lead_access(p_by, x.id) in ('full', 'watch')
         order by x.created_at desc limit 1;
      end if;
      if v_lead is null then
        select j.id, j.lead_id into v_job, v_lead from public.jobs j join public.customers cu on cu.id = j.customer_id
         where v_phone = any (cu.phones) and j.state <> 'cancelled' and private.job_access(p_by, j.id)
         order by j.booked_at desc limit 1;
      end if;
    end if;
    if v_lead is null then
      v_out := v_out || jsonb_build_array(jsonb_build_object('device_id', btrim(e->>'device_id'), 'call_id', null, 'lead_id', null,
                 'lead_name', null, 'status', 'ignored', 'seconds', v_secs, 'direction', v_dir, 'started_at', v_start));
      continue;
    end if;
    if v_job is null then v_job := (select j.id from public.jobs j where j.lead_id = v_lead and j.state <> 'cancelled' limit 1); end if;
    select x.id into v_task from public.tasks x where x.id = private.as_uuid(e->>'task_id') and x.lead_id = v_lead and x.status = 'open';
    v_status := case when v_dir in ('missed', 'rejected') then 'missed' when v_secs >= v_min then 'to_log' else 'try' end;
    -- a redial joins the conversation it continues, while that conversation still waits
    v_first := null;
    if v_status <> 'missed' then
      select * into prev from public.call_records p
       where p.staff_id = p_by and p.phone = v_phone and p.direction not in ('missed', 'rejected') and p.started_at < v_start
         and p.started_at + make_interval(secs => p.seconds) + make_interval(mins => v_redial) >= v_start
       order by p.started_at desc limit 1;
      if found then
        select * into v_first from public.call_records where id = coalesce(prev.conversation_id, prev.id);
        if v_first.status not in ('to_log', 'try') then v_first := null; end if;
      end if;
    end if;
    insert into public.call_records (staff_id, lead_id, job_id, task_id, phone, direction, started_at, seconds, sim, source, device_id,
                                     status, conversation_id)
    values (p_by, v_lead, v_job, v_task, v_phone, v_dir, v_start, v_secs, nullif(btrim(e->>'sim'), ''),
            case when v_arka then 'arka' else 'dialpad' end, btrim(e->>'device_id'),
            case when v_first.id is not null then 'grouped' else v_status end, v_first.id)
    returning * into cr;
    if v_first.id is not null and v_status = 'to_log' and v_first.status = 'try' then
      update public.call_records set status = 'to_log' where id = v_first.id;
    end if;
    select * into l from public.leads where id = v_lead;
    if v_status = 'missed' then
      v_line := private.log_event(p_by, v_start, 'call', 'Missed call from ' || l.name, p_lead => v_lead, p_result => 'missed',
                  p_verified => true, p_detail => jsonb_build_object('call_id', cr.id, 'seconds', 0, 'direction', v_dir,
                                                                    'source', cr.source, 'missed', true));
      update public.call_records set timeline_id = v_line where id = cr.id;
      v_to := case when l.status = 'won'
                   then coalesce((select p.staff_id from public.job_people p join public.staff s on s.id = p.staff_id
                                   where p.job_id = v_job and p.role = 'sales_executive' and s.active limit 1), p_by)
                   else coalesce(private.next_action_owner(v_lead), p_by) end;
      if not exists (select 1 from public.tasks where lead_id = v_lead and status = 'open' and kind = 'call_back') then
        perform private.task_quiet(p_by, p_at, 'call_back', 'Call back: ' || l.name, p_at, v_to, v_lead,
                  'Missed call at ' || private.clock(v_start));
      end if;
      insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
      values (v_to, 'missed_call', 'Missed call: ' || l.name,
              'At ' || private.clock(v_start) || ' on ' || private.staff_name(p_by) || '''s phone. Call back now.', 'leads', v_lead);
      perform private.lead_refresh(v_lead);
    elsif v_status = 'try' and not v_arka then
      select * into t from public.tasks x where x.id = coalesce(v_task, (select y.id from public.tasks y
                 where y.lead_id = v_lead and y.status = 'open'
                   and y.kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'find_number')
                   and (y.owner_id = p_by or (y.cover_id = p_by and y.cover_until > p_at))
                 order by y.due_at, y.id limit 1));
      v_line := private.log_event(p_by, v_start, 'call', 'Call by ' || private.staff_name(p_by) || ': '
                  || case when v_secs = 0 then 'No answer' else 'under the talk line' end,
                  p_lead => v_lead, p_result => case when v_secs = 0 then 'no_answer' end, p_verified => true,
                  p_ref_table => case when t.id is not null then 'tasks' end, p_ref_id => t.id,
                  p_detail => jsonb_build_object('try', true, 'call_id', cr.id, 'seconds', v_secs, 'direction', v_dir, 'source', 'dialpad'));
      update public.call_records set timeline_id = v_line where id = cr.id;
      if t.id is not null then update public.tasks set tries = tries + 1 where id = t.id; end if;
      perform private.lead_refresh(v_lead);
    end if;
    v_out := v_out || jsonb_build_array(private.call_json(cr.id));
  end loop;
  return jsonb_build_object('calls', v_out);
end $$;

-- The caller card for a lead's number: "Quote sent · with Aryan · decides by Fri".
create or replace function private.caller_line(p_lead uuid, p_at timestamptz) returns text
language sql stable security definer set search_path = public as $$
  select case when l.status = 'later' then 'Nurture until ' || private.day_words(l.revive_on)
              else private.stage_label('lead', l.stage) end
         || coalesce(' · with ' || coalesce(o.name, tc.name), '')
         || case when l.decides_by >= private.local_day(p_at)
                 then ' · decides by ' || case when l.decides_by - private.local_day(p_at) < 7 then to_char(l.decides_by, 'Dy')
                                               else to_char(l.decides_by, 'FMDD Mon') end
                 else '' end
    from public.leads l
    left join public.staff o on o.id = l.owner_id
    left join public.staff tc on tc.id = l.telecaller_id
   where l.id = p_lead
$$;

-- The numbers this person's phone may match: the open and Nurture leads they see (full or watch), with the
-- second contact, and the customers of the active jobs they see. Only these calls ever leave the phone.
create or replace function private.my_lead_phones(p_by uuid, p_at timestamptz)
returns table (phone text, lead_id uuid, job_id uuid, name text, line text)
language sql stable security definer set search_path = public as $$
  with seen as (
    select l.* from public.leads l where l.status in ('open', 'later') and private.lead_access(p_by, l.id) in ('full', 'watch')),
  jobs_seen as (
    select j.id, j.job_no, j.stage, cu.name, cu.phones,
           (select s.name from public.job_people p join public.staff s on s.id = p.staff_id
             where p.job_id = j.id and p.role = 'sales_executive' limit 1) as exec_name
      from public.jobs j join public.customers cu on cu.id = j.customer_id
     where j.state <> 'cancelled' and private.job_access(p_by, j.id))
  select x.phone, l.id, null::uuid, l.name, private.caller_line(l.id, p_at)
    from seen l cross join lateral unnest(l.phones) as x(phone)
  union all
  select l.second_contact_phone, l.id, null::uuid, coalesce(nullif(btrim(l.second_contact_name), ''), 'Second contact') || ', for ' || l.name,
         private.caller_line(l.id, p_at)
    from seen l where l.second_contact_phone is not null
  union all
  select x.phone, null::uuid, j.id, j.name, 'Job ' || j.job_no || ' · ' || private.stage_label('job', j.stage)
         || coalesce(' · with ' || j.exec_name, '')
    from jobs_seen j cross join lateral unnest(j.phones) as x(phone)
$$;

-- The day ends without an outcome: conversations still waiting from before the cutoff (today's settle time
-- once it has passed, else midnight) become unlogged, each with a call line "Spoke 4 min, no outcome given"
-- (the contact counts: a New lead is Contacted); tries dialled from Arka that nobody logged get their folded
-- line and count on the call task. p_staff: one person's calls only.
create or replace function private.calls_settle(p_staff uuid default null, p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_settle time := coalesce((private.crm()->'calls'->>'settle_time')::time, '20:30');
  v_today  date := private.local_day(p_at);
  v_cut    timestamptz := case when (p_at at time zone private.att_tz(private.att_settings()))::time >= v_settle
                               then private.local_at(v_today, v_settle) else private.local_at(v_today, '00:00') end;
  f        public.call_records%rowtype;
  l        public.leads%rowtype;
  t        public.tasks%rowtype;
  v_secs   int;
  v_calls  int;
  v_line   bigint;
  n        int := 0;
begin
  for f in select * from public.call_records
            where status = 'to_log' and conversation_id is null and started_at < v_cut and lead_id is not null
              and (p_staff is null or staff_id = p_staff)
            order by started_at for update loop
    v_secs := f.seconds + coalesce((select sum(g.seconds) from public.call_records g where g.conversation_id = f.id), 0);
    v_calls := 1 + (select count(*) from public.call_records g where g.conversation_id = f.id);
    v_line := private.log_event(f.staff_id, f.started_at, 'call', 'Spoke ' || private.talk_time(v_secs) || ', no outcome given',
                p_lead => f.lead_id, p_result => 'talked', p_verified => true,
                p_detail => jsonb_build_object('unlogged', true, 'call_id', f.id, 'seconds', v_secs, 'calls', v_calls,
                                               'direction', f.direction, 'source', f.source));
    update public.call_records set status = 'unlogged', timeline_id = v_line where id = f.id or conversation_id = f.id;
    select * into l from public.leads where id = f.lead_id;
    if l.status = 'open' then perform private.lead_to_stage(f.staff_id, f.started_at, f.lead_id, 'contacted'); end if;
    perform private.lead_refresh(f.lead_id);
    n := n + 1;
  end loop;
  for f in select c.* from public.call_records c
            where c.source = 'arka' and c.timeline_id is null and c.status in ('try', 'grouped') and c.started_at < v_cut
              and c.lead_id is not null and (p_staff is null or c.staff_id = p_staff)
              and (c.status = 'try' or exists (select 1 from public.call_records x where x.id = c.conversation_id and x.status = 'try'))
            order by c.started_at for update loop
    select * into t from public.tasks x where x.id = coalesce((select y.id from public.tasks y where y.id = f.task_id and y.status = 'open'),
               (select y.id from public.tasks y where y.lead_id = f.lead_id and y.status = 'open'
                   and y.kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'find_number')
                   and (y.owner_id = f.staff_id or y.cover_id = f.staff_id) order by y.due_at, y.id limit 1));
    v_line := private.log_event(f.staff_id, f.started_at, 'call', 'Call by ' || private.staff_name(f.staff_id) || ': '
                || case when f.seconds = 0 then 'No answer' else 'under the talk line' end,
                p_lead => f.lead_id, p_result => case when f.seconds = 0 then 'no_answer' end, p_verified => true,
                p_ref_table => case when t.id is not null then 'tasks' end, p_ref_id => t.id,
                p_detail => jsonb_build_object('try', true, 'call_id', f.id, 'seconds', f.seconds, 'direction', f.direction, 'source', 'arka'));
    update public.call_records set timeline_id = v_line where id = f.id;
    if t.id is not null then update public.tasks set tries = tries + 1 where id = t.id; end if;
    perform private.lead_refresh(f.lead_id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- Your conversations waiting for an outcome, newest first, after your older ones are settled; seconds is the
-- conversation's talk time and calls how many calls it has.
create or replace function private.my_calls_to_log(p_by uuid, p_at timestamptz)
returns table (call_id uuid, lead_id uuid, lead_name text, phone text, direction text, started_at timestamptz, seconds int, calls int)
language plpgsql security definer set search_path = public as $$
begin
  perform private.calls_settle(p_by, p_at);
  return query
  select f.id, f.lead_id, l.name, f.phone, f.direction, f.started_at,
         (f.seconds + coalesce((select sum(g.seconds) from public.call_records g where g.conversation_id = f.id), 0))::int,
         (1 + (select count(*) from public.call_records g where g.conversation_id = f.id))::int
    from public.call_records f join public.leads l on l.id = f.lead_id
   where f.staff_id = p_by and f.status = 'to_log'
   order by f.started_at desc, f.id;
end $$;

-- ============================================================ 11. Needs attention: what broke its time limit
-- first_call_late: a first call not made 30 minutes (of office time) after the lead came in; attempt_overdue:
-- a follow-up 2 hours past its time; outcome_missing: a conversation 30 minutes after it ended with no outcome;
-- survey_unassigned: a visit with no executive at its deadline; quote_late: a quote task past its time;
-- no_next_action: an open lead with no open task; unlogged_calls: one row per person with today's count
-- (Settings, crm.sla). Every lead sees everyone's; a watcher the sales team's and their own; others their own.
create or replace function private.needs_attention(p_viewer uuid, p_staff uuid, p_at timestamptz)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language sql stable security definer set search_path = public as $$
  with sla as (
    select coalesce((private.crm()->'sla'->>'first_call_minutes')::int, 30) as first_call,
           coalesce((private.crm()->'sla'->>'attempt_overdue_minutes')::int, 120) as overdue,
           coalesce((private.crm()->'sla'->>'outcome_missing_minutes')::int, 30) as outcome),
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
      from public.tasks t join public.leads l on l.id = t.lead_id
     where t.status = 'open' and t.kind = 'quote' and t.due_at < p_at and l.status in ('open', 'later')
    union all
    select 'no_next_action', l.id, l.name, null, null, coalesce(l.owner_id, l.telecaller_id),
           coalesce((select max(x.done_at) from public.tasks x where x.lead_id = l.id), l.updated_at),
           jsonb_build_object('words', 'No next action')
      from public.leads l
     where l.status = 'open' and not exists (select 1 from public.tasks x where x.lead_id = l.id and x.status = 'open')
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
     and (private.can(p_viewer, 'leads.all')
          or i.owner_id = p_viewer
          or (i.owner_id is not null and private.can(p_viewer, 'leads.watch') and private.works_leads(i.owner_id)))
   order by i.kind, i.due_at nulls last, i.lead_name
$$;

-- ============================================================ 12. leave cover
-- The backup who covers a person's calls on a day they are away; null clears it.
create or replace function private.staff_set_backup(p_by uuid, p_at timestamptz, p_staff uuid, p_backup uuid) returns public.staff
language plpgsql security definer set search_path = public as $$
declare s public.staff%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  select * into s from public.staff where id = p_staff and active for update;
  if not found then raise exception 'not_staff'; end if;
  perform private.need(p_backup is distinct from p_staff, 'backup_self');
  perform private.need(p_backup is null or exists (select 1 from public.staff where id = p_backup and active), 'not_staff');
  update public.staff set backup_id = p_backup where id = p_staff returning * into s;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.backup', 'staff', p_staff, jsonb_build_object('name', s.name, 'backup', p_backup));
  return s;
end $$;

-- Every 15 minutes on working days: someone tracked with a backup who has not checked in an hour after the
-- office opens has their open calls and WhatsApps due today or late covered by the backup until the end of the
-- day; the backup gets one covering push a day for that person. Checking in ends the cover (check-in), and a
-- cover never carries to the next day.
create or replace function private.apply_cover(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_today date := private.local_day(p_at);
  v_start time := coalesce((s->>'office_start')::time, '10:00');
  v_end   timestamptz := private.local_at(v_today + 1, '00:00');
  p       record;
  v_n     int;
  n       int := 0;
begin
  update public.tasks set cover_id = null, cover_until = null where cover_id is not null and cover_until <= p_at;
  if not private.is_working_day(v_today, s) or p_at < private.local_at(v_today, v_start) + interval '60 minutes' then return 0; end if;
  for p in select x.id, x.name, x.backup_id from public.staff x join public.staff b on b.id = x.backup_id
            where x.active and x.tracked and b.active
              and not exists (select 1 from public.attendance_days d where d.staff_id = x.id and d.day = v_today and d.check_in_at is not null) loop
    update public.tasks set cover_id = p.backup_id, cover_until = v_end
     where owner_id = p.id and status = 'open'
       and kind in ('first_call', 'follow_up', 'call_back', 'understand_call', 'call_before_visit', 'whatsapp')
       and due_at < v_end and cover_id is distinct from p.backup_id;
    get diagnostics v_n = row_count;
    if v_n > 0 then
      n := n + v_n;
      if not exists (select 1 from public.notifications where to_staff = p.backup_id and kind = 'covering' and ref_id = p.id
                      and private.local_day(created_at) = v_today) then
        insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
        values (p.backup_id, 'covering', 'Covering for ' || p.name || ' today',
                p.name || ' has not checked in: their calls due today are on your My Day until they do.', 'staff', p.id);
      end if;
    end if;
  end loop;
  return n;
end $$;

-- ============================================================ 13. a quote past its valid-until day
-- Daily, early: the proposal follow-ups of a sent quote past its valid-until day (with no newer quote) end,
-- and the quote task asks for a re-quote: "Re-quote: R-118 expired on 15 Nov".
create or replace function private.quotes_expire(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare
  q       record;
  v_title text;
  v_task  uuid;
  n       int := 0;
begin
  for q in select x.*, l.name as lead_name, coalesce(l.owner_id, l.telecaller_id) as worker
             from public.quotes x join public.leads l on l.id = x.lead_id
            where x.status = 'sent' and x.valid_until < private.local_day(p_at) and l.status = 'open'
              and not exists (select 1 from public.quotes y where y.lead_id = x.lead_id and y.version > x.version)
              and not exists (select 1 from public.tasks t where t.ref_table = 'quotes' and t.ref_id = x.id) loop
    update public.tasks set status = 'cancelled', outcome = 'Quote expired', done_at = p_at
     where lead_id = q.lead_id and status = 'open' and cadence = 'proposal';
    v_title := 'Re-quote: ' || coalesce(q.quote_no, 'Quote ' || q.version) || ' expired on ' || to_char(q.valid_until, 'FMDD Mon');
    v_task := (select id from public.tasks where lead_id = q.lead_id and kind = 'quote' and status = 'open' order by due_at limit 1);
    if v_task is not null then
      update public.tasks set title = v_title, ref_table = 'quotes', ref_id = q.id where id = v_task;
    else
      perform private.task_new(null, p_at, 'quote', v_title, private.quote_due(p_at), q.worker, p_lead => q.lead_id,
                p_reason => 'The price held until ' || private.day_words(q.valid_until), p_ref_table => 'quotes', p_ref_id => q.id);
    end if;
    perform private.log_event(null, p_at, 'quote', 'Quote ' || coalesce(q.quote_no, q.version::text) || ' expired on '
              || private.day_words(q.valid_until) || ': re-quote', p_lead => q.lead_id, p_ref_table => 'quotes', p_ref_id => q.id);
    n := n + 1;
  end loop;
  return n;
end $$;

-- ============================================================ 14. My Day and the Leads list
drop function public.my_day(uuid);
drop function private.my_day(uuid, timestamptz);

-- My Day (as before) with what Build 14 shows: each task's action, its cadence step (attempt) and tries,
-- the person whose task you cover today (covered tasks are on the backup's day), whether you may open what
-- it is about, and whether it comes from a lead or a job. p_viewer: who is looking (for can_open).
create function private.my_day(p_staff uuid, p_at timestamptz, p_viewer uuid default null)
returns table (task_id uuid, kind text, filter_group text, title text, reason text, due_at timestamptz, status text,
               section text, is_late boolean, paused boolean, is_helper boolean, lead_id uuid, lead_name text, lead_area text,
               dots smallint, pay_way text, job_id uuid, job_no text, customer_name text, ref_table text, ref_id uuid,
               owner_id uuid, outcome text, done_at timestamptz, sort_order int,
               action text, attempt int, cadence text, cadence_step int, cadence_of int, tries int, cover_for uuid,
               can_open boolean, source text)
language sql stable security definer set search_path = public as $$
  with mine as (
    select t.*, (coalesce(t.cover_id = p_staff, false) and t.owner_id is distinct from p_staff) as covering,
           private.local_day(p_at) as today
      from public.tasks t
     where t.owner_id = p_staff
        or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_staff)
        or (t.cover_id = p_staff and ((t.status = 'open' and t.cover_until > p_at) or (t.status = 'done' and t.done_by = p_staff)))),
  marked as (
    select m.*, case
             when m.status = 'open' and m.kind = 'help_request' then 'help'
             when m.status = 'open' and m.due_at < p_at then 'late'
             when m.status = 'open' and private.local_day(m.due_at) = m.today then 'today'
             when m.status = 'open' and private.local_day(m.due_at) = m.today + 1 then 'tomorrow'
             when m.status = 'open' and m.kind = 'assign_visit' then 'today'
             when m.status = 'done' and private.local_day(m.done_at) = m.today then 'done' end as sect
      from mine m)
  select m.id, m.kind, m.filter_group, m.title, m.reason, m.due_at, m.status, m.sect, m.status = 'open' and m.due_at < p_at,
         m.status = 'open' and m.filter_group = 'calls' and m.kind <> 'help_request'
           and exists (select 1 from public.help_requests hr where hr.lead_id = m.lead_id and hr.status = 'open'
                        and hr.from_staff = m.owner_id),
         m.owner_id is distinct from p_staff and not m.covering, m.lead_id, l.name, l.area, l.dots, l.pay_way, m.job_id, j.job_no,
         c.name, m.ref_table, m.ref_id, m.owner_id, m.outcome, m.done_at,
         (row_number() over (order by case m.sect when 'help' then 1 when 'late' then 2 when 'today' then 3 when 'tomorrow' then 4 else 5 end,
                                     case when m.sect = 'done' then m.done_at else m.due_at end, l.dots desc nulls last, m.id))::int,
         m.action, m.cadence_step, m.cadence, m.cadence_step, m.cadence_of, m.tries,
         case when m.covering then m.owner_id end,
         case when m.job_id is not null then private.job_access(coalesce(p_viewer, p_staff), m.job_id)
              when m.lead_id is not null then private.lead_access(coalesce(p_viewer, p_staff), m.lead_id) is not null
              else true end,
         case when m.lead_id is not null then 'lead' else 'job' end
    from marked m
    left join public.leads l on l.id = m.lead_id
    left join public.jobs j on j.id = m.job_id
    left join public.customers c on c.id = j.customer_id
   where m.sect is not null
   order by 25
$$;

-- My Day of the signed-in person; someone else's with Watch the sales team's tasks (for those who work
-- leads) or Every lead (anyone).
create function public.my_day(p_staff uuid default null)
returns table (task_id uuid, kind text, filter_group text, title text, reason text, due_at timestamptz, status text,
               section text, is_late boolean, paused boolean, is_helper boolean, lead_id uuid, lead_name text, lead_area text,
               dots smallint, pay_way text, job_id uuid, job_no text, customer_name text, ref_table text, ref_id uuid,
               owner_id uuid, outcome text, done_at timestamptz, sort_order int,
               action text, attempt int, cadence text, cadence_step int, cadence_of int, tries int, cover_for uuid,
               can_open boolean, source text)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if p_staff is not null and p_staff <> v_me
     and not (private.can(v_me, 'leads.all') or (private.can(v_me, 'tasks.watch') and private.works_leads(p_staff))) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.my_day(coalesce(p_staff, v_me), now(), v_me);
end $$;

-- What the Leads queues show about one lead besides its own columns: its next action (the earliest open task),
-- its enquiries, its newest key event, its visit, its newest sent quote, and the person's access. Read for the
-- lead_list view; everything but the access is left out unless the person works or watches the lead.
create or replace function public.lead_summary(p_lead uuid)
returns table (next_task_id uuid, next_action text, next_kind text, next_reason text, next_is_late boolean, next_cadence text,
               next_cadence_step int, next_cadence_of int, next_tries int, enquiries int, last_source text,
               last_activity_at timestamptz, visit_id uuid, visit_at timestamptz, visit_status text, quote_no text,
               quote_valid_until date, access text)
language sql stable security definer set search_path = public as $$
  with a as (select private.lead_access(public.current_staff_id(), p_lead) as access),
  n as (select t.* from public.tasks t where t.lead_id = p_lead and t.status = 'open' order by t.due_at, t.id limit 1),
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
    from (select a.access, coalesce(a.access in ('full', 'watch'), false) as ok from a) a
    left join n on true left join b on true left join q on true left join e on true
$$;

drop view public.lead_list;
create view public.lead_list with (security_invoker = true) as
select l.*, o.name as owner_name, t.name as telecaller_name,
       (select label from public.stage_names where pipeline = 'lead' and key = l.stage) as stage_label,
       exists (select 1 from public.help_requests h where h.lead_id = l.id and h.status = 'open') as help_open,
       g.next_task_id, g.next_action, g.next_kind, g.next_reason, coalesce(g.next_is_late, false) as next_is_late, g.next_cadence,
       g.next_cadence_step, g.next_cadence_of, coalesce(g.next_tries, 0) as next_tries, coalesce(g.enquiries, 0) as enquiries,
       g.last_source, g.last_activity_at, g.visit_id, g.visit_at, g.visit_status, g.quote_no, g.quote_valid_until, g.access
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- Whether the signed-in person works the lead (full access), for the lead-files upload policy.
create or replace function public.can_work_lead(p_lead uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(private.lead_access(public.current_staff_id(), p_lead) = 'full', false)
$$;

-- ============================================================ 15. lead files (Supabase Storage, private)
-- The bill photo and the booking receipt at <lead id>/<name>.jpg: whoever sees the lead (full or watch) reads
-- them, whoever works it uploads.
do $do$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('lead-files', 'lead-files', false, 5242880, array['image/jpeg']) on conflict (id) do nothing;
    -- lead_set_bill confirms the photo exists; this lets the server's own role look, whatever its row-security settings
    create policy lead_files_server_check on storage.objects for select to postgres using (bucket_id = 'lead-files');
    create policy lead_files_read on storage.objects for select to authenticated using (
      bucket_id = 'lead-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_see_lead(((storage.foldername(name))[1])::uuid, true) end);
    create policy lead_files_upload on storage.objects for insert to authenticated with check (
      bucket_id = 'lead-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_work_lead(((storage.foldername(name))[1])::uuid) end);
    create policy lead_files_replace on storage.objects for update to authenticated using (
      bucket_id = 'lead-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_work_lead(((storage.foldername(name))[1])::uuid) end);
  end if;
end
$do$;

-- ============================================================ 16. the live feed: the two new tables
do $do$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['call_records', 'enquiries'] loop
      if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end
$do$;

-- ============================================================ 17. what the app calls
create or replace function public.lead_log(p_lead uuid, p_kind text, p_result text default null, p_note text default null,
  p_tags text[] default '{}', p_details jsonb default '{}', p_next jsonb default null, p_task uuid default null,
  p_call uuid default null) returns public.timeline
language sql security definer set search_path = public as $$
  select * from private.lead_log(public.current_staff_id(), now(), p_lead, p_kind, p_result, p_note, p_tags, p_details, p_next,
                                 p_task, p_call, true)
$$;

create or replace function public.lead_next_proposal(p_lead uuid, p_result text default null, p_task uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.lead_next_proposal(public.current_staff_id(), now(), p_lead, p_result, p_task)
$$;

create or replace function public.task_move(p_task uuid, p_at timestamptz, p_reason text, p_owner uuid default null) returns public.tasks
language sql security definer set search_path = public as $$
  select * from private.task_move(public.current_staff_id(), now(), p_task, p_at, p_reason, p_owner)
$$;

create or replace function public.lead_remind(p_lead uuid, p_note text default null) returns public.timeline
language sql security definer set search_path = public as $$
  select * from private.lead_remind(public.current_staff_id(), now(), p_lead, p_note)
$$;

create or replace function public.lead_find_by_phone(p_phone text)
returns table (lead_id uuid, name text, area text, stage text, status text, owner_id uuid, owner_name text, telecaller_name text,
               can_open boolean, last_activity_at timestamptz, job_no text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.new')) then raise exception 'not_allowed'; end if;
  return query select * from private.lead_find_by_phone(public.current_staff_id(), p_phone);
end $$;

create or replace function public.lead_add_enquiry(p_lead uuid, p_source text, p_details jsonb default '{}', p_note text default null)
returns public.enquiries
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.new')) then raise exception 'not_allowed'; end if;
  return private.lead_add_enquiry(public.current_staff_id(), now(), p_lead, p_source, p_details, p_note);
end $$;

create or replace function public.lead_reopen(p_lead uuid, p_reason text, p_source text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.new') or public.has_right('leads.assign') or public.has_right('leads.all')) then
    raise exception 'not_allowed';
  end if;
  return private.lead_open_again(public.current_staff_id(), now(), p_lead, p_reason, p_source);
end $$;

create or replace function public.lead_set_bill(p_lead uuid, p_path text) returns public.leads
language sql security definer set search_path = public as $$
  select * from private.lead_set_bill(public.current_staff_id(), now(), p_lead, p_path)
$$;

create or replace function public.calls_sync(p_calls jsonb) returns jsonb
language sql security definer set search_path = public as $$
  select private.calls_sync(public.current_staff_id(), now(), p_calls)
$$;

create or replace function public.my_lead_phones()
returns table (phone text, lead_id uuid, job_id uuid, name text, line text)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  return query select * from private.my_lead_phones(v_me, now());
end $$;

create or replace function public.my_calls_to_log()
returns table (call_id uuid, lead_id uuid, lead_name text, phone text, direction text, started_at timestamptz, seconds int, calls int)
language plpgsql security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  return query select * from private.my_calls_to_log(v_me, now());
end $$;

create or replace function public.needs_attention(p_staff uuid default null)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if p_staff is not null and p_staff <> v_me
     and not (private.can(v_me, 'leads.all') or (private.can(v_me, 'leads.watch') and private.works_leads(p_staff))) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.needs_attention(v_me, p_staff, now());
end $$;

create or replace function public.staff_set_backup(p_staff uuid, p_backup uuid) returns public.staff
language sql security definer set search_path = public as $$
  select * from private.staff_set_backup(public.current_staff_id(), now(), p_staff, p_backup)
$$;

-- ============================================================ 18. the daily and quarter-hourly jobs (Supabase pg_cron)
do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('arka-calls-settle', '0 15 * * *', 'select private.calls_settle()');     -- 8:30 pm IST, crm.calls.settle_time
    perform cron.schedule('arka-apply-cover', '*/15 * * * *', 'select private.apply_cover()');     -- it acts on working days only
    perform cron.schedule('arka-quotes-expire', '15 0 * * *', 'select private.quotes_expire()');   -- 5:45 am IST
  end if;
end
$do$;

-- ============================================================ 19. grants
-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['lead_log', 'lead_next_proposal', 'task_move', 'lead_remind',
              'lead_find_by_phone', 'lead_add_enquiry', 'lead_reopen', 'lead_set_bill', 'calls_sync', 'my_lead_phones',
              'my_calls_to_log', 'needs_attention', 'staff_set_backup', 'my_day', 'lead_summary', 'can_work_lead'])
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname <> all (array['att_settings', 'att_tz', 'att_today', 'att_actual_late',
              'att_counted_late', 'att_early', 'is_working_day', 'distance_m'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
