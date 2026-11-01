-- Arka: forgot password.
-- Someone who cannot log in asks from the login screen. The request goes to everyone who manages people
-- (Shravan), who sets a new password in People and tells them; at their next login they choose their
-- own. Phones get no SMS and the login email receives no mail, so a person carries the new password.

create or replace function public.ask_password_reset(p_phone text) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_digits text := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  v_staff  public.staff%rowtype;
  v_owner  uuid;
begin
  if length(v_digits) = 12 and left(v_digits, 2) = '91' then v_digits := substr(v_digits, 3); end if;
  select * into v_staff from public.staff where phone = v_digits and active;
  if not found then return; end if;            -- the same answer for any number, so it reveals nothing
  -- one request per person every 15 minutes is enough
  if exists (select 1 from public.notifications
              where kind = 'password_reset' and ref_id = v_staff.id and created_at > now() - interval '15 minutes') then
    return;
  end if;
  for v_owner in
    select distinct s.id from public.staff s
      join public.staff_roles sr on sr.staff_id = s.id
      join public.roles r on r.id = sr.role_id
     where s.active and s.id <> v_staff.id and 'people.manage' = any (r.rights)
  loop
    insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
    values (v_owner, 'password_reset', v_staff.name || ' forgot the password',
            'Set a new password in People and tell them.', 'staff', v_staff.id);
  end loop;
  insert into public.activity_log (by_staff, action, ref_table, ref_id, detail)
  values (null, 'login.reset_asked', 'staff', v_staff.id, jsonb_build_object('name', v_staff.name));
end $$;

-- the one thing a signed-out phone may ask the database
revoke all on function public.ask_password_reset(text) from public;
grant execute on function public.ask_password_reset(text) to anon, authenticated;
