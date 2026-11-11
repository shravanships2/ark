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

  -- Supabase's live feed (Realtime) publication, empty as a new project has it
  create publication supabase_realtime;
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
// someone who never checks in, so the real date of the run cannot meet one of the fixed dates above
ok('no location points when not checked in', /row-level security/.test(await as('Shravan (Manager)', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who['Shravan (Manager)'].staff]))));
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

// ======================================================================== Sales CRM and Operations
// Rules with a clock use the private functions with fixed times (like the attendance tests); everything a
// person does goes through the public functions as that person, with dates relative to today.
const err = async (name, sql, params = []) => (await as(name, () => fails(sql, params))) || '';
const asOne = (name, sql, params = []) => as(name, () => one(sql, params));
const asAll = (name, sql, params = []) => as(name, () => all(sql, params));
const dayIST = async (n = 0) => (await one(`select (private.local_day(now()) + $1::int)::text as d`, [n])).d;
const atDay = async (n, t) => (await one(`select private.local_at(private.local_day(now()) + $1::int, $2::time)::text as t`, [n, t])).t;
const addPerson = async (name, roleKey) => {
  const s = await one(`insert into public.staff (name) values ($1) returning id`, [name]);
  await db.query(`insert into public.staff_roles (staff_id, role_id) select $1, id from public.roles where key = $2`, [s.id, roleKey]);
  const uid = randomUUID();
  await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, $2, now())`, [uid, `${s.id}@test.local`]);
  await db.query(`update public.staff set auth_user_id = $1 where id = $2`, [uid, s.id]);
  who[name] = { staff: s.id, uid };
};
await addPerson('Ravi (installer)', 'installer');
await addPerson('Test Exec', 'sales_exec');
const tasksOf = (lead, extra = '') => all(`select kind, owner_id, status, title, due_at from public.tasks where lead_id = $1 ${extra} order by created_at, due_at`, [lead]);
const seen = (name, table, id) => asAll(name, `select id from public.${table} where id = $1`, [id]).then(r => r.length === 1);

console.log('\nleads: a new lead and who sees it');
const L1 = await asOne('Anjali', `select * from public.lead_create('Ramesh Kushwaha', '+91 98111 20001', 'Kamla Nagar', 'website',
  '{"campaign": "Diwali rooftop", "ad": "Reel 2", "utm": {"utm_source": "facebook"}, "monthly_bill": 3200, "own_house": true}')`);
// Build 14 (note 21): every new lead lands with the telecaller, with no owner until it is given
ok('a website lead starts New, with no owner and Anjali as its telecaller', L1.stage === 'new' && L1.status === 'open' && L1.owner_id === null
  && L1.telecaller_id === who.Anjali.staff && L1.phones[0] === '9811120001' && L1.campaign === 'Diwali rooftop' && Number(L1.monthly_bill) === 3200, JSON.stringify(L1));
ok('it has its first call on Anjali\'s My Day and a line on the timeline',
  (await tasksOf(L1.id)).some(t => t.kind === 'first_call' && t.owner_id === who.Anjali.staff && t.status === 'open')
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'created'`, [L1.id])).summary === 'New lead from Website form, added by Anjali');
ok('the lead shows its next step', (await one(`select next_step from public.leads where id = $1`, [L1.id])).next_step === 'First call: Ramesh Kushwaha');
ok('the same number twice is refused, naming the open lead', /duplicate_phone/.test(await err('Gaurav', `select public.lead_create('R K', '9811120001', 'Agra')`)));
ok('a number that is not a mobile number is refused', /phone_invalid/.test(await err('Aryan', `select public.lead_create('X', '12345', 'Agra')`)));
const L2 = await asOne('Aryan', `select * from public.lead_create('Sunita Bansal', '9811120002', 'Dayal Bagh', 'walk_in')`);
// Build 14 (note 21): an executive's own lead lands with the telecaller too, and the line says who added it
ok('an executive\'s own walk-in lands with Anjali, with no owner', L2.owner_id === null && L2.telecaller_id === who.Anjali.staff
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'created'`, [L2.id])).summary === 'New lead from Walk-in, added by Aryan, with Anjali'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'new_lead' and ref_table = 'leads' and ref_id = $2`, [who.Anjali.staff, L2.id])).length === 1);
// Build 14 (note 21): p_owner from an executive is not refused, it is left out
const LY = await asOne('Aryan', `select * from public.lead_create('Y', '9811120099', 'Agra', 'call', '{}', $1)`, [who.Gaurav.staff]);
ok('an executive cannot give a new lead to someone else: it lands with Anjali', LY.owner_id === null && LY.telecaller_id === who.Anjali.staff);
ok('the installation team cannot add leads', /not_allowed/.test(await err('Saurav', `select public.lead_create('Z', '9811120098', 'Agra')`)));
const L3 = await asOne('Anjali', `select * from public.lead_create('Kailash Chand', '9811120003', 'Sikandra', 'call', '{}', $1)`, [who.Gaurav.staff]);
ok('Anjali can give a new lead to Gaurav straight away', L3.owner_id === who.Gaurav.staff);
ok('an executive does not see a lead he added (leads, the list, timeline, tasks) until it is given to him', !(await seen('Aryan', 'leads', L2.id))
  && (await asAll('Aryan', `select 1 from public.lead_list where id = $1`, [L2.id])).length === 0
  && (await asAll('Aryan', `select 1 from public.timeline where lead_id = $1`, [L2.id])).length === 0
  && (await asAll('Aryan', `select 1 from public.tasks where lead_id = $1`, [L2.id])).length === 0
  && !(await seen('Gaurav', 'leads', L1.id)));
await asOne('Anjali', `select * from public.lead_assign($1, $2)`, [L2.id, who.Aryan.staff]);
ok('an executive sees his own leads, not another executive\'s', await seen('Aryan', 'leads', L2.id) && !(await seen('Aryan', 'leads', L3.id)) && !(await seen('Gaurav', 'leads', L2.id))
  && (await asAll('Aryan', `select 1 from public.lead_list where id = $1`, [L2.id])).length === 1);
ok('Anjali sees the whole sales team\'s leads', await seen('Anjali', 'leads', L2.id) && await seen('Anjali', 'leads', L3.id));
ok('the owner and the manager see every lead', await seen('Shravan', 'leads', L3.id) && await seen('Shravan (Manager)', 'leads', L2.id));
ok('the installation team, inventory and documents see no leads', !(await seen('Saurav', 'leads', L1.id)) && !(await seen('Pankaj', 'leads', L1.id)) && !(await seen('Akansha', 'leads', L1.id)));
ok('an executive does not see the tasks or timeline of others\' leads',
  (await asAll('Aryan', `select 1 from public.tasks where lead_id = $1`, [L3.id])).length === 0 && (await asAll('Aryan', `select 1 from public.timeline where lead_id = $1`, [L3.id])).length === 0);

console.log('\nleads: the first call due in office time');
let officeN = 0;
const due = async (at) => {
  const l = await one(`select id from private.lead_create($1, $2, 'Office time', $3, 'Agra', 'call')`, [who.Anjali.staff, at, String(9811130001 + officeN++)]);
  return (await one(`select (due_at at time zone 'Asia/Kolkata')::text as d from public.tasks where lead_id = $1 and kind = 'first_call'`, [l.id])).d;
};
ok('in office hours: 5 minutes later', await due(IST('2026-11-03', '11:00')) === '2026-11-03 11:05:00');
ok('at 10 pm: 10:05 the next working day', await due(IST('2026-11-03', '22:00')) === '2026-11-04 10:05:00');
ok('on Saturday night: Monday 10:05, Sunday is off', await due(IST('2026-11-07', '22:30')) === '2026-11-09 10:05:00');

console.log('\nleads: giving a lead, the outcome sheet and the qualifying questions');
const g1 = await asOne('Anjali', `select * from public.lead_assign($1, $2, 'understand_call', 'Wants 3 kW, call after 4 pm')`, [L1.id, who.Aryan.staff]);
const l1t = await tasksOf(L1.id);
ok('Anjali gives the lead to Aryan: he owns it, her first call is cancelled, his first task waits',
  g1.owner_id === who.Aryan.staff && l1t.some(t => t.kind === 'first_call' && t.status === 'cancelled')
  && l1t.some(t => t.kind === 'understand_call' && t.owner_id === who.Aryan.staff && t.status === 'open'), JSON.stringify(l1t));
ok('he gets a push, and the history says who gave it',
  (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'task' and title like 'Call to understand%'
                and ref_id in (select id from public.tasks where lead_id = $2)`, [who.Aryan.staff, L1.id])).length === 1
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'assigned'`, [L1.id])).summary === 'Given to Aryan by Anjali');
ok('executives cannot give leads', /not_allowed/.test(await err('Aryan', `select public.lead_assign($1, $2)`, [L1.id, who.Gaurav.staff])));
const firstTask = (await one(`select id from public.tasks where lead_id = $1 and kind = 'understand_call'`, [L1.id])).id;
const c1 = await asOne('Aryan', `select * from public.lead_log_call($1, 'talked', 'Wants 3 kW for a 3,200 bill', array['asked_quote_or_visit'], $2, $3)`,
  [L1.id, await atDay(1, '11:00'), firstTask]);
// Build 14 (4.2): the outcome sheet goes through lead_log, and the line says Connected (the glossary's word)
ok('a call outcome is saved with its result, unverified until the call log is connected', c1.kind === 'call' && c1.result === 'talked' && c1.verified === false
  && c1.summary === 'Call by Aryan: Connected', c1.summary);
ok('we spoke: the lead is Contacted, the task is done, the next call is his', (await one(`select stage from public.leads where id = $1`, [L1.id])).stage === 'contacted'
  && (await one(`select status from public.tasks where id = $1`, [firstTask])).status === 'done'
  && (await tasksOf(L1.id, `and status = 'open'`)).some(t => t.kind === 'follow_up' && t.owner_id === who.Aryan.staff));
const l3first = (await one(`select id from public.tasks where lead_id = $1 and kind = 'first_call'`, [L3.id])).id;
ok('a call cannot end without a next step', /next_step_required/.test(await err('Gaurav', `select public.lead_log_call($1, 'no_answer', null, '{}', null, $2)`, [L3.id, l3first])));
ok('and the task stays open', (await one(`select status from public.tasks where id = $1`, [l3first])).status === 'open');
ok('nobody logs calls on someone else\'s lead', /not_allowed/.test(await err('Gaurav', `select public.lead_log_call($1, 'talked', null, '{}', now() + interval '1 day')`, [L1.id])));
ok('a next step in the past is refused', /next_step_in_past/.test(await err('Aryan', `select public.lead_log_call($1, 'busy', null, '{}', now() - interval '1 hour')`, [L1.id])));
const q1 = await asOne('Aryan', `select * from public.lead_qualify($1, $2::jsonb, 'fit')`, [L1.id, JSON.stringify({
  own_house: true, monthly_units: 400, discom: 'Torrent Power', pay_way: 'own_funds', decides_by: await dayIST(20), shadow_free_sqft: 350,
  sanctioned_kw: 3, phase: 'single', roof_type: 'rcc', names_match: true, decider: 'Ramesh and his son' })]);
ok('the qualifying answers are saved with Fit and a size suggestion (400 units, 350 sq ft: 3.2 kW)', q1.fit === 'fit' && Number(q1.suggested_kw) === 3.2
  && q1.discom === 'Torrent Power' && q1.pay_way === 'own_funds', JSON.stringify(q1));
ok('the dots count what happened: own house, bill, decides soon, answered, asked for the quote', q1.dots === 5 && q1.dots_word === 'Very strong'
  && q1.dots_why.adds.length === 5 && q1.dots_why.takes.length === 0, JSON.stringify(q1.dots_why));
await asOne('Aryan', `select * from public.lead_add_note($1, 'Says the price is high, comparing two others', array['price', 'comparing'])`, [L1.id]);
const d1 = await one(`select dots, dots_why from public.leads where id = $1`, [L1.id]);
ok('a note tagged Price and Comparing takes two dots away', d1.dots === 3 && d1.dots_why.takes.includes('Said the price is too high') && d1.dots_why.takes.includes('Comparing 3 vendors'), JSON.stringify(d1));
ok('a note needs words or a tag', /note_required/.test(await err('Aryan', `select public.lead_add_note($1, '  ')`, [L1.id])));
ok('Not a fit needs a reason', /reason_required/.test(await err('Gaurav', `select public.lead_qualify($1, '{"own_house": false}', 'not_a_fit')`, [L3.id])));
const nf = await asOne('Gaurav', `select * from public.lead_qualify($1, '{"own_house": false}', 'not_a_fit', 'Rented house')`, [L3.id]);
ok('Not a fit closes the lead with 0 dots and the grey tag', nf.status === 'not_a_fit' && nf.close_reason === 'Rented house' && nf.dots === 0 && nf.dots_why.grey === true
  && (await tasksOf(L3.id, `and status = 'open'`)).length === 0);

console.log('\nleads: Ask Anjali to help');
const h1 = await asOne('Aryan', `select * from public.help_ask($1, 'No answer since Thursday, 5 tries', array['try_office_number'])`, [L1.id]);
ok('the request goes to Anjali, who becomes a helper; the lead stays his', h1.to_staff === who.Anjali.staff && h1.status === 'open'
  && (await one(`select owner_id from public.leads where id = $1`, [L1.id])).owner_id === who.Aryan.staff
  && (await one(`select count(*)::int as n from public.lead_helpers where lead_id = $1 and staff_id = $2`, [L1.id, who.Anjali.staff])).n === 1);
const anjaliDay = await asAll('Anjali', `select * from public.my_day()`);
ok('it sits at the top of her My Day as a help request', anjaliDay[0] && anjaliDay[0].kind === 'help_request' && anjaliDay[0].section === 'help', JSON.stringify(anjaliDay[0]));
const aryanDay = await asAll('Aryan', `select * from public.my_day()`);
ok('his calls on that lead pause while she tries', aryanDay.filter(t => t.lead_id === L1.id && t.filter_group === 'calls' && t.status === 'open').every(t => t.paused), JSON.stringify(aryanDay.filter(t => t.lead_id === L1.id)));
ok('one open request per lead', /help_already_open/.test(await err('Aryan', `select public.help_ask($1, 'Again')`, [L1.id])));
ok('back to him needs what the customer said and his next step', /next_step_required/.test(await err('Anjali', `select public.help_close($1, 'back_to_owner', 'Reached')`, [h1.id])));
await asOne('Anjali', `select * from public.help_close($1, 'back_to_owner', 'Will take Aryan''s call at 5 pm', $2)`, [h1.id, await atDay(1, '17:00')]);
ok('closed back to him: he gets the call with her note, and a push', (await tasksOf(L1.id, `and status = 'open'`)).some(t => t.title === 'Call Ramesh Kushwaha (from Anjali)' && t.owner_id === who.Aryan.staff)
  && (await one(`select status, outcome from public.help_requests where id = $1`, [h1.id])).outcome === 'back_to_owner');
const h2 = await asOne('Aryan', `select * from public.help_ask($1, 'Not answering for 3 days')`, [L2.id]);
const nr = await asOne('Anjali', `select * from public.help_close($1, 'not_reachable')`, [h2.id]);
const l2 = await one(`select owner_id, status, revive_on::text as r from public.leads where id = $1`, [L2.id]);
ok('not reachable: the lead is Anjali\'s to nurture, Later with a call-back in 30 days', nr.status === 'closed' && l2.owner_id === who.Anjali.staff
  && l2.status === 'later' && l2.r === await dayIST(30), JSON.stringify(l2));
ok('only the helper (or whoever assigns) closes a request', /not_allowed/.test(await err('Gaurav', `select public.help_close($1, 'lost')`, [h1.id])));

console.log('\nleads: Lost and Later');
const L4 = await asOne('Anjali', `select * from public.lead_create('Om Prakash Yadav', '9811120004', 'Bodla', 'call', '{}', $1)`, [who.Gaurav.staff]);
ok('Lost needs a reason', /reason_required/.test(await err('Gaurav', `select public.lead_mark_lost($1, '')`, [L4.id])));
const lost = await asOne('Gaurav', `select * from public.lead_mark_lost($1, 'Competitor', 'Went with a cheaper vendor', 'Sun Power Agra', 155000)`, [L4.id]);
ok('Lost: the reason and the competitor are kept, open tasks stop', lost.status === 'lost' && lost.competitor === 'Sun Power Agra' && (await tasksOf(L4.id, `and status = 'open'`)).length === 0);
await asOne('Gaurav', `select * from public.lead_log_call($1, 'talked', 'Told him we will keep his number')`, [L4.id]);
ok('a call after Lost is kept as history and does not reopen the lead', (await one(`select status from public.leads where id = $1`, [L4.id])).status === 'lost'
  && (await one(`select count(*)::int as n from public.timeline where lead_id = $1 and kind = 'call'`, [L4.id])).n === 1);
ok('a closed lead takes no new visit', /lead_closed/.test(await err('Shravan (Manager)', `select public.survey_book($1, $2::date, 'evening', null, $3)`, [L4.id, await dayIST(1), who.Gaurav.staff])));
const L5 = await one(`select * from private.lead_create($1, $2, 'Meena Agarwal', '9811120005', 'Shahganj', 'call', '{}', $3)`, [who.Anjali.staff, IST('2026-11-03', '11:00'), who.Gaurav.staff]);
await one(`select private.lead_mark_later($1, $2, $3, '2026-11-20', 'After Diwali, family to decide')`, [who.Gaurav.staff, IST('2026-11-03', '11:30'), L5.id]);
const later = await all(`select kind, cadence, cadence_step, cadence_of, (due_at at time zone 'Asia/Kolkata')::text as d from public.tasks
  where lead_id = $1 and status = 'open' order by due_at`, [L5.id]);
// Build 14 (4.2, the Nurture cadence): a WhatsApp check-in two days before the date, then the call on it
ok('Later (Nurture): no calls until the date; a WhatsApp 2 days before, then the call on it at 11 am',
  later.map(t => `${t.kind}:${t.cadence}:${t.cadence_step}/${t.cadence_of}:${t.d}`).join(' | ')
  === 'whatsapp:nurture:1/2:2026-11-18 11:00:00 | call_back:nurture:2/2:2026-11-20 11:00:00', JSON.stringify(later));
await one(`select private.lead_log_call($1, $2, $3, 'no_answer', null, '{}', $4)`, [who.Gaurav.staff, IST('2026-11-10', '12:00'), L5.id, IST('2026-11-21', '11:00')]);
ok('a call before the date keeps it Later', (await one(`select status from public.leads where id = $1`, [L5.id])).status === 'later');
await one(`select private.lead_log_call($1, $2, $3, 'talked', 'Ready to talk now', '{}', $4)`, [who.Gaurav.staff, IST('2026-11-20', '11:10'), L5.id, IST('2026-11-21', '11:00')]);
ok('the call on the date brings it back', (await one(`select status from public.leads where id = $1`, [L5.id])).status === 'open');

console.log('\nvisits: the survey board');
const b1 = await asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [L1.id, await dayIST(1), who.Aryan.staff]);
ok('Anjali books a visit with Aryan: confirmed, at the exact time, assigned before 7 pm the day before',
  b1.status === 'confirmed' && b1.executive_id === who.Aryan.staff && b1.over_cap === false
  && (await one(`select visit_at = $2::timestamptz and assign_by = $3::timestamptz as v from public.survey_bookings where id = $1`,
    [b1.id, await atDay(1, '11:30'), await atDay(0, '19:00')])).v);
const b1t = await tasksOf(L1.id, `and status = 'open' and ref_id is not null`);
ok('he gets the call before he leaves, an hour before, and the visit', b1t.some(t => t.kind === 'call_before_visit' && t.owner_id === who.Aryan.staff)
  && b1t.some(t => t.kind === 'visit' && t.title === 'Visit: Ramesh Kushwaha, Kamla Nagar')
  && (await one(`select due_at = $2::timestamptz as v from public.tasks where ref_id = $1 and kind = 'call_before_visit' and status = 'open'`, [b1.id, await atDay(1, '10:30')])).v);
ok('the lead is Survey booked', (await one(`select stage from public.leads where id = $1`, [L1.id])).stage === 'survey_booked');
ok('one open visit per lead', /visit_already_booked/.test(await err('Anjali', `select public.survey_book($1, $2::date, 'evening')`, [L1.id, await dayIST(2)])));
const L6 = await asOne('Anjali', `select * from public.lead_create('Pooja Saxena', '9811120006', 'Sanjay Place', 'call', '{}', $1)`, [who.Aryan.staff]);
ok('an executive books visits only for himself', /not_allowed/.test(await err('Aryan', `select public.survey_book($1, $2::date, 'evening', null, $3)`, [L6.id, await dayIST(2), who.Gaurav.staff])));
const b6 = await asOne('Aryan', `select * from public.survey_book($1, $2::date, 'evening', null, $3)`, [L6.id, await dayIST(2), who.Aryan.staff]);
ok('his own booking is confirmed at the start of the slot', b6.status === 'confirmed'
  && (await one(`select visit_at = $2::timestamptz as v from public.survey_bookings where id = $1`, [b6.id, await atDay(2, '16:00')])).v);
const gLeads = [];
for (const [i, n] of ['Hemant Goyal', 'Rajesh Pachauri', 'Vinod Chahar'].entries()) {
  gLeads.push(await asOne('Anjali', `select * from public.lead_create($1, $2, 'Khandari', 'call', '{}', $3)`, [n, `98111200${10 + i}`, who.Gaurav.staff]));
}
// Build 14 (4.1): Anjali watches Gaurav's leads (read only), so the manager books these
ok('a watcher cannot book a visit on someone else\'s lead', /not_allowed/.test(await err('Anjali', `select public.survey_book($1, $2::date, 'afternoon', null, $3)`, [gLeads[0].id, await dayIST(3), who.Gaurav.staff])));
for (const l of gLeads.slice(0, 2)) await asOne('Shravan (Manager)', `select * from public.survey_book($1, $2::date, 'afternoon', null, $3)`, [l.id, await dayIST(3), who.Gaurav.staff]);
const b9 = await asOne('Shravan (Manager)', `select * from public.survey_book($1, $2::date, 'afternoon', null, $3)`, [gLeads[2].id, await dayIST(3), who.Gaurav.staff]);
ok('a third visit in a slot is pencilled in, over the comfortable number', b9.status === 'pencilled' && b9.over_cap === true);
ok('only the executive accepts it', /not_allowed/.test(await err('Shravan (Manager)', `select public.survey_confirm($1)`, [b9.id]))
  && (await asOne('Gaurav', `select * from public.survey_confirm($1)`, [b9.id])).status === 'confirmed');
const L10 = await one(`select * from private.lead_create($1, $2, 'Shyam Lal Verma', '9811120020', 'Tajganj', 'call')`, [who.Anjali.staff, IST('2026-11-03', '11:00')]);
const b10 = await one(`select * from private.survey_book($1, $2, $3, '2026-11-05', 'morning')`, [who.Anjali.staff, IST('2026-11-03', '11:10'), L10.id]);
ok('a visit with no executive yet waits, assigned by 7 pm the day before',
  b10.status === 'pencilled' && (await one(`select (assign_by at time zone 'Asia/Kolkata')::text as t from public.survey_bookings where id = $1`, [b10.id])).t === '2026-11-04 19:00:00');
ok('and Anjali has Assign the visit on her My Day by then', (await one(`select owner_id, (due_at at time zone 'Asia/Kolkata')::text as t from public.tasks
  where ref_id = $1 and kind = 'assign_visit' and status = 'open'`, [b10.id])).t === '2026-11-04 19:00:00');
await one(`select private.survey_move($1, $2, $3, '2026-11-05', 'afternoon', null, $4)`, [who.Anjali.staff, IST('2026-11-03', '11:20'), b10.id, who.Gaurav.staff]);
ok('afternoon visits are assigned by 1 pm the same day; once given, the executive has it',
  (await one(`select (assign_by at time zone 'Asia/Kolkata')::text as t, executive_id from public.survey_bookings where id = $1`, [b10.id])).t === '2026-11-05 13:00:00'
  && (await all(`select 1 from public.tasks where ref_id = $1 and status = 'open' and owner_id = $2`, [b10.id, who.Gaurav.staff])).length === 2);
await asOne('Aryan', `select * from public.survey_move($1, $2::date, 'afternoon', '14:00', $3, 'Customer asked for 2 pm')`, [b1.id, await dayIST(1), who.Aryan.staff]);
ok('the executive moves his own visit; the call before moves with it',
  (await one(`select due_at = $2::timestamptz as v from public.tasks where ref_id = $1 and kind = 'call_before_visit' and status = 'open'`, [b1.id, await atDay(1, '13:00')])).v);
ok('but cannot give it to someone else', /not_allowed/.test(await err('Aryan', `select public.survey_move($1, $2::date, 'evening', null, $3)`, [b1.id, await dayIST(1), who.Gaurav.staff])));
ok('Couldn\'t meet needs the reason in his words', /reason_required/.test(await err('Aryan', `select public.visit_log($1, 'couldnt_meet')`, [b6.id])));
await as('Aryan', () => one(`select public.attendance_check_in(27.2, 78.0, 'Site', $1)`, [`${who.Aryan.staff}/visit-day.jpg`]).catch(() => null));
const met = await asOne('Aryan', `select * from public.visit_log($1, 'met', 'Owner at home, roof open', '{}', null, 27.1951, 78.0060)`, [b1.id]);
ok('Met: the visit is saved with the time and the place', met.status === 'met' && met.reached_at !== null
  && (await one(`select count(*)::int as n from public.location_points where staff_id = $1 and kind = 'visit'`, [who.Aryan.staff])).n === 1);

console.log('\nvisits: the survey and "How did it go?"');
const survey = {
  plot_sqft: 1200, roof_length_ft: 30, roof_width_ft: 22, shadow_free_sqft: 360, floors: 2, building_height_ft: 22, parapet_height_ft: 3,
  roof_objects: [{ object: 'Water tank', spot: 'North-east corner' }], consumer_no: '2101234567', name_on_bill: 'Ramesh Kushwaha', sanctioned_kw: 3,
  phase: 'single', category: 'Domestic', inverter_spot: 'Stair room wall', cable_route_m: 18, earthing_spot: 'Front lawn', meter_distance_m: 12,
  eligibility: { names_match: true, own_name: true, no_dues: true, load_ok: false, phase_ok: true, domestic: true }, photos: { house_front: ['s/1.jpg'] },
  recommended_kw: 3, panel_count: 6, structure: 'GI, 6x8 ft', result: 'feasible', keen: 'hot', said: ['wants_quote_today'], notes: 'Wants the quote today'
};
ok('only the visit\'s executive records the survey', /not_allowed/.test(await err('Gaurav', `select public.survey_record($1, $2::jsonb)`, [b1.id, JSON.stringify(survey)])));
ok('the survey needs its result', /result_required/.test(await err('Aryan', `select public.survey_record($1, '{"floors": 2}')`, [b1.id])));
const s1 = await asOne('Aryan', `select * from public.survey_record($1, $2::jsonb, 'me')`, [b1.id, JSON.stringify(survey)]);
const l1s = await one(`select stage, temperature, consumer_no, dots_why from public.leads where id = $1`, [L1.id]);
ok('the survey is saved: Survey done, Hot, the consumer number from the bill', s1.result === 'feasible' && s1.roof_objects[0].object === 'Water tank'
  && l1s.stage === 'survey_done' && l1s.temperature === 'hot' && l1s.consumer_no === '2101234567', JSON.stringify(l1s));
ok('a feasible roof and Hot after the visit add dots', l1s.dots_why.adds.includes('Roof feasible') && l1s.dots_why.adds.includes('Marked Hot after the visit'));
ok('the quotation task is his, due by 7 pm', (await one(`select owner_id, kind from public.tasks where lead_id = $1 and kind = 'quote' and status = 'open'`, [L1.id])).owner_id === who.Aryan.staff
  && (await one(`select status from public.survey_bookings where id = $1`, [b1.id])).status === 'done');
ok('the quote is due at 7 pm, or 7 pm the next day when made after it', (await one(`select (private.quote_due($1) at time zone 'Asia/Kolkata')::text as a,
  (private.quote_due($2) at time zone 'Asia/Kolkata')::text as b`, [IST('2026-11-03', '15:00'), IST('2026-11-03', '20:00')])).b === '2026-11-04 19:00:00');

console.log('\ntechnical site checks');
const sc = await asOne('Aryan', `select * from public.site_check_ask($1, $2, array['structure_height', 'roof_strength'], 'Customer wants it elevated')`, [L1.id, await atDay(2, '10:00')]);
ok('the check goes to Saurav by default, on his My Day, with a push', sc.installer_id === who.Saurav.staff && sc.status === 'asked'
  && (await one(`select owner_id from public.tasks where ref_id = $1 and kind = 'site_check'`, [sc.id])).owner_id === who.Saurav.staff
  && (await all(`select 1 from public.notifications where to_staff = $1 and ref_id = (select id from public.tasks where ref_id = $2)`, [who.Saurav.staff, sc.id])).length === 1);
ok('the installer sees the check and the lead\'s address, not its sales history', await seen('Saurav', 'site_checks', sc.id) && await seen('Saurav', 'leads', L1.id)
  && (await asAll('Saurav', `select 1 from public.timeline where lead_id = $1`, [L1.id])).length === 0);
ok('the installer moves it only with a reason', /reason_required/.test(await err('Saurav', `select public.site_check_move($1, $2)`, [sc.id, await atDay(3, '10:00')])));
await asOne('Saurav', `select * from public.site_check_move($1, $2, 'At a site in Fatehabad till noon')`, [sc.id, await atDay(3, '15:00')]);
ok('moved: the executive is told', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'site_check_moved'`, [who.Aryan.staff])).length === 1);
ok('only the installation team records a check', /not_allowed/.test(await err('Gaurav', `select public.site_check_record($1, 'feasible')`, [sc.id])));
ok('Feasible with changes says what has to change', /changes_required/.test(await err('Saurav', `select public.site_check_record($1, 'feasible_with_changes')`, [sc.id])));
ok('Couldn\'t check takes a new date', /date_required/.test(await err('Saurav', `select public.site_check_record($1, 'couldnt_check', null, 'No roof access')`, [sc.id])));
const scr = await asOne('Saurav', `select * from public.site_check_record($1, 'feasible_with_changes', 'Elevated structure 8x10 with extra bracing', 'Roof is strong', array['c/1.jpg'])`, [sc.id]);
ok('the result goes back to the executive', scr.status === 'done' && scr.result === 'feasible_with_changes'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'site_check_result'`, [who.Aryan.staff])).length === 1);

console.log('\nthe requirement form');
const r1 = await asOne('Aryan', `select * from public.requirement_save($1, null, $2::jsonb, 'visit')`, [L1.id, JSON.stringify({
  system_type: 'on_grid', system_kw: 3, subsidy: 'central_and_state', panel_brand: 'Waaree', panel_watt: '540', panel_cell: 'topcon', panel_dcr: true,
  panel_count: 6, panel_in_list: true, inverter_brand: 'Growatt', inverter_model: 'MIN 3000TL-X', inverter_kw: 3, inverter_type: 'on_grid_string',
  structure_material: 'gi', structure_mounting: 'elevated', structure_height: '8x10', battery_brand: 'Exide', battery_kwh: 5, site_check_id: sc.id })]);
ok('a line is named from its fields, measured at the survey, with the kWp worked out', r1.name === '3 kW on-grid, elevated structure' && r1.version === 1
  && r1.basis === 'measured' && Number(r1.panel_kwp) === 3.24 && r1.pay_way === 'own_funds' && r1.discom === 'Torrent Power', JSON.stringify(r1));
ok('battery fields do not stay on an on-grid line', r1.battery_brand === null && r1.battery_kwh === null);
const r1b = await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"panel_count": 8}', 'call')`, [L1.id, r1.id]);
ok('a change keeps the old version and lists what changed', r1b.version === 2
  && (await one(`select changes from public.requirement_versions where line_id = $1 and version = 2`, [r1.id])).changes.panel_count.join(',') === '6,8'
  && (await one(`select count(*)::int as n from public.requirement_versions where line_id = $1`, [r1.id])).n === 2);
ok('the history says who changed it', (await all(`select summary from public.timeline where lead_id = $1 and kind = 'requirement'`, [L1.id])).some(r => r.summary === 'Requirement updated by Aryan: 3 kW on-grid, elevated structure'));
ok('only those working the lead save it', /not_allowed/.test(await err('Gaurav', `select public.requirement_save($1, $2, '{"panel_count": 9}')`, [L1.id, r1.id])));

console.log('\nquotes');
ok('a discount above the role\'s limit is refused', /discount_over_limit/.test(await err('Aryan', `select public.quote_add($1, '{"price": 175000, "discount": 5000}', $2)`, [L1.id, r1.id])));
const qt1 = await asOne('Aryan', `select * from public.quote_add($1, $2::jsonb, $3)`, [L1.id, JSON.stringify({ quote_no: 'Q-2026-101', system_kw: 3.24, kit: 'Waaree 540 x 8, Growatt 3 kW',
  price: 175000, discount: 1500, net_cost: 97000, link_url: 'https://quotes.example/q101' }), r1.id]);
ok('a sent quote is kept with its version and who gave the discount', qt1.version === 1 && qt1.status === 'sent' && qt1.discount_by === who.Aryan.staff && qt1.is_estimate === false
  && qt1.line_version === 2);
ok('the lead is Quote sent, and the quotation task closed by itself', (await one(`select stage from public.leads where id = $1`, [L1.id])).stage === 'quote_sent'
  && (await one(`select status, outcome from public.tasks where lead_id = $1 and kind = 'quote'`, [L1.id])).outcome === 'Every quote sent');
ok('Shravan has no discount limit', (await asOne('Shravan', `select * from public.quote_add($1, '{"price": 172000, "discount": 8000}', $2)`, [L1.id, r1.id])).version === 2);
await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"structure_height": "6x8"}', 'call')`, [L1.id, r1.id]);
ok('a requirement change after a quote marks it Requirement changed', (await one(`select requirement_changed from public.quotes where id = $1`, [qt1.id])).requirement_changed === true);
const qe = await asOne('Aryan', `select * from public.quote_add($1, '{"price": 120000, "status": "not_sent"}')`, [L6.id]);
ok('a quote before the survey is an Estimate', qe.is_estimate === true && qe.status === 'not_sent');
await asOne('Aryan', `select * from public.quote_mark_sent($1, 'WA-17', 'whatsapp')`, [qe.id]);
ok('a quote that went on WhatsApp is marked sent by hand', (await one(`select status, quote_no from public.quotes where id = $1`, [qe.id])).quote_no === 'WA-17'
  && (await one(`select stage from public.leads where id = $1`, [L6.id])).stage === 'quote_sent');
ok('the installation team never sees quotes', (await asAll('Saurav', `select 1 from public.quotes where lead_id = $1`, [L1.id])).length === 0);
ok('quotes need quotes.make', /not_allowed/.test(await err('Akansha', `select public.quote_add($1, '{"price": 1}')`, [L1.id])));

console.log('\ntasks and My Day');
ok('an executive makes tasks for himself', (await asOne('Aryan', `select * from public.task_add('call_back', 'Call after 4 pm', $1, $2)`, [await atDay(1, '16:30'), L1.id])).owner_id === who.Aryan.staff);
ok('but gives none to anyone else', /not_allowed/.test(await err('Aryan', `select public.task_add('other', 'X', now() + interval '1 day', $1, null, $2)`, [L1.id, who.Gaurav.staff])));
// Build 14 (4.1): giving tasks on Gaurav's lead needs full access, so the manager does it (Anjali only watches)
ok('the manager gives a task to Gaurav', (await asOne('Shravan (Manager)', `select * from public.task_add('other', 'Send the brochure', now() + interval '2 hours', $1, null, $2)`, [gLeads[0].id, who.Gaurav.staff])).owner_id === who.Gaurav.staff
  && /not_allowed/.test(await err('Anjali', `select public.task_add('other', 'X', now() + interval '2 hours', $1, null, $2)`, [gLeads[0].id, who.Gaurav.staff])));
const callTask = (await one(`select id from public.tasks where lead_id = $1 and kind = 'call_back' and status = 'open' limit 1`, [L1.id])).id;
ok('calls close through the outcome sheet, not by hand', /use_its_action/.test(await err('Aryan', `select public.task_done($1, 'Done')`, [callTask])));
const other = await asOne('Gaurav', `select * from public.task_add('other', 'Check the roof photo', now() + interval '1 day', $1)`, [gLeads[0].id]);
ok('a task closes only with an outcome', /outcome_required/.test(await err('Gaurav', `select public.task_done($1, '')`, [other.id]))
  && (await asOne('Gaurav', `select * from public.task_done($1, 'Photo is fine')`, [other.id])).status === 'done');
const queued = await asOne('Shravan (Manager)', `select * from public.task_add('quote', 'Make the quote', null, $1, null, null, null, true)`, [gLeads[1].id]);
ok('a quote task can wait in the office queue with nobody on it', queued.owner_id === null && queued.reason === 'Office queue');
ok('someone takes it from the queue', (await asOne('Gaurav', `select * from public.task_take($1)`, [queued.id])).owner_id === who.Gaurav.staff
  && /not_in_queue/.test(await err('Anjali', `select public.task_take($1)`, [queued.id])));
await asOne('Gaurav', `select * from public.task_add_helper($1, $2)`, [queued.id, who.Aryan.staff]);
ok('a helper sees the task on his My Day, and its lead', (await asAll('Aryan', `select * from public.my_day()`)).some(t => t.task_id === queued.id && t.is_helper)
  && await seen('Aryan', 'leads', gLeads[1].id));
ok('My Day of someone else only for those who follow the team', /not_allowed/.test(await err('Aryan', `select * from public.my_day($1)`, [who.Gaurav.staff]))
  && (await asAll('Anjali', `select * from public.my_day($1)`, [who.Gaurav.staff])).length > 0);
// a fixed day for Test Exec: late, today, tomorrow and done, in order
const tx = who['Test Exec'].staff;
// (Build 14, note 21: the owner adds them for Test Exec, as an executive's own lead lands with the telecaller)
const X1 = await one(`select * from private.lead_create($1, $2, 'Weak Lead', '9811120030', 'Bodla', 'call', '{}', $3)`, [who.Shravan.staff, IST('2026-11-03', '09:00'), tx]);
const X2 = await one(`select * from private.lead_create($1, $2, 'Strong Lead', '9811120031', 'Bodla', 'call', '{"own_house": true, "monthly_bill": 5000}', $3)`, [who.Shravan.staff, IST('2026-11-03', '09:00'), tx]);
const mk = (title, lead, dueAt) => one(`select private.task_new($1, $2, 'follow_up', $3, $4, $1, $5) as id`, [tx, IST('2026-11-01', '12:00'), title, dueAt, lead]);
await mk('A late yesterday', X1.id, IST('2026-11-02', '15:00'));
await mk('B late this morning', X1.id, IST('2026-11-03', '09:30'));
await mk('C at 4 pm, weak', X1.id, IST('2026-11-03', '16:00'));
await mk('D at 4 pm, strong', X2.id, IST('2026-11-03', '16:00'));
await mk('E tomorrow', X1.id, IST('2026-11-04', '11:00'));
await mk('F next week', X1.id, IST('2026-11-10', '11:00'));
const gDone = await mk('G done this morning', X1.id, IST('2026-11-03', '10:00'));
await one(`select private.task_close($1, $2, $3, 'done', 'Talked')`, [tx, IST('2026-11-03', '10:30'), gDone.id]);
const md = await all(`select title, section from private.my_day($1, $2) order by sort_order`, [tx, IST('2026-11-03', '12:00')]);
ok('My Day: late first (oldest first), then today in time order with the stronger lead first, then tomorrow, then done',
  md.map(r => r.title).join(' | ') === 'A late yesterday | B late this morning | First call: Strong Lead | First call: Weak Lead | D at 4 pm, strong | C at 4 pm, weak | E tomorrow | G done this morning'
  && md[0].section === 'late' && md[4].section === 'today' && md[6].section === 'tomorrow' && md[7].section === 'done', JSON.stringify(md));

console.log('\nwon: the job is made');
ok('own funds need a token', /token_required/.test(await err('Anjali', `select public.lead_mark_won($1, 170000, 'own_funds')`, [L1.id])));
ok('a token needs its receipt photo', /receipt_required/.test(await err('Anjali', `select public.lead_mark_won($1, 170000, 'own_funds', 5000, 'upi')`, [L1.id])));
ok('a loan job needs the bank amount', /bank_amount_required/.test(await err('Aryan', `select public.lead_mark_won($1, 190000, 'bank_loan', 5000, 'cash', 'r/t.jpg')`, [L6.id])));
const J1 = await asOne('Anjali', `select * from public.lead_mark_won($1, 170000, 'own_funds', 5000, 'upi', 'r/token-101.jpg')`, [L1.id]);
ok('the job is made at Booking with a job number', /^STG_\d{4}_\d{3}$/.test(J1.job_no) && J1.stage === 'booking' && J1.state === 'active' && Number(J1.system_kw) === 3 && J1.tracking_code.length === 64, JSON.stringify(J1));
const plan = await all(`select kind, amount_due::int as due, status from public.payment_steps where job_id = $1 order by position`, [J1.id]);
ok('the cash plan: token, 35% at booking less the token, 50% before dispatch, 15% after installation',
  plan.map(p => `${p.kind}:${p.due}:${p.status}`).join(' ') === 'token:5000:collected booking:54500:due before_dispatch:85000:not_due after_installation:25500:not_due', JSON.stringify(plan));
const steps1 = await all(`select recipe_key, status, owner_id from public.job_steps where job_id = $1 and stage = 'booking' order by position`, [J1.id]);
ok('Booking: the token is done, the documents wait with Aryan and Akansha', steps1.map(s => `${s.recipe_key}:${s.status}`).join(' ') === 'token:done scan_documents:todo updates_number:todo verify_documents:todo'
  && steps1.find(s => s.recipe_key === 'verify_documents').owner_id === who.Akansha.staff, JSON.stringify(steps1));
ok('a Torrent job has no DVVNL hand file; a residential one has its subsidy stage', !(await one(`select count(*)::int as n from public.job_steps where job_id = $1 and recipe_key = 'dvvnl_file'`, [J1.id])).n
  && (await one(`select count(*)::int as n from public.job_steps where job_id = $1 and stage = 'subsidy'`, [J1.id])).n === 3);
ok('the documents checklist starts Missing', (await one(`select count(*) filter (where status = 'missing' and required)::int as n from public.documents where job_id = $1`, [J1.id])).n === 7);
// Build 14 (note 15): the survey's unmet load check is the Load enhancement step from booking day, not a fix task
ok('the survey\'s unmet load check is the Load enhancement step, with Pankaj\'s task on booking day',
  (await one(`select t.owner_id from public.tasks t join public.job_steps s on s.id = t.ref_id
              where t.job_id = $1 and s.recipe_key = 'load_enhancement' and t.status = 'open'`, [J1.id]))?.owner_id === who.Pankaj.staff
  && (await all(`select 1 from public.tasks where job_id = $1 and kind = 'fix'`, [J1.id])).length === 0);
const wonLead = await one(`select status, stage, customer_id from public.leads where id = $1`, [L1.id]);
ok('the lead is Won and the customer record is made from it', wonLead.status === 'won' && wonLead.stage === 'won'
  && (await one(`select name, phones from public.customers where id = $1`, [wonLead.customer_id])).phones[0] === '9811120001'
  && (await tasksOf(L1.id, `and status = 'open' and kind in ('follow_up', 'call_back', 'quote')`)).length === 0);
ok('people on the job: the telecaller, the sales executive and who surveyed',
  (await all(`select role from public.job_people where job_id = $1 order by role`, [J1.id])).map(r => r.role).join(',') === 'sales_executive,surveyor,telecaller');
ok('Aryan gets the won moment, as Anjali recorded the token', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'won'`, [who.Aryan.staff])).length === 1);

console.log('\njobs: who sees what');
ok('the sales executive sees his job and its money; another executive does not see it', await seen('Aryan', 'jobs', J1.id) && !(await seen('Gaurav', 'jobs', J1.id))
  && (await asAll('Aryan', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 4);
ok('the document coordinator sees every job, its documents and its money', await seen('Akansha', 'jobs', J1.id)
  && (await asAll('Akansha', `select 1 from public.documents where job_id = $1`, [J1.id])).length === 8 && (await asAll('Akansha', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 4);
ok('the installation lead and inventory see the job, but no money and no ID documents', await seen('Saurav', 'jobs', J1.id) && await seen('Pankaj', 'jobs', J1.id)
  && (await asAll('Saurav', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 0 && (await asAll('Pankaj', `select 1 from public.collections where job_id = $1`, [J1.id])).length === 0
  && (await asAll('Saurav', `select 1 from public.documents where job_id = $1`, [J1.id])).length === 0);
// Build 14 (note 2): being the job's telecaller no longer opens the job; the lead shows its line (lead_jobs)
const anjaliJobs = await asAll('Anjali', `select * from public.lead_jobs($1)`, [L1.id]);
ok('the telecaller sees her customer\'s job as a line on the lead, without opening it or its money', !(await seen('Anjali', 'jobs', J1.id))
  && anjaliJobs.length === 1 && anjaliJobs[0].job_no === J1.job_no && anjaliJobs[0].can_open === false && anjaliJobs[0].stage === 'booking'
  && (await asAll('Anjali', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 0, JSON.stringify(anjaliJobs));
ok('an installer sees only the jobs he is put on', !(await seen('Ravi (installer)', 'jobs', J1.id)));
ok('the installation lead adds installers to his team', (await asOne('Saurav', `select * from public.job_add_person($1, $2, 'installer')`, [J1.id, who['Ravi (installer)'].staff])).role === 'installer'
  && await seen('Ravi (installer)', 'jobs', J1.id) && /not_allowed/.test(await err('Saurav', `select public.job_add_person($1, $2, 'approver')`, [J1.id, who.Gaurav.staff])));
ok('the job list shows the price only to those who see money', (await asOne('Aryan', `select price::int as p from public.job_list where id = $1`, [J1.id])).p === 170000
  && (await asOne('Saurav', `select price from public.job_list where id = $1`, [J1.id])).price === null);

console.log('\njobs: documents and the Booking stage');
ok('the stage waits for its steps', /steps_open/.test(await err('Aryan', `select public.job_next_stage($1)`, [J1.id])));
const reqDocs = ['aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'photo', 'ownership_proof'];
ok('a document is received with its file', /file_required/.test(await err('Aryan', `select public.document_mark($1, 'pan', 'received')`, [J1.id])));
for (const k of reqDocs) await asOne('Aryan', `select * from public.document_mark($1, $2, 'received', $3)`, [J1.id, k, `jobs/${J1.job_no}/${k}.pdf`]);
ok('every required document in: the scan step is done by itself', (await one(`select status from public.job_steps where job_id = $1 and recipe_key = 'scan_documents'`, [J1.id])).status === 'done');
ok('the sales executive cannot verify documents', /not_allowed/.test(await err('Aryan', `select public.document_mark($1, 'pan', 'verified')`, [J1.id])));
ok('a rejection needs a reason', /reason_required/.test(await err('Akansha', `select public.document_mark($1, 'aadhaar_front', 'rejected')`, [J1.id])));
await asOne('Akansha', `select * from public.document_mark($1, 'aadhaar_front', 'rejected', null, 'Name does not match the bill')`, [J1.id]);
ok('a rejected document goes back to the sales executive as a task', (await one(`select owner_id from public.tasks where job_id = $1 and kind = 'document' and status = 'open'`, [J1.id])).owner_id === who.Aryan.staff);
await asOne('Aryan', `select * from public.document_mark($1, 'aadhaar_front', 'received', $2)`, [J1.id, `jobs/${J1.job_no}/aadhaar_front_2.pdf`]);
for (const k of reqDocs) await asOne('Akansha', `select * from public.document_mark($1, $2, 'verified')`, [J1.id, k]);
ok('every document verified: Documents verified is done by itself', (await one(`select status, done_by from public.job_steps where job_id = $1 and recipe_key = 'verify_documents'`, [J1.id])).done_by === who.Akansha.staff
  && (await all(`select 1 from public.tasks where job_id = $1 and kind = 'document' and status = 'open'`, [J1.id])).length === 0);
const updStep = (await one(`select id from public.job_steps where job_id = $1 and recipe_key = 'updates_number'`, [J1.id])).id;
ok('nobody else does a step that is not theirs', /not_allowed/.test(await err('Pankaj', `select public.job_step_done($1)`, [updStep])));
await asOne('Aryan', `select * from public.job_step_done($1, null, 'Saved on his phone')`, [updStep]);
const reg = await asOne('Aryan', `select * from public.job_next_stage($1, 'Documents verified')`, [J1.id]);
ok('Booking done: the job moves to Registration and the document coordinator gets her 5 steps', reg.stage === 'registration'
  && (await all(`select 1 from public.tasks where job_id = $1 and kind = 'job_step' and status = 'open' and owner_id = $2`, [J1.id, who.Akansha.staff])).length === 5
  && (await one(`select count(*)::int as n from public.job_stage_history where job_id = $1`, [J1.id])).n === 2);
ok('Registration runs: register, agreement made, stamped by Pankaj, uploaded, feasibility report, approved last',
  (await all(`select recipe_key, owner_id from public.job_steps where job_id = $1 and stage = 'registration' order by position`, [J1.id]))
    .map(r => r.recipe_key + (r.owner_id === who.Pankaj.staff ? '*' : '')).join(',')
    === 'portal_register,agreement_made,agreement_stamped*,agreement_sent,feasibility_report,agreement_approved');
const stepId = async (job, key) => (await one(`select id from public.job_steps where job_id = $1 and recipe_key = $2`, [job, key])).id;
ok('registration needs the application number', /value_required/.test(await err('Akansha', `select public.job_step_done($1)`, [await stepId(J1.id, 'portal_register')])));
await asOne('Akansha', `select * from public.job_step_done($1, 'PMSG/UP/2026/100045')`, [await stepId(J1.id, 'portal_register')]);
ok('registered: the portal age clock starts', (await asOne('Akansha', `select portal_app_no, portal_age_days from public.job_list where id = $1`, [J1.id])).portal_age_days === 0);

console.log('\njobs: payments, collections and cheques');
const VALUES = { portal_register: 'PMSG/UP/2026/100099', install: '3', dcr_number: '1234567890123456', net_meter: 'TP-NM-55012' };
const PROOF = { net_meter: 'p/net-meter.jpg', handover: 'p/handover.jpg' };
const finishStage = async (job, by = who['Shravan (Manager)'].staff) => {
  for (const s of await all(`select id, recipe_key from public.job_steps where job_id = $1 and stage = (select stage from public.jobs where id = $1)
                              and status = 'todo' and not optional order by position`, [job])) {
    await one(`select private.job_step_done($1, now(), $2, $3, null, $4)`, [by, s.id, VALUES[s.recipe_key] ?? null, PROOF[s.recipe_key] ?? null]);
  }
  return one(`select * from private.job_next_stage($1, now(), $2)`, [by, job]);
};
await finishStage(J1.id);
ok('DISCOM approval, then Payment: the 50% before dispatch is due now', (await finishStage(J1.id)).stage === 'payment'
  && (await one(`select status from public.payment_steps where job_id = $1 and kind = 'before_dispatch'`, [J1.id])).status === 'due');
ok('the Payment stage waits for the money to be verified', /payment_not_verified/.test(await err('Aryan', `select public.job_step_done($1)`, [await stepId(J1.id, 'cash_before_dispatch')])));
const stepOf = async (job, kind) => (await one(`select id from public.payment_steps where job_id = $1 and kind = $2`, [job, kind])).id;
ok('cash needs the receipt photo', /receipt_required/.test(await err('Aryan', `select public.payment_collect($1, 50000, 'cash')`, [await stepOf(J1.id, 'booking')])));
const c50 = await asOne('Aryan', `select * from public.payment_collect($1, 50000, 'cash', '{"receipt_path": "r/c1.jpg"}', $2)`, [await stepOf(J1.id, 'booking'), await atDay(2, '17:00')]);
const bk = await one(`select amount_paid::int as paid, status, collect_at = $2::timestamptz as dated from public.payment_steps where id = $1`, [await stepOf(J1.id, 'booking'), await atDay(2, '17:00')]);
ok('less than agreed: the balance stays on the step with the new date', c50.state === 'collected' && c50.receipt_no > 0 && bk.paid === 50000 && bk.status === 'collection_set' && bk.dated, JSON.stringify(bk));
await asOne('Aryan', `select * from public.payment_collect($1, 10000, 'upi', '{"reference": "UPI-778812"}')`, [await stepOf(J1.id, 'booking')]);
ok('more than agreed: the extra moves to the next step', (await one(`select string_agg(kind || ':' || amount_paid::int, ' ' order by position) as s from public.payment_steps where job_id = $1`, [J1.id])).s
  === 'token:5000 booking:54500 before_dispatch:5500 after_installation:0');
ok('a cheque needs its number, bank, date and photo', /cheque_details_required/.test(await err('Aryan', `select public.payment_collect($1, 79500, 'cheque', '{"cheque_no": "004512"}')`, [await stepOf(J1.id, 'before_dispatch')])));
const chq = await asOne('Aryan', `select * from public.payment_collect($1, 79500, 'cheque', $2::jsonb)`, [await stepOf(J1.id, 'before_dispatch'),
  JSON.stringify({ cheque_no: '004512', cheque_bank: 'SBI Kamla Nagar', cheque_date: await dayIST(0), cheque_photo_path: 'r/chq.jpg' })]);
ok('a cheque starts with the executive, and the step shows it clearing', chq.state === 'with_executive' && chq.held_by === who.Aryan.staff
  && (await one(`select status from public.payment_steps where job_id = $1 and kind = 'before_dispatch'`, [J1.id])).status === 'cheque_clearing');
await asOne('Akansha', `select * from public.cheque_move($1, 'at_office')`, [chq.id]);
ok('received at the office: Akansha has it now', (await one(`select state, held_by from public.collections where id = $1`, [chq.id])).held_by === who.Akansha.staff);
ok('a deposit needs the bank, the date and the slip', /deposit_details_required/.test(await err('Akansha', `select public.cheque_move($1, 'deposited')`, [chq.id])));
await asOne('Akansha', `select * from public.cheque_move($1, 'deposited', $2::jsonb)`, [chq.id, JSON.stringify({ deposit_bank: 'HDFC Sanjay Place', deposit_on: await dayIST(0), deposit_slip_path: 'r/slip.jpg' })]);
ok('only Shravan marks a cheque cleared', /not_allowed/.test(await err('Akansha', `select public.cheque_move($1, 'cleared')`, [chq.id])));
await asOne('Shravan', `select * from public.cheque_move($1, 'cleared')`, [chq.id]);
ok('only the owner verifies cash and UPI', /not_allowed/.test(await err('Shravan (Manager)', `select public.collection_verify($1)`, [c50.id])));
for (const c of await all(`select id from public.collections where job_id = $1 and state = 'collected'`, [J1.id])) await asOne('Shravan', `select * from public.collection_verify($1)`, [c.id]);
ok('all verified and cleared: the 50% before dispatch is Verified', (await one(`select status from public.payment_steps where job_id = $1 and kind = 'before_dispatch'`, [J1.id])).status === 'verified');
// Build 14 (note 13): nobody ticks a payment step; the ledger did it when the last of the money was verified
ok('the ledger marks the 50% before dispatch done once the dues are clear', (await one(`select status, done_by from public.job_steps
  where id = $1`, [await stepId(J1.id, 'cash_before_dispatch')])).status === 'done');
ok('then the Payment stage moves on to Installation', (await asOne('Aryan', `select * from public.job_next_stage($1)`, [J1.id])).stage === 'installation');
const bounceJob = J1.id;
const chq2 = await asOne('Aryan', `select * from public.payment_collect($1, 25500, 'cheque', $2::jsonb)`, [await stepOf(J1.id, 'after_installation'),
  JSON.stringify({ cheque_no: '004513', cheque_bank: 'SBI Kamla Nagar', cheque_date: await dayIST(0), cheque_photo_path: 'r/chq2.jpg' })]);
await asOne('Shravan', `select * from public.cheque_move($1, 'bounced')`, [chq2.id]);
ok('a bounced cheque goes back to the executive as a task, and the step is due again',
  (await one(`select owner_id from public.tasks where ref_id = $1 and kind = 'cheque_bounced'`, [chq2.id])).owner_id === who.Aryan.staff
  && (await one(`select amount_paid::int as p from public.payment_steps where job_id = $1 and kind = 'after_installation'`, [bounceJob])).p === 0);
ok('installers do not see money lines on the job\'s activity', (await asAll('Saurav', `select kind from public.timeline where job_id = $1`, [J1.id])).every(r => r.kind !== 'payment')
  && (await asAll('Aryan', `select 1 from public.timeline where job_id = $1 and kind = 'payment'`, [J1.id])).length > 0);

console.log('\njobs: installation, net meter and on to Service');
ok('the capacity lock: installed kW must match the applied kW within 10%', /capacity_mismatch/.test(await err('Saurav', `select public.job_step_done($1, '3.5')`, [await stepId(J1.id, 'install')])));
ok('a step of a later stage waits for its stage', /step_not_now/.test(await err('Akansha', `select public.job_step_done($1, '1234567890123456')`, [await stepId(J1.id, 'dcr_number')])));
for (const k of ['dispatch', 'serials']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'dispatch' ? who.Pankaj.staff : who.Saurav.staff, await stepId(J1.id, k)]);
await asOne('Saurav', `select * from public.job_step_done($1, '3.24', 'After photos taken')`, [await stepId(J1.id, 'install')]);
await asOne('Pankaj', `select * from public.job_step_done($1, null, 'Thumbs up')`, [await stepId(J1.id, 'install_check')]);
ok('final approval is the manager\'s or the owner\'s, not the office\'s', /not_allowed/.test(await err('Akansha', `select public.job_step_done($1)`, [await stepId(J1.id, 'install_approve')])));
await asOne('Shravan (Manager)', `select * from public.job_step_done($1)`, [await stepId(J1.id, 'install_approve')]);
ok('people on the job: who installed, who checked and who approved', (await all(`select role from public.job_people where job_id = $1 and role in ('installation_lead', 'checker', 'approver')`, [J1.id])).length === 3
  && Number((await one(`select installed_kw from public.jobs where id = $1`, [J1.id])).installed_kw) === 3.24);
await asOne('Saurav', `select * from public.job_next_stage($1)`, [J1.id]);
ok('the DCR certificate number is 16 digits', /dcr_number_invalid/.test(await err('Akansha', `select public.job_step_done($1, '12345')`, [await stepId(J1.id, 'dcr_number')])));
ok('the net meter needs its number and photo', /value_required/.test(await err('Pankaj', `select public.job_step_done($1, 'TP-1')`, [await stepId(J1.id, 'net_meter')])));
const solarOn = await finishStage(J1.id);
ok('Net meter done: Solar ON, and the last 15% falls due', solarOn.stage === 'solar_on' && (await one(`select dcr_cert_no, net_meter_no from public.jobs where id = $1`, [J1.id])).net_meter_no === 'TP-NM-55012'
  && (await one(`select is_due from public.payment_steps where job_id = $1 and kind = 'after_installation'`, [J1.id])).is_due === true);
for (let i = 0; i < 2; i++) await finishStage(J1.id);
ok('Solar ON, Subsidy, then Service, the last stage', (await one(`select stage, solar_on_at is not null as on, central_subsidy_on is not null as sub from public.jobs where id = $1`, [J1.id])).stage === 'service'
  && /last_stage/.test(await err('Shravan', `select public.job_next_stage($1)`, [J1.id])));

console.log('\nloan jobs, cancelling a booking');
const J2 = await asOne('Aryan', `select * from public.lead_mark_won($1, 190000, 'bank_loan', 5000, 'cash', 'r/t2.jpg', 179000)`, [L6.id]);
const plan2 = await all(`select kind, amount_due::int as due, payer from public.payment_steps where job_id = $1 order by position`, [J2.id]);
ok('the loan plan: the token, the customer\'s balance and the bank\'s 70% and 30%', plan2.map(p => `${p.kind}:${p.due}`).join(' ') === 'token:5000 balance:6000 bank_first:125300 bank_last:53700', JSON.stringify(plan2));
const keys2 = (await all(`select recipe_key from public.job_steps where job_id = $1`, [J2.id])).map(r => r.recipe_key);
ok('a loan job carries the loan steps and the WCR; a token on an estimate puts the survey first', keys2.includes('loan_sanctioned') && keys2.includes('wcr_signed')
  && !keys2.includes('cash_before_dispatch') && keys2.includes('site_survey') && (await one(`select step from public.loans where job_id = $1`, [J2.id])).step === 'pre_check');
await asOne('Aryan', `select * from public.loan_save($1, '{"bank": "SBI", "branch": "Kamla Nagar", "pre_check": {"cibil": 742}}', true)`, [J2.id]);
ok('the pre-check done: the lead\'s loan dot comes back, and the track moves on', (await one(`select loan_precheck_done from public.leads where id = $1`, [L6.id])).loan_precheck_done === true
  && (await one(`select step from public.loans where job_id = $1`, [J2.id])).step === 'jan_samarth');
ok('bank work starts only after the portal registration', /registration_first/.test(await err('Aryan', `select public.loan_save($1, '{"e_token": "JS-1"}', true)`, [J2.id])));
ok('the bank coordinator\'s loan lane is closed to installers', /not_allowed/.test(await err('Saurav', `select public.loan_save($1)`, [J2.id])));
const cx = await asOne('Aryan', `select * from public.job_ask_cancel($1, 'Loan rejected', 'Bank said no on CIBIL')`, [J2.id]);
ok('staff only flag a cancel: the job shows Cancel asked and the owner is told', cx.status === 'asked' && (await one(`select state from public.jobs where id = $1`, [J2.id])).state === 'cancel_asked'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'cancel_asked'`, [who.Shravan.staff])).length === 1);
ok('only the owner cancels a booking', /not_allowed/.test(await err('Shravan (Manager)', `select public.job_decide_cancel($1, true)`, [J2.id])));
ok('a refund cannot be more than was paid', /refund_over_paid/.test(await err('Shravan', `select public.job_decide_cancel($1, true, 6000)`, [J2.id])));
const cd = await asOne('Shravan', `select * from public.job_decide_cancel($1, true, 5000, 'UPI to the customer')`, [J2.id]);
ok('cancelled, never deleted: open tasks stop, a refund still to pay is a task', cd.status === 'cancelled' && Number(cd.paid_amount) === 5000
  && (await one(`select state from public.jobs where id = $1`, [J2.id])).state === 'cancelled'
  && (await all(`select 1 from public.tasks where job_id = $1 and status = 'open' and kind <> 'refund'`, [J2.id])).length === 0
  && (await one(`select owner_id from public.tasks where job_id = $1 and kind = 'refund' and status = 'open'`, [J2.id])).owner_id === who.Shravan.staff);
await asOne('Shravan', `select * from public.job_refund_paid($1, 'UPI', $2::date)`, [J2.id, await dayIST(0)]);
ok('the refund marked paid', (await one(`select refund_paid_on is not null as v from public.job_cancellations where id = $1`, [cd.id])).v
  && (await all(`select 1 from public.tasks where job_id = $1 and status = 'open'`, [J2.id])).length === 0);
ok('a cancelled job takes no more steps', /job_not_active/.test(await err('Shravan (Manager)', `select public.job_step_done($1)`, [await stepId(J2.id, 'scan_documents')])));

console.log('\nservice tickets');
const tk = await asOne('Aryan', `select * from public.ticket_open($1, 'complaint', 'Generation low since Monday', 'low_generation', 'call')`, [J1.id]);
ok('a complaint goes to the inventory manager with its clocks: reply the same day, visit in 48 hours', tk.owner_id === who.Pankaj.staff && tk.reply_by !== null
  && (await one(`select due_at - opened_at = interval '2 days' as v from public.service_tickets where id = $1`, [tk.id])).v
  && (await one(`select owner_id from public.tasks where id = $1`, [tk.task_id])).owner_id === who.Pankaj.staff);
const pc = await one(`select * from private.ticket_open($1, now(), $2, 'portal_complaint', 'Complaint on the portal')`, [who.Shravan.staff, J1.id]);
ok('a portal complaint has its 8-day clock', (await one(`select due_at - opened_at = interval '8 days' as v from public.service_tickets where id = $1`, [pc.id])).v);
ok('only its owner (or the office) closes it, with what was done', /not_allowed/.test(await err('Aryan', `select public.ticket_close($1, 'Cleaned')`, [tk.id]))
  && /resolution_required/.test(await err('Pankaj', `select public.ticket_close($1, ' ')`, [tk.id])));
const tkc = await asOne('Pankaj', `select * from public.ticket_close($1, 'Panels cleaned, inverter reset', true, 5, array['s/after.jpg'], '12.4 kWh today')`, [tk.id]);
ok('closed with the customer\'s confirmation and rating', tkc.status === 'closed' && tkc.rating === 5 && (await one(`select status from public.tasks where id = $1`, [tk.task_id])).status === 'done');

console.log('\nrow security on the new tables');
ok('nobody writes leads directly', /permission denied/.test(await err('Aryan', `insert into public.leads (name, phones, source) values ('X', array['9811129999'], 'call')`)));
ok('nobody changes tasks or steps directly', /permission denied/.test(await err('Aryan', `update public.tasks set status = 'done' where owner_id = $1`, [who.Aryan.staff]))
  && /permission denied/.test(await err('Saurav', `update public.job_steps set status = 'done' where job_id = $1`, [J1.id])));
ok('signed-out visitors read no lead or job', /permission denied/.test(await (async () => { await db.exec('set role anon'); const e = await fails('select * from public.leads'); await db.exec('reset role'); return e; })()));
// (since the step recipe migration, Settings changes the recipe through its functions only; see the end)
ok('nobody edits the step recipe directly', /permission denied/.test(await err('Shravan', `update public.job_step_recipe set due_days = 16 where key = 'discom_feasibility'`))
  && /permission denied/.test(await err('Aryan', `update public.job_step_recipe set due_days = 99`)));
ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_create($1, now(), 'X', '9811129998', 'Agra')`, [who.Aryan.staff])));

console.log('\nmore paths: corrections, help outcomes, calling off, skipping, keeping a booking');
const up = await asOne('Gaurav', `select * from public.lead_update($1, '{"address": "12 Shastri Nagar", "phones": ["98111 20010", "+91 9811120040"], "stage": "won"}')`, [gLeads[0].id]);
ok('a correction changes the typed fields only, and says so on the timeline', up.address === '12 Shastri Nagar' && up.phones.length === 2 && up.stage === 'survey_booked'
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'details' order by id desc limit 1`, [gLeads[0].id])).summary === 'Details updated by Gaurav: address, phones',
  JSON.stringify([up.address, up.phones, up.stage, await all(`select summary from public.timeline where lead_id = $1 and kind = 'details'`, [gLeads[0].id])]));
const hk = await asOne('Gaurav', `select * from public.help_ask($1, 'Wants to deal with the office')`, [gLeads[0].id]);
await asOne('Anjali', `select * from public.help_close($1, 'taken', 'Customer wants the office to handle it')`, [hk.id]);
ok('the helper keeps the lead: it is hers and he is told', (await one(`select owner_id from public.leads where id = $1`, [gLeads[0].id])).owner_id === who.Anjali.staff
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'lead_moved' and ref_id = $2`, [who.Gaurav.staff, gLeads[0].id])).length === 1);
const hr = await asOne('Gaurav', `select * from public.help_ask($1, 'Prefers to speak to someone senior')`, [gLeads[1].id]);
await asOne('Anjali', `select * from public.help_close($1, 'reassigned', 'Aryan knows the area', null, $2)`, [hr.id, who.Aryan.staff]);
ok('or gives it to another executive, with a first task for him', (await one(`select owner_id from public.leads where id = $1`, [gLeads[1].id])).owner_id === who.Aryan.staff
  && (await tasksOf(gLeads[1].id, `and status = 'open' and kind = 'understand_call'`)).length === 1);
const b10s = await asOne('Gaurav', `select * from public.survey_cancel($1, 'Customer travelling')`, [b9.id]);
ok('a visit can be called off with a reason; its tasks stop', b10s.status === 'cancelled' && (await all(`select 1 from public.tasks where ref_id = $1 and status = 'open'`, [b9.id])).length === 0);
const sc2 = await asOne('Aryan', `select * from public.site_check_ask($1, $2, array['roof_strength'])`, [L6.id, await atDay(2, '12:00')]).catch(() => null);
ok('a technical check on a won lead is refused', sc2 === null);
const L7 = gLeads[2];
const sc3 = await asOne('Gaurav', `select * from public.site_check_ask($1, $2, array['roof_strength'], 'Old tin shed')`, [L7.id, await atDay(2, '12:00')]);
ok('Not feasible needs the reason', /reason_required/.test(await err('Saurav', `select public.site_check_record($1, 'not_feasible')`, [sc3.id]))
  && (await asOne('Saurav', `select * from public.site_check_record($1, 'not_feasible', null, 'Tin shed cannot take the structure')`, [sc3.id])).result === 'not_feasible');
const J3 = await one(`select * from private.lead_mark_won($1, now(), $2, 120000, 'own_funds', 2000, 'cash', 'r/t3.jpg')`, [who.Gaurav.staff, L7.id]);
ok('only the office skips a step, with the reason', /not_allowed/.test(await err('Gaurav', `select public.job_step_skip($1, 'x')`, [await stepId(J3.id, 'updates_number')]))
  && (await asOne('Akansha', `select * from public.job_step_skip($1, 'Customer has no WhatsApp')`, [await stepId(J3.id, 'updates_number')])).status === 'skipped');
await asOne('Gaurav', `select * from public.job_ask_cancel($1, 'Family decided against')`, [J3.id]);
ok('a second cancel request waits for the first', /cancel_already_asked/.test(await err('Gaurav', `select public.job_ask_cancel($1, 'Again')`, [J3.id])));
const kept = await asOne('Shravan', `select * from public.job_decide_cancel($1, false, null, null, null, 'Spoke to the family, they go ahead')`, [J3.id]);
ok('the owner can keep the booking: the job goes on', kept.status === 'kept' && (await one(`select state from public.jobs where id = $1`, [J3.id])).state === 'active');
ok('the office adds people to a job; others cannot', (await asOne('Akansha', `select * from public.job_add_person($1, $2, 'bank')`, [J3.id, who.Aryan.staff])).role === 'bank'
  && /not_allowed/.test(await err('Gaurav', `select public.job_add_person($1, $2, 'installer')`, [J3.id, who['Ravi (installer)'].staff])));
ok('the stage words are read only, even for Settings', /permission denied/.test(await err('Shravan', `update public.stage_names set label = 'X' where key = 'new'`)));

// ---------- end of the CRM and jobs tests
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

console.log('\nroles editor and people');
const roleOf = async (key) => (await one(`select id from public.roles where key = $1`, [key])).id;
const rightsOf = async (key) => (await one(`select rights from public.roles where key = $1`, [key])).rights;
const asFails = (name, sql, params = []) => as(name, () => fails(sql, params));
const catalogue = (await all(`select key from public.rights`)).map(r => r.key);
ok('every right a role holds is in the catalogue',
  (await one(`select count(*)::int as n from public.roles where not (rights <@ $1::text[])`, [catalogue])).n === 0);
ok('the rights nothing checks yet are off the starting roles',
  (await one(`select count(*)::int as n from public.roles where rights && array['jobs.assigned', 'stock.manage', 'expenses.add']`)).n === 0);
// Build 14 (4.1): two rights left the catalogue, so the scan reads the functions and policies as they are now
// (pg_get_functiondef, pg_policies) instead of every migration's text, which keeps the old ones in history.
const liveText = (await all(`select pg_get_functiondef(p.oid) as d from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.prokind = 'f'`)).map(r => r.d).join('\n')
  + '\n' + (await all(`select coalesce(qual, '') || ' ' || coalesce(with_check, '') as d from pg_policies`)).map(r => r.d).join('\n');
const rightsChecked = new Set([
  ...[...liveText.matchAll(/(?:has_right|can|first_with_right)\((?:[a-z_.]+,\s*)?'([a-z_]+\.[a-z_]+)'(?:::text)?\)/g)].map(m => m[1]),
  ...[...liveText.matchAll(/'([a-z_]+\.[a-z_]+)'(?:::text)? = any \(r\.rights\)/g)].map(m => m[1]),
]);
ok('the scan finds the rights the rules check', rightsChecked.has('leads.new') && rightsChecked.has('leads.watch') && rightsChecked.has('tasks.watch')
  && rightsChecked.has('leads.all'), JSON.stringify([...rightsChecked]));
ok('every right the rules check can be ticked in the editor', [...rightsChecked].every(k => catalogue.includes(k)),
  JSON.stringify([...rightsChecked].filter(k => !catalogue.includes(k))));
ok('the roles the rules name are built in', (await all(`select key from public.roles where is_system order by key`)).map(r => r.key).join(',')
  === 'installation_lead,manager,owner,sales_exec');
ok('only People can change roles', /not_allowed/.test(await asFails('Aryan', `select public.role_save(null, 'Bank desk', array['jobs.loans'])`)));
const bankDesk = await asOne('Shravan', `select * from public.role_save(null, 'Bank desk', array['loans.files', 'jobs.loans', 'jobs.loans'])`);
ok('a new role gets a key from its name, the next place and its rights once each, in order',
  bankDesk.key === 'bank_desk' && bankDesk.position === 10 && bankDesk.rights.join(',') === 'jobs.loans,loans.files' && !bankDesk.is_system,
  JSON.stringify(bankDesk));
ok('a role name is taken whatever the case', /name_taken/.test(await asFails('Shravan', `select public.role_save(null, 'bank DESK', '{}')`)));
ok('a role needs a name', /name_required/.test(await asFails('Shravan', `select public.role_save(null, '   ', '{}')`)));
ok('a role holds only rights from the list', /unknown_right/.test(await asFails('Shravan', `select public.role_save(null, 'Store', array['stock.manage'])`)));
const tele = await roleOf('telecaller');
const renamed = await asOne('Shravan', `select * from public.role_save($1, 'Telecaller and follow-ups', $2)`, [tele, await rightsOf('telecaller')]);
ok('renaming keeps the key, so the rules still find the role', renamed.key === 'telecaller' && renamed.name === 'Telecaller and follow-ups');
await asOne('Shravan', `select * from public.role_save($1, 'Telecaller', $2)`, [tele, await rightsOf('telecaller')]);
const ownerRights = await rightsOf('owner');
// Build 14 (note 3): the owner role keeps every owner_locked right, refused as owner_keeps_rights
ok('the owner role keeps People and Settings', /owner_keeps_rights/.test(await asFails('Shravan',
  `select public.role_save($1, 'Owner', $2)`, [await roleOf('owner'), ownerRights.filter(r => r !== 'settings.edit')])) &&
  (await rightsOf('owner')).includes('settings.edit'));
await asOne('Shravan', `select public.staff_set_roles($1, array[$2, $3]::uuid[])`, [who.Gaurav.staff, await roleOf('sales_exec'), bankDesk.id]);
ok('one person can hold two roles, with the rights of both',
  (await as('Gaurav', () => one(`select public.has_right('loans.files') as a, public.has_right('money.collect') as b`))).a === true &&
  (await as('Gaurav', () => one(`select public.has_right('money.collect') as b`))).b === true);
ok('a role someone holds cannot be removed', /role_in_use/.test(await asFails('Shravan', `select public.role_remove($1)`, [bankDesk.id])));
await asOne('Shravan', `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Gaurav.staff, await roleOf('sales_exec')]);
ok('roles not listed are taken off', !(await as('Gaurav', () => one(`select public.has_right('loans.files') as a`))).a);
await asOne('Shravan', `select public.role_remove($1)`, [bankDesk.id]);
ok('a role nobody holds is removed', (await one(`select count(*)::int as n from public.roles where key = 'bank_desk'`)).n === 0);
ok('a built-in role cannot be removed', /system_role/.test(await asFails('Shravan', `select public.role_remove($1)`, [await roleOf('manager')])));
const spare = await asOne('Shravan', `select * from public.role_save(null, 'Checker', '{}')`);
await db.query(`update public.job_step_recipe set role_key = 'checker' where key = 'install_check'`);
ok('a role that does a step cannot be removed', /role_has_steps/.test(await asFails('Shravan', `select public.role_remove($1)`, [spare.id])));
await db.query(`update public.job_step_recipe set role_key = 'inventory' where key = 'install_check'`);
await asOne('Shravan', `select public.role_remove($1)`, [spare.id]);
ok('someone always holds the owner role', /owner_needed/.test(await asFails('Shravan',
  `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Shravan.staff, await roleOf('manager')])) &&
  await roleKeys('Shravan (CEO)') === 'owner');
await asOne('Shravan', `select public.staff_set_roles($1, array[$2, $3]::uuid[])`, [who['Shravan (Manager)'].staff, await roleOf('manager'), await roleOf('owner')]);
ok('nobody takes People away from themselves', /keep_your_own/.test(await asFails('Shravan',
  `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Shravan.staff, await roleOf('manager')])));
await asOne('Shravan', `select public.staff_set_roles($1, array[$2]::uuid[])`, [who['Shravan (Manager)'].staff, await roleOf('manager')]);
ok('a person keeps at least one role', /role_required/.test(await asFails('Shravan', `select public.staff_set_roles($1, '{}')`, [who.Saurav.staff])));
ok('roles are given only through the functions', /row-level security|permission denied/.test(await asFails('Shravan',
  `insert into public.staff_roles (staff_id, role_id) values ($1, $2)`, [who.Saurav.staff, await roleOf('installer')])) &&
  /row-level security|permission denied|0 rows/.test((await asFails('Shravan', `update public.roles set rights = '{}' where key = 'telecaller' returning 1`)) ?? '0 rows'));
ok('the starting team keeps its roles after all that', await roleKeys('Shravan (CEO)') === 'owner' && await roleKeys('Shravan (Manager)') === 'manager'
  && await roleKeys('Gaurav') === 'sales_exec' && (await rightsOf('telecaller')).includes('leads.new'));   // Build 14: leads.new took the place of leads.sales_team
const ravi = await asOne('Shravan', `select * from public.staff_add('  Ravi Kumar ', '+91 98765 43210', array[$1]::uuid[])`, [await roleOf('installer')]);
ok('a new person: the name, the phone as 10 digits, checks in, their role', ravi.name === 'Ravi Kumar' && ravi.phone === '9876543210'
  && ravi.tracked === true && ravi.auth_user_id === null && await roleKeys('Ravi Kumar') === 'installer', JSON.stringify(ravi));
ok('a phone number belongs to one person', /phone_taken/.test(await asFails('Shravan', `select public.staff_add('Ravi again', '9876543210', array[$1]::uuid[])`, [await roleOf('installer')])));
ok('a phone number must be a mobile number', /phone_invalid/.test(await asFails('Shravan', `select public.staff_add('Someone', '12345', array[$1]::uuid[])`, [await roleOf('installer')])));
ok('a new person needs a role', /role_required/.test(await asFails('Shravan', `select public.staff_add('No role', null, '{}')`)) &&
  (await one(`select count(*)::int as n from public.staff where name = 'No role'`)).n === 0);
const ravi2 = await asOne('Shravan', `select * from public.staff_update($1, 'Ravi Kumar Singh', false, true)`, [ravi.id]);
ok('People change the name, the check-in and the standing approval for sites', ravi2.name === 'Ravi Kumar Singh' && !ravi2.tracked && ravi2.away_preapproved);
ok('others cannot change a person', /not_allowed/.test(await asFails('Aryan', `select public.staff_update($1, 'Aryan', false, true)`, [who.Aryan.staff])));
const aryanPhoto = `${who.Aryan.staff}/p20261102.jpg`;
ok('you set your own photo', (await asOne('Aryan', `select * from public.staff_set_photo($1, $2)`, [who.Aryan.staff, aryanPhoto])).photo_path === aryanPhoto);
ok('not someone else\'s', /not_allowed/.test(await asFails('Aryan', `select public.staff_set_photo($1, $2)`, [who.Gaurav.staff, `${who.Gaurav.staff}/a.jpg`])));
ok('People set anyone\'s', (await asOne('Shravan', `select * from public.staff_set_photo($1, $2)`, [who.Gaurav.staff, `${who.Gaurav.staff}/g1.jpg`])).photo_path !== null);
ok('a photo sits in the person\'s own folder', /invalid_value/.test(await asFails('Shravan', `select public.staff_set_photo($1, $2)`, [who.Gaurav.staff, `${who.Aryan.staff}/g1.jpg`])) &&
  /invalid_value/.test(await asFails('Shravan', `select public.staff_set_photo($1, $2)`, [who.Gaurav.staff, `${who.Gaurav.staff}/../x.jpg`])));
ok('null takes the photo off', (await asOne('Shravan', `select * from public.staff_set_photo($1, null)`, [who.Gaurav.staff])).photo_path === null);
const putPhoto = (name, folder) => asFails(name, `insert into storage.objects (bucket_id, name, owner) values ('profile-photos', $1, $2)`,
  [`${folder}/x${Date.now()}.jpg`, who[name].uid]);
ok('the photo upload goes into your own folder only', (await putPhoto('Aryan', who.Aryan.staff)) === null && /row-level security/.test(await putPhoto('Aryan', who.Gaurav.staff)));
ok('People upload for anyone', (await putPhoto('Shravan', who.Saurav.staff)) === null);
ok('everyone in the team sees the photos', (await as('Pankaj', () => one(`select count(*)::int as n from storage.objects where bucket_id = 'profile-photos'`))).n === 2);
ok('every change is in the activity log', (await one(`select count(distinct action)::int as n from public.activity_log
  where action in ('role.added', 'role.changed', 'role.removed', 'staff.roles', 'staff.added', 'staff.changed', 'staff.photo')`)).n === 7);
ok('the rights list is read only', /permission denied/.test(await asFails('Shravan', `insert into public.rights (key, area, position, label) values ('x.y', 'team', 9, 'X')`)));

console.log('\ndemo data (supabase/demo/demo_data.sql, for the test database)');
const demoSql = readFileSync(join(root, 'demo', 'demo_data.sql'), 'utf8');
const DEMO = `l.form_answers->>'demo' = 'true'`;
const demoCounts = () => one(`select
  (select count(*)::int from public.leads l where ${DEMO}) as leads,
  (select count(*)::int from public.jobs j join public.leads l on l.id = j.lead_id where ${DEMO}) as jobs,
  (select count(*)::int from public.service_tickets k join public.jobs j on j.id = k.job_id join public.leads l on l.id = j.lead_id where ${DEMO}) as tickets,
  (select count(*)::int from public.site_checks c join public.leads l on l.id = c.lead_id where ${DEMO}) as checks,
  (select count(*)::int from public.timeline e join public.leads l on l.id = e.lead_id where ${DEMO}) as lines`);
const demoErr = await db.exec(demoSql).then(() => null, e => e.message + (e.where ? ' @ ' + e.where.split('\n')[0] : ''));
ok('demo data loads', demoErr === null, demoErr);
const dc1 = await demoCounts();
ok('demo: 30 leads, 10 jobs, 3 technical checks, 2 service tickets', dc1.leads === 30 && dc1.jobs === 10 && dc1.checks === 3 && dc1.tickets === 2, JSON.stringify(dc1));
ok('demo: every pipeline stage, Lost, Later and Not a fit', (await one(`select count(distinct case when status in ('lost', 'later', 'not_a_fit') then status else stage end)::int as n
  from public.leads l where ${DEMO}`)).n === 9);
ok('demo: jobs across the stages after booking', (await one(`select count(distinct j.stage)::int as n from public.jobs j join public.leads l on l.id = j.lead_id where ${DEMO}`)).n === 9);
ok('demo: open tasks due yesterday, today and tomorrow', ((await one(`select array_agg(distinct private.local_day(t.due_at) - private.local_day(now())) as d
  from public.tasks t left join public.jobs j on j.id = t.job_id join public.leads l on l.id = coalesce(t.lead_id, j.lead_id)
  where ${DEMO} and t.status = 'open'`)).d || []).filter(d => [-1, 0, 1].includes(d)).length === 3);
ok('demo: Anjali has a help request on top and a visit to assign', (await all(`select kind, section from private.my_day($1, now()) where status = 'open' order by sort_order`, [who.Anjali.staff]))
  .map(r => r.kind).filter(k => ['help_request', 'assign_visit'].includes(k)).join(',') === 'help_request,assign_visit',
  JSON.stringify(await all(`select kind, section, title from private.my_day($1, now()) where status = 'open' order by sort_order`, [who.Anjali.staff])));
const demoErr2 = await db.exec(demoSql).then(() => null, e => e.message);
const dc2 = await demoCounts();
ok('demo data loads again over itself, with the same counts', demoErr2 === null && JSON.stringify(dc2) === JSON.stringify(dc1), demoErr2 || JSON.stringify(dc2));

console.log('\nthe step recipe (on the demo jobs)');
const recipeRow = (key) => one(`select * from public.job_step_recipe where key = $1`, [key]);
const openRecipeCopies = (key) => all(`select st.id, st.owner_id, st.title, j.stage,
    (select t.owner_id from public.tasks t where t.ref_table = 'job_steps' and t.ref_id = st.id and t.status = 'open') as task_owner,
    (select t.title from public.tasks t where t.ref_table = 'job_steps' and t.ref_id = st.id and t.status = 'open') as task_title
  from public.job_steps st join public.jobs j on j.id = st.job_id
  where st.recipe_key = $1 and st.status = 'todo' and j.state <> 'cancelled'`, [key]);
ok('only Settings changes the steps', /not_allowed/.test(await asFails('Akansha', `select public.recipe_step_update('agreement_stamped', 'x', 'inventory', null, 2, false)`)));
const stamped0 = await openRecipeCopies('agreement_stamped');
ok('the demo has open stamp steps, Pankaj\'s, with his task on the job in Registration',
  stamped0.length >= 2 && stamped0.every(s => s.owner_id === who.Pankaj.staff) && stamped0.some(s => s.task_owner === who.Pankaj.staff), JSON.stringify(stamped0));
const stampTitle = (await recipeRow('agreement_stamped')).title;
await asOne('Shravan', `select * from public.recipe_step_update('agreement_stamped', $1, 'inventory', $2, 3, false)`, [stampTitle, who.Saurav.staff]);
const stamped1 = await openRecipeCopies('agreement_stamped');
ok('a step given to one named person: the open copies and their tasks go to him',
  stamped1.every(s => s.owner_id === who.Saurav.staff) && stamped1.some(s => s.task_owner === who.Saurav.staff) &&
  stamped1.filter(s => s.task_owner).every(s => s.task_owner === who.Saurav.staff), JSON.stringify(stamped1));
const stampRow = await recipeRow('agreement_stamped');
ok('the recipe keeps the role under the named person, with the new days', stampRow.role_key === 'inventory' && stampRow.staff_id === who.Saurav.staff && stampRow.due_days === 3);
await asOne('Shravan', `select * from public.recipe_step_update('agreement_stamped', $1, 'inventory', null, 2, false)`, [stampTitle]);
ok('back to the role: the open copies go to the first person with it', (await openRecipeCopies('agreement_stamped')).every(s => s.owner_id === who.Pankaj.staff));
await asOne('Shravan', `select * from public.recipe_step_update('agreement_stamped', 'Agreement stamped at the DISCOM office', 'inventory', null, 2, false)`);
const renamedCopies = await openRecipeCopies('agreement_stamped');
ok('new words reach the open copies and their tasks', renamedCopies.every(s => s.title === 'Agreement stamped at the DISCOM office') &&
  renamedCopies.filter(s => s.task_title).length > 0 &&
  renamedCopies.filter(s => s.task_title).every(s => s.task_title.startsWith('Agreement stamped at the DISCOM office: ')), JSON.stringify(renamedCopies));
await asOne('Shravan', `select * from public.recipe_step_update('agreement_stamped', $1, 'inventory', null, 2, false)`, [stampTitle]);
ok('a step needs words, a known role, an active person and sensible days',
  /title_required/.test(await asFails('Shravan', `select public.recipe_step_update('agreement_stamped', ' ', 'inventory', null, 2, false)`)) &&
  /unknown_role/.test(await asFails('Shravan', `select public.recipe_step_update('agreement_stamped', 'x', 'stamp_man', null, 2, false)`)) &&
  /not_staff/.test(await asFails('Shravan', `select public.recipe_step_update('agreement_stamped', 'x', 'inventory', $1, 2, false)`, [randomUUID()])) &&
  /invalid_value/.test(await asFails('Shravan', `select public.recipe_step_update('agreement_stamped', 'x', 'inventory', null, 500, false)`)));
const callStep = await asOne('Shravan', `select * from public.recipe_step_add('registration', 'Call the customer about the agreement', 'do', 'telecaller', null, 1, false, 'all', 'agreement_made')`);
const regKeys = async () => (await all(`select key from public.job_step_recipe where stage = 'registration' and applies_to <> 'off' order by position`)).map(r => r.key).join(',');
ok('a new step gets its own key and goes after the step picked; the rest move down',
  callStep.key === 'custom_call_the_customer_about_the_agreement' && callStep.custom &&
  await regKeys() === ['portal_register', 'agreement_made', callStep.key, 'agreement_stamped', 'agreement_sent', 'feasibility_report', 'agreement_approved'].join(','),
  await regKeys());
const callCopies = await all(`select st.id, st.status, st.owner_id, j.stage,
    (select count(*)::int from public.tasks t where t.ref_table = 'job_steps' and t.ref_id = st.id and t.status = 'open') as tasks
  from public.job_steps st join public.jobs j on j.id = st.job_id where st.recipe_key = $1`, [callStep.key]);
const jobsUpToRegistration = (await one(`select count(*)::int as n from public.jobs where state <> 'cancelled' and private.job_stage_pos(stage) <= 2`)).n;
ok('running jobs that have not passed the stage get it; those in it get the task, the others wait for the stage',
  callCopies.length === jobsUpToRegistration && callCopies.every(c => c.owner_id === who.Anjali.staff && c.status === 'todo') &&
  callCopies.some(c => c.stage === 'registration') && callCopies.filter(c => c.stage === 'registration').every(c => c.tasks === 1) &&
  callCopies.filter(c => c.stage === 'booking').every(c => c.tasks === 0), JSON.stringify(callCopies));
ok('the copies on jobs keep the recipe\'s order', (await one(`select count(*)::int as n from public.job_steps st
  join public.job_step_recipe r on r.key = st.recipe_key where st.stage = 'registration' and st.position <> r.position`)).n === 0);
const callStep2 = await asOne('Shravan', `select * from public.recipe_step_add('registration', 'Call the customer about the agreement', 'do', 'telecaller', null, 1)`);
ok('the same words again get a second key, at the end of the stage', callStep2.key === callStep.key + '_2' && callStep2.position === 8, JSON.stringify(callStep2));
const loanStep = await asOne('Shravan', `select * from public.recipe_step_add('payment', 'Bank file checked by the branch manager', 'check', 'sales_exec', null, 7, false, 'bank_loan')`);
const loanCopies = await all(`select j.pay_way, st.owner_id,
    (select p.staff_id from public.job_people p where p.job_id = j.id and p.role = 'sales_executive' limit 1) as exec
  from public.job_steps st join public.jobs j on j.id = st.job_id where st.recipe_key = $1`, [loanStep.key]);
ok('a step for loan jobs only reaches loan jobs, each with its own sales executive',
  loanCopies.length > 0 && loanCopies.every(c => c.pay_way === 'bank_loan' && c.owner_id === c.exec), JSON.stringify(loanCopies));
ok('Arka\'s own steps stay', /built_in_step/.test(await asFails('Shravan', `select public.recipe_step_remove('agreement_stamped')`)));
await asOne('Shravan', `select public.recipe_step_remove($1)`, [callStep2.key]);
const openCallTasks = async () => (await one(`select count(*)::int as n from public.tasks where title like 'Call the customer about the agreement:%' and status = 'open'`)).n;
ok('a step never done comes out completely, with its open tasks closed',
  (await one(`select count(*)::int as n from public.job_step_recipe where key = $1`, [callStep2.key])).n === 0 &&
  (await one(`select count(*)::int as n from public.job_steps where recipe_key = $1`, [callStep2.key])).n === 0 &&
  await openCallTasks() === callCopies.filter(c => c.stage === 'registration').length);
const doneCopy = callCopies.find(c => c.stage === 'registration');
await db.query(`update public.job_steps set status = 'done', done_at = now() where id = $1`, [doneCopy.id]);
await db.query(`update public.tasks set status = 'done' where ref_table = 'job_steps' and ref_id = $1`, [doneCopy.id]);
await asOne('Shravan', `select public.recipe_step_remove($1)`, [callStep.key]);
ok('a step done on a job stays on that job; new jobs no longer get it',
  (await recipeRow(callStep.key)).applies_to === 'off' &&
  (await one(`select count(*)::int as n from public.job_steps where recipe_key = $1`, [callStep.key])).n === 1 && await openCallTasks() === 0);
ok('a step taken out cannot be changed', /not_found/.test(await asFails('Shravan', `select public.recipe_step_update($1, 'x', 'telecaller', null, 1, false)`, [callStep.key])));
const spareDesk = await asOne('Shravan', `select * from public.role_save(null, 'Spare desk', '{}')`);
const spareStep = await asOne('Shravan', `select * from public.recipe_step_add('service', 'Spare desk call', 'do', 'spare_desk', null, 1)`);
ok('a role that does a step stays', /role_has_steps/.test(await asFails('Shravan', `select public.role_remove($1)`, [spareDesk.id])));
await db.query(`update public.job_steps set status = 'done' where id = (select id from public.job_steps where recipe_key = $1 limit 1)`, [spareStep.key]);
await asOne('Shravan', `select public.recipe_step_remove($1)`, [spareStep.key]);
await asOne('Shravan', `select public.role_remove($1)`, [spareDesk.id]);
ok('a role used only by steps taken out can be removed', (await one(`select count(*)::int as n from public.roles where key = 'spare_desk'`)).n === 0);
ok('the recipe changes only through the functions', /permission denied|row-level security/.test(
  (await asFails('Shravan', `update public.job_step_recipe set due_days = 9 where key = 'portal_register' returning 1`)) ?? 'no error'));

// ======================================================================== Build 14: jobs and money (db-jobs, contract 4.3 and 4.4)
// Jobs are made here with the private functions (the CEO adds the lead for its executive and records Won), then
// worked through the public functions as each person. finishStage (above) is the old Build 13 path.
const CEO = who.Shravan.staff;
const errOf = (name, sql, params = []) => as(name, async () => {
  try { await db.query(sql, params); return { message: '' }; } catch (e) { return { message: e.message, detail: e.detail, hint: e.hint }; }
});
let b14 = 0;
const b14Lead = async (name, details = {}, owner = 'Aryan') => {
  b14++;
  return one(`select * from private.lead_create($1, now(), $2, $3, 'Sikandra', 'call', $4::jsonb, $5)`,
    [CEO, name, String(9811150000 + b14), JSON.stringify(details), who[owner].staff]);
};
const b14Won = (lead, { price = 100000, pay = 'own_funds', token = 5000, bank = null, quote = null } = {}) =>
  one(`select * from private.lead_mark_won($1, now(), $2, $3, $4, $5, $6, $7, $8, $9)`,
    [CEO, lead.id, price, pay, token, token ? 'upi' : null, token ? `r/${lead.id}.jpg` : null, bank, quote]);
const b14Job = async (name, opts = {}, details = {}) => b14Won(await b14Lead(name, details), opts);
const qFor = (lead, kw) => one(`select * from private.quote_add($1, now(), $2, null, $3::jsonb)`, [CEO, lead.id, JSON.stringify({ price: 200000, system_kw: kw })]);
const stepRow = (job, key) => one(`select * from public.job_steps where job_id = $1 and recipe_key = $2`, [job.id, key]);
const stepTask = (stepIdValue) => one(`select * from public.tasks where ref_table = 'job_steps' and ref_id = $1 order by created_at desc limit 1`, [stepIdValue]);
const clearDues = async (job, stage = 'payment') => {
  for (const ps of await all(`select id, (amount_due - amount_paid)::text as left from public.payment_steps where job_id = $1 and payer = 'customer'
      and private.stage_pos('job', due_stage) <= private.stage_pos('job', $2) and amount_paid < amount_due order by position`, [job.id, stage])) {
    await one(`select private.receipt_record($1, now(), $2, $3::numeric, 'cash', 'milestone', 'customer', '{"receipt_path": "r/x.jpg"}', $4)`,
      [CEO, job.id, ps.left, ps.id]);
  }
  for (const c of await all(`select id from public.collections where job_id = $1 and state = 'collected' and kind <> 'refund'
      and reverses is null and reversed_by is null`, [job.id])) {
    await one(`select private.collection_verify($1, now(), $2)`, [CEO, c.id]);
  }
};
const runTo = async (job, stage) => {
  let j = await one(`select * from public.jobs where id = $1`, [job.id]);
  for (let guard = 0; j.stage !== stage && guard < 10; guard++) {
    if (j.stage === 'payment' && j.pay_way === 'own_funds') await clearDues(j, 'payment');
    j = await finishStage(j.id);
  }
  return j;
};
const planOf = async (job) => (await one(`select string_agg(kind || ':' || amount_due::int || ':' || amount_paid::int, ' ' order by position) as s
  from public.payment_steps where job_id = $1`, [job.id])).s;
const moneyOf = (job) => asOne('Shravan', `select planned::int, received::int, due_now::int, credit::int, refunded::int, bank_planned::int, bank_received::int
  from public.job_money where job_id = $1`, [job.id]);
const photos = (n, what = 'p') => Array.from({ length: n }, (_, i) => ({ path: `${what}-${i + 1}.jpg`, at: '2026-11-02T10:00:00Z', lat: 27.2, lng: 78.0 }));

console.log('\nBuild 14: the demo\'s jobs and money');
const demoMoney = await one(`select
  (select array_agg(distinct c.kind order by c.kind) from public.collections c join public.jobs j on j.id = c.job_id join public.leads l on l.id = j.lead_id
    where l.form_answers->>'demo' = 'true') as kinds,
  (select count(*)::int from public.collections c join public.jobs j on j.id = c.job_id join public.leads l on l.id = j.lead_id
    where l.form_answers->>'demo' = 'true' and c.reverses is not null) as reversals,
  (select count(*)::int from public.payment_steps ps join public.jobs j on j.id = ps.job_id join public.leads l on l.id = j.lead_id
    where l.form_answers->>'demo' = 'true' and ps.kind = 'variation') as variations,
  (select count(*)::int from public.jobs j join public.leads l on l.id = j.lead_id
    where l.form_answers->>'demo' = 'true' and private.job_credit(j.id) > 0) as credits,
  (select string_agg(s.recipe_key, ',' order by s.recipe_key) from public.job_steps s join public.jobs j on j.id = s.job_id join public.leads l on l.id = j.lead_id
    where l.form_answers->>'demo' = 'true' and s.recipe_key in ('estimate_paid', 'load_enhancement')
      and (s.values ? 'fee_receipt' or s.values ? 'receipt_photo')) as proof`);
ok('demo: receipts of every kind but refunds, one reversal, a variation, a credit, the estimate and the load enhancement with their proof',
  demoMoney.kinds.join(',') === 'advance,booking,loan_disbursement,margin,milestone' && demoMoney.reversals === 1 && demoMoney.variations === 1
  && demoMoney.credits === 1 && demoMoney.proof === 'estimate_paid,load_enhancement', JSON.stringify(demoMoney));

console.log('\nBuild 14: the jobs.reopen right');
const reopenRight = await one(`select * from public.rights where key = 'jobs.reopen'`);
ok('Reopen any step is a jobs right with its words', reopenRight && reopenRight.area === 'jobs' && reopenRight.label === 'Reopen any step'
  && reopenRight.detail === 'Take back a step done by mistake, at any stage, with a reason', JSON.stringify(reopenRight));
ok('the Owner and Manager roles hold it; the others do not', (await rightsOf('owner')).includes('jobs.reopen') && (await rightsOf('manager')).includes('jobs.reopen')
  && !(await rightsOf('sales_exec')).includes('jobs.reopen') && !(await rightsOf('doc_coordinator')).includes('jobs.reopen'));

console.log('\nBuild 14: the proof of Arka\'s steps');
const proofOf = async (key) => (await one(`select proof from public.job_step_recipe where key = $1`, [key])).proof;
const lockedKeys = (proof) => proof.filter(f => f.locked).map(f => f.key).join(',');
ok('today\'s needs are locked fields: application number, DCR number (16 digits), installed kW, the meter number and photo, the signed sheet',
  lockedKeys(await proofOf('portal_register')) === 'application_no' && lockedKeys(await proofOf('dcr_number')) === 'dcr_no'
  && (await proofOf('dcr_number'))[0].pattern === '^[0-9]{16}$' && lockedKeys(await proofOf('install')) === 'installed_kw'
  && (await proofOf('install'))[0].unit === 'kW' && lockedKeys(await proofOf('net_meter')) === 'meter_no,meter_photo'
  && lockedKeys(await proofOf('handover')) === 'signed_sheet');
const estProof = await proofOf('estimate_paid');
ok('Estimate paid asks for the receipt photo, the estimate number, the amount in rupees and the date paid',
  estProof.map(f => `${f.key}:${f.type}:${f.required}`).join(' ') === 'receipt_photo:photo:true estimate_no:text:true amount:number:true paid_on:date:true'
  && estProof[2].unit === '₹' && estProof[0].min === 1 && !estProof.some(f => f.locked), JSON.stringify(estProof));
const instProof = await proofOf('install');
ok('Install asks for at least 5 after photos and the inverter serial, beside the locked kW',
  instProof.map(f => `${f.key}:${f.type}`).join(' ') === 'installed_kw:number after_photos:photo inverter_serial:text' && instProof[1].min === 5);
ok('every field has the same keys: key, label, type, required, min, unit, options, pattern, locked',
  (await all(`select proof from public.job_step_recipe where proof <> '[]'`)).every(r => r.proof.every(f =>
    Object.keys(f).sort().join(',') === 'key,label,locked,min,options,pattern,required,type,unit')));

console.log('\nBuild 14: proof_missing for each kind of field');
const proofFields = [
  { key: 'site_photos', label: 'Site photos', type: 'photo', required: true, min: 2 },
  { key: 'load_kw', label: 'Load', type: 'number', required: true, unit: 'kW' },
  { key: 'ref_code', label: 'Reference code', type: 'text', required: true, pattern: '^[A-Z]{2}[0-9]{4}$' },
  { key: 'visit_on', label: 'Visit date', type: 'date', required: true },
  { key: 'office', label: 'Which office', type: 'choice', required: true, options: ['Torrent office', 'DVVNL office'] },
  { key: 'customer_present', label: 'Customer present', type: 'yesno', required: true },
  { key: 'remarks', label: 'Remarks', type: 'text', required: false, locked: true },
];
ok('a proof list is checked: a field of an unknown kind is refused with its key',
  (await errOf('Shravan', `select public.recipe_step_add('booking', 'Bad proof', 'do', 'sales_exec', null, 1, false, 'all', null, $1::jsonb)`,
    [JSON.stringify([{ key: 'odd', label: 'Odd', type: 'colour' }])])).detail === 'odd');
const proofStep = await asOne('Shravan', `select * from public.recipe_step_add('booking', 'Proof check', 'do', 'sales_exec', null, 1, false, 'all', null, $1::jsonb)`,
  [JSON.stringify(proofFields)]);
ok('a team step takes its proof in one shape, and the team cannot lock a field', proofStep.proof.length === 7 && proofStep.proof.every(f => !f.locked)
  && proofStep.proof[0].min === 2 && proofStep.proof[1].unit === 'kW' && proofStep.proof[4].options.length === 2, JSON.stringify(proofStep.proof));
const JP = await b14Job('Proof Check Customer');
const pStep = await stepRow(JP, proofStep.key);
ok('the job in that stage gets the step with its proof and a task for the sales executive', pStep && pStep.proof.length === 7
  && (await stepTask(pStep.id)).owner_id === who.Aryan.staff);
const tryDone = (vals) => errOf('Aryan', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [pStep.id, JSON.stringify(vals)]);
const good = { site_photos: photos(2), load_kw: 4.5, ref_code: 'TP1234', visit_on: '2026-11-05', office: 'Torrent office', customer_present: true };
const without = (k, extra = {}) => { const v = { ...good, ...extra }; delete v[k]; return v; };
for (const f of proofFields.filter(x => x.required)) {
  const e = await tryDone(without(f.key));
  ok(`a missing ${f.type} field: proof_missing, its key as detail and its label as hint (${f.key})`,
    e.message === 'proof_missing' && e.detail === f.key && e.hint === f.label, JSON.stringify(e));
}
ok('too few photos is missing proof too', (await tryDone({ ...good, site_photos: photos(1) })).detail === 'site_photos');
for (const [k, bad] of [['load_kw', 'four'], ['ref_code', 'x12'], ['visit_on', '2026-13-40'], ['office', 'Head office'], ['customer_present', 'yes'], ['site_photos', [42]]]) {
  const e = await tryDone({ ...good, [k]: bad });
  ok(`a ${k} of the wrong kind: invalid_value with its key`, e.message === 'invalid_value' && e.detail === k, JSON.stringify(e));
}
ok('nothing was saved by the refused tries', (await stepRow(JP, proofStep.key)).status === 'todo');
const pDone = await asOne('Aryan', `select * from public.job_step_done($1, null, 'All in', null, $2::jsonb)`,
  [pStep.id, JSON.stringify({ ...good, load_kw: '4.50', remarks: ' ', stray: 'dropped', extra_photos: ['p/extra.jpg'] })]);
ok('with every required field the step is done; values are kept in their kinds, extra photos too, other keys dropped',
  pDone.status === 'done' && pDone.values.load_kw === 4.5 && pDone.values.visit_on === '2026-11-05' && pDone.values.customer_present === true
  && pDone.values.site_photos.length === 2 && pDone.values.site_photos[0].at === '2026-11-02T10:00:00Z' && pDone.values.extra_photos[0].path === 'p/extra.jpg'
  && !('stray' in pDone.values) && !('remarks' in pDone.values), JSON.stringify(pDone.values));
ok('the old columns still read for Build 13: value is the first text or number field, proof_path the first photo',
  Number(pDone.value) === 4.5 && pDone.proof_path === 'p-1.jpg', JSON.stringify([pDone.value, pDone.proof_path]));
const pLine = await one(`select * from public.timeline where job_id = $1 and kind = 'step' and ref_id = $2 order by id desc limit 1`, [JP.id, pStep.id]);
ok('the history line carries the step, its key, the action and the values', pLine.detail.step_id === pStep.id && pLine.detail.recipe_key === proofStep.key
  && pLine.detail.action === 'done' && pLine.detail.values.ref_code === 'TP1234' && pLine.note === 'All in', JSON.stringify(pLine.detail));
await asOne('Shravan', `select public.recipe_step_remove($1)`, [proofStep.key]);

console.log('\nBuild 14: locked fields and the kind in Settings');
const instRecipe = await recipeRow('install');
const updInstall = (proof, kind = null) => errOf('Shravan', `select public.recipe_step_update('install', $1, 'installation_lead', null, 2, false, true, $2, $3::jsonb)`,
  [instRecipe.title, kind, JSON.stringify(proof)]);
const noKw = instProof.filter(f => f.key !== 'installed_kw');
ok('a locked field cannot be taken out', (await updInstall(noKw)).message === 'locked_field' && (await updInstall(noKw)).detail === 'installed_kw');
ok('or loosened: made optional, or given another unit', (await updInstall(instProof.map(f => f.key === 'installed_kw' ? { ...f, required: false } : f))).message === 'locked_field'
  && (await updInstall(instProof.map(f => f.key === 'installed_kw' ? { ...f, unit: 'W' } : f))).message === 'locked_field');
const moreProof = [...instProof.map(f => f.key === 'installed_kw' ? { ...f, label: 'Installed kW' } : f),
  { key: 'earthing_ohm', label: 'Earthing resistance', type: 'number', unit: 'ohm', required: false }];
ok('its words can change, and fields can be added', (await updInstall(moreProof)).message === '');
const instCopies = await all(`select proof from public.job_steps where recipe_key = 'install' and status = 'todo'`);
ok('the open copies on running jobs take the new proof, locks kept', instCopies.length > 0 && instCopies.every(c => c.proof.length === 4
  && c.proof[0].label === 'Installed kW' && c.proof[0].locked && c.proof[3].key === 'earthing_ohm' && !c.proof[3].locked));
ok('the kind of Arka\'s own steps stays (built_in_step)', (await updInstall(instProof, 'check')).message === 'built_in_step');
await updInstall(instProof);
const kindStep = await asOne('Shravan', `select * from public.recipe_step_add('service', 'Kind check', 'ask', 'inventory', null, 1)`);
ok('the team\'s own steps change kind', (await asOne('Shravan', `select * from public.recipe_step_update($1, 'Kind check', 'inventory', null, 1, false, true, 'do')`, [kindStep.key])).kind === 'do'
  && (await all(`select 1 from public.job_steps where recipe_key = $1 and status = 'todo' and kind <> 'do'`, [kindStep.key])).length === 0);
await asOne('Shravan', `select public.recipe_step_remove($1)`, [kindStep.key]);

console.log('\nBuild 14: Build 13 phones, p_value and p_proof_path');
const LO = await b14Lead('Old Phone Customer');
const JO = await b14Won(LO, { quote: (await qFor(LO, 3)).id });
await runTo(JO, 'registration');
const oReg = await asOne('Akansha', `select * from public.job_step_done($1, 'PMSG/UP/2026/200001')`, [(await stepRow(JO, 'portal_register')).id]);
ok('p_value fills the application number, as before', oReg.values.application_no === 'PMSG/UP/2026/200001' && oReg.value === 'PMSG/UP/2026/200001'
  && (await one(`select portal_app_no from public.jobs where id = $1`, [JO.id])).portal_app_no === 'PMSG/UP/2026/200001');
await runTo(JO, 'installation');
for (const k of ['dispatch', 'serials']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'dispatch' ? who.Pankaj.staff : who.Saurav.staff, (await stepRow(JO, k)).id]);
const oInst = await stepRow(JO, 'install');
const instTry = (vals) => errOf('Saurav', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [oInst.id, JSON.stringify(vals)]);
ok('the Build 14 app must send at least 5 after photos and the serial', (await instTry({ installed_kw: 3, after_photos: photos(4) })).detail === 'after_photos'
  && (await instTry({ installed_kw: 3, after_photos: photos(5) })).detail === 'inverter_serial');
ok('and the capacity lock holds on the new path', (await instTry({ installed_kw: 3.5, after_photos: photos(5), inverter_serial: 'GRW-1' })).message === 'capacity_mismatch');
const oInstOld = await asOne('Saurav', `select * from public.job_step_done($1, '3')`, [oInst.id]);
ok('a Build 13 phone, which cannot send them, is checked against the locked kW only', oInstOld.status === 'done' && oInstOld.values.installed_kw === 3
  && oInstOld.done_effects !== null);
await asOne('Saurav', `select * from public.job_step_undo($1)`, [oInst.id]);
const oInstNew = await asOne('Saurav', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`,
  [oInst.id, JSON.stringify({ installed_kw: '3.1', after_photos: photos(5, 'after'), inverter_serial: 'GRW-55120' })]);
ok('undone, and done again with the full proof: the installed kW reaches the job', oInstNew.status === 'done' && oInstNew.values.after_photos.length === 5
  && Number((await one(`select installed_kw from public.jobs where id = $1`, [JO.id])).installed_kw) === 3.1);
for (const k of ['install_check', 'install_approve']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'install_check' ? who.Pankaj.staff : who['Shravan (Manager)'].staff, (await stepRow(JO, k)).id]);
await one(`select * from private.job_next_stage($1, now(), $2)`, [who['Shravan (Manager)'].staff, JO.id]);

console.log('\nBuild 14: Estimate paid asks for its proof (note 16)');
const oEst = await stepRow(JO, 'estimate_paid');
const estTry = (vals) => errOf('Pankaj', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [oEst.id, JSON.stringify(vals)]);
ok('Done is refused until the receipt photo is in: "Needs the receipt photo"', (await estTry({})).detail === 'receipt_photo' && (await estTry({})).hint === 'Receipt photo');
ok('then the estimate number, the amount and the date paid', (await estTry({ receipt_photo: photos(1) })).detail === 'estimate_no'
  && (await estTry({ receipt_photo: photos(1), estimate_no: 'EST/TP/7781' })).detail === 'amount'
  && (await estTry({ receipt_photo: photos(1), estimate_no: 'EST/TP/7781', amount: 2950 })).detail === 'paid_on');
const discomBefore = (await one(`select count(*)::int as n from public.job_people where job_id = $1 and staff_id = $2 and role = 'discom'`, [JO.id, who.Pankaj.staff])).n;
const estDone = await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`,
  [oEst.id, JSON.stringify({ receipt_photo: photos(1, 'est'), estimate_no: 'EST/TP/7781', amount: 2950, paid_on: '2026-11-02' })]);
ok('with its proof it is done, and the amount stays on the job\'s step', estDone.status === 'done' && estDone.values.amount === 2950
  && estDone.values.estimate_no === 'EST/TP/7781' && estDone.values.paid_on === '2026-11-02');

console.log('\nBuild 14: Undo within 30 seconds');
ok('Done marks Pankaj on the job at the DISCOM', discomBefore === 0
  && (await one(`select count(*)::int as n from public.job_people where job_id = $1 and staff_id = $2 and role = 'discom'`, [JO.id, who.Pankaj.staff])).n === 1);
ok('only the person who did it undoes it', /not_allowed/.test(await err('Shravan (Manager)', `select public.job_step_undo($1)`, [oEst.id])));
const estUndone = await asOne('Pankaj', `select * from public.job_step_undo($1)`, [oEst.id]);
const estTask = await stepTask(oEst.id);
ok('Undo puts the step back: to do, no values, its task open again, the person off the job, the line gone',
  estUndone.status === 'todo' && Object.keys(estUndone.values).length === 0 && estUndone.done_by === null && estUndone.done_effects === null
  && estTask.status === 'open' && estTask.done_by === null
  && (await one(`select count(*)::int as n from public.job_people where job_id = $1 and staff_id = $2 and role = 'discom'`, [JO.id, who.Pankaj.staff])).n === 0
  && (await all(`select 1 from public.timeline where job_id = $1 and kind = 'step' and ref_id = $2 and detail->>'action' = 'done'`, [JO.id, oEst.id])).length === 0
  && (await all(`select 1 from public.activity_log where action = 'step.undone' and ref_id = $1`, [oEst.id])).length === 1);
ok('nothing is left to undo', /undo_expired/.test(await err('Pankaj', `select public.job_step_undo($1)`, [oEst.id])));
await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`,
  [oEst.id, JSON.stringify({ receipt_photo: photos(1, 'est'), estimate_no: 'EST/TP/7781', amount: 2950, paid_on: '2026-11-02' })]);
const oNm = await asOne('Pankaj', `select * from public.job_step_done($1, 'NM-77001', null, 'p/nm-77001.jpg')`, [(await stepRow(JO, 'net_meter')).id]);
ok('Build 13 phones: p_value and p_proof_path fill the meter number and its photo, as before', oNm.values.meter_no === 'NM-77001'
  && oNm.values.meter_photo[0].path === 'p/nm-77001.jpg' && oNm.proof_path === 'p/nm-77001.jpg'
  && (await one(`select net_meter_no from public.jobs where id = $1`, [JO.id])).net_meter_no === 'NM-77001');
const JU = await b14Job('Undo Customer');
await runTo(JU, 'registration');
const uReg = await stepRow(JU, 'portal_register');
const uDone = await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{"application_no": "PMSG/UP/2026/300001"}')`, [uReg.id]);
ok('Done records what it changed and opens a 30-second undo', uDone.undo_until !== null && uDone.done_effects.job.portal_app_no === null
  && uDone.done_effects.tasks.length === 1 && uDone.done_effects.timeline.length === 1
  && (await one(`select portal_app_no from public.jobs where id = $1`, [JU.id])).portal_app_no === 'PMSG/UP/2026/300001');
await asOne('Akansha', `select * from public.job_step_undo($1)`, [uReg.id]);
const uJob = await one(`select portal_app_no, portal_registered_on from public.jobs where id = $1`, [JU.id]);
ok('Undo also puts back the job\'s own fields (the application number and the portal age clock)', uJob.portal_app_no === null && uJob.portal_registered_on === null);
await one(`select private.job_step_done($1, now() - interval '31 seconds', $2, null, null, null, '{"application_no": "PMSG/UP/2026/300002"}')`, [who.Akansha.staff, uReg.id]);
ok('after 30 seconds: undo_expired (Reopen with a reason instead)', /undo_expired/.test(await err('Akansha', `select public.job_step_undo($1)`, [uReg.id])));
const uMade = await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{}')`, [(await stepRow(JU, 'agreement_made')).id]);
await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, '{}')`, [(await stepRow(JU, 'agreement_stamped')).id]);
ok('once anything else changed on the job: undo_blocked', /undo_blocked/.test(await err('Akansha', `select public.job_step_undo($1)`, [uMade.id])));
ok('the latest Done can still be undone', (await asOne('Pankaj', `select * from public.job_step_undo($1)`, [(await stepRow(JU, 'agreement_stamped')).id])).status === 'todo');
ok('a read or a write that changes nothing does not block an undo', await (async () => {
  const d = await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, '{}')`, [(await stepRow(JU, 'agreement_stamped')).id]);
  await as('Pankaj', () => all(`select * from public.job_list where id = $1`, [JU.id]));
  await one(`select private.ledger_refresh($1, now(), $2)`, [CEO, JU.id]);
  return (await asOne('Pankaj', `select * from public.job_step_undo($1)`, [d.id])).status === 'todo';
})());

console.log('\nBuild 14: Reopen with a reason');
const JR = await b14Job('Reopen Customer');
await runTo(JR, 'registration');
const rReg = await stepRow(JR, 'portal_register');
await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{"application_no": "PMSG/UP/2026/400001"}')`, [rReg.id]);
ok('a reopen needs a reason', /reason_required/.test(await err('Akansha', `select public.job_step_reopen($1, ' ')`, [rReg.id])));
ok('someone else without the right cannot reopen it', /not_allowed/.test(await err('Aryan', `select public.job_step_reopen($1, 'Typo')`, [rReg.id])));
const rOpen = await asOne('Akansha', `select * from public.job_step_reopen($1, 'Wrong application number')`, [rReg.id]);
const rTask = await stepTask(rReg.id);
const rLine = await one(`select * from public.timeline where job_id = $1 and kind = 'step' and ref_id = $2 and detail->>'action' = 'reopened'`, [JR.id, rReg.id]);
ok('the person who did it reopens it while the stage runs: to do, its task open again for its owner',
  rOpen.status === 'todo' && Object.keys(rOpen.values).length === 0 && rTask.status === 'open' && rTask.owner_id === who.Akansha.staff);
ok('its values move into the history line with the reason', rLine && rLine.detail.values.application_no === 'PMSG/UP/2026/400001'
  && rLine.detail.reason === 'Wrong application number' && rLine.note === 'Wrong application number');
ok('a step still to do is not reopened', /invalid_value/.test(await err('Shravan', `select public.job_step_reopen($1, 'x')`, [rReg.id])));
await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{"application_no": "PMSG/UP/2026/400002"}')`, [rReg.id]);
await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{}')`, [(await stepRow(JR, 'agreement_made')).id]);
ok('once another step of the stage was done after it, not by the doer', /not_allowed/.test(await err('Akansha', `select public.job_step_reopen($1, 'Typo')`, [rReg.id])));
ok('the manager, with jobs.reopen, can', (await asOne('Shravan (Manager)', `select * from public.job_step_reopen($1, 'Portal asked again')`, [rReg.id])).status === 'todo');
await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{"application_no": "PMSG/UP/2026/400003"}')`, [rReg.id]);
await finishStage(JR.id);
ok('in a stage already passed, only jobs.reopen reopens', /not_allowed/.test(await err('Akansha', `select public.job_step_reopen($1, 'x')`, [rReg.id]))
  && (await asOne('Shravan', `select * from public.job_step_reopen($1, 'The DISCOM wants the new number')`, [rReg.id])).status === 'todo');
const rAgain = await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, '{"application_no": "PMSG/UP/2026/400004"}')`, [rReg.id]);
ok('and the step can be done again there (not step_not_now)', rAgain.status === 'done' && (await one(`select stage from public.jobs where id = $1`, [JR.id])).stage === 'discom_approval'
  && (await one(`select portal_app_no from public.jobs where id = $1`, [JR.id])).portal_app_no === 'PMSG/UP/2026/400004');
const rHist = (await all(`select detail->>'action' as a from public.timeline where job_id = $1 and kind = 'step' and ref_id = $2 order by id`, [JR.id, rReg.id])).map(r => r.a).join(',');
ok('the step\'s history reads every done and reopen in order', rHist === 'done,reopened,done,reopened,done,reopened,done', rHist);

console.log('\nBuild 14: the DISCOM correction steps at Won (note 15)');
const LN = await b14Lead('Name Mismatch Customer', { names_match: false, sanctioned_kw: 5 });
const JN = await b14Won(LN, { quote: (await qFor(LN, 4)).id });
const LS = await b14Lead('Short Load Customer', { names_match: true, sanctioned_kw: 3 });
const JS = await b14Won(LS, { quote: (await qFor(LS, 4)).id });
const LF = await b14Lead('Fine Customer', { names_match: true, sanctioned_kw: 5 });
const JF = await b14Won(LF, { quote: (await qFor(LF, 4)).id });
const condOf = async (job) => (await all(`select recipe_key from public.job_steps where job_id = $1 and recipe_key in ('name_correction', 'load_enhancement')
  order by position`, [job.id])).map(r => r.recipe_key).join(',');
ok('the bill not in the applicant\'s name: Name correction', await condOf(JN) === 'name_correction');
ok('the sanctioned load below the planned kW (the booked quote): Load enhancement', await condOf(JS) === 'load_enhancement');
ok('both fine: neither', await condOf(JF) === '');
const nStep = await stepRow(JN, 'name_correction');
const nTask = await stepTask(nStep.id);
ok('the step is Pankaj\'s, in DISCOM approval, with its task at once (21 days), while the job is at Booking',
  nStep.owner_id === who.Pankaj.staff && nStep.stage === 'discom_approval' && nStep.proof.length === 3 && nTask.status === 'open'
  && nTask.owner_id === who.Pankaj.staff && (await one(`select stage from public.jobs where id = $1`, [JN.id])).stage === 'booking'
  && (await one(`select (due_at - created_at) = interval '21 days' as v from public.tasks where id = $1`, [nTask.id])).v);
ok('Won makes no fix task for the name or the load any more', (await all(`select 1 from public.tasks where job_id = any ($1::uuid[]) and kind = 'fix'`, [[JN.id, JS.id, JF.id]])).length === 0);
ok('the work starts at booking: Pankaj does it from Booking with its proof', (await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`,
  [nStep.id, JSON.stringify({ application_no: 'TP/NC/1001', fee_receipt: photos(1, 'fee'), new_bill: photos(1, 'bill') })])).status === 'done');
ok('a step of a later stage still waits for its stage', /step_not_now/.test(await err('Akansha', `select public.job_step_done($1)`, [(await stepRow(JN, 'discom_feasibility')).id])));

console.log('\nBuild 14: adding a step by hand');
const JA = await b14Job('Add Step Customer');
ok('only a step with a condition is added by hand', /invalid_value/.test(await err('Pankaj', `select public.job_step_add($1, 'install', 'x')`, [JA.id])));
ok('with a reason', /reason_required/.test(await err('Pankaj', `select public.job_step_add($1, 'load_enhancement', '')`, [JA.id])));
ok('by the office, the sales executive or the step\'s role, nobody else', /not_allowed/.test(await err('Saurav', `select public.job_step_add($1, 'load_enhancement', 'Load is short')`, [JA.id])));
const aStep = await asOne('Pankaj', `select * from public.job_step_add($1, 'load_enhancement', 'The new bill shows 2 kW sanctioned')`, [JA.id]);
ok('Pankaj adds Load enhancement: to do, with its proof, his task and an added line', aStep.status === 'todo' && aStep.proof.length === 4
  && (await stepTask(aStep.id)).owner_id === who.Pankaj.staff
  && (await one(`select detail->>'reason' as r from public.timeline where ref_id = $1 and detail->>'action' = 'added'`, [aStep.id])).r === 'The new bill shows 2 kW sanctioned');
ok('a second time: already_on_job', /already_on_job/.test(await err('Pankaj', `select public.job_step_add($1, 'load_enhancement', 'Again')`, [JA.id])));
ok('the job\'s sales executive adds Name correction', (await asOne('Aryan', `select * from public.job_step_add($1, 'name_correction', 'Bill in the father''s name')`, [JA.id])).owner_id === who.Pankaj.staff);

console.log('\nBuild 14: the old fix step is off');
ok('new jobs no longer get "Fix tasks if needed"', (await recipeRow('discom_fixes')).applies_to === 'off'
  && (await all(`select 1 from public.job_steps where recipe_key = 'discom_fixes' and job_id = any ($1::uuid[])`, [[JN.id, JS.id, JF.id, JA.id]])).length === 0);
const fixCopy = await one(`insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id)
  select $1, key, stage, position, kind, title, optional, $2 from public.job_step_recipe where key = 'discom_fixes' returning *`, [JF.id, who.Akansha.staff]);
await one(`select private.task_new(null, now(), 'job_step', 'Fix tasks', now() + interval '1 day', $1, p_job => $2, p_ref_table => 'job_steps', p_ref_id => $3)`,
  [who.Akansha.staff, JF.id, fixCopy.id]);
ok('an open copy on a running job is skipped, replaced by Name correction and Load enhancement', (await one(`select private.retire_discom_fixes(null, now()) as n`)).n === 1
  && (await one(`select status, note from public.job_steps where id = $1`, [fixCopy.id])).note === 'Replaced by Name correction and Load enhancement'
  && (await stepTask(fixCopy.id)).status === 'cancelled');

console.log('\nBuild 14: receipts and allocation (note 13)');
const JM = await b14Job('Ledger Customer');
const mPlan0 = await planOf(JM);
ok('the plan in the glossary\'s words; the booking amount at Won is a booking receipt', mPlan0 === 'token:5000:5000 booking:30000:0 before_dispatch:50000:0 after_installation:15000:0'
  && (await one(`select label from public.payment_steps where job_id = $1 and kind = 'token'`, [JM.id])).label === 'Booking amount'
  && (await one(`select kind, payer from public.collections where job_id = $1`, [JM.id])).kind === 'booking', mPlan0);
const rcpt = (name, amount, mode, kind, payer = 'customer', details = {}, step = null) => asOne(name,
  `select * from public.receipt_record($1, $2, $3, $4, $5, $6::jsonb, $7)`, [JM.id, amount, mode, kind, payer, JSON.stringify(details), step]);
const adv = await rcpt('Aryan', 40000, 'upi', 'advance', 'customer', { reference: 'UPI-881100', payer_name: 'Ramesh' });
ok('an advance with no due clears the oldest open dues in order', await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:10000 after_installation:15000:0'
  && adv.kind === 'advance' && adv.payer_name === 'Ramesh' && adv.state === 'collected', await planOf(JM));
const afterStep = (await one(`select id from public.payment_steps where job_id = $1 and kind = 'after_installation'`, [JM.id])).id;
await rcpt('Aryan', 10000, 'cash', 'milestone', 'customer', { receipt_path: 'r/m1.jpg' }, afterStep);
ok('a receipt for a due clears that due first, even with older dues open', await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:10000 after_installation:15000:10000');
ok('a demand draft needs its number, bank, date and photo, like a cheque', /cheque_details_required/.test(await err('Aryan',
  `select public.receipt_record($1, 20000, 'demand_draft', 'milestone')`, [JM.id])));
const dd = await rcpt('Aryan', 20000, 'demand_draft', 'milestone', 'customer', { cheque_no: 'DD-5512', cheque_bank: 'PNB Agra', cheque_date: await dayIST(0), cheque_photo_path: 'r/dd.jpg' });
ok('a draft counts only once it clears', dd.state === 'with_executive' && await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:10000 after_installation:15000:10000');
await asOne('Akansha', `select * from public.cheque_move($1, 'at_office')`, [dd.id]);
await asOne('Akansha', `select * from public.cheque_move($1, 'deposited', $2::jsonb)`, [dd.id, JSON.stringify({ deposit_bank: 'HDFC Sanjay Place', deposit_on: await dayIST(0), deposit_slip_path: 'r/slip-dd.jpg' })]);
await asOne('Shravan', `select * from public.cheque_move($1, 'cleared')`, [dd.id]);
ok('cleared, it pays the dues', await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:30000 after_installation:15000:10000');
const m1 = await asOne('Aryan', `select * from public.job_money where job_id = $1`, [JM.id]);
ok('the job\'s money: planned, received, due now, credit, refunded, the bank apart', Number(m1.planned) === 100000 && Number(m1.received) === 75000
  && Number(m1.due_now) === 0 && Number(m1.credit) === 0 && Number(m1.refunded) === 0 && Number(m1.bank_planned) === 0, JSON.stringify(m1));
ok('only those who see the money read it', (await asAll('Saurav', `select 1 from public.job_money where job_id = $1`, [JM.id])).length === 0
  && (await asAll('Gaurav', `select 1 from public.job_money where job_id = $1`, [JM.id])).length === 0);
ok('a receipt checks its kind and payer: the bank pays loan disbursements only, by bank transfer; nobody records a refund here',
  /invalid_value/.test(await err('Shravan', `select public.receipt_record($1, 100, 'bank_transfer', 'milestone', 'bank', '{"reference": "x"}')`, [JM.id]))
  && /invalid_value/.test(await err('Shravan', `select public.receipt_record($1, 100, 'upi', 'refund', 'customer', '{"reference": "x"}')`, [JM.id]))
  && /receipt_required/.test(await err('Aryan', `select public.receipt_record($1, 100, 'cash', 'advance')`, [JM.id]))
  && /amount_required/.test(await err('Aryan', `select public.receipt_record($1, 0, 'cash', 'advance', 'customer', '{"receipt_path": "r"}')`, [JM.id]))
  && /not_allowed/.test(await err('Saurav', `select public.receipt_record($1, 100, 'cash', 'advance', 'customer', '{"receipt_path": "r"}')`, [JM.id])));

console.log('\nBuild 14: no edits, only reversals');
ok('only the money people reverse', /not_allowed/.test(await err('Aryan', `select public.receipt_reverse($1, 'Typed twice')`, [adv.id])));
ok('a reversal needs a reason', /reason_required/.test(await err('Shravan', `select public.receipt_reverse($1, '')`, [adv.id])));
const rev = await asOne('Shravan', `select * from public.receipt_reverse($1, 'Entered against the wrong job')`, [adv.id]);
ok('a reversing row of the opposite amount; the original marked; neither counts', Number(rev.amount) === -40000 && rev.reverses === adv.id
  && (await one(`select reversed_by, reverse_reason from public.collections where id = $1`, [adv.id])).reversed_by === rev.id
  && await planOf(JM) === 'token:5000:5000 booking:30000:20000 before_dispatch:50000:0 after_installation:15000:10000', await planOf(JM));
ok('a receipt is reversed once: already_reversed', /already_reversed/.test(await err('Shravan', `select public.receipt_reverse($1, 'Again')`, [adv.id])));
ok('and a reversing row is not reversed', /invalid_value/.test(await err('Shravan', `select public.receipt_reverse($1, 'Undo it')`, [rev.id])));

console.log('\nBuild 14: a variation, credit and a refund');
ok('a variation needs money.all, an amount, a reason and a stage', /not_allowed/.test(await err('Aryan', `select public.payment_variation_add($1, 8000, 'Raised structure', 'installation')`, [JM.id]))
  && /reason_required/.test(await err('Shravan', `select public.payment_variation_add($1, 8000, ' ', 'installation')`, [JM.id]))
  && /invalid_value/.test(await err('Shravan', `select public.payment_variation_add($1, 8000, 'Raised structure', 'later')`, [JM.id])));
const vr = await asOne('Shravan', `select * from public.payment_variation_add($1, 8000, 'Raised structure 8x10', 'installation')`, [JM.id]);
ok('the extra work is a due of its own, falling due at its stage', vr.kind === 'variation' && vr.label === 'Variation: Raised structure 8x10'
  && Number(vr.amount_due) === 8000 && vr.due_stage === 'installation' && vr.is_due === false && vr.payer === 'customer');
await rcpt('Aryan', 8000, 'upi', 'variation', 'customer', { reference: 'UPI-881101' }, vr.id);
ok('a receipt for it pays it', (await planOf(JM)).endsWith('variation:8000:8000'));
await rcpt('Aryan', 70000, 'bank_transfer', 'advance', 'other', { reference: 'NEFT-99812', payer_name: 'Sunil (son)' });
const m2 = await moneyOf(JM);
ok('money above every due waits as credit (someone else may pay for the customer)', m2.credit === 5000 && m2.due_now === 0 && m2.received === 113000
  && await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:50000 after_installation:15000:15000 variation:8000:8000', JSON.stringify(m2));
ok('a refund needs money.refund and never pays back more than the credit', /not_allowed/.test(await err('Aryan', `select public.receipt_refund($1, 5000, 'upi', 'UPI-R1', 'Extra paid')`, [JM.id]))
  && /refund_over_credit/.test(await err('Shravan', `select public.receipt_refund($1, 6000, 'upi', 'UPI-R1', 'Extra paid')`, [JM.id]))
  && /reference_required/.test(await err('Shravan', `select public.receipt_refund($1, 5000, 'upi', '', 'Extra paid')`, [JM.id])));
const rf = await asOne('Shravan', `select * from public.receipt_refund($1, 5000, 'upi', 'UPI-R1', 'Paid more than the price')`, [JM.id]);
const m3 = await moneyOf(JM);
ok('the credit is paid back: a refund row of negative amount, refunded 5000, credit 0, the dues still paid', rf.kind === 'refund' && Number(rf.amount) === -5000
  && m3.refunded === 5000 && m3.credit === 0 && m3.due_now === 0
  && await planOf(JM) === 'token:5000:5000 booking:30000:30000 before_dispatch:50000:50000 after_installation:15000:15000 variation:8000:8000', JSON.stringify(m3));
ok('Build 13 phones still collect for a due: the receipt takes the due\'s kind', (await asOne('Aryan', `select * from public.payment_collect($1, 100, 'upi', '{"reference": "UPI-1"}')`,
  [(await one(`select id from public.payment_steps where job_id = $1 and kind = 'booking'`, [JM.id])).id])).kind === 'milestone');

console.log('\nBuild 14: the milestones clear themselves (done by the ledger)');
const mBefore = await stepRow(JM, 'cash_before_dispatch');
ok('collected but not verified: the 50% before dispatch is not clear yet', mBefore.status === 'todo');
for (const c of await all(`select id from public.collections where job_id = $1 and state = 'collected' and kind <> 'refund' and reverses is null and reversed_by is null`, [JM.id])) {
  await asOne('Shravan', `select * from public.collection_verify($1)`, [c.id]);
}
const mDone = await stepRow(JM, 'cash_before_dispatch');
ok('verified: the ledger does the milestone at once (here even before the Payment stage), with its line', mDone.status === 'done' && mDone.done_by === CEO
  && (await one(`select stage from public.jobs where id = $1`, [JM.id])).stage === 'booking'
  && (await one(`select summary from public.timeline where ref_id = $1 and kind = 'step' order by id desc limit 1`, [mDone.id])).summary.includes('done by the ledger'));
ok('the last 15% clears itself too', (await stepRow(JM, 'cash_last_15')).status === 'done');
ok('nobody reopens a milestone the ledger does', /done_by_ledger/.test(await err('Shravan', `select public.job_step_reopen($1, 'x')`, [mDone.id])));
const JL = await b14Job('Loan Customer', { price: 190000, pay: 'bank_loan', token: 5000, bank: 179000 });
const lBal = await stepRow(JL, 'loan_balance');
// (a Build 13 phone in the Payment stage hears payment_not_verified, as before: see "the Payment stage waits" above)
ok('a person\'s Done on a milestone, at any stage: done_by_ledger', /done_by_ledger/.test(await err('Aryan', `select public.job_step_done($1, null, null, null, '{}')`, [lBal.id]))
  && /done_by_ledger/.test(await err('Shravan', `select public.job_step_done($1, null, null, null, '{}')`, [lBal.id])));
await asOne('Shravan', `select * from public.receipt_reverse($1, 'The transfer came back')`,
  [(await one(`select id from public.collections where job_id = $1 and payer = 'other' and kind = 'advance'`, [JM.id])).id]);
ok('when the dues open again before the job has left the stage, the milestone goes back to to do, with its line',
  (await stepRow(JM, 'cash_before_dispatch')).status === 'todo'
  && (await one(`select detail->>'action' as a from public.timeline where ref_id = $1 and kind = 'step' order by id desc limit 1`, [mDone.id])).a === 'reopened');

console.log('\nBuild 14: loan jobs: margin money and loan disbursements');
ok('the loan plan in the glossary\'s words', (await all(`select label from public.payment_steps where job_id = $1 order by position`, [JL.id])).map(r => r.label).join(', ')
  === 'Booking amount, Margin money before dispatch, Loan disbursement 1, Loan disbursement 2');
const lMargin = (await one(`select id from public.payment_steps where job_id = $1 and kind = 'balance'`, [JL.id])).id;
await asOne('Aryan', `select * from public.receipt_record($1, 6000, 'cash', 'margin', 'customer', '{"receipt_path": "r/mm.jpg"}', $2)`, [JL.id, lMargin]);
ok('the bank pays by bank transfer only', /invalid_value/.test(await err('Shravan', `select public.receipt_record($1, 125300, 'cash', 'loan_disbursement', 'bank', '{"receipt_path": "r"}')`, [JL.id])));
await asOne('Shravan', `select * from public.receipt_record($1, 125300, 'bank_transfer', 'loan_disbursement', 'bank', '{"reference": "UTR-SBI-7781"}')`, [JL.id]);
const lm = await moneyOf(JL);
ok('margin money pays the customer\'s share, a loan disbursement the bank\'s first part', await planOf(JL) === 'token:5000:5000 balance:6000:6000 bank_first:125300:125300 bank_last:53700:0'
  && lm.bank_planned === 179000 && lm.bank_received === 125300 && lm.planned === 11000 && lm.received === 11000, JSON.stringify(lm));

console.log('\nBuild 14: the bank gap');
const JG = await b14Job('Bank Gap Customer', { price: 300000, pay: 'bank_loan', token: 5000, bank: 270000 });
await asOne('Aryan', `select * from public.loan_save($1, '{"sanction_amount": 250000}')`, [JG.id]);
ok('the bank sanctions less: the disbursements follow the sanction and the gap moves to the margin money', await planOf(JG)
  === 'token:5000:5000 balance:45000:0 bank_first:175000:0 bank_last:75000:0', await planOf(JG));
ok('with a payment line', (await one(`select count(*)::int as n from public.timeline where job_id = $1 and kind = 'payment' and summary like 'The bank sanctioned%'`, [JG.id])).n === 1);
await asOne('Aryan', `select * from public.loan_save($1, '{"sanction_amount": 250000, "loan_account_no": "4123900017"}')`, [JG.id]);
ok('saving again moves nothing more', await planOf(JG) === 'token:5000:5000 balance:45000:0 bank_first:175000:0 bank_last:75000:0'
  && (await one(`select count(*)::int as n from public.timeline where job_id = $1 and kind = 'payment' and summary like 'The bank sanctioned%'`, [JG.id])).n === 1);

console.log('\nBuild 14: dispatch waits for the dues before dispatch');
const JD = await b14Job('Dispatch Customer');
await runTo(JD, 'installation');
const dRcpt = (await one(`select id from public.collections where job_id = $1 and step_id = (select id from public.payment_steps where job_id = $1 and kind = 'before_dispatch')`, [JD.id])).id;
await asOne('Shravan', `select * from public.receipt_reverse($1, 'The cheque was not his')`, [dRcpt]);
const dStep = await stepRow(JD, 'dispatch');
ok('with a due before dispatch open again: payment_due (payment_not_verified on a Build 13 phone)', /payment_due/.test(await err('Pankaj', `select public.job_step_done($1, null, null, null, '{}')`, [dStep.id]))
  && /payment_not_verified/.test(await err('Pankaj', `select public.job_step_done($1)`, [dStep.id])));
ok('the milestone of a stage already passed stays done', (await stepRow(JD, 'cash_before_dispatch')).status === 'done');
const dNew = await one(`select * from private.receipt_record($1, now(), $2, 50000, 'upi', 'milestone', 'customer', '{"reference": "UPI-77120"}', null)`, [CEO, JD.id]);
ok('collected is not enough: the dues must be verified', /payment_due/.test(await err('Pankaj', `select public.job_step_done($1, null, null, null, '{}')`, [dStep.id])));
await asOne('Shravan', `select * from public.collection_verify($1)`, [dNew.id]);
ok('verified: dispatch goes', (await asOne('Pankaj', `select * from public.job_step_done($1, null, null, null, '{}')`, [dStep.id])).status === 'done');

console.log('\nBuild 14: job files');
const jf = (job, rest) => `${job.id}/${rest}`;
const putJobFile = (name, path) => asFails(name, `insert into storage.objects (bucket_id, name, owner) values ('job-files', $1, $2)`, [path, who[name].uid]);
ok('whoever sees the job uploads into its folder', (await putJobFile('Aryan', jf(JM, `steps/${pStep.id}/receipt_photo-1.jpg`))) === null
  && (await putJobFile('Aryan', jf(JM, 'money/receipt-1.jpg'))) === null && (await putJobFile('Saurav', jf(JM, 'steps/x/after-1.jpg'))) === null);
ok('nobody else, and only into a job\'s folder', /row-level security/.test(await putJobFile('Gaurav', jf(JM, 'steps/x/y.jpg')))
  && /row-level security/.test(await putJobFile('Aryan', 'not-a-job/steps/y.jpg')));
const seeFile = async (name, path) => (await as(name, () => all(`select 1 from storage.objects where bucket_id = 'job-files' and name = $1`, [path]))).length === 1;
ok('step photos for everyone on the job; money photos only for those who see its money', await seeFile('Saurav', jf(JM, 'steps/x/after-1.jpg'))
  && !(await seeFile('Saurav', jf(JM, 'money/receipt-1.jpg'))) && await seeFile('Aryan', jf(JM, 'money/receipt-1.jpg'))
  && !(await seeFile('Gaurav', jf(JM, 'steps/x/after-1.jpg'))));

console.log('\nBuild 14: the referral step and the customer\'s referrals');
const refStep = await stepRow(JM, 'referral_ask');
ok('Ask for referrals waits in Solar ON: ask, the sales executive\'s, optional', refStep && refStep.stage === 'solar_on' && refStep.kind === 'ask'
  && refStep.optional && refStep.owner_id === who.Aryan.staff);
const mCust = (await one(`select customer_id from public.jobs where id = $1`, [JM.id])).customer_id;
const R1 = await b14Lead('Referred One', { referrer_customer_id: mCust });
await b14Lead('Referred Two', { referrer_customer_id: mCust });
await b14Won(R1);
ok('the customer\'s referrals: leads and won, for everyone on the team', (await asOne('Saurav', `select leads, won from public.customer_referrals where customer_id = $1`, [mCust]))?.leads === 2
  && (await asOne('Pankaj', `select won from public.customer_referrals where customer_id = $1`, [mCust])).won === 1);

console.log('\nBuild 14: archiving and deleting a person (note 4)');
const tmpRole = await roleOf('sales_exec');
const temp = await asOne('Shravan', `select * from public.staff_add('Temp Exec', null, array[$1]::uuid[])`, [tmpRole]);
const TL = await one(`select * from private.lead_create($1, now(), 'Temp Lead', '9811159901', 'Bodla', 'call', '{}', $2)`, [CEO, temp.id]);
ok('the name typed must match', /name_mismatch/.test(await err('Shravan', `select public.staff_archive($1, 'Temp')`, [temp.id])));
ok('not yourself', /keep_your_own/.test(await err('Shravan', `select public.staff_archive($1, 'Shravan (CEO)')`, [CEO])));
ok('only People archive', /not_allowed/.test(await err('Aryan', `select public.staff_archive($1, 'Temp Exec', $2)`, [temp.id, who.Gaurav.staff])));
ok('open work needs someone to take it: handover_required', /handover_required/.test(await err('Shravan', `select public.staff_archive($1, 'temp exec')`, [temp.id])));
const arch = await asOne('Shravan', `select * from public.staff_archive($1, ' Temp Exec ', $2)`, [temp.id, who.Gaurav.staff]);
ok('archived: inactive, when and by whom, the lead and its first call with Gaurav, the history says so',
  !arch.active && arch.archived_at !== null && arch.archived_by === CEO
  && (await one(`select owner_id from public.leads where id = $1`, [TL.id])).owner_id === who.Gaurav.staff
  && (await one(`select owner_id from public.tasks where lead_id = $1 and kind = 'first_call'`, [TL.id])).owner_id === who.Gaurav.staff
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'assigned' order by id desc limit 1`, [TL.id])).summary.includes('Temp Exec was archived')
  && (await all(`select 1 from public.notifications where to_staff = $1 and title = 'Work handed over from Temp Exec'`, [who.Gaurav.staff])).length === 1);
ok('the name stays on the history', (await one(`select name from public.staff where id = $1`, [temp.id])).name === 'Temp Exec');
ok('someone with history is never deleted: has_history', /has_history/.test(await err('Shravan', `select public.staff_delete($1, 'Temp Exec')`, [temp.id])));
ok('restore brings them back', (await asOne('Shravan', `select * from public.staff_restore($1)`, [temp.id])).active === true
  && (await one(`select archived_at from public.staff where id = $1`, [temp.id])).archived_at === null);
const noWork = await asOne('Shravan', `select * from public.staff_archive($1, 'Temp Exec')`, [temp.id]);
ok('with no open work left, no one needs to take over', noWork.active === false);
await db.query(`insert into public.roles (key, name, rights) values ('test_people', 'Test people', array['people.manage'])`);
await db.query(`insert into public.staff_roles (staff_id, role_id) select $1, id from public.roles where key = 'test_people'`, [who.Akansha.staff]);
ok('never the last owner: owner_needed', /owner_needed/.test(await err('Akansha', `select public.staff_archive($1, 'Shravan (CEO)', $2)`, [CEO, who['Shravan (Manager)'].staff])));
await db.query(`delete from public.staff_roles where role_id = (select id from public.roles where key = 'test_people')`);
await db.query(`delete from public.roles where key = 'test_people'`);
const blank = await asOne('Shravan', `select * from public.staff_add('Added By Mistake', '9811159902', array[$1]::uuid[])`, [tmpRole]);
ok('delete needs the name typed too', /name_mismatch/.test(await err('Shravan', `select public.staff_delete($1, 'Added')`, [blank.id])));
await asOne('Shravan', `select public.staff_delete($1, 'added by mistake')`, [blank.id]);
ok('someone added by mistake, with nothing naming them, is deleted', (await one(`select count(*)::int as n from public.staff where id = $1`, [blank.id])).n === 0
  && (await all(`select 1 from public.activity_log where action = 'staff.deleted' and ref_id = $1`, [blank.id])).length === 1);

console.log('\nBuild 14: the office pin and the check-in place (note 7)');
ok('only Settings sets the pin', /not_allowed/.test(await err('Akansha', `select public.office_set(27.2006, 78.0068, 150, 'Office, Sanjay Place')`)));
ok('the radius is 50 m to 1 km, and it has a name', /radius_invalid/.test(await err('Shravan', `select public.office_set(27.2006, 78.0068, 40, 'Office')`))
  && /radius_invalid/.test(await err('Shravan', `select public.office_set(27.2006, 78.0068, 1500, 'Office')`))
  && /name_required/.test(await err('Shravan', `select public.office_set(27.2006, 78.0068, 150, '  ')`)));
const pin = await asOne('Shravan', `select public.office_set(27.2006, 78.0068, 120, 'Sanjay Place') as o`);
ok('set from where the phone is: lat, lng, radius and name in Settings', pin.o.radius_m === 120 && pin.o.name === 'Sanjay Place'
  && (await one(`select value->'office' as o from public.settings where key = 'attendance'`)).o.lat === 27.2006);
ok('at the office the place reads the office\'s name', (await one(`select private.place_words(27.2007, 78.0069, 'Hari Parvat', private.att_settings()) as w`)).w === 'Office, Sanjay Place');
await asOne('Shravan', `select public.office_set(27.2006, 78.0068, 150, 'Office, Sanjay Place')`);
const ciOffice = await checkIn('Anjali', IST('2026-11-18', '09:55'), OFFICE, 'Some street');
const ciAway = await checkIn('Aryan', IST('2026-11-18', '09:58'), HOME_GAURAV, 'Shahganj');
ok('check-in at the office: "Office, Sanjay Place", whatever the phone found', ciOffice.check_in_place === 'Office, Sanjay Place');
ok('away, with the area the phone found: "Away, Shahganj, 7.1 km from the office"', /^Away, Shahganj, [0-9]+\.[0-9] km from the office$/.test(ciAway.check_in_place), ciAway.check_in_place);
ok('the away request names the area', (await one(`select place from public.attendance_requests where staff_id = $1 and day = '2026-11-18' and kind = 'away'`, [who.Aryan.staff])).place === 'Shahganj');
const coAway = await one(`select * from private.check_out($1, $2, 27.2300, 77.9500, 'Sikandra')`, [who.Aryan.staff, IST('2026-11-18', '19:05')]);
ok('check-out reads the same way', /^Away, Sikandra, [0-9]+\.[0-9] km from the office$/.test(coAway.check_out_place)
  && (await checkOut('Anjali', IST('2026-11-18', '19:01'))).check_out_place === 'Office, Sanjay Place', coAway.check_out_place);
if ((await one(`select count(*)::int as n from information_schema.columns where table_name = 'tasks' and column_name = 'cover_id'`)).n === 1) {
  const coverTask = await one(`select id from public.tasks where owner_id = $1 and status = 'open' limit 1`, [who.Gaurav.staff]);
  await db.query(`update public.tasks set cover_id = $1, cover_until = now() + interval '8 hours' where id = $2`, [who.Anjali.staff, coverTask.id]);
  await checkIn('Gaurav', IST('2026-11-18', '10:00'));
  ok('checking in ends the leave cover on the person\'s tasks', (await one(`select cover_id from public.tasks where id = $1`, [coverTask.id])).cover_id === null);
}

console.log('\nBuild 14: Settings, checked');
const setErr = (patch, key = 'crm', name = 'Shravan') => errOf(name, `select public.settings_update($1, $2::jsonb)`, [key, JSON.stringify(patch)]);
ok('only Settings changes Settings', (await setErr({ quote_valid_days: 15 }, 'crm', 'Akansha')).message === 'not_allowed');
ok('a setting Arka does not know: unknown_setting', (await setErr({ a: 1 }, 'payroll')).message === 'unknown_setting'
  && (await setErr({ colour: 'green' })).message === 'unknown_setting' && (await setErr({ colour: 'green' })).detail === 'colour');
const calls = { min_talk_seconds: 20, redial_minutes: 15, settle_time: '20:30' };
const cadences = { speed_to_lead: { retry_hours: [1, 3], days: [1, 3, 7], nurture_days: 30, rounds: 2 }, qualification: { days: [2, 5, 10] },
  visit_confirmation: { minutes_before: 60, retry_minutes: 10 }, proposal: { days: [1, 3, 7, 15] }, nurture: { whatsapp_days_before: 2 } };
const templates = { intro: 'Namaste {name}, this is {staff} from {company}.', bill_ask: 'Please send a photo of your latest electricity bill.',
  documents_list: 'Please keep ready: Aadhaar, PAN, the latest bill, the bank passbook or a cancelled cheque, and roof access.',
  visit_confirm: 'Your site visit is on {visit}.', quote_follow_up: 'Your quote {quote_no} is valid until {valid_until}.',
  nurture: 'Namaste {name}, rooftop solar is still a good time to start.', referral_ask: 'Do your neighbours or relatives want solar too?' };
ok('a number out of its range, with the key path', (await setErr({ calls: { ...calls, min_talk_seconds: -1 } })).detail === 'calls.min_talk_seconds');
ok('a group is sent whole', (await setErr({ calls: { min_talk_seconds: 20, settle_time: '20:30' } })).detail === 'calls.redial_minutes');
ok('day lists rise', (await setErr({ cadences: { ...cadences, proposal: { days: [7, 3] } } })).detail === 'cadences.proposal.days');
ok('templates up to 1000 characters', (await setErr({ whatsapp: { ...templates, intro: 'x'.repeat(1001) } })).detail === 'whatsapp.intro');
ok('the default telecaller is an active person, or nobody', (await setErr({ default_telecaller: randomUUID() })).detail === 'default_telecaller');
const crm = await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ default_telecaller: who.Anjali.staff,
  quote_valid_days: 15, calls, cadences, limits: { attempts_per_day: 3, min_gap_minutes: 60, whatsapp_quiet_from: '21:00', whatsapp_quiet_to: '08:00' },
  sla: { first_call_minutes: 30, attempt_overdue_minutes: 120, outcome_missing_minutes: 30 }, whatsapp: templates })]);
ok('the new sales settings are merged in; the keys already there stay', crm.v.calls.redial_minutes === 15 && crm.v.default_telecaller === who.Anjali.staff
  && crm.v.first_call_minutes === 5 && crm.v.dots.bill_min === 2500
  && (await one(`select value->'cadences'->'proposal'->'days' as d from public.settings where key = 'crm'`)).d.join(',') === '1,3,7,15');
ok('operations, attendance and company are checked too', (await setErr({ portal_age_red_days: 30 }, 'operations')).detail === 'portal_age_red_days'
  && (await setErr({ cash_plan: { booking: 35, before_dispatch: 50, after_installation: 20 } }, 'operations')).detail === 'cash_plan'
  && (await setErr({ office_end: '09:00' }, 'attendance')).detail === 'office_end'
  && (await setErr({ weekly_off: [0, 0] }, 'attendance')).detail === 'weekly_off'
  && (await setErr({ office: { lat: 27.2, lng: 78.0, radius_m: 20, name: 'Office' } }, 'attendance')).message === 'radius_invalid'
  && (await setErr({ gstin: 'abc' }, 'company')).detail === 'gstin' && (await setErr({ name: ' ' }, 'company')).detail === 'name');
const company0 = await one(`select value from public.settings where key = 'company'`);
ok('the company for receipts starts with its name and blanks, never invented', company0.value.name === 'ST Green Energy' && company0.value.gstin === ''
  && company0.value.address === '' && company0.value.phone === '' && company0.value.email === '');
const company1 = await asOne('Shravan', `select public.settings_update('company', '{"address": "Sanjay Place, Agra", "gstin": "09ABCDE1234F1Z5"}') as v`);
ok('the company\'s details are saved', company1.v.address === 'Sanjay Place, Agra' && company1.v.name === 'ST Green Energy' && company1.v.gstin === '09ABCDE1234F1Z5');

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
