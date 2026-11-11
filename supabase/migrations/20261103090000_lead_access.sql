-- Arka Build 14 (db-leads, contract 4.1): who sees and works a lead, and rights given to one person.
--
-- The rules in plain words:
--   * A right is ticked on a role (scope role) or switched on for one person (scope person). Two person
--     rights let someone follow the sales team without working their leads: Watch the sales team's leads
--     (read only, with Remind, Help when asked and Give to someone else) and Watch the sales team's tasks
--     (their day, from leads and from jobs). New leads is a role right: every new and unassigned lead comes
--     to its holder first (the telecaller), who gives it to an executive (note 21 and note 22).
--   * The owner role always keeps Every lead, Every job, All money, People and roles, and Settings (note 3).
--   * Lead access has three levels. Full: works the lead (every change needs it). Watch: reads everything
--     on the lead. Site: the installer of a technical check, who needs the address. Being the telecaller
--     gives nothing once the lead has an owner.
--   * Being the telecaller on a job no longer opens the job (note 2); the lead's job line says where it is.
--   * Every new lead lands with the telecaller, unless someone who gives leads names its owner.
-- The pattern is the earlier migrations': staff never write tables; every change is a function in private
-- that takes the person and the time, reached through a public function. supabase/SCHEMA.md is the contract.

-- ============================================================ 1. the rights: role or person, kept by the owner
alter table public.rights
  add column scope text not null default 'role' check (scope in ('role', 'person')),   -- role: ticked on a role; person: one person
  add column owner_locked boolean not null default false;                              -- the owner role always keeps it

insert into public.rights (key, area, position, label, detail, scope) values
 ('leads.new',   'leads', 2, 'New leads',
  'Every new and unassigned lead comes to you first, and you give it to an executive', 'role'),
 ('leads.watch', 'leads', 8, 'Watch the sales team''s leads',
  'Every lead of the people who work leads, read only, with Remind, Help when asked and Give to someone else', 'person'),
 ('tasks.watch', 'team',  3, 'Watch the sales team''s tasks',
  'Their tasks from leads and from jobs, their day and their end of day report', 'person')
on conflict (key) do nothing;

update public.rights set owner_locked = true
 where key in ('leads.all', 'jobs.all', 'money.all', 'people.manage', 'settings.edit');

-- ============================================================ 2. rights given to one person
create table public.staff_rights (
  staff_id   uuid not null references public.staff(id) on delete cascade,
  right_key  text not null references public.rights(key),
  given_by   uuid references public.staff(id),
  given_at   timestamptz not null default now(),
  primary key (staff_id, right_key)
);

alter table public.staff_rights enable row level security;
create policy staff_rights_read on public.staff_rights for select to authenticated using (public.current_staff_id() is not null);
revoke all on public.staff_rights from anon, authenticated;
grant select on public.staff_rights to authenticated;

-- Today's holders move to the new rights: the Telecaller role takes New leads in place of the sales team's
-- leads; everyone who followed the sales team through a role watches its tasks, and everyone who held the
-- sales team's leads watches its leads (Anjali keeps today's view, both switches on).
insert into public.staff_rights (staff_id, right_key)
select distinct sr.staff_id, x.new_key
  from public.staff_roles sr
  join public.roles r on r.id = sr.role_id
  join (values ('leads.sales_team', 'leads.watch'), ('team.follow', 'tasks.watch')) as x(old_key, new_key) on x.old_key = any (r.rights)
on conflict do nothing;

-- (each role's rights stay in the catalogue's order, as role_save keeps them)
update public.roles r set rights = array(
    select k.key from public.rights k
     where k.key = any (array(select case when u.x = 'leads.sales_team' then 'leads.new' else u.x end
                                from unnest(r.rights) as u(x) where u.x <> 'team.follow'))
     order by array_position(array['leads', 'jobs', 'money', 'team'], k.area), k.position)
 where r.rights && array['leads.sales_team', 'team.follow'];

delete from public.rights where key in ('leads.sales_team', 'team.follow');

-- The owner role holds every locked right again (note 3: unticking Every job on the owner left nobody in Jobs).
update public.roles r set rights = array(select k.key from public.rights k
                                          where k.key = any (r.rights) or k.owner_locked
                                          order by array_position(array['leads', 'jobs', 'money', 'team'], k.area), k.position)
 where r.key = 'owner'
   and not (r.rights @> (select array_agg(key) from public.rights where owner_locked));

-- ============================================================ 3. what a person holds: role rights and person rights
-- Every rule asks these, so a right switched on for one person counts everywhere a role right does.
create or replace function private.can(p_staff uuid, p_right text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                   join public.roles r on r.id = sr.role_id
                  where s.id = p_staff and s.active and p_right = any (r.rights))
      or exists (select 1 from public.staff s join public.staff_rights x on x.staff_id = s.id
                  where s.id = p_staff and s.active and x.right_key = p_right)
$$;

create or replace function public.has_right(p_right text) returns boolean
language sql stable security definer set search_path = public as $$
  select private.can(public.current_staff_id(), p_right)
$$;

create or replace function private.first_with_right(p_right text) returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s where s.active and private.can(s.id, p_right) order by s.name, s.id limit 1
$$;

-- Whether someone works leads (an executive or the telecaller): whose leads and tasks the watchers follow.
create or replace function private.works_leads(p_staff uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_staff is not null and (private.can(p_staff, 'leads.assigned') or private.can(p_staff, 'leads.new'))
$$;

-- A text that is a uuid, else null (for settings read from JSON).
create or replace function private.as_uuid(p text) returns uuid
language sql immutable as $$
  select case when p ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then p::uuid end
$$;

-- ============================================================ 4. the roles editor and the person switches
-- A role holds only role rights, kept in the catalogue's order; the owner role keeps its locked rights
-- (owner_keeps_rights). Person rights are switched on one person with staff_set_right (unknown_right here).
create or replace function private.role_save(p_by uuid, p_at timestamptz, p_role uuid, p_name text, p_rights text[])
returns public.roles language plpgsql security definer set search_path = public as $$
declare
  v_name   text := btrim(coalesce(p_name, ''));
  v_rights text[] := coalesce(p_rights, '{}');
  v_key    text;
  r        public.roles%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  perform private.need(length(v_name) between 1 and 40, 'name_required');
  perform private.need(v_rights <@ (select coalesce(array_agg(key), '{}') from public.rights where scope = 'role'), 'unknown_right');
  perform private.need(not exists (select 1 from public.roles where lower(name) = lower(v_name) and id is distinct from p_role),
                       'name_taken');
  v_rights := array(select k.key from public.rights k where k.key = any (v_rights)
                     order by array_position(array['leads', 'jobs', 'money', 'team'], k.area), k.position);
  if p_role is not null then
    select key into v_key from public.roles where id = p_role for update;
    if not found then raise exception 'not_found'; end if;
    perform private.need(v_key <> 'owner' or v_rights @> (select coalesce(array_agg(key), '{}') from public.rights where owner_locked),
                         'owner_keeps_rights');
  end if;
  if p_role is null then
    insert into public.roles (key, name, rights, position)
    values (private.role_key_for(v_name), v_name, v_rights, coalesce((select max(position) from public.roles), 0) + 1)
    returning * into r;
  else
    update public.roles set name = v_name, rights = v_rights where id = p_role returning * into r;
  end if;
  perform private.team_guard(p_by);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, case when p_role is null then 'role.added' else 'role.changed' end, 'roles', r.id,
          jsonb_build_object('name', r.name, 'rights', to_jsonb(r.rights)));
  return r;
end $$;

-- Switches a person right (Watch the sales team's leads, or tasks) on or off for one active person.
create or replace function private.staff_set_right(p_by uuid, p_at timestamptz, p_staff uuid, p_right text, p_on boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_name text;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  perform private.need(exists (select 1 from public.rights where key = p_right and scope = 'person'), 'unknown_right');
  select name into v_name from public.staff where id = p_staff and active;
  if not found then raise exception 'not_staff'; end if;
  perform private.need(p_on is not null, 'invalid_value');
  if p_on then
    insert into public.staff_rights (staff_id, right_key, given_by, given_at) values (p_staff, p_right, p_by, p_at)
    on conflict (staff_id, right_key) do nothing;
  else
    delete from public.staff_rights where staff_id = p_staff and right_key = p_right;
  end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.right', 'staff', p_staff, jsonb_build_object('name', v_name, 'right', p_right, 'on', p_on));
end $$;

-- ============================================================ 5. leave cover on tasks (used by lead access)
-- The backup who covers a task today (apply_cover, in the next migration, sets them; checking in ends them).
alter table public.tasks
  add column cover_id    uuid references public.staff(id),
  add column cover_until timestamptz;

-- The tasks that chase the customer (calls and chats): they stop when a lead is given, closed or nurtured.
create or replace function private.follow_up_kinds() returns text[]
language sql immutable as $$
  select array['first_call', 'understand_call', 'follow_up', 'call_back', 'whatsapp', 'find_number']
$$;

-- ============================================================ 6. who sees what
-- Lead access: full (works the lead), watch (reads all of it) or site (an installer's technical check).
--   full: Every lead; the owner; a helper; the person an open help request on the lead is addressed to; the
--         owner, a helper or today's cover of an open task on it (any kind but a technical check); and,
--         while the lead has no owner, its telecaller or anyone holding New leads.
--   watch: Watch the sales team's leads, on a lead whose owner works leads (open or closed).
--   site: an installer with a technical check on it (the address, nothing of the sales history).
create or replace function private.lead_access(p_staff uuid, p_lead uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p_staff is null or l.id is null then null
    when private.can(p_staff, 'leads.all') or l.owner_id = p_staff then 'full'
    when l.owner_id is null and (l.telecaller_id = p_staff or private.can(p_staff, 'leads.new')) then 'full'
    when exists (select 1 from public.lead_helpers h where h.lead_id = l.id and h.staff_id = p_staff) then 'full'
    when exists (select 1 from public.help_requests r where r.lead_id = l.id and r.status = 'open' and r.to_staff = p_staff) then 'full'
    when exists (select 1 from public.tasks t
                  where t.lead_id = l.id and t.status = 'open' and t.kind <> 'site_check'
                    and (t.owner_id = p_staff or (t.cover_id = p_staff and t.cover_until > now())
                         or exists (select 1 from public.task_helpers th where th.task_id = t.id and th.staff_id = p_staff))) then 'full'
    when l.owner_id is not null and private.can(p_staff, 'leads.watch') and private.works_leads(l.owner_id) then 'watch'
    when private.can(p_staff, 'site_checks.do') and exists (select 1 from public.site_checks c
          where c.lead_id = l.id and c.installer_id = p_staff and c.status <> 'cancelled') then 'site'
  end
  from (select p_lead as want) w left join public.leads l on l.id = w.want
$$;

-- Jobs: as before, but being the telecaller on a job no longer opens it (note 2).
create or replace function private.job_access(p_staff uuid, p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_staff is not null and exists (select 1 from public.jobs j where j.id = p_job and (
       private.can(p_staff, 'jobs.all')
    or (private.can(p_staff, 'jobs.loans') and j.pay_way = 'bank_loan')
    or exists (select 1 from public.job_people p where p.job_id = j.id and p.staff_id = p_staff and p.role <> 'telecaller')
    or exists (select 1 from public.job_steps s where s.job_id = j.id and s.owner_id = p_staff)
    or exists (select 1 from public.tasks t left join public.task_helpers th on th.task_id = t.id
                where t.job_id = j.id and (t.owner_id = p_staff or th.staff_id = p_staff))
    or exists (select 1 from public.service_tickets k where k.job_id = j.id and k.owner_id = p_staff)))
$$;

-- Tasks: your own, one you help on, or cover today; the tasks of a lead you see (full or watch); the tasks
-- of a job you see (money tasks with money rights); and with Watch the sales team's tasks, every task whose
-- owner works leads. Seeing a job task does not open its job.
create or replace function private.task_access(p_staff uuid, p_task uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_staff is not null and exists (select 1 from public.tasks t where t.id = p_task and (
       t.owner_id = p_staff
    or (t.cover_id = p_staff and t.cover_until > now())
    or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_staff)
    or (t.lead_id is not null and private.lead_access(p_staff, t.lead_id) in ('full', 'watch'))
    or (t.job_id is not null and private.job_access(p_staff, t.job_id)
        and (t.filter_group <> 'money' or private.money_access(p_staff, t.job_id)))
    or (t.owner_id is not null and private.can(p_staff, 'tasks.watch') and private.works_leads(t.owner_id))))
$$;

-- For the signed-in login, for row security: p_full asks for the sales history (full or watch); without
-- it any level counts.
create or replace function public.can_see_lead(p_lead uuid, p_full boolean default false) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(case when p_full then private.lead_access(public.current_staff_id(), p_lead) in ('full', 'watch')
                       else private.lead_access(public.current_staff_id(), p_lead) is not null end, false)
$$;

create or replace function public.can_see_task(p_task uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.task_access(public.current_staff_id(), p_task)
$$;

create or replace function public.can_see_job(p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.job_access(public.current_staff_id(), p_job)
$$;

-- The job made from a won lead, for the line "Won · Job 1043 · Installation"; can_open says whether this
-- person may open it (the telecaller sees the line, not the job).
create or replace function public.lead_jobs(p_lead uuid)
returns table (job_id uuid, job_no text, stage text, stage_name text, state text, can_open boolean)
language sql stable security definer set search_path = public as $$
  select j.id, j.job_no, j.stage, private.stage_label('job', j.stage), j.state, private.job_access(public.current_staff_id(), j.id)
    from public.jobs j
   where j.lead_id = p_lead and public.can_see_lead(p_lead, true)
   order by j.booked_at
$$;

-- ============================================================ 7. tasks and next steps on a lead with no owner
-- A lead task with nobody named goes to whoever works the lead: its owner, else its telecaller. Only a quote
-- task waits with nobody on it (the office queue).
create or replace function private.task_new(p_by uuid, p_at timestamptz, p_kind text, p_title text, p_due timestamptz,
  p_owner uuid, p_lead uuid default null, p_job uuid default null, p_reason text default null,
  p_ref_table text default null, p_ref_id uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v       uuid;
  v_owner uuid := p_owner;
begin
  if v_owner is null and p_lead is not null and p_kind <> 'quote' then
    select coalesce(owner_id, telecaller_id) into v_owner from public.leads where id = p_lead;
  end if;
  insert into public.tasks (kind, title, reason, lead_id, job_id, ref_table, ref_id, owner_id, due_at, created_by, created_at)
  values (p_kind, p_title, p_reason, p_lead, p_job, p_ref_table, p_ref_id, v_owner, p_due, p_by, p_at)
  returning id into v;
  perform private.notify(p_by, v_owner, 'task', p_title, p_reason, 'tasks', v);
  return v;
end $$;

-- Who a next step belongs to: the person writing it when they own or help on the lead, or while it has no
-- owner and they are its telecaller (or hold New leads); otherwise the owner, else the telecaller.
create or replace function private.next_step_owner(p_by uuid, p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select case
    when l.owner_id = p_by or exists (select 1 from public.lead_helpers h where h.lead_id = l.id and h.staff_id = p_by) then p_by
    when l.owner_id is null and (l.telecaller_id = p_by or private.can(p_by, 'leads.new')) then p_by
    else coalesce(l.owner_id, l.telecaller_id) end
    from public.leads l where l.id = p_lead
$$;

-- ============================================================ 8. a new lead lands with the telecaller (note 21)
-- The telecaller of a new lead: the person adding it when they hold New leads; else the default telecaller
-- in Settings (crm.default_telecaller) when that is an active holder; else the active holder with the
-- fewest open unassigned leads.
create or replace function private.lead_telecaller(p_by uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    case when private.can(p_by, 'leads.new') then p_by end,
    (select s.id from public.staff s
      where s.id = private.as_uuid(private.crm()->>'default_telecaller') and s.active and private.can(s.id, 'leads.new')),
    (select s.id from public.staff s
      where s.active and private.can(s.id, 'leads.new')
      order by (select count(*) from public.leads l where l.telecaller_id = s.id and l.owner_id is null and l.status = 'open'),
               s.name, s.id
      limit 1))
$$;

-- New lead: from Add a lead, a call, a walk-in or the website function. A number that already has an open
-- or Nurture lead stops with duplicate_phone (the detail is that lead's id). Someone who gives leads may name
-- its owner; otherwise the lead has no owner and lands with the telecaller, whose first call is due in 5
-- minutes of office time and who gets a new_lead push. Whoever added it, if not the telecaller, gets no
-- access: the timeline says who added it. With nobody holding New leads, the person adding it keeps it.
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
  if v_owner is null and v_tele is null then v_owner := p_by; end if;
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
  perform private.log_event(p_by, p_at, 'created', 'New lead from ' || private.word(v.source) || ', added by ' || private.staff_name(p_by)
            || case when v_owner is not null and v_owner <> p_by then ', given to ' || private.staff_name(v_owner)
                    when v_owner is null and v_tele <> p_by then ', with ' || private.staff_name(v_tele) else '' end,
            p_lead => v.id, p_detail => jsonb_build_object('owner', v_owner, 'telecaller', v_tele));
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

-- ============================================================ 9. the lead actions that named the old rights
-- Ask for help: the request goes to the lead's telecaller by default, else to someone holding New leads.
create or replace function private.help_ask(p_by uuid, p_at timestamptz, p_lead uuid, p_message text,
  p_asks text[] default '{}', p_to uuid default null) returns public.help_requests
language plpgsql security definer set search_path = public as $$
declare
  v    public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_to uuid := coalesce(p_to, v.telecaller_id, private.first_with_right('leads.new'));
  r    public.help_requests%rowtype;
begin
  perform private.need(v_to is not null and v_to <> p_by, 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = v_to and active), 'not_staff');
  perform private.need(not exists (select 1 from public.help_requests where lead_id = p_lead and status = 'open'), 'help_already_open');
  insert into public.help_requests (lead_id, from_staff, to_staff, message, asks, created_at)
  values (p_lead, p_by, v_to, btrim(p_message), coalesce(p_asks, '{}'), p_at) returning * into r;
  insert into public.lead_helpers (lead_id, staff_id, added_by, added_at) values (p_lead, v_to, p_by, p_at) on conflict do nothing;
  update public.help_requests set task_id = private.task_new(p_by, p_at, 'help_request',
           'Help request from ' || private.staff_name(p_by) || ': ' || v.name, p_at, v_to, p_lead => p_lead,
           p_reason => btrim(p_message), p_ref_table => 'help_requests', p_ref_id => r.id)
   where id = r.id returning * into r;
  perform private.log_event(p_by, p_at, 'help', private.staff_name(p_by) || ' asked ' || private.staff_name(v_to) || ' to help',
            p_lead => p_lead, p_note => p_message, p_ref_table => 'help_requests', p_ref_id => r.id,
            p_detail => jsonb_build_object('asks', r.asks));
  return r;
end $$;

-- Give a lead: Give leads (checked by the public function) and any access to it, so a watcher gives the
-- sales team's leads without working them. The calls waiting are cancelled and the new owner gets the first
-- task picked, due within the hour of office time. Booked visits keep their executive. The old owner is told.
create or replace function private.lead_assign(p_by uuid, p_at timestamptz, p_lead uuid, p_to uuid,
  p_first_task text default 'understand_call', p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v     public.leads%rowtype;
  v_old uuid;
  v_due timestamptz := private.office_due(p_at, coalesce((private.crm()->>'first_task_minutes')::int, 60));
begin
  select * into v from public.leads where id = p_lead for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(p_by, p_lead) is not null, 'not_allowed');
  if v.status in ('lost', 'not_a_fit', 'won') then raise exception 'lead_closed'; end if;
  perform private.need(exists (select 1 from public.staff where id = p_to and active), 'not_staff');
  perform private.need(p_first_task is null or p_first_task in ('understand_call', 'quote', 'visit'), 'invalid_value');
  v_old := v.owner_id;
  if v_old is not distinct from p_to then return v; end if;
  update public.leads set owner_id = p_to, updated_at = p_at where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Lead given to ' || private.staff_name(p_to), p_lead => p_lead,
            p_kinds => private.follow_up_kinds());
  if p_first_task = 'quote' then
    perform private.quote_task(p_by, p_at, p_lead, p_to, v_due);
  elsif p_first_task is not null then
    perform private.task_new(p_by, p_at, p_first_task,
              case p_first_task when 'visit' then 'Visit: ' else 'Call to understand what the customer wants: ' end || v.name,
              v_due, p_to, p_lead => p_lead, p_reason => coalesce(p_note, 'Lead given by ' || private.staff_name(p_by)));
  end if;
  perform private.log_event(p_by, p_at, 'assigned', 'Given to ' || private.staff_name(p_to) || ' by ' || private.staff_name(p_by),
            p_lead => p_lead, p_note => p_note, p_detail => jsonb_build_object('from', v_old, 'to', p_to));
  perform private.notify(p_by, v_old, 'lead_moved', 'Lead moved: ' || v.name, 'Given to ' || private.staff_name(p_to)
            || coalesce('. ' || p_note, ''), 'leads', p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- A helper on a task: its owner adds one, or whoever gives leads (jobs.all on a job); on a lead task the
-- person also works the lead (a watcher only reads).
create or replace function private.task_add_helper(p_by uuid, p_at timestamptz, p_task uuid, p_staff uuid) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(t.owner_id = p_by or (t.lead_id is not null and private.can(p_by, 'leads.assign'))
                       or (t.job_id is not null and private.can(p_by, 'jobs.all')), 'not_allowed');
  perform private.need(t.lead_id is null or private.lead_access(p_by, t.lead_id) = 'full', 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  insert into public.task_helpers (task_id, staff_id, added_by, added_at) values (t.id, p_staff, p_by, p_at) on conflict do nothing;
  perform private.notify(p_by, p_staff, 'task_helper', 'Helping on: ' || t.title, 'Asked by ' || private.staff_name(p_by), 'tasks', t.id);
  return t;
end $$;

-- ============================================================ 10. what the app calls
create or replace function public.lead_create(p_name text, p_phone text, p_area text default null, p_source text default 'walk_in',
  p_details jsonb default '{}', p_owner uuid default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.new')) then raise exception 'not_allowed'; end if;
  return private.lead_create(public.current_staff_id(), now(), p_name, p_phone, p_area, p_source, p_details, p_owner);
end $$;

create or replace function public.staff_set_right(p_staff uuid, p_right text, p_on boolean) returns void
language sql security definer set search_path = public as $$
  select private.staff_set_right(public.current_staff_id(), now(), p_staff, p_right, p_on)
$$;

-- My Day of the signed-in person; someone else's with Watch the sales team's tasks (for those who work
-- leads) or Every lead (anyone).
create or replace function public.my_day(p_staff uuid default null)
returns table (task_id uuid, kind text, filter_group text, title text, reason text, due_at timestamptz, status text,
               section text, is_late boolean, paused boolean, is_helper boolean, lead_id uuid, lead_name text, lead_area text,
               dots smallint, pay_way text, job_id uuid, job_no text, customer_name text, ref_table text, ref_id uuid,
               owner_id uuid, outcome text, done_at timestamptz, sort_order int)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if p_staff is not null and p_staff <> v_me
     and not (private.can(v_me, 'leads.all') or (private.can(v_me, 'tasks.watch') and private.works_leads(p_staff))) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.my_day(coalesce(p_staff, v_me), now());
end $$;

-- ============================================================ 11. the live feed (Supabase Realtime)
-- Every table the app listens to (liveTables in app/lib/core/data/live.dart), when the publication exists;
-- call_records and enquiries join in the next migration, which makes them.
do $do$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['leads', 'tasks', 'timeline', 'survey_bookings', 'site_checks', 'quotes', 'help_requests', 'jobs',
                             'job_steps', 'payment_steps', 'collections', 'documents', 'loans', 'notifications', 'attendance_days',
                             'attendance_requests', 'staff', 'staff_roles', 'staff_rights', 'settings', 'roles', 'job_step_recipe',
                             'job_people', 'job_cancellations', 'service_tickets'] loop
      if to_regclass('public.' || t) is not null and not exists (select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end
$do$;

-- ============================================================ 12. grants
-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['has_right', 'can_see_lead', 'can_see_task', 'can_see_job',
              'lead_jobs', 'lead_create', 'staff_set_right', 'my_day'])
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
