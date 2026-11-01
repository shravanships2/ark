-- Arka starting data: the roles and rights from the requirements doc, the ST Green team, and Settings defaults.
-- It is a migration so that it reaches the live database once, in order, with no manual step.
-- Everything here is editable later in the app (Roles, People, Settings). Logins are made separately
-- (docs/ACCOUNTS.md for the first one, then the staff-admin function).

insert into public.roles (key, name, rights, is_system) values
 ('owner', 'Owner', array['people.manage','settings.edit','attendance.view_all','attendance.approve','customers.edit',
   'leads.all','leads.assign','team.follow','jobs.all','jobs.cancel','money.all','money.refund','discount.unlimited'], true),
 ('manager', 'Manager', array['attendance.view_all','customers.edit','leads.all','leads.assign','team.follow','jobs.all','money.view'], true),
 ('telecaller', 'Telecaller', array['attendance.view_all','customers.edit','leads.assign','leads.sales_team','team.follow','quotes.make'], false),
 ('sales_exec', 'Sales executive', array['customers.edit','leads.assigned','quotes.make','money.collect'], false),
 ('doc_coordinator', 'Document coordinator', array['customers.edit','jobs.all','documents.view'], false),
 ('inventory', 'Inventory manager', array['jobs.assigned','stock.manage','expenses.add'], false),
 ('installation_lead', 'Installation lead', array['jobs.assigned','site_checks.do'], false),
 ('installer', 'Installer', array['jobs.assigned','site_checks.do'], false),
 ('bank_coordinator', 'Bank coordinator', array['jobs.loans','loans.files'], false)
on conflict (key) do nothing;

insert into public.staff (name, tracked, away_preapproved)
select v.name, v.tracked, v.pre from (values
 ('Shravan', false, false),  -- owner, manager and CEO: not tracked
 ('Anjali', true, false), ('Aryan', true, false), ('Gaurav', true, false),
 ('Akansha', true, false), ('Pankaj', true, false), ('Saurav', true, true)  -- installation sites are pre-approved
) as v(name, tracked, pre)
where not exists (select 1 from public.staff s where s.name = v.name);

insert into public.staff_roles (staff_id, role_id)
select s.id, r.id from public.staff s join public.roles r on
  (s.name, r.key) in (('Shravan','owner'), ('Shravan','manager'), ('Anjali','telecaller'), ('Aryan','sales_exec'),
                      ('Gaurav','sales_exec'), ('Akansha','doc_coordinator'), ('Pankaj','inventory'), ('Saurav','installation_lead'))
on conflict do nothing;

insert into public.settings (key, value) values
 ('attendance', '{
    "timezone": "Asia/Kolkata",
    "office_start": "10:00", "office_end": "19:00",
    "grace_minutes": 10, "late_counts_minutes": 120,
    "notice_after_late_days": 3, "alert_after_late_days": 5,
    "weekly_off": [0],
    "office": {"name": "Office, Sanjay Place", "lat": null, "lng": null, "radius_m": 150},
    "location_every_minutes": 5, "trail_days": 90
  }'::jsonb)
on conflict (key) do nothing;
