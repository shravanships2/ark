-- Arka: Shravan works under two logins, one as CEO (the owner role) and one as manager, so each view
-- can be used on its own. Neither is tracked: Shravan does not check in. When a separate manager joins,
-- the manager role goes to that person and the manager login can be turned off.

update public.staff set name = 'Shravan (CEO)' where name = 'Shravan';

insert into public.staff (name, tracked)
select 'Shravan (Manager)', false
 where not exists (select 1 from public.staff where name = 'Shravan (Manager)');

-- the CEO login keeps the owner role only; the manager role moves to the manager login
delete from public.staff_roles sr
 using public.staff s, public.roles r
 where sr.staff_id = s.id and sr.role_id = r.id and s.name = 'Shravan (CEO)' and r.key = 'manager';

insert into public.staff_roles (staff_id, role_id)
select s.id, r.id from public.staff s, public.roles r
 where s.name = 'Shravan (Manager)' and r.key = 'manager'
on conflict do nothing;
