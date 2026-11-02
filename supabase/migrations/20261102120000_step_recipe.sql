-- Arka: the step recipe (sprint 3a). Settings shows every job stage with its steps. Whoever holds
-- Settings changes who does a step (a role, or one named person), in how many days, whether it is
-- only needed sometimes, and its words; adds the team's own steps, and takes them out again. Arka's own
-- steps (the rules know them by key) stay, so nothing a rule waits for can go missing.
-- A change reaches the running jobs: a new owner takes over the open steps and their tasks, a new step
-- joins the jobs that have not passed its stage (with a task when the job is in that stage now), and a
-- step taken out leaves the jobs where it is still open. Done steps stay as they are.

alter table public.job_step_recipe add column custom boolean not null default false;

-- 'off': taken out of the recipe; new jobs no longer get it, past jobs keep their record of it
alter table public.job_step_recipe drop constraint if exists job_step_recipe_applies_to_check;
alter table public.job_step_recipe add constraint job_step_recipe_applies_to_check
  check (applies_to in ('all', 'own_funds', 'bank_loan', 'dvvnl', 'no_survey', 'off'));

-- Writes go through the functions below.
drop policy if exists recipe_write on public.job_step_recipe;
revoke insert, update, delete on public.job_step_recipe from authenticated;

-- ============================================================ helpers
-- Where a job stage sits in the order (Booking 1 to Service 9).
create or replace function private.job_stage_pos(p_stage text) returns int
language sql stable set search_path = public as $$
  select position from public.stage_names where pipeline = 'job' and key = p_stage
$$;

-- Who does a step on a job: the named person while they are active, else the job's own sales executive
-- for sales_exec, else the first active person with the role.
create or replace function private.step_owner_for(p_job uuid, p_role text, p_staff uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select s.id from public.staff s where s.id = p_staff and s.active),
    case when p_role = 'sales_exec' then
      (select p.staff_id from public.job_people p join public.staff s on s.id = p.staff_id
        where p.job_id = p_job and p.role = 'sales_executive' and s.active order by p.added_at limit 1)
    end,
    private.first_with_role(p_role))
$$;

-- Whether a step belongs on a job: its pay way, its DVVNL, its variant (the same test as at booking).
create or replace function private.step_fits(j public.jobs, r public.job_step_recipe) returns boolean
language sql stable set search_path = public as $$
  select not (j.variant = any (r.skip_for) or j.segment = any (r.skip_for))
     and case r.applies_to when 'all' then true
                           when 'own_funds' then j.pay_way = 'own_funds'
                           when 'bank_loan' then j.pay_way = 'bank_loan'
                           when 'dvvnl' then j.discom = 'DVVNL'
                           else false end
$$;

-- The task for one open step of a job in that step's stage, due as at stage entry (private.stage_tasks).
create or replace function private.step_task(p_by uuid, p_at timestamptz, p_step uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  s     record;
  v_due timestamptz;
begin
  select st.id, st.kind, st.title, st.owner_id, st.stage, st.job_id, r.due_days, j.job_no, c.name
    into s
    from public.job_steps st
    join public.job_step_recipe r on r.key = st.recipe_key
    join public.jobs j on j.id = st.job_id
    join public.customers c on c.id = j.customer_id
   where st.id = p_step and st.status = 'todo' and j.stage = st.stage;
  if not found or s.owner_id is null then return; end if;
  if exists (select 1 from public.tasks where ref_table = 'job_steps' and ref_id = s.id and status = 'open') then return; end if;
  v_due := case s.kind
             when 'check' then private.local_at(private.local_day(p_at) + s.due_days,
                                                coalesce((private.crm()->>'follow_up_time')::time, '11:00'))
             when 'ask' then p_at
             else p_at + make_interval(days => s.due_days) end;
  if s.kind = 'check' then update public.job_steps set next_check_on = private.local_day(v_due) where id = s.id; end if;
  perform private.task_new(p_by, p_at, 'job_step', s.title || ': ' || s.job_no || ', ' || s.name, v_due, s.owner_id,
            p_job => s.job_id, p_reason => private.stage_label('job', s.stage), p_ref_table => 'job_steps', p_ref_id => s.id);
end $$;

create or replace function private.recipe_checks(p_title text, p_role text, p_staff uuid, p_due_days int) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  perform private.need(length(btrim(coalesce(p_title, ''))) between 1 and 120, 'title_required');
  perform private.need(exists (select 1 from public.roles where key = p_role), 'unknown_role');
  perform private.need(p_staff is null or exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  perform private.need(p_due_days between 0 and 180, 'invalid_value');
end $$;

-- ============================================================ the actions
-- Change a step: its words, whose it is (a role, and optionally one named person in its place), its days
-- and whether it is only needed sometimes. With p_move_open the open steps on running jobs, and their
-- tasks, go to the new owner.
create or replace function private.recipe_step_update(p_by uuid, p_at timestamptz, p_key text, p_title text, p_role text,
  p_staff uuid, p_due_days int, p_optional boolean, p_move_open boolean default true) returns public.job_step_recipe
language plpgsql security definer set search_path = public as $$
declare
  v_old public.job_step_recipe%rowtype;
  r     public.job_step_recipe%rowtype;
  s     record;
  v_to  uuid;
  n     int := 0;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  select * into v_old from public.job_step_recipe where key = p_key and applies_to <> 'off' for update;
  if not found then raise exception 'not_found'; end if;
  perform private.recipe_checks(p_title, p_role, p_staff, p_due_days);
  update public.job_step_recipe set title = btrim(p_title), role_key = p_role, staff_id = p_staff, due_days = p_due_days,
         optional = coalesce(p_optional, optional)
   where key = p_key returning * into r;
  -- the open copies on jobs read the same
  update public.job_steps set title = r.title, optional = r.optional where recipe_key = r.key and status = 'todo';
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
                             'optional', r.optional, 'moved_open', n));
  return r;
end $$;

-- Add one of the team's own steps to a stage, after p_after (a step of that stage) or at its end. Running
-- jobs that have not passed the stage get it; those in the stage now get its task.
create or replace function private.recipe_step_add(p_by uuid, p_at timestamptz, p_stage text, p_title text, p_kind text,
  p_role text, p_staff uuid, p_due_days int, p_optional boolean default false, p_applies_to text default 'all',
  p_after text default null) returns public.job_step_recipe
language plpgsql security definer set search_path = public as $$
declare
  v_here  int := private.job_stage_pos(p_stage);
  v_title text := btrim(coalesce(p_title, ''));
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
  insert into public.job_step_recipe (key, stage, position, kind, title, role_key, staff_id, applies_to, optional, due_days, custom)
  values (v_key, p_stage, v_pos + 1, p_kind, v_title, p_role, p_staff, coalesce(p_applies_to, 'all'), coalesce(p_optional, false),
          p_due_days, true)
  returning * into r;
  -- the copies on jobs keep the recipe's order
  update public.job_steps s set position = x.position
    from public.job_step_recipe x where x.key = s.recipe_key and x.stage = p_stage and s.position is distinct from x.position;
  for j in select * from public.jobs where state <> 'cancelled' and private.job_stage_pos(stage) <= v_here loop
    if private.step_fits(j, r) then
      insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id)
      values (j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, private.step_owner_for(j.id, r.role_key, r.staff_id))
      returning id into v_step;
      perform private.step_task(p_by, p_at, v_step);
    end if;
  end loop;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'recipe.added', 'job_step_recipe',
          jsonb_build_object('key', r.key, 'stage', r.stage, 'title', r.title, 'role', r.role_key, 'staff', r.staff_id));
  return r;
end $$;

-- Take one of the team's own steps out: it leaves the jobs where it is still open (their tasks close),
-- and new jobs no longer get it. Jobs where it was done keep it.
create or replace function private.recipe_step_remove(p_by uuid, p_at timestamptz, p_key text) returns void
language plpgsql security definer set search_path = public as $$
declare
  r public.job_step_recipe%rowtype;
begin
  perform private.need(private.can(p_by, 'settings.edit'), 'not_allowed');
  select * into r from public.job_step_recipe where key = p_key and applies_to <> 'off' for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(r.custom, 'built_in_step');
  update public.tasks t set status = 'cancelled', outcome = 'Taken out of the steps', done_by = p_by, done_at = p_at
    from public.job_steps s
   where t.ref_table = 'job_steps' and t.ref_id = s.id and t.status = 'open' and s.recipe_key = r.key and s.status = 'todo';
  delete from public.job_steps where recipe_key = r.key and status = 'todo';
  if exists (select 1 from public.job_steps where recipe_key = r.key) then
    update public.job_step_recipe set applies_to = 'off' where key = r.key;
  else
    delete from public.job_step_recipe where key = r.key;
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, detail)
  values (p_at, p_by, 'recipe.removed', 'job_step_recipe', jsonb_build_object('key', r.key, 'title', r.title));
end $$;

-- A role used only by steps taken out of the recipe can be removed (the roles editor's rule, kept).
create or replace function private.role_remove(p_by uuid, p_at timestamptz, p_role uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  r public.roles%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  select * into r from public.roles where id = p_role for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(not r.is_system, 'system_role');
  perform private.need(not exists (select 1 from public.staff_roles where role_id = r.id), 'role_in_use');
  perform private.need(not exists (select 1 from public.job_step_recipe where role_key = r.key and applies_to <> 'off'), 'role_has_steps');
  delete from public.roles where id = r.id;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'role.removed', 'roles', r.id, jsonb_build_object('name', r.name));
end $$;

-- ============================================================ what the app calls
create or replace function public.recipe_step_update(p_key text, p_title text, p_role text, p_staff uuid, p_due_days int,
  p_optional boolean, p_move_open boolean default true) returns public.job_step_recipe
language sql security definer set search_path = public as $$
  select * from private.recipe_step_update(public.current_staff_id(), now(), p_key, p_title, p_role, p_staff, p_due_days,
                                           p_optional, p_move_open)
$$;

create or replace function public.recipe_step_add(p_stage text, p_title text, p_kind text, p_role text, p_staff uuid,
  p_due_days int, p_optional boolean default false, p_applies_to text default 'all', p_after text default null)
returns public.job_step_recipe
language sql security definer set search_path = public as $$
  select * from private.recipe_step_add(public.current_staff_id(), now(), p_stage, p_title, p_kind, p_role, p_staff, p_due_days,
                                        p_optional, p_applies_to, p_after)
$$;

create or replace function public.recipe_step_remove(p_key text) returns void
language sql security definer set search_path = public as $$
  select private.recipe_step_remove(public.current_staff_id(), now(), p_key)
$$;
