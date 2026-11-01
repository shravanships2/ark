process.on('unhandledRejection', e => { console.error('ERROR: ' + (e && e.message)); process.exit(2); });
// Arka database tests: a real Postgres 16 in-process (PGlite), with the parts of Supabase the migration
// relies on recreated (roles anon/authenticated/service_role, auth.users, auth.uid()).
// Run: node supabase/tests/run.mjs   (from the repo root)
import { PGlite } from '@electric-sql/pglite';

import { readFileSync, readdirSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const db = new PGlite();

let passed = 0, failed = 0;
const ok = (name, cond, detail = '') => {
  if (cond) { passed++; console.log('  ok   ' + name); }
  else { failed++; console.log('  FAIL ' + name + (detail ? '  -> ' + detail : '')); }
};
const one = async (sql, params = []) => (await db.query(sql, params)).rows[0];
const all = async (sql, params = []) => (await db.query(sql, params)).rows;
const fails = async (sql, params = []) => {
  try { await db.query(sql, params); return null; } catch (e) { return e.message; }
};

// ---------- Supabase-like bootstrap: the roles, auth.users and auth.uid(), the storage tables the
// migration uses, and Supabase's default grants in public (so the "closed by default" guards are real).
await db.exec(`
  create role anon nologin;
  create role authenticated nologin;
  create role service_role nologin bypassrls;
  create schema auth;
  create table auth.users (id uuid primary key, email text, email_confirmed_at timestamptz);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  grant usage on schema auth to anon, authenticated;
  grant execute on function auth.uid() to anon, authenticated;

  create schema storage;
  create table storage.buckets (id text primary key, name text not null, public boolean default false,
                                file_size_limit bigint, allowed_mime_types text[]);
  create table storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text references storage.buckets(id),
                                name text, owner uuid, created_at timestamptz default now(), updated_at timestamptz default now());
  create function storage.foldername(name text) returns text[] language plpgsql as $f$
    declare _parts text[]; begin select string_to_array(name, '/') into _parts; return _parts[1:array_length(_parts, 1) - 1]; end $f$;
  alter table storage.objects enable row level security;
  grant usage on schema storage to anon, authenticated;
  grant all on storage.objects to anon, authenticated;
  grant execute on function storage.foldername(text) to anon, authenticated;

  alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
  alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
`);
for (const f of readdirSync(join(root, 'migrations')).sort()) {
  await db.exec(readFileSync(join(root, 'migrations', f), 'utf8'));
  console.log('migration applied: ' + f);
}

// ---------- logins for the team, and helpers to act as one of them
const who = {};
for (const r of await all(`select id, name from public.staff`)) {
  const uid = randomUUID();
  await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, $2, now())`, [uid, r.name.toLowerCase() + '@staff.stgreenenergy.in']);
  await db.query(`update public.staff set auth_user_id = $1 where id = $2`, [uid, r.id]);
  who[r.name] = { staff: r.id, uid };
}
who.Shravan = who['Shravan (CEO)'];   // the owner login; the tests call him Shravan
const as = async (name, fn) => {
  await db.exec(`set role authenticated`);
  await db.query(`select set_config('request.jwt.claim.sub', $1, false)`, [who[name].uid]);
  try { return await fn(); } finally {
    await db.exec(`reset role`);
    await db.query(`select set_config('request.jwt.claim.sub', '', false)`);
  }
};
const IST = (d, t) => `${d} ${t}+05:30`;
const OFFICE = [27.2006, 78.0068];          // test pin; the real one is set in Settings
const HOME_GAURAV = [27.2600, 78.0500];     // about 7 km away
await db.exec(`update public.settings set value = jsonb_set(value, '{office}',
  '{"name":"Office, Sanjay Place","lat":27.2006,"lng":78.0068,"radius_m":150}') where key = 'attendance'`);

// a selfie as the phone leaves it: in the person's own folder, uploaded just before the check-in
const selfie = async (name, at, minutesBefore = 1) => {
  const path = `${who[name].staff}/${at.slice(0, 10)}.jpg`;
  await db.query(`insert into storage.objects (bucket_id, name, owner, created_at, updated_at)
                  values ('selfies', $1, $2, $3::timestamptz - make_interval(mins => $4), $3::timestamptz - make_interval(mins => $4))`,
                 [path, who[name].uid, at, minutesBefore]);
  return path;
};
const checkIn = async (name, at, [lat, lng] = OFFICE, place = 'Office, Sanjay Place') =>
  one(`select * from private.check_in($1::uuid, $2::timestamptz, $3, $4, $5, $6)`, [who[name].staff, at, lat, lng, place, await selfie(name, at)]);
const checkOut = (name, at, [lat, lng] = OFFICE) =>
  one(`select * from private.check_out($1, $2, $3, $4, 'Office, Sanjay Place')`, [who[name].staff, at, lat, lng]);
const ask = (name, kind, day, reason, at_time = null, place = null) =>
  one(`insert into public.attendance_requests (staff_id, kind, day, reason, at_time, place) values ($1,$2,$3,$4,$5,$6) returning *`,
      [who[name].staff, kind, day, reason, at_time, place]);
const decide = (req, approve) => one(`select * from private.decide_request($1, $2, $3)`, [who.Shravan.staff, req.id, approve]);

console.log('\nShravan: two logins');
const roleKeys = async (name) => (await all(`select r.key from public.staff_roles sr join public.roles r on r.id = sr.role_id
  join public.staff s on s.id = sr.staff_id where s.name = $1 order by r.key`, [name])).map(r => r.key).join(',');
ok('Shravan (CEO) holds the owner role only', await roleKeys('Shravan (CEO)') === 'owner');
ok('Shravan (Manager) holds the manager role only', await roleKeys('Shravan (Manager)') === 'manager');
ok('neither is tracked', (await one(`select count(*)::int as n from public.staff where name like 'Shravan%' and not tracked`)).n === 2);
ok('the manager login cannot approve attendance', !(await as('Shravan (Manager)', () => one(`select public.has_right('attendance.approve') as v`))).v);

console.log('\nrules: the late block and grace');
ok('09:04 is on time', (await checkIn('Aryan', IST('2026-10-30', '09:04'))).late_counted_minutes === 0);
ok('10:10 is still on time (grace)', (await checkIn('Anjali', IST('2026-10-30', '10:10'))).late_counted_minutes === 0);
const pankaj = await checkIn('Pankaj', IST('2026-10-30', '10:18'));
ok('10:18 counts 2 hours late', pankaj.late_counted_minutes === 120 && pankaj.late_actual_minutes === 18, JSON.stringify(pankaj));
ok('12:40 counts the real time, 2 h 40 m', (await checkIn('Gaurav', IST('2026-10-29', '12:40'))).late_counted_minutes === 160);
const akansha = await checkIn('Akansha', IST('2026-10-30', '10:24'));
ok('10:24 counts 2 hours before an excuse', akansha.late_counted_minutes === 120);
await one(`select * from private.excuse_day($1, $2, '2026-10-30', 'Told me in person: papers at the Torrent office')`, [who.Shravan.staff, who.Akansha.staff]);
ok('excused in person: no late hours', (await one(`select late_counted_minutes, excused from public.attendance_days where staff_id = $1 and day = '2026-10-30'`, [who.Akansha.staff])).late_counted_minutes === 0);
ok('the owner is not tracked', /not_tracked/.test(await fails(`select private.check_in($1, now(), 27.2, 78.0, 'x', 'x.jpg')`, [who.Shravan.staff])));
ok('a check-in needs the selfie', /selfie_required/.test(await fails(`select private.check_in($1, now(), 27.2, 78.0, 'x', '')`, [who.Saurav.staff])));
ok('the selfie must be in your own folder', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Saurav.staff, IST('2026-10-27', '09:30'), await selfie('Gaurav', IST('2026-10-27', '09:30'))])));
ok('the selfie must really be uploaded', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Saurav.staff, IST('2026-10-27', '09:30'), who.Saurav.staff + '/not-uploaded.jpg'])));
ok('an old selfie is not accepted', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Saurav.staff, IST('2026-10-28', '09:30'), await selfie('Saurav', IST('2026-10-28', '09:30'), 20)])));
ok('one check-in a day', /already_checked_in/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Aryan.staff, IST('2026-10-30', '11:00'), await selfie('Aryan', IST('2026-10-30', '11:00'))])));

console.log('\nrules: away from the office');
const g = await checkIn('Gaurav', IST('2026-10-30', '09:52'), HOME_GAURAV, 'Home, Shahganj');
ok('a check-in 7 km away waits for approval', g.away === true && g.away_status === 'pending' && g.late_counted_minutes === 0);
const autoReq = await one(`select * from public.attendance_requests where staff_id = $1 and day = '2026-10-30' and kind = 'away'`, [who.Gaurav.staff]);
ok('it becomes a request on its own', autoReq && autoReq.status === 'pending' && autoReq.place === 'Home, Shahganj', JSON.stringify(autoReq));
ok('and Shravan is told', (await all(`select title, body from public.notifications where to_staff = $1 and kind = 'attendance_request' and ref_id = $2`,
  [who.Shravan.staff, autoReq.id])).some(n => n.title === 'Gaurav: away from the office' && n.body === 'Fri 30 Oct, Checked in away from the office'));
const gReq = await ask('Gaurav', 'away', '2026-10-30', 'Survey in Dayal Bagh at 11, closer from home', null, 'Home, Shahganj');
await decide(gReq, true);
ok('approved, it counts at the time it was made', (await one(`select away_status, late_counted_minutes from public.attendance_days where staff_id = $1 and day = '2026-10-30'`, [who.Gaurav.staff])).away_status === 'approved');
ok('one decision closes both requests for that day', (await one(`select status from public.attendance_requests where id = $1`, [autoReq.id])).status === 'approved');
const g2 = await checkIn('Gaurav', IST('2026-10-31', '09:40'), HOME_GAURAV, 'Home, Shahganj');
const g2Req = await ask('Gaurav', 'away', '2026-10-31', 'Survey in Lohamandi at 10:15');
await decide(g2Req, false);
const g2d = await one(`select away_status, late_counted_minutes from public.attendance_days where staff_id = $1 and day = '2026-10-31'`, [who.Gaurav.staff]);
ok('declined, it counts as a late check-in', g2d.away_status === 'declined' && g2d.late_counted_minutes === 120, JSON.stringify(g2d));
const s = await checkIn('Saurav', IST('2026-10-30', '08:55'), [27.2300, 77.9500], 'Site: Suresh Chandra, Sikandra');
ok('the installation team is pre-approved on sites', s.away === true && s.away_status === 'approved');
await ask('Gaurav', 'away', '2026-11-02', 'Survey at Lohamandi first').then(r => decide(r, true));
ok('an away check-in approved in advance counts at once', (await checkIn('Gaurav', IST('2026-11-02', '10:05'), HOME_GAURAV)).away_status === 'approved');

const lbl = await one(`select check_in_place from private.check_in($1, $2, 27.2600, 78.0500, null, $3)`, [who.Akansha.staff, IST('2026-11-02', '09:50'), await selfie('Akansha', IST('2026-11-02', '09:50'))]);
ok('the database labels the place when the phone sends none', /^Away, [0-9.]+ km from the office$/.test(lbl.check_in_place), JSON.stringify(lbl));

console.log('\nrules: late reasons sent before 10:10');
await ask('Pankaj', 'late', '2026-11-02', 'Collecting cable from the transporter', '11:00').then(r => decide(r, true));
const p2 = await checkIn('Pankaj', IST('2026-11-02', '11:05'));
ok('an approved late reason excuses the day', p2.excused === true && p2.late_counted_minutes === 0, JSON.stringify(p2));

console.log('\nrules: leaving early and the 7 pm check-out');
await ask('Saurav', 'early_leave', '2026-10-30', 'Personal work', '17:30').then(r => decide(r, true));
const so = await checkOut('Saurav', IST('2026-10-30', '17:32'));
ok('approved early leave from 5:30 pm', so.early_minutes_approved === 88 && so.early_minutes_unapproved === 0, JSON.stringify(so));
const po = await checkOut('Pankaj', IST('2026-10-30', '18:20'));
ok('no approval: the 40 minutes to 7 pm are unapproved', po.early_minutes_unapproved === 40 && po.early_minutes_approved === 0);
ok('7:00 pm or later is not early', (await checkOut('Aryan', IST('2026-10-30', '19:00'))).early_minutes_unapproved === 0);
await db.query(`insert into public.location_points (staff_id, at, lat, lng) values ($1, $2, 27.19, 78.02)`, [who.Gaurav.staff, IST('2026-10-30', '18:58')]);
ok('the 7 pm job closes nothing before office end', (await one(`select private.auto_check_out($1) as n`, [IST('2026-10-30', '18:30')])).n === 0
  && (await one(`select check_out_at from public.attendance_days where staff_id = $1 and day = '2026-10-30'`, [who.Gaurav.staff])).check_out_at === null);
await one(`select private.auto_check_out($1)`, [IST('2026-10-30', '19:00')]);
const ga = await one(`select auto_check_out, check_out_place, (check_out_at at time zone 'Asia/Kolkata')::time as t from public.attendance_days where staff_id = $1 and day = '2026-10-30'`, [who.Gaurav.staff]);
ok('a forgotten check-out closes at 7 pm as auto, with the last place', ga.auto_check_out === true && ga.t === '19:00:00' && /Last seen 6:58 pm/.test(ga.check_out_place), JSON.stringify(ga));
ok('Anjali also closes at 7 pm', (await one(`select auto_check_out from public.attendance_days where staff_id = $1 and day = '2026-10-30'`, [who.Anjali.staff])).auto_check_out === true);

console.log('\nrules: changes by hand, the month report and the streak');
await as('Shravan', () => one(`select * from public.attendance_adjust($1, '2026-10-30', 'early_leave', -30, 'Was with a customer in Lohamandi, not off work')`, [who.Pankaj.staff]));
ok('an adjustment changes the day, never below zero', (await one(`select early_unapproved_final from public.attendance_days_effective where staff_id = $1 and day = '2026-10-30'`, [who.Pankaj.staff])).early_unapproved_final === 10);
ok('adjusting needs the right', /not_allowed/.test(await as('Aryan', () => fails(`select public.attendance_adjust($1, '2026-10-30', 'late', 60, 'x')`, [who.Pankaj.staff]))));
// November, first week, for Aryan: Mon on time, Tue late, Wed absent, Thu excused late
await checkIn('Aryan', IST('2026-11-02', '09:55'));
await checkIn('Aryan', IST('2026-11-03', '10:30'));
await checkIn('Aryan', IST('2026-11-05', '10:40'));
await one(`select private.excuse_day($1, $2, '2026-11-05', 'Bank visit for a customer loan, told in person')`, [who.Shravan.staff, who.Aryan.staff]);
const rep = await as('Anjali', () => one(`select * from public.attendance_month_report('2026-11-01', '2026-11-05') where name = 'Aryan'`));
ok('month report: present, late, excused, absent', rep && rep.present_days === 3 && rep.late_days === 1 && rep.late_minutes === 120 && rep.excused_days === 1 && rep.absent_days === 1, JSON.stringify(rep));
const repSelf = await as('Aryan', () => all(`select name from public.attendance_month_report('2026-11-01', '2026-11-05')`));
ok('an executive sees only his own month', repSelf.length === 1 && repSelf[0].name === 'Aryan', JSON.stringify(repSelf));
const repAll = await as('Shravan', () => all(`select name from public.attendance_month_report('2026-11-01', '2026-11-05')`));
ok('the owner sees everyone tracked, not himself', repAll.length === 6 && !repAll.some(r => r.name.startsWith('Shravan')), JSON.stringify(repAll));
// streak: Akansha on time 21 to 29 Oct (Sunday 25 off), late on 20 Oct
await checkIn('Akansha', IST('2026-10-20', '10:30'));
for (const d of ['21', '22', '23', '24', '26', '27', '28', '29']) await checkIn('Akansha', IST(`2026-10-${d}`, '09:58'));
const streak = await as('Akansha', () => one(`select public.attendance_on_time_streak(null, '2026-10-30') as n`));
ok('on-time streak counts the excused 30 Oct and skips Sunday', streak.n === 9, JSON.stringify(streak));

console.log('\nrules: the plain notice and the alert');
for (const d of ['2026-10-05', '2026-10-12']) await checkIn('Pankaj', IST(d, '10:25'));
const pn = await all(`select kind, title, body from public.notifications where to_staff = $1 and kind = 'late_notice'`, [who.Pankaj.staff]);
ok('3rd late day: a plain notice to the person', pn.length === 1 && pn[0].body === '3 late days this month: 5, 12 and 30 Oct, 6 hours in all.', JSON.stringify(pn));
ok('and Shravan sees it too', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'late_notice' and ref_id = $2`, [who.Shravan.staff, who.Pankaj.staff])).length === 1);
for (const d of ['2026-10-14', '2026-10-15']) await checkIn('Pankaj', IST(d, '10:25'));
ok('5th late day: an alert to Shravan', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'late_alert' and ref_id = $2`, [who.Shravan.staff, who.Pankaj.staff])).length === 1);

console.log('\nrow security');
ok('anon cannot read staff', /permission denied/.test(await (async () => { await db.exec('set role anon'); const e = await fails('select * from public.staff'); await db.exec('reset role'); return e; })()));
const mine = await as('Aryan', () => all(`select distinct staff_id from public.attendance_days`));
ok('an executive reads only his own attendance', mine.length === 1 && mine[0].staff_id === who.Aryan.staff);
const everyone = await as('Anjali', () => one(`select count(distinct staff_id)::int as n from public.attendance_days`));
ok('Anjali, with attendance.view_all, reads everyone', everyone.n >= 5, JSON.stringify(everyone));
ok('nobody writes attendance rows directly', /row-level security|permission denied/.test(await as('Aryan', () => fails(`insert into public.attendance_days (staff_id, day) values ($1, '2026-12-01')`, [who.Aryan.staff]))));
ok('a request cannot be filed for someone else', /row-level security/.test(await as('Aryan', () => fails(`insert into public.attendance_requests (staff_id, kind, day, reason) values ($1, 'late', '2026-11-09', 'x')`, [who.Gaurav.staff]))));
ok('an executive cannot approve requests', /not_allowed/.test(await as('Aryan', () => fails(`select public.attendance_decide($1, true)`, [gReq.id]))));
ok('requests are approved by Shravan through the function only', /row-level security|permission denied/.test(await as('Aryan', () => fails(`update public.attendance_requests set status = 'approved' where id = $1`, [gReq.id]))) || (await as('Aryan', () => one(`with u as (update public.attendance_requests set status = 'approved' where staff_id <> $1 returning 1) select count(*)::int as n from u`, [who.Aryan.staff]))).n === 0);
// today's real check-in through the public API, then the location trail rules
const todayPath = `${who.Saurav.staff}/today.jpg`;
ok('a selfie uploads into your own folder', null === await as('Saurav', () => fails(`insert into storage.objects (bucket_id, name, owner) values ('selfies', $1, $2)`, [todayPath, who.Saurav.uid])));
ok('not into anyone else\'s', /row-level security/.test(await as('Gaurav', () => fails(`insert into storage.objects (bucket_id, name) values ('selfies', $1)`, [`${who.Saurav.staff}/x.jpg`]))));
ok('selfies are seen by the person and by attendance.view_all only',
  (await as('Aryan', () => all(`select 1 from storage.objects where name = $1`, [todayPath]))).length === 0 &&
  (await as('Anjali', () => all(`select 1 from storage.objects where name = $1`, [todayPath]))).length === 1);
const today = await as('Saurav', () => one(`select * from public.attendance_check_in(27.2300, 77.9500, 'Site', $1)`, [todayPath]));
ok('the public check-in works for the signed-in person', today && today.staff_id === who.Saurav.staff);
ok('a location point while checked in is accepted', null === await as('Saurav', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Saurav.staff])));
ok('no location points for anyone else', /row-level security/.test(await as('Gaurav', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Saurav.staff]))));
ok('no location points when not checked in', /row-level security/.test(await as('Gaurav', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Gaurav.staff]))));
ok('people read only their own notifications', (await as('Pankaj', () => all(`select distinct to_staff from public.notifications`))).every(r => r.to_staff === who.Pankaj.staff));
ok('only the owner edits Settings', /row-level security/.test(await as('Anjali', () => fails(`insert into public.settings (key, value) values ('x', '{}')`))) && (await as('Shravan', () => fails(`insert into public.settings (key, value) values ('x', '{}')`))) === null);
ok('customers: an executive can add one', null === await as('Aryan', () => fails(`insert into public.customers (name, phones, discom) values ('Rakesh Sharma', array['98xxxxxx01'], 'Torrent Power')`)));
ok('customers: the installer cannot', /row-level security/.test(await as('Saurav', () => fails(`insert into public.customers (name) values ('X')`))));
ok('private functions are not callable by staff', /permission denied/.test(await as('Aryan', () => fails(`select private.check_in($1, now(), 27.2, 78.0, 'x', 'x.jpg')`, [who.Aryan.staff]))));


console.log('\nrules: a check-in after office end');
await checkIn('Aryan', IST('2026-11-11', '19:30'));
await one(`select private.auto_check_out($1)`, [IST('2026-11-11', '20:00')]);
ok('the hourly job leaves it open', (await one(`select check_out_at from public.attendance_days where staff_id = $1 and day = '2026-11-11'`, [who.Aryan.staff])).check_out_at === null);
ok('and the person checks out normally', (await checkOut('Aryan', IST('2026-11-11', '20:30'))).auto_check_out === false);

console.log('\nrules: days off and holidays');
await db.query(`insert into public.holidays (day, name) values ('2026-11-16', 'Test holiday')`);
ok('Sunday: a late hour counts nothing', (await checkIn('Gaurav', IST('2026-11-08', '11:30'))).late_counted_minutes === 0);
ok('Sunday: leaving early counts nothing', (await checkOut('Gaurav', IST('2026-11-08', '15:00'))).early_minutes_unapproved === 0);
ok('a holiday counts nothing late', (await checkIn('Pankaj', IST('2026-11-16', '12:00'))).late_counted_minutes === 0);

console.log('\nnobody decides their own attendance');
await db.query(`insert into public.roles (key, name, rights) values ('test_approver', 'Test approver', array['attendance.approve'])`);
await db.query(`insert into public.staff_roles (staff_id, role_id) select $1, id from public.roles where key = 'test_approver'`, [who.Anjali.staff]);
const own = await ask('Anjali', 'late', '2026-11-10', 'Bank work in the morning', '11:00');
ok('not your own request', /not_allowed/.test(await as('Anjali', () => fails(`select public.attendance_decide($1, true)`, [own.id]))));
ok('not your own day off', /not_allowed/.test(await as('Anjali', () => fails(`select public.attendance_excuse($1, '2026-11-10', 'x')`, [who.Anjali.staff]))));
ok('not your own minutes', /not_allowed/.test(await as('Anjali', () => fails(`select public.attendance_adjust($1, '2026-11-10', 'late', -60, 'x')`, [who.Anjali.staff]))));
ok('but someone else\'s, yes', null === await as('Anjali', () => fails(`select public.attendance_adjust($1, '2026-11-10', 'late', 0 + 1, 'test')`, [who.Pankaj.staff])));
await db.query(`delete from public.staff_roles where role_id = (select id from public.roles where key = 'test_approver')`);
await db.query(`delete from public.roles where key = 'test_approver'`);

console.log('\nnotifications');
ok('people can mark their own as read', null === await as('Pankaj', () => fails(`update public.notifications set read_at = now() where to_staff = $1`, [who.Pankaj.staff])));
ok('but cannot rewrite them', /permission denied/.test(await as('Pankaj', () => fails(`update public.notifications set body = 'x' where to_staff = $1`, [who.Pankaj.staff]))));

console.log('\nlogins: phone number to login');
const newStaff = await one(`insert into public.staff (name, phone) values ('New Installer', '9876500001') returning id`);
const loginA = randomUUID();
await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, '9876500001@staff.stgreenenergy.in', now())`, [loginA]);
ok('a login made after the phone joins its staff row', (await one(`select auth_user_id from public.staff where id = $1`, [newStaff.id])).auth_user_id === loginA);
const loginB = randomUUID();
await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, '9876500002@staff.stgreenenergy.in', now())`, [loginB]);
const late = await one(`insert into public.staff (name) values ('Second New') returning id`);
await db.query(`update public.staff set phone = '9876500002' where id = $1`, [late.id]);
ok('a phone added after the login finds it', (await one(`select auth_user_id from public.staff where id = $1`, [late.id])).auth_user_id === loginB);
const loginC = randomUUID();
await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, 'someone@example.com', now())`, [loginC]);
ok('a login with no matching phone links nobody', (await one(`select count(*)::int as n from public.staff where auth_user_id = $1`, [loginC])).n === 0);
const third = await one(`insert into public.staff (name, phone) values ('Third New', '9876500003') returning id`);
const loginD = randomUUID();
await db.query(`insert into auth.users (id, email) values ($1, '9876500003@staff.stgreenenergy.in')`, [loginD]);
ok('an unconfirmed login (a public sign-up) does not take a staff row', (await one(`select auth_user_id from public.staff where id = $1`, [third.id])).auth_user_id === null);
await db.query(`update auth.users set email_confirmed_at = now() where id = $1`, [loginD]);
ok('once confirmed by the owner, it joins', (await one(`select auth_user_id from public.staff where id = $1`, [third.id])).auth_user_id === loginD);
ok('a phone must be a 10-digit mobile number', /staff_phone_is_mobile/.test(await fails(`update public.staff set phone = '12345' where id = $1`, [late.id])));
ok('the link functions are not callable by staff', /permission denied/.test(await as('Shravan', () => fails(`select private.staff_login_email('9876500001')`))));

console.log('\nforgot password');
await db.query(`update public.staff set phone = '9123456789' where name = 'Gaurav'`);
const askAsAnon = async (phone) => { await db.exec('set role anon'); try { return await fails(`select public.ask_password_reset($1)`, [phone]); } finally { await db.exec('reset role'); } };
ok('a signed-out phone can ask for a new password', null === await askAsAnon('9123456789'));
const resets = async () => (await one(`select count(*)::int as n from public.notifications where kind = 'password_reset' and ref_id = $1`, [who.Gaurav.staff])).n;
ok('the request reaches Shravan (CEO)', (await all(`select title from public.notifications where kind = 'password_reset' and to_staff = $1`, [who.Shravan.staff])).some(n => n.title === 'Gaurav forgot the password'));
ok('the manager login is not asked (no people.manage)', (await one(`select count(*)::int as n from public.notifications n join public.staff s on s.id = n.to_staff where n.kind = 'password_reset' and s.name = 'Shravan (Manager)'`)).n === 0);
await askAsAnon('+91 91234 56789');
ok('asking again within 15 minutes adds nothing', await resets() === 1);
ok('an unknown number gets the same quiet answer', null === await askAsAnon('9999999999'));

console.log('\nguards for later migrations');
const noRls = await all(`select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity`);
ok('every table has row security on', noRls.length === 0, JSON.stringify(noRls));
const anonFns = await all(`select n.nspname || '.' || p.proname as f from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private') and has_function_privilege('anon', p.oid, 'execute')`);
ok('signed-out visitors can run only the forgot-password request', anonFns.every(f => f.f === 'public.ask_password_reset') && anonFns.length === 1, JSON.stringify(anonFns));
const PURE = ['att_settings', 'att_tz', 'att_today', 'att_actual_late', 'att_counted_late', 'att_early', 'is_working_day', 'distance_m', 'day_list', 'fmt_minutes'];
const openPrivate = (await all(`select p.proname as f from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'private' and has_function_privilege('authenticated', p.oid, 'execute')`)).map(r => r.f);
ok('staff can run only the pure rule helpers in private', openPrivate.every(f => PURE.includes(f)), JSON.stringify(openPrivate.filter(f => !PURE.includes(f))));
const anonSeq = await all(`select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and case when c.relkind = 'S' then has_sequence_privilege('anon', c.oid, 'usage') else false end`);
ok('signed-out visitors can use no sequence', anonSeq.length === 0, JSON.stringify(anonSeq));
await db.exec(`create table public.zz_later (id int); create function public.zz_later_fn() returns int language sql as 'select 1';
               create function private.zz_later_private() returns int language sql as 'select 1';`);
ok('a later migration\'s table starts closed to signed-out visitors', !(await one(`select has_table_privilege('anon', 'public.zz_later', 'select') as v`)).v);
ok('a later migration\'s function starts closed to signed-out visitors, open to staff',
  !(await one(`select has_function_privilege('anon', 'public.zz_later_fn()', 'execute') as v`)).v &&
  (await one(`select has_function_privilege('authenticated', 'public.zz_later_fn()', 'execute') as v`)).v);
ok('a later private function starts closed to staff', !(await one(`select has_function_privilege('authenticated', 'private.zz_later_private()', 'execute') as v`)).v);
await db.exec(`drop table public.zz_later; drop function public.zz_later_fn(); drop function private.zz_later_private();`);
const anonTables = await all(`select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r', 'v') and has_table_privilege('anon', c.oid, 'select')`);
ok('signed-out visitors can read no table', anonTables.length === 0, JSON.stringify(anonTables));

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
