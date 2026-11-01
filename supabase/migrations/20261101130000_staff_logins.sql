-- Arka: staff logins.
-- Staff log in with their 10-digit phone number and a password the owner sets. Behind the scenes the
-- login is an email address, <phone>@staff.stgreenenergy.in, which never receives mail.
-- A login made in the Supabase dashboard (Authentication, Users, Add user) or by the staff-admin
-- function joins its staff row by itself, whichever of the two is made first. Only a confirmed login
-- joins: one made through a public sign-up (switched off anyway) cannot take over a staff row.

alter table public.staff
  add constraint staff_phone_is_mobile check (phone is null or phone ~ '^[6-9][0-9]{9}$');

create or replace function private.staff_login_email(p_phone text) returns text
language sql immutable set search_path = '' as $$
  select p_phone || '@staff.stgreenenergy.in'
$$;

-- a new or newly confirmed login finds the staff member with the same phone number
create or replace function private.link_new_login() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.staff s set auth_user_id = new.id
   where s.auth_user_id is null and s.phone is not null
     and private.staff_login_email(s.phone) = lower(new.email)
     and not exists (select 1 from public.staff o where o.auth_user_id = new.id);
  return new;
end
$$;

create trigger arka_link_new_login after insert or update of email, email_confirmed_at on auth.users
  for each row when (new.email_confirmed_at is not null) execute function private.link_new_login();

-- a phone number added later finds the login made earlier
create or replace function private.link_staff_phone() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.auth_user_id is null and new.phone is not null then
    select u.id into new.auth_user_id
      from auth.users u
     where lower(u.email) = private.staff_login_email(new.phone)
       and u.email_confirmed_at is not null
       and not exists (select 1 from public.staff o where o.auth_user_id = u.id)
     limit 1;
  end if;
  return new;
end
$$;

create trigger arka_link_staff_phone before insert or update of phone on public.staff
  for each row execute function private.link_staff_phone();

revoke execute on function private.staff_login_email(text), private.link_new_login(), private.link_staff_phone()
  from public, anon, authenticated;
