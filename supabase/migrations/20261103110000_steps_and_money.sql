-- Arka Build 14 (db-jobs, contract 4.3): proof to finish a step, Undo and Reopen, the step history, the
-- DISCOM correction steps, the receipts ledger and the referral step.
--
-- The rules in plain words:
--   * Each step carries its proof: the fields a person fills to finish it (photos with a count, a number with
--     its unit, text, a date, a pick from a list, yes or no). The database refuses Done until every required
--     field is in, naming the missing one (notes 16 and 18). Fields that Arka's own rules read are locked.
--   * A Done can be taken back for 30 seconds by the person who did it, exactly, as long as nothing else
--     changed on the job since. After that a step is reopened with a reason (note 17).
--   * Every done, skip, reopen and add writes a step line on the job's timeline: the step's history.
--   * Name correction and Load enhancement are added at Won when the lead shows the mismatch, owned by the
--     inventory manager, and can be done from booking on (note 15). The old "Fix tasks if needed" step goes.
--   * Money is a ledger of receipts allocated to the payment schedule; the payment milestones clear
--     themselves and dispatch waits for the dues before dispatch (note 13).
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the step proof, conditions and history columns
alter table public.job_step_recipe
  add column proof jsonb not null default '[]' check (jsonb_typeof(proof) = 'array'),
  add column condition text check (condition in ('name_mismatch', 'load_short')),   -- added at Won only when it holds
  add column start_stage text;                                                      -- the stage from which it can be done
alter table public.job_step_recipe add constraint job_step_recipe_start_stage_fkey
  foreign key (pipeline, start_stage) references public.stage_names (pipeline, key);

alter table public.job_steps
  add column proof jsonb not null default '[]' check (jsonb_typeof(proof) = 'array'),       -- copied from the recipe
  add column "values" jsonb not null default '{}' check (jsonb_typeof("values") = 'object'), -- what the proof holds
  add column undo_until timestamptz,                                                         -- the Done can be undone until then
  add column done_effects jsonb;                                                             -- what the Done changed, for Undo

-- ============================================================ 2. what changed on a job since (for Undo)
-- One counter per job, moved on by every row written on the job (its steps, tasks, timeline, money,
-- documents, people, loan, history, tickets, cancel requests, help requests). A Done notes the counter it
-- left; Undo is refused when the counter has moved since. A write that changes nothing does not count, and
-- neither does the Done writing down its own record of what it did.
create table private.job_marks (
  job_id  uuid primary key,
  n       bigint not null default 0
);

create or replace function private.job_touched() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_new jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  v_old jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_job uuid;
begin
  if tg_op = 'UPDATE' then
    if tg_table_name = 'job_steps' then
      if (v_new - 'done_effects' - 'undo_until') = (v_old - 'done_effects' - 'undo_until') then return null; end if;
    elsif v_new = v_old then
      return null;
    end if;
  end if;
  if tg_table_name = 'jobs' then
    if tg_op = 'DELETE' then
      delete from private.job_marks where job_id = (v_old->>'id')::uuid;
      return null;
    end if;
    v_job := (v_new->>'id')::uuid;
  elsif tg_table_name = 'task_helpers' then
    v_job := (select t.job_id from public.tasks t where t.id = (coalesce(v_new, v_old)->>'task_id')::uuid);
  else
    v_job := (coalesce(v_new, v_old)->>'job_id')::uuid;
  end if;
  if v_job is null then return null; end if;
  insert into private.job_marks as m (job_id, n)
  select v_job, 1 where exists (select 1 from public.jobs where id = v_job)
  on conflict (job_id) do update set n = m.n + 1;
  return null;
end $$;

do $do$
declare t text;
begin
  foreach t in array array['jobs', 'job_steps', 'tasks', 'task_helpers', 'timeline', 'payment_steps', 'collections', 'documents',
                           'job_people', 'loans', 'job_stage_history', 'service_tickets', 'job_cancellations', 'help_requests'] loop
    execute format('create trigger %I after insert or update or delete on public.%I for each row execute function private.job_touched()',
                   t || '_job_mark', t);
  end loop;
end
$do$;

-- ============================================================ 3. helpers: the proof fields
-- One proof field, with every key present so the app reads one shape.
create or replace function private.proof_field(p_key text, p_label text, p_type text, p_required boolean default true,
  p_min int default null, p_unit text default null, p_options jsonb default null, p_pattern text default null,
  p_locked boolean default false) returns jsonb
language sql immutable as $$
  select jsonb_build_object('key', p_key, 'label', p_label, 'type', p_type, 'required', p_required,
                            'min', case when p_type = 'photo' then coalesce(p_min, 1) end, 'unit', p_unit, 'options', p_options,
                            'pattern', p_pattern, 'locked', p_locked)
$$;

-- A regular expression that Postgres can run.
create or replace function private.regex_ok(p text) returns boolean
language plpgsql immutable as $$
begin
  perform '' ~ p;
  return true;
exception when others then
  return false;
end $$;

-- A proof list from Settings, checked and put in the one shape. A field keeps its lock when the old list had
-- it locked (only Arka's own fields are locked); a locked field cannot leave the list or be loosened: its
-- type, unit, choices and pattern stay, it stays required, and its photo count does not go down. Only the
-- words of a locked field change. Errors carry the field key as the detail.
create or replace function private.proof_norm(p_proof jsonb, p_old jsonb default '[]') returns jsonb
language plpgsql stable set search_path = public as $$
declare
  e      jsonb;
  o      jsonb;
  k      text;
  t      text;
  v_out  jsonb := '[]';
  v_keys text[] := '{}';
  v_lab  text;
  v_req  boolean;
  v_min  int;
  v_unit text;
  v_opts jsonb;
  v_pat  text;
  v_lock boolean;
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
    if t is null or t not in ('photo', 'number', 'text', 'date', 'choice', 'yesno') then raise exception 'invalid_value' using detail = k; end if;
    v_lab := btrim(coalesce(e->>'label', ''));
    if length(v_lab) not between 1 and 120 then raise exception 'invalid_value' using detail = k; end if;
    if e ? 'required' and jsonb_typeof(e->'required') not in ('boolean', 'null') then raise exception 'invalid_value' using detail = k; end if;
    v_req := coalesce((e->>'required')::boolean, false);
    v_min := null; v_unit := null; v_opts := null; v_pat := null;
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
    end if;
    o := (select x from jsonb_array_elements(coalesce(p_old, '[]')) x where x->>'key' = k limit 1);
    v_lock := coalesce((o->>'locked')::boolean, false);
    if v_lock and (t <> o->>'type' or (coalesce((o->>'required')::boolean, false) and not v_req)
                   or coalesce(v_min, 0) < coalesce((o->>'min')::int, 0) or v_unit is distinct from (o->>'unit')
                   or v_opts is distinct from (case when jsonb_typeof(o->'options') = 'array' then o->'options' end)
                   or v_pat is distinct from (o->>'pattern')) then
      raise exception 'locked_field' using detail = k;
    end if;
    v_out := v_out || jsonb_build_array(private.proof_field(k, v_lab, t, v_req, v_min, v_unit, v_opts, v_pat, v_lock));
  end loop;
  for o in select x from jsonb_array_elements(coalesce(p_old, '[]')) x loop
    if coalesce((o->>'locked')::boolean, false) and not ((o->>'key') = any (v_keys)) then
      raise exception 'locked_field' using detail = o->>'key';
    end if;
  end loop;
  return v_out;
end $$;

-- The field the old single value (p_value) or the old single photo (p_proof_path) fills: the first locked
-- field of that kind, else the first field of that kind. In Arka's lists that is simply the first one.
create or replace function private.proof_main(p_proof jsonb, p_what text) returns text
language sql immutable as $$
  select coalesce(
    (select e->>'key' from jsonb_array_elements(p_proof) with ordinality a(e, n)
      where coalesce((e->>'locked')::boolean, false)
        and e->>'type' = any (case when p_what = 'photo' then array['photo'] else array['text', 'number'] end) order by n limit 1),
    (select e->>'key' from jsonb_array_elements(p_proof) with ordinality a(e, n)
      where e->>'type' = any (case when p_what = 'photo' then array['photo'] else array['text', 'number'] end) order by n limit 1))
$$;

-- Photos as the app stores them: a list of {path, at, lat, lng} (a plain path is read as a photo too).
-- Null when the value is not a list of photos.
create or replace function private.photo_list(p jsonb) returns jsonb
language plpgsql immutable as $$
declare
  e     jsonb;
  v_out jsonb := '[]';
begin
  if jsonb_typeof(p) in ('string', 'object') then p := jsonb_build_array(p); end if;
  if jsonb_typeof(p) is distinct from 'array' then return null; end if;
  for e in select x from jsonb_array_elements(p) x loop
    if jsonb_typeof(e) = 'string' and length(btrim(e #>> '{}')) between 1 and 300 then
      v_out := v_out || jsonb_build_array(jsonb_build_object('path', btrim(e #>> '{}')));
    elsif jsonb_typeof(e) = 'object' and jsonb_typeof(e->'path') = 'string' and length(btrim(e->>'path')) between 1 and 300 then
      v_out := v_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object('path', btrim(e->>'path'),
                 'at', case when jsonb_typeof(e->'at') = 'string' then e->'at' end,
                 'lat', case when jsonb_typeof(e->'lat') = 'number' then e->'lat' end,
                 'lng', case when jsonb_typeof(e->'lng') = 'number' then e->'lng' end)));
    else
      return null;
    end if;
  end loop;
  return v_out;
end $$;

-- The values a Done saves, checked against the step's proof. p_check:
--   full    a Build 14 app (it sends p_values): every required field must be in (proof_missing, with the field
--           key as detail and its label as hint); a value of the wrong kind is invalid_value (detail the key)
--   locked  a Build 13 phone (no p_values): it knows only today's needs, so only the locked fields are
--           checked, each with its old code (value_required, proof_required, dcr_number_invalid)
--   none    no checks (used to fill the values of steps done before Build 14)
-- p_value and p_proof_path keep working: they fill the field they always meant (private.proof_main).
-- Keys that are not proof fields are dropped; values.extra_photos takes extra photos on any step.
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
      end if;
    end if;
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
      end if;
    elsif p_check = 'locked' and v_lock then
      if f->>'pattern' is not null and (v is null or v_bad = 'pattern') then
        raise exception '%', case when p_key = 'dcr_number' then 'dcr_number_invalid' else 'value_required' end;
      elsif v is null or v_bad is not null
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

-- ============================================================ 4. helpers: when a step can be done, its task, its line
-- A step can be done once the job has reached its start (its own stage, or its start_stage for the DISCOM
-- corrections). A step still to do in a stage already passed was reopened or added late: it can be done.
create or replace function private.step_reached(p_job_stage text, p_stage text, p_start text) returns boolean
language sql stable as $$
  select private.stage_pos('job', p_job_stage) >= private.stage_pos('job', coalesce(p_start, p_stage))
$$;

-- The stages in which the step is current work: from its start to its own stage.
create or replace function private.step_in_window(p_job_stage text, p_stage text, p_start text) returns boolean
language sql stable as $$
  select private.stage_pos('job', p_job_stage) between private.stage_pos('job', coalesce(p_start, p_stage))
                                                   and private.stage_pos('job', p_stage)
$$;

-- When a step's task is due: Do steps in their days, Check steps on the next check date (at the follow-up
-- time), Ask steps after their days (0 for today's asks: at once).
create or replace function private.step_due(p_kind text, p_days int, p_at timestamptz) returns timestamptz
language sql stable as $$
  select case p_kind
           when 'check' then private.local_at(private.local_day(p_at) + p_days, coalesce((private.crm()->>'follow_up_time')::time, '11:00'))
           else p_at + make_interval(days => p_days) end
$$;

-- The task of one step to do, once the job has reached it and when it has none open.
create or replace function private.step_task(p_by uuid, p_at timestamptz, p_step uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  s     record;
  v_due timestamptz;
begin
  select st.id, st.kind, st.title, st.owner_id, st.stage, st.job_id, r.due_days, r.start_stage, j.job_no, j.stage as job_stage, c.name
    into s
    from public.job_steps st
    join public.job_step_recipe r on r.key = st.recipe_key
    join public.jobs j on j.id = st.job_id
    join public.customers c on c.id = j.customer_id
   where st.id = p_step and st.status = 'todo' and j.state <> 'cancelled';
  if not found or not private.step_reached(s.job_stage, s.stage, s.start_stage) then return; end if;
  if exists (select 1 from public.tasks where ref_table = 'job_steps' and ref_id = s.id and status = 'open') then return; end if;
  v_due := private.step_due(s.kind, s.due_days, p_at);
  if s.kind = 'check' then update public.job_steps set next_check_on = private.local_day(v_due) where id = s.id; end if;
  if s.owner_id is null then return; end if;
  perform private.task_new(p_by, p_at, 'job_step', s.title || ': ' || s.job_no || ', ' || s.name, v_due, s.owner_id,
            p_job => s.job_id, p_reason => private.stage_label('job', s.stage), p_ref_table => 'job_steps', p_ref_id => s.id);
end $$;

-- The tasks of a job's open steps once it reaches them: at Won (Booking, and the DISCOM corrections that
-- start at booking) and at each new stage. A step that has its task already keeps it.
create or replace function private.stage_tasks(p_by uuid, p_at timestamptz, p_job uuid) returns void
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  for v in select st.id from public.job_steps st
             join public.jobs j on j.id = st.job_id
             join public.job_step_recipe r on r.key = st.recipe_key
            where st.job_id = p_job and st.status = 'todo' and private.step_reached(j.stage, st.stage, r.start_stage)
            order by private.stage_pos('job', st.stage), st.position loop
    perform private.step_task(p_by, p_at, v);
  end loop;
end $$;

-- A step's task again after it went back to to do: its last task opens for the step's owner, due now, or a
-- new one is made.
create or replace function private.step_task_again(p_by uuid, p_at timestamptz, p_step uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  s      record;
  v_task public.tasks%rowtype;
begin
  select st.id, st.owner_id, st.stage, r.start_stage, j.stage as job_stage, j.state, st.status
    into s
    from public.job_steps st join public.job_step_recipe r on r.key = st.recipe_key join public.jobs j on j.id = st.job_id
   where st.id = p_step;
  if not found or s.status <> 'todo' or s.state = 'cancelled' or s.owner_id is null
     or not private.step_reached(s.job_stage, s.stage, s.start_stage) then
    return;
  end if;
  if exists (select 1 from public.tasks where ref_table = 'job_steps' and ref_id = s.id and status = 'open') then return; end if;
  select * into v_task from public.tasks where ref_table = 'job_steps' and ref_id = s.id order by created_at desc, id desc limit 1;
  if not found then
    perform private.step_task(p_by, p_at, s.id);
    return;
  end if;
  update public.tasks set status = 'open', outcome = null, done_by = null, done_at = null, owner_id = s.owner_id, due_at = p_at
   where id = v_task.id;
  perform private.notify(p_by, s.owner_id, 'task', v_task.title, 'Open again', 'tasks', v_task.id);
end $$;

-- A step's history line: kind step, with detail step_id, recipe_key, action (done, skipped, reopened,
-- added), values and reason; value stays for the Build 13 history.
create or replace function private.step_line(p_by uuid, p_at timestamptz, p_step public.job_steps, p_action text,
  p_summary text, p_note text default null, p_values jsonb default '{}', p_reason text default null) returns bigint
language sql security definer set search_path = public as $$
  select private.log_event(p_by, p_at, 'step', p_summary, p_job => p_step.job_id, p_note => p_note,
           p_ref_table => 'job_steps', p_ref_id => p_step.id,
           p_detail => jsonb_build_object('step_id', p_step.id, 'recipe_key', p_step.recipe_key, 'action', p_action,
                                          'values', coalesce(p_values, '{}'::jsonb), 'reason', nullif(btrim(p_reason), ''),
                                          'value', p_step.value))
$$;

-- The milestones the ledger does (nobody ticks a payment step).
create or replace function private.ledger_step(p_key text) returns boolean
language sql immutable as $$ select p_key in ('cash_before_dispatch', 'loan_balance', 'cash_last_15') $$;

-- The customer's dues up to a stage are clear: every customer due falling due at or before that stage is
-- paid and verified (cash, UPI and bank transfers verified, cheques and drafts cleared).
create or replace function private.dues_clear(p_job uuid, p_stage text) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.payment_steps ps
                      where ps.job_id = p_job and ps.payer = 'customer'
                        and coalesce(private.stage_pos('job', ps.due_stage), 1) <= private.stage_pos('job', p_stage)
                        and ps.amount_verified < ps.amount_due)
$$;

-- ============================================================ 5. the recipe: proof of Arka's steps, the new steps
-- Today's needs become locked fields; the new default proof comes from notes 15, 16 and 18.
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('application_no', 'Application number', 'text', p_locked => true))
 where key = 'portal_register';
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('dcr_no', 'DCR certificate number (16 digits)', 'text', p_pattern => '^[0-9]{16}$', p_locked => true))
 where key = 'dcr_number';
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('installed_kw', 'Installed capacity', 'number', p_unit => 'kW', p_locked => true),
    private.proof_field('after_photos', 'After photos: panels, inverter, earthing, ACDB and DCDB', 'photo', p_min => 5),
    private.proof_field('inverter_serial', 'Inverter serial number', 'text'))
 where key = 'install';
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('meter_no', 'Net meter number', 'text', p_locked => true),
    private.proof_field('meter_photo', 'Net meter photo', 'photo', p_min => 1, p_locked => true))
 where key = 'net_meter';
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('signed_sheet', 'Signed handover sheet', 'photo', p_min => 1, p_locked => true))
 where key = 'handover';
update public.job_step_recipe set proof = jsonb_build_array(
    private.proof_field('receipt_photo', 'Receipt photo', 'photo', p_min => 1),
    private.proof_field('estimate_no', 'Estimate number', 'text'),
    private.proof_field('amount', 'Amount paid', 'number', p_unit => '₹'),
    private.proof_field('paid_on', 'Date paid', 'date'))
 where key = 'estimate_paid';

-- The glossary (note 19): Token is the Booking amount, the customer's balance above the loan is the
-- Margin money.
update public.job_step_recipe set title = 'Booking amount with receipt photo' where key = 'token';
update public.job_step_recipe set title = 'The margin money, if any' where key = 'loan_balance';
update public.job_steps set title = 'Booking amount with receipt photo' where recipe_key = 'token' and title = 'Token with receipt photo';
update public.job_steps set title = 'The margin money, if any' where recipe_key = 'loan_balance' and title = 'The customer''s balance, if any';

-- DISCOM approval: Name correction and Load enhancement come first (Pankaj goes to the DISCOM office for
-- both); positions move out of the way first because (stage, position) is unique.
update public.job_step_recipe set position = position + 1000 where stage = 'discom_approval';
update public.job_step_recipe r set position = x.n + 2
  from (select key, row_number() over (order by position) as n from public.job_step_recipe where stage = 'discom_approval') x
 where r.key = x.key;
insert into public.job_step_recipe (key, stage, position, kind, title, role_key, applies_to, optional, due_days, skip_for,
                                    condition, start_stage, proof) values
 ('name_correction', 'discom_approval', 1, 'do', 'Name correction at the DISCOM', 'inventory', 'all', false, 21, '{}',
  'name_mismatch', 'booking', jsonb_build_array(
    private.proof_field('application_no', 'Application number', 'text'),
    private.proof_field('fee_receipt', 'Fee receipt', 'photo', p_min => 1),
    private.proof_field('new_bill', 'The new bill with the corrected name', 'photo', p_min => 1))),
 ('load_enhancement', 'discom_approval', 2, 'do', 'Load enhancement at the DISCOM', 'inventory', 'all', false, 21, '{}',
  'load_short', 'booking', jsonb_build_array(
    private.proof_field('application_no', 'Application number', 'text'),
    private.proof_field('fee_receipt', 'Fee receipt', 'photo', p_min => 1),
    private.proof_field('new_load_kw', 'New sanctioned load', 'number', p_unit => 'kW'),
    private.proof_field('new_bill', 'The new bill', 'photo', p_min => 1)));
-- the old optional fix step: new jobs no longer get it (open copies are skipped below)
update public.job_step_recipe set applies_to = 'off' where key = 'discom_fixes';
update public.job_steps s set position = r.position from public.job_step_recipe r
 where r.key = s.recipe_key and s.stage = 'discom_approval' and s.position is distinct from r.position;

-- Solar ON: ask the happy customer for referrals (optional).
insert into public.job_step_recipe (key, stage, position, kind, title, role_key, applies_to, optional, due_days, skip_for)
select 'referral_ask', 'solar_on', coalesce(max(position), 0) + 1, 'ask', 'Ask for referrals', 'sales_exec', 'all', true, 7, '{}'
  from public.job_step_recipe where stage = 'solar_on';

-- Steps made before Build 14 take their proof, and the done ones their values from value and proof_path.
update public.job_steps s set proof = r.proof from public.job_step_recipe r where r.key = s.recipe_key and s.proof <> r.proof;
update public.job_steps set "values" = private.proof_values(recipe_key, proof, null, value, proof_path, coalesce(done_at, now()), 'none')
 where status = 'done' and (value is not null or proof_path is not null);

-- ============================================================ 6. the right to reopen any step
insert into public.rights (key, area, position, label, detail)
select 'jobs.reopen', 'jobs', coalesce(max(position), 0) + 1, 'Reopen any step', 'Take back a step done by mistake, at any stage, with a reason'
  from public.rights where area = 'jobs'
on conflict (key) do nothing;
update public.roles set rights = rights || 'jobs.reopen'::text
 where key in ('owner', 'manager') and not ('jobs.reopen' = any (rights));

-- ============================================================ 7. the receipts ledger: tables
-- A receipt says what it is for (kind) and who paid (customer, bank or other, with a name). Nothing is
-- edited: a wrong receipt is reversed by a row of the opposite amount, and a refund pays back credit as a
-- row of negative amount. A demand draft is handled like a cheque.
alter table public.collections
  add column kind text not null default 'milestone'
    check (kind in ('booking', 'advance', 'margin', 'loan_disbursement', 'milestone', 'variation', 'refund')),
  add column payer_name text,
  add column reverses uuid references public.collections(id),
  add column reversed_by uuid references public.collections(id),
  add column reverse_reason text;
alter table public.collections alter column step_id drop not null;
alter table public.collections drop constraint collections_payer_check;
alter table public.collections add constraint collections_payer_check check (payer in ('customer', 'bank', 'other'));
alter table public.collections drop constraint collections_mode_check;
alter table public.collections add constraint collections_mode_check
  check (mode in ('cash', 'cheque', 'demand_draft', 'upi', 'bank_transfer'));
alter table public.collections drop constraint collections_amount_check;
alter table public.collections add constraint collections_amount_check check (amount <> 0 and case
  when reverses is null then (kind = 'refund') = (amount < 0)      -- receipts come in, refunds go out
  else (kind = 'refund') = (amount > 0) end);                      -- a reversing row has the opposite sign
alter table public.collections drop constraint collections_check;
alter table public.collections add constraint collections_cheque_details_check check (
  mode not in ('cheque', 'demand_draft') or kind = 'refund'
  or (cheque_no is not null and cheque_bank is not null and cheque_date is not null and cheque_photo_path is not null));
create index collections_reverses_idx on public.collections (reverses);

alter table public.payment_steps drop constraint payment_steps_kind_check;
alter table public.payment_steps add constraint payment_steps_kind_check check (kind in ('token', 'booking', 'before_dispatch',
  'after_installation', 'balance', 'bank_first', 'bank_last', 'variation'));

-- What existing receipts were for, from the due they were collected for.
update public.collections c set kind = case when ps.kind = 'token' then 'booking' when ps.payer = 'bank' then 'loan_disbursement'
                                            when ps.kind = 'balance' then 'margin' else 'milestone' end
  from public.payment_steps ps where ps.id = c.step_id;

-- The glossary on the schedule: Booking amount, Margin money, Loan disbursement 1 and 2.
update public.payment_steps set label = case kind when 'token' then 'Booking amount' when 'balance' then 'Margin money before dispatch'
                                                   when 'bank_first' then 'Loan disbursement 1' else 'Loan disbursement 2' end
 where (kind, label) in (('token', 'Token'), ('balance', 'Balance before dispatch'), ('bank_first', 'Bank, first payment'),
                         ('bank_last', 'Bank, last payment'));

-- ============================================================ 8. the receipts ledger: allocation
-- How receipts pay the dues, for one payer side (the bank's receipts pay the bank's dues; the customer's
-- and others' pay the customer's), from the receipts in the given states. Refunds take back the newest
-- money first. Then each receipt, oldest first, clears the due it names (step_id) first and then the oldest
-- open dues in order; what is left is credit (the row with no step). Reversed receipts and reversing rows
-- never count.
create or replace function private.allocate(p_job uuid, p_bank boolean, p_states text[])
returns table (step_id uuid, amount numeric)
language plpgsql stable security definer set search_path = public as $$
declare
  v_ids    uuid[];
  v_rem    numeric[];
  v_got    numeric[];
  v_amt    numeric[];
  v_tgt    uuid[];
  v_refund numeric;
  v_left   numeric;
  v_take   numeric;
  v_credit numeric := 0;
  i        int;
  k        int;
begin
  select coalesce(array_agg(ps.id order by ps.position), '{}'), coalesce(array_agg(ps.amount_due order by ps.position), '{}')
    into v_ids, v_rem
    from public.payment_steps ps where ps.job_id = p_job and (ps.payer = 'bank') = p_bank;
  v_got := array_fill(0::numeric, array[greatest(cardinality(v_ids), 0)]);
  select coalesce(array_agg(c.amount order by c.collected_at, c.receipt_no), '{}'),
         coalesce(array_agg(c.step_id order by c.collected_at, c.receipt_no), '{}')
    into v_amt, v_tgt
    from public.collections c
   where c.job_id = p_job and (c.payer = 'bank') = p_bank and c.kind <> 'refund' and c.reverses is null and c.reversed_by is null
     and c.state = any (p_states);
  v_refund := case when p_bank then 0 else coalesce((select -sum(c.amount) from public.collections c where c.job_id = p_job
                and c.kind = 'refund' and c.reverses is null and c.reversed_by is null), 0) end;
  k := cardinality(v_amt);
  while v_refund > 0 and k >= 1 loop
    v_take := least(v_refund, v_amt[k]);
    v_amt[k] := v_amt[k] - v_take;
    v_refund := v_refund - v_take;
    k := k - 1;
  end loop;
  for i in 1 .. cardinality(v_amt) loop
    v_left := v_amt[i];
    if v_tgt[i] is not null then
      k := array_position(v_ids, v_tgt[i]);
      if k is not null and v_rem[k] > 0 and v_left > 0 then
        v_take := least(v_left, v_rem[k]);
        v_rem[k] := v_rem[k] - v_take;
        v_got[k] := v_got[k] + v_take;
        v_left := v_left - v_take;
      end if;
    end if;
    k := 1;
    while v_left > 0 and k <= cardinality(v_ids) loop
      if v_rem[k] > 0 then
        v_take := least(v_left, v_rem[k]);
        v_rem[k] := v_rem[k] - v_take;
        v_got[k] := v_got[k] + v_take;
        v_left := v_left - v_take;
      end if;
      k := k + 1;
    end loop;
    v_credit := v_credit + v_left;
  end loop;
  return query select v_ids[n], v_got[n] from generate_subscripts(v_ids, 1) n
               union all select null::uuid, v_credit;
end $$;

-- The money left over after every due: credit, on both sides (refunds already taken back).
create or replace function private.job_credit(p_job uuid) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select sum(a.amount) from private.allocate(p_job, false, array['collected', 'verified', 'cleared']) a where a.step_id is null), 0)
       + coalesce((select sum(a.amount) from private.allocate(p_job, true, array['collected', 'verified', 'cleared']) a where a.step_id is null), 0)
$$;

-- After any change to the job's money: each due's paid and verified parts from the allocation (paid counts
-- cash, UPI and bank money as collected, cheques and drafts once cleared; verified counts what the owner
-- verified and cleared cheques), its status, the collection tasks of dues now paid, and the milestones:
-- cash_before_dispatch, loan_balance and cash_last_15 are done by the ledger as soon as the customer's dues
-- up to their stage are clear, and go back to to do when the dues open again before the job has left
-- their stage (a reversal, a new variation, a bank gap).
create or replace function private.ledger_refresh(p_by uuid, p_at timestamptz, p_job uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_counted text[] := array['collected', 'verified', 'cleared'];
  v_ok      text[] := array['verified', 'cleared'];
  v_pending text[] := array['collected', 'verified', 'cleared', 'with_executive', 'at_office', 'deposited'];
  v_paid    jsonb;
  v_ver     jsonb;
  v_pend    jsonb;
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
    elsif s.status = 'done' and not private.dues_clear(p_job, s.stage)
          and private.stage_pos('job', j.stage) <= private.stage_pos('job', s.stage) then
      update public.job_steps set status = 'todo', note = null, done_by = null, done_at = null, undo_until = null, done_effects = null
       where id = s.id returning * into s;
      perform private.step_line(p_by, p_at, s, 'reopened', s.title || ': open again, the dues are not clear', null, '{}',
                'The dues are not clear any more');
      perform private.step_task_again(p_by, p_at, s.id);
    end if;
  end loop;
end $$;

-- Kept for anything that still asks for a refresh by the job alone.
create or replace function private.payments_refresh(p_job uuid) returns void
language sql security definer set search_path = public as $$
  select private.ledger_refresh(null, now(), p_job)
$$;

-- ============================================================ 9. the steps: Done, Undo, Reopen, Skip, Add
drop function if exists public.job_step_done(uuid, text, text, text);
drop function if exists private.job_step_done(uuid, timestamptz, uuid, text, text, text);

-- Done, with the step's proof (p_values, keyed by field key; p_value and p_proof_path still fill the first
-- value and photo field for Build 13 phones). The rules some steps carry stay: the upload locked until the
-- customer approved the agreement, installed capacity within the tolerance, final approval by the manager or
-- owner, the loan past its sanction, dispatch only once the dues before dispatch are clear; the payment
-- milestones are done by the ledger. While it runs, the Done writes down everything it changes (the job's
-- fields with their old values, the tasks it closed, the people it added, its timeline line) in
-- done_effects, and Undo is open to the same person for 30 seconds.
create function private.job_step_done(p_by uuid, p_at timestamptz, p_step uuid, p_value text default null,
  p_note text default null, p_proof_path text default null, p_values jsonb default null) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s        public.job_steps%rowtype;
  v_was    public.job_steps%rowtype;
  j        public.jobs%rowtype;
  v_start  text;
  v_full   boolean := p_values is not null;
  v_vals   jsonb;
  v_val    text;
  v_path   text;
  v_tol    numeric := coalesce((private.ops()->>'capacity_tolerance_percent')::numeric, 10);
  v_day    date := private.local_day(p_at);
  v_set    jsonb;
  v_jobfx  jsonb := '{}';
  v_tasks  jsonb;
  v_people jsonb;
  v_line   bigint;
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
  if private.ledger_step(s.recipe_key) then   -- a Build 13 phone, as before
    perform private.need(private.dues_clear(j.id, s.stage), 'payment_not_verified');
  end if;
  v_vals := private.proof_values(s.recipe_key, s.proof, p_values, p_value, p_proof_path, p_at, case when v_full then 'full' else 'locked' end);
  v_val := coalesce(v_vals->>private.proof_main(s.proof, 'value'), nullif(btrim(p_value), ''));
  v_path := coalesce(v_vals->private.proof_main(s.proof, 'photo')->0->>'path', nullif(btrim(p_proof_path), ''));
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
  -- its task
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'status', t.status, 'outcome', t.outcome, 'done_by', t.done_by,
                                               'done_at', t.done_at)), '[]')
    into v_tasks from public.tasks t where t.ref_id = s.id and t.status = 'open';
  update public.tasks set status = 'done', outcome = coalesce(v_val, nullif(btrim(p_note), ''), 'Done'), done_by = p_by, done_at = p_at
   where ref_id = s.id and status = 'open';
  -- people on the job: who did what
  with added as (
    insert into public.job_people (job_id, staff_id, role, added_by, added_at)
    select j.id, p_by, x.role, p_by, p_at
      from (values ('scan_documents', 'documents'), ('install', 'installation_lead'), ('install_check', 'checker'),
                   ('install_approve', 'approver'), ('dvvnl_file', 'discom'), ('estimate_paid', 'discom'), ('net_meter', 'discom'),
                   ('name_correction', 'discom'), ('load_enhancement', 'discom'), ('closure', 'closer')) as x(key, role)
     where x.key = s.recipe_key
    on conflict do nothing
    returning staff_id, role)
  select coalesce(jsonb_agg(jsonb_build_object('staff_id', staff_id, 'role', role)), '[]') into v_people from added;
  v_was := s;
  update public.job_steps set status = 'done', value = v_val, note = nullif(btrim(p_note), ''), proof_path = v_path, "values" = v_vals,
         done_by = p_by, done_at = p_at
   where id = s.id returning * into s;
  v_line := private.step_line(p_by, p_at, s, 'done', s.title || ': done by ' || private.staff_name(p_by), p_note, v_vals);
  update public.job_steps set undo_until = p_at + interval '30 seconds', done_effects = jsonb_build_object(
           'mark', (select n from private.job_marks where job_id = j.id),
           'job', v_jobfx,
           'step', jsonb_build_object('status', v_was.status, 'value', v_was.value, 'note', v_was.note, 'proof_path', v_was.proof_path,
                                      'values', v_was."values", 'done_by', v_was.done_by, 'done_at', v_was.done_at),
           'tasks', v_tasks, 'made_tasks', '[]'::jsonb, 'notifications', '[]'::jsonb, 'timeline', jsonb_build_array(v_line),
           'job_people', v_people, 'steps', '[]'::jsonb)
   where id = s.id returning * into s;
  return s;
end $$;

-- Undo: the same person, within 30 seconds, puts the job back exactly as it was before that Done, from the
-- record the Done wrote: the job's fields, the tasks it closed (open again as they were), the tasks,
-- notifications and timeline lines it made (gone), the people it added (gone), any step the database did
-- because of it, and the step itself. Refused once anything else changed on the job since (undo_blocked).
-- Only the activity log keeps a trace.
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
  update public.job_steps st set status = o.status, value = o.value, note = o.note, proof_path = o.proof_path,
         "values" = coalesce(o."values", '{}'), done_by = o.done_by, done_at = o.done_at, undo_until = null, done_effects = null
    from jsonb_to_recordset(coalesce(fx->'steps', '[]'))
         as o(id uuid, status text, value text, note text, proof_path text, "values" jsonb, done_by uuid, done_at timestamptz)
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

-- Reopen, with a reason: back to to do; its values move into the history line and its task opens again for
-- the step's owner. The person who did it may, while the job is still in that stage and no other step of the
-- stage was done after it; otherwise it takes jobs.reopen (the owner and the manager). A reopened step of a
-- stage already passed can be done again. The ledger's milestones are never reopened by hand.
create or replace function private.job_step_reopen(p_by uuid, p_at timestamptz, p_step uuid, p_reason text) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s     public.job_steps%rowtype;
  v_was public.job_steps%rowtype;
  j     public.jobs%rowtype;
  v_start text;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, s.job_id);
  v_start := (select start_stage from public.job_step_recipe where key = s.recipe_key);
  perform private.need(s.status in ('done', 'skipped'), 'invalid_value');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(not private.ledger_step(s.recipe_key), 'done_by_ledger');
  perform private.need(
       (s.done_by = p_by and private.step_in_window(j.stage, s.stage, v_start)
        and not exists (select 1 from public.job_steps o where o.job_id = s.job_id and o.stage = s.stage and o.id <> s.id
                         and o.status = 'done' and o.done_at > s.done_at))
    or private.can(p_by, 'jobs.reopen'), 'not_allowed');
  v_was := s;
  update public.job_steps set status = 'todo', value = null, proof_path = null, "values" = '{}', note = null, done_by = null,
         done_at = null, undo_until = null, done_effects = null
   where id = s.id returning * into s;
  perform private.step_task_again(p_by, p_at, s.id);
  perform private.step_line(p_by, p_at, v_was, 'reopened', s.title || ': reopened by ' || private.staff_name(p_by), p_reason,
            v_was."values", p_reason);
  return s;
end $$;

-- Skipped by the office (jobs.all) with the reason: not needed on this job, or done before the app.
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
  return s;
end $$;

-- Add a conditional step by hand (Name correction, Load enhancement) when the job needs it after all: the
-- office, the job's sales executive, or someone in the step's role; with the reason.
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
  perform private.step_task(p_by, p_at, s.id);
  perform private.step_line(p_by, p_at, s, 'added', s.title || ': added by ' || private.staff_name(p_by), p_reason, '{}', p_reason);
  return s;
end $$;

-- A step done without its own tap, because what it waits for is complete (the documents checklist).
create or replace function private.step_auto_done(p_by uuid, p_at timestamptz, p_job uuid, p_key text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare s public.job_steps%rowtype;
begin
  update public.job_steps set status = 'done', note = p_note, done_by = p_by, done_at = p_at
   where job_id = p_job and recipe_key = p_key and status = 'todo' returning * into s;
  if s.id is not null then
    update public.tasks set status = 'done', outcome = p_note, done_by = p_by, done_at = p_at where ref_id = s.id and status = 'open';
    perform private.step_line(p_by, p_at, s, 'done', p_note, null, '{}', p_note);
  end if;
end $$;

-- The job moves to its next stage once every required step of this one is done (optional ones left are
-- marked not needed, each with its line). Payments that fall due at the new stage become due, the ledger
-- looks again, and the new stage's steps become tasks.
create or replace function private.job_next_stage(p_by uuid, p_at timestamptz, p_job uuid, p_note text default null) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare
  j      public.jobs%rowtype := private.job_for_work(p_by, p_job);
  v_next text;
  s      public.job_steps%rowtype;
begin
  perform private.need(private.can(p_by, 'jobs.all') or exists (select 1 from public.job_steps where job_id = p_job
                         and stage = j.stage and owner_id = p_by), 'not_allowed');
  select st.stage into v_next from public.job_steps st
   where st.job_id = p_job and private.stage_pos('job', st.stage) > private.stage_pos('job', j.stage)
   order by private.stage_pos('job', st.stage) limit 1;
  perform private.need(v_next is not null, 'last_stage');
  perform private.need(not exists (select 1 from public.job_steps where job_id = p_job and stage = j.stage
                                    and status = 'todo' and not optional), 'steps_open');
  for s in update public.job_steps set status = 'skipped', note = 'Not needed', done_by = p_by, done_at = p_at
             where job_id = p_job and stage = j.stage and status = 'todo' returning * loop
    perform private.step_line(p_by, p_at, s, 'skipped', s.title || ': not needed, the stage moved on', null, '{}', 'Not needed');
  end loop;
  update public.tasks set status = 'cancelled', outcome = 'Not needed', done_by = p_by, done_at = p_at
   where job_id = p_job and kind = 'job_step' and status = 'open'
     and ref_id in (select id from public.job_steps where job_id = p_job and stage = j.stage);
  update public.job_stage_history set left_at = p_at where job_id = p_job and left_at is null;
  insert into public.job_stage_history (job_id, stage, entered_at, entered_by, note) values (p_job, v_next, p_at, p_by, nullif(btrim(p_note), ''));
  update public.jobs set stage = v_next, stage_since = p_at where id = p_job returning * into j;
  update public.payment_steps set is_due = true
   where job_id = p_job and not is_due and private.stage_pos('job', due_stage) <= private.stage_pos('job', v_next);
  perform private.ledger_refresh(p_by, p_at, p_job);
  perform private.stage_tasks(p_by, p_at, p_job);
  perform private.log_event(p_by, p_at, 'stage', 'Stage: ' || private.stage_label('job', v_next) || ', moved by '
            || private.staff_name(p_by), p_job => p_job, p_note => p_note, p_detail => jsonb_build_object('to', v_next));
  select * into j from public.jobs where id = p_job;
  return j;
end $$;

-- Running jobs: the old fix step's open copies are skipped, replaced by the two DISCOM correction steps
-- (added at Won, or by hand on a running job). Returns how many.
create or replace function private.retire_discom_fixes(p_by uuid, p_at timestamptz) returns int
language plpgsql security definer set search_path = public as $$
declare
  s public.job_steps%rowtype;
  n int := 0;
begin
  for s in update public.job_steps st set status = 'skipped', note = 'Replaced by Name correction and Load enhancement',
                  done_by = p_by, done_at = p_at
             from public.jobs j
            where j.id = st.job_id and j.state <> 'cancelled' and st.recipe_key = 'discom_fixes' and st.status = 'todo'
           returning st.* loop
    perform private.tasks_cancel(p_by, p_at, 'Replaced by Name correction and Load enhancement', p_ref_id => s.id);
    perform private.step_line(p_by, p_at, s, 'skipped', s.title || ': replaced by Name correction and Load enhancement', null, '{}',
              'Replaced by Name correction and Load enhancement');
    n := n + 1;
  end loop;
  return n;
end $$;

-- ============================================================ 10. the recipe functions: kind and proof
drop function if exists public.recipe_step_update(text, text, text, uuid, integer, boolean, boolean);
drop function if exists private.recipe_step_update(uuid, timestamptz, text, text, text, uuid, integer, boolean, boolean);
drop function if exists public.recipe_step_add(text, text, text, text, uuid, integer, boolean, text, text);
drop function if exists private.recipe_step_add(uuid, timestamptz, text, text, text, text, uuid, integer, boolean, text, text);

-- Change a step: its words, whose it is (a role, and optionally one named person in its place), its days,
-- whether it is only needed sometimes, its kind (the team's own steps only: Arka's rules know their kinds)
-- and its proof (the list replaces the old one; locked fields stay and are not loosened). With p_move_open
-- the open steps on running jobs, and their tasks, go to the new owner. The open copies take the new words,
-- kind and proof.
create function private.recipe_step_update(p_by uuid, p_at timestamptz, p_key text, p_title text, p_role text,
  p_staff uuid, p_due_days int, p_optional boolean, p_move_open boolean default true, p_kind text default null,
  p_proof jsonb default null) returns public.job_step_recipe
language plpgsql security definer set search_path = public as $$
declare
  v_old   public.job_step_recipe%rowtype;
  r       public.job_step_recipe%rowtype;
  s       record;
  v_to    uuid;
  v_proof jsonb;
  n       int := 0;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  select * into v_old from public.job_step_recipe where key = p_key and applies_to <> 'off' for update;
  if not found then raise exception 'not_found'; end if;
  perform private.recipe_checks(p_title, p_role, p_staff, p_due_days);
  perform private.need(p_kind is null or p_kind in ('do', 'check', 'ask'), 'invalid_value');
  perform private.need(p_kind is null or p_kind = v_old.kind or v_old.custom, 'built_in_step');
  v_proof := case when p_proof is null then v_old.proof else private.proof_norm(p_proof, v_old.proof) end;
  update public.job_step_recipe set title = btrim(p_title), role_key = p_role, staff_id = p_staff, due_days = p_due_days,
         optional = coalesce(p_optional, optional), kind = coalesce(p_kind, kind), proof = v_proof
   where key = p_key returning * into r;
  -- the open copies on jobs read the same
  update public.job_steps set title = r.title, optional = r.optional, kind = r.kind, proof = r.proof
   where recipe_key = r.key and status = 'todo';
  if r.title <> v_old.title then
    update public.tasks t set title = r.title || ': ' || j.job_no || ', ' || c.name
      from public.job_steps st join public.jobs j on j.id = st.job_id join public.customers c on c.id = j.customer_id
     where t.ref_table = 'job_steps' and t.ref_id = st.id and t.status = 'open' and st.recipe_key = r.key;
  end if;
  if coalesce(p_move_open, true) and (r.role_key, r.staff_id) is distinct from (v_old.role_key, v_old.staff_id) then
    for s in select st.id, st.job_id, st.owner_id from public.job_steps st join public.jobs j on j.id = st.job_id
              where st.recipe_key = r.key and st.status = 'todo' and j.state <> 'cancelled' loop
      v_to := private.step_owner_for(s.job_id, r.role_key, r.staff_id);
      if v_to is distinct from s.owner_id then
        update public.job_steps set owner_id = v_to where id = s.id;
        update public.tasks set owner_id = v_to where ref_table = 'job_steps' and ref_id = s.id and status = 'open';
        perform private.step_task(p_by, p_at, s.id);   -- a step that had nobody gets its task now
        n := n + 1;
      end if;
    end loop;
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'recipe.changed', 'job_step_recipe',
          jsonb_build_object('key', r.key, 'title', r.title, 'role', r.role_key, 'staff', r.staff_id, 'days', r.due_days,
                             'optional', r.optional, 'kind', r.kind, 'proof', jsonb_array_length(r.proof), 'moved_open', n));
  return r;
end $$;

-- Add one of the team's own steps to a stage, after p_after (a step of that stage) or at its end, with its
-- proof. Running jobs that have not passed the stage get it; those in the stage now get its task.
create function private.recipe_step_add(p_by uuid, p_at timestamptz, p_stage text, p_title text, p_kind text,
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
  perform private.need(coalesce(p_applies_to, 'all') in ('all', 'own_funds', 'bank_loan', 'dvvnl'), 'invalid_value');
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

-- ============================================================ 11. receipts: record, reverse, variation, refund
create or replace function private.receipt_word(p_kind text) returns text
language sql immutable as $$
  select case p_kind when 'booking' then 'Booking amount' when 'advance' then 'Advance' when 'margin' then 'Margin money'
                     when 'loan_disbursement' then 'Loan disbursement' when 'milestone' then 'Milestone payment'
                     when 'variation' then 'Variation' when 'refund' then 'Refund' else p_kind end
$$;

create or replace function private.mode_word(p_mode text) returns text
language sql immutable as $$
  select case p_mode when 'upi' then 'UPI' when 'bank_transfer' then 'bank transfer' when 'demand_draft' then 'demand draft' else p_mode end
$$;

-- What a receipt for a due is (payment_collect, for Build 13 phones).
create or replace function private.receipt_kind_for(p_step_kind text, p_payer text) returns text
language sql immutable as $$
  select case when p_payer = 'bank' then 'loan_disbursement' when p_step_kind = 'token' then 'booking'
              when p_step_kind = 'balance' then 'margin' when p_step_kind = 'variation' then 'variation' else 'milestone' end
$$;

-- Any amount received, with what it is for (p_kind) and who paid. Cash takes the receipt photo; a cheque or
-- a demand draft its number, bank, date and photo, and it starts with the person who took it; UPI and bank
-- transfers their reference (UTR). The bank pays loan disbursements, by bank transfer only. p_step names the
-- due it pays first (a person can direct it); the rest goes to the oldest open dues, and above every due it
-- waits as credit. The money people (money.all), the job's sales executive (money.collect), the due's
-- collector, and the bank coordinator for the bank's money.
create or replace function private.receipt_record(p_by uuid, p_at timestamptz, p_job uuid, p_amount numeric, p_mode text,
  p_kind text, p_payer text default 'customer', p_details jsonb default '{}', p_step uuid default null) returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  j  public.jobs%rowtype := private.job_for_work(p_by, p_job);
  ps public.payment_steps%rowtype;
  c  public.collections%rowtype;
  d  jsonb := coalesce(p_details, '{}');
  v_payer text := coalesce(p_payer, 'customer');
begin
  if p_step is not null then
    select * into ps from public.payment_steps where id = p_step and job_id = p_job for update;
    if not found then raise exception 'not_found'; end if;
  end if;
  perform private.need(private.can(p_by, 'money.all') or (p_step is not null and ps.collector_id = p_by)
                       or (private.can(p_by, 'money.collect') and private.on_job_as(p_by, j.id, 'sales_executive'))
                       or (v_payer = 'bank' and private.can(p_by, 'jobs.loans')), 'not_allowed');
  perform private.need(p_amount > 0, 'amount_required');
  perform private.need(p_mode in ('cash', 'cheque', 'demand_draft', 'upi', 'bank_transfer'), 'invalid_value');
  perform private.need(v_payer in ('customer', 'bank', 'other'), 'invalid_value');
  perform private.need(p_kind in ('booking', 'advance', 'margin', 'loan_disbursement', 'milestone', 'variation'), 'invalid_value');
  perform private.need((v_payer = 'bank') = (p_kind = 'loan_disbursement'), 'invalid_value');
  perform private.need(p_step is null or (ps.payer = 'bank') = (v_payer = 'bank'), 'invalid_value');
  perform private.need(v_payer <> 'bank' or p_mode = 'bank_transfer', 'invalid_value');
  perform private.need(p_mode <> 'cash' or nullif(btrim(d->>'receipt_path'), '') is not null, 'receipt_required');
  perform private.need(p_mode not in ('cheque', 'demand_draft') or (nullif(btrim(d->>'cheque_no'), '') is not null
                       and nullif(btrim(d->>'cheque_bank'), '') is not null and d->>'cheque_date' is not null
                       and nullif(btrim(d->>'cheque_photo_path'), '') is not null), 'cheque_details_required');
  perform private.need(p_mode not in ('upi', 'bank_transfer') or nullif(btrim(d->>'reference'), '') is not null, 'reference_required');
  insert into public.collections (job_id, step_id, kind, payer, payer_name, amount, mode, reference, receipt_path, cheque_no,
                                  cheque_bank, cheque_date, cheque_photo_path, state, held_by, state_at, collected_by, collected_at,
                                  lat, lng, note)
  values (j.id, p_step, p_kind, v_payer, nullif(btrim(d->>'payer_name'), ''), p_amount, p_mode, nullif(btrim(d->>'reference'), ''),
          nullif(btrim(d->>'receipt_path'), ''), nullif(btrim(d->>'cheque_no'), ''), nullif(btrim(d->>'cheque_bank'), ''),
          (d->>'cheque_date')::date, nullif(btrim(d->>'cheque_photo_path'), ''),
          case when p_mode in ('cheque', 'demand_draft') then 'with_executive' else 'collected' end,
          case when p_mode in ('cheque', 'demand_draft') then p_by end, p_at, p_by, p_at,
          (d->>'lat')::double precision, (d->>'lng')::double precision, nullif(btrim(d->>'note'), ''))
  returning * into c;
  if p_step is not null then
    update public.tasks set status = 'done', outcome = 'Collected ' || private.inr(p_amount), done_by = p_by, done_at = p_at
     where ref_id = ps.id and kind = 'collection' and status = 'open';
    update public.payment_steps set collect_at = null, promised_reason = null where id = ps.id;
  end if;
  perform private.ledger_refresh(p_by, p_at, j.id);
  perform private.log_event(p_by, p_at, 'payment', 'Received ' || private.inr(p_amount) || ' by ' || private.mode_word(p_mode)
            || ' (' || private.receipt_word(p_kind) || ') by ' || private.staff_name(p_by) || ', receipt ' || c.receipt_no
            || coalesce(': ' || ps.label, ''), p_job => j.id, p_note => c.note, p_ref_table => 'collections', p_ref_id => c.id,
            p_detail => jsonb_build_object('kind', p_kind, 'payer', v_payer, 'mode', p_mode, 'amount', p_amount, 'step_id', p_step));
  return c;
end $$;

-- Collect for a due, as Build 13 phones do: a receipt for that due, of the due's kind. A balance left on the
-- due takes the new date (p_next_at).
create or replace function private.payment_collect(p_by uuid, p_at timestamptz, p_step uuid, p_amount numeric, p_mode text,
  p_details jsonb default '{}', p_next_at timestamptz default null) returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  ps public.payment_steps%rowtype;
  c  public.collections%rowtype;
begin
  select * into ps from public.payment_steps where id = p_step;
  if not found then raise exception 'not_found'; end if;
  c := private.receipt_record(p_by, p_at, ps.job_id, p_amount, p_mode, private.receipt_kind_for(ps.kind, ps.payer), ps.payer,
                              p_details, ps.id);
  select * into ps from public.payment_steps where id = ps.id;
  if ps.amount_paid < ps.amount_due and p_next_at is not null then
    perform private.payment_schedule(p_by, p_at, ps.id, p_next_at, null, null);
  end if;
  return c;
end $$;

-- No edits, only reversals: a reversing row of the opposite amount (reverses), the original marked
-- (reversed_by, reverse_reason); neither counts any more. A reversing row is not reversed, and a bounced
-- cheque is out of the ledger already.
create or replace function private.receipt_reverse(p_by uuid, p_at timestamptz, p_collection uuid, p_reason text) returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  c public.collections%rowtype;
  x public.collections%rowtype;
begin
  select * into c from public.collections where id = p_collection for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, c.job_id);
  perform private.need(c.reverses is null and c.state <> 'bounced', 'invalid_value');
  perform private.need(c.reversed_by is null, 'already_reversed');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  insert into public.collections (job_id, step_id, kind, payer, payer_name, amount, mode, reference, receipt_path, cheque_no,
                                  cheque_bank, cheque_date, cheque_photo_path, state, state_at, collected_by, collected_at,
                                  verified_by, verified_at, note, reverses, reverse_reason)
  values (c.job_id, c.step_id, c.kind, c.payer, c.payer_name, -c.amount, c.mode, c.reference, c.receipt_path, c.cheque_no,
          c.cheque_bank, c.cheque_date, c.cheque_photo_path, 'verified', p_at, p_by, p_at, p_by, p_at, btrim(p_reason), c.id,
          btrim(p_reason))
  returning * into x;
  update public.collections set reversed_by = x.id, reverse_reason = btrim(p_reason) where id = c.id;
  perform private.ledger_refresh(p_by, p_at, c.job_id);
  perform private.log_event(p_by, p_at, 'payment', 'Receipt ' || c.receipt_no || ' (' || private.inr(c.amount) || ') reversed by '
            || private.staff_name(p_by) || ', receipt ' || x.receipt_no, p_job => c.job_id, p_note => p_reason,
            p_ref_table => 'collections', p_ref_id => x.id, p_detail => jsonb_build_object('reverses', c.id, 'amount', c.amount));
  return x;
end $$;

-- Extra work the customer agreed to (a raised structure, a longer cable run), as a due at a stage.
create or replace function private.payment_variation_add(p_by uuid, p_at timestamptz, p_job uuid, p_amount numeric, p_reason text,
  p_due_stage text) returns public.payment_steps
language plpgsql security definer set search_path = public as $$
declare
  j  public.jobs%rowtype := private.job_for_work(p_by, p_job);
  ps public.payment_steps%rowtype;
begin
  perform private.need(p_amount > 0, 'amount_required');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(private.stage_pos('job', p_due_stage) is not null, 'invalid_value');
  insert into public.payment_steps (job_id, position, kind, label, payer, amount_due, due_stage, is_due, status, collector_id)
  values (j.id, (select coalesce(max(position), 0) + 1 from public.payment_steps where job_id = j.id), 'variation',
          'Variation: ' || btrim(p_reason), 'customer', p_amount, p_due_stage,
          private.stage_pos('job', j.stage) >= private.stage_pos('job', p_due_stage), 'not_due',
          (select staff_id from public.job_people where job_id = j.id and role = 'sales_executive' limit 1))
  returning * into ps;
  perform private.ledger_refresh(p_by, p_at, j.id);
  perform private.log_event(p_by, p_at, 'payment', 'Variation of ' || private.inr(p_amount) || ' added by ' || private.staff_name(p_by)
            || ', due at ' || private.stage_label('job', p_due_stage), p_job => j.id, p_note => p_reason,
            p_ref_table => 'payment_steps', p_ref_id => ps.id, p_detail => jsonb_build_object('amount', p_amount, 'due_stage', p_due_stage));
  select * into ps from public.payment_steps where id = ps.id;
  return ps;
end $$;

-- Pay back credit to the customer (money.refund): never more than the credit (refund_over_credit). The
-- reference is the UTR, UPI reference or cheque number.
create or replace function private.receipt_refund(p_by uuid, p_at timestamptz, p_job uuid, p_amount numeric, p_mode text,
  p_reference text, p_reason text) returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  j public.jobs%rowtype := private.job_for_work(p_by, p_job);
  c public.collections%rowtype;
begin
  perform private.need(p_amount > 0, 'amount_required');
  perform private.need(p_mode in ('cash', 'upi', 'bank_transfer', 'cheque'), 'invalid_value');
  perform private.need(p_mode = 'cash' or nullif(btrim(p_reference), '') is not null, 'reference_required');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_amount <= private.job_credit(j.id), 'refund_over_credit');
  insert into public.collections (job_id, kind, payer, amount, mode, reference, state, state_at, collected_by, collected_at,
                                  verified_by, verified_at, note)
  values (j.id, 'refund', 'customer', -p_amount, p_mode, nullif(btrim(p_reference), ''), 'verified', p_at, p_by, p_at, p_by, p_at,
          btrim(p_reason))
  returning * into c;
  perform private.ledger_refresh(p_by, p_at, j.id);
  perform private.log_event(p_by, p_at, 'payment', 'Refunded ' || private.inr(p_amount) || ' by ' || private.mode_word(p_mode) || ' by '
            || private.staff_name(p_by) || ', receipt ' || c.receipt_no, p_job => j.id, p_note => p_reason,
            p_ref_table => 'collections', p_ref_id => c.id, p_detail => jsonb_build_object('amount', p_amount));
  return c;
end $$;

-- The date, time and collector of a due (as before; the ledger works out its status).
create or replace function private.payment_schedule(p_by uuid, p_at timestamptz, p_step uuid, p_collect_at timestamptz,
  p_collector uuid default null, p_reason text default null) returns public.payment_steps
language plpgsql security definer set search_path = public as $$
declare
  ps     public.payment_steps%rowtype;
  j      public.jobs%rowtype;
  v_name text;
begin
  select * into ps from public.payment_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, ps.job_id);
  perform private.need(private.can(p_by, 'money.all') or ps.collector_id = p_by
                       or private.on_job_as(p_by, j.id, 'sales_executive'), 'not_allowed');
  perform private.need(p_collector is null or p_collector = ps.collector_id or private.can(p_by, 'money.all'), 'not_allowed');
  perform private.need(ps.amount_paid < ps.amount_due, 'payment_done');
  perform private.need(p_collect_at > p_at, 'date_in_past');
  update public.payment_steps set collect_at = p_collect_at, collector_id = coalesce(p_collector, collector_id),
         promised_reason = nullif(btrim(p_reason), '')
   where id = ps.id returning * into ps;
  perform private.ledger_refresh(p_by, p_at, j.id);
  select name into v_name from public.customers where id = j.customer_id;
  perform private.tasks_cancel(p_by, p_at, 'New date set', p_ref_id => ps.id, p_kinds => array['collection']);
  perform private.task_new(p_by, p_at, 'collection', 'Collect ' || private.inr(ps.amount_due - ps.amount_paid) || ': ' || v_name
            || ', ' || j.job_no, p_collect_at, ps.collector_id, p_job => j.id, p_reason => ps.label, p_ref_table => 'payment_steps',
            p_ref_id => ps.id);
  perform private.log_event(p_by, p_at, 'payment', case when ps.promised_reason is not null then 'Promised for ' else 'Collection set for ' end
            || to_char(p_collect_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am') || ' with '
            || private.staff_name(ps.collector_id) || ': ' || ps.label, p_job => j.id, p_note => p_reason,
            p_ref_table => 'payment_steps', p_ref_id => ps.id);
  select * into ps from public.payment_steps where id = ps.id;
  return ps;
end $$;

-- Where a cheque or a demand draft is, hand to hand (as before). A reversed one has left the ledger.
create or replace function private.cheque_move(p_by uuid, p_at timestamptz, p_collection uuid, p_to text,
  p_details jsonb default '{}') returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  c     public.collections%rowtype;
  j     public.jobs%rowtype;
  d     jsonb := coalesce(p_details, '{}');
  v_pos jsonb := '{"with_executive": 1, "at_office": 2, "deposited": 3, "cleared": 4, "bounced": 4}';
begin
  select * into c from public.collections where id = p_collection for update;
  if not found then raise exception 'not_found'; end if;
  select * into j from public.jobs where id = c.job_id;
  perform private.need(private.money_access(p_by, c.job_id), 'not_allowed');
  perform private.need(c.mode in ('cheque', 'demand_draft') and p_to in ('at_office', 'deposited', 'cleared', 'bounced'), 'invalid_value');
  perform private.need(c.reverses is null and c.reversed_by is null and (v_pos->>p_to)::int > (v_pos->>c.state)::int, 'cheque_not_there');
  perform private.need(case when p_to in ('cleared', 'bounced') then private.can(p_by, 'money.all')
                            else private.can(p_by, 'money.all') or private.can(p_by, 'jobs.all') or c.held_by = p_by end, 'not_allowed');
  perform private.need(p_to <> 'deposited' or (nullif(btrim(d->>'deposit_bank'), '') is not null and d->>'deposit_on' is not null
                       and nullif(btrim(d->>'deposit_slip_path'), '') is not null), 'deposit_details_required');
  update public.collections set state = p_to, state_at = p_at,
         held_by = case when p_to = 'at_office' then p_by when p_to = 'deposited' then null else held_by end,
         deposit_bank = coalesce(d->>'deposit_bank', deposit_bank), deposit_on = coalesce((d->>'deposit_on')::date, deposit_on),
         deposit_slip_path = coalesce(d->>'deposit_slip_path', deposit_slip_path),
         verified_by = case when p_to = 'cleared' then p_by else verified_by end,
         verified_at = case when p_to = 'cleared' then p_at else verified_at end
   where id = c.id returning * into c;
  perform private.ledger_refresh(p_by, p_at, c.job_id);
  if p_to = 'bounced' then
    perform private.task_new(p_by, p_at, 'cheque_bounced', 'Cheque bounced: ' || j.job_no || ', ' || private.inr(c.amount), p_at,
              coalesce((select collector_id from public.payment_steps where id = c.step_id), c.collected_by), p_job => c.job_id,
              p_reason => 'A new date, cash or a fresh cheque', p_ref_table => 'collections', p_ref_id => c.id);
  end if;
  perform private.log_event(p_by, p_at, 'payment', case when c.mode = 'demand_draft' then 'Demand draft ' else 'Cheque ' end
            || c.cheque_no || ' ' || replace(p_to, '_', ' ') || ', by ' || private.staff_name(p_by), p_job => c.job_id,
            p_ref_table => 'collections', p_ref_id => c.id);
  return c;
end $$;

-- Cash, UPI and bank transfers are verified by the owner against the bank (receipts only: not a reversed
-- one, a reversing row or a refund).
create or replace function private.collection_verify(p_by uuid, p_at timestamptz, p_collection uuid) returns public.collections
language plpgsql security definer set search_path = public as $$
declare c public.collections%rowtype;
begin
  select * into c from public.collections where id = p_collection for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.state = 'collected' and c.kind <> 'refund' and c.reverses is null and c.reversed_by is null, 'not_to_verify');
  update public.collections set state = 'verified', state_at = p_at, verified_by = p_by, verified_at = p_at
   where id = c.id returning * into c;
  perform private.ledger_refresh(p_by, p_at, c.job_id);
  perform private.log_event(p_by, p_at, 'payment', 'Verified ' || private.inr(c.amount) || ' (receipt ' || c.receipt_no || ') by '
            || private.staff_name(p_by), p_job => c.job_id, p_ref_table => 'collections', p_ref_id => c.id);
  return c;
end $$;

-- The loan track (as before), and the bank gap: when the bank sanctions less than its planned dues, the
-- loan disbursements are worked out again from the sanction (the first part by bank_first_percent) and the
-- gap moves to the customer's margin money due, with a payment line. The subsidy is never a receipt.
create or replace function private.loan_save(p_by uuid, p_at timestamptz, p_job uuid, p_data jsonb default '{}',
  p_step_done boolean default false, p_note text default null) returns public.loans
language plpgsql security definer set search_path = public as $$
declare
  v_keys   text[] := array['bank', 'branch', 'officer_name', 'officer_phone', 'pre_check', 'e_token', 'sanction_amount',
                           'loan_account_no', 'sanctioned_on', 'bank_checked_on', 'wcr_sent_on', 'bank_visit_asked_on', 'next_check_on'];
  j        public.jobs%rowtype := private.job_for_work(p_by, p_job);
  l        public.loans%rowtype;
  v_in     jsonb;
  v_next   text;
  v_bank   numeric;
  v_gap    numeric;
  v_first  numeric;
  v_margin public.payment_steps%rowtype;
begin
  select * into l from public.loans where job_id = p_job for update;
  if not found then raise exception 'not_a_loan_job'; end if;
  perform private.need(private.can(p_by, 'jobs.loans') or private.can(p_by, 'jobs.all')
                       or private.on_job_as(p_by, p_job, 'sales_executive'), 'not_allowed');
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in from jsonb_each(coalesce(p_data, '{}')) where key = any (v_keys);
  execute format('update public.loans l set (%s) = (select %s from jsonb_populate_record(l, $1) x), updated_by = $2, updated_at = $3
                  where l.job_id = $4', array_to_string(v_keys, ', '), (select string_agg('x.' || k, ', ') from unnest(v_keys) k))
    using v_in, p_by, p_at, p_job;
  select * into l from public.loans where job_id = p_job;
  -- the bank gap
  v_bank := (select coalesce(sum(amount_due), 0) from public.payment_steps where job_id = p_job and payer = 'bank');
  if l.sanction_amount > 0 and l.sanction_amount < v_bank then
    v_gap := v_bank - l.sanction_amount;
    v_first := round(l.sanction_amount * coalesce((private.ops()->>'bank_first_percent')::numeric, 70) / 100);
    if (select count(*) from public.payment_steps where job_id = p_job and kind in ('bank_first', 'bank_last')) = 2 then
      update public.payment_steps set amount_due = case kind when 'bank_first' then v_first else l.sanction_amount - v_first end
       where job_id = p_job and kind in ('bank_first', 'bank_last');
    else
      update public.payment_steps set amount_due = l.sanction_amount where job_id = p_job and payer = 'bank';
    end if;
    select * into v_margin from public.payment_steps where job_id = p_job and kind = 'balance' for update;
    if found then
      update public.payment_steps set amount_due = amount_due + v_gap where id = v_margin.id;
    else
      insert into public.payment_steps (job_id, position, kind, label, payer, amount_due, due_stage, is_due, status, collector_id)
      values (p_job, case when exists (select 1 from public.payment_steps where job_id = p_job and position = 2) then
                       (select max(position) + 1 from public.payment_steps where job_id = p_job) else 2 end,
              'balance', 'Margin money before dispatch', 'customer', v_gap, 'payment',
              private.stage_pos('job', j.stage) >= private.stage_pos('job', 'payment'), 'not_due',
              (select staff_id from public.job_people where job_id = p_job and role = 'sales_executive' limit 1));
    end if;
    perform private.log_event(p_by, p_at, 'payment', 'The bank sanctioned ' || private.inr(l.sanction_amount) || ', '
              || private.inr(v_gap) || ' less than planned: the gap moves to the margin money', p_job => p_job,
              p_detail => jsonb_build_object('sanction', l.sanction_amount, 'bank_planned', v_bank, 'gap', v_gap));
    perform private.ledger_refresh(p_by, p_at, p_job);
  end if;
  if p_step_done then
    perform private.need(l.step <> 'done', 'loan_done');
    case l.step
      when 'pre_check' then update public.leads set loan_precheck_done = true where id = j.lead_id;
      when 'jan_samarth' then
        perform private.need(exists (select 1 from public.job_steps where job_id = p_job and recipe_key = 'portal_register'
                                      and status = 'done'), 'registration_first');
        perform private.need(l.e_token is not null, 'value_required');
      when 'branch_visit' then perform private.need(l.officer_name is not null, 'value_required');
      when 'sanction' then
        perform private.need(l.sanction_amount > 0 and l.loan_account_no is not null and l.bank_checked_on is not null,
                             'sanction_details_required');
      when 'wcr_bank_visit' then
        perform private.need(l.wcr_sent_on is not null and l.bank_visit_asked_on is not null, 'value_required');
      when 'bank_payments' then
        perform private.need(not exists (select 1 from public.payment_steps where job_id = p_job and payer = 'bank'
                                          and status <> 'verified'), 'bank_payments_open');
    end case;
    select key into v_next from public.stage_names where pipeline = 'loan'
       and position > private.stage_pos('loan', l.step) order by position limit 1;
    update public.loans set step = v_next,
           next_check_on = case when v_next = 'bank_payments' then private.local_day(p_at) + 3 else next_check_on end
     where job_id = p_job returning * into l;
    perform private.log_event(p_by, p_at, 'loan', 'Loan: ' || private.stage_label('loan', v_next) || ', moved by '
              || private.staff_name(p_by), p_job => p_job, p_note => p_note);
  end if;
  return l;
end $$;

-- The owner decides a cancel request (as before). What the customer had paid is the customer's side of the
-- ledger: the customer's and others' receipts (not bounced), less reversals and refunds, which are rows of
-- negative amount.
create or replace function private.job_decide_cancel(p_by uuid, p_at timestamptz, p_job uuid, p_cancel boolean,
  p_refund_amount numeric default null, p_refund_how text default null, p_refund_paid_on date default null,
  p_note text default null) returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
declare
  j      public.jobs%rowtype := private.job_for_work(p_by, p_job);
  c      public.job_cancellations%rowtype;
  v_paid numeric := (select coalesce(sum(amount), 0) from public.collections where job_id = p_job and payer <> 'bank'
                       and state <> 'bounced');
begin
  select * into c from public.job_cancellations where job_id = p_job and status = 'asked' for update;
  if not found then raise exception 'cancel_not_asked'; end if;
  perform private.need(p_refund_amount is null or (p_refund_amount >= 0 and p_refund_amount <= v_paid), 'refund_over_paid');
  if not p_cancel then
    update public.job_cancellations set status = 'kept', decided_by = p_by, decided_at = p_at, decision_note = nullif(btrim(p_note), '')
     where id = c.id returning * into c;
    update public.jobs set state = 'active' where id = p_job;
    perform private.log_event(p_by, p_at, 'cancel', 'The job goes on: decided by ' || private.staff_name(p_by), p_job => p_job,
              p_note => p_note, p_ref_table => 'job_cancellations', p_ref_id => c.id);
  else
    update public.job_cancellations set status = 'cancelled', decided_by = p_by, decided_at = p_at, decision_note = nullif(btrim(p_note), ''),
           paid_amount = v_paid, refund_amount = p_refund_amount, refund_how = nullif(btrim(p_refund_how), ''),
           refund_paid_on = p_refund_paid_on, kept_amount = v_paid - coalesce(p_refund_amount, 0)
     where id = c.id returning * into c;
    update public.jobs set state = 'cancelled' where id = p_job;
    perform private.tasks_cancel(p_by, p_at, 'Booking cancelled', p_job => p_job);
    if j.portal_app_no is not null or exists (select 1 from public.job_steps where job_id = p_job
                                               and recipe_key in ('agreement_sent', 'portal_register') and status = 'done') then
      perform private.task_new(p_by, p_at, 'cancel_paperwork', 'Cancel or close the application: ' || j.job_no
                || coalesce(' (' || j.portal_app_no || ')', ''), p_at + interval '1 day', private.first_with_role('doc_coordinator'),
                p_job => p_job, p_reason => 'Booking cancelled');
    end if;
    if exists (select 1 from public.job_steps where job_id = p_job and recipe_key = 'dispatch' and status = 'done') then
      perform private.task_new(p_by, p_at, 'stock_return', 'Return the stock against the dispatch list: ' || j.job_no,
                p_at + interval '1 day', private.first_with_role('inventory'), p_job => p_job, p_reason => 'Booking cancelled');
    end if;
    if p_refund_amount > 0 and p_refund_paid_on is null then
      perform private.task_new(p_by, p_at, 'refund', 'Refund ' || private.inr(p_refund_amount) || ': ' || j.job_no,
                p_at + interval '1 day', p_by, p_job => p_job, p_reason => coalesce(nullif(btrim(p_refund_how), ''), 'Refund to pay'),
                p_ref_table => 'job_cancellations', p_ref_id => c.id);
    end if;
    perform private.log_event(p_by, p_at, 'cancel', 'Booking cancelled by ' || private.staff_name(p_by) || ': ' || c.reason,
              p_job => p_job, p_note => p_note, p_ref_table => 'job_cancellations', p_ref_id => c.id);
  end if;
  perform private.notify(p_by, c.asked_by, 'cancel_decided', case when p_cancel then 'Cancelled: ' else 'Goes on: ' end || j.job_no,
            coalesce(p_note, ''), 'job_cancellations', c.id);
  return c;
end $$;

-- ============================================================ 12. Won
-- The payment plan agreed at booking (Module 4), worked out from the price, in the glossary's words.
create or replace function private.payment_plan(p_job uuid, p_price numeric, p_token numeric, p_bank numeric) returns void
language plpgsql security definer set search_path = public as $$
declare
  o       jsonb := private.ops();
  j       public.jobs%rowtype;
  v_exec  uuid;
  v_book  numeric;
  v_disp  numeric;
  v_first numeric;
begin
  select * into j from public.jobs where id = p_job;
  v_exec := (select staff_id from public.job_people where job_id = p_job and role = 'sales_executive' limit 1);
  perform private.plan_step(p_job, 1, 'token', 'Booking amount', 'customer', coalesce(p_token, 0), 'booking', v_exec);
  if j.pay_way = 'own_funds' then
    v_book := round(p_price * coalesce((o->'cash_plan'->>'booking')::numeric, 35) / 100);
    v_disp := round(p_price * coalesce((o->'cash_plan'->>'before_dispatch')::numeric, 50) / 100);
    perform private.plan_step(p_job, 2, 'booking', 'At booking', 'customer', greatest(0, v_book - coalesce(p_token, 0)), 'booking', v_exec);
    perform private.plan_step(p_job, 3, 'before_dispatch', 'Before dispatch', 'customer', v_disp, 'payment', v_exec);
    perform private.plan_step(p_job, 4, 'after_installation', 'After installation', 'customer', p_price - v_book - v_disp, 'solar_on', v_exec);
  else
    v_first := round(p_bank * coalesce((o->>'bank_first_percent')::numeric, 70) / 100);
    perform private.plan_step(p_job, 2, 'balance', 'Margin money before dispatch', 'customer', p_price - p_bank - coalesce(p_token, 0), 'payment', v_exec);
    perform private.plan_step(p_job, 3, 'bank_first', 'Loan disbursement 1', 'bank', v_first, 'installation', null);
    perform private.plan_step(p_job, 4, 'bank_last', 'Loan disbursement 2', 'bank', p_bank - v_first, 'installation', null);
  end if;
end $$;

-- Won (Module 1): as before, with Build 14's changes: every step takes its proof from the recipe; the DISCOM
-- corrections the lead already shows are added with their tasks at once (Name correction when the bill is
-- not in the applicant's name, on the lead or the survey; Load enhancement when the sanctioned load is below
-- the planned kW, the booked quote's system_kw, else the requirement's, else suggested_kw, or the survey
-- found the load short), so the work starts at booking; the name and load checks no longer make fix tasks;
-- the booking amount (the token) is a booking receipt in the ledger.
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
  select j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional,
         coalesce(r.staff_id, case when r.role_key = 'sales_exec' then v_exec else private.first_with_role(r.role_key) end), r.proof
    from public.job_step_recipe r
   where r.condition is null
     and not (p_variant = any (r.skip_for) or p_segment = any (r.skip_for))
     and case r.applies_to when 'all' then true when 'own_funds' then p_pay_way = 'own_funds'
                           when 'bank_loan' then p_pay_way = 'bank_loan' when 'dvvnl' then v.discom = 'DVVNL'
                           when 'no_survey' then v_surv.id is null else false end;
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
  -- name and the load have their own steps now.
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
  -- the lead's follow-ups stop (with the WhatsApp, meeting and find-the-number tasks of contract 4.2)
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

-- ============================================================ 13. lists: the job's money, the customer's referrals
-- The job's money at a glance, for whoever sees it: planned is the customer's dues, received what the
-- customer (or someone for them) paid that counts, due_now what is due and unpaid, credit what is left above
-- every due (both sides), refunded what was paid back; the bank's dues and receipts apart.
create view public.job_money with (security_invoker = true) as
select j.id as job_id,
       coalesce(d.planned, 0)::numeric(12, 2) as planned,
       coalesce(r.received, 0)::numeric(12, 2) as received,
       coalesce(d.due_now, 0)::numeric(12, 2) as due_now,
       (greatest(coalesce(r.received, 0) - coalesce(r.refunded, 0) - coalesce(d.paid, 0), 0)
        + greatest(coalesce(r.bank_received, 0) - coalesce(d.bank_paid, 0), 0))::numeric(12, 2) as credit,
       coalesce(r.refunded, 0)::numeric(12, 2) as refunded,
       coalesce(d.bank_planned, 0)::numeric(12, 2) as bank_planned,
       coalesce(r.bank_received, 0)::numeric(12, 2) as bank_received
  from public.jobs j
  left join lateral (
    select sum(ps.amount_due) filter (where ps.payer = 'customer') as planned,
           sum(greatest(ps.amount_due - ps.amount_paid, 0)) filter (where ps.payer = 'customer' and ps.is_due) as due_now,
           sum(ps.amount_paid) filter (where ps.payer = 'customer') as paid,
           sum(ps.amount_due) filter (where ps.payer = 'bank') as bank_planned,
           sum(ps.amount_paid) filter (where ps.payer = 'bank') as bank_paid
      from public.payment_steps ps where ps.job_id = j.id) d on true
  left join lateral (
    select sum(x.amount) filter (where x.payer <> 'bank' and x.kind <> 'refund' and x.state in ('collected', 'verified', 'cleared')) as received,
           -sum(x.amount) filter (where x.kind = 'refund') as refunded,
           sum(x.amount) filter (where x.payer = 'bank' and x.state in ('collected', 'verified', 'cleared')) as bank_received
      from public.collections x where x.job_id = j.id and x.reverses is null and x.reversed_by is null) r on true
 where public.can_see_money(j.id);

-- How many leads each customer brought (leads whose referrer is the customer) and how many were won. Counts
-- only, for every staff member: the referral step shows them on any job, also to people who do not see
-- those leads. It reads the leads as their owner, so it says nothing more than the two numbers.
create view public.customer_referrals as
select l.referrer_customer_id as customer_id, count(*)::int as leads, (count(*) filter (where l.status = 'won'))::int as won
  from public.leads l
 where l.referrer_customer_id is not null and public.current_staff_id() is not null
 group by l.referrer_customer_id;

revoke all on public.job_money, public.customer_referrals from anon, authenticated;
grant select on public.job_money, public.customer_referrals to authenticated;

-- ============================================================ 14. job files (Supabase Storage, private)
-- Step proof at <job id>/steps/<step id>/<name>.jpg and money photos at <job id>/money/<name>.jpg. Whoever
-- sees the job reads its files (the money folder: whoever sees its money) and uploads into its folder.
do $do$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('job-files', 'job-files', false, 5242880, array['image/jpeg']) on conflict (id) do nothing;
    create policy job_files_read on storage.objects for select to authenticated using (
      bucket_id = 'job-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        when (storage.foldername(name))[2] = 'money' then public.can_see_money(((storage.foldername(name))[1])::uuid)
        else public.can_see_job(((storage.foldername(name))[1])::uuid) end);
    create policy job_files_upload on storage.objects for insert to authenticated with check (
      bucket_id = 'job-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_see_job(((storage.foldername(name))[1])::uuid) end);
    create policy job_files_replace on storage.objects for update to authenticated using (
      bucket_id = 'job-files' and case
        when coalesce((storage.foldername(name))[1], '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then false
        else public.can_see_job(((storage.foldername(name))[1])::uuid) end);
  end if;
end
$do$;

-- ============================================================ 15. what the app calls
create function public.job_step_done(p_step uuid, p_value text default null, p_note text default null,
  p_proof_path text default null, p_values jsonb default null) returns public.job_steps
language sql security definer set search_path = public as $$
  select private.job_step_done(public.current_staff_id(), now(), p_step, p_value, p_note, p_proof_path, p_values)
$$;

create or replace function public.job_step_undo(p_step uuid) returns public.job_steps
language sql security definer set search_path = public as $$
  select private.job_step_undo(public.current_staff_id(), now(), p_step)
$$;

create or replace function public.job_step_reopen(p_step uuid, p_reason text) returns public.job_steps
language sql security definer set search_path = public as $$
  select private.job_step_reopen(public.current_staff_id(), now(), p_step, p_reason)
$$;

create or replace function public.job_step_add(p_job uuid, p_key text, p_reason text) returns public.job_steps
language sql security definer set search_path = public as $$
  select private.job_step_add(public.current_staff_id(), now(), p_job, p_key, p_reason)
$$;

create function public.recipe_step_update(p_key text, p_title text, p_role text, p_staff uuid, p_due_days int,
  p_optional boolean, p_move_open boolean default true, p_kind text default null, p_proof jsonb default null)
returns public.job_step_recipe
language sql security definer set search_path = public as $$
  select * from private.recipe_step_update(public.current_staff_id(), now(), p_key, p_title, p_role, p_staff, p_due_days,
                                           p_optional, p_move_open, p_kind, p_proof)
$$;

create function public.recipe_step_add(p_stage text, p_title text, p_kind text, p_role text, p_staff uuid,
  p_due_days int, p_optional boolean default false, p_applies_to text default 'all', p_after text default null,
  p_proof jsonb default '[]') returns public.job_step_recipe
language sql security definer set search_path = public as $$
  select * from private.recipe_step_add(public.current_staff_id(), now(), p_stage, p_title, p_kind, p_role, p_staff, p_due_days,
                                        p_optional, p_applies_to, p_after, p_proof)
$$;

create or replace function public.receipt_record(p_job uuid, p_amount numeric, p_mode text, p_kind text,
  p_payer text default 'customer', p_details jsonb default '{}', p_step uuid default null) returns public.collections
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('money.collect') or public.has_right('money.all') or public.has_right('jobs.loans')) then
    raise exception 'not_allowed';
  end if;
  return private.receipt_record(public.current_staff_id(), now(), p_job, p_amount, p_mode, p_kind, p_payer, p_details, p_step);
end $$;

create or replace function public.receipt_reverse(p_collection uuid, p_reason text) returns public.collections
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('money.all') then raise exception 'not_allowed'; end if;
  return private.receipt_reverse(public.current_staff_id(), now(), p_collection, p_reason);
end $$;

create or replace function public.payment_variation_add(p_job uuid, p_amount numeric, p_reason text, p_due_stage text)
returns public.payment_steps
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('money.all') then raise exception 'not_allowed'; end if;
  return private.payment_variation_add(public.current_staff_id(), now(), p_job, p_amount, p_reason, p_due_stage);
end $$;

create or replace function public.receipt_refund(p_job uuid, p_amount numeric, p_mode text, p_reference text, p_reason text)
returns public.collections
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('money.refund') then raise exception 'not_allowed'; end if;
  return private.receipt_refund(public.current_staff_id(), now(), p_job, p_amount, p_mode, p_reference, p_reason);
end $$;

-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['job_step_done', 'job_step_undo', 'job_step_reopen', 'job_step_add',
              'recipe_step_update', 'recipe_step_add', 'receipt_record', 'receipt_reverse', 'payment_variation_add', 'receipt_refund'])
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
revoke all on table private.job_marks from public, anon, authenticated;

-- ============================================================ 16. running jobs
-- The old fix step's open copies go; running jobs not past Solar ON get the referral step (with its task on
-- those in Solar ON now); and the ledger works out every job's dues and milestones once.
select private.retire_discom_fixes(null, now());

do $do$
declare
  r public.job_step_recipe%rowtype;
  j public.jobs%rowtype;
  v_step uuid;
begin
  select * into r from public.job_step_recipe where key = 'referral_ask';
  for j in select * from public.jobs where state <> 'cancelled' and private.stage_pos('job', stage) <= private.stage_pos('job', 'solar_on')
              and not exists (select 1 from public.job_steps s where s.job_id = jobs.id and s.recipe_key = 'referral_ask') loop
    insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, proof)
    values (j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id), r.proof)
    returning id into v_step;
    perform private.step_task(null, now(), v_step);
  end loop;
  for j in select * from public.jobs loop
    perform private.ledger_refresh(null, now(), j.id);
  end loop;
end
$do$;
