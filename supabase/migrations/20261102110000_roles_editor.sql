-- Arka: the roles editor and people (sprint 3a).
-- Roles are a list in Settings: add, rename or remove a role, tick what it can see and do, and give
-- people their roles; one person can hold several. Every change goes through the functions below, which
-- keep the team from locking itself out: the owner role keeps People and Settings, someone active always
-- holds the owner role, and nobody takes People away from themselves.
-- Each person can have a profile photo, in the private profile-photos bucket at <staff id>/<name>.jpg;
-- everyone in the team can see the photos.

-- ============================================================ the rights a role can hold
-- The ticks of the roles editor, with the words it shows. A role holds only keys from this list.
-- jobs.assigned, stock.manage and expenses.add are taken off the starting roles: nothing checks them yet
-- (everyone sees the jobs they have a step, a task or a ticket on). They come back with the stock list
-- and expenses.
create table public.rights (
  key       text primary key,
  area      text not null check (area in ('leads', 'jobs', 'money', 'team')),
  position  int  not null,
  label     text not null,
  detail    text not null default ''
);

insert into public.rights (key, area, position, label, detail) values
 ('leads.all',          'leads', 1, 'Every lead', 'See and work every lead'),
 ('leads.sales_team',   'leads', 2, 'The sales team''s leads', 'The unassigned leads and those of everyone who works leads'),
 ('leads.assigned',     'leads', 3, 'Their own leads', 'Work the leads given to them'),
 ('leads.assign',       'leads', 4, 'Give leads', 'Give a lead to an executive'),
 ('quotes.make',        'leads', 5, 'Quotes', 'Make quote tasks and quotes'),
 ('discount.unlimited', 'leads', 6, 'Any discount', 'No discount limit on a quote'),
 ('customers.edit',     'leads', 7, 'Customers', 'Add and edit customers'),
 ('jobs.all',           'jobs',  1, 'Every job', 'See and work every job'),
 ('jobs.loans',         'jobs',  2, 'Loan jobs', 'Every bank loan job, with its loan track'),
 ('loans.files',        'jobs',  3, 'Loan files', 'The bank folder on loan jobs'),
 ('documents.view',     'jobs',  4, 'ID and bank documents', 'See and check the customer''s Aadhaar, PAN, bill and passbook'),
 ('site_checks.do',     'jobs',  5, 'Technical site checks', 'Can be booked for a technical check and records its result'),
 ('jobs.cancel',        'jobs',  6, 'Cancel a booked job', 'Decide a cancel request and the refund'),
 ('money.all',          'money', 1, 'All money', 'Every payment; verify money and record the bank''s money'),
 ('money.view',         'money', 2, 'See money', 'See the money on every job'),
 ('money.collect',      'money', 3, 'Collect payments', 'Collect on their own jobs'),
 ('money.refund',       'money', 4, 'Refunds', 'Mark a refund paid'),
 ('people.manage',      'team',  1, 'People and roles', 'Add people, make logins, give and change roles'),
 ('settings.edit',      'team',  2, 'Settings', 'Change Settings'),
 ('team.follow',        'team',  3, 'Follow the sales team', 'Each executive''s day and end of day report'),
 ('attendance.view_all','team',  4, 'Everyone''s attendance', 'See everyone''s check-ins and requests'),
 ('attendance.approve', 'team',  5, 'Approve attendance', 'Approve requests, excuse a day, adjust hours');

alter table public.rights enable row level security;
create policy rights_read on public.rights for select to authenticated using (public.current_staff_id() is not null);
revoke all on public.rights from anon, authenticated;
grant select on public.rights to authenticated;

-- ============================================================ roles: their order and the ones the rules need
alter table public.roles add column position int not null default 100;
update public.roles r set position = v.pos
  from (values ('owner', 1), ('manager', 2), ('telecaller', 3), ('sales_exec', 4), ('doc_coordinator', 5),
               ('inventory', 6), ('installation_lead', 7), ('installer', 8), ('bank_coordinator', 9)) as v(key, pos)
 where r.key = v.key;

-- the rules name these roles by key: approving an installation (owner, manager), the job's own sales
-- executive (sales_exec) and installation day (installation_lead); they can be renamed, never removed
update public.roles set is_system = true where key in ('owner', 'manager', 'sales_exec', 'installation_lead');

update public.roles set rights = array(select x from unnest(rights) with ordinality as u(x, n)
                                         where x in (select key from public.rights) order by n)
 where not (rights <@ (select array_agg(key) from public.rights));

-- Writes go through the functions below.
drop policy if exists roles_write on public.roles;
drop policy if exists sr_write on public.staff_roles;

-- ============================================================ the rules
-- A key for a new role from its name: "Bank desk" becomes bank_desk (bank_desk_2 when taken).
create or replace function private.role_key_for(p_name text) returns text
language plpgsql stable set search_path = public as $$
declare
  v_base text := left(trim(both '_' from regexp_replace(lower(coalesce(p_name, '')), '[^a-z0-9]+', '_', 'g')), 30);
  v_key  text;
  n      int := 1;
begin
  if v_base = '' then v_base := 'role'; end if;
  v_key := v_base;
  while exists (select 1 from public.roles where key = v_key) loop
    n := n + 1;
    v_key := v_base || '_' || n;
  end loop;
  return v_key;
end $$;

-- After any change to roles or to who holds them: the owner role keeps People and Settings, someone
-- active holds the owner role, and the person making the change still manages people.
create or replace function private.team_guard(p_by uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform private.need(exists (select 1 from public.roles where key = 'owner'
                                 and rights @> array['people.manage', 'settings.edit']), 'owner_keeps_people');
  perform private.need(exists (select 1 from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                                 join public.roles r on r.id = sr.role_id where s.active and r.key = 'owner'), 'owner_needed');
  perform private.need(private.can(p_by, 'people.manage'), 'keep_your_own');
end $$;

-- Add a role (p_role null) or change its name and rights. The rights are kept in the catalogue's order.
create or replace function private.role_save(p_by uuid, p_at timestamptz, p_role uuid, p_name text, p_rights text[])
returns public.roles language plpgsql security definer set search_path = public as $$
declare
  v_name   text := btrim(coalesce(p_name, ''));
  v_rights text[] := coalesce(p_rights, '{}');
  r        public.roles%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  perform private.need(length(v_name) between 1 and 40, 'name_required');
  perform private.need(v_rights <@ (select coalesce(array_agg(key), '{}') from public.rights), 'unknown_right');
  perform private.need(not exists (select 1 from public.roles where lower(name) = lower(v_name) and id is distinct from p_role),
                       'name_taken');
  v_rights := array(select k.key from public.rights k where k.key = any (v_rights)
                     order by array_position(array['leads', 'jobs', 'money', 'team'], k.area), k.position);
  if p_role is null then
    insert into public.roles (key, name, rights, position)
    values (private.role_key_for(v_name), v_name, v_rights, coalesce((select max(position) from public.roles), 0) + 1)
    returning * into r;
  else
    update public.roles set name = v_name, rights = v_rights where id = p_role returning * into r;
    if not found then raise exception 'not_found'; end if;
  end if;
  perform private.team_guard(p_by);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, case when p_role is null then 'role.added' else 'role.changed' end, 'roles', r.id,
          jsonb_build_object('name', r.name, 'rights', to_jsonb(r.rights)));
  return r;
end $$;

-- Remove a role nobody holds and no step uses; the roles the rules need stay.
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
  perform private.need(not exists (select 1 from public.job_step_recipe where role_key = r.key), 'role_has_steps');
  delete from public.roles where id = r.id;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'role.removed', 'roles', r.id, jsonb_build_object('name', r.name));
end $$;

-- The roles a person holds, all at once: the ones not listed are taken off. At least one.
create or replace function private.staff_set_roles(p_by uuid, p_at timestamptz, p_staff uuid, p_roles uuid[]) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_name  text;
  v_roles uuid[] := array(select distinct x from unnest(coalesce(p_roles, '{}')) x where x is not null);
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  select name into v_name from public.staff where id = p_staff for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(cardinality(v_roles) > 0, 'role_required');
  perform private.need((select count(*) from public.roles where id = any (v_roles)) = cardinality(v_roles), 'not_found');
  delete from public.staff_roles where staff_id = p_staff and not (role_id = any (v_roles));
  insert into public.staff_roles (staff_id, role_id) select p_staff, x from unnest(v_roles) x on conflict do nothing;
  perform private.team_guard(p_by);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.roles', 'staff', p_staff,
          jsonb_build_object('name', v_name, 'roles', (select to_jsonb(array_agg(name order by position)) from public.roles where id = any (v_roles))));
end $$;

-- A new person in the team, with their roles. The phone can come later; a login needs it.
create or replace function private.staff_add(p_by uuid, p_at timestamptz, p_name text, p_phone text, p_roles uuid[],
                                             p_tracked boolean default true) returns public.staff
language plpgsql security definer set search_path = public as $$
declare
  v_name  text := btrim(coalesce(p_name, ''));
  v_phone text;
  s       public.staff%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  perform private.need(length(v_name) between 1 and 60, 'name_required');
  if btrim(coalesce(p_phone, '')) <> '' then v_phone := private.clean_phone(p_phone); end if;
  perform private.need(v_phone is null or not exists (select 1 from public.staff where phone = v_phone), 'phone_taken');
  insert into public.staff (name, phone, tracked) values (v_name, v_phone, coalesce(p_tracked, true)) returning * into s;
  perform private.staff_set_roles(p_by, p_at, s.id, p_roles);
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.added', 'staff', s.id, jsonb_build_object('name', s.name));
  return s;
end $$;

-- A person's name, whether they check in, and whether a check-in away from the office counts as approved
-- (the installation team on sites).
create or replace function private.staff_update(p_by uuid, p_at timestamptz, p_staff uuid, p_name text, p_tracked boolean,
                                                p_away_preapproved boolean) returns public.staff
language plpgsql security definer set search_path = public as $$
declare
  v_name text := btrim(coalesce(p_name, ''));
  s      public.staff%rowtype;
begin
  perform private.need(private.can(p_by, 'people.manage'), 'not_allowed');
  perform private.need(length(v_name) between 1 and 60, 'name_required');
  update public.staff set name = v_name, tracked = coalesce(p_tracked, tracked),
                          away_preapproved = coalesce(p_away_preapproved, away_preapproved)
   where id = p_staff returning * into s;
  if not found then raise exception 'not_found'; end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.changed', 'staff', s.id,
          jsonb_build_object('name', s.name, 'tracked', s.tracked, 'away_preapproved', s.away_preapproved));
  return s;
end $$;

-- A profile photo: your own, or anyone's with People. The file sits in the person's own folder; null
-- takes the photo off.
create or replace function private.staff_set_photo(p_by uuid, p_at timestamptz, p_staff uuid, p_path text) returns public.staff
language plpgsql security definer set search_path = public as $$
declare
  v_path text := nullif(btrim(coalesce(p_path, '')), '');
  s      public.staff%rowtype;
begin
  perform private.need(p_by is not null and (p_by = p_staff or private.can(p_by, 'people.manage')), 'not_allowed');
  perform private.need(v_path is null or (v_path like p_staff::text || '/%' and v_path ~ '^[0-9a-f-]+/[A-Za-z0-9_-]+\.jpg$'),
                       'invalid_value');
  update public.staff set photo_path = v_path where id = p_staff returning * into s;
  if not found then raise exception 'not_found'; end if;
  insert into public.activity_log (at, by_staff, action, ref_table, ref_id, detail)
  values (p_at, p_by, 'staff.photo', 'staff', s.id, jsonb_build_object('name', s.name, 'removed', v_path is null));
  return s;
end $$;

-- ============================================================ what the app calls
create or replace function public.role_save(p_role uuid, p_name text, p_rights text[]) returns public.roles
language sql security definer set search_path = public as $$
  select * from private.role_save(public.current_staff_id(), now(), p_role, p_name, p_rights)
$$;

create or replace function public.role_remove(p_role uuid) returns void
language sql security definer set search_path = public as $$
  select private.role_remove(public.current_staff_id(), now(), p_role)
$$;

create or replace function public.staff_set_roles(p_staff uuid, p_roles uuid[]) returns void
language sql security definer set search_path = public as $$
  select private.staff_set_roles(public.current_staff_id(), now(), p_staff, p_roles)
$$;

create or replace function public.staff_add(p_name text, p_phone text, p_roles uuid[], p_tracked boolean default true)
returns public.staff language sql security definer set search_path = public as $$
  select * from private.staff_add(public.current_staff_id(), now(), p_name, p_phone, p_roles, p_tracked)
$$;

create or replace function public.staff_update(p_staff uuid, p_name text, p_tracked boolean, p_away_preapproved boolean)
returns public.staff language sql security definer set search_path = public as $$
  select * from private.staff_update(public.current_staff_id(), now(), p_staff, p_name, p_tracked, p_away_preapproved)
$$;

create or replace function public.staff_set_photo(p_staff uuid, p_path text) returns public.staff
language sql security definer set search_path = public as $$
  select * from private.staff_set_photo(public.current_staff_id(), now(), p_staff, p_path)
$$;

-- ============================================================ profile photos (Supabase Storage, private)
-- Path: <staff id>/<name>.jpg, a new name for each new photo. A person puts photos only into their own
-- folder; People can put one for anyone. Everyone in the team can look.
do $do$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('profile-photos', 'profile-photos', false, 1048576, array['image/jpeg']) on conflict (id) do nothing;
    create policy profile_photos_read on storage.objects for select to authenticated
      using (bucket_id = 'profile-photos' and public.current_staff_id() is not null);
    create policy profile_photos_upload on storage.objects for insert to authenticated
      with check (bucket_id = 'profile-photos' and ((storage.foldername(name))[1] = public.current_staff_id()::text
                                                    or public.has_right('people.manage')));
    create policy profile_photos_replace on storage.objects for update to authenticated
      using (bucket_id = 'profile-photos' and ((storage.foldername(name))[1] = public.current_staff_id()::text
                                               or public.has_right('people.manage')));
    create policy profile_photos_remove on storage.objects for delete to authenticated
      using (bucket_id = 'profile-photos' and ((storage.foldername(name))[1] = public.current_staff_id()::text
                                               or public.has_right('people.manage')));
  end if;
end
$do$;
