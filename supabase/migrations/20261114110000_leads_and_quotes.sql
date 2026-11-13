-- Arka Build 15 (db-leads, contract 4.3): leads and quotes.
--
-- The rules in plain words:
--   * A new lead's history line says where the enquiry came from and who has it ("Website enquiry, given to
--     Anjali"), with no rule text (note 23). A lead keeps a landmark and the best time to call.
--   * After a Connected call one pick says what the customer said: wants a visit (book it), thinking about it
--     (a call in 2 days), call later (on the day they give) or not interested (Nurture, or Lost) (note 24).
--   * The Leads list names the qualifying answers still missing (note 25), the open technical check (who,
--     when, how late) and whose the next action is (notes 26 and 28).
--   * A technical check runs alongside the quote and never holds it: the next action stays the quote, a quote
--     sent while the check is open says Before technical check, a change the installer asks for brings Revise
--     the quote with his words, and a late check goes to Needs attention in his name (note 26). Quotes and
--     checks each have a time limit in Settings, one working day (note 27).
--   * Quote numbers: one number per lead (Q-0118), an option letter when two choices go together (Q-0118 A,
--     Q-0118 B), a revision number when one changes (Q-0118 R2), with what changed worked out by Arka. The
--     newest is Current, the one it replaced says Replaced, the chosen one Booked (note 31). Every quote can
--     carry its PDF or a photo (note 30). The quote task says where it stands, and a requirement changed after
--     a sent quote brings it back as Revise the quote (note 32).
--   * Before booking only the bill photo is asked for; Aadhaar, PAN and the passbook are kept when the
--     customer offers them, and they join the job when it is made. The documents and photos of a lead that
--     never booked are erased 12 months after its last activity (note 36).
--   * The Today feed: what just happened across the company, for the CEO and the Founder (note 44).
--   * The website and Make.com send leads through the lead intake, with their ad tags (sprint 3b).
--   * View everything (read only) opens My Day, Needs attention and the Leads list; it changes nothing.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. Settings: the limits for quotes and technical checks
-- One working day each (540 office minutes, 10 am to 7 pm), next to the three limits already there (note
-- 27); a value already stored stays.
update public.settings
   set value = jsonb_set(value, '{sla}', '{"quote_late_minutes": 540, "check_late_minutes": 540}'::jsonb
                                          || coalesce(value->'sla', '{}'::jsonb)),
       updated_at = now()
 where key = 'crm';

-- ============================================================ 2. the new columns
alter table public.leads
  add column landmark text,                 -- what the house is near, for the executive on the way
  add column best_time text,                -- the best time to call, in the customer's words ("after 6 pm")
  add column files_erased_at timestamptz;   -- when its documents and photos were erased (never booked, 12 months quiet)

alter table public.quotes
  add column option text check (option ~ '^[A-Z]$'),                         -- A, B: two choices that go together
  add column revision int not null default 1 check (revision >= 1),          -- 2 for R2: a quote that changed
  add column replaces uuid references public.quotes(id) on delete set null,  -- the quote this one replaces
  add column changes text,                                                   -- what changed from it, worked out by Arka
  add column state text not null default 'current' check (state in ('current', 'replaced', 'booked')),
  add column before_check boolean not null default false;                    -- sent while a technical check was open

alter table public.tasks add column progress text;   -- quote tasks: where the quote stands ("Requirement saved, quote to send")

-- A document taken before booking belongs to the lead; it joins the job when the job is made.
alter table public.documents
  add column lead_id uuid references public.leads(id) on delete cascade,
  alter column job_id drop not null;
alter table public.documents add constraint documents_lead_or_job_check check (job_id is not null or lead_id is not null);
create unique index documents_lead_kind_idx on public.documents (lead_id, kind) where job_id is null;
create index documents_lead_idx on public.documents (lead_id) where lead_id is not null;

-- The Today feed reads the newest lines of the whole company first.
create index if not exists timeline_at_idx on public.timeline (at desc);

-- Old quotes keep their numbers. On each requirement line (or among a lead's quotes made without one) the
-- newest is current and each older one was replaced by the next; a booked quote says Booked.
with chain as (
  select q.id, q.status, lag(q.id) over w as before_id, lead(q.id) over w as after_id
    from public.quotes q
  window w as (partition by q.lead_id, q.line_id order by q.version))
update public.quotes q
   set state = case when c.status = 'booked' then 'booked' when c.after_id is not null then 'replaced' else 'current' end,
       replaces = c.before_id
  from chain c
 where c.id = q.id;

-- ============================================================ 3. helpers
-- So many minutes of office time after a moment: the time left in the office day counts, then the next
-- working days from the office start (Settings, attendance: hours, days off, holidays). One working day is
-- 540 minutes: a quote due at 7 pm on Monday is a working day late at 7 pm on Tuesday.
create or replace function private.office_add(p_from timestamptz, p_minutes int) returns timestamptz
language plpgsql stable set search_path = public as $$
declare
  s       jsonb := private.att_settings();
  v_start time := coalesce((s->>'office_start')::time, '10:00');
  v_end   time := coalesce((s->>'office_end')::time, '19:00');
  v_at    timestamptz := private.office_time(p_from);
  v_left  int := greatest(coalesce(p_minutes, 0), 0);
  v_room  int;
  guard   int := 0;
begin
  loop
    v_room := floor(extract(epoch from (private.local_at(private.local_day(v_at), v_end) - v_at)) / 60)::int;
    exit when v_left <= v_room or guard > 400;
    v_left := v_left - v_room;
    v_at := private.local_at(private.working_day_from(private.local_day(v_at) + 1), v_start);
    guard := guard + 1;
  end loop;
  return v_at + make_interval(mins => v_left);
end $$;

-- The source in one word, as the app writes it ("Website", "Meta form").
create or replace function private.source_short(p text) returns text
language sql immutable as $$
  select case p when 'call' then 'Call' when 'walk_in' then 'Walk-in' when 'whatsapp' then 'WhatsApp' when 'website' then 'Website'
    when 'ivr' then 'IVR' when 'referral' then 'Referral' when 'camp' then 'Camp' when 'meta_form' then 'Meta form'
    when 'indiamart' then 'IndiaMART' when 'justdial' then 'JustDial' when 'list' then 'List' when 'old_crm' then 'Old CRM'
    else 'Other' end
$$;

-- The sources a lead can come from (leads.source, enquiries.source).
create or replace function private.lead_sources() returns text[]
language sql immutable as $$
  select array['website', 'ivr', 'whatsapp', 'call', 'walk_in', 'camp', 'referral', 'meta_form', 'indiamart', 'justdial', 'list',
               'old_crm', 'other']
$$;

-- A file in lead-files for this lead: inside the lead's own folder, in one of the folders named ('' is the
-- lead's folder itself), a photo or a PDF, and already uploaded (file_required) where Storage is there.
create or replace function private.lead_file_check(p_lead uuid, p_path text, p_folders text[]) returns void
language plpgsql stable security definer set search_path = public as $$
declare
  v_rest text;
  v_ok   boolean;
begin
  perform private.need(p_path like p_lead::text || '/%', 'invalid_value');
  v_rest := substr(p_path, length(p_lead::text) + 2);
  perform private.need(exists (select 1 from unnest(p_folders) f
                                where v_rest ~* ('^' || case when f = '' then '' else f || '/' end || '[a-z0-9_-]+\.(jpg|jpeg|png|pdf)$')),
                       'invalid_value');
  if to_regclass('storage.objects') is not null then
    execute 'select exists (select 1 from storage.objects where bucket_id = ''lead-files'' and name = $1)' into v_ok using p_path;
    perform private.need(v_ok, 'file_required');
  end if;
end $$;

-- The customer documents that may be kept before booking: the booking checklist's own (note 36).
create or replace function private.lead_document_kinds() returns text[]
language sql immutable as $$
  select array['aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page', 'photo', 'ownership_proof']
$$;

-- A quote number without its option letter and revision: "Q-0118 A R2" is "Q-0118"; an old number ("R-118")
-- is its own.
create or replace function private.quote_base(p_no text) returns text
language sql immutable as $$
  select nullif(regexp_replace(regexp_replace(btrim(p_no), ' R[0-9]+$', ''), ' [A-Z]$', ''), '')
$$;

create or replace function private.quote_number(p_base text, p_option text, p_revision int) returns text
language sql immutable as $$
  select p_base || coalesce(' ' || p_option, '') || case when p_revision > 1 then ' R' || p_revision else '' end
$$;

-- The next lead's number: Q- and four digits or more, one after the highest given so far.
create or replace function private.quote_series_next() returns text
language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  perform pg_advisory_xact_lock(hashtext('arka.quote_no'));
  select coalesce(max(substring(quote_no from '^Q-([0-9]{4,})(?: |$)')::int), 0) + 1 into v_n from public.quotes;
  return 'Q-' || lpad(v_n::text, 4, '0');
end $$;

-- When someone last did something on a lead: a line a person wrote, a new enquiry, or when it came in. The
-- lines the database writes by itself (a quote expiring, an erasure) do not count.
create or replace function private.lead_last_touch(p_lead uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select greatest(l.created_at,
                  (select max(t.at) from public.timeline t where t.lead_id = l.id and t.by_staff is not null),
                  (select max(e.created_at) from public.enquiries e where e.lead_id = l.id))
    from public.leads l where l.id = p_lead
$$;

-- ============================================================ 4. a new lead, a repeat enquiry, the lead's fields
-- New lead (as before, note 21): the line says where the enquiry came from and who has it, "Referral
-- enquiry, given to Anjali", with no rule text (note 23); who added it is the line's by_staff. A lead that
-- comes in by itself (the lead intake) with nobody holding New leads goes to the CEO.
create or replace function private.lead_create(p_by uuid, p_at timestamptz, p_name text, p_phone text, p_area text,
  p_source text default 'walk_in', p_details jsonb default '{}', p_owner uuid default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v_phone text := private.clean_phone(p_phone);
  v_dup   uuid := (select id from public.leads where v_phone = any (phones) and status in ('open', 'later') limit 1);
  v_owner uuid := case when p_owner is not null and (private.can(p_by, 'leads.assign') or private.can(p_by, 'leads.all')) then p_owner end;
  v_tele  uuid;
  v_first uuid;
  v_task  uuid;
  v       public.leads%rowtype;
begin
  if v_dup is not null then raise exception 'duplicate_phone' using detail = v_dup::text; end if;
  perform private.need(v_owner is null or exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
  v_tele := private.lead_telecaller(p_by);
  if v_owner is null and v_tele is null then v_owner := coalesce(p_by, private.first_with_role('owner')); end if;
  v_first := coalesce(v_owner, v_tele);
  insert into public.leads (name, phones, area, source, campaign, ad, utm, referrer_customer_id, referrer_name, form_answers,
                            owner_id, telecaller_id, customer_id, created_by, created_at, updated_at)
  values (btrim(p_name), array[v_phone], nullif(btrim(p_area), ''), coalesce(p_source, 'walk_in'),
          p_details->>'campaign', p_details->>'ad', coalesce(p_details->'utm', '{}'),
          (p_details->>'referrer_customer_id')::uuid, p_details->>'referrer_name', coalesce(p_details->'form_answers', '{}'),
          v_owner, v_tele,
          (select c.id from public.customers c where v_phone = any (c.phones) order by c.created_at limit 1),
          p_by, p_at, p_at)
  returning * into v;
  perform private.lead_apply(v.id, p_at, coalesce(p_details, '{}') - 'phones' - 'name');
  perform private.log_event(p_by, p_at, 'created', private.source_short(v.source) || ' enquiry, given to ' || private.staff_name(v_first),
            p_lead => v.id, p_detail => jsonb_build_object('owner', v_owner, 'telecaller', v_tele, 'source', v.source, 'added_by', p_by));
  -- the first call, with the new_lead push in place of the task push (one ring for one new lead)
  insert into public.tasks (kind, title, reason, lead_id, owner_id, due_at, created_by, created_at)
  values ('first_call', 'First call: ' || v.name, 'New lead from ' || private.word(v.source), v.id, v_first,
          private.office_due(p_at, coalesce((private.crm()->>'first_call_minutes')::int, 5)), p_by, p_at)
  returning id into v_task;
  perform private.notify(p_by, v_first, 'new_lead', 'New lead: ' || v.name,
            private.word(v.source) || coalesce(', ' || v.area, '') || '. Call now.', 'leads', v.id);
  perform private.lead_refresh(v.id);
  select * into v from public.leads where id = v.id;
  return v;
end $$;

-- A repeat enquiry (as before). One that came in by itself (the lead intake, with nobody adding it) says
-- only where it came from.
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
  perform private.need(p_source = any (private.lead_sources()), 'invalid_value');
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
  perform private.log_event(p_by, p_at, 'enquiry', 'Enquiry again from ' || private.word(p_source)
            || case when p_by is not null then ', added by ' || private.staff_name(p_by) else '' end,
            p_lead => p_lead, p_note => p_note, p_ref_table => 'enquiries', p_ref_id => e.id,
            p_detail => jsonb_strip_nulls(jsonb_build_object('source', p_source, 'enquiry_id', e.id, 'campaign', e.campaign, 'ad', e.ad,
                                                             'referrer_name', e.referrer_name)));
  perform private.notify(p_by, v_to, 'enquiry', 'Enquiry again: ' || v.name,
            'From ' || private.word(p_source) || coalesce('. ' || nullif(btrim(p_note), ''), '') || '. Call back now.', 'leads', p_lead);
  perform private.lead_refresh(p_lead);
  return e;
end $$;

-- The fields staff may type on a lead (as before), with the landmark and the best time to call. A blank text
-- clears its field.
create or replace function private.lead_apply(p_lead uuid, p_at timestamptz, p_details jsonb) returns text[]
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['name', 'phones', 'second_contact_name', 'second_contact_phone', 'address', 'area', 'lat', 'lng',
    'own_house', 'name_on_bill', 'names_match', 'monthly_bill', 'monthly_units', 'discom', 'consumer_no', 'connection_type',
    'sanctioned_kw', 'phase', 'roof_type', 'shadow_free_sqft', 'floors', 'pay_way', 'loan_bank', 'customer_age',
    'aadhaar_mobile_linked', 'running_emis', 'loan_precheck_done', 'decider', 'decides_by', 'wanted_by', 'wants', 'temperature',
    'worry', 'landmark', 'best_time'];
  v_in   jsonb;
  v_old  jsonb := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  v_new  jsonb;
  k      text;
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
  foreach k in array array['worry', 'landmark', 'best_time'] loop
    if v_in ? k then v_in := jsonb_set(v_in, array[k], coalesce(to_jsonb(nullif(btrim(v_in->>k), '')), 'null'::jsonb)); end if;
  end loop;
  if length(v_in->>'landmark') > 200 then raise exception 'invalid_value' using detail = 'landmark'; end if;
  if length(v_in->>'best_time') > 80 then raise exception 'invalid_value' using detail = 'best_time'; end if;
  if v_in = '{}' then return '{}'; end if;
  execute format('update public.leads l set (%s) = (select %s from jsonb_populate_record(l, $1) r), updated_at = $2 where l.id = $3',
                 array_to_string(v_keys, ', '), (select string_agg('r.' || k2, ', ') from unnest(v_keys) k2))
    using v_in, p_at, p_lead;
  v_new := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  return (select coalesce(array_agg(k2 order by k2), '{}') from unnest(v_keys) k2 where v_old->k2 is distinct from v_new->k2);
end $$;

-- ============================================================ 5. what the customer said after a Connected call (note 24)
create or replace function private.said_values() returns text[]
language sql immutable as $$ select array['wants_visit', 'thinking', 'call_later', 'not_interested'] $$;

-- In the line's words.
create or replace function private.said_word(p text) returns text
language sql immutable as $$
  select case p when 'wants_visit' then 'wants a visit' when 'thinking' then 'thinking it over' when 'call_later' then 'call later'
                when 'not_interested' then 'not interested' end
$$;

-- The proposal (as before, Build 14), with what the customer said on a Connected call: wants a visit, the
-- visit to book (or the one booked); thinking it over, a call in 2 days at the follow-up time; call later,
-- a call on the day the customer gives (the app asks, as for Call back); not interested, Nurture for 30
-- days, which the person may turn into Lost.
drop function if exists private.lead_next_proposal(uuid, timestamptz, uuid, text, uuid);
drop function if exists private.proposal_for(uuid, timestamptz, uuid, text, uuid);
create function private.proposal_for(p_by uuid, p_at timestamptz, p_lead uuid, p_result text, p_task uuid,
  p_said text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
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

  -- Connected, with what the customer said (note 24)
  if p_result = 'talked' and p_said is not null then
    if p_said = 'wants_visit' then
      select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
       order by visit_at limit 1;
      if found then
        return private.proposal('site_visit', b.visit_at, coalesce(b.executive_id, v_owner), null, null, null, 'The survey visit',
                 'Wants a visit: the one ' || private.when_words(b.visit_at, p_at) || ' goes ahead');
      end if;
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Wants a visit: book it while the customer is keen');
    elsif p_said = 'thinking' then
      v_at := private.contact_time(p_lead, private.follow_up_on(v_today + 2), p_at, 'call', true, v_log);
      return private.proposal('call', v_at, v_owner, null, null, null, 'Call again in 2 days',
               'Thinking it over: the next call ' || private.when_words(v_at, p_at) || ', in office hours');
    elsif p_said = 'call_later' then
      return private.proposal('call', null, v_owner, null, null, null, 'Call later',
               'The customer asked to be called later: pick the day they gave');
    elsif p_said = 'not_interested' then
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'Not interested for now: Nurture until ' || private.day_words(v_day) || ', or close it as Lost');
    end if;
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

-- What the cadence proposes after this outcome (as before), with what the customer said on a Connected call
-- (p_said; invalid_value with any other result).
create function private.lead_next_proposal(p_by uuid, p_at timestamptz, p_lead uuid, p_result text default null,
  p_task uuid default null, p_said text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v public.leads%rowtype;
begin
  select * into v from public.leads where id = p_lead;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(p_by, p_lead) = 'full', 'not_allowed');
  if v.status in ('lost', 'not_a_fit', 'won') then raise exception 'lead_closed'; end if;
  perform private.need(p_result is null or p_result in ('talked', 'no_answer', 'busy', 'switched_off', 'call_back', 'wrong_number'),
                       'invalid_value');
  perform private.need(p_said is null or (p_said = any (private.said_values()) and p_result = 'talked'), 'invalid_value');
  perform private.need(p_task is null or exists (select 1 from public.tasks where id = p_task and lead_id = p_lead), 'not_found');
  return private.proposal_for(p_by, p_at, p_lead, p_result, p_task, p_said);
end $$;

-- The one way to record what happened (as before, Build 14), keeping what the customer said on a Connected
-- call (p_details.said: wants_visit, thinking, call_later, not_interested) in the line's detail and words
-- ("Call by Aryan: Connected, thinking it over"); the next action takes the proposal made with it, and a
-- call after "call later" is a Call back.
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
  v_said    text;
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
  -- what the customer said: one of the four picks, on a Connected call only
  if jsonb_typeof(d->'said') <> 'null' then
    v_said := case when jsonb_typeof(d->'said') = 'string' then d->>'said' end;
    perform private.need(v_said = any (private.said_values()) and v_call and p_result = 'talked', 'invalid_value');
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

  -- what the cadence proposes after this outcome (and what the customer said): the step the new next action takes
  if v_type is not null then
    v_prop := private.proposal_for(p_by, p_at, p_lead, v_result, t.id, v_said);
  end if;

  -- the line
  v_kind := case p_kind when 'call' then 'call' when 'whatsapp_call' then 'call' when 'whatsapp' then 'whatsapp'
                        when 'site_visit' then 'visit' when 'office_visit' then 'office_visit' else 'note' end;
  v_summary := case
    when v_call then case when p_kind = 'whatsapp_call' then 'WhatsApp call by ' else 'Call by ' end || private.staff_name(p_by)
                     || ': ' || private.call_word(p_result) || coalesce(', ' || private.said_word(v_said), '')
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
                'from', d->'from', 'received', v_got, 'sent', v_sent, 'said', v_said,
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
              case when v_call then private.call_word(p_result) || coalesce(', ' || private.said_word(v_said), '')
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
      v_tkind := case v_type when 'call' then case when p_result = 'call_back' or v_said = 'call_later' then 'call_back'
                                                   when p_result = 'wrong_number' then 'find_number' else 'follow_up' end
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

-- ============================================================ 6. the next action is never the technical check (note 26)
-- A technical check runs alongside: the lead's next action is its earliest open task that is not the check
-- (the quote, a call), and only a lead with nothing else open shows the check. The check has its own line on
-- the Leads list (check_id, check_at, check_owner_name, check_late).
create or replace function private.lead_next_step(p_lead uuid) returns void
language sql security definer set search_path = public as $$
  update public.leads l set (next_step, next_step_at, next_step_owner) =
    (select t.title, t.due_at, t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open'
      order by t.kind = 'site_check', t.due_at, t.id limit 1)
   where l.id = p_lead
$$;

-- Who has a lead's next action (a repeat enquiry, a missed call, a reminder go to them): the owner of its
-- next action, else whoever works the lead; never the installer of its check.
create or replace function private.next_action_owner(p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce((select t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open' and t.owner_id is not null
                      and t.kind <> 'site_check'
                    order by t.due_at, t.id limit 1), l.owner_id, l.telecaller_id)
    from public.leads l where l.id = p_lead
$$;

-- Remind whoever has the next action (as before), not the installer of the check.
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
  select * into t from public.tasks where lead_id = p_lead and status = 'open' order by kind = 'site_check', due_at, id limit 1;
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

-- ============================================================ 7. quotes: numbers, options, revisions, files (notes 30, 31)
-- A booked quote says Booked (Won marks the chosen quote booked).
create or replace function private.quote_state() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.status = 'booked' then new.state := 'booked'; end if;
  return new;
end $$;

create trigger quotes_state before insert or update of status on public.quotes
  for each row execute function private.quote_state();

create or replace function private.system_word(p text) returns text
language sql immutable as $$
  select case p when 'on_grid' then 'on-grid' when 'hybrid' then 'hybrid' when 'off_grid' then 'off-grid' else 'no system type' end
$$;

-- Whether two saved versions of a requirement differ in any of these fields.
create or replace function private.json_differs(a jsonb, b jsonb, p_keys text[]) returns boolean
language sql immutable as $$
  select exists (select 1 from unnest(p_keys) k where a->k is distinct from b->k)
$$;

-- What changed from one quote to the next, in a few words worked out by Arka, never typed (note 31): the
-- size ("4 kW to 5 kW"), the system type, the panels, the inverter, the structure, the battery (from the
-- requirement each was made from; the kit's words when there is none) and the price; "no change" when
-- nothing did.
create or replace function private.quote_changes(p_old uuid, p_new uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare
  a     public.quotes%rowtype;
  b     public.quotes%rowtype;
  la    jsonb;
  lb    jsonb;
  v     text[] := '{}';
  v_kit boolean := false;
begin
  select * into a from public.quotes where id = p_old;
  select * into b from public.quotes where id = p_new;
  if a.system_kw is not null and b.system_kw is not null and a.system_kw <> b.system_kw then
    v := v || (trim_scale(a.system_kw) || ' kW to ' || trim_scale(b.system_kw) || ' kW');
    v_kit := true;
  end if;
  la := (select x.data from public.requirement_versions x where x.line_id = a.line_id and x.version = a.line_version);
  lb := (select x.data from public.requirement_versions x where x.line_id = b.line_id and x.version = b.line_version);
  if la is not null and lb is not null then
    if la->>'system_type' is distinct from lb->>'system_type' then
      v := v || (private.system_word(la->>'system_type') || ' to ' || private.system_word(lb->>'system_type'));
      v_kit := true;
    end if;
    if private.json_differs(la, lb, array['panel_brand', 'panel_watt', 'panel_cell', 'panel_module', 'panel_dcr', 'panel_count']) then
      v := v || 'panels changed'::text;
      v_kit := true;
    end if;
    if private.json_differs(la, lb, array['inverter_brand', 'inverter_model', 'inverter_kw', 'inverter_type']) then
      v := v || 'inverter changed'::text;
      v_kit := true;
    end if;
    if private.json_differs(la, lb, array['structure_material', 'structure_mounting', 'structure_height', 'structure_legs',
                                          'structure_leg_heights_ft']) then
      v := v || 'structure changed'::text;
      v_kit := true;
    end if;
    if private.json_differs(la, lb, array['battery_brand', 'battery_model', 'battery_type', 'battery_kwh']) then
      v := v || 'battery changed'::text;
      v_kit := true;
    end if;
  end if;
  if not v_kit and coalesce(btrim(a.kit), '') <> coalesce(btrim(b.kit), '') then v := v || 'kit changed'::text; end if;
  if a.price is distinct from b.price or a.discount is distinct from b.discount or a.net_cost is distinct from b.net_cost then
    v := v || 'price changed'::text;
  end if;
  return case when cardinality(v) = 0 then 'no change' else array_to_string(v, ', ') end;
end $$;

-- The next option letter beside a lead's current quotes: B when the first has no letter (it is A), else the
-- letter after the last.
create or replace function private.quote_next_option(p_lead uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when max(option) is null then 'B' when max(option) < 'Z' then chr(ascii(max(option)) + 1) end
    from public.quotes where lead_id = p_lead and state = 'current'
$$;

-- A quote as a record (as before), numbered by Arka (note 31). One number per lead: the first quote takes
-- the next number (Q-0118). p_option gives a choice that goes with the current ones (Q-0118 A, Q-0118 B,
-- invalid_value for a letter already current); p_replaces names the current quote this one changes
-- (quote_not_found when it is not on this lead, invalid_value when it is not current): it takes the next
-- revision (Q-0118 R2), the old one says Replaced, and what changed is worked out. With neither: on the
-- requirement line of a current quote it revises that one; on another line it is the next option; otherwise
-- it revises every current quote of the lead. A number typed by hand (p_data.quote_no, as Build 13 and 14
-- phones send) is kept as it is. A quote sent while a technical check is open is marked Before technical
-- check (note 26); a file (p_data.file_path) sits in the lead's quotes folder (note 30).
drop function if exists public.quote_add(uuid, jsonb, uuid);
drop function if exists private.quote_add(uuid, timestamptz, uuid, uuid, jsonb);
create function private.quote_add(p_by uuid, p_at timestamptz, p_lead uuid, p_line uuid, p_data jsonb,
  p_option text default null, p_replaces uuid default null) returns public.quotes
language plpgsql security definer set search_path = public as $$
declare
  v          public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  d          jsonb := coalesce(p_data, '{}');
  q          public.quotes%rowtype;
  r          public.quotes%rowtype;
  v_status   text;
  v_discount numeric;
  v_option   text := upper(nullif(btrim(coalesce(p_option, '')), ''));
  v_old      uuid[] := '{}';
  v_base     text;
  v_rev      int := 1;
  v_no       text;
  v_path     text;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  v_status := coalesce(d->>'status', 'sent');
  v_discount := coalesce((d->>'discount')::numeric, 0);
  v_no := nullif(btrim(d->>'quote_no'), '');
  v_path := nullif(btrim(d->>'file_path'), '');
  perform private.need(v_status in ('not_sent', 'sent'), 'invalid_value');
  perform private.need(p_line is null or exists (select 1 from public.requirement_lines where id = p_line and lead_id = p_lead), 'not_found');
  perform private.need(v_discount = 0 or private.can(p_by, 'discount.unlimited') or v_discount <= private.discount_limit(p_by),
                       'discount_over_limit');
  perform private.need(v_option is null or v_option ~ '^[A-Z]$', 'invalid_value');
  if v_path is not null then perform private.lead_file_check(p_lead, v_path, array['quotes']); end if;

  -- what it replaces (a revision), or stands beside (an option)
  if p_replaces is not null then
    select * into r from public.quotes where id = p_replaces and lead_id = p_lead for update;
    if not found then raise exception 'quote_not_found'; end if;
    perform private.need(r.state = 'current', 'invalid_value');
    v_old := array[r.id];
  elsif v_option is not null then
    perform private.need(not exists (select 1 from public.quotes where lead_id = p_lead and state = 'current' and option = v_option),
                         'invalid_value');
  elsif p_line is not null and exists (select 1 from public.quotes where lead_id = p_lead and state = 'current' and line_id = p_line) then
    v_old := array(select id from public.quotes where lead_id = p_lead and state = 'current' and line_id = p_line order by version);
  elsif p_line is not null and exists (select 1 from public.quotes where lead_id = p_lead and state = 'current' and line_id is not null) then
    v_option := private.quote_next_option(p_lead);
  else
    v_old := array(select id from public.quotes where lead_id = p_lead and state = 'current' order by version);
  end if;

  if cardinality(v_old) > 0 then
    -- a revision: the number of the quote it replaces (the newest of them), one revision on
    select * into r from public.quotes where id = v_old[cardinality(v_old)];
    v_option := coalesce(v_option, r.option);
    v_base := private.quote_base(r.quote_no);
    v_rev := (select max(revision) from public.quotes where id = any (v_old)) + 1;
  elsif exists (select 1 from public.quotes where lead_id = p_lead and state = 'current') then
    -- a choice beside the current ones: their number and their revision
    v_base := (select private.quote_base(x.quote_no) from public.quotes x where x.lead_id = p_lead and x.state = 'current'
                  and x.quote_no is not null order by x.version desc limit 1);
    v_rev := (select max(revision) from public.quotes where lead_id = p_lead and state = 'current');
  end if;
  if v_no is null then
    v_base := coalesce(v_base, private.quote_series_next());
    while exists (select 1 from public.quotes where lead_id = p_lead and quote_no = private.quote_number(v_base, v_option, v_rev)) loop
      v_rev := v_rev + 1;
    end loop;
    v_no := private.quote_number(v_base, v_option, v_rev);
  end if;

  insert into public.quotes (lead_id, line_id, line_version, version, quote_no, status, is_estimate, system_kw, kit, price, discount,
                             discount_by, net_cost, sent_at, sent_by, sent_how, link_url, file_path, note, made_by, made_at,
                             option, revision, replaces, state, before_check)
  values (p_lead, p_line, (select version from public.requirement_lines where id = p_line),
          (select coalesce(max(version), 0) + 1 from public.quotes where lead_id = p_lead),
          v_no, v_status, not exists (select 1 from public.surveys where lead_id = p_lead),
          (d->>'system_kw')::numeric, d->>'kit', (d->>'price')::numeric, v_discount,
          case when v_discount > 0 then p_by end, (d->>'net_cost')::numeric,
          case when v_status = 'sent' then p_at end, case when v_status = 'sent' then p_by end,
          case when v_status = 'sent' then coalesce(d->>'sent_how', 'quote_maker') end,
          d->>'link_url', v_path, d->>'note', p_by, p_at,
          v_option, v_rev, case when cardinality(v_old) > 0 then r.id end, 'current',
          v_status = 'sent' and exists (select 1 from public.site_checks c where c.lead_id = p_lead and c.status = 'asked'))
  returning * into q;
  if cardinality(v_old) > 0 then
    update public.quotes set state = 'replaced' where id = any (v_old) and state = 'current';
    update public.quotes set changes = private.quote_changes(r.id, q.id) where id = q.id returning * into q;
  end if;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || coalesce(q.quote_no, q.version::text)
            || case when q.is_estimate then ' (estimate)' else '' end
            || case when v_status = 'sent' then ' sent by ' else ' made by ' end || private.staff_name(p_by)
            || coalesce(': ' || trim_scale(q.system_kw) || ' kW', '') || coalesce(', ' || private.inr(q.price), '')
            || coalesce(' (' || q.changes || ')', '') || case when q.before_check then ', before the technical check' else '' end,
            p_lead => p_lead, p_note => q.note, p_ref_table => 'quotes', p_ref_id => q.id,
            p_detail => jsonb_strip_nulls(jsonb_build_object('action', case when v_status = 'sent' then 'sent' else 'made' end,
              'quote_no', q.quote_no, 'option', q.option, 'revision', q.revision, 'replaces', q.replaces, 'changes', q.changes,
              'before_check', q.before_check)));
  if v_status = 'sent' then perform private.quote_went(p_by, p_at, q.id); end if;
  perform private.quote_progress_refresh(p_lead, p_at);
  perform private.lead_refresh(p_lead);
  return q;
end $$;

-- A quote that went by WhatsApp or by hand (as before), marked Before technical check when one is open.
create or replace function private.quote_mark_sent(p_by uuid, p_at timestamptz, p_quote uuid, p_quote_no text default null,
  p_how text default 'by_hand') returns public.quotes
language plpgsql security definer set search_path = public as $$
declare q public.quotes%rowtype;
begin
  select * into q from public.quotes where id = p_quote for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, q.lead_id);
  perform private.need(q.status = 'not_sent', 'quote_not_open');
  perform private.need(p_how in ('quote_maker', 'whatsapp', 'by_hand'), 'invalid_value');
  update public.quotes set status = 'sent', sent_at = p_at, sent_by = p_by, sent_how = p_how,
         quote_no = coalesce(nullif(btrim(p_quote_no), ''), quote_no),
         before_check = exists (select 1 from public.site_checks c where c.lead_id = q.lead_id and c.status = 'asked')
   where id = q.id returning * into q;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || coalesce(q.quote_no, q.version::text) || ' sent by ' || private.staff_name(p_by)
            || case when q.before_check then ', before the technical check' else '' end,
            p_lead => q.lead_id, p_ref_table => 'quotes', p_ref_id => q.id,
            p_detail => jsonb_build_object('action', 'sent', 'quote_no', q.quote_no, 'before_check', q.before_check));
  perform private.quote_went(p_by, p_at, q.id);
  perform private.quote_progress_refresh(q.lead_id, p_at);
  return q;
end $$;

-- The quote's file (note 30): the PDF or a photo, uploaded first to lead-files at <lead id>/quotes/<name>
-- (.pdf, .jpg, .jpeg or .png); any quote of a lead the person works, sent or not, so every quote ever sent
-- can be opened and shared. A new file replaces the old pointer.
create or replace function private.quote_attach(p_by uuid, p_at timestamptz, p_quote uuid, p_path text) returns public.quotes
language plpgsql security definer set search_path = public as $$
declare
  q      public.quotes%rowtype;
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
begin
  select * into q from public.quotes where id = p_quote for update;
  if not found then raise exception 'quote_not_found'; end if;
  perform private.lead_for_work(p_by, q.lead_id, false);
  perform private.need(v_path is not null, 'file_required');
  perform private.lead_file_check(q.lead_id, v_path, array['quotes']);
  update public.quotes set file_path = v_path where id = q.id returning * into q;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || coalesce(q.quote_no, q.version::text) || ': file attached by '
            || private.staff_name(p_by), p_lead => q.lead_id, p_ref_table => 'quotes', p_ref_id => q.id,
            p_detail => jsonb_build_object('action', 'file', 'quote_no', q.quote_no, 'file_path', v_path));
  perform private.quote_progress_refresh(q.lead_id, p_at);
  return q;
end $$;

-- ============================================================ 8. the quote task: where it stands, Revise the quote (note 32)
-- Where a lead's quote stands, for its quote task, in the three short steps (confirm the requirement, enter
-- the quote with its file, send): Requirement to confirm; Requirement saved, quote to send; Quote made, to
-- send; Quote sent. A revision to make says why: Technical check: quote to revise; Requirement changed,
-- quote to revise; Quote expired, to quote again.
create or replace function private.quote_progress(p_lead uuid, p_at timestamptz default now()) returns text
language sql stable security definer set search_path = public as $$
  with ln as (select x.id, x.version from public.requirement_lines x where x.lead_id = p_lead and x.active),
  sent as (select max(x.sent_at) as at from public.quotes x where x.lead_id = p_lead and x.status in ('sent', 'booked'))
  select case
    when exists (select 1 from public.site_checks c, sent s where c.lead_id = p_lead and c.status = 'done'
                  and c.result = 'feasible_with_changes' and s.at is not null and c.done_at > s.at)
      then 'Technical check: quote to revise'
    when exists (select 1 from ln where not exists (select 1 from public.quotes x where x.line_id = ln.id and x.line_version = ln.version)
                   and exists (select 1 from public.quotes x where x.line_id = ln.id and x.line_version < ln.version
                                and x.status in ('sent', 'booked')))
      then 'Requirement changed, quote to revise'
    when exists (select 1 from public.quotes x where x.lead_id = p_lead and x.state = 'current' and x.status = 'sent'
                  and x.valid_until < private.local_day(p_at))
      then 'Quote expired, to quote again'
    when not exists (select 1 from ln) then 'Requirement to confirm'
    when exists (select 1 from ln where not exists (select 1 from public.quotes x where x.line_id = ln.id and x.line_version = ln.version))
      then 'Requirement saved, quote to send'
    when exists (select 1 from ln where not exists (select 1 from public.quotes x where x.line_id = ln.id and x.line_version = ln.version
                                                     and x.status in ('sent', 'booked')))
      then 'Quote made, to send'
    else 'Quote sent' end
$$;

create or replace function private.quote_progress_refresh(p_lead uuid, p_at timestamptz default now()) returns void
language sql security definer set search_path = public as $$
  update public.tasks set progress = private.quote_progress(p_lead, p_at)
   where lead_id = p_lead and kind = 'quote' and status = 'open' and progress is distinct from private.quote_progress(p_lead, p_at)
$$;

-- Every lead task says what it is about (as before), and a quote task where the quote stands.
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
  if new.kind = 'quote' and new.lead_id is not null and new.progress is null then
    new.progress := private.quote_progress(new.lead_id, coalesce(new.created_at, now()));
  end if;
  return new;
end $$;

-- The lead's quote task comes back as Revise the quote (Make the quote while no quote is current) with the
-- reason: after a requirement changed under a sent quote, to whoever had the quote task last (the office
-- queue when it waited there); after a technical check that asks for changes, to the lead's owner with the
-- installer's words (note 26). One open quote task per lead: an open one is reused and keeps its due time.
create or replace function private.quote_revise_task(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text, p_to_owner boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  l       public.leads%rowtype;
  t       public.tasks%rowtype;
  v_owner uuid;
  v_title text;
begin
  select * into l from public.leads where id = p_lead;
  v_title := case when exists (select 1 from public.quotes where lead_id = p_lead and state = 'current') then 'Revise the quote: '
                  else 'Make the quote: ' end || l.name;
  if p_to_owner then
    v_owner := coalesce(l.owner_id, l.telecaller_id);
  else
    select x.owner_id into v_owner from public.tasks x where x.lead_id = p_lead and x.kind = 'quote' order by x.created_at desc, x.id desc limit 1;
    if not found then v_owner := coalesce(l.owner_id, l.telecaller_id); end if;
  end if;
  select * into t from public.tasks where lead_id = p_lead and kind = 'quote' and status = 'open' order by due_at, id limit 1 for update;
  if found then
    update public.tasks set title = v_title, reason = p_reason, owner_id = case when p_to_owner then v_owner else owner_id end
     where id = t.id;
    if p_to_owner and v_owner is distinct from t.owner_id then
      perform private.notify(p_by, v_owner, 'task', v_title, p_reason, 'tasks', t.id);
    end if;
    return t.id;
  end if;
  return private.task_new(p_by, p_at, 'quote', v_title, private.quote_due(p_at), v_owner, p_lead => p_lead, p_reason => p_reason);
end $$;

-- The requirement form (as before). A change that leaves a sent quote out of date brings the quote task back
-- as Revise the quote, naming what changed (note 32); the quote task's progress follows every save.
create or replace function private.requirement_save(p_by uuid, p_at timestamptz, p_lead uuid, p_line uuid default null,
  p_data jsonb default '{}', p_how text default 'office') returns public.requirement_lines
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['active', 'discom', 'roof_type', 'sanctioned_kw', 'phase', 'monthly_units', 'monthly_bill',
    'load_enhancement', 'load_enhancement_kw', 'system_type', 'system_kw', 'subsidy', 'panel_brand', 'panel_watt', 'panel_cell',
    'panel_module', 'panel_dcr', 'panel_count', 'panel_in_list', 'panel_note', 'inverter_brand', 'inverter_model', 'inverter_kw',
    'inverter_type', 'inverter_in_list', 'inverter_note', 'structure_material', 'structure_mounting', 'structure_height',
    'structure_legs', 'structure_leg_heights_ft', 'structure_note', 'battery_brand', 'battery_model', 'battery_type',
    'battery_kwh', 'battery_in_list', 'battery_note', 'pay_way', 'loan_bank', 'token_mode', 'roof_design_wanted', 'decides_by',
    'notes', 'site_check_id'];
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  r       public.requirement_lines%rowtype;
  v_in    jsonb;
  v_old   jsonb;
  v_diff  jsonb;
  v_new   boolean := p_line is null;
begin
  perform private.need(p_how in ('call', 'visit', 'whatsapp', 'office'), 'invalid_value');
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in from jsonb_each(coalesce(p_data, '{}')) where key = any (v_keys);
  if v_new then
    insert into public.requirement_lines (lead_id, name, basis, made_by, made_how, made_at, updated_by, updated_at, discom,
                                          roof_type, sanctioned_kw, phase, monthly_units, monthly_bill, pay_way, loan_bank, decides_by)
    values (p_lead, 'New line', 'before_survey', p_by, p_how, p_at, p_by, p_at, v.discom, v.roof_type, v.sanctioned_kw, v.phase,
            v.monthly_units, v.monthly_bill, case when v.pay_way in ('own_funds', 'bank_loan') then v.pay_way end, v.loan_bank,
            v.decides_by)
    returning * into r;
  else
    select * into r from public.requirement_lines where id = p_line and lead_id = p_lead for update;
    if not found then raise exception 'not_found'; end if;
    v_old := to_jsonb(r);
  end if;
  if coalesce(v_in->>'system_type', r.system_type) = 'on_grid' then
    v_in := v_in || '{"battery_brand": null, "battery_model": null, "battery_type": null, "battery_kwh": null,
                      "battery_in_list": null, "battery_note": null}';
  end if;
  execute format('update public.requirement_lines l set (%s) = (select %s from jsonb_populate_record(l, $1) x) where l.id = $2',
                 array_to_string(v_keys, ', '), (select string_agg('x.' || k, ', ') from unnest(v_keys) k))
    using v_in, r.id;
  select * into r from public.requirement_lines where id = r.id;
  select coalesce(jsonb_object_agg(key, jsonb_build_array(o.value, n.value)), '{}') into v_diff
    from jsonb_each(v_old) o join jsonb_each(to_jsonb(r)) n using (key)
   where o.value is distinct from n.value and key = any (v_keys);
  if not v_new and v_diff = '{}' and nullif(btrim(p_data->>'name'), '') is null then return r; end if;
  update public.requirement_lines set
    version = case when v_new then 1 else version + 1 end,
    name = case when nullif(btrim(p_data->>'name'), '') is not null then btrim(p_data->>'name')
                when name_custom then name else private.requirement_name(r) end,
    name_custom = name_custom or nullif(btrim(p_data->>'name'), '') is not null,
    basis = case when exists (select 1 from public.surveys where lead_id = p_lead) then 'measured' else basis end,
    updated_by = p_by, updated_at = p_at
  where id = r.id returning * into r;
  insert into public.requirement_versions (line_id, lead_id, version, data, changes, made_by, made_at, made_how)
  values (r.id, p_lead, r.version, to_jsonb(r), v_diff, p_by, p_at, p_how);
  update public.quotes set requirement_changed = true
   where line_id = r.id and line_version < r.version and status in ('not_sent', 'sent');
  perform private.log_event(p_by, p_at, 'requirement', case when v_new then 'Requirement added by ' else 'Requirement updated by ' end
            || private.staff_name(p_by) || ': ' || r.name, p_lead => p_lead, p_ref_table => 'requirement_lines', p_ref_id => r.id,
            p_detail => jsonb_build_object('version', r.version, 'changes', v_diff, 'how', p_how));
  -- a sent quote of this line is out of date: the quote task comes back as Revise the quote
  if not v_new and exists (select 1 from public.quotes where line_id = r.id and line_version < r.version and status = 'sent'
                            and state = 'current') then
    perform private.quote_revise_task(p_by, p_at, p_lead, 'Requirement changed: '
              || coalesce((select string_agg(replace(k, '_', ' '), ', ' order by k) from jsonb_object_keys(v_diff) k), 'its name'), false);
  end if;
  perform private.quote_progress_refresh(p_lead, p_at);
  return r;
end $$;

-- A quote past its valid-until day (as before, Build 14); its quote task says it is to quote again.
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
    perform private.quote_progress_refresh(q.lead_id, p_at);
    n := n + 1;
  end loop;
  return n;
end $$;

-- The quote tasks open now say where their quote stands.
update public.tasks set progress = private.quote_progress(lead_id) where kind = 'quote' and status = 'open' and lead_id is not null;

-- ============================================================ 9. the technical check alongside the quote (note 26)
-- The installer's result (as before). Feasible with changes gives the lead's owner the quote task Revise
-- the quote (Make the quote while none is current) with the installer's words; it never holds a quote.
create or replace function private.site_check_record(p_by uuid, p_at timestamptz, p_check uuid, p_result text,
  p_changes text default null, p_note text default null, p_photos text[] default '{}', p_new_at timestamptz default null,
  p_lat double precision default null, p_lng double precision default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  c      public.site_checks%rowtype;
  v_name text;
begin
  select * into c from public.site_checks where id = p_check for update;
  if not found then raise exception 'not_found'; end if;
  v_name := (select name from public.leads where id = c.lead_id);
  perform private.need(c.status = 'asked', 'check_not_open');
  perform private.need(c.installer_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(p_result in ('feasible', 'feasible_with_changes', 'not_feasible', 'couldnt_check'), 'invalid_value');
  perform private.need(p_result <> 'feasible_with_changes' or length(btrim(coalesce(p_changes, ''))) > 0, 'changes_required');
  perform private.need(p_result not in ('not_feasible', 'couldnt_check') or length(btrim(coalesce(p_note, ''))) > 0, 'reason_required');
  if p_lat is not null and p_lng is not null then
    insert into public.location_points (staff_id, at, lat, lng, kind) values (p_by, p_at, p_lat, p_lng, 'visit');
  end if;
  if p_result = 'couldnt_check' then
    perform private.need(p_new_at > p_at, 'date_required');
    update public.site_checks set check_at = p_new_at, reached_at = p_at, reached_lat = p_lat, reached_lng = p_lng
     where id = c.id returning * into c;
    update public.tasks set due_at = p_new_at where ref_id = c.id and status = 'open';
  else
    update public.site_checks set status = 'done', result = p_result, changes = nullif(btrim(p_changes), ''),
           result_note = nullif(btrim(p_note), ''), result_photos = coalesce(p_photos, '{}'), reached_at = p_at,
           reached_lat = p_lat, reached_lng = p_lng, done_at = p_at
     where id = c.id returning * into c;
    update public.tasks set status = 'done', outcome = private.word(p_result), done_by = p_by, done_at = p_at
     where ref_id = c.id and status = 'open';
  end if;
  perform private.log_event(p_by, p_at, 'site_check', 'Technical check by ' || private.staff_name(p_by) || ': ' || private.word(p_result),
            p_lead => c.lead_id, p_note => coalesce(nullif(btrim(p_changes), ''), p_note), p_result => p_result,
            p_next_at => p_new_at, p_ref_table => 'site_checks', p_ref_id => c.id);
  perform private.notify(p_by, c.asked_by, 'site_check_result', 'Technical check: ' || v_name,
            private.word(p_result) || coalesce(': ' || nullif(btrim(coalesce(p_changes, p_note)), ''), ''), 'site_checks', c.id);
  if p_result = 'feasible_with_changes' and (select status from public.leads where id = c.lead_id) in ('open', 'later') then
    perform private.quote_revise_task(p_by, p_at, c.lead_id, 'Technical check by ' || private.staff_name(p_by) || ': ' || btrim(p_changes),
              true);
  end if;
  perform private.quote_progress_refresh(c.lead_id, p_at);
  return c;
end $$;

-- ============================================================ 10. documents before booking (note 36)
-- Only the bill photo is asked for before booking (it decides eligibility: the name and the sanctioned
-- load); Aadhaar, PAN, the passbook and the rest of the booking checklist are kept when the customer offers
-- them. Each is a documents row of the lead (lead_id, no job yet), its file in lead-files in the lead's
-- folder or its documents folder; a kind already there is replaced. The bill is the lead's bill photo too,
-- so it is kept once and shown once.
create or replace function private.lead_document_add(p_by uuid, p_at timestamptz, p_lead uuid, p_kind text, p_path text)
returns public.documents language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
  d      public.documents%rowtype;
begin
  perform private.need(p_kind = any (private.lead_document_kinds()), 'invalid_value');
  perform private.need(v_path is not null, 'file_required');
  perform private.lead_file_check(p_lead, v_path, array['', 'documents']);
  insert into public.documents (lead_id, kind, label, folder, required, status, file_path, received_by, received_at)
  values (p_lead, p_kind, private.doc_label(p_kind), private.doc_folder(p_kind), false, 'received', v_path, p_by, p_at)
  on conflict (lead_id, kind) where job_id is null do update
    set file_path = excluded.file_path, received_by = excluded.received_by, received_at = excluded.received_at, status = 'received'
  returning * into d;
  if p_kind = 'bill' then update public.leads set bill_photo_path = v_path, updated_at = p_at where id = p_lead; end if;
  perform private.log_event(p_by, p_at, 'document', d.label || ' added by ' || private.staff_name(p_by), p_lead => p_lead,
            p_ref_table => 'documents', p_ref_id => d.id, p_detail => jsonb_build_object('kind', p_kind, 'action', 'added'));
  return d;
end $$;

-- A document of the lead taken off before booking (not_a_lead_document for one on a job).
create or replace function private.lead_document_remove(p_by uuid, p_at timestamptz, p_doc uuid) returns void
language plpgsql security definer set search_path = public as $$
declare d public.documents%rowtype;
begin
  select * into d from public.documents where id = p_doc for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(d.lead_id is not null and d.job_id is null, 'not_a_lead_document');
  perform private.lead_for_work(p_by, d.lead_id);
  delete from public.documents where id = d.id;
  if d.kind = 'bill' then
    update public.leads set bill_photo_path = null, updated_at = p_at where id = d.lead_id and bill_photo_path = d.file_path;
  end if;
  perform private.log_event(p_by, p_at, 'document', d.label || ' taken off by ' || private.staff_name(p_by), p_lead => d.lead_id,
            p_detail => jsonb_build_object('kind', d.kind, 'action', 'removed'));
end $$;

-- The bill photo (as before, Build 14), kept as the lead's bill document too while the lead has no job, so
-- the job takes it at booking.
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
  if not exists (select 1 from public.jobs where lead_id = p_lead) then
    if v_path is null then
      delete from public.documents where lead_id = p_lead and job_id is null and kind = 'bill';
    else
      insert into public.documents (lead_id, kind, label, folder, required, status, file_path, received_by, received_at)
      values (p_lead, 'bill', private.doc_label('bill'), private.doc_folder('bill'), false, 'received', v_path, p_by, p_at)
      on conflict (lead_id, kind) where job_id is null do update
        set file_path = excluded.file_path, received_by = excluded.received_by, received_at = excluded.received_at, status = 'received';
    end if;
  end if;
  perform private.log_event(p_by, p_at, 'details', case when v_path is null then 'Bill photo taken off by ' else 'Bill photo added by ' end
            || private.staff_name(p_by), p_lead => p_lead, p_detail => jsonb_build_object('fields', array['bill_photo_path']));
  return v;
end $$;

-- The lead's documents join its job when the job is made (at the end of the change that makes it, so Won,
-- or a running job entered later, has laid out its checklist first): each fills the checklist row of its
-- kind still waiting (Missing or Rejected) and keeps its file and who took it; one the job has no row for
-- joins it as it is; one the job already has stays with the lead. The job's history says what came. A
-- document that came from the lead keeps lead_id, which says its file is in lead-files.
create or replace function private.job_takes_lead_documents() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  d      record;
  x      public.documents%rowtype;
  v_took text[] := '{}';
begin
  for d in select * from public.documents where lead_id = new.lead_id and job_id is null order by received_at, id loop
    select * into x from public.documents where job_id = new.id and kind = d.kind for update;
    if not found then
      update public.documents set job_id = new.id where id = d.id;
      v_took := v_took || d.label;
    elsif x.status in ('missing', 'rejected') then
      update public.documents set status = 'received', file_path = d.file_path, received_by = d.received_by, received_at = d.received_at,
             reject_reason = null, verified_by = null, verified_at = null, lead_id = d.lead_id
       where id = x.id;
      delete from public.documents where id = d.id;
      v_took := v_took || d.label;
    end if;
  end loop;
  if cardinality(v_took) > 0 then
    perform private.log_event(new.booked_by, new.booked_at, 'document', 'From the lead: ' || array_to_string(v_took, ', '), p_job => new.id,
              p_detail => jsonb_build_object('action', 'from_lead', 'labels', to_jsonb(v_took)));
  end if;
  return null;
end $$;

create constraint trigger jobs_take_lead_documents after insert on public.jobs
  deferrable initially deferred for each row execute function private.job_takes_lead_documents();

-- Who reads a lead's documents before booking: whoever sees the lead's history (full or watch), as the
-- lead's files, and View everything. Once on a job, the job's documents rules apply.
create policy documents_lead_read on public.documents for select to authenticated using (
  job_id is null and lead_id is not null and (public.can_see_lead(lead_id, true) or public.has_right('view.all')));

-- The bill photos taken before this build are the lead's bill documents too.
insert into public.documents (lead_id, kind, label, folder, required, status, file_path, received_by, received_at)
select l.id, 'bill', private.doc_label('bill'), private.doc_folder('bill'), false, 'received', l.bill_photo_path,
       (select t.by_staff from public.timeline t where t.lead_id = l.id and t.kind = 'details' and t.detail->'fields' ? 'bill_photo_path'
         order by t.at desc, t.id desc limit 1),
       l.updated_at
  from public.leads l
 where l.bill_photo_path is not null and not exists (select 1 from public.jobs j where j.lead_id = l.id)
on conflict do nothing;

-- ============================================================ 11. survey photos
-- Survey photos are kept in lead-files under <lead id>/survey/ and their paths go in surveys.photos: an
-- object of groups (house_front, roof_corners, ...), each a list of paths or of photos as the app stores
-- them ({path, at, lat, lng}). A path in a lead's folder must be this lead's survey folder.
create or replace function private.survey_photos_ok(p_lead uuid, p jsonb) returns boolean
language plpgsql immutable as $$
declare
  g record;
  e jsonb;
  v text;
begin
  if p is null or jsonb_typeof(p) = 'null' then return true; end if;
  if jsonb_typeof(p) <> 'object' then return false; end if;
  for g in select key, value from jsonb_each(p) loop
    if jsonb_typeof(g.value) <> 'array' then return false; end if;
    for e in select x from jsonb_array_elements(g.value) x loop
      v := case jsonb_typeof(e) when 'string' then e #>> '{}' when 'object' then e->>'path' end;
      if v is null or btrim(v) = '' then return false; end if;
      if v ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/' and v not like p_lead::text || '/survey/%' then
        return false;
      end if;
    end loop;
  end loop;
  return true;
end $$;

-- "How did it go?" (as before), with the survey photos checked (invalid_value).
create or replace function private.survey_record(p_by uuid, p_at timestamptz, p_booking uuid, p_data jsonb,
  p_quote_by text default 'me', p_next_at timestamptz default null) returns public.surveys
language plpgsql security definer set search_path = public as $$
declare
  b public.survey_bookings%rowtype;
  v public.leads%rowtype;
  s public.surveys%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  v := private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.executive_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(b.status in ('pencilled', 'confirmed', 'met'), 'visit_not_open');
  perform private.need(p_data->>'result' in ('feasible', 'feasible_with_fixes', 'not_feasible'), 'result_required');
  perform private.need(p_quote_by in ('me', 'office', 'none'), 'invalid_value');
  perform private.need(private.survey_photos_ok(b.lead_id, p_data->'photos'), 'invalid_value');
  insert into public.surveys (lead_id, booking_id, done_by, done_at, plot_sqft, roof_length_ft, roof_width_ft, shadow_free_sqft,
    floors, building_height_ft, parapet_height_ft, roof_objects, sketch_path, bill_photo_path, consumer_no, name_on_bill,
    sanctioned_kw, phase, category, inverter_spot, cable_route_m, earthing_spot, meter_distance_m, main_board, stairs,
    lifting_path, eligibility, photos, recommended_kw, panel_count, structure, result, keen, said, notes, roof_design_wanted)
  select b.lead_id, b.id, p_by, p_at, r.plot_sqft, r.roof_length_ft, r.roof_width_ft, r.shadow_free_sqft, r.floors,
    r.building_height_ft, r.parapet_height_ft, coalesce(r.roof_objects, '[]'), r.sketch_path, r.bill_photo_path, r.consumer_no,
    r.name_on_bill, r.sanctioned_kw, r.phase, r.category, r.inverter_spot, r.cable_route_m, r.earthing_spot, r.meter_distance_m,
    r.main_board, r.stairs, r.lifting_path, coalesce(r.eligibility, '{}'), coalesce(r.photos, '{}'), r.recommended_kw,
    r.panel_count, r.structure, r.result, r.keen, coalesce(r.said, '{}'), r.notes, r.roof_design_wanted
  from jsonb_populate_record(null::public.surveys, p_data) r
  returning * into s;
  update public.survey_bookings set status = 'done', reached_at = coalesce(reached_at, p_at), updated_at = p_at where id = b.id;
  update public.tasks set status = case when kind = 'visit' then 'done' else 'cancelled' end, outcome = 'Survey done',
         done_by = p_by, done_at = p_at
   where ref_id = b.id and status = 'open';
  update public.leads set temperature = coalesce(s.keen, temperature), consumer_no = coalesce(s.consumer_no, consumer_no),
         name_on_bill = coalesce(s.name_on_bill, name_on_bill), sanctioned_kw = coalesce(s.sanctioned_kw, sanctioned_kw),
         phase = coalesce(s.phase, phase), connection_type = coalesce(s.category, connection_type),
         shadow_free_sqft = coalesce(round(s.shadow_free_sqft)::int, shadow_free_sqft), floors = coalesce(s.floors, floors),
         suggested_kw = coalesce(s.recommended_kw, suggested_kw), updated_at = p_at
   where id = b.lead_id;
  perform private.lead_to_stage(p_by, p_at, b.lead_id, 'survey_done');
  perform private.log_event(p_by, p_at, 'survey', 'Survey done by ' || private.staff_name(p_by) || ': ' || private.word(s.result)
            || coalesce(', ' || trim_scale(s.recommended_kw) || ' kW', '') || coalesce(', ' || private.word(s.keen), ''),
            p_lead => b.lead_id, p_note => s.notes, p_tags => s.said, p_next_at => p_next_at, p_ref_table => 'surveys', p_ref_id => s.id);
  if p_quote_by <> 'none' then
    perform private.quote_task(p_by, p_at, b.lead_id, case when p_quote_by = 'me' then p_by end);
  end if;
  if p_next_at is not null then
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || v.name, p_next_at, private.next_step_owner(p_by, b.lead_id),
              p_lead => b.lead_id, p_reason => 'After the survey');
  end if;
  perform private.need(exists (select 1 from public.tasks where lead_id = b.lead_id and status = 'open'), 'next_step_required');
  perform private.lead_refresh(b.lead_id);
  return s;
end $$;

-- ============================================================ 12. the 12-month erasure (note 36)
-- The documents and photos of a lead that never booked (no job, not Won) are erased 12 months after its
-- last activity, as the privacy rules say (DPDP: kept only while needed; the history stays, as the log of
-- what was done). The database picks the leads and clears its own records; the files are deleted by the
-- edge function retention through the Storage API (only the API removes a file for good), with its own
-- service key. pg_cron runs it nightly through pg_net, with the token kept here; the function's address is
-- kept here too, written by the function itself on every call (retention_hook), else taken from the
-- project_url secret in Supabase Vault.
create table private.hooks (
  name        text primary key,
  url         text,                 -- https://<project>.supabase.co/functions/v1/<name>
  token       text not null,        -- sent as x-arka-token; only the database and its own job know it
  updated_at  timestamptz not null default now()
);
alter table private.hooks enable row level security;
revoke all on private.hooks from public, anon, authenticated;
insert into private.hooks (name, token) values ('retention', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''))
on conflict (name) do nothing;

-- The token an edge function was called with is this hook's (not_allowed otherwise).
create or replace function private.hook_check(p_name text, p_token text) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  perform private.need(nullif(p_token, '') is not null
                       and exists (select 1 from private.hooks where name = p_name and token = p_token), 'not_allowed');
end $$;

-- The files the database knows of a lead, in its folder (the function also lists the folder itself).
create or replace function private.lead_file_paths(p_lead uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct p order by p), '{}') from (
    select l.bill_photo_path as p from public.leads l where l.id = p_lead
    union all select d.file_path from public.documents d where d.lead_id = p_lead and d.job_id is null
    union all select s.sketch_path from public.surveys s where s.lead_id = p_lead
    union all select s.bill_photo_path from public.surveys s where s.lead_id = p_lead
    union all select case jsonb_typeof(e) when 'string' then e #>> '{}' when 'object' then e->>'path' end
      from public.surveys s
     cross join lateral jsonb_each(case when jsonb_typeof(s.photos) = 'object' then s.photos else '{}'::jsonb end) g
     cross join lateral jsonb_array_elements(case when jsonb_typeof(g.value) = 'array' then g.value else '[]'::jsonb end) e
     where s.lead_id = p_lead
    union all select x from public.site_checks c, unnest(c.photos || c.result_photos) x where c.lead_id = p_lead
    union all select q.file_path from public.quotes q where q.lead_id = p_lead) f
   where p like p_lead::text || '/%'
$$;

-- Whether a lead is due: never booked, nothing done on it for 12 months (lead_last_touch), and not erased
-- since that activity.
create or replace function private.retention_is_due(p_lead uuid, p_at timestamptz) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select l.status <> 'won' and not exists (select 1 from public.jobs j where j.lead_id = l.id)
                          and a.at <= p_at - interval '12 months' and (l.files_erased_at is null or l.files_erased_at < a.at)
                     from public.leads l cross join lateral (select private.lead_last_touch(l.id) as at) a
                    where l.id = p_lead), false)
$$;

-- The leads due, the oldest first, with their folder and the files the database knows there.
create or replace function private.retention_due(p_at timestamptz, p_limit int default 100)
returns table (lead_id uuid, last_activity_at timestamptz, folder text, paths text[])
language sql stable security definer set search_path = public as $$
  select l.id, a.at, l.id::text || '/', private.lead_file_paths(l.id)
    from public.leads l
    cross join lateral (select private.lead_last_touch(l.id) as at) a
   where l.status <> 'won' and not exists (select 1 from public.jobs j where j.lead_id = l.id)
     and a.at <= p_at - interval '12 months'
     and (l.files_erased_at is null or l.files_erased_at < a.at)
   order by a.at, l.id
   limit greatest(coalesce(p_limit, 100), 1)
$$;

-- The database's part, once the files are gone: the lead's documents before booking, its bill photo, the
-- survey's photos, sketch and bill, the technical checks' photos and the quotes' files are cleared, and
-- files_erased_at is set. A line on its history (written by Arka, so it counts as no activity) and the
-- activity log keep what was erased. A lead that is no longer due (booked, or active again) is left alone.
create or replace function private.retention_erase(p_lead uuid, p_at timestamptz, p_files int default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_known text[];
  n_docs  int;
begin
  if not private.retention_is_due(p_lead, p_at) then
    return jsonb_build_object('lead_id', p_lead, 'erased', false);
  end if;
  v_known := private.lead_file_paths(p_lead);
  delete from public.documents where lead_id = p_lead and job_id is null;
  get diagnostics n_docs = row_count;
  update public.leads set bill_photo_path = null, files_erased_at = p_at where id = p_lead;
  update public.surveys set photos = '{}', sketch_path = null, bill_photo_path = null
   where lead_id = p_lead and (photos <> '{}'::jsonb or sketch_path is not null or bill_photo_path is not null);
  update public.site_checks set photos = '{}', result_photos = '{}'
   where lead_id = p_lead and (cardinality(photos) > 0 or cardinality(result_photos) > 0);
  update public.quotes set file_path = null where lead_id = p_lead and file_path like p_lead::text || '/%';
  if cardinality(v_known) > 0 or n_docs > 0 or coalesce(p_files, 0) > 0 then
    perform private.log_event(null, p_at, 'details', 'Documents and photos erased: never booked, no activity for 12 months',
              p_lead => p_lead, p_detail => jsonb_build_object('erased', true, 'documents', n_docs, 'files', greatest(coalesce(p_files, 0),
                                                                cardinality(v_known))));
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, null, 'lead.files_erased', 'leads', p_lead,
          jsonb_build_object('documents', n_docs, 'files', coalesce(p_files, 0), 'known', to_jsonb(v_known)));
  return jsonb_build_object('lead_id', p_lead, 'erased', true, 'documents', n_docs, 'files', coalesce(p_files, 0));
end $$;

-- Nightly (pg_cron): asks the edge function to run, through pg_net, with the token. Nothing happens until
-- pg_net is there and the function's address is known. Returns pg_net's request id, else null.
create or replace function private.retention_kick() returns bigint
language plpgsql security definer set search_path = public as $$
declare
  h     private.hooks%rowtype;
  v_url text;
  v_id  bigint;
begin
  select * into h from private.hooks where name = 'retention';
  if not found then return null; end if;
  v_url := h.url;
  if v_url is null and to_regclass('vault.decrypted_secrets') is not null then
    execute $q$select rtrim(decrypted_secret, '/') || '/functions/v1/retention' from vault.decrypted_secrets
                where name = 'project_url' limit 1$q$ into v_url;
  end if;
  if v_url is null or to_regprocedure('net.http_post(text, jsonb, jsonb, jsonb, integer)') is null then return null; end if;
  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 60000)'
     into v_id using v_url, '{"action": "run"}'::jsonb, jsonb_build_object('Content-Type', 'application/json', 'x-arka-token', h.token);
  return v_id;
end $$;

-- ============================================================ 13. Needs attention: the limits for quotes and checks (notes 26, 27, 43)
-- As before (Build 14), with: quote_late once a quote task is a working day past its time (crm.sla
-- quote_late_minutes, office time) instead of at once; check_late, a technical check still open a working
-- day after its time (check_late_minutes), in the installer's name, which the watcher of the sales team
-- sees too when the lead is the sales team's; and View everything sees every row, read only.
create or replace function private.needs_attention(p_viewer uuid, p_staff uuid, p_at timestamptz)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language sql stable security definer set search_path = public as $$
  with sla as (
    select coalesce((private.crm()->'sla'->>'first_call_minutes')::int, 30) as first_call,
           coalesce((private.crm()->'sla'->>'attempt_overdue_minutes')::int, 120) as overdue,
           coalesce((private.crm()->'sla'->>'outcome_missing_minutes')::int, 30) as outcome,
           coalesce((private.crm()->'sla'->>'quote_late_minutes')::int, 540) as quote_late,
           coalesce((private.crm()->'sla'->>'check_late_minutes')::int, 540) as check_late),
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

-- ============================================================ 14. the Today feed (note 44)
-- What just happened across the company, newest first: a new lead, a visit booked, a quote sent, a booking,
-- a step done, an installation done, a payment received, an issue raised. Each row: when, what (kind and a
-- short title), who did it (Arka for the database's own, the source for a lead that came in by itself), the
-- lead and the job to open, and the line (the customer, the job number, what happened). p_since: from then
-- (default the start of today); p_staff: one person's; at most p_limit rows (1 to 500). Read only.
create or replace function private.today_feed(p_viewer uuid, p_at timestamptz, p_since timestamptz default null,
  p_staff uuid default null, p_limit int default 200)
returns table (at timestamptz, kind text, staff_id uuid, staff_name text, lead_id uuid, job_id uuid, title text, line text)
language sql stable security definer set search_path = public as $$
  with x as (
    select t.id, t.at, t.by_staff, t.summary, t.lead_id as t_lead, t.job_id as t_job, t.ref_table, t.ref_id, case
        when t.kind = 'created' then 'new_lead'
        when t.kind = 'survey' and t.ref_table = 'survey_bookings' and t.summary like 'Visit booked %' then 'visit_booked'
        when t.kind = 'quote' and t.detail->>'action' = 'sent' then 'quote_sent'
        when t.kind = 'won' then 'booking'
        when t.kind = 'step' and t.detail->>'action' = 'done' and t.detail->>'recipe_key' = 'install' then 'installation_done'
        when t.kind = 'step' and t.detail->>'action' = 'done' and coalesce(t.detail->>'recipe_key', '') <> 'token' then 'step_done'
        when t.kind = 'payment' and t.detail ? 'mode' and coalesce(t.detail->>'kind', '') <> 'refund' then 'payment_received'
        when t.kind = 'issue' and coalesce(t.detail->>'action', 'raised') = 'raised' then 'issue_raised' end as feed
      from public.timeline t
     where t.at > coalesce(p_since, private.local_at(private.local_day(p_at), '00:00'))
       and (p_staff is null or t.by_staff = p_staff))
  select x.at, x.feed, x.by_staff,
         coalesce(s.name, case when x.feed = 'new_lead' then private.source_short(l.source) else 'Arka' end),
         coalesce(x.t_lead, j.lead_id),
         coalesce(x.t_job, case when x.feed = 'booking' and x.ref_table = 'jobs' then x.ref_id end),
         case x.feed when 'new_lead' then 'New lead' when 'visit_booked' then 'Visit booked' when 'quote_sent' then 'Quote sent'
                     when 'booking' then 'Booking' when 'step_done' then 'Step done' when 'installation_done' then 'Installation done'
                     when 'payment_received' then 'Payment received' when 'issue_raised' then 'Issue raised' end,
         coalesce(case when x.t_job is not null then cu.name end, l.name, 'Customer') || coalesce(', ' || j.job_no, '') || ' · ' || x.summary
    from x
    left join public.staff s on s.id = x.by_staff
    left join public.jobs j on j.id = x.t_job
    left join public.leads l on l.id = coalesce(x.t_lead, j.lead_id)
    left join public.customers cu on cu.id = j.customer_id
   where x.feed is not null
   order by x.at desc, x.id desc
   limit least(greatest(coalesce(p_limit, 200), 1), 500)
$$;

-- ============================================================ 15. My Day and the Leads list (notes 25, 26, 28; View everything)
-- My Day (as before); what a task is about opens for View everything too (read only).
create or replace function private.my_day(p_staff uuid, p_at timestamptz, p_viewer uuid default null)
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
                                             or private.can(coalesce(p_viewer, p_staff), 'view.all')
              when m.lead_id is not null then private.lead_access(coalesce(p_viewer, p_staff), m.lead_id) is not null
                                             or private.can(coalesce(p_viewer, p_staff), 'view.all')
              else true end,
         case when m.lead_id is not null then 'lead' else 'job' end
    from marked m
    left join public.leads l on l.id = m.lead_id
    left join public.jobs j on j.id = m.job_id
    left join public.customers c on c.id = j.customer_id
   where m.sect is not null
   order by 25
$$;

-- What the Leads queues show about one lead (as before), with access view for View everything (read only),
-- which sees the same columns, and the next action never being the technical check (note 26).
create or replace function public.lead_summary(p_lead uuid)
returns table (next_task_id uuid, next_action text, next_kind text, next_reason text, next_is_late boolean, next_cadence text,
               next_cadence_step int, next_cadence_of int, next_tries int, enquiries int, last_source text,
               last_activity_at timestamptz, visit_id uuid, visit_at timestamptz, visit_status text, quote_no text,
               quote_valid_until date, access text)
language sql stable security definer set search_path = public as $$
  with a as (select coalesce(private.lead_access(public.current_staff_id(), p_lead),
                             case when private.can(public.current_staff_id(), 'view.all') then 'view' end) as access),
  n as (select t.* from public.tasks t where t.lead_id = p_lead and t.status = 'open' order by t.kind = 'site_check', t.due_at, t.id limit 1),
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

-- The rest the Leads list shows (Build 15): the open technical check, the earliest (who, when, whether it is
-- late, note 26) and the name of whoever holds the next action ("Office queue" for a quote waiting there,
-- note 28); for those who work, watch or view the lead, null otherwise.
create or replace function public.lead_more(p_lead uuid)
returns table (check_id uuid, check_at timestamptz, check_owner_name text, check_late boolean, next_owner_name text)
language sql stable security definer set search_path = public as $$
  with a as (select coalesce(private.lead_access(public.current_staff_id(), p_lead) in ('full', 'watch'), false)
                    or private.can(public.current_staff_id(), 'view.all') as ok),
  c as (select x.* from public.site_checks x where x.lead_id = p_lead and x.status = 'asked' order by x.check_at, x.id limit 1),
  n as (select t.* from public.tasks t where t.lead_id = p_lead and t.status = 'open' order by t.kind = 'site_check', t.due_at, t.id limit 1)
  select case when a.ok then c.id end, case when a.ok then c.check_at end,
         case when a.ok and c.id is not null then private.staff_name(c.installer_id) end,
         case when a.ok and c.id is not null then c.check_at < now() end,
         case when a.ok and n.id is not null then case when n.owner_id is null then 'Office queue' else private.staff_name(n.owner_id) end end
    from a left join c on true left join n on true
$$;

-- The Leads list (as before), the same columns in the same order, then: missing (the qualifying answers
-- still empty on an open or Nurture lead, in the order they are asked: monthly_bill, own_house, sanctioned_kw,
-- discom, pay_way, decider, decides_by; note 25), the open check, the next action's person, the landmark,
-- the best time to call and when the documents and photos were erased.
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
       l.landmark, l.best_time, l.files_erased_at
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true;

revoke all on public.lead_list from anon, authenticated;
grant select on public.lead_list to authenticated;

-- The job made from a won lead (as before), for View everything too.
create or replace function public.lead_jobs(p_lead uuid)
returns table (job_id uuid, job_no text, stage text, stage_name text, state text, can_open boolean)
language sql stable security definer set search_path = public as $$
  select j.id, j.job_no, j.stage, private.stage_label('job', j.stage), j.state,
         private.job_access(public.current_staff_id(), j.id) or private.can(public.current_staff_id(), 'view.all')
    from public.jobs j
   where j.lead_id = p_lead and (public.can_see_lead(p_lead, true) or private.can(public.current_staff_id(), 'view.all'))
   order by j.booked_at
$$;

-- ============================================================ 16. Settings: the new limits are checked
-- What each setting holds (as before, Build 14), with crm.sla's two new limits: whole minutes of office time
-- from 1 to 10080. They may be left out of a saved sla group (Build 14 phones send the three they know), and
-- then the stored ones stay.
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case p_key
  when 'crm' then $j${
    "first_call_minutes": {"t": "int", "min": 1, "max": 1440},
    "first_task_minutes": {"t": "int", "min": 1, "max": 1440},
    "follow_up_time": {"t": "time"},
    "quote_due_time": {"t": "time"},
    "slots": {"t": "obj", "keys": {"morning": {"t": "slot"}, "afternoon": {"t": "slot"}, "evening": {"t": "slot"}}},
    "visits_per_slot": {"t": "int", "min": 1, "max": 20},
    "assign_morning_by": {"t": "time"},
    "assign_later_by": {"t": "time"},
    "call_before_visit_minutes": {"t": "int", "min": 0, "max": 600},
    "not_reachable_days": {"t": "int", "min": 1, "max": 365},
    "units_per_kw_day": {"t": "num", "min": 1, "max": 10},
    "sqft_per_kw": {"t": "num", "min": 10, "max": 500},
    "dots": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
             "decides_within_days": {"t": "int", "min": 1, "max": 365}, "no_answer_tries": {"t": "int", "min": 1, "max": 20},
             "decides_after_days": {"t": "int", "min": 1, "max": 730}}},
    "discount_limits": {"t": "map", "pattern": "^[a-z][a-z0-9_]{0,39}$", "val": {"t": "num", "min": 0, "max": 1000000}},
    "default_telecaller": {"t": "staff_or_null"},
    "quote_valid_days": {"t": "int", "min": 1, "max": 90},
    "calls": {"t": "obj", "keys": {"min_talk_seconds": {"t": "int", "min": 0, "max": 600},
              "redial_minutes": {"t": "int", "min": 0, "max": 240}, "settle_time": {"t": "time"}}},
    "cadences": {"t": "obj", "keys": {
      "speed_to_lead": {"t": "obj", "keys": {"retry_hours": {"t": "days", "min": 0, "max": 72}, "days": {"t": "days", "min": 1, "max": 90},
                        "nurture_days": {"t": "int", "min": 1, "max": 365}, "rounds": {"t": "int", "min": 1, "max": 10}}},
      "qualification": {"t": "obj", "keys": {"days": {"t": "days", "min": 1, "max": 90}}},
      "visit_confirmation": {"t": "obj", "keys": {"minutes_before": {"t": "int", "min": 0, "max": 600},
                             "retry_minutes": {"t": "int", "min": 1, "max": 240}}},
      "proposal": {"t": "obj", "keys": {"days": {"t": "days", "min": 1, "max": 90}}},
      "nurture": {"t": "obj", "keys": {"whatsapp_days_before": {"t": "int", "min": 0, "max": 30}}}}},
    "limits": {"t": "obj", "keys": {"attempts_per_day": {"t": "int", "min": 1, "max": 20}, "min_gap_minutes": {"t": "int", "min": 0, "max": 600},
               "whatsapp_quiet_from": {"t": "time"}, "whatsapp_quiet_to": {"t": "time"}}},
    "sla": {"t": "obj", "keys": {"first_call_minutes": {"t": "int", "min": 1, "max": 1440},
            "attempt_overdue_minutes": {"t": "int", "min": 1, "max": 1440}, "outcome_missing_minutes": {"t": "int", "min": 1, "max": 1440},
            "quote_late_minutes": {"t": "int", "min": 1, "max": 10080, "optional": true},
            "check_late_minutes": {"t": "int", "min": 1, "max": 10080, "optional": true}}},
    "whatsapp": {"t": "obj", "keys": {"intro": {"t": "text", "max": 1000, "required": true},
                 "bill_ask": {"t": "text", "max": 1000, "required": true}, "documents_list": {"t": "text", "max": 1000, "required": true},
                 "visit_confirm": {"t": "text", "max": 1000, "required": true}, "quote_follow_up": {"t": "text", "max": 1000, "required": true},
                 "nurture": {"t": "text", "max": 1000, "required": true}, "referral_ask": {"t": "text", "max": 1000, "required": true}}}
  }$j$::jsonb
  when 'operations' then $j${
    "cash_plan": {"t": "obj", "sum": 100, "keys": {"booking": {"t": "num", "min": 0, "max": 100},
                  "before_dispatch": {"t": "num", "min": 0, "max": 100}, "after_installation": {"t": "num", "min": 0, "max": 100}}},
    "bank_first_percent": {"t": "num", "min": 1, "max": 100},
    "capacity_tolerance_percent": {"t": "num", "min": 0, "max": 50},
    "portal_age_amber_days": {"t": "int", "min": 1, "max": 365},
    "portal_age_red_days": {"t": "int", "min": 1, "max": 365},
    "ticket_days": {"t": "obj", "keys": {"complaint": {"t": "int", "min": 1, "max": 365}, "portal_complaint": {"t": "int", "min": 1, "max": 365},
                    "inspection_defect": {"t": "int", "min": 1, "max": 365}, "amc_visit": {"t": "int", "min": 1, "max": 365},
                    "first_bill_check": {"t": "int", "min": 1, "max": 365}}}
  }$j$::jsonb
  when 'attendance' then $j${
    "timezone": {"t": "tz"},
    "office_start": {"t": "time"},
    "office_end": {"t": "time"},
    "grace_minutes": {"t": "int", "min": 0, "max": 120},
    "late_counts_minutes": {"t": "int", "min": 0, "max": 600},
    "notice_after_late_days": {"t": "int", "min": 1, "max": 31},
    "alert_after_late_days": {"t": "int", "min": 1, "max": 31},
    "weekly_off": {"t": "weekdays"},
    "office": {"t": "office"},
    "location_every_minutes": {"t": "int", "min": 1, "max": 60},
    "trail_days": {"t": "int", "min": 1, "max": 365}
  }$j$::jsonb
  when 'company' then $j${
    "name": {"t": "text", "max": 200, "required": true},
    "address": {"t": "text", "max": 500},
    "phone": {"t": "text", "max": 40},
    "email": {"t": "email"},
    "gstin": {"t": "gstin"}
  }$j$::jsonb
  end
$$;

-- Checks one value against its shape (as before); a key marked optional may be left out of its group.
create or replace function private.setting_check(p_path text, p_spec jsonb, p_v jsonb) returns void
language plpgsql stable security definer set search_path = public as $$
declare
  t    text := p_spec->>'t';
  n    numeric;
  prev numeric;
  e    jsonb;
  k    text;
begin
  if t in ('int', 'num') then
    if jsonb_typeof(p_v) is distinct from 'number' then raise exception 'invalid_value' using detail = p_path; end if;
    n := (p_v #>> '{}')::numeric;
    if (t = 'int' and n <> trunc(n)) or n < (p_spec->>'min')::numeric or n > (p_spec->>'max')::numeric then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'time' then
    if jsonb_typeof(p_v) is distinct from 'string' or (p_v #>> '{}') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'text' then
    if jsonb_typeof(p_v) is distinct from 'string' or length(p_v #>> '{}') > coalesce((p_spec->>'max')::int, 1000)
       or (coalesce((p_spec->>'required')::boolean, false) and btrim(p_v #>> '{}') = '') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t in ('days', 'weekdays') then
    if jsonb_typeof(p_v) is distinct from 'array' or (t = 'days' and jsonb_array_length(p_v) = 0) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
    prev := null;
    for e in select x from jsonb_array_elements(p_v) x loop
      if jsonb_typeof(e) <> 'number' then raise exception 'invalid_value' using detail = p_path; end if;
      n := (e #>> '{}')::numeric;
      if n <> trunc(n) or (prev is not null and n <= prev)
         or n < (case when t = 'weekdays' then 0 else (p_spec->>'min')::numeric end)
         or n > (case when t = 'weekdays' then 6 else (p_spec->>'max')::numeric end) then
        raise exception 'invalid_value' using detail = p_path;
      end if;
      prev := n;
    end loop;
    if t = 'weekdays' and jsonb_array_length(p_v) > 6 then raise exception 'invalid_value' using detail = p_path; end if;
  elsif t = 'slot' then
    if jsonb_typeof(p_v) is distinct from 'array' or jsonb_array_length(p_v) <> 2
       or jsonb_typeof(p_v->0) <> 'string' or jsonb_typeof(p_v->1) <> 'string'
       or (p_v->>0) !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or (p_v->>1) !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       or (p_v->>0)::time >= (p_v->>1)::time then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'obj' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if not (p_spec->'keys' ? k) then raise exception 'unknown_setting' using detail = p_path || '.' || k; end if;
    end loop;
    for k in select jsonb_object_keys(p_spec->'keys') loop
      if not (p_v ? k) then
        continue when coalesce((p_spec->'keys'->k->>'optional')::boolean, false);
        raise exception 'invalid_value' using detail = p_path || '.' || k;
      end if;
      perform private.setting_check(p_path || '.' || k, p_spec->'keys'->k, p_v->k);
    end loop;
    if p_spec ? 'sum' and (select sum((x.value #>> '{}')::numeric) from jsonb_each(p_v) x) <> (p_spec->>'sum')::numeric then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'map' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if k !~ (p_spec->>'pattern') then raise exception 'invalid_value' using detail = p_path || '.' || k; end if;
      perform private.setting_check(p_path || '.' || k, p_spec->'val', p_v->k);
    end loop;
  elsif t = 'staff_or_null' then
    if jsonb_typeof(p_v) = 'null' then return; end if;
    if jsonb_typeof(p_v) is distinct from 'string'
       or (p_v #>> '{}') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or not exists (select 1 from public.staff where id = (p_v #>> '{}')::uuid and active) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'email' then
    if jsonb_typeof(p_v) is distinct from 'string' or length(p_v #>> '{}') > 200
       or ((p_v #>> '{}') <> '' and (p_v #>> '{}') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'gstin' then
    if jsonb_typeof(p_v) is distinct from 'string'
       or ((p_v #>> '{}') <> '' and upper(p_v #>> '{}') !~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][0-9A-Z]Z[0-9A-Z]$') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'tz' then
    if jsonb_typeof(p_v) is distinct from 'string' or not exists (select 1 from pg_timezone_names where name = p_v #>> '{}') then
      raise exception 'invalid_value' using detail = p_path;
    end if;
  elsif t = 'office' then
    if jsonb_typeof(p_v) is distinct from 'object' then raise exception 'invalid_value' using detail = p_path; end if;
    for k in select jsonb_object_keys(p_v) loop
      if k not in ('lat', 'lng', 'radius_m', 'name') then raise exception 'unknown_setting' using detail = p_path || '.' || k; end if;
    end loop;
    if jsonb_typeof(p_v->'lat') not in ('number', 'null') or jsonb_typeof(p_v->'lng') not in ('number', 'null')
       or (jsonb_typeof(p_v->'lat') = 'number') <> (jsonb_typeof(p_v->'lng') = 'number')
       or (p_v->>'lat')::numeric not between -90 and 90 or (p_v->>'lng')::numeric not between -180 and 180 then
      raise exception 'invalid_value' using detail = p_path;
    end if;
    if jsonb_typeof(p_v->'radius_m') is distinct from 'number' or (p_v->>'radius_m')::numeric not between 50 and 1000
       or (p_v->>'radius_m')::numeric <> trunc((p_v->>'radius_m')::numeric) then
      raise exception 'radius_invalid' using detail = p_path || '.radius_m';
    end if;
    if jsonb_typeof(p_v->'name') is distinct from 'string' or length(btrim(p_v->>'name')) not between 1 and 80 then
      raise exception 'name_required' using detail = p_path || '.name';
    end if;
  else
    raise exception 'unknown_setting' using detail = p_path;
  end if;
end $$;

-- Saves part of a setting (as before, Build 14). A saved crm.sla group keeps the stored limits it leaves out
-- (only the optional ones may be left out), so a Build 14 phone saving the three limits it knows keeps the
-- quote and check limits.
create or replace function private.settings_update(p_by uuid, p_at timestamptz, p_key text, p_patch jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_spec jsonb := private.setting_spec(p_key);
  v_old  jsonb;
  v_new  jsonb;
  k      text;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  if v_spec is null then raise exception 'unknown_setting' using detail = coalesce(p_key, ''); end if;
  if jsonb_typeof(p_patch) is distinct from 'object' then raise exception 'invalid_value' using detail = p_key; end if;
  for k in select jsonb_object_keys(p_patch) loop
    if not (v_spec ? k) then raise exception 'unknown_setting' using detail = k; end if;
    perform private.setting_check(k, v_spec->k, p_patch->k);
  end loop;
  select value into v_old from public.settings where key = p_key for update;
  if p_key = 'crm' and p_patch ? 'sla' then
    p_patch := jsonb_set(p_patch, '{sla}', coalesce(v_old->'sla', '{}'::jsonb) || (p_patch->'sla'));
  end if;
  v_new := coalesce(v_old, '{}') || p_patch;
  if p_key = 'attendance' and (p_patch ? 'office_start' or p_patch ? 'office_end')
     and coalesce(v_new->>'office_start', '10:00')::time >= coalesce(v_new->>'office_end', '19:00')::time then
    raise exception 'invalid_value' using detail = case when p_patch ? 'office_end' then 'office_end' else 'office_start' end;
  end if;
  if p_key = 'attendance' and (p_patch ? 'notice_after_late_days' or p_patch ? 'alert_after_late_days')
     and coalesce((v_new->>'alert_after_late_days')::int, 5) < coalesce((v_new->>'notice_after_late_days')::int, 3) then
    raise exception 'invalid_value' using detail = 'alert_after_late_days';
  end if;
  if p_key = 'operations' and (p_patch ? 'portal_age_amber_days' or p_patch ? 'portal_age_red_days')
     and coalesce((v_new->>'portal_age_red_days')::int, 60) < coalesce((v_new->>'portal_age_amber_days')::int, 45) then
    raise exception 'invalid_value' using detail = 'portal_age_red_days';
  end if;
  insert into public.settings as x (key, value, updated_at, updated_by) values (p_key, v_new, p_at, p_by)
  on conflict (key) do update set value = excluded.value, updated_at = p_at, updated_by = p_by;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'settings.updated', 'settings', jsonb_build_object('key', p_key, 'changed', (select jsonb_agg(x) from jsonb_object_keys(p_patch) x)));
  return v_new;
end $$;

-- ============================================================ 17. the lead intake (sprint 3b)
-- A lead from the website or Make.com (Meta lead forms), sent by the edge function lead-intake with the
-- service key: name, phone (any form of a 10-digit mobile number), area, source (default website), campaign,
-- ad, utm (the ad's tags) and form (the form's answers). A number with an open or Nurture lead is a repeat
-- enquiry on it (its next action's owner gets a call back and a push; a different name on the form goes in
-- the enquiry's note); any other number is a new lead with the telecaller and her first call, as Add a lead
-- makes it. With no name the lead is called after its source ("Website enquiry") until the first call.
-- Returns {"lead_id", "repeat", "enquiry_id"}.
create or replace function private.lead_intake(p_at timestamptz, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_phone text;
  v_src   text;
  v_name  text;
  d       jsonb;
  l       public.leads%rowtype;
  e       public.enquiries%rowtype;
begin
  perform private.need(jsonb_typeof(p) = 'object', 'invalid_value');
  v_phone := private.clean_phone(p->>'phone');
  v_src := coalesce(nullif(btrim(p->>'source'), ''), 'website');
  if not (v_src = any (private.lead_sources())) then raise exception 'invalid_value' using detail = 'source'; end if;
  if jsonb_typeof(p->'utm') not in ('object', 'null') then raise exception 'invalid_value' using detail = 'utm'; end if;
  if jsonb_typeof(p->'form') not in ('object', 'null') then raise exception 'invalid_value' using detail = 'form'; end if;
  v_name := left(nullif(btrim(p->>'name'), ''), 120);
  d := jsonb_strip_nulls(jsonb_build_object(
         'campaign', left(nullif(btrim(p->>'campaign'), ''), 200), 'ad', left(nullif(btrim(p->>'ad'), ''), 200),
         'utm', case when jsonb_typeof(p->'utm') = 'object' then p->'utm' end,
         'form_answers', case when jsonb_typeof(p->'form') = 'object' then p->'form' end));
  -- one number at a time, so a form sent twice makes one lead
  perform pg_advisory_xact_lock(hashtext('arka.lead_phone.' || v_phone));
  select * into l from public.leads where v_phone = any (phones) and status in ('open', 'later') order by created_at desc limit 1;
  if found then
    e := private.lead_add_enquiry(null, p_at, l.id, v_src, d,
           case when v_name is not null and lower(v_name) <> lower(l.name) then 'Name on the form: ' || v_name end);
    return jsonb_build_object('lead_id', l.id, 'repeat', true, 'enquiry_id', e.id);
  end if;
  l := private.lead_create(null, p_at, coalesce(v_name, private.source_short(v_src) || ' enquiry'), v_phone,
         left(nullif(btrim(p->>'area'), ''), 120), v_src, d, null);
  return jsonb_build_object('lead_id', l.id, 'repeat', false,
           'enquiry_id', (select x.id from public.enquiries x where x.lead_id = l.id order by x.created_at, x.id limit 1));
end $$;

-- ============================================================ 18. lead files: PDFs
-- lead-files takes the quote PDFs and documents now, besides photos (JPEG, and PNG from a PC), up to 10 MB a
-- file. The folders inside a lead's: quotes/ (note 30), survey/ (survey photos), documents/ (note 36).
do $do$
begin
  if to_regclass('storage.buckets') is not null then
    update storage.buckets set allowed_mime_types = array['image/jpeg', 'image/png', 'application/pdf'], file_size_limit = 10485760
     where id = 'lead-files';
  end if;
end
$do$;

-- ============================================================ 19. what the app calls
drop function if exists public.lead_next_proposal(uuid, text, uuid);
create function public.lead_next_proposal(p_lead uuid, p_result text default null, p_task uuid default null,
  p_said text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select private.lead_next_proposal(public.current_staff_id(), now(), p_lead, p_result, p_task, p_said)
$$;

create function public.quote_add(p_lead uuid, p_data jsonb, p_line uuid default null, p_option text default null,
  p_replaces uuid default null) returns public.quotes
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('quotes.make') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.quote_add(public.current_staff_id(), now(), p_lead, p_line, p_data, p_option, p_replaces);
end $$;

create or replace function public.quote_attach(p_quote uuid, p_path text) returns public.quotes
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('quotes.make') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.quote_attach(public.current_staff_id(), now(), p_quote, p_path);
end $$;

create or replace function public.lead_document_add(p_lead uuid, p_kind text, p_path text) returns public.documents
language sql security definer set search_path = public as $$
  select * from private.lead_document_add(public.current_staff_id(), now(), p_lead, p_kind, p_path)
$$;

create or replace function public.lead_document_remove(p_doc uuid) returns void
language sql security definer set search_path = public as $$
  select private.lead_document_remove(public.current_staff_id(), now(), p_doc)
$$;

-- The Today feed: for View everything and the CEO (the owner role) only.
create or replace function public.today_feed(p_since timestamptz default null, p_staff uuid default null, p_limit int default 200)
returns table (at timestamptz, kind text, staff_id uuid, staff_name text, lead_id uuid, job_id uuid, title text, line text)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if not (private.can(v_me, 'view.all') or private.has_role(v_me, array['owner'])) then raise exception 'not_allowed'; end if;
  return query select * from private.today_feed(v_me, now(), p_since, p_staff, p_limit);
end $$;

-- My Day of the signed-in person; someone else's with Watch the sales team's tasks (for those who work
-- leads), Every lead or View everything (anyone's, read only).
create or replace function public.my_day(p_staff uuid default null)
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
     and not (private.can(v_me, 'leads.all') or private.can(v_me, 'view.all')
              or (private.can(v_me, 'tasks.watch') and private.works_leads(p_staff))) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.my_day(coalesce(p_staff, v_me), now(), v_me);
end $$;

-- Needs attention of the signed-in person's reach (as before); another person's list with Every lead, View
-- everything, or Watch the sales team's leads for someone who works leads.
create or replace function public.needs_attention(p_staff uuid default null)
returns table (kind text, lead_id uuid, lead_name text, task_id uuid, call_id uuid, owner_id uuid, owner_name text,
               due_at timestamptz, late_minutes int, detail jsonb)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if p_staff is not null and p_staff <> v_me
     and not (private.can(v_me, 'leads.all') or private.can(v_me, 'view.all')
              or (private.can(v_me, 'leads.watch') and private.works_leads(p_staff))) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.needs_attention(v_me, p_staff, now());
end $$;

-- For the edge functions only (the service key): the lead intake, and the erasure's database part.
create or replace function public.lead_intake(p jsonb) returns jsonb
language sql security definer set search_path = public as $$
  select private.lead_intake(now(), p)
$$;

-- The leads due for erasure, with their folder and the files the database knows: {"leads": [{"lead_id",
-- "folder", "paths"}]}, at most p_limit (1 to 200). The token is the one the nightly job sent.
create or replace function public.retention_due(p_token text, p_limit int default 50) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform private.hook_check('retention', p_token);
  return jsonb_build_object('leads', coalesce((select jsonb_agg(jsonb_build_object('lead_id', d.lead_id, 'folder', d.folder,
                                                                                   'paths', to_jsonb(d.paths)) order by d.last_activity_at)
                                                 from private.retention_due(now(), least(greatest(coalesce(p_limit, 50), 1), 200)) d),
                                              '[]'::jsonb));
end $$;

-- After the lead's files are deleted (p_files of them): the database's part.
create or replace function public.retention_done(p_token text, p_lead uuid, p_files int default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform private.hook_check('retention', p_token);
  return private.retention_erase(p_lead, now(), p_files);
end $$;

-- The edge function retention gives its own address, so the nightly job knows where to call. Returns
-- {"url", "scheduled"} (scheduled: the nightly job exists).
create or replace function public.retention_hook(p_url text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_scheduled boolean := false;
begin
  perform private.need(p_url ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/functions/v1/retention$', 'invalid_value');
  update private.hooks set url = p_url, updated_at = now() where name = 'retention' and url is distinct from p_url;
  if to_regclass('cron.job') is not null then
    execute 'select exists (select 1 from cron.job where jobname = ''arka-retention'')' into v_scheduled;
  end if;
  return jsonb_build_object('url', p_url, 'scheduled', v_scheduled);
end $$;

-- ============================================================ 20. the nightly erasure (Supabase pg_cron and pg_net)
do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  end if;
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('arka-retention', '15 21 * * *', 'select private.retention_kick()');   -- 2:45 am IST
  end if;
end
$do$;

-- ============================================================ 21. grants
-- The new and changed public functions: staff only; the edge functions' own: the service key only. Every
-- function in private stays closed to staff, except the foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['lead_next_proposal', 'quote_add', 'quote_attach', 'lead_document_add',
              'lead_document_remove', 'today_feed', 'my_day', 'needs_attention', 'lead_summary', 'lead_more', 'lead_jobs'])
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['lead_intake', 'retention_due', 'retention_done', 'retention_hook'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname <> all (array['att_settings', 'att_tz', 'att_today', 'att_actual_late',
              'att_counted_late', 'att_early', 'is_working_day', 'distance_m'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
