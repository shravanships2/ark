-- Arka Build 15 (db-jobs, contract 4.2): the job process as Bharat laid it out on 12 and 13 Nov 2026.
--
-- The rules in plain words:
--   * A step can wait for other steps (after_keys): it starts when those are done, skipped or not on the job;
--     its task is made then and its days count from then. Done is refused until it starts (step_not_now,
--     with the step it waits for as the detail and its words as the hint).
--   * The Torrent steps (survey, estimate, meter, switch on, JCR made and submitted, the last 15% before the
--     handover, the subsidy from the JCR on), the DVVNL steps (the file with its checklist, the Junior
--     Engineer's signature, the submission, the subsidy check 15 days later) and the bank loan steps
--     (JanSamarth, the bank file with its checklist, the submission, the status check, the WCR file).
--   * A Check step is a wait on someone outside: who we wait on, since when, the first check in its days, and a
--     next check date with a check task on it. Each check ends one of four ways: still waiting (a new date),
--     an issue, done, or (the loan status) rejected, which opens the loan application again.
--   * An issue (a bank query, a DISCOM objection, a portal rejection, the customer, our own mistake) has a
--     fixer with a task and a date; while it is open its step is on hold and cannot be done (issue_open).
--   * Outside work: every task at the DISCOM offices, a bank branch or a portal, grouped by place, with what
--     to carry and the days waiting. Holders of Give tasks and plan trips give such a task to someone else
--     with a one-tap reason, and plan trips for anyone; everyone plans trips with their own tasks.
--   * The job's team: the installation lead picked for this job takes its installation steps; a step whose
--     role nobody holds goes to the CEO.
--   * Anjali's status card on a won customer, and the message she passes to whoever has the job now.
--   * The Jobs side of Needs attention: late steps, waits past their days, open issues.
--   * A running job is entered at the stage it has reached, with the money already received.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the recipe's order, place and first check; waits on steps
alter table public.job_step_recipe
  add column after_keys text[] not null default '{}',     -- the steps it waits for (done, skipped or not on the job)
  add column place text check (place in ('torrent_office', 'dvvnl_office', 'bank', 'pm_portal', 'jansamarth')),
  add column wait_days int check (wait_days between 0 and 365);   -- a Check step's first check, in days

alter table public.job_steps
  add column waiting_on text,                                       -- who we wait on, in words
  add column wait_since timestamptz,                                -- when the wait started
  add column wait_days int check (wait_days between 0 and 365);     -- its first check came after these days

-- ============================================================ 2. issues, trips
-- A problem found at the bank, the DISCOM or the portal (or with the customer, or our own), with who fixes it
-- and by when. While it is open and holds its step, the step cannot be done.
create table public.issues (
  id                 uuid primary key default gen_random_uuid(),
  job_id             uuid not null references public.jobs(id) on delete cascade,
  step_id            uuid references public.job_steps(id) on delete set null,
  source             text not null check (source in ('bank', 'discom', 'portal', 'customer', 'ours')),
  type               text not null check (type in ('document_missing', 'document_wrong', 'eligibility', 'co_applicant',
                                                   'lower_amount', 'connection_dues', 'other')),
  note               text not null check (length(btrim(note)) > 0),
  photos             jsonb not null default '[]' check (jsonb_typeof(photos) = 'array'),
  raised_by          uuid not null references public.staff(id),
  raised_at          timestamptz not null,
  fixer_id           uuid not null references public.staff(id),
  due_on             date not null,
  holds_step         boolean not null default true,
  status             text not null default 'open' check (status in ('open', 'resolved', 'cancelled')),
  resolved_by        uuid references public.staff(id),
  resolved_at        timestamptz,
  resolution_note    text,
  resolution_photos  jsonb not null default '[]' check (jsonb_typeof(resolution_photos) = 'array')
);
create index issues_job_idx on public.issues (job_id, status);
create index issues_step_idx on public.issues (step_id) where status = 'open';
create index issues_fixer_idx on public.issues (fixer_id) where status = 'open';

-- A trip to one place on one day with the tasks taken along; each task is still finished on its own.
create table public.trips (
  id          uuid primary key default gen_random_uuid(),
  staff_id    uuid not null references public.staff(id),
  place_key   text not null check (place_key ~ '^(torrent_office|dvvnl_office|pm_portal|jansamarth|bank:.*)$'),
  place_name  text not null,
  day         date not null,
  status      text not null default 'planned' check (status in ('planned', 'done')),
  created_by  uuid not null references public.staff(id),
  created_at  timestamptz not null default now()
);
create index trips_staff_idx on public.trips (staff_id, day);

create table public.trip_tasks (
  trip_id  uuid not null references public.trips(id) on delete cascade,
  task_id  uuid not null references public.tasks(id) on delete cascade,
  primary key (trip_id, task_id)
);
create index trip_tasks_task_idx on public.trip_tasks (task_id);

-- An issue raised on a job is a change on it: a Done before it can no longer be undone (Build 14, Undo).
create trigger issues_job_mark after insert or update or delete on public.issues
  for each row execute function private.job_touched();

-- ============================================================ 3. helpers: who does it, whether it fits
-- The CEO: the first active person holding the owner role.
create or replace function private.ceo() returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id join public.roles r on r.id = sr.role_id
   where s.active and r.key = 'owner' order by s.name, s.id limit 1
$$;

-- The first active person holding a role, by name; null when nobody holds it.
create or replace function private.role_holder(p_role text) returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id join public.roles r on r.id = sr.role_id
   where s.active and r.key = p_role order by s.name, s.id limit 1
$$;

-- Who does a role's work by default: its first active holder, by name; when nobody holds the role (the
-- Operations manager before Mukesh joins, say), the CEO (contract 4.2).
create or replace function private.first_with_role(p_role text) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(private.role_holder(p_role), private.ceo())
$$;

-- The installation lead picked for a job (note 29): the latest one put on the job who is still active.
create or replace function private.job_installation_lead(p_job uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select p.staff_id from public.job_people p join public.staff s on s.id = p.staff_id
   where p.job_id = p_job and p.role = 'installation_lead' and s.active
   order by p.added_at desc, p.staff_id limit 1
$$;

-- Who does a step on a job: the named person while they are active; else the job's own sales executive for
-- sales_exec, or the job's installation lead for installation_lead; else the role's first holder, and the CEO
-- when nobody holds the role.
create or replace function private.step_owner_for(p_job uuid, p_role text, p_staff uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select s.id from public.staff s where s.id = p_staff and s.active),
    case p_role
      when 'sales_exec' then (select p.staff_id from public.job_people p join public.staff s on s.id = p.staff_id
                               where p.job_id = p_job and p.role = 'sales_executive' and s.active order by p.added_at limit 1)
      when 'installation_lead' then private.job_installation_lead(p_job) end,
    private.first_with_role(p_role))
$$;

-- Whether a step belongs on a job: its pay way, its DISCOM, its variant. torrent means a job not on DVVNL
-- (Torrent Power, or a DISCOM not known yet: the steps follow Torrent's process, Agra's city DISCOM, as before);
-- no_survey a job booked before any survey.
create or replace function private.step_fits(j public.jobs, r public.job_step_recipe) returns boolean
language sql stable security definer set search_path = public as $$
  select not (j.variant = any (r.skip_for) or j.segment = any (r.skip_for))
     and case r.applies_to when 'all' then true
                           when 'own_funds' then j.pay_way = 'own_funds'
                           when 'bank_loan' then j.pay_way = 'bank_loan'
                           when 'dvvnl' then j.discom = 'DVVNL'
                           when 'torrent' then j.discom is distinct from 'DVVNL'
                           when 'no_survey' then not exists (select 1 from public.surveys v where v.lead_id = j.lead_id)
                           else false end
$$;

-- ============================================================ 4. helpers: the checklist proof field
-- The document kinds a checklist item may name: the documents table's own list.
create or replace function private.doc_kinds() returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array(select m[1] from regexp_matches(pg_get_constraintdef(c.oid), '''([a-z0-9_]+)''', 'g') m), '{}')
    from pg_constraint c where c.conrelid = 'public.documents'::regclass and c.conname = 'documents_kind_check'
$$;

-- A checklist field: the documents of a file, each ticked present (the DVVNL file, the bank file). It has the
-- keys of every proof field and its items: [{key, label, document_kind}]. Its value is the list of ticked item
-- keys; required means every item ticked.
create or replace function private.proof_checklist(p_key text, p_label text, p_items jsonb, p_required boolean default true)
returns jsonb language sql immutable as $$
  select private.proof_field(p_key, p_label, 'checklist', p_required) || jsonb_build_object('items', p_items)
$$;

-- A proof list from Settings, checked and put in the one shape (as Build 14), with the checklist type: 1 to 40
-- items, each a key (lower case words, once), words and optionally a document kind of the documents list. A
-- locked checklist keeps every item it had. Errors carry the field key as the detail.
create or replace function private.proof_norm(p_proof jsonb, p_old jsonb default '[]') returns jsonb
language plpgsql stable set search_path = public as $$
declare
  e       jsonb;
  o       jsonb;
  it      jsonb;
  k       text;
  t       text;
  ik      text;
  il      text;
  idk     text;
  v_out   jsonb := '[]';
  v_keys  text[] := '{}';
  v_ikeys text[];
  v_lab   text;
  v_req   boolean;
  v_min   int;
  v_unit  text;
  v_opts  jsonb;
  v_pat   text;
  v_items jsonb;
  v_lock  boolean;
  v_kinds text[] := private.doc_kinds();
begin
  if jsonb_typeof(p_proof) is distinct from 'array' then raise exception 'invalid_value' using detail = 'proof'; end if;
  for e in select x from jsonb_array_elements(p_proof) x loop
    if jsonb_typeof(e) <> 'object' then raise exception 'invalid_value' using detail = 'proof'; end if;
    k := e->>'key';
    if k is null or k !~ '^[a-z][a-z0-9_]{0,39}$' or k = 'extra_photos' then
      raise exception 'invalid_value' using detail = coalesce(k, 'proof');
    end if;
    if k = any (v_keys) then raise exception 'invalid_value' using detail = k; end if;
    v_keys := v_keys || k;
    t := e->>'type';
    if t is null or t not in ('photo', 'number', 'text', 'date', 'choice', 'yesno', 'checklist') then
      raise exception 'invalid_value' using detail = k;
    end if;
    v_lab := btrim(coalesce(e->>'label', ''));
    if length(v_lab) not between 1 and 120 then raise exception 'invalid_value' using detail = k; end if;
    if e ? 'required' and jsonb_typeof(e->'required') not in ('boolean', 'null') then raise exception 'invalid_value' using detail = k; end if;
    v_req := coalesce((e->>'required')::boolean, false);
    v_min := null; v_unit := null; v_opts := null; v_pat := null; v_items := null; v_ikeys := '{}';
    if t = 'photo' then
      if e ? 'min' and jsonb_typeof(e->'min') not in ('number', 'null') then raise exception 'invalid_value' using detail = k; end if;
      v_min := coalesce((e->>'min')::numeric, 1);
      if v_min not between 1 and 20 then raise exception 'invalid_value' using detail = k; end if;
    elsif t = 'number' then
      v_unit := nullif(btrim(coalesce(e->>'unit', '')), '');
      if length(v_unit) > 20 then raise exception 'invalid_value' using detail = k; end if;
    elsif t = 'choice' then
      v_opts := e->'options';
      if jsonb_typeof(v_opts) is distinct from 'array' or jsonb_array_length(v_opts) not between 1 and 30
         or exists (select 1 from jsonb_array_elements(v_opts) x where jsonb_typeof(x) <> 'string' or length(btrim(x #>> '{}')) not between 1 and 80)
         or (select count(distinct btrim(x #>> '{}')) from jsonb_array_elements(v_opts) x) <> jsonb_array_length(v_opts) then
        raise exception 'invalid_value' using detail = k;
      end if;
      v_opts := (select jsonb_agg(btrim(x #>> '{}') order by n) from jsonb_array_elements(v_opts) with ordinality a(x, n));
    elsif t = 'text' then
      v_pat := nullif(e->>'pattern', '');
      if v_pat is not null and (length(v_pat) > 200 or not private.regex_ok(v_pat)) then raise exception 'invalid_value' using detail = k; end if;
    elsif t = 'checklist' then
      if jsonb_typeof(e->'items') is distinct from 'array' or jsonb_array_length(e->'items') not between 1 and 40 then
        raise exception 'invalid_value' using detail = k;
      end if;
      v_items := '[]';
      for it in select x from jsonb_array_elements(e->'items') x loop
        if jsonb_typeof(it) <> 'object' then raise exception 'invalid_value' using detail = k; end if;
        ik := it->>'key';
        il := btrim(coalesce(it->>'label', ''));
        idk := nullif(btrim(coalesce(it->>'document_kind', '')), '');
        if ik is null or ik !~ '^[a-z][a-z0-9_]{0,39}$' or ik = any (v_ikeys) or length(il) not between 1 and 120
           or (idk is not null and not (idk = any (v_kinds))) then
          raise exception 'invalid_value' using detail = k;
        end if;
        v_ikeys := v_ikeys || ik;
        v_items := v_items || jsonb_build_array(jsonb_build_object('key', ik, 'label', il, 'document_kind', idk));
      end loop;
    end if;
    o := (select x from jsonb_array_elements(coalesce(p_old, '[]')) x where x->>'key' = k limit 1);
    v_lock := coalesce((o->>'locked')::boolean, false);
    if v_lock and (t <> o->>'type' or (coalesce((o->>'required')::boolean, false) and not v_req)
                   or coalesce(v_min, 0) < coalesce((o->>'min')::int, 0) or v_unit is distinct from (o->>'unit')
                   or v_opts is distinct from (case when jsonb_typeof(o->'options') = 'array' then o->'options' end)
                   or v_pat is distinct from (o->>'pattern')
                   or (t = 'checklist' and exists (select 1 from jsonb_array_elements(coalesce(o->'items', '[]')) x
                                                    where not ((x->>'key') = any (v_ikeys))))) then
      raise exception 'locked_field' using detail = k;
    end if;
    v_out := v_out || jsonb_build_array(private.proof_field(k, v_lab, t, v_req, v_min, v_unit, v_opts, v_pat, v_lock)
                                        || case when t = 'checklist' then jsonb_build_object('items', v_items) else '{}'::jsonb end);
  end loop;
  for o in select x from jsonb_array_elements(coalesce(p_old, '[]')) x loop
    if coalesce((o->>'locked')::boolean, false) and not ((o->>'key') = any (v_keys)) then
      raise exception 'locked_field' using detail = o->>'key';
    end if;
  end loop;
  return v_out;
end $$;

-- The values a Done saves, checked against the step's proof (as Build 14), with the checklist: a list of item
-- keys of that field (another key is invalid_value), kept once each in the checklist's order; required means
-- every item ticked (proof_missing otherwise).
create or replace function private.proof_values(p_key text, p_proof jsonb, p_values jsonb, p_value text, p_proof_path text,
  p_at timestamptz, p_check text) returns jsonb
language plpgsql stable set search_path = public as $$
declare
  f        jsonb;
  k        text;
  t        text;
  v        jsonb;
  v_bad    text;
  v_num    numeric;
  v_date   date;
  v_lock   boolean;
  v_short  boolean;
  v_in     jsonb := case when jsonb_typeof(p_values) = 'object' then p_values else '{}'::jsonb end;
  v_out    jsonb := '{}';
  v_vkey   text := private.proof_main(p_proof, 'value');
  v_pkey   text := private.proof_main(p_proof, 'photo');
  v_photos boolean := not exists (select 1 from jsonb_array_elements(p_proof) e
                                   where coalesce((e->>'locked')::boolean, false) and e->>'type' <> 'photo');
begin
  if nullif(btrim(p_value), '') is not null and v_vkey is not null
     and coalesce(jsonb_typeof(v_in->v_vkey), 'null') = 'null' then
    v_in := v_in || jsonb_build_object(v_vkey, btrim(p_value));
  end if;
  if nullif(btrim(p_proof_path), '') is not null and v_pkey is not null
     and coalesce(jsonb_typeof(v_in->v_pkey), 'null') = 'null' then
    v_in := v_in || jsonb_build_object(v_pkey, jsonb_build_array(jsonb_build_object('path', btrim(p_proof_path), 'at', p_at)));
  end if;
  for f in select e from jsonb_array_elements(p_proof) e loop
    k := f->>'key';
    t := f->>'type';
    v_lock := coalesce((f->>'locked')::boolean, false);
    v := v_in->k;
    -- empty is missing: JSON null, blank text, an empty list
    if v is not null and (jsonb_typeof(v) = 'null' or (jsonb_typeof(v) = 'string' and btrim(v #>> '{}') = '')
                          or (jsonb_typeof(v) = 'array' and jsonb_array_length(v) = 0)) then
      v := null;
    end if;
    v_bad := null;
    if v is not null then
      if t = 'photo' then
        if private.photo_list(v) is null then v_bad := 'invalid'; else v := private.photo_list(v); end if;
      elsif t = 'number' then
        if jsonb_typeof(v) not in ('number', 'string') then
          v_bad := 'invalid';
        else
          begin
            v_num := (v #>> '{}')::numeric;
            v := to_jsonb(v_num);
          exception when others then
            v_bad := 'invalid';
          end;
        end if;
      elsif t = 'text' then
        if jsonb_typeof(v) not in ('string', 'number') or length(btrim(v #>> '{}')) > 500 then
          v_bad := 'invalid';
        else
          v := to_jsonb(btrim(v #>> '{}'));
          if f->>'pattern' is not null and (v #>> '{}') !~ (f->>'pattern') then v_bad := 'pattern'; end if;
        end if;
      elsif t = 'date' then
        if jsonb_typeof(v) <> 'string' or (v #>> '{}') !~ '^\d{4}-\d{2}-\d{2}$' then
          v_bad := 'invalid';
        else
          begin
            v_date := (v #>> '{}')::date;
            v := to_jsonb(v_date::text);
          exception when others then
            v_bad := 'invalid';
          end;
        end if;
      elsif t = 'choice' then
        if jsonb_typeof(v) <> 'string' or not (coalesce(f->'options', '[]') ? btrim(v #>> '{}')) then
          v_bad := 'invalid';
        else
          v := to_jsonb(btrim(v #>> '{}'));
        end if;
      elsif t = 'yesno' then
        if jsonb_typeof(v) <> 'boolean' then v_bad := 'invalid'; end if;
      elsif t = 'checklist' then
        if jsonb_typeof(v) <> 'array'
           or exists (select 1 from jsonb_array_elements(v) x
                       where jsonb_typeof(x) <> 'string'
                          or not exists (select 1 from jsonb_array_elements(coalesce(f->'items', '[]')) i where i->>'key' = btrim(x #>> '{}'))) then
          v_bad := 'invalid';
        else
          v := (select coalesce(jsonb_agg(i->>'key' order by n), '[]')
                  from jsonb_array_elements(coalesce(f->'items', '[]')) with ordinality a(i, n)
                 where exists (select 1 from jsonb_array_elements(v) x where btrim(x #>> '{}') = i->>'key'));
        end if;
      end if;
    end if;
    v_short := t = 'checklist' and v is not null and v_bad is null
               and jsonb_array_length(v) < jsonb_array_length(coalesce(f->'items', '[]'));
    if p_check = 'full' then
      if v_bad = 'pattern' then
        raise exception '%', case when p_key = 'dcr_number' then 'dcr_number_invalid' else 'invalid_value' end
          using detail = k, hint = f->>'label';
      elsif v_bad is not null then
        raise exception 'invalid_value' using detail = k, hint = f->>'label';
      elsif v is null and coalesce((f->>'required')::boolean, false) then
        raise exception 'proof_missing' using detail = k, hint = f->>'label';
      elsif t = 'photo' and v is not null and coalesce((f->>'required')::boolean, false)
            and jsonb_array_length(v) < coalesce((f->>'min')::int, 1) then
        raise exception 'proof_missing' using detail = k, hint = f->>'label';
      elsif v_short and coalesce((f->>'required')::boolean, false) then
        raise exception 'proof_missing' using detail = k, hint = f->>'label';
      end if;
    elsif p_check = 'locked' and v_lock then
      if f->>'pattern' is not null and (v is null or v_bad = 'pattern') then
        raise exception '%', case when p_key = 'dcr_number' then 'dcr_number_invalid' else 'value_required' end;
      elsif v is null or v_bad is not null or v_short
            or (t = 'photo' and jsonb_array_length(v) < coalesce((f->>'min')::int, 1)) then
        raise exception '%', case when v_photos then 'proof_required' else 'value_required' end;
      end if;
    end if;
    if v is not null and v_bad is null then v_out := v_out || jsonb_build_object(k, v); end if;
  end loop;
  v := v_in->'extra_photos';
  if v is not null and jsonb_typeof(v) <> 'null' and not (jsonb_typeof(v) = 'array' and jsonb_array_length(v) = 0) then
    v := private.photo_list(v);
    if v is null then
      if p_check = 'full' then raise exception 'invalid_value' using detail = 'extra_photos'; end if;
    else
      v_out := v_out || jsonb_build_object('extra_photos', v);
    end if;
  end if;
  return v_out;
end $$;

-- ============================================================ 5. helpers: places, waits, what to carry
-- Where an outside task happens, as the Outside work list groups it: a DISCOM step at the office of the job's
-- own DISCOM (a recipe place of torrent_office or dvvnl_office reads as the DISCOM office), a bank step at
-- the job's bank and branch (bank:<bank>|<branch>), and the two portals.
create or replace function private.place_key(p_job uuid, p_place text) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p_place in ('torrent_office', 'dvvnl_office') then
      case (select j.discom from public.jobs j where j.id = p_job) when 'DVVNL' then 'dvvnl_office' else 'torrent_office' end
    when p_place = 'bank' then
      'bank:' || coalesce((select nullif(btrim(l.bank), '') from public.loans l where l.job_id = p_job), '') || '|'
              || coalesce((select nullif(btrim(l.branch), '') from public.loans l where l.job_id = p_job), '')
    else p_place end
$$;

create or replace function private.place_name(p_key text) returns text
language sql immutable as $$
  select case
    when p_key = 'torrent_office' then 'Torrent office'
    when p_key = 'dvvnl_office' then 'DVVNL office'
    when p_key = 'pm_portal' then 'PM Surya Ghar portal'
    when p_key = 'jansamarth' then 'JanSamarth portal'
    when p_key like 'bank:%' then coalesce(nullif(concat_ws(', ', nullif(split_part(substr(p_key, 6), '|', 1), ''),
                                                            nullif(split_part(substr(p_key, 6), '|', 2), '')), ''), 'Bank')
    else p_key end
$$;

-- Who a wait is on, in words: the job's DISCOM, the bank and branch with the officer where known, a portal.
create or replace function private.wait_on_words(p_job uuid, p_place text) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p_place in ('torrent_office', 'dvvnl_office') then
      case (select j.discom from public.jobs j where j.id = p_job) when 'DVVNL' then 'DVVNL' else 'Torrent Power' end
    when p_place = 'bank' then
      coalesce((select coalesce(nullif(concat_ws(', ', nullif(btrim(l.bank), ''), nullif(btrim(l.branch), '')), ''), 'The bank')
                       || coalesce(' (' || nullif(concat_ws(', ', nullif(btrim(l.officer_name), ''), nullif(btrim(l.officer_phone), '')), '')
                                   || ')', '')
                  from public.loans l where l.job_id = p_job), 'The bank')
    when p_place = 'pm_portal' then 'PM Surya Ghar portal'
    when p_place = 'jansamarth' then 'JanSamarth portal' end
$$;

-- What to carry for an outside task (the trip's carry list joins them).
create or replace function private.step_carry(p_key text, p_job uuid) returns text
language sql stable security definer set search_path = public as $$
  select case p_key
    when 'name_correction' then 'The application and the fee'
    when 'load_enhancement' then 'The application and the fee'
    when 'agreement_stamped' then 'The agreement'
    when 'estimate_paid' then 'Money for the estimate'
    when 'net_meter' then 'The estimate receipt'
    when 'jcr_submitted' then 'The JCR'
    when 'dvvnl_file_signed' then 'The DVVNL file'
    when 'dvvnl_file_submitted' then 'The DVVNL file signed by the JE'
    when 'bank_file_submitted' then 'The bank file'
    when 'wcr_bank' then 'The WCR file'
    when 'discom_feasibility' then 'Application ' || (select j.portal_app_no from public.jobs j where j.id = p_job)
    when 'torrent_survey' then 'Application ' || (select j.portal_app_no from public.jobs j where j.id = p_job) end
$$;

-- The words of an issue's source and type, of a reason to give a task.
create or replace function private.issue_source_words(p text) returns text
language sql immutable as $$
  select case p when 'bank' then 'Bank query' when 'discom' then 'DISCOM objection' when 'portal' then 'Portal rejection'
                when 'customer' then 'Customer' when 'ours' then 'Our own mistake' else p end
$$;

create or replace function private.issue_type_words(p text) returns text
language sql immutable as $$
  select case p when 'document_missing' then 'Document missing' when 'document_wrong' then 'Document wrong'
                when 'eligibility' then 'Eligibility or CIBIL' when 'co_applicant' then 'Co-applicant needed'
                when 'lower_amount' then 'Lower amount sanctioned' when 'connection_dues' then 'Dues on the connection'
                when 'other' then 'Other' else p end
$$;

create or replace function private.give_reason_words(p text) returns text
language sql immutable as $$
  select case p when 'going_there' then 'already going there' when 'free_today' then 'free today'
                when 'away' then 'the usual person is away' when 'busy' then 'the usual person is busy'
                when 'knows_officer' then 'knows the officer' when 'other' then 'other reason' end
$$;

-- ============================================================ 6. helpers: when a step starts, its task, its wait
-- The first step this one waits for that is still to do on the job (its key), else null: a step starts once
-- every step in its after_keys is done, skipped or not on the job.
create or replace function private.step_waits_for(p_step uuid) returns text
language sql stable security definer set search_path = public as $$
  select o.recipe_key
    from public.job_steps s
    join public.job_step_recipe r on r.key = s.recipe_key
    cross join lateral unnest(r.after_keys) with ordinality a(key, n)
    join public.job_steps o on o.job_id = s.job_id and o.recipe_key = a.key and o.status = 'todo'
   where s.id = p_step
   order by a.n limit 1
$$;

-- An open issue holds the step (note 42).
create or replace function private.step_held(p_step uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.issues i where i.step_id = p_step and i.status = 'open' and i.holds_step)
$$;

-- One step starts, when it can: to do, the job at its stage (or its start), nothing it waits for still to do,
-- no issue holding it, and no task open for it. A Check step's wait starts (who we wait on, since now, the
-- first check after its wait_days, a wait line) and its task is a check on the next check date at the
-- follow-up time; a Do or Ask step's task is due in its days. Returns what it made, for Undo: {task,
-- notification, step (the step's old fields), line}, or null.
create or replace function private.step_start(p_by uuid, p_at timestamptz, p_step uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  s       record;
  v_old   jsonb;
  v_days  int;
  v_check date;
  v_due   timestamptz;
  v_kind  text;
  v_task  uuid;
  v_line  bigint;
  v_wait  text;
begin
  select st.*, r.due_days as r_due, r.wait_days as r_wait, r.start_stage as r_start, r.place as r_place,
         j.job_no, j.stage as job_stage, j.state as job_state, c.name as customer
    into s
    from public.job_steps st
    join public.job_step_recipe r on r.key = st.recipe_key
    join public.jobs j on j.id = st.job_id
    join public.customers c on c.id = j.customer_id
   where st.id = p_step;
  if not found or s.status <> 'todo' or s.job_state = 'cancelled'
     or not private.step_reached(s.job_stage, s.stage, s.r_start)
     or private.step_waits_for(s.id) is not null or private.step_held(s.id)
     or exists (select 1 from public.tasks t where t.ref_table = 'job_steps' and t.ref_id = s.id and t.status = 'open') then
    return null;
  end if;
  if s.kind = 'check' then
    if s.wait_since is null then
      v_days := coalesce(s.r_wait, s.r_due);
      v_check := private.local_day(p_at) + v_days;
      v_wait := private.wait_on_words(s.job_id, s.r_place);
      v_old := jsonb_build_object('id', s.id, 'status', s.status, 'value', s.value, 'note', s.note, 'proof_path', s.proof_path,
                 'values', s."values", 'done_by', s.done_by, 'done_at', s.done_at, 'waiting_on', s.waiting_on,
                 'wait_since', s.wait_since, 'wait_days', s.wait_days, 'next_check_on', s.next_check_on);
      update public.job_steps set wait_since = p_at, wait_days = v_days, next_check_on = v_check, waiting_on = v_wait where id = s.id;
      v_line := private.log_event(p_by, p_at, 'wait', s.title || ': waiting' || coalesce(' on ' || v_wait, '') || ', first check '
                  || to_char(v_check, 'Dy FMDD Mon'), p_job => s.job_id, p_ref_table => 'job_steps', p_ref_id => s.id,
                  p_detail => jsonb_build_object('step_id', s.id, 'recipe_key', s.recipe_key, 'answer', 'started',
                                                 'waiting_on', v_wait, 'next_on', v_check, 'wait_days', v_days));
    else
      v_check := coalesce(s.next_check_on, private.local_day(p_at));
    end if;
    v_due := greatest(private.local_at(v_check, coalesce((private.crm()->>'follow_up_time')::time, '11:00')), p_at);
    v_kind := 'check';
  else
    v_due := private.step_due(s.kind, s.r_due, p_at);
    v_kind := 'job_step';
  end if;
  if s.owner_id is not null then
    v_task := private.task_new(p_by, p_at, v_kind, s.title || ': ' || s.job_no || ', ' || s.customer, v_due, s.owner_id,
                p_job => s.job_id, p_reason => private.stage_label('job', s.stage), p_ref_table => 'job_steps', p_ref_id => s.id);
  end if;
  if v_task is null and v_line is null then return null; end if;
  return jsonb_build_object('task', v_task,
           'notification', (select n.id from public.notifications n where n.ref_table = 'tasks' and n.ref_id = v_task limit 1),
           'step', v_old, 'line', v_line);
end $$;

-- Every step of a job that can start now starts (private.step_start), in the job's order. Returns what was
-- made: {made_tasks, notifications, steps, timeline}, the shape of a Done's effects.
create or replace function private.steps_start(p_by uuid, p_at timestamptz, p_job uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  x       record;
  v       jsonb;
  v_made  jsonb := '[]';
  v_notes jsonb := '[]';
  v_steps jsonb := '[]';
  v_lines jsonb := '[]';
begin
  for x in select st.id from public.job_steps st join public.jobs j on j.id = st.job_id
            where st.job_id = p_job and st.status = 'todo' and j.state <> 'cancelled'
            order by private.stage_pos('job', st.stage), st.position, st.id loop
    v := private.step_start(p_by, p_at, x.id);
    continue when v is null;
    if jsonb_typeof(v->'task') = 'string' then v_made := v_made || jsonb_build_array(v->'task'); end if;
    if jsonb_typeof(v->'notification') = 'string' then v_notes := v_notes || jsonb_build_array(v->'notification'); end if;
    if jsonb_typeof(v->'step') = 'object' then v_steps := v_steps || jsonb_build_array(v->'step'); end if;
    if jsonb_typeof(v->'line') = 'number' then v_lines := v_lines || jsonb_build_array(v->'line'); end if;
  end loop;
  return jsonb_build_object('made_tasks', v_made, 'notifications', v_notes, 'steps', v_steps, 'timeline', v_lines);
end $$;

-- The task of one step to do, when it can start (kept for the callers of Build 14).
create or replace function private.step_task(p_by uuid, p_at timestamptz, p_step uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform private.step_start(p_by, p_at, p_step);
end $$;

-- The tasks of a job's steps that can start: at Won, at each new stage, after a change.
create or replace function private.stage_tasks(p_by uuid, p_at timestamptz, p_job uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform private.steps_start(p_by, p_at, p_job);
end $$;

-- A step that waits again (a correction added to the job by hand, a step moved to a later stage) has its open
-- task closed, "Waits for <step>", until it starts again. Returns how many.
create or replace function private.steps_hold(p_by uuid, p_at timestamptz, p_job uuid) returns int
language plpgsql security definer set search_path = public as $$
declare
  x      record;
  n      int := 0;
  v_wait text;
begin
  for x in select st.id, st.stage, r.start_stage, j.stage as job_stage, t.id as task_id
             from public.job_steps st
             join public.job_step_recipe r on r.key = st.recipe_key
             join public.jobs j on j.id = st.job_id
             join public.tasks t on t.ref_table = 'job_steps' and t.ref_id = st.id and t.status = 'open'
            where st.job_id = p_job and st.status = 'todo' loop
    v_wait := private.step_waits_for(x.id);
    if v_wait is not null or not private.step_reached(x.job_stage, x.stage, x.start_stage) then
      update public.tasks set status = 'cancelled', done_by = p_by, done_at = p_at,
             outcome = coalesce('Waits for ' || (select o.title from public.job_steps o where o.job_id = p_job and o.recipe_key = v_wait),
                                'Waits for its stage')
       where id = x.task_id;
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

-- ============================================================ 7. the steps: Done, Undo, Skip, Add, done by the database
-- Done (as Build 14), with:
--   * an open issue holding the step: issue_open;
--   * the recipe's order: a step that waits for another is refused with step_not_now (detail: the step it waits
--     for, hint: its words), checked after the proof so a Build 13 phone hears what its value lacks first;
--   * the handover waits for the customer's dues up to Solar ON (the last 15% on own funds, the margin money on
--     a loan; never the bank's money): payment_due (payment_not_verified on a Build 13 phone);
--   * what the Done starts: the steps that waited for it get their tasks, and their waits start;
--   * the loan track follows the bank steps (the JanSamarth application, the bank file at the bank, the WCR
--     file at the bank), for the phones that still read it.
-- Undo takes all of it back: the tasks it made with their pushes, the waits it started, its lines, the loan track.
create or replace function private.job_step_done(p_by uuid, p_at timestamptz, p_step uuid, p_value text default null,
  p_note text default null, p_proof_path text default null, p_values jsonb default null) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s        public.job_steps%rowtype;
  v_was    public.job_steps%rowtype;
  j        public.jobs%rowtype;
  l        public.loans%rowtype;
  v_start  text;
  v_full   boolean := p_values is not null;
  v_vals   jsonb;
  v_val    text;
  v_path   text;
  v_wait   text;
  v_tol    numeric := coalesce((private.ops()->>'capacity_tolerance_percent')::numeric, 10);
  v_day    date := private.local_day(p_at);
  v_set    jsonb;
  v_jobfx  jsonb := '{}';
  v_tasks  jsonb;
  v_people jsonb;
  v_line   bigint;
  v_fx     jsonb;
  v_loan   jsonb;
  v_lline  bigint;
  v_next   text;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, s.job_id);
  v_start := (select start_stage from public.job_step_recipe where key = s.recipe_key);
  perform private.need(s.status = 'todo', 'step_not_open');
  perform private.need(not (v_full and private.ledger_step(s.recipe_key)), 'done_by_ledger');   -- nobody ticks a payment step
  perform private.need(private.step_reached(j.stage, s.stage, v_start), 'step_not_now');
  perform private.need(s.owner_id = p_by or private.can(p_by, 'jobs.all')
                       or exists (select 1 from public.tasks t join public.task_helpers h on h.task_id = t.id
                                   where t.ref_id = s.id and h.staff_id = p_by), 'not_allowed');
  perform private.need(not private.step_held(s.id), 'issue_open');   -- on hold while an issue is open (note 42)
  if private.ledger_step(s.recipe_key) then   -- a Build 13 phone, as before
    perform private.need(private.dues_clear(j.id, s.stage), 'payment_not_verified');
  end if;
  v_vals := private.proof_values(s.recipe_key, s.proof, p_values, p_value, p_proof_path, p_at, case when v_full then 'full' else 'locked' end);
  v_val := coalesce(v_vals->>private.proof_main(s.proof, 'value'), nullif(btrim(p_value), ''));
  v_path := coalesce(v_vals->private.proof_main(s.proof, 'photo')->0->>'path', nullif(btrim(p_proof_path), ''));
  -- the recipe's order
  v_wait := private.step_waits_for(s.id);
  if v_wait is not null then
    raise exception 'step_not_now' using detail = v_wait,
      hint = (select o.title from public.job_steps o where o.job_id = j.id and o.recipe_key = v_wait);
  end if;
  case s.recipe_key
    when 'portal_upload' then
      perform private.need(exists (select 1 from public.job_steps where job_id = j.id and recipe_key = 'agreement_approved'
                                    and status = 'done'), 'locked');
    when 'install' then
      perform private.need(j.system_kw is null
                           or abs((v_vals->>'installed_kw')::numeric - j.system_kw) <= j.system_kw * v_tol / 100, 'capacity_mismatch');
    when 'install_approve' then perform private.need(private.has_role(p_by, array['owner', 'manager']), 'not_allowed');
    when 'loan_sanctioned' then
      perform private.need(exists (select 1 from public.loans where job_id = j.id
                                    and step in ('wcr_bank_visit', 'bank_payments', 'done')), 'loan_not_sanctioned');
    when 'dispatch' then
      perform private.need(private.dues_clear(j.id, 'payment'), case when v_full then 'payment_due' else 'payment_not_verified' end);
    when 'handover' then
      perform private.need(private.dues_clear(j.id, 'solar_on'), case when v_full then 'payment_due' else 'payment_not_verified' end);
    else null;
  end case;
  -- the job's own fields this step records, with their old values for Undo
  v_set := case s.recipe_key
    when 'portal_register' then jsonb_build_object('portal_app_no', v_vals->>'application_no', 'portal_registered_on', v_day)
    when 'discom_feasibility' then jsonb_build_object('discom_approved_on', v_day)
    when 'dcr_number' then jsonb_build_object('dcr_cert_no', v_vals->>'dcr_no')
    when 'install' then jsonb_build_object('installed_kw', (v_vals->>'installed_kw')::numeric)
    when 'net_meter' then jsonb_build_object('net_meter_no', v_vals->>'meter_no')
    when 'switch_on' then jsonb_build_object('solar_on_at', p_at)
    when 'handover' then jsonb_build_object('handover_at', p_at)
    when 'central_subsidy' then jsonb_build_object('central_subsidy_on', v_day)
    when 'state_subsidy' then jsonb_build_object('state_subsidy_on', v_day)
    else '{}'::jsonb end;
  if v_set <> '{}' then
    select jsonb_object_agg(k, to_jsonb(j) -> k) into v_jobfx from jsonb_object_keys(v_set) k;
    execute format('update public.jobs x set %s from jsonb_populate_record(null::public.jobs, $1) r where x.id = $2',
                   (select string_agg(format('%I = r.%I', k, k), ', ') from jsonb_object_keys(v_set) k))
      using v_set, j.id;
  end if;
  -- its task (a check step's check task too)
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'status', t.status, 'outcome', t.outcome, 'done_by', t.done_by,
                                               'done_at', t.done_at)), '[]')
    into v_tasks from public.tasks t where t.ref_id = s.id and t.status = 'open';
  update public.tasks set status = 'done', outcome = coalesce(v_val, nullif(btrim(p_note), ''), 'Done'), done_by = p_by, done_at = p_at
   where ref_id = s.id and status = 'open';
  -- people on the job: who did what (the one who installs is the installation lead when the job has none picked)
  with added as (
    insert into public.job_people (job_id, staff_id, role, added_by, added_at)
    select j.id, p_by, x.role, p_by, p_at
      from (values ('scan_documents', 'documents'), ('install', 'installation_lead'), ('install_check', 'checker'),
                   ('install_approve', 'approver'), ('dvvnl_file', 'discom'), ('estimate_paid', 'discom'), ('net_meter', 'discom'),
                   ('name_correction', 'discom'), ('load_enhancement', 'discom'), ('closure', 'closer'),
                   ('torrent_survey', 'discom'), ('dvvnl_file_signed', 'discom'), ('dvvnl_file_submitted', 'discom'),
                   ('jcr_submitted', 'discom'), ('bank_file_submitted', 'bank'), ('loan_sanctioned', 'bank'),
                   ('wcr_bank', 'bank')) as x(key, role)
     where x.key = s.recipe_key
       and not (x.role = 'installation_lead' and exists (select 1 from public.job_people p where p.job_id = j.id and p.role = 'installation_lead'))
    on conflict do nothing
    returning staff_id, role)
  select coalesce(jsonb_agg(jsonb_build_object('staff_id', staff_id, 'role', role)), '[]') into v_people from added;
  v_was := s;
  update public.job_steps set status = 'done', value = v_val, note = nullif(btrim(p_note), ''), proof_path = v_path, "values" = v_vals,
         done_by = p_by, done_at = p_at
   where id = s.id returning * into s;
  v_line := private.step_line(p_by, p_at, s, 'done', s.title || ': done by ' || private.staff_name(p_by), p_note, v_vals);
  -- what this Done starts: the steps that waited for it
  v_fx := private.steps_start(p_by, p_at, j.id);
  -- the loan track follows the bank steps
  if s.recipe_key in ('jansamarth_apply', 'bank_file_submitted', 'wcr_bank') then
    select * into l from public.loans where job_id = j.id for update;
    if found then
      v_next := case
        when s.recipe_key = 'jansamarth_apply' and l.step = 'jan_samarth' then 'branch_visit'
        when s.recipe_key = 'bank_file_submitted' and l.step in ('jan_samarth', 'branch_visit') then 'sanction'
        when s.recipe_key = 'wcr_bank' and l.step = 'wcr_bank_visit' then 'bank_payments' end;
      if v_next is not null then
        v_loan := jsonb_build_object('step', l.step, 'next_check_on', l.next_check_on, 'wcr_sent_on', l.wcr_sent_on,
                    'bank_visit_asked_on', l.bank_visit_asked_on, 'sanctioned_on', l.sanctioned_on,
                    'bank_checked_on', l.bank_checked_on, 'updated_by', l.updated_by, 'updated_at', l.updated_at);
        update public.loans set step = v_next, updated_by = p_by, updated_at = p_at,
               wcr_sent_on = case when v_next = 'bank_payments' then coalesce(wcr_sent_on, v_day) else wcr_sent_on end,
               bank_visit_asked_on = case when v_next = 'bank_payments' then coalesce(bank_visit_asked_on, v_day) else bank_visit_asked_on end,
               next_check_on = case when v_next = 'bank_payments' then v_day + 3 else next_check_on end
         where job_id = j.id;
        v_lline := private.log_event(p_by, p_at, 'loan', 'Loan: ' || private.stage_label('loan', v_next) || ', after "' || s.title
                     || '" by ' || private.staff_name(p_by), p_job => j.id, p_detail => jsonb_build_object('from', l.step, 'to', v_next));
      end if;
    end if;
  end if;
  update public.job_steps set undo_until = p_at + interval '30 seconds', done_effects = jsonb_build_object(
           'mark', (select n from private.job_marks where job_id = j.id),
           'job', v_jobfx,
           'step', jsonb_build_object('status', v_was.status, 'value', v_was.value, 'note', v_was.note, 'proof_path', v_was.proof_path,
                                      'values', v_was."values", 'done_by', v_was.done_by, 'done_at', v_was.done_at),
           'tasks', v_tasks, 'made_tasks', v_fx->'made_tasks', 'notifications', v_fx->'notifications',
           'timeline', jsonb_build_array(v_line) || (v_fx->'timeline')
                       || case when v_lline is not null then jsonb_build_array(v_lline) else '[]'::jsonb end,
           'job_people', v_people, 'steps', v_fx->'steps', 'loan', v_loan)
   where id = s.id returning * into s;
  return s;
end $$;

-- Undo (as Build 14), also taking back what the Done started: the tasks of the steps that waited for it (and
-- their pushes), the waits it started (each such step's wait fields as they were), its lines, the loan track.
create or replace function private.job_step_undo(p_by uuid, p_at timestamptz, p_step uuid) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s  public.job_steps%rowtype;
  j  public.jobs%rowtype;
  fx jsonb;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, s.job_id);
  fx := s.done_effects;
  perform private.need(s.status = 'done' and fx is not null and s.undo_until is not null, 'undo_expired');
  perform private.need(s.done_by = p_by, 'not_allowed');
  perform private.need(p_at <= s.undo_until, 'undo_expired');
  perform private.need((select n from private.job_marks where job_id = j.id) is not distinct from (fx->>'mark')::bigint, 'undo_blocked');
  if coalesce(fx->'job', '{}') <> '{}' then
    execute format('update public.jobs x set %s from jsonb_populate_record(null::public.jobs, $1) r where x.id = $2',
                   (select string_agg(format('%I = r.%I', k, k), ', ') from jsonb_object_keys(fx->'job') k))
      using fx->'job', j.id;
  end if;
  update public.tasks t set status = o.status, outcome = o.outcome, done_by = o.done_by, done_at = o.done_at
    from jsonb_to_recordset(coalesce(fx->'tasks', '[]')) as o(id uuid, status text, outcome text, done_by uuid, done_at timestamptz)
   where t.id = o.id;
  delete from public.notifications where id in (select x::uuid from jsonb_array_elements_text(coalesce(fx->'notifications', '[]')) x);
  delete from public.tasks where id in (select x::uuid from jsonb_array_elements_text(coalesce(fx->'made_tasks', '[]')) x);
  delete from public.timeline where id in (select x::bigint from jsonb_array_elements_text(coalesce(fx->'timeline', '[]')) x);
  delete from public.job_people p using jsonb_to_recordset(coalesce(fx->'job_people', '[]')) as o(staff_id uuid, role text)
   where p.job_id = j.id and p.staff_id = o.staff_id and p.role = o.role;
  if jsonb_typeof(fx->'loan') = 'object' then
    update public.loans x set step = fx->'loan'->>'step', next_check_on = (fx->'loan'->>'next_check_on')::date,
           wcr_sent_on = (fx->'loan'->>'wcr_sent_on')::date, bank_visit_asked_on = (fx->'loan'->>'bank_visit_asked_on')::date,
           sanctioned_on = (fx->'loan'->>'sanctioned_on')::date, bank_checked_on = (fx->'loan'->>'bank_checked_on')::date,
           updated_by = (fx->'loan'->>'updated_by')::uuid, updated_at = (fx->'loan'->>'updated_at')::timestamptz
     where x.job_id = j.id;
  end if;
  update public.job_steps st set status = o.status, value = o.value, note = o.note, proof_path = o.proof_path,
         "values" = coalesce(o."values", '{}'), done_by = o.done_by, done_at = o.done_at, waiting_on = o.waiting_on,
         wait_since = o.wait_since, wait_days = o.wait_days, next_check_on = o.next_check_on, undo_until = null, done_effects = null
    from jsonb_to_recordset(coalesce(fx->'steps', '[]'))
         as o(id uuid, status text, value text, note text, proof_path text, "values" jsonb, done_by uuid, done_at timestamptz,
              waiting_on text, wait_since timestamptz, wait_days int, next_check_on date)
   where st.id = o.id;
  update public.job_steps set status = fx->'step'->>'status', value = fx->'step'->>'value', note = fx->'step'->>'note',
         proof_path = fx->'step'->>'proof_path', "values" = coalesce(fx->'step'->'values', '{}'),
         done_by = (fx->'step'->>'done_by')::uuid, done_at = (fx->'step'->>'done_at')::timestamptz,
         undo_until = null, done_effects = null
   where id = s.id returning * into s;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'step.undone', 'job_steps', s.id, jsonb_build_object('job', j.job_no, 'step', s.recipe_key));
  return s;
end $$;

-- Skipped by the office (as before); what waited for the step starts.
create or replace function private.job_step_skip(p_by uuid, p_at timestamptz, p_step uuid, p_reason text) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare s public.job_steps%rowtype;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, s.job_id);
  perform private.need(s.status = 'todo', 'step_not_open');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.job_steps set status = 'skipped', note = btrim(p_reason), done_by = p_by, done_at = p_at, undo_until = null,
         done_effects = null
   where id = s.id returning * into s;
  perform private.tasks_cancel(p_by, p_at, 'Step skipped', p_ref_id => s.id);
  perform private.step_line(p_by, p_at, s, 'skipped', s.title || ': skipped by ' || private.staff_name(p_by), p_reason, '{}', p_reason);
  perform private.steps_start(p_by, p_at, s.job_id);
  return s;
end $$;

-- Add a conditional step by hand (as before). The steps that wait for it (the agreement waits for the
-- corrections) have their open tasks closed until it is done; its own task comes once it can start.
create or replace function private.job_step_add(p_by uuid, p_at timestamptz, p_job uuid, p_key text, p_reason text) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  j public.jobs%rowtype := private.job_for_work(p_by, p_job);
  r public.job_step_recipe%rowtype;
  s public.job_steps%rowtype;
begin
  select * into r from public.job_step_recipe where key = p_key;
  if not found then raise exception 'not_found'; end if;
  perform private.need(r.condition is not null and r.applies_to <> 'off', 'invalid_value');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(private.can(p_by, 'jobs.all') or private.on_job_as(p_by, j.id, 'sales_executive')
                       or private.has_role(p_by, array[r.role_key]) or r.staff_id = p_by, 'not_allowed');
  perform private.need(not exists (select 1 from public.job_steps where job_id = j.id and recipe_key = r.key), 'already_on_job');
  insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, proof)
  values (j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id), r.proof)
  returning * into s;
  perform private.steps_hold(p_by, p_at, j.id);
  perform private.step_task(p_by, p_at, s.id);
  perform private.step_line(p_by, p_at, s, 'added', s.title || ': added by ' || private.staff_name(p_by), p_reason, '{}', p_reason);
  return s;
end $$;

-- A step done without its own tap, because what it waits for is complete (the documents checklist, the loan
-- track moved by hand); what waited for it starts.
create or replace function private.step_auto_done(p_by uuid, p_at timestamptz, p_job uuid, p_key text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare s public.job_steps%rowtype;
begin
  update public.job_steps set status = 'done', note = p_note, done_by = p_by, done_at = p_at
   where job_id = p_job and recipe_key = p_key and status = 'todo' returning * into s;
  if s.id is not null then
    update public.tasks set status = 'done', outcome = p_note, done_by = p_by, done_at = p_at where ref_id = s.id and status = 'open';
    perform private.step_line(p_by, p_at, s, 'done', p_note, null, '{}', p_note);
    perform private.steps_start(p_by, p_at, p_job);
  end if;
end $$;

-- After any change to the job's money (as Build 14). When the ledger does or reopens a milestone, the steps
-- that wait for it follow: the handover's task comes once the last 15% is clear, and goes while it is not.
create or replace function private.ledger_refresh(p_by uuid, p_at timestamptz, p_job uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_counted text[] := array['collected', 'verified', 'cleared'];
  v_ok      text[] := array['verified', 'cleared'];
  v_pending text[] := array['collected', 'verified', 'cleared', 'with_executive', 'at_office', 'deposited'];
  v_paid    jsonb;
  v_ver     jsonb;
  v_pend    jsonb;
  v_moved   boolean := false;
  j         public.jobs%rowtype;
  s         public.job_steps%rowtype;
begin
  select * into j from public.jobs where id = p_job;
  if not found then return; end if;
  select coalesce(jsonb_object_agg(a.step_id, a.amount), '{}') into v_paid
    from (select * from private.allocate(p_job, false, v_counted) union all select * from private.allocate(p_job, true, v_counted)) a
   where a.step_id is not null;
  select coalesce(jsonb_object_agg(a.step_id, a.amount), '{}') into v_ver
    from (select * from private.allocate(p_job, false, v_ok) union all select * from private.allocate(p_job, true, v_ok)) a
   where a.step_id is not null;
  select coalesce(jsonb_object_agg(a.step_id, a.amount), '{}') into v_pend
    from (select * from private.allocate(p_job, false, v_pending) union all select * from private.allocate(p_job, true, v_pending)) a
   where a.step_id is not null;
  update public.payment_steps ps set
    amount_paid = coalesce((v_paid->>ps.id::text)::numeric, 0),
    amount_verified = coalesce((v_ver->>ps.id::text)::numeric, 0),
    status = case
      when coalesce((v_ver->>ps.id::text)::numeric, 0) >= ps.amount_due then 'verified'
      when coalesce((v_paid->>ps.id::text)::numeric, 0) >= ps.amount_due then 'collected'
      when coalesce((v_pend->>ps.id::text)::numeric, 0) >= ps.amount_due then 'cheque_clearing'
      when ps.on_hold then 'on_hold'
      when not ps.is_due then 'not_due'
      when ps.promised_reason is not null and ps.collect_at is not null then 'promised'
      when ps.collect_at is not null then 'collection_set'
      else 'due' end
   where ps.job_id = p_job;
  update public.tasks t set status = 'done', outcome = 'Paid', done_by = p_by, done_at = p_at
    from public.payment_steps ps
   where t.ref_table = 'payment_steps' and t.ref_id = ps.id and t.kind = 'collection' and t.status = 'open'
     and ps.job_id = p_job and ps.amount_paid >= ps.amount_due;
  if j.state = 'cancelled' then return; end if;
  for s in select * from public.job_steps where job_id = p_job and private.ledger_step(recipe_key) and status in ('todo', 'done')
              order by position for update loop
    if s.status = 'todo' and private.dues_clear(p_job, s.stage) then
      update public.job_steps set status = 'done', note = 'The dues are clear', done_by = p_by, done_at = p_at,
             undo_until = null, done_effects = null
       where id = s.id returning * into s;
      update public.tasks set status = 'done', outcome = 'The dues are clear', done_by = p_by, done_at = p_at
       where ref_table = 'job_steps' and ref_id = s.id and status = 'open';
      perform private.step_line(p_by, p_at, s, 'done', s.title || ': done by the ledger, the dues are clear', null, '{}', 'The dues are clear');
      v_moved := true;
    elsif s.status = 'done' and not private.dues_clear(p_job, s.stage)
          and private.stage_pos('job', j.stage) <= private.stage_pos('job', s.stage) then
      update public.job_steps set status = 'todo', note = null, done_by = null, done_at = null, undo_until = null, done_effects = null
       where id = s.id returning * into s;
      perform private.step_line(p_by, p_at, s, 'reopened', s.title || ': open again, the dues are not clear', null, '{}',
                'The dues are not clear any more');
      perform private.step_task_again(p_by, p_at, s.id);
      v_moved := true;
    end if;
  end loop;
  if v_moved then
    perform private.steps_hold(p_by, p_at, p_job);
    perform private.steps_start(p_by, p_at, p_job);
  end if;
end $$;

-- Won (as Build 14): each step that fits the job (its pay way, its DISCOM, its variant) with its owner by
-- private.step_owner_for (the CEO when the role has nobody); the steps that can start get their tasks.
create or replace function private.lead_mark_won(p_by uuid, p_at timestamptz, p_lead uuid, p_price numeric, p_pay_way text,
  p_token numeric default null, p_token_mode text default null, p_receipt_path text default null,
  p_bank_amount numeric default null, p_quote uuid default null, p_segment text default 'residential',
  p_variant text default 'standard') returns public.jobs
language plpgsql security definer set search_path = public as $$
declare
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  j       public.jobs%rowtype;
  v_cust  uuid;
  v_year  int := extract(year from private.local_day(p_at))::int;
  v_seq   int;
  v_line  public.requirement_lines%rowtype;
  v_q     public.quotes%rowtype;
  v_surv  public.surveys%rowtype;
  v_exec  uuid := coalesce(v.owner_id, p_by);
  v_fix   record;
  v_token public.job_steps%rowtype;
  v_names boolean;
  v_short boolean;
begin
  perform private.need(p_pay_way in ('own_funds', 'bank_loan'), 'invalid_value');
  perform private.need(p_segment in ('residential', 'commercial') and p_variant in ('standard', 'give_it_up'), 'invalid_value');
  perform private.need(p_price > 0, 'price_required');
  perform private.need(p_pay_way = 'bank_loan' or coalesce(p_token, 0) > 0, 'token_required');
  perform private.need(coalesce(p_token, 0) = 0 or (p_token_mode in ('upi', 'cash') and nullif(btrim(p_receipt_path), '') is not null),
                       'receipt_required');
  perform private.need(p_pay_way = 'own_funds' or (p_bank_amount > 0 and p_bank_amount <= p_price), 'bank_amount_required');
  if p_quote is not null then
    select * into v_q from public.quotes where id = p_quote and lead_id = p_lead;
    if not found then raise exception 'not_found'; end if;
  end if;
  select * into v_line from public.requirement_lines where lead_id = p_lead and active
   order by (id = v_q.line_id) desc nulls last, updated_at desc limit 1;
  select * into v_surv from public.surveys where lead_id = p_lead order by done_at desc limit 1;

  v_cust := coalesce(v.customer_id, (select c.id from public.customers c where c.phones && v.phones order by c.created_at limit 1));
  if v_cust is null then
    insert into public.customers (name, phones, address, area, lat, lng, consumer_no, discom, category, sanctioned_kw, phase, created_by)
    values (v.name, v.phones, v.address, v.area, v.lat, v.lng, v.consumer_no, v.discom, v.connection_type, v.sanctioned_kw, v.phase, p_by)
    returning id into v_cust;
  end if;

  perform pg_advisory_xact_lock(hashtext('arka.job_no'));
  v_seq := (select coalesce(max(job_seq), 0) + 1 from public.jobs where job_year = v_year);
  insert into public.jobs (job_no, job_year, job_seq, lead_id, customer_id, quote_id, segment, variant, pay_way, discom, system_kw,
                           system_type, stage, stage_since, second_contact_name, second_contact_phone, tracking_code,
                           booked_by, booked_at)
  values (format('STG_%s_%s', v_year, lpad(v_seq::text, 3, '0')), v_year, v_seq, p_lead, v_cust, p_quote, p_segment, p_variant,
          p_pay_way, v.discom, coalesce(v_q.system_kw, v_line.system_kw, v_surv.recommended_kw, v.suggested_kw),
          v_line.system_type, 'booking', p_at, v.second_contact_name, v.second_contact_phone,
          replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), p_by, p_at)
  returning * into j;
  insert into public.job_stage_history (job_id, stage, entered_at, entered_by, note) values (j.id, 'booking', p_at, p_by, 'Won');

  insert into public.job_people (job_id, staff_id, role, added_by, added_at)
  select j.id, x.staff, x.role, p_by, p_at
    from (values (v.telecaller_id, 'telecaller'), (v_exec, 'sales_executive'), (v_surv.done_by, 'surveyor')) as x(staff, role)
   where x.staff is not null
  on conflict do nothing;

  insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, proof)
  select j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id), r.proof
    from public.job_step_recipe r
   where r.condition is null and r.applies_to <> 'off'
     and case when r.applies_to = 'no_survey' then v_surv.id is null and not (p_variant = any (r.skip_for) or p_segment = any (r.skip_for))
              else private.step_fits(j, r) end;
  -- the DISCOM corrections the lead and the survey already show
  v_names := coalesce(v.names_match is false or v_surv.eligibility->>'names_match' = 'false', false);
  v_short := coalesce(coalesce(v.sanctioned_kw, v_surv.sanctioned_kw) < coalesce(v_q.system_kw, v_line.system_kw, v.suggested_kw), false)
             or coalesce(v_surv.eligibility->>'load_ok' = 'false', false);
  insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, proof)
  select j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id), r.proof
    from public.job_step_recipe r
   where r.condition is not null and r.applies_to <> 'off' and private.step_fits(j, r)
     and ((r.condition = 'name_mismatch' and v_names) or (r.condition = 'load_short' and v_short));
  update public.job_steps set status = case when coalesce(p_token, 0) > 0 then 'done' else 'skipped' end,
         value = p_token::text, proof_path = p_receipt_path, done_by = p_by, done_at = p_at,
         note = case when coalesce(p_token, 0) > 0 then 'Booking amount received' else 'Loan job booked without a booking amount' end
   where job_id = j.id and recipe_key = 'token' returning * into v_token;
  if v_token.id is not null then
    perform private.step_line(p_by, p_at, v_token, v_token.status, v_token.title || ': ' || lower(v_token.note), null, '{}', v_token.note);
  end if;
  perform private.stage_tasks(p_by, p_at, j.id);

  insert into public.documents (job_id, kind, label, folder, required)
  select j.id, k, private.doc_label(k), private.doc_folder(k), k <> 'bank_stamp_page'
    from unnest(array['aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page', 'photo', 'ownership_proof']
                || case when p_pay_way = 'bank_loan' then array['loan_papers'] else '{}'::text[] end) k;

  perform private.payment_plan(j.id, p_price, p_token, p_bank_amount);
  if coalesce(p_token, 0) > 0 then
    insert into public.collections (job_id, step_id, kind, payer, amount, mode, receipt_path, state, state_at, collected_by, collected_at, note)
    select j.id, ps.id, 'booking', 'customer', p_token, p_token_mode, p_receipt_path, 'collected', p_at, p_by, p_at, 'Booking amount'
      from public.payment_steps ps where ps.job_id = j.id and ps.kind = 'token';
  end if;

  if p_pay_way = 'bank_loan' then
    insert into public.loans (job_id, bank, pre_check, updated_by, updated_at)
    values (j.id, coalesce(v_line.loan_bank, v.loan_bank),
            jsonb_strip_nulls(jsonb_build_object('aadhaar_mobile_linked', v.aadhaar_mobile_linked, 'running_emis', v.running_emis,
                                                 'age', v.customer_age)), p_by, p_at);
  end if;
  perform private.ledger_refresh(p_by, p_at, j.id);

  -- The other eligibility checks the survey found not met become fix tasks on booking day (Module 1); the
  -- name and the load have their own steps.
  for v_fix in select e.key, e.title, e.role
                 from (values ('own_name', 'Name change to the buyer''s own name', 'doc_coordinator'),
                              ('no_dues', 'Customer clears the dues; proof photo', 'sales_exec'),
                              ('phase_ok', 'Phase change or a different inverter', 'doc_coordinator'),
                              ('domestic', 'Category correction', 'doc_coordinator'),
                              ('no_earlier_subsidy', 'Re-quote without subsidy', 'sales_exec'),
                              ('aadhaar_seeded', 'Customer seeds the bank account with Aadhaar before redeem', 'sales_exec'),
                              ('loan_ready', 'Loan not ready: fix, co-applicant or own funds', 'sales_exec')) as e(key, title, role)
                where v_surv.eligibility->>e.key = 'false' loop
    perform private.task_new(p_by, p_at, 'fix', v_fix.title || ': ' || j.job_no, p_at + interval '1 day',
              case when v_fix.role = 'sales_exec' then v_exec else private.first_with_role(v_fix.role) end,
              p_job => j.id, p_reason => 'Eligibility check at the survey');
  end loop;

  if p_quote is not null then update public.quotes set status = 'booked' where id = p_quote; end if;
  update public.leads set status = 'won', won_at = p_at, customer_id = v_cust, revive_on = null, updated_at = p_at where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Won', p_lead => p_lead,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'call_back', 'quote', 'help_request', 'whatsapp',
                             'meeting', 'find_number']);
  update public.help_requests set status = 'closed', outcome = 'done', closed_by = p_by, closed_at = p_at
   where lead_id = p_lead and status = 'open';
  perform private.lead_to_stage(p_by, p_at, p_lead, 'won');
  perform private.log_event(p_by, p_at, 'won', 'Won by ' || private.staff_name(v_exec) || case when coalesce(p_token, 0) > 0
            then ': booking amount ' || private.inr(p_token) || case p_token_mode when 'upi' then ' by UPI' else ' in cash' end
            else ': loan job, no booking amount' end
            || ', job ' || j.job_no, p_lead => p_lead, p_ref_table => 'jobs', p_ref_id => j.id);
  perform private.log_event(p_by, p_at, 'stage', 'Job ' || j.job_no || ' created: Booking', p_job => j.id);
  perform private.notify(p_by, v_exec, 'won', 'Won: ' || v.name, 'Job ' || j.job_no, 'jobs', j.id);
  perform private.lead_refresh(p_lead);
  return j;
end $$;

-- One of the team's own steps (as Build 14); it may be for Torrent jobs too.
create or replace function private.recipe_step_add(p_by uuid, p_at timestamptz, p_stage text, p_title text, p_kind text,
  p_role text, p_staff uuid, p_due_days int, p_optional boolean default false, p_applies_to text default 'all',
  p_after text default null, p_proof jsonb default '[]') returns public.job_step_recipe
language plpgsql security definer set search_path = public as $$
declare
  v_here  int := private.job_stage_pos(p_stage);
  v_title text := btrim(coalesce(p_title, ''));
  v_proof jsonb;
  v_pos   int;
  v_base  text;
  v_key   text;
  n       int := 1;
  r       public.job_step_recipe%rowtype;
  j       public.jobs%rowtype;
  v_step  uuid;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  perform private.need(v_here is not null, 'not_found');
  perform private.need(p_kind in ('do', 'check', 'ask'), 'invalid_value');
  perform private.need(coalesce(p_applies_to, 'all') in ('all', 'own_funds', 'bank_loan', 'dvvnl', 'torrent'), 'invalid_value');
  perform private.recipe_checks(v_title, p_role, p_staff, p_due_days);
  v_proof := private.proof_norm(coalesce(p_proof, '[]'), '[]');
  if p_after is null then
    v_pos := coalesce((select max(position) from public.job_step_recipe where stage = p_stage), 0);
  else
    select position into v_pos from public.job_step_recipe where key = p_after and stage = p_stage;
    if not found then raise exception 'not_found'; end if;
  end if;
  -- make room after it, in two passes because a stage's places are unique
  update public.job_step_recipe set position = position + 1000 where stage = p_stage and position > v_pos;
  update public.job_step_recipe set position = position - 999 where stage = p_stage and position > 1000;
  v_base := 'custom_' || coalesce(nullif(left(trim(both '_' from regexp_replace(lower(v_title), '[^a-z0-9]+', '_', 'g')), 40), ''), 'step');
  v_key := v_base;
  while exists (select 1 from public.job_step_recipe where key = v_key) loop
    n := n + 1;
    v_key := v_base || '_' || n;
  end loop;
  insert into public.job_step_recipe (key, stage, position, kind, title, role_key, staff_id, applies_to, optional, due_days, custom, proof)
  values (v_key, p_stage, v_pos + 1, p_kind, v_title, p_role, p_staff, coalesce(p_applies_to, 'all'), coalesce(p_optional, false),
          p_due_days, true, v_proof)
  returning * into r;
  -- the copies on jobs keep the recipe's order
  update public.job_steps s set position = x.position
    from public.job_step_recipe x where x.key = s.recipe_key and x.stage = p_stage and s.position is distinct from x.position;
  for j in select * from public.jobs where state <> 'cancelled' and private.job_stage_pos(stage) <= v_here loop
    if private.step_fits(j, r) then
      insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, proof)
      values (j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id), r.proof)
      returning id into v_step;
      perform private.step_task(p_by, p_at, v_step);
    end if;
  end loop;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'recipe.added', 'job_step_recipe',
          jsonb_build_object('key', r.key, 'stage', r.stage, 'title', r.title, 'role', r.role_key, 'staff', r.staff_id,
                             'proof', jsonb_array_length(r.proof)));
  return r;
end $$;

-- ============================================================ 8. issues (note 42)
-- Raise an issue on a job (and one of its steps) for anyone who sees the job: where it came from, its type, a
-- line in the person's own words (note_required), photos, who fixes it (proposed from the type: what the
-- customer must give or fix goes to the job's sales executive, a wrong document to the document coordinator,
-- anything else to the step's owner) and by when (two days by default). It holds its step unless marked small:
-- the step's open task closes ("On hold: issue open") and Done is refused (issue_open). The fixer gets an
-- issue task due that day at the end of office hours.
create or replace function private.issue_raise(p_by uuid, p_at timestamptz, p_job uuid, p_step uuid, p_source text, p_type text,
  p_note text, p_photos jsonb default '[]', p_fixer uuid default null, p_due_on date default null, p_holds boolean default true)
returns public.issues
language plpgsql security definer set search_path = public as $$
declare
  j        public.jobs%rowtype := private.job_for_work(p_by, p_job);
  s        public.job_steps%rowtype;
  i        public.issues%rowtype;
  v_photos jsonb := private.photo_list(coalesce(p_photos, '[]'::jsonb));
  v_fixer  uuid;
  v_due    date := coalesce(p_due_on, private.local_day(p_at) + 2);
  v_holds  boolean;
  v_name   text := (select c.name from public.customers c where c.id = j.customer_id);
begin
  if p_step is not null then
    select * into s from public.job_steps where id = p_step and job_id = p_job;
    if not found then raise exception 'not_found'; end if;
  end if;
  perform private.need(p_source in ('bank', 'discom', 'portal', 'customer', 'ours'), 'invalid_value');
  perform private.need(p_type in ('document_missing', 'document_wrong', 'eligibility', 'co_applicant', 'lower_amount',
                                  'connection_dues', 'other'), 'invalid_value');
  perform private.need(length(btrim(coalesce(p_note, ''))) > 0, 'note_required');
  perform private.need(v_photos is not null, 'invalid_value');
  perform private.need(v_due >= private.local_day(p_at), 'date_in_past');
  v_fixer := coalesce(p_fixer, case
    when p_type in ('document_missing', 'eligibility', 'co_applicant', 'lower_amount', 'connection_dues')
      then private.step_owner_for(p_job, 'sales_exec', null)
    when p_type = 'document_wrong' then private.first_with_role('doc_coordinator')
    else coalesce(s.owner_id, p_by) end);
  perform private.need(exists (select 1 from public.staff where id = v_fixer and active), 'not_staff');
  v_holds := coalesce(p_holds, true) and s.id is not null and s.status = 'todo';
  insert into public.issues (job_id, step_id, source, type, note, photos, raised_by, raised_at, fixer_id, due_on, holds_step)
  values (p_job, s.id, p_source, p_type, btrim(p_note), v_photos, p_by, p_at, v_fixer, v_due, v_holds)
  returning * into i;
  perform private.task_new(p_by, p_at, 'issue', 'Issue: ' || private.issue_type_words(p_type) || coalesce(', ' || s.title, '')
            || ': ' || j.job_no || ', ' || v_name, private.local_at(v_due, coalesce((private.att_settings()->>'office_end')::time, '19:00')),
            v_fixer, p_job => p_job, p_reason => btrim(p_note), p_ref_table => 'issues', p_ref_id => i.id);
  if v_holds then
    update public.tasks set status = 'cancelled', outcome = 'On hold: issue open', done_by = p_by, done_at = p_at
     where ref_table = 'job_steps' and ref_id = s.id and status = 'open';
  end if;
  perform private.log_event(p_by, p_at, 'issue', private.issue_source_words(p_source) || ': ' || lower(private.issue_type_words(p_type))
            || coalesce(' on "' || s.title || '"', '') || ', raised by ' || private.staff_name(p_by) || ', with '
            || private.staff_name(v_fixer) || case when v_holds then ' (the step is on hold)' else '' end,
            p_job => p_job, p_note => p_note, p_ref_table => 'issues', p_ref_id => i.id,
            p_detail => jsonb_build_object('issue_id', i.id, 'step_id', s.id, 'action', 'raised', 'source', p_source, 'type', p_type,
                                           'holds', v_holds, 'fixer_id', v_fixer, 'due_on', v_due));
  return i;
end $$;

-- Give an issue to another fixer (Give to, for holders of Give tasks and plan trips), with a one-tap reason.
create or replace function private.issue_give(p_by uuid, p_at timestamptz, p_issue uuid, p_to uuid, p_reason text) returns public.issues
language plpgsql security definer set search_path = public as $$
declare
  i      public.issues%rowtype;
  v_from uuid;
begin
  select * into i from public.issues where id = p_issue for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, i.job_id);
  perform private.need(private.can(p_by, 'tasks.give'), 'not_allowed');
  perform private.need(i.status = 'open', 'issue_not_open');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(private.give_reason_words(p_reason) is not null, 'invalid_value');
  perform private.need(exists (select 1 from public.staff where id = p_to and active), 'not_staff');
  v_from := i.fixer_id;
  if v_from = p_to then return i; end if;
  update public.issues set fixer_id = p_to where id = i.id returning * into i;
  update public.tasks set owner_id = p_to where ref_table = 'issues' and ref_id = i.id and status = 'open';
  perform private.log_event(p_by, p_at, 'issue', 'Issue given to ' || private.staff_name(p_to) || ' by ' || private.staff_name(p_by)
            || ': ' || private.give_reason_words(p_reason), p_job => i.job_id, p_ref_table => 'issues', p_ref_id => i.id,
            p_detail => jsonb_build_object('issue_id', i.id, 'action', 'given', 'from', v_from, 'to', p_to, 'reason', p_reason));
  perform private.notify(p_by, p_to, 'task_given', 'Given to you: ' || private.issue_type_words(i.type),
            'By ' || private.staff_name(p_by) || ': ' || private.give_reason_words(p_reason), 'issues', i.id);
  perform private.notify(p_by, v_from, 'task_given', 'Given to ' || private.staff_name(p_to) || ': ' || private.issue_type_words(i.type),
            'By ' || private.staff_name(p_by) || ': ' || private.give_reason_words(p_reason), 'issues', i.id);
  return i;
end $$;

-- The step an issue held comes back to its owner: a Check step's wait starts again from now, its check due now;
-- a Do step's task is made again in its days. Only when no other open issue holds it.
create or replace function private.issue_release(p_by uuid, p_at timestamptz, p_issue public.issues, p_why text) returns void
language plpgsql security definer set search_path = public as $$
declare
  s public.job_steps%rowtype;
  v jsonb;
begin
  if p_issue.step_id is null then return; end if;
  select * into s from public.job_steps where id = p_issue.step_id;
  if not found or s.status <> 'todo' or private.step_held(s.id) then return; end if;
  if p_issue.holds_step then
    if s.kind = 'check' then
      update public.job_steps set wait_since = p_at, next_check_on = private.local_day(p_at) where id = s.id;
    end if;
    v := private.step_start(p_by, p_at, s.id);
    if jsonb_typeof(v->'task') = 'string' then
      update public.tasks set reason = p_why where id = (v->>'task')::uuid;
    end if;
  else
    perform private.notify(p_by, s.owner_id, 'issue', p_why, s.title, 'issues', p_issue.id);
  end if;
end $$;

-- Resolved by the fixer (or a holder of Give tasks and plan trips, or Every job), with a note or a photo
-- (note_required). The step's owner is told and gets the next task: submit again or check again, now.
create or replace function private.issue_resolve(p_by uuid, p_at timestamptz, p_issue uuid, p_note text, p_photos jsonb default '[]')
returns public.issues
language plpgsql security definer set search_path = public as $$
declare
  i        public.issues%rowtype;
  v_photos jsonb := private.photo_list(coalesce(p_photos, '[]'::jsonb));
  v_title  text;
begin
  select * into i from public.issues where id = p_issue for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, i.job_id);
  perform private.need(i.status = 'open', 'issue_not_open');
  perform private.need(p_by = i.fixer_id or private.can(p_by, 'tasks.give') or private.can(p_by, 'jobs.all'), 'not_allowed');
  perform private.need(v_photos is not null, 'invalid_value');
  perform private.need(length(btrim(coalesce(p_note, ''))) > 0 or jsonb_array_length(v_photos) > 0, 'note_required');
  update public.issues set status = 'resolved', resolved_by = p_by, resolved_at = p_at, resolution_note = nullif(btrim(p_note), ''),
         resolution_photos = v_photos
   where id = i.id returning * into i;
  update public.tasks set status = 'done', outcome = coalesce(nullif(btrim(p_note), ''), 'Resolved'), done_by = p_by, done_at = p_at
   where ref_table = 'issues' and ref_id = i.id and status = 'open';
  v_title := (select title from public.job_steps where id = i.step_id);
  perform private.log_event(p_by, p_at, 'issue', 'Issue resolved by ' || private.staff_name(p_by) || ': '
            || lower(private.issue_type_words(i.type)) || coalesce(' on "' || v_title || '"', '')
            || case when i.holds_step then ', it held the step ' || private.fmt_minutes(greatest(1, (extract(epoch from p_at - i.raised_at) / 60)::int))
                    else '' end,
            p_job => i.job_id, p_note => p_note, p_ref_table => 'issues', p_ref_id => i.id,
            p_detail => jsonb_build_object('issue_id', i.id, 'action', 'resolved', 'holds', i.holds_step,
                                           'held_hours', round((extract(epoch from p_at - i.raised_at) / 3600)::numeric, 1),
                                           'waited_on', i.source, 'fixer_id', i.fixer_id));
  perform private.issue_release(p_by, p_at, i, 'Issue resolved: ' || lower(private.issue_type_words(i.type)) || ', submit or check again');
  return i;
end $$;

-- Called off (raised by mistake): the person who raised it, a holder of Give tasks and plan trips, or Every
-- job, with the reason. The step comes back as when resolved.
create or replace function private.issue_cancel(p_by uuid, p_at timestamptz, p_issue uuid, p_reason text) returns public.issues
language plpgsql security definer set search_path = public as $$
declare i public.issues%rowtype;
begin
  select * into i from public.issues where id = p_issue for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, i.job_id);
  perform private.need(i.status = 'open', 'issue_not_open');
  perform private.need(p_by = i.raised_by or private.can(p_by, 'tasks.give') or private.can(p_by, 'jobs.all'), 'not_allowed');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.issues set status = 'cancelled', resolved_by = p_by, resolved_at = p_at, resolution_note = btrim(p_reason)
   where id = i.id returning * into i;
  update public.tasks set status = 'cancelled', outcome = 'Issue called off', done_by = p_by, done_at = p_at
   where ref_table = 'issues' and ref_id = i.id and status = 'open';
  perform private.log_event(p_by, p_at, 'issue', 'Issue called off by ' || private.staff_name(p_by) || ': '
            || lower(private.issue_type_words(i.type)), p_job => i.job_id, p_note => p_reason, p_ref_table => 'issues', p_ref_id => i.id,
            p_detail => jsonb_build_object('issue_id', i.id, 'action', 'cancelled', 'reason', btrim(p_reason)));
  perform private.issue_release(p_by, p_at, i, 'Issue called off: ' || lower(private.issue_type_words(i.type)));
  return i;
end $$;

-- ============================================================ 9. waits and their checks (note 41)
-- The answer of a check on a Check step that has started (not_a_check_step for another step), by its owner, a
-- helper on its task or Every job; each writes a wait line:
--   waiting   still waiting, with the next check date (next_check_required, a later day): the check task moves;
--   issue     what the check found, as issue_raise (p_issue: source, type, note, photos, fixer, due_on, holds);
--   done      the step is done, as job_step_done with no proof (a step with required proof, the net meter, is
--             done with job_step_done and its values); a loan approved moves the loan track past the sanction;
--   rejected  the loan status only, with the reason: the loan application, the bank file and its submission open
--             again, the loan track goes back to JanSamarth, and the status check waits for the new submission.
-- While an issue holds the step only another issue may be raised (issue_open).
create or replace function private.job_step_check(p_by uuid, p_at timestamptz, p_step uuid, p_answer text, p_note text default null,
  p_next_on date default null, p_issue jsonb default null) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s       public.job_steps%rowtype;
  o       public.job_steps%rowtype;
  j       public.jobs%rowtype;
  l       public.loans%rowtype;
  i       public.issues%rowtype;
  v_start text;
  v_wait  text;
  v_day   date := private.local_day(p_at);
  v_days  int;
  v_line  bigint;
  v_lline bigint;
  v_loan  jsonb;
  v_due   timestamptz;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, s.job_id);
  perform private.need(s.kind = 'check', 'not_a_check_step');
  perform private.need(s.status = 'todo', 'step_not_open');
  perform private.need(p_answer in ('waiting', 'issue', 'done', 'rejected'), 'invalid_value');
  v_start := (select start_stage from public.job_step_recipe where key = s.recipe_key);
  perform private.need(private.step_reached(j.stage, s.stage, v_start), 'step_not_now');
  v_wait := private.step_waits_for(s.id);
  if v_wait is not null then
    raise exception 'step_not_now' using detail = v_wait,
      hint = (select x.title from public.job_steps x where x.job_id = j.id and x.recipe_key = v_wait);
  end if;
  perform private.need(s.owner_id = p_by or private.can(p_by, 'jobs.all')
                       or exists (select 1 from public.tasks t join public.task_helpers h on h.task_id = t.id
                                   where t.ref_id = s.id and h.staff_id = p_by), 'not_allowed');
  perform private.need(p_answer = 'issue' or not private.step_held(s.id), 'issue_open');
  v_days := greatest(v_day - private.local_day(coalesce(s.wait_since, p_at)), 0);
  if p_answer = 'waiting' then
    perform private.need(p_next_on is not null, 'next_check_required');
    perform private.need(p_next_on > v_day, 'date_in_past');
    update public.job_steps set next_check_on = p_next_on, wait_since = coalesce(wait_since, p_at),
           wait_days = coalesce(wait_days, (select coalesce(r.wait_days, r.due_days) from public.job_step_recipe r where r.key = s.recipe_key)),
           waiting_on = coalesce(waiting_on, private.wait_on_words(j.id, (select r.place from public.job_step_recipe r where r.key = s.recipe_key)))
     where id = s.id returning * into s;
    v_due := private.local_at(p_next_on, coalesce((private.crm()->>'follow_up_time')::time, '11:00'));
    update public.tasks set due_at = v_due, kind = 'check' where ref_table = 'job_steps' and ref_id = s.id and status = 'open';
    if not found then perform private.step_start(p_by, p_at, s.id); end if;
    perform private.log_event(p_by, p_at, 'wait', s.title || ': still waiting' || coalesce(' on ' || s.waiting_on, '') || ', checked by '
              || private.staff_name(p_by) || '; next check ' || to_char(p_next_on, 'Dy FMDD Mon'), p_job => j.id, p_note => p_note,
              p_ref_table => 'job_steps', p_ref_id => s.id,
              p_detail => jsonb_build_object('step_id', s.id, 'recipe_key', s.recipe_key, 'answer', 'waiting', 'next_on', p_next_on,
                                             'waiting_on', s.waiting_on, 'days', v_days));
  elsif p_answer = 'issue' then
    perform private.need(jsonb_typeof(p_issue) = 'object', 'invalid_value');
    i := private.issue_raise(p_by, p_at, j.id, s.id, p_issue->>'source', p_issue->>'type', coalesce(p_issue->>'note', p_note),
           coalesce(p_issue->'photos', '[]'::jsonb), nullif(p_issue->>'fixer', '')::uuid, nullif(p_issue->>'due_on', '')::date,
           coalesce((p_issue->>'holds')::boolean, true));
    perform private.log_event(p_by, p_at, 'wait', s.title || ': the check found an issue (' || lower(private.issue_type_words(i.type))
              || '), checked by ' || private.staff_name(p_by), p_job => j.id, p_ref_table => 'job_steps', p_ref_id => s.id,
              p_detail => jsonb_build_object('step_id', s.id, 'recipe_key', s.recipe_key, 'answer', 'issue', 'issue_id', i.id,
                                             'waiting_on', s.waiting_on, 'days', v_days));
  elsif p_answer = 'done' then
    v_line := private.log_event(p_by, p_at, 'wait', s.title || ': done, checked by ' || private.staff_name(p_by)
                || case when v_days > 0 then ' after ' || v_days || ' days' else '' end, p_job => j.id, p_note => p_note,
                p_ref_table => 'job_steps', p_ref_id => s.id,
                p_detail => jsonb_build_object('step_id', s.id, 'recipe_key', s.recipe_key, 'answer', 'done', 'waiting_on', s.waiting_on,
                                               'days', v_days));
    -- a loan approved: the loan track passes the sanction (the phones that read it, and the step's own rule)
    if s.recipe_key = 'loan_sanctioned' then
      select * into l from public.loans where job_id = j.id for update;
      if found and l.step in ('pre_check', 'jan_samarth', 'branch_visit', 'sanction') then
        v_loan := jsonb_build_object('step', l.step, 'next_check_on', l.next_check_on, 'wcr_sent_on', l.wcr_sent_on,
                    'bank_visit_asked_on', l.bank_visit_asked_on, 'sanctioned_on', l.sanctioned_on,
                    'bank_checked_on', l.bank_checked_on, 'updated_by', l.updated_by, 'updated_at', l.updated_at);
        update public.loans set step = 'wcr_bank_visit', sanctioned_on = coalesce(sanctioned_on, v_day), bank_checked_on = v_day,
               updated_by = p_by, updated_at = p_at
         where job_id = j.id;
        v_lline := private.log_event(p_by, p_at, 'loan', 'Loan: approved by the bank, checked by ' || private.staff_name(p_by),
                     p_job => j.id, p_detail => jsonb_build_object('from', l.step, 'to', 'wcr_bank_visit'));
      end if;
    end if;
    s := private.job_step_done(p_by, p_at, s.id, null, p_note, null, '{}'::jsonb);
    update public.job_steps set done_effects = done_effects
             || jsonb_build_object('timeline', jsonb_build_array(v_line) || coalesce(done_effects->'timeline', '[]'::jsonb)
                                               || case when v_lline is not null then jsonb_build_array(v_lline) else '[]'::jsonb end)
             || case when v_loan is not null then jsonb_build_object('loan', v_loan) else '{}'::jsonb end
     where id = s.id;
  else   -- rejected
    perform private.need(s.recipe_key = 'loan_sanctioned', 'invalid_value');
    perform private.need(length(btrim(coalesce(p_note, ''))) > 0, 'reason_required');
    perform private.log_event(p_by, p_at, 'wait', s.title || ': rejected by the bank, checked by ' || private.staff_name(p_by),
              p_job => j.id, p_note => p_note, p_ref_table => 'job_steps', p_ref_id => s.id,
              p_detail => jsonb_build_object('step_id', s.id, 'recipe_key', s.recipe_key, 'answer', 'rejected', 'waiting_on', s.waiting_on,
                                             'days', v_days, 'reason', btrim(p_note)));
    -- the loan application is made and applied again: its steps open again with the reason
    for o in select * from public.job_steps where job_id = j.id and recipe_key in ('jansamarth_apply', 'bank_file', 'bank_file_submitted')
               and status in ('done', 'skipped') order by position for update loop
      update public.job_steps set status = 'todo', value = null, proof_path = null, "values" = '{}', note = null, done_by = null,
             done_at = null, undo_until = null, done_effects = null
       where id = o.id;
      perform private.step_line(p_by, p_at, o, 'reopened', o.title || ': open again, the loan was rejected', p_note, o."values", p_note);
    end loop;
    -- the status check waits for the new submission; its wait starts again then
    update public.tasks set status = 'cancelled', outcome = 'Rejected: ' || btrim(p_note), done_by = p_by, done_at = p_at
     where ref_table = 'job_steps' and ref_id = s.id and status = 'open';
    update public.job_steps set wait_since = null, next_check_on = null, waiting_on = null, wait_days = null where id = s.id;
    update public.loans set step = 'jan_samarth', next_check_on = null, updated_by = p_by, updated_at = p_at
     where job_id = j.id and step in ('branch_visit', 'sanction');
    if found then
      perform private.log_event(p_by, p_at, 'loan', 'Loan: back to ' || private.stage_label('loan', 'jan_samarth') || ', rejected by the bank',
                p_job => j.id, p_note => p_note);
    end if;
    perform private.steps_start(p_by, p_at, j.id);
  end if;
  select * into s from public.job_steps where id = p_step;
  return s;
end $$;

-- ============================================================ 10. give an outside task, outside work and trips (notes 39, 40)
-- Whether a task is an outside task and where: an open task of a job step whose recipe has a place.
create or replace function private.task_place_key(p_task uuid) returns text
language sql stable security definer set search_path = public as $$
  select private.place_key(t.job_id, r.place)
    from public.tasks t
    join public.job_steps s on s.id = t.ref_id
    join public.job_step_recipe r on r.key = s.recipe_key
   where t.id = p_task and t.ref_table = 'job_steps' and r.place is not null
$$;

-- Give an outside task to someone else (holders of Give tasks and plan trips), with a one-tap reason: only this
-- task, or all the open bank tasks (job_bank) or all the open DISCOM office tasks (job_discom) of its job. A job
-- step's owner moves with its task, so its next tasks go to the same person. A given line on the job, and a
-- task_given push to the new person and to whoever had it. Returns how many tasks moved.
create or replace function private.task_give(p_by uuid, p_at timestamptz, p_task uuid, p_to uuid, p_reason text,
  p_scope text default 'task') returns int
language plpgsql security definer set search_path = public as $$
declare
  t       public.tasks%rowtype;
  x       record;
  v_place text;
  v_group text;
  v_ids   uuid[] := '{}';
  v_from  uuid[] := '{}';
  n       int := 0;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.can(p_by, 'tasks.give'), 'not_allowed');
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(private.give_reason_words(p_reason) is not null, 'invalid_value');
  perform private.need(coalesce(p_scope, 'task') in ('task', 'job_bank', 'job_discom'), 'invalid_value');
  perform private.need(exists (select 1 from public.staff where id = p_to and active), 'not_staff');
  v_place := (select r.place from public.job_steps s join public.job_step_recipe r on r.key = s.recipe_key
               where t.ref_table = 'job_steps' and s.id = t.ref_id);
  perform private.need(t.job_id is not null and v_place is not null, 'not_an_outside_task');
  perform private.job_for_work(p_by, t.job_id);
  v_group := case when v_place = 'bank' then 'bank' when v_place in ('torrent_office', 'dvvnl_office') then 'discom' else 'portal' end;
  perform private.need(coalesce(p_scope, 'task') = 'task' or (p_scope = 'job_bank' and v_group = 'bank')
                       or (p_scope = 'job_discom' and v_group = 'discom'), 'invalid_value');
  for x in select tk.id, tk.owner_id, tk.ref_id
             from public.tasks tk
             join public.job_steps s on s.id = tk.ref_id
             join public.job_step_recipe r on r.key = s.recipe_key
            where tk.ref_table = 'job_steps' and tk.status = 'open' and tk.owner_id is distinct from p_to
              and case coalesce(p_scope, 'task')
                    when 'task' then tk.id = t.id
                    when 'job_bank' then tk.job_id = t.job_id and r.place = 'bank'
                    else tk.job_id = t.job_id and r.place in ('torrent_office', 'dvvnl_office') end
            for update of tk loop
    update public.tasks set owner_id = p_to where id = x.id;
    update public.job_steps set owner_id = p_to where id = x.ref_id;
    v_ids := v_ids || x.id;
    if x.owner_id is not null and not (x.owner_id = any (v_from)) then v_from := v_from || x.owner_id; end if;
    n := n + 1;
  end loop;
  if n > 0 then
    perform private.log_event(p_by, p_at, 'given', case when n = 1 then '"' || t.title || '"' else n || ' tasks' end
              || ' given to ' || private.staff_name(p_to) || ' by ' || private.staff_name(p_by) || ': ' || private.give_reason_words(p_reason),
              p_job => t.job_id, p_ref_table => 'tasks', p_ref_id => t.id,
              p_detail => jsonb_build_object('task_ids', to_jsonb(v_ids), 'from', to_jsonb(v_from), 'to', p_to, 'reason', p_reason,
                                             'scope', coalesce(p_scope, 'task')));
    perform private.notify(p_by, p_to, 'task_given', case when n = 1 then 'Given to you: ' || t.title else n || ' tasks given to you' end,
              'By ' || private.staff_name(p_by) || ': ' || private.give_reason_words(p_reason), 'tasks', t.id);
    perform private.notify(p_by, f, 'task_given', case when n = 1 then 'Given to ' || private.staff_name(p_to) || ': ' || t.title
              else n || ' tasks given to ' || private.staff_name(p_to) end,
              'By ' || private.staff_name(p_by) || ': ' || private.give_reason_words(p_reason), 'tasks', t.id)
      from unnest(v_from) f where f <> p_to;
  end if;
  return n;
end $$;

-- Every open outside task, with its place, what to carry, its days waiting (since its wait started, else since
-- its task came) and the planned trip it is on.
create or replace function private.outside_rows(p_at timestamptz)
returns table (task_id uuid, job_id uuid, job_no text, customer text, step_id uuid, step_title text, place_key text,
               place_name text, carry text, due_at timestamptz, waiting_days int, owner_id uuid, owner_name text, trip_id uuid)
language sql stable security definer set search_path = public as $$
  select t.id, j.id, j.job_no, c.name, s.id, s.title, k.key, private.place_name(k.key), private.step_carry(s.recipe_key, j.id),
         t.due_at, greatest(private.local_day(p_at) - private.local_day(coalesce(s.wait_since, t.created_at)), 0),
         t.owner_id, o.name,
         (select tt.trip_id from public.trip_tasks tt join public.trips tr on tr.id = tt.trip_id
           where tt.task_id = t.id and tr.status = 'planned' order by tr.day, tr.created_at limit 1)
    from public.tasks t
    join public.job_steps s on s.id = t.ref_id
    join public.job_step_recipe r on r.key = s.recipe_key
    join public.jobs j on j.id = t.job_id
    join public.customers c on c.id = j.customer_id
    left join public.staff o on o.id = t.owner_id
    cross join lateral (select private.place_key(j.id, r.place) as key) k
   where t.status = 'open' and t.ref_table = 'job_steps' and r.place is not null and s.status = 'todo' and j.state <> 'cancelled'
$$;

-- Plan a trip: one person, one place, one day, the tasks taken along (each still finished on its own). Your own
-- tasks: anyone. A trip for someone else, or someone else's tasks on it: Give tasks and plan trips, which gives
-- those tasks to the person going (already going there). One planned trip per person, place and day: planning
-- again adds to it. A task is on one planned trip at a time. A trip line on each job.
create or replace function private.trip_plan(p_by uuid, p_at timestamptz, p_staff uuid, p_place_key text, p_day date, p_tasks uuid[])
returns public.trips
language plpgsql security definer set search_path = public as $$
declare
  tr     public.trips%rowtype;
  t      public.tasks%rowtype;
  v_id   uuid;
  v_jobs uuid[] := '{}';
  v_job  uuid;
begin
  perform private.need(exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  perform private.need(p_staff = p_by or private.can(p_by, 'tasks.give'), 'not_allowed');
  perform private.need(p_day >= private.local_day(p_at), 'date_in_past');
  perform private.need(coalesce(cardinality(p_tasks), 0) > 0, 'invalid_value');
  foreach v_id in array p_tasks loop
    select * into t from public.tasks where id = v_id for update;
    if not found then raise exception 'not_found'; end if;
    perform private.need(t.status = 'open', 'task_not_open');
    perform private.need(private.task_place_key(t.id) is not distinct from p_place_key and p_place_key is not null, 'not_an_outside_task');
    perform private.need(t.owner_id = p_staff or private.can(p_by, 'tasks.give'), 'not_allowed');
    perform private.job_for_work(p_by, t.job_id);
  end loop;
  select * into tr from public.trips where staff_id = p_staff and place_key = p_place_key and day = p_day and status = 'planned'
   order by created_at limit 1 for update;
  if not found then
    insert into public.trips (staff_id, place_key, place_name, day, created_by, created_at)
    values (p_staff, p_place_key, private.place_name(p_place_key), p_day, p_by, p_at) returning * into tr;
  end if;
  foreach v_id in array p_tasks loop
    select * into t from public.tasks where id = v_id;
    if t.owner_id is distinct from p_staff then
      perform private.task_give(p_by, p_at, t.id, p_staff, 'going_there', 'task');
    end if;
    delete from public.trip_tasks tt using public.trips o
     where tt.task_id = t.id and o.id = tt.trip_id and o.status = 'planned' and o.id <> tr.id;
    insert into public.trip_tasks (trip_id, task_id) values (tr.id, t.id) on conflict do nothing;
    if not (t.job_id = any (v_jobs)) then v_jobs := v_jobs || t.job_id; end if;
  end loop;
  foreach v_job in array v_jobs loop
    perform private.log_event(p_by, p_at, 'trip', 'On ' || private.staff_name(p_staff) || '''s trip to the ' || tr.place_name || ' on '
              || to_char(p_day, 'Dy FMDD Mon') || ', planned by ' || private.staff_name(p_by), p_job => v_job,
              p_detail => jsonb_build_object('trip_id', tr.id, 'day', p_day, 'place_key', p_place_key,
                                             'task_ids', (select to_jsonb(array_agg(x)) from unnest(p_tasks) x
                                                           where (select tk.job_id from public.tasks tk where tk.id = x) = v_job)));
  end loop;
  return tr;
end $$;

-- A trip done (the person going, who planned it, or Give tasks and plan trips): the tasks not finished keep their
-- own dates, with a trip line on each job saying how many were done.
create or replace function private.trip_done(p_by uuid, p_at timestamptz, p_trip uuid) returns public.trips
language plpgsql security definer set search_path = public as $$
declare
  tr public.trips%rowtype;
  x  record;
begin
  select * into tr from public.trips where id = p_trip for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(p_by = tr.staff_id or p_by = tr.created_by or private.can(p_by, 'tasks.give'), 'not_allowed');
  perform private.need(tr.status = 'planned', 'trip_not_open');
  update public.trips set status = 'done' where id = tr.id returning * into tr;
  for x in select t.job_id, count(*)::int as n, (count(*) filter (where t.status = 'done'))::int as d
             from public.trip_tasks tt join public.tasks t on t.id = tt.task_id
            where tt.trip_id = tr.id group by t.job_id loop
    perform private.log_event(p_by, p_at, 'trip', 'Trip to the ' || tr.place_name || ' done by ' || private.staff_name(tr.staff_id)
              || ': ' || x.d || ' of ' || x.n || ' done here', p_job => x.job_id,
              p_detail => jsonb_build_object('trip_id', tr.id, 'done', x.d, 'tasks', x.n));
  end loop;
  return tr;
end $$;
