process.on('unhandledRejection', e => { console.error('ERROR: ' + (e && e.message)); process.exit(2); });
// Arka database tests: a real Postgres 16 in-process (PGlite), with the parts of Supabase the migration
// relies on recreated (roles anon/authenticated/service_role, auth.users, auth.uid()).
// Run: node supabase/tests/run.mjs   (from the repo root)
import { PGlite } from '@electric-sql/pglite';

import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { randomUUID, createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

// The tests run on a fixed office-hours clock, Wednesday 18 Nov 2026 at 11:00 am IST, moving on in real time
// from there, so their results do not depend on the hour they are run (the database's now() reads Date.now
// through PGlite). Set ARKA_TEST_REAL_CLOCK=1 to use the real clock.
if (!process.env.ARKA_TEST_REAL_CLOCK) {
  const realNow = Date.now.bind(Date);
  const startedAt = realNow();
  const pinnedAt = Date.UTC(2026, 10, 18, 5, 30);
  Date.now = () => pinnedAt + (realNow() - startedAt);
}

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

// Build 18's follow-up rules (crm.follow_ups.on) are off for the tests of the builds before it, which log typed
// calls and move follow-ups freely; the Build 18 block at the end turns them on.
await db.exec(`update public.settings set value = jsonb_set(value, '{follow_ups,on}', 'false') where key = 'crm'`);

// Build 15 (db-platform): the Operations manager and the Founder join the team the way the starting data adds
// people (a staff row and its role; the login comes with everyone's below). Neither checks in. The "Shravan
// (Manager)" login is archived by 20261114090000_roles_and_reach.sql, so no test signs in as him: his old checks
// are Mukesh's (jobs, money, attendance) or the CEO's (leads).
await db.exec(`
  insert into public.staff (name, tracked) values ('Mukesh', false), ('Sonveer', false);
  insert into public.staff_roles (staff_id, role_id)
  select s.id, r.id from public.staff s join public.roles r on (s.name, r.key) in (('Mukesh', 'manager'), ('Sonveer', 'founder'));
`);

// ---------- logins for the team, and helpers to act as one of them
const who = {};
for (const r of await all(`select id, name from public.staff`)) {
  const uid = randomUUID();
  await db.query(`insert into auth.users (id, email, email_confirmed_at) values ($1, $2, now())`, [uid, r.name.toLowerCase() + '@staff.stgreenenergy.in']);
  await db.query(`update public.staff set auth_user_id = $1 where id = $2`, [uid, r.id]);
  who[r.name] = { staff: r.id, uid };
}
who['Shravan (CEO)'] = who.Shravan;   // the owner login: "Shravan (CEO)" until Build 19, "Shravan" since (section 23)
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
// Build 20 (note 101): the migrations leave the real office pin, Shastripuram, 100 m; the tests then use their own
{
  const real = (await db.query(`select value->'office' as o from public.settings where key = 'attendance'`)).rows[0].o;
  ok('Build 20: the office pin is the one Bharat read in the office, with 100 m around it',
    real.lat === 27.198554 && real.lng === 77.933763 && real.radius_m === 100 && real.name === 'Office, Shastripuram', JSON.stringify(real));
  const at = async (lat, lng) => (await db.query(`select private.place_words($1, $2, null, private.att_settings()) as w`, [lat, lng])).rows[0].w;
  ok('Build 20: 60 m from the pin is the office, 300 m is away', (await at(27.19909, 77.93376)) === 'Office, Shastripuram'
    && /^Away, 0\.3 km from the office$/.test(await at(27.20125, 77.93376)), `${await at(27.19909, 77.93376)} / ${await at(27.20125, 77.93376)}`);
}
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
ok('Shravan (CEO) holds the owner role only', await roleKeys('Shravan') === 'owner');
ok('Shravan (Manager) holds the manager role only', await roleKeys('Shravan (Manager)') === 'manager');
ok('neither is tracked', (await one(`select count(*)::int as n from public.staff where name like 'Shravan%' and not tracked`)).n === 2);
// Build 15 (4.1): the Operations manager approves attendance requests (the old manager login could not)
ok('the Operations manager approves attendance', (await as('Mukesh', () => one(`select public.has_right('attendance.approve') as v`))).v === true);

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
ok('a check-in needs the selfie', /selfie_required/.test(await fails(`select private.check_in($1, now(), 27.2, 78.0, 'x', '')`, [who.Rajkumar.staff])));
ok('the selfie must be in your own folder', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Rajkumar.staff, IST('2026-10-27', '09:30'), await selfie('Gaurav', IST('2026-10-27', '09:30'))])));
ok('the selfie must really be uploaded', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Rajkumar.staff, IST('2026-10-27', '09:30'), who.Rajkumar.staff + '/not-uploaded.jpg'])));
ok('an old selfie is not accepted', /selfie_required/.test(await fails(`select private.check_in($1, $2, 27.2, 78.0, 'x', $3)`,
  [who.Rajkumar.staff, IST('2026-10-28', '09:30'), await selfie('Rajkumar', IST('2026-10-28', '09:30'), 20)])));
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
const s = await checkIn('Rajkumar', IST('2026-10-30', '08:55'), [27.2300, 77.9500], 'Site: Suresh Chandra, Sikandra');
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
await ask('Rajkumar', 'early_leave', '2026-10-30', 'Personal work', '17:30').then(r => decide(r, true));
const so = await checkOut('Rajkumar', IST('2026-10-30', '17:32'));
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
const todayPath = `${who.Rajkumar.staff}/today.jpg`;
ok('a selfie uploads into your own folder', null === await as('Rajkumar', () => fails(`insert into storage.objects (bucket_id, name, owner) values ('selfies', $1, $2)`, [todayPath, who.Rajkumar.uid])));
ok('not into anyone else\'s', /row-level security/.test(await as('Gaurav', () => fails(`insert into storage.objects (bucket_id, name) values ('selfies', $1)`, [`${who.Rajkumar.staff}/x.jpg`]))));
ok('selfies are seen by the person and by attendance.view_all only',
  (await as('Aryan', () => all(`select 1 from storage.objects where name = $1`, [todayPath]))).length === 0 &&
  (await as('Anjali', () => all(`select 1 from storage.objects where name = $1`, [todayPath]))).length === 1);
const today = await as('Rajkumar', () => one(`select * from public.attendance_check_in(27.2300, 77.9500, 'Site', $1)`, [todayPath]));
ok('the public check-in works for the signed-in person', today && today.staff_id === who.Rajkumar.staff);
ok('a location point while checked in is accepted', null === await as('Rajkumar', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Rajkumar.staff])));
ok('no location points for anyone else', /row-level security/.test(await as('Gaurav', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Rajkumar.staff]))));
// someone who never checks in, so the real date of the run cannot meet one of the fixed dates above
ok('no location points when not checked in', /row-level security/.test(await as('Mukesh', () => fails(`insert into public.location_points (staff_id, at, lat, lng) values ($1, now(), 27.23, 77.95)`, [who.Mukesh.staff]))));
ok('people read only their own notifications', (await as('Pankaj', () => all(`select distinct to_staff from public.notifications`))).every(r => r.to_staff === who.Pankaj.staff));
ok('only the owner edits Settings', /row-level security/.test(await as('Anjali', () => fails(`insert into public.settings (key, value) values ('x', '{}')`))) && (await as('Shravan', () => fails(`insert into public.settings (key, value) values ('x', '{}')`))) === null);
ok('customers: an executive can add one', null === await as('Aryan', () => fails(`insert into public.customers (name, phones, discom) values ('Rakesh Sharma', array['98xxxxxx01'], 'Torrent Power')`)));
ok('customers: the installer cannot', /row-level security/.test(await as('Rajkumar', () => fails(`insert into public.customers (name) values ('X')`))));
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
ok('the Operations manager is not asked (no people.manage)', (await one(`select count(*)::int as n from public.notifications n join public.staff s on s.id = n.to_staff where n.kind = 'password_reset' and s.name = 'Mukesh'`)).n === 0);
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
// n days from today, or the next working day after it (Settings, attendance), as the first check of a wait falls
const workIST = async (n = 0) => (await one(`select private.working_day_from(private.local_day(now()) + $1::int)::text as d`, [n])).d;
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
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'created'`, [L1.id])).summary === 'Website enquiry, given to Anjali');
ok('the lead shows its next step', (await one(`select next_step from public.leads where id = $1`, [L1.id])).next_step === 'First call: Ramesh Kushwaha');
ok('the same number twice is refused, naming the open lead', /duplicate_phone/.test(await err('Gaurav', `select public.lead_create('R K', '9811120001', 'Agra')`)));
ok('a number that is not a mobile number is refused', /phone_invalid/.test(await err('Aryan', `select public.lead_create('X', '12345', 'Agra')`)));
const L2 = await asOne('Aryan', `select * from public.lead_create('Sunita Bansal', '9811120002', 'Dayal Bagh', 'walk_in')`);
// Build 14 (note 21): an executive's own lead lands with the telecaller too, and the line says who added it
ok('an executive\'s own walk-in lands with Anjali, with no owner', L2.owner_id === null && L2.telecaller_id === who.Anjali.staff
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'created'`, [L2.id])).summary === 'Walk-in enquiry, given to Anjali'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'new_lead' and ref_table = 'leads' and ref_id = $2`, [who.Anjali.staff, L2.id])).length === 1);
// Build 14 (note 21): p_owner from an executive is not refused, it is left out
const LY = await asOne('Aryan', `select * from public.lead_create('Y', '9811120099', 'Agra', 'call', '{}', $1)`, [who.Gaurav.staff]);
ok('an executive cannot give a new lead to someone else: it lands with Anjali', LY.owner_id === null && LY.telecaller_id === who.Anjali.staff);
ok('the installation team cannot add leads', /not_allowed/.test(await err('Rajkumar', `select public.lead_create('Z', '9811120098', 'Agra')`)));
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
// Build 15 (4.1): the Operations manager no longer sees leads
ok('the CEO sees every lead; the Operations manager sees none', await seen('Shravan', 'leads', L3.id) && await seen('Shravan', 'leads', L2.id)
  && !(await seen('Mukesh', 'leads', L2.id)));
ok('the installation team, inventory and documents see no leads', !(await seen('Rajkumar', 'leads', L1.id)) && !(await seen('Pankaj', 'leads', L1.id)) && !(await seen('Akansha', 'leads', L1.id)));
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
ok('a closed lead takes no new visit', /lead_closed/.test(await err('Shravan', `select public.survey_book($1, $2::date, 'evening', null, $3)`, [L4.id, await dayIST(1), who.Gaurav.staff])));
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
// Build 14 (4.1): Anjali watches Gaurav's leads (read only), so the CEO books these
ok('a watcher cannot book a visit on someone else\'s lead', /not_allowed/.test(await err('Anjali', `select public.survey_book($1, $2::date, 'afternoon', null, $3)`, [gLeads[0].id, await dayIST(3), who.Gaurav.staff])));
for (const l of gLeads.slice(0, 2)) await asOne('Shravan', `select * from public.survey_book($1, $2::date, 'afternoon', null, $3)`, [l.id, await dayIST(3), who.Gaurav.staff]);
const b9 = await asOne('Shravan', `select * from public.survey_book($1, $2::date, 'afternoon', null, $3)`, [gLeads[2].id, await dayIST(3), who.Gaurav.staff]);
ok('a third visit in a slot is pencilled in, over the comfortable number', b9.status === 'pencilled' && b9.over_cap === true);
ok('only the executive accepts it', /not_allowed/.test(await err('Shravan', `select public.survey_confirm($1)`, [b9.id]))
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
{
  const due = await one(`select (private.quote_due($1) at time zone 'Asia/Kolkata')::text as a,
    (private.quote_due($2) at time zone 'Asia/Kolkata')::text as b`, [IST('2026-11-03', '15:00'), IST('2026-11-03', '17:30')]);
  ok('the quote is due at 7 pm, or at 12 pm the next working day when made after 5 pm (request R53)',
    due.a === '2026-11-03 19:00:00' && due.b === '2026-11-04 12:00:00', JSON.stringify(due));
}

console.log('\ntechnical site checks');
const sc = await asOne('Aryan', `select * from public.site_check_ask($1, $2, array['structure_height', 'roof_strength'], 'Customer wants it elevated')`, [L1.id, await atDay(2, '10:00')]);
ok('the check goes to Rajkumar by default, on his My Day, with a push', sc.installer_id === who.Rajkumar.staff && sc.status === 'asked'
  && (await one(`select owner_id from public.tasks where ref_id = $1 and kind = 'site_check'`, [sc.id])).owner_id === who.Rajkumar.staff
  && (await all(`select 1 from public.notifications where to_staff = $1 and ref_id = (select id from public.tasks where ref_id = $2)`, [who.Rajkumar.staff, sc.id])).length === 1);
ok('the installer sees the check and the lead\'s address, not its sales history', await seen('Rajkumar', 'site_checks', sc.id) && await seen('Rajkumar', 'leads', L1.id)
  && (await asAll('Rajkumar', `select 1 from public.timeline where lead_id = $1`, [L1.id])).length === 0);
ok('the installer moves it only with a reason', /reason_required/.test(await err('Rajkumar', `select public.site_check_move($1, $2)`, [sc.id, await atDay(3, '10:00')])));
await asOne('Rajkumar', `select * from public.site_check_move($1, $2, 'At a site in Fatehabad till noon')`, [sc.id, await atDay(3, '15:00')]);
ok('moved: the executive is told', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'site_check_moved'`, [who.Aryan.staff])).length === 1);
ok('only the installation team records a check', /not_allowed/.test(await err('Gaurav', `select public.site_check_record($1, 'feasible')`, [sc.id])));
ok('Feasible with changes says what has to change', /changes_required/.test(await err('Rajkumar', `select public.site_check_record($1, 'feasible_with_changes')`, [sc.id])));
ok('Couldn\'t check takes a new date', /date_required/.test(await err('Rajkumar', `select public.site_check_record($1, 'couldnt_check', null, 'No roof access')`, [sc.id])));
const scr = await asOne('Rajkumar', `select * from public.site_check_record($1, 'feasible_with_changes', 'Elevated structure 8x10 with extra bracing', 'Roof is strong', array['c/1.jpg'])`, [sc.id]);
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
ok('the installation team never sees quotes', (await asAll('Rajkumar', `select 1 from public.quotes where lead_id = $1`, [L1.id])).length === 0);
ok('quotes need quotes.make', /not_allowed/.test(await err('Akansha', `select public.quote_add($1, '{"price": 1}')`, [L1.id])));

console.log('\ntasks and My Day');
ok('an executive makes tasks for himself', (await asOne('Aryan', `select * from public.task_add('call_back', 'Call after 4 pm', $1, $2)`, [await atDay(1, '16:30'), L1.id])).owner_id === who.Aryan.staff);
ok('but gives none to anyone else', /not_allowed/.test(await err('Aryan', `select public.task_add('other', 'X', now() + interval '1 day', $1, null, $2)`, [L1.id, who.Gaurav.staff])));
// Build 14 (4.1): giving tasks on Gaurav's lead needs full access, so the CEO does it (Anjali only watches)
ok('the CEO gives a task to Gaurav', (await asOne('Shravan', `select * from public.task_add('other', 'Send the brochure', now() + interval '2 hours', $1, null, $2)`, [gLeads[0].id, who.Gaurav.staff])).owner_id === who.Gaurav.staff
  && /not_allowed/.test(await err('Anjali', `select public.task_add('other', 'X', now() + interval '2 hours', $1, null, $2)`, [gLeads[0].id, who.Gaurav.staff])));
const callTask = (await one(`select id from public.tasks where lead_id = $1 and kind = 'call_back' and status = 'open' limit 1`, [L1.id])).id;
ok('calls close through the outcome sheet, not by hand', /use_its_action/.test(await err('Aryan', `select public.task_done($1, 'Done')`, [callTask])));
const other = await asOne('Gaurav', `select * from public.task_add('other', 'Check the roof photo', now() + interval '1 day', $1)`, [gLeads[0].id]);
ok('a task closes only with an outcome', /outcome_required/.test(await err('Gaurav', `select public.task_done($1, '')`, [other.id]))
  && (await asOne('Gaurav', `select * from public.task_done($1, 'Photo is fine')`, [other.id])).status === 'done');
const queued = await asOne('Shravan', `select * from public.task_add('quote', 'Make the quote', null, $1, null, null, null, true)`, [gLeads[1].id]);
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
// Build 14 (note 15): the survey's unmet load check is the Load enhancement step, not a fix task
// Build 15 (12 Nov): it sits in Registration, after the portal registration and before the agreement
const le1 = await one(`select stage, owner_id from public.job_steps where job_id = $1 and recipe_key = 'load_enhancement'`, [J1.id]);
ok('the survey\'s unmet load check is the Load enhancement step: Pankaj\'s, in Registration, after the portal registration',
  le1?.owner_id === who.Pankaj.staff && le1.stage === 'registration'
  && (await all(`select 1 from public.tasks t join public.job_steps s on s.id = t.ref_id
                  where t.job_id = $1 and s.recipe_key = 'load_enhancement' and t.status = 'open'`, [J1.id])).length === 0
  && (await all(`select 1 from public.tasks where job_id = $1 and kind = 'fix'`, [J1.id])).length === 0, JSON.stringify(le1));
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
ok('the installation lead and inventory see the job, but no money and no ID documents', await seen('Rajkumar', 'jobs', J1.id) && await seen('Pankaj', 'jobs', J1.id)
  && (await asAll('Rajkumar', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 0 && (await asAll('Pankaj', `select 1 from public.collections where job_id = $1`, [J1.id])).length === 0
  && (await asAll('Rajkumar', `select 1 from public.documents where job_id = $1`, [J1.id])).length === 0);
// Build 14 (note 2): being the job's telecaller no longer opens the job; the lead shows its line (lead_jobs)
const anjaliJobs = await asAll('Anjali', `select * from public.lead_jobs($1)`, [L1.id]);
ok('the telecaller sees her customer\'s job as a line on the lead, without opening it or its money', !(await seen('Anjali', 'jobs', J1.id))
  && anjaliJobs.length === 1 && anjaliJobs[0].job_no === J1.job_no && anjaliJobs[0].can_open === false && anjaliJobs[0].stage === 'booking'
  && (await asAll('Anjali', `select 1 from public.payment_steps where job_id = $1`, [J1.id])).length === 0, JSON.stringify(anjaliJobs));
ok('an installer sees only the jobs he is put on', !(await seen('Ravi (installer)', 'jobs', J1.id)));
ok('the installation lead adds installers to his team', (await asOne('Rajkumar', `select * from public.job_add_person($1, $2, 'installer')`, [J1.id, who['Ravi (installer)'].staff])).role === 'installer'
  && await seen('Ravi (installer)', 'jobs', J1.id) && /not_allowed/.test(await err('Rajkumar', `select public.job_add_person($1, $2, 'approver')`, [J1.id, who.Gaurav.staff])));
ok('the job list shows the price only to those who see money', (await asOne('Aryan', `select price::int as p from public.job_list where id = $1`, [J1.id])).p === 170000
  && (await asOne('Rajkumar', `select price from public.job_list where id = $1`, [J1.id])).price === null);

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
const regOpen = async () => (await all(`select s.recipe_key from public.tasks t join public.job_steps s on s.id = t.ref_id
  where t.job_id = $1 and t.kind = 'job_step' and t.status = 'open' and s.stage = 'registration' order by s.position`, [J1.id])).map(r => r.recipe_key).join(',');
ok('Booking done: the job moves to Registration, which starts with the portal registration (the steps follow their order)', reg.stage === 'registration'
  && await regOpen() === 'portal_register'
  && (await one(`select count(*)::int as n from public.job_stage_history where job_id = $1`, [J1.id])).n === 2);
ok('Registration runs: register, agreement made, stamped by Pankaj, uploaded, feasibility report, approved last',
  (await all(`select recipe_key, owner_id from public.job_steps where job_id = $1 and stage = 'registration' order by position`, [J1.id]))
    .map(r => r.recipe_key + (r.owner_id === who.Pankaj.staff ? '*' : '')).join(',')
    === 'portal_register,load_enhancement*,agreement_made,agreement_stamped*,agreement_sent,feasibility_report,agreement_approved');
const stepId = async (job, key) => (await one(`select id from public.job_steps where job_id = $1 and recipe_key = $2`, [job, key])).id;
ok('registration needs the application number', /value_required/.test(await err('Akansha', `select public.job_step_done($1)`, [await stepId(J1.id, 'portal_register')])));
await asOne('Akansha', `select * from public.job_step_done($1, 'PMSG/UP/2026/100045')`, [await stepId(J1.id, 'portal_register')]);
ok('registered: the portal age clock starts', (await asOne('Akansha', `select portal_app_no, portal_age_days from public.job_list where id = $1`, [J1.id])).portal_age_days === 0);
ok('registered: the load enhancement comes to Pankaj, and the agreement waits for it', await regOpen() === 'load_enhancement'
  && (await as('Akansha', async () => { try { await db.query(`select public.job_step_done($1)`, [await stepId(J1.id, 'agreement_made')]); return {}; }
                                          catch (e) { return e; } })).detail === 'load_enhancement', await regOpen());

console.log('\njobs: payments, collections and cheques');
const VALUES = { portal_register: 'PMSG/UP/2026/100099', install: '3', dcr_number: '1234567890123456', net_meter: 'TP-NM-55012' };
const PROOF = { net_meter: 'p/net-meter.jpg', handover: 'p/handover.jpg' };
const finishStage = async (job, by = who.Mukesh.staff) => {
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
// Build 15 (4.1): All money verifies, now the CEO's and the Operations manager's; the office does not
ok('only All money verifies cash and UPI: not the document coordinator', /not_allowed/.test(await err('Akansha', `select public.collection_verify($1)`, [c50.id])));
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
ok('installers do not see money lines on the job\'s activity', (await asAll('Rajkumar', `select kind from public.timeline where job_id = $1`, [J1.id])).every(r => r.kind !== 'payment')
  && (await asAll('Aryan', `select 1 from public.timeline where job_id = $1 and kind = 'payment'`, [J1.id])).length > 0);

console.log('\njobs: installation, net meter and on to Service');
ok('the capacity lock: installed kW must match the applied kW within 10%', /capacity_mismatch/.test(await err('Rajkumar', `select public.job_step_done($1, '3.5')`, [await stepId(J1.id, 'install')])));
ok('a step of a later stage waits for its stage', /step_not_now/.test(await err('Akansha', `select public.job_step_done($1, '1234567890123456')`, [await stepId(J1.id, 'dcr_number')])));
for (const k of ['dispatch', 'serials']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'dispatch' ? who.Pankaj.staff : who.Rajkumar.staff, await stepId(J1.id, k)]);
await asOne('Rajkumar', `select * from public.job_step_done($1, '3.24', 'After photos taken')`, [await stepId(J1.id, 'install')]);
await asOne('Pankaj', `select * from public.job_step_done($1, null, 'Thumbs up')`, [await stepId(J1.id, 'install_check')]);
ok('final approval is the manager\'s or the owner\'s, not the office\'s', /not_allowed/.test(await err('Akansha', `select public.job_step_done($1)`, [await stepId(J1.id, 'install_approve')])));
await asOne('Mukesh', `select * from public.job_step_done($1)`, [await stepId(J1.id, 'install_approve')]);
ok('people on the job: who installed, who checked and who approved', (await all(`select role from public.job_people where job_id = $1 and role in ('installation_lead', 'checker', 'approver')`, [J1.id])).length === 3
  && Number((await one(`select installed_kw from public.jobs where id = $1`, [J1.id])).installed_kw) === 3.24);
await asOne('Rajkumar', `select * from public.job_next_stage($1)`, [J1.id]);
ok('the DCR certificate number is 16 digits', /dcr_number_invalid/.test(await err('Akansha', `select public.job_step_done($1, '12345')`, [await stepId(J1.id, 'dcr_number')])));
ok('the net meter needs its number and photo', /value_required/.test(await err('Pankaj', `select public.job_step_done($1, 'TP-1')`, [await stepId(J1.id, 'net_meter')])));
const solarOn = await finishStage(J1.id);
ok('Net meter done: Solar ON, and the last 15% falls due', solarOn.stage === 'solar_on' && (await one(`select dcr_cert_no, net_meter_no from public.jobs where id = $1`, [J1.id])).net_meter_no === 'TP-NM-55012'
  && (await one(`select is_due from public.payment_steps where job_id = $1 and kind = 'after_installation'`, [J1.id])).is_due === true);
const hoErr = await as('Pankaj', async () => { try { await db.query(`select public.job_step_done($1, null, null, null, $2::jsonb)`,
  [await stepId(J1.id, 'handover'), JSON.stringify({ signed_sheet: [{ path: 'p/handover.jpg' }] })]); return {}; } catch (e) { return e; } });
ok('the handover is Pankaj\'s now, and waits for the last 15%', hoErr.message === 'step_not_now' && hoErr.detail === 'cash_last_15'
  && (await one(`select owner_id from public.job_steps where job_id = $1 and recipe_key = 'handover'`, [J1.id])).owner_id === who.Pankaj.staff, hoErr.message);
// Build 15 (12 Nov): the last 15% comes in before the handover
await asOne('Aryan', `select * from public.payment_collect($1, 25500, 'upi', '{"reference": "UPI-778990"}')`, [await stepOf(J1.id, 'after_installation')]);
for (const c of await all(`select id from public.collections where job_id = $1 and state = 'collected'`, [J1.id])) await asOne('Shravan', `select * from public.collection_verify($1)`, [c.id]);
ok('the last 15% verified: the ledger marks it received', (await one(`select status from public.job_steps where job_id = $1 and recipe_key = 'cash_last_15'`, [J1.id])).status === 'done');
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
ok('the bank coordinator\'s loan lane is closed to installers', /not_allowed/.test(await err('Rajkumar', `select public.loan_save($1)`, [J2.id])));
const cx = await asOne('Aryan', `select * from public.job_ask_cancel($1, 'Loan rejected', 'Bank said no on CIBIL')`, [J2.id]);
ok('staff only flag a cancel: the job shows Cancel asked and the owner is told', cx.status === 'asked' && (await one(`select state from public.jobs where id = $1`, [J2.id])).state === 'cancel_asked'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'cancel_asked'`, [who.Shravan.staff])).length === 1);
ok('only the owner cancels a booking', /not_allowed/.test(await err('Mukesh', `select public.job_decide_cancel($1, true)`, [J2.id])));
ok('a refund cannot be more than was paid', /refund_over_paid/.test(await err('Shravan', `select public.job_decide_cancel($1, true, 6000)`, [J2.id])));
const cd = await asOne('Shravan', `select * from public.job_decide_cancel($1, true, 5000, 'UPI to the customer')`, [J2.id]);
ok('cancelled, never deleted: open tasks stop, a refund still to pay is a task', cd.status === 'cancelled' && Number(cd.paid_amount) === 5000
  && (await one(`select state from public.jobs where id = $1`, [J2.id])).state === 'cancelled'
  && (await all(`select 1 from public.tasks where job_id = $1 and status = 'open' and kind <> 'refund'`, [J2.id])).length === 0
  && (await one(`select owner_id from public.tasks where job_id = $1 and kind = 'refund' and status = 'open'`, [J2.id])).owner_id === who.Shravan.staff);
await asOne('Shravan', `select * from public.job_refund_paid($1, 'UPI', $2::date)`, [J2.id, await dayIST(0)]);
ok('the refund marked paid', (await one(`select refund_paid_on is not null as v from public.job_cancellations where id = $1`, [cd.id])).v
  && (await all(`select 1 from public.tasks where job_id = $1 and status = 'open'`, [J2.id])).length === 0);
ok('a cancelled job takes no more steps', /job_not_active/.test(await err('Mukesh', `select public.job_step_done($1)`, [await stepId(J2.id, 'scan_documents')])));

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
  && /permission denied/.test(await err('Rajkumar', `update public.job_steps set status = 'done' where job_id = $1`, [J1.id])));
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
ok('Not feasible needs the reason', /reason_required/.test(await err('Rajkumar', `select public.site_check_record($1, 'not_feasible')`, [sc3.id]))
  && (await asOne('Rajkumar', `select * from public.site_check_record($1, 'not_feasible', null, 'Tin shed cannot take the structure')`, [sc3.id])).result === 'not_feasible');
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
// Build 20 (piece G): the phone's location service signs with its device key, not a session (location_push checks the key)
// R96: the customer's design page has no login; the code in its link opens one design (design_page and its three answers)
ok('signed-out visitors can run only the forgot-password request, the location service\'s call and the design page\'s four',
  anonFns.every(f => ['public.ask_password_reset', 'public.location_push', 'public.design_page', 'public.design_page_seen', 'public.design_page_approve',
    'public.design_page_request'].includes(f.f)) && anonFns.length === 6, JSON.stringify(anonFns));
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
  bankDesk.key === 'bank_desk' && bankDesk.position === 11 && bankDesk.rights.join(',') === 'jobs.loans,loans.files' && !bankDesk.is_system,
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
  await roleKeys('Shravan') === 'owner');
await asOne('Shravan', `select public.staff_set_roles($1, array[$2, $3]::uuid[])`, [who.Mukesh.staff, await roleOf('manager'), await roleOf('owner')]);
ok('nobody takes People away from themselves', /keep_your_own/.test(await asFails('Shravan',
  `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Shravan.staff, await roleOf('manager')])));
await asOne('Shravan', `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Mukesh.staff, await roleOf('manager')]);
ok('a person keeps at least one role', /role_required/.test(await asFails('Shravan', `select public.staff_set_roles($1, '{}')`, [who.Rajkumar.staff])));
ok('roles are given only through the functions', /row-level security|permission denied/.test(await asFails('Shravan',
  `insert into public.staff_roles (staff_id, role_id) values ($1, $2)`, [who.Rajkumar.staff, await roleOf('installer')])) &&
  /row-level security|permission denied|0 rows/.test((await asFails('Shravan', `update public.roles set rights = '{}' where key = 'telecaller' returning 1`)) ?? '0 rows'));
ok('the starting team keeps its roles after all that', await roleKeys('Shravan') === 'owner' && await roleKeys('Mukesh') === 'manager'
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
ok('People upload for anyone', (await putPhoto('Shravan', who.Rajkumar.staff)) === null);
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
ok('demo: Anjali has a cover call, a visit feedback and a visit to assign (Build 20)', (await all(`select kind, cover_for from private.my_day($1, now()) where status = 'open' order by sort_order`, [who.Anjali.staff]))
  .map(r => r.cover_for ? 'cover' : r.kind).filter(k => ['cover', 'visit_feedback', 'assign_visit'].includes(k)).sort().join(',') === 'assign_visit,cover,visit_feedback',
  JSON.stringify(await all(`select kind, section, title from private.my_day($1, now()) where status = 'open' order by sort_order`, [who.Anjali.staff])));
const demoLeaves = await one(`select count(*) filter (where status = 'pending')::int as p, count(*) filter (where status = 'approved')::int as a
  from public.leaves where note in ('Cousin''s wedding in Mathura', 'Stock count at the Firozabad store')`);
ok('demo: a leave waits for an approver and one is approved (Build 20)', demoLeaves.p === 1 && demoLeaves.a === 1, JSON.stringify(demoLeaves));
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
// Build 15 (12 Nov): the agreement is stamped once it is made; the demo's jobs in Registration have it made now
for (const j of await all(`select id from public.jobs where stage = 'registration' and state <> 'cancelled'`)) {
  for (const k of ['portal_register', 'name_correction', 'load_enhancement', 'agreement_made']) {
    const s = await one(`select id from public.job_steps where job_id = $1 and recipe_key = $2 and status = 'todo'`, [j.id, k]);
    if (s) await one(`select private.job_step_done($1, now(), $2, $3)`, [who.Shravan.staff, s.id, k === 'portal_register' ? 'PMSG/UP/2026/109001' : null]);
  }
}
const stamped0 = await openRecipeCopies('agreement_stamped');
ok('the demo has open stamp steps, Pankaj\'s, with his task on the job in Registration',
  stamped0.length >= 2 && stamped0.every(s => s.owner_id === who.Pankaj.staff) && stamped0.some(s => s.task_owner === who.Pankaj.staff), JSON.stringify(stamped0));
const stampTitle = (await recipeRow('agreement_stamped')).title;
await asOne('Shravan', `select * from public.recipe_step_update('agreement_stamped', $1, 'inventory', $2, 3, false)`, [stampTitle, who.Rajkumar.staff]);
const stamped1 = await openRecipeCopies('agreement_stamped');
ok('a step given to one named person: the open copies and their tasks go to him',
  stamped1.every(s => s.owner_id === who.Rajkumar.staff) && stamped1.some(s => s.task_owner === who.Rajkumar.staff) &&
  stamped1.filter(s => s.task_owner).every(s => s.task_owner === who.Rajkumar.staff), JSON.stringify(stamped1));
const stampRow = await recipeRow('agreement_stamped');
ok('the recipe keeps the role under the named person, with the new days', stampRow.role_key === 'inventory' && stampRow.staff_id === who.Rajkumar.staff && stampRow.due_days === 3);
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
  await regKeys() === ['portal_register', 'name_correction', 'load_enhancement', 'agreement_made', callStep.key, 'agreement_stamped', 'agreement_sent',
                       'feasibility_report', 'agreement_approved'].join(','),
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
ok('the same words again get a second key, at the end of the stage', callStep2.key === callStep.key + '_2'
  && callStep2.position === (await one(`select max(position)::int as p from public.job_step_recipe where stage = 'registration'`)).p, JSON.stringify(callStep2));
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
ok('every field has the same keys: key, label, type, required, min, unit, options, pattern, locked (and a checklist its items)',
  (await all(`select proof from public.job_step_recipe where proof <> '[]'`)).every(r => r.proof.every(f =>
    Object.keys(f).sort().join(',') === (f.type === 'checklist' ? 'items,key,label,locked,min,options,pattern,required,type,unit'
                                                                 : 'key,label,locked,min,options,pattern,required,type,unit'))));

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
for (const k of ['dispatch', 'serials']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'dispatch' ? who.Pankaj.staff : who.Rajkumar.staff, (await stepRow(JO, k)).id]);
const oInst = await stepRow(JO, 'install');
const instTry = (vals) => errOf('Rajkumar', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [oInst.id, JSON.stringify(vals)]);
ok('the Build 14 app must send at least 5 after photos and the serial', (await instTry({ installed_kw: 3, after_photos: photos(4) })).detail === 'after_photos'
  && (await instTry({ installed_kw: 3, after_photos: photos(5) })).detail === 'inverter_serial');
ok('and the capacity lock holds on the new path', (await instTry({ installed_kw: 3.5, after_photos: photos(5), inverter_serial: 'GRW-1' })).message === 'capacity_mismatch');
const oInstOld = await asOne('Rajkumar', `select * from public.job_step_done($1, '3')`, [oInst.id]);
ok('a Build 13 phone, which cannot send them, is checked against the locked kW only', oInstOld.status === 'done' && oInstOld.values.installed_kw === 3
  && oInstOld.done_effects !== null);
await asOne('Rajkumar', `select * from public.job_step_undo($1)`, [oInst.id]);
const oInstNew = await asOne('Rajkumar', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`,
  [oInst.id, JSON.stringify({ installed_kw: '3.1', after_photos: photos(5, 'after'), inverter_serial: 'GRW-55120' })]);
ok('undone, and done again with the full proof: the installed kW reaches the job', oInstNew.status === 'done' && oInstNew.values.after_photos.length === 5
  && Number((await one(`select installed_kw from public.jobs where id = $1`, [JO.id])).installed_kw) === 3.1);
for (const k of ['install_check', 'install_approve']) await one(`select private.job_step_done($1, now(), $2)`, [k === 'install_check' ? who.Pankaj.staff : who.Mukesh.staff, (await stepRow(JO, k)).id]);
await one(`select * from private.job_next_stage($1, now(), $2)`, [who.Mukesh.staff, JO.id]);

console.log('\nBuild 14: Estimate paid asks for its proof (note 16)');
// Build 15 (13 Nov): on Torrent the estimate comes after Torrent's survey of the uploaded plant
for (const [k, v] of [['dcr_number', '1234567890123499'], ['portal_upload', null], ['torrent_survey', null]]) {
  const s = await stepRow(JO, k);
  if (s.status === 'todo') await one(`select private.job_step_done($1, now(), $2, $3)`, [who.Mukesh.staff, s.id, v]);
}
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
ok('only the person who did it undoes it', /not_allowed/.test(await err('Mukesh', `select public.job_step_undo($1)`, [oEst.id])));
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
ok('the Operations manager, with jobs.reopen, can', (await asOne('Mukesh', `select * from public.job_step_reopen($1, 'Portal asked again')`, [rReg.id])).status === 'todo');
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
// Build 15 (12 Nov): the corrections sit in Registration, after the portal registration and before the agreement
ok('the step is Pankaj\'s, in Registration, with no task while the job is at Booking',
  nStep.owner_id === who.Pankaj.staff && nStep.stage === 'registration' && nStep.proof.length === 3 && !(nTask && nTask.status === 'open')
  && (await one(`select stage from public.jobs where id = $1`, [JN.id])).stage === 'booking', JSON.stringify([nStep.stage, nTask]));
ok('Won makes no fix task for the name or the load any more', (await all(`select 1 from public.tasks where job_id = any ($1::uuid[]) and kind = 'fix'`, [[JN.id, JS.id, JF.id]])).length === 0);
ok('the work waits for the portal registration: Pankaj cannot do it at Booking', /step_not_now/.test(await err('Pankaj', `select public.job_step_done($1, null, null, null, $2::jsonb)`,
  [nStep.id, JSON.stringify({ application_no: 'TP/NC/1001', fee_receipt: photos(1, 'fee'), new_bill: photos(1, 'bill') })])));
ok('a step of a later stage still waits for its stage', /step_not_now/.test(await err('Akansha', `select public.job_step_done($1)`, [(await stepRow(JN, 'discom_feasibility')).id])));

console.log('\nBuild 14: adding a step by hand');
const JA = await b14Job('Add Step Customer');
ok('only a step with a condition is added by hand', /invalid_value/.test(await err('Pankaj', `select public.job_step_add($1, 'install', 'x')`, [JA.id])));
ok('with a reason', /reason_required/.test(await err('Pankaj', `select public.job_step_add($1, 'load_enhancement', '')`, [JA.id])));
ok('by the office, the sales executive or the step\'s role, nobody else', /not_allowed/.test(await err('Rajkumar', `select public.job_step_add($1, 'load_enhancement', 'Load is short')`, [JA.id])));
const aStep = await asOne('Pankaj', `select * from public.job_step_add($1, 'load_enhancement', 'The new bill shows 2 kW sanctioned')`, [JA.id]);
ok('Pankaj adds Load enhancement: his, to do, with its proof and an added line (its task comes after the portal registration)', aStep.status === 'todo'
  && aStep.proof.length === 4 && aStep.owner_id === who.Pankaj.staff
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
ok('only those who see the money read it', (await asAll('Rajkumar', `select 1 from public.job_money where job_id = $1`, [JM.id])).length === 0
  && (await asAll('Gaurav', `select 1 from public.job_money where job_id = $1`, [JM.id])).length === 0);
ok('a receipt checks its kind and payer: the bank pays loan disbursements only, by bank transfer; nobody records a refund here',
  /invalid_value/.test(await err('Shravan', `select public.receipt_record($1, 100, 'bank_transfer', 'milestone', 'bank', '{"reference": "x"}')`, [JM.id]))
  && /invalid_value/.test(await err('Shravan', `select public.receipt_record($1, 100, 'upi', 'refund', 'customer', '{"reference": "x"}')`, [JM.id]))
  && /receipt_required/.test(await err('Aryan', `select public.receipt_record($1, 100, 'cash', 'advance')`, [JM.id]))
  && /amount_required/.test(await err('Aryan', `select public.receipt_record($1, 0, 'cash', 'advance', 'customer', '{"receipt_path": "r"}')`, [JM.id]))
  && /not_allowed/.test(await err('Rajkumar', `select public.receipt_record($1, 100, 'cash', 'advance', 'customer', '{"receipt_path": "r"}')`, [JM.id])));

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
  && (await putJobFile('Aryan', jf(JM, 'money/receipt-1.jpg'))) === null && (await putJobFile('Rajkumar', jf(JM, 'steps/x/after-1.jpg'))) === null);
ok('nobody else, and only into a job\'s folder', /row-level security/.test(await putJobFile('Gaurav', jf(JM, 'steps/x/y.jpg')))
  && /row-level security/.test(await putJobFile('Aryan', 'not-a-job/steps/y.jpg')));
const seeFile = async (name, path) => (await as(name, () => all(`select 1 from storage.objects where bucket_id = 'job-files' and name = $1`, [path]))).length === 1;
ok('step photos for everyone on the job; money photos only for those who see its money', await seeFile('Rajkumar', jf(JM, 'steps/x/after-1.jpg'))
  && !(await seeFile('Rajkumar', jf(JM, 'money/receipt-1.jpg'))) && await seeFile('Aryan', jf(JM, 'money/receipt-1.jpg'))
  && !(await seeFile('Gaurav', jf(JM, 'steps/x/after-1.jpg'))));

console.log('\nBuild 14: the referral step and the customer\'s referrals');
const refStep = await stepRow(JM, 'referral_ask');
ok('Ask for referrals waits in Solar ON: ask, the sales executive\'s, optional', refStep && refStep.stage === 'solar_on' && refStep.kind === 'ask'
  && refStep.optional && refStep.owner_id === who.Aryan.staff);
const mCust = (await one(`select customer_id from public.jobs where id = $1`, [JM.id])).customer_id;
const R1 = await b14Lead('Referred One', { referrer_customer_id: mCust });
await b14Lead('Referred Two', { referrer_customer_id: mCust });
await b14Won(R1);
ok('the customer\'s referrals: leads and won, for everyone on the team', (await asOne('Rajkumar', `select leads, won from public.customer_referrals where customer_id = $1`, [mCust]))?.leads === 2
  && (await asOne('Pankaj', `select won from public.customer_referrals where customer_id = $1`, [mCust])).won === 1);

console.log('\nBuild 14: archiving and deleting a person (note 4)');
const tmpRole = await roleOf('sales_exec');
const temp = await asOne('Shravan', `select * from public.staff_add('Temp Exec', null, array[$1]::uuid[])`, [tmpRole]);
const TL = await one(`select * from private.lead_create($1, now(), 'Temp Lead', '9811159901', 'Bodla', 'call', '{}', $2)`, [CEO, temp.id]);
ok('the name typed must match', /name_mismatch/.test(await err('Shravan', `select public.staff_archive($1, 'Temp')`, [temp.id])));
ok('not yourself', /keep_your_own/.test(await err('Shravan', `select public.staff_archive($1, 'Shravan')`, [CEO])));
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
ok('never the last owner: owner_needed', /owner_needed/.test(await err('Akansha', `select public.staff_archive($1, 'Shravan', $2)`, [CEO, who.Mukesh.staff])));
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

// ======================================================================== Build 14: leads, calls and follow-ups (db-leads, contract 4.1 and 4.2)
// Rules with a clock run on fixed days (Mon 23 Nov to Sat 28 Nov 2026 and after, through the private
// functions with the time given); who sees what goes through the public functions as each person.
const Lx = (name, phone, owner, at = null, details = {}, by = CEO) => one(
  `select * from private.lead_create($1, coalesce($2::timestamptz, now()), $3, $4, 'Sikandra', 'call', $5::jsonb, $6)`,
  [by, at, name, phone, JSON.stringify(details), owner ? who[owner].staff : null]);
const openTask = (lead, kind) => one(`select * from public.tasks where lead_id = $1 and kind = $2 and status = 'open' order by due_at, created_at limit 1`, [lead.id, kind]);
const istOf = async (ts) => ts && (await one(`select ($1::timestamptz at time zone 'Asia/Kolkata')::text as t`, [ts])).t;
const propose = async (name, lead, at, result = null, task = null) => (await one(`select private.lead_next_proposal($1, $2::timestamptz, $3, $4, $5) as p`,
  [who[name].staff, at, lead.id, result, task])).p;
const logAt = (name, lead, at, kind, result = null, o = {}) => one(`select * from private.lead_log($1, $2::timestamptz, $3, $4, $5, $6, $7::text[], $8::jsonb, $9::jsonb, $10, $11)`,
  [who[name].staff, at, lead.id, kind, result, o.note ?? null, o.tags ?? [], JSON.stringify(o.details ?? {}), o.next ? JSON.stringify(o.next) : null, o.task ?? null, o.call ?? null]);
const syncAt = async (name, at, calls) => (await one(`select private.calls_sync($1, $2::timestamptz, $3::jsonb) as r`, [who[name].staff, at, JSON.stringify(calls)])).r.calls;
const accessOf = async (name, lead) => (await one(`select private.lead_access($1, $2) as a`, [who[name].staff, lead.id])).a;

console.log('\nBuild 14: rights of one person, and the owner keeps his (4.1)');
const rightRows = await all(`select key, scope, owner_locked from public.rights`);
const rightBy = (k) => rightRows.find(r => r.key === k);
ok('the catalogue: New leads for roles, Watch the sales team\'s leads and tasks for one person; the two old rights are gone',
  rightBy('leads.new')?.scope === 'role' && rightBy('leads.watch')?.scope === 'person' && rightBy('tasks.watch')?.scope === 'person'
  && !rightBy('leads.sales_team') && !rightBy('team.follow'));
ok('the owner keeps five rights', rightRows.filter(r => r.owner_locked).map(r => r.key).sort().join(',') === 'jobs.all,leads.all,money.all,people.manage,settings.edit');
const personRights = async (name) => (await all(`select right_key from public.staff_rights where staff_id = $1 order by right_key`, [who[name].staff])).map(r => r.right_key).join(',');
// (Shravan, holding People and roles, also has Use SuryaX since 7 Dec 2026: 20261207100000_suryax_roof_plans.sql)
ok('the holders moved: Anjali has New leads from her role and both watch switches; both Shravans watch the tasks',
  (await rightsOf('telecaller')).includes('leads.new') && await personRights('Anjali') === 'leads.watch,tasks.watch'
  && await personRights('Shravan (Manager)') === 'tasks.watch' && await personRights('Shravan') === 'suryax.use,tasks.watch');
ok('every staff member reads the person rights', (await asAll('Rajkumar', `select 1 from public.staff_rights`)).length >= 4);
ok('only People switch them', /not_allowed/.test(await err('Anjali', `select public.staff_set_right($1, 'leads.watch', false)`, [who.Anjali.staff])));
ok('a role right is not switched for one person: unknown_right', /unknown_right/.test(await err('Shravan', `select public.staff_set_right($1, 'leads.all', true)`, [who.Aryan.staff])));
ok('and a role cannot hold a person right: unknown_right', /unknown_right/.test(await asFails('Shravan', `select public.role_save(null, 'Watchers', array['leads.watch'])`)));
ok('someone who is not staff: not_staff', /not_staff/.test(await err('Shravan', `select public.staff_set_right($1, 'tasks.watch', true)`, [randomUUID()])));
ok('the owner role keeps each of the five: owner_keeps_rights', /owner_keeps_rights/.test(await asFails('Shravan', `select public.role_save($1, 'Owner', $2)`,
  [await roleOf('owner'), (await rightsOf('owner')).filter(r => r !== 'money.all')])) && (await rightsOf('owner')).includes('money.all'));

console.log('\nBuild 14: who sees a lead: full, watch, site (4.1)');
const UL = await Lx('Unassigned Lead', '9811170002', null, null, {}, who.Anjali.staff);
const aryanSees = async (lead) => [await seen('Aryan', 'leads', lead.id),
  (await asAll('Aryan', `select 1 from public.lead_list where id = $1`, [lead.id])).length > 0,
  (await asAll('Aryan', `select 1 from public.timeline where lead_id = $1`, [lead.id])).length > 0,
  (await asAll('Aryan', `select 1 from public.tasks where lead_id = $1`, [lead.id])).length > 0];
ok('an unassigned lead is the telecaller\'s: no executive sees it in leads, the list, timeline or tasks',
  UL.owner_id === null && (await aryanSees(UL)).every(v => v === false) && await accessOf('Anjali', UL) === 'full');
await asOne('Anjali', `select * from public.lead_assign($1, $2)`, [UL.id, who.Aryan.staff]);
ok('once given to him he sees it in all four, and Anjali watches it', (await aryanSees(UL)).every(v => v === true) && await accessOf('Anjali', UL) === 'watch');
const WL = await Lx('Watched Lead', '9811170001', 'Gaurav');
// Build 15 (4.1): Every lead is the CEO's; the Operations manager has no access to leads
ok('the owner and Every lead work it (full); Anjali watches it; another executive and the Operations manager have nothing', await accessOf('Gaurav', WL) === 'full'
  && await accessOf('Shravan', WL) === 'full' && await accessOf('Anjali', WL) === 'watch' && await accessOf('Aryan', WL) === null
  && await accessOf('Mukesh', WL) === null);
ok('a watcher reads the lead, its tasks, timeline and enquiry; the list says watch', await seen('Anjali', 'leads', WL.id)
  && (await asAll('Anjali', `select 1 from public.tasks where lead_id = $1`, [WL.id])).length === 1
  && (await asAll('Anjali', `select 1 from public.timeline where lead_id = $1`, [WL.id])).length >= 1
  && (await asAll('Anjali', `select 1 from public.enquiries where lead_id = $1`, [WL.id])).length === 1
  && (await asOne('Anjali', `select access from public.lead_list where id = $1`, [WL.id])).access === 'watch');
const wlFirst = await openTask(WL, 'first_call');
ok('but a watcher changes nothing on it', /not_allowed/.test(await err('Anjali', `select public.lead_log($1, 'note', null, 'Hello')`, [WL.id]))
  && /not_allowed/.test(await err('Anjali', `select public.lead_update($1, '{"area": "Bodla"}')`, [WL.id]))
  && /not_allowed/.test(await err('Anjali', `select public.lead_mark_lost($1, 'Price')`, [WL.id]))
  && /not_allowed/.test(await err('Anjali', `select public.lead_set_bill($1, null)`, [WL.id]))
  && /not_allowed/.test(await err('Anjali', `select public.task_move($1, now() + interval '1 day', 'Customer asked')`, [wlFirst.id]))
  && /not_allowed/.test(await err('Anjali', `select public.lead_next_proposal($1)`, [WL.id]))
  && /not_allowed/.test(await err('Anjali', `select public.survey_book($1, $2::date, 'evening', null, $3)`, [WL.id, await dayIST(2), who.Gaurav.staff])));
await asOne('Shravan', `select public.staff_set_right($1, 'leads.watch', false)`, [who.Anjali.staff]);
ok('Watch the leads switched off: the lead and its lines are gone from her view; her task watch still shows the task',
  !(await seen('Anjali', 'leads', WL.id)) && (await asAll('Anjali', `select 1 from public.lead_list where id = $1`, [WL.id])).length === 0
  && (await asAll('Anjali', `select 1 from public.timeline where lead_id = $1`, [WL.id])).length === 0
  && (await asAll('Anjali', `select 1 from public.tasks where lead_id = $1`, [WL.id])).length === 1);
await asOne('Shravan', `select public.staff_set_right($1, 'leads.watch', true)`, [who.Anjali.staff]);
ok('on again; each switch is in the activity log', await seen('Anjali', 'leads', WL.id)
  && (await one(`select count(*)::int as n from public.activity_log where action = 'staff.right' and ref_id = $1`, [who.Anjali.staff])).n === 2);
const remind = await asOne('Anjali', `select * from public.lead_remind($1, 'Please call her before noon')`, [WL.id]);
ok('a watcher reminds whoever has the next action: a reminder line and a push to Gaurav', remind.kind === 'reminder'
  && remind.summary === 'Reminder from Anjali to Gaurav' && remind.note === 'Please call her before noon'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'reminder' and ref_table = 'leads' and ref_id = $2`, [who.Gaurav.staff, WL.id])).length === 1);
ok('once an hour per person and lead: reminded_recently', /reminded_recently/.test(await err('Anjali', `select public.lead_remind($1)`, [WL.id]))
  && (await one(`select kind from private.lead_remind($1, now() + interval '61 minutes', $2)`, [who.Anjali.staff, WL.id])).kind === 'reminder');
ok('someone who does not see the lead cannot remind', /not_allowed/.test(await err('Aryan', `select public.lead_remind($1)`, [WL.id])));
const jobTask = await one(`select t.id, t.job_id from public.tasks t where t.job_id is not null and t.status = 'open' and t.owner_id = $1 limit 1`, [who.Aryan.staff]);
ok('Watch the tasks: Anjali sees a job task of Aryan\'s, not its job', jobTask && (await asAll('Anjali', `select 1 from public.tasks where id = $1`, [jobTask.id])).length === 1
  && !(await seen('Anjali', 'jobs', jobTask.job_id)), JSON.stringify(jobTask));
await asOne('Shravan', `select public.staff_set_right($1, 'tasks.watch', false)`, [who.Anjali.staff]);
ok('switched off: neither the task nor Aryan\'s day', (await asAll('Anjali', `select 1 from public.tasks where id = $1`, [jobTask.id])).length === 0
  && /not_allowed/.test(await err('Anjali', `select * from public.my_day($1)`, [who.Aryan.staff])));
await asOne('Shravan', `select public.staff_set_right($1, 'tasks.watch', true)`, [who.Anjali.staff]);
const aryanDayAsAnjali = await asAll('Anjali', `select * from public.my_day($1)`, [who.Aryan.staff]);
ok('on again: Aryan\'s day, where his job tasks do not open for her', aryanDayAsAnjali.length > 0
  && aryanDayAsAnjali.filter(r => r.source === 'job').every(r => r.can_open === false && r.action === null)
  && aryanDayAsAnjali.some(r => r.source === 'job'), JSON.stringify(aryanDayAsAnjali.filter(r => r.source === 'job').slice(0, 2)));
ok('the tasks watch covers those who work leads only; Every lead opens anyone\'s day', /not_allowed/.test(await err('Anjali', `select * from public.my_day($1)`, [who.Rajkumar.staff]))
  && (await asAll('Shravan', `select * from public.my_day($1)`, [who.Rajkumar.staff])).length >= 0);

console.log('\nBuild 14: one way to log what happened (lead_log)');
const LG = await Lx('Log Lead', '9811170201', 'Aryan');
const lgFirst = await openTask(LG, 'first_call');
ok('a call needs its result; an unknown kind is refused', /result_required/.test(await err('Aryan', `select public.lead_log($1, 'call')`, [LG.id]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'sms', null, 'x')`, [LG.id])));
const lg1 = await asOne('Aryan', `select * from public.lead_log($1, 'call', 'no_answer', null, '{}', '{}', $2::jsonb, $3)`,
  [LG.id, JSON.stringify({ type: 'call', at: await one(`select (now() + interval '2 hours')::text as t`).then(r => r.t), proposed: true }), lgFirst.id]);
const lgNext = await openTask(LG, 'follow_up');
ok('a call by hand: the line, unverified; the task it answers is done; the next call takes the cadence\'s step', lg1.kind === 'call'
  && lg1.summary === 'Call by Aryan: No answer' && lg1.verified === false && lg1.ref_id === lgFirst.id
  && (await one(`select status, outcome from public.tasks where id = $1`, [lgFirst.id])).outcome === 'No answer'
  && lgNext.owner_id === who.Aryan.staff && lgNext.cadence === 'speed_to_lead' && lgNext.cadence_step === 2 && lgNext.cadence_of === 6 && lgNext.action === 'call',
  JSON.stringify([lg1.summary, lgNext]));
const inDay = async (n = 1) => (await one(`select (now() + make_interval(days => $1))::text as t`, [n])).t;
ok('a changed proposal needs a reason', /reason_required/.test(await err('Aryan', `select public.lead_log($1, 'whatsapp_call', 'talked', null, '{}', '{}', $2::jsonb)`,
  [LG.id, JSON.stringify({ type: 'whatsapp', at: await inDay(1), proposed: false })])));
const lg2 = await asOne('Aryan', `select * from public.lead_log($1, 'whatsapp_call', 'talked', 'Prefers WhatsApp', '{}', $2::jsonb, $3::jsonb)`,
  [LG.id, JSON.stringify({ answers: { worry: 'The roof leaks in the rains', monthly_bill: 4200 } }),
   JSON.stringify({ type: 'whatsapp', at: await inDay(1), proposed: false, reason: 'She asked for a WhatsApp' })]);
const lgRow = await one(`select stage, worry, monthly_bill::int as bill from public.leads where id = $1`, [LG.id]);
ok('a WhatsApp call: never verified, Connected makes the lead Contacted, a WhatsApp task is next', lg2.summary === 'WhatsApp call by Aryan: Connected'
  && lg2.verified === false && lgRow.stage === 'contacted'
  && (await openTask(LG, 'whatsapp'))?.title === 'WhatsApp Log Lead' && (await openTask(LG, 'whatsapp')).reason === 'She asked for a WhatsApp');
ok('the answers on the call fill the lead, with one details line; the worry shows on the list', lgRow.worry === 'The roof leaks in the rains' && lgRow.bill === 4200
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'details' order by id desc limit 1`, [LG.id])).summary === 'Details from the call by Aryan: monthly bill, worry'
  && (await asOne('Aryan', `select worry from public.lead_list where id = $1`, [LG.id])).worry === 'The roof leaks in the rains');
const lg3 = await asOne('Aryan', `select * from public.lead_log($1, 'whatsapp', null, 'Sent the bill', '{}', '{"from": "customer", "received": ["bill_photo"]}')`, [LG.id]);
const lg4 = await asOne('Aryan', `select * from public.lead_log($1, 'whatsapp', null, null, '{}', '{"sent": ["brochure", "bill_ask"]}')`, [LG.id]);
ok('a WhatsApp chat: from the customer, or what was sent, kept in the line', lg3.kind === 'whatsapp' && lg3.summary === 'WhatsApp from Log Lead, logged by Aryan'
  && lg3.detail.from === 'customer' && lg3.detail.received[0] === 'bill_photo' && lg4.summary === 'WhatsApp by Aryan: sent the brochure, the bill ask'
  && /note_required/.test(await err('Aryan', `select public.lead_log($1, 'whatsapp')`, [LG.id])), JSON.stringify([lg3.summary, lg4.summary]));
const lg5 = await asOne('Aryan', `select * from public.lead_log($1, 'site_visit', null, 'Saw the roof', '{}', $2::jsonb)`,
  [LG.id, JSON.stringify({ met: 'Owner and his son', met_by: who.Aryan.staff })]);
ok('a site visit with who was met and by whom', lg5.kind === 'visit' && lg5.summary === 'Site visit by Aryan: met Owner and his son'
  && lg5.detail.met === 'Owner and his son' && lg5.detail.met_by === who.Aryan.staff);
const twoDaysAgo = (await one(`select (now() - interval '2 days')::text as t`)).t;
const lg6 = await asOne('Aryan', `select * from public.lead_log($1, 'office_visit', null, 'Came with the bill', '{}', $2::jsonb)`,
  [LG.id, JSON.stringify({ met: 'Mr. Kumar', at: twoDaysAgo })]);
ok('an office visit logged later sits where it happened (up to 7 days back)', lg6.kind === 'office_visit' && lg6.summary === 'Office visit: Mr. Kumar came, logged by Aryan'
  && (await one(`select at = $2::timestamptz as v from public.timeline where id = $1`, [lg6.id, twoDaysAgo])).v && lg6.detail.at !== undefined
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', jsonb_build_object('at', now() - interval '8 days'))`, [LG.id]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', jsonb_build_object('at', now() + interval '1 hour'))`, [LG.id])));
const lg7 = await asOne('Aryan', `select * from public.lead_log($1, 'note', null, null, array['worry_answered'])`, [LG.id]);
ok('a note with only a tag, as Answered the worry', lg7.kind === 'note' && lg7.summary === 'Note by Aryan' && lg7.tags[0] === 'worry_answered');
await asOne('Aryan', `select * from public.lead_log($1, 'note', null, 'Wants the price', '{}', '{}', $2::jsonb)`, [LG.id, JSON.stringify({ type: 'quote', at: await inDay(1), proposed: true })]);
await asOne('Aryan', `select * from public.lead_log($1, 'note', null, 'Asked again for the price', '{}', '{}', $2::jsonb)`, [LG.id, JSON.stringify({ type: 'quote', at: await inDay(2), proposed: true })]);
await asOne('Aryan', `select * from public.lead_log($1, 'note', null, 'Will come to the office', '{}', '{}', $2::jsonb)`, [LG.id, JSON.stringify({ type: 'office_meeting', at: await inDay(3), proposed: true })]);
ok('the next action as a quote (the one quote task is reused) or an office meeting', (await all(`select 1 from public.tasks where lead_id = $1 and kind = 'quote' and status = 'open'`, [LG.id])).length === 1
  && (await openTask(LG, 'meeting'))?.title === 'Office meeting: Log Lead' && (await openTask(LG, 'meeting')).action === 'office_meeting');
ok('a visit is booked first with survey_book: use_its_action', /use_its_action/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', $2::jsonb)`,
  [LG.id, JSON.stringify({ type: 'site_visit', at: await inDay(1), proposed: true })])));
ok('what the app sends is checked: a time, a person, a Nurture date', /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', '{"type": "call", "at": "next week", "proposed": true}')`, [LG.id]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', '{"type": "call", "at": "infinity", "proposed": true}')`, [LG.id]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'site_visit', null, 'x', '{}', '{"met_by": "Aryan"}')`, [LG.id]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', $2::jsonb)`, [LG.id, JSON.stringify({ type: 'call', at: await inDay(1), proposed: true, owner: 'Gaurav' })]))
  && /date_required/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', '{"close": "nurture", "reason": "Later"}')`, [LG.id]))
  && /reason_required/.test(await err('Aryan', `select public.lead_log($1, 'note', null, 'x', '{}', '{}', '{"close": "lost"}')`, [LG.id])));
const LG2 = await Lx('Rented Lead', '9811170202', 'Aryan');
ok('an open lead is left with an open task: next_step_required', /next_step_required/.test(await err('Aryan', `select public.lead_log($1, 'call', 'no_answer', null, '{}', '{}', null, $2)`,
  [LG2.id, (await openTask(LG2, 'first_call')).id])) && (await openTask(LG2, 'first_call')) !== undefined);
const lgDq = await asOne('Aryan', `select * from public.lead_log($1, 'call', 'talked', 'Lives on rent', '{}', '{}', '{"close": "disqualified", "reason": "Rented house"}', $2)`,
  [LG2.id, (await openTask(LG2, 'first_call')).id]);
ok('closed as Disqualified, in the glossary\'s word', lgDq.kind === 'call' && (await one(`select status, close_reason from public.leads where id = $1`, [LG2.id])).status === 'not_a_fit'
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'status' order by id desc limit 1`, [LG2.id])).summary === 'Disqualified: Rented house');
const LG3 = await Lx('Price Lead', '9811170203', 'Aryan');
await asOne('Aryan', `select * from public.lead_log($1, 'call', 'talked', null, '{}', '{}', '{"close": "lost", "reason": "Price", "note": "Went with a cheaper vendor"}', $2)`,
  [LG3.id, (await openTask(LG3, 'first_call')).id]);
const LG4 = await Lx('Wedding Lead', '9811170204', 'Aryan');
await asOne('Aryan', `select * from public.lead_log($1, 'call', 'talked', null, '{}', '{}', $2::jsonb, $3)`,
  [LG4.id, JSON.stringify({ close: 'nurture', until: await dayIST(20), reason: 'After the wedding' }), (await openTask(LG4, 'first_call')).id]);
ok('closed as Lost with the reason, or Nurture with its WhatsApp and call', (await one(`select status, close_reason from public.leads where id = $1`, [LG3.id])).close_reason === 'Price'
  && (await one(`select status from public.leads where id = $1`, [LG4.id])).status === 'later'
  && (await all(`select kind from public.tasks where lead_id = $1 and status = 'open' and cadence = 'nurture' order by due_at`, [LG4.id])).map(r => r.kind).join(',') === 'whatsapp,call_back');
ok('a closed lead takes no next action, but a call on it is kept', /lead_closed/.test(await err('Aryan', `select public.lead_log($1, 'call', 'talked', null, '{}', '{}', $2::jsonb)`,
  [LG3.id, JSON.stringify({ type: 'call', at: await inDay(1), proposed: true })]))
  && (await asOne('Aryan', `select * from public.lead_log($1, 'call', 'talked', 'Still with the other vendor')`, [LG3.id])).kind === 'call');

console.log('\nBuild 14: the cadences propose the next action (lead_next_proposal)');
const S1 = await Lx('Speed One', '9811170101', 'Aryan', IST('2026-11-23', '10:00'));
const s1First = await openTask(S1, 'first_call');
ok('a new lead\'s first call is step 1 of speed to lead', s1First.cadence === 'speed_to_lead' && s1First.cadence_step === 1 && s1First.cadence_of === 6
  && await istOf(s1First.due_at) === '2026-11-23 10:05:00');
const sp1 = await propose('Aryan', S1, IST('2026-11-23', '10:06'), 'no_answer', s1First.id);
ok('no answer: try 2 an hour after it came in, kept an hour after this attempt', sp1.type === 'call' && sp1.cadence === 'speed_to_lead' && sp1.step === 2 && sp1.of === 6
  && await istOf(sp1.at) === '2026-11-23 11:06:00' && sp1.owner === who.Aryan.staff && sp1.owner_name === 'Aryan'
  && sp1.label === 'First contact, try 2 of 6' && sp1.why === 'No answer: next try in 1 hour, in office hours', JSON.stringify(sp1));
await logAt('Aryan', S1, IST('2026-11-23', '10:06'), 'call', 'no_answer', { task: s1First.id, next: { type: 'call', at: sp1.at, proposed: true } });
const s1Two = await openTask(S1, 'follow_up');
const sp2 = await propose('Aryan', S1, IST('2026-11-23', '11:10'), 'no_answer', s1Two.id);
ok('then 3 hours after it came in', s1Two.cadence_step === 2 && sp2.step === 3 && await istOf(sp2.at) === '2026-11-23 13:00:00'
  && sp2.why === 'No answer: next try today at 1:00 pm, in office hours', JSON.stringify(sp2));
await logAt('Aryan', S1, IST('2026-11-23', '11:10'), 'call', 'no_answer', { task: s1Two.id, next: { type: 'call', at: sp2.at, proposed: true } });
const sp3 = await propose('Aryan', S1, IST('2026-11-23', '13:05'), 'busy', (await openTask(S1, 'follow_up')).id);
ok('then on day 1, at another time of day than the last try', sp3.step === 4 && await istOf(sp3.at) === '2026-11-24 16:00:00'
  && sp3.label === 'First contact, try 4 of 6' && sp3.why === 'Busy: next try tomorrow at 4:00 pm, in office hours', JSON.stringify(sp3));
const S2 = await Lx('Speed Two', '9811170102', 'Aryan', IST('2026-11-23', '10:00'));
const s2Calls = await syncAt('Aryan', IST('2026-11-23', '11:16'), [
  { device_id: 's2-1', phone: '9811170102', direction: 'outgoing', started_at: IST('2026-11-23', '10:10'), seconds: 0, from_arka: false },
  { device_id: 's2-2', phone: '9811170102', direction: 'outgoing', started_at: IST('2026-11-23', '10:40'), seconds: 0, from_arka: false },
  { device_id: 's2-3', phone: '9811170102', direction: 'outgoing', started_at: IST('2026-11-23', '11:15'), seconds: 5, from_arka: false }]);
ok('three tries from the dialpad: each a folded line, counted on the call task', s2Calls.every(c => c.status === 'try')
  && (await openTask(S2, 'first_call')).tries === 3
  && (await all(`select 1 from public.timeline where lead_id = $1 and kind = 'call' and detail->>'try' = 'true'`, [S2.id])).length === 3);
const sp4 = await propose('Aryan', S2, IST('2026-11-23', '11:20'), 'no_answer', (await openTask(S2, 'first_call')).id);
ok('three attempts a day: the next try waits for tomorrow', sp4.step === 2 && await istOf(sp4.at) === '2026-11-24 11:00:00'
  && sp4.why === 'No answer: next try tomorrow at 11:00 am, in office hours', JSON.stringify(sp4));
const S3 = await Lx('Speed Three', '9811170103', 'Aryan', IST('2026-11-23', '18:30'));
const sp5 = await propose('Aryan', S3, IST('2026-11-23', '18:40'), 'no_answer', (await openTask(S3, 'first_call')).id);
const S4 = await Lx('Speed Four', '9811170104', 'Aryan', IST('2026-11-28', '18:30'));
const sp6 = await propose('Aryan', S4, IST('2026-11-28', '18:40'), 'no_answer', (await openTask(S4, 'first_call')).id);
ok('office hours: after 7 pm it is the next morning; Saturday evening is Monday (Sunday is off)', await istOf(sp5.at) === '2026-11-24 10:00:00'
  && await istOf(sp6.at) === '2026-11-30 10:00:00' && sp6.why === 'No answer: next try on Mon 30 Nov at 10:00 am, in office hours', JSON.stringify([sp5, sp6]));
const S5 = await Lx('Speed Five', '9811170105', 'Aryan', IST('2026-11-23', '10:00'));
await db.query(`update public.tasks set cadence_step = 6 where lead_id = $1 and kind = 'first_call'`, [S5.id]);
const sp7 = await propose('Aryan', S5, IST('2026-11-23', '10:30'), 'no_answer', (await openTask(S5, 'first_call')).id);
ok('six tries with no answer: Nurture for 30 days', sp7.close === 'nurture' && sp7.until === '2026-12-23' && sp7.why === 'Not reached in 6 tries: try again on Wed 23 Dec', JSON.stringify(sp7));
await logAt('Aryan', S5, IST('2026-11-23', '10:30'), 'call', 'no_answer', { task: (await openTask(S5, 'first_call')).id, next: { close: 'nurture', until: sp7.until, reason: 'Not reached in 6 tries' } });
const s5Again = await one(`select * from private.lead_open_again($1, $2, $3, 'Filled the website form again', 'website')`, [who.Anjali.staff, IST('2026-11-24', '10:00'), S5.id]);
await db.query(`update public.tasks set cadence_step = 6 where lead_id = $1 and kind = 'first_call' and status = 'open'`, [S5.id]);
const sp8 = await propose('Anjali', S5, IST('2026-11-24', '10:30'), 'no_answer', (await openTask(S5, 'first_call')).id);
ok('a second round with no answer: Lost, not reachable', s5Again.status === 'open' && s5Again.owner_id === null && sp8.close === 'lost'
  && sp8.why === 'Not reachable: no answer in 6 tries, 2 rounds', JSON.stringify(sp8));
const Q1 = await Lx('Qualify One', '9811170106', 'Aryan', IST('2026-11-23', '10:00'));
await logAt('Aryan', Q1, IST('2026-11-23', '10:10'), 'call', 'talked', { task: (await openTask(Q1, 'first_call')).id,
  next: { type: 'call', at: IST('2026-11-25', '11:00'), proposed: false, reason: 'She asked for Wednesday' } });
const pq0 = await propose('Aryan', Q1, IST('2026-11-23', '10:12'), 'talked');
const pq1 = await propose('Aryan', Q1, IST('2026-11-25', '11:05'), 'no_answer', (await openTask(Q1, 'follow_up')).id);
ok('Contacted: Connected proposes the visit; no answer takes the qualifying calls (day 2, 5, 10)', pq0.type === 'site_visit' && pq0.label === 'Book the site visit'
  && pq1.cadence === 'qualification' && pq1.step === 2 && pq1.of === 3 && await istOf(pq1.at) === '2026-11-28 11:00:00'
  && pq1.label === 'Qualifying call 2 of 3' && pq1.why === 'No answer: next try on Sat 28 Nov at 11:00 am, in office hours', JSON.stringify([pq0, pq1]));
await db.query(`update public.tasks set cadence = 'qualification', cadence_step = 3, cadence_of = 3 where lead_id = $1 and status = 'open'`, [Q1.id]);
const pq2 = await propose('Aryan', Q1, IST('2026-11-25', '11:05'), 'no_answer', (await openTask(Q1, 'follow_up')).id);
ok('three qualifying calls unanswered: Nurture', pq2.close === 'nurture' && pq2.until === '2026-12-25', JSON.stringify(pq2));
const V1 = await Lx('Visit One', '9811170107', 'Aryan', IST('2026-11-23', '10:00'));
await one(`select private.survey_book($1, $2, $3, '2026-11-24', 'morning', '11:30', $1)`, [who.Aryan.staff, IST('2026-11-23', '10:20'), V1.id]);
const v1Call = await openTask(V1, 'call_before_visit');
const pv1 = await propose('Aryan', V1, IST('2026-11-24', '10:31'), 'no_answer', v1Call.id);
await db.query(`update public.tasks set cadence_step = 2 where id = $1`, [v1Call.id]);
const pv2 = await propose('Aryan', V1, IST('2026-11-24', '10:42'), 'no_answer', v1Call.id);
const pv3 = await propose('Aryan', V1, IST('2026-11-24', '10:42'), 'talked', v1Call.id);
ok('the visit confirmation: the call before it is step 1; no answer, once more in 10 minutes; then the visit as booked',
  v1Call.cadence === 'visit_confirmation' && v1Call.cadence_step === 1 && pv1.step === 2 && pv1.of === 2 && await istOf(pv1.at) === '2026-11-24 10:41:00'
  && pv1.label === 'Confirm the visit, try 2 of 2' && pv1.why === 'No answer: next try in 10 minutes, before the visit in 59 minutes'
  && pv2.type === 'site_visit' && pv2.why === 'No answer before the visit: go as booked, the visit outcome takes over'
  && pv3.type === 'site_visit' && pv3.why === 'Connected: the visit in 48 minutes goes ahead', JSON.stringify([pv1, pv2, pv3]));
const sdLead = await one(`select l.id from public.leads l where l.stage = 'survey_done' and l.status = 'open' and l.owner_id = $1
  and exists (select 1 from public.tasks t where t.lead_id = l.id and t.kind = 'quote' and t.status = 'open') limit 1`, [who.Aryan.staff]);
const psd = await asOne('Aryan', `select public.lead_next_proposal($1) as p`, [sdLead.id]);
ok('Survey done: the quote task is next', psd.p.type === 'quote' && psd.p.label === 'Make the quote', JSON.stringify(psd.p));
const P1 = await Lx('Proposal One', '9811170108', 'Aryan', IST('2026-11-23', '10:00'));
const qP1 = await one(`select * from private.quote_add($1, $2, $3, null, '{"price": 200000, "system_kw": 3.24, "quote_no": "R-201"}')`, [who.Aryan.staff, IST('2026-11-23', '15:00'), P1.id]);
const p1fu = await openTask(P1, 'follow_up');
ok('a sent quote holds 15 days, and its follow-ups start: step 1 of 4 on day 1 at 11 am, in place of the first call',
  (await one(`select valid_until::text as v from public.quotes where id = $1`, [qP1.id])).v === '2026-12-08'
  && p1fu.cadence === 'proposal' && p1fu.cadence_step === 1 && p1fu.cadence_of === 4 && await istOf(p1fu.due_at) === '2026-11-24 11:00:00'
  && !(await openTask(P1, 'first_call')), JSON.stringify(p1fu));
const pp1 = await propose('Aryan', P1, IST('2026-11-24', '11:05'), 'no_answer', p1fu.id);
ok('no answer: follow-up 2 of 4 on day 3', pp1.cadence === 'proposal' && pp1.step === 2 && await istOf(pp1.at) === '2026-11-26 11:00:00'
  && pp1.label === 'Follow-up 2 of 4 after the quote' && pp1.why === 'No answer: next try on Thu 26 Nov at 11:00 am, in office hours', JSON.stringify(pp1));
await one(`select private.lead_update($1, $2, $3, '{"decides_by": "2026-12-01"}')`, [who.Aryan.staff, IST('2026-11-24', '11:00'), P1.id]);
const pp2 = await propose('Aryan', P1, IST('2026-11-24', '11:05'), 'talked', p1fu.id);
ok('Connected, and she decides by Tuesday: the follow-up is on that day', pp2.step === 2 && await istOf(pp2.at) === '2026-12-01 11:00:00'
  && pp2.why === 'Decides by Tue 1 Dec: follow up that day', JSON.stringify(pp2));
await db.query(`update public.tasks set cadence_step = 3 where id = $1`, [p1fu.id]);
const pp3 = await propose('Aryan', P1, IST('2026-11-24', '11:05'), 'no_answer', p1fu.id);
await db.query(`update public.tasks set cadence_step = 4 where id = $1`, [p1fu.id]);
const pp4 = await propose('Aryan', P1, IST('2026-11-24', '11:05'), 'no_answer', p1fu.id);
const pp5 = await propose('Aryan', P1, IST('2026-12-09', '11:00'), 'no_answer', p1fu.id);
ok('the last follow-up on day 15, the quote\'s last day; then a re-quote; once it has expired, a re-quote now',
  pp3.step === 4 && await istOf(pp3.at) === '2026-12-08 11:00:00' && pp4.type === 'quote' && pp4.label === 'Re-quote'
  && await istOf(pp4.at) === '2026-12-09 11:00:00' && pp4.why === 'Follow-ups done; R-201 holds until Tue 8 Dec: re-quote after it'
  && pp5.type === 'quote' && pp5.why === 'R-201 expired on Tue 8 Dec: re-quote', JSON.stringify([pp3, pp4, pp5]));
const N1 = await Lx('Nurture One', '9811170109', 'Aryan', IST('2026-11-23', '10:00'));
await one(`select private.lead_mark_later($1, $2, $3, '2026-12-10', 'After the wedding')`, [who.Aryan.staff, IST('2026-11-23', '10:30'), N1.id]);
const pn1 = await propose('Aryan', N1, IST('2026-11-23', '10:35'));
const n1Wa = await openTask(N1, 'whatsapp');
const pn2 = await propose('Aryan', N1, IST('2026-12-08', '11:05'), null, n1Wa.id);
const pn3 = await propose('Aryan', N1, IST('2026-12-10', '11:05'), 'no_answer', (await openTask(N1, 'call_back')).id);
ok('Nurture: a WhatsApp 2 days before the date, then the call on it; no answer on the date goes back to the stage\'s cadence',
  pn1.type === 'whatsapp' && pn1.cadence === 'nurture' && pn1.step === 1 && await istOf(pn1.at) === '2026-12-08 11:00:00' && pn1.label === 'Nurture: WhatsApp 1 of 2'
  && pn2.type === 'call' && pn2.step === 2 && await istOf(pn2.at) === '2026-12-10 11:00:00' && pn2.label === 'Nurture: call 2 of 2'
  && pn2.why === 'The Nurture call on Thu 10 Dec at 11:00 am, in office hours' && pn3.cadence === 'speed_to_lead', JSON.stringify([pn1, pn2, pn3]));
await db.query(`update public.settings set value = jsonb_set(value, '{office_end}', '"22:00"') where key = 'attendance'`);
const quiet = await one(`select (private.contact_time($1, $2::timestamptz, $3::timestamptz, 'whatsapp') at time zone 'Asia/Kolkata')::text as w,
  (private.contact_time($1, $2::timestamptz, $3::timestamptz, 'call', false) at time zone 'Asia/Kolkata')::text as c`, [N1.id, IST('2026-11-24', '21:30'), IST('2026-11-24', '21:00')]);
await db.query(`update public.settings set value = jsonb_set(value, '{office_end}', '"19:00"') where key = 'attendance'`);
ok('no WhatsApp in the quiet hours (with an office day to 10 pm): 9:30 pm waits for the morning, a call does not', quiet.w === '2026-11-25 10:00:00'
  && quiet.c === '2026-11-24 21:30:00', JSON.stringify(quiet));
ok('a result the outcome sheet does not have is refused; a closed lead has no proposal', /invalid_value/.test(await err('Aryan', `select public.lead_next_proposal($1, 'maybe')`, [LG.id]))
  && /lead_closed/.test(await err('Aryan', `select public.lead_next_proposal($1)`, [LG3.id])));

console.log('\nBuild 14: calls from the phone\'s call log (calls_sync), never recorded');
const CS1 = await Lx('Call Lead One', '9811170301', 'Aryan', IST('2026-11-25', '10:00'));
const CS2 = await Lx('Call Lead Two', '9811170302', 'Gaurav', IST('2026-11-25', '10:00'));
const cs1First = await openTask(CS1, 'first_call');
const sync1 = [
  { device_id: 'cs-a', phone: '+91 98111 70301', direction: 'outgoing', started_at: IST('2026-11-25', '10:30'), seconds: 45, sim: 'SIM 1', from_arka: true, lead_id: CS1.id, task_id: cs1First.id },
  { device_id: 'cs-b', phone: '9811170301', direction: 'outgoing', started_at: IST('2026-11-25', '10:36'), seconds: 30, from_arka: false },
  { device_id: 'cs-c', phone: '9811170302', direction: 'incoming', started_at: IST('2026-11-25', '10:40'), seconds: 60 },
  { device_id: 'cs-d', phone: '9999912345', direction: 'incoming', started_at: IST('2026-11-25', '10:41'), seconds: 60 }];
const cr1 = await syncAt('Aryan', IST('2026-11-25', '11:00'), sync1);
const recA = await one(`select * from public.call_records where staff_id = $1 and device_id = 'cs-a'`, [who.Aryan.staff]);
ok('a conversation at or over the talk line waits for its outcome; a redial within 15 minutes joins it', cr1.map(c => c.status).join(',') === 'to_log,grouped,ignored,ignored'
  && cr1[0].call_id === recA.id && cr1[0].lead_name === 'Call Lead One' && recA.phone === '9811170301' && recA.source === 'arka' && recA.task_id === cs1First.id
  && (await one(`select conversation_id from public.call_records where device_id = 'cs-b'`)).conversation_id === recA.id, JSON.stringify(cr1));
ok('numbers of leads he does not see, and other numbers, are never stored', (await one(`select count(*)::int as n from public.call_records where device_id in ('cs-c', 'cs-d')`)).n === 0);
ok('the same entries again add nothing', (await syncAt('Aryan', IST('2026-11-25', '11:01'), sync1.slice(0, 2))).map(c => c.call_id).join() === cr1.slice(0, 2).map(c => c.call_id).join()
  && (await one(`select count(*)::int as n from public.call_records where lead_id = $1`, [CS1.id])).n === 2);
ok('call records: yours, or a lead you see; never another executive\'s', (await asAll('Aryan', `select 1 from public.call_records where id = $1`, [recA.id])).length === 1
  && (await asAll('Anjali', `select 1 from public.call_records where id = $1`, [recA.id])).length === 1
  && (await asAll('Gaurav', `select 1 from public.call_records where id = $1`, [recA.id])).length === 0
  && /permission denied/.test(await err('Aryan', `insert into public.call_records (staff_id, phone, direction, started_at, source, device_id, status) values ($1, '9811170301', 'outgoing', now(), 'arka', 'x', 'to_log')`, [who.Aryan.staff])));
const toLog = await all(`select * from private.my_calls_to_log($1, $2)`, [who.Aryan.staff, IST('2026-11-25', '11:02')]);
ok('Calls to log: the conversation once, with its talk time and calls', toLog.length === 1 && toLog[0].call_id === recA.id && toLog[0].seconds === 75
  && toLog[0].calls === 2 && toLog[0].lead_name === 'Call Lead One', JSON.stringify(toLog));
const recB = await one(`select id from public.call_records where device_id = 'cs-b'`);
ok('another person\'s call cannot be logged: call_not_yours', /call_not_yours/.test(await err('Shravan', `select public.lead_log($1, 'call', 'talked', null, '{}', '{}', null, null, $2)`, [CS1.id, recA.id])));
const lc = await logAt('Aryan', CS1, IST('2026-11-25', '11:05'), 'call', 'talked', { call: recB.id, task: cs1First.id,
  next: { type: 'call', at: IST('2026-11-26', '11:00'), proposed: false, reason: 'Wants to talk to her husband first' } });
ok('logged from the call: verified, at the call\'s time, with its talk time; the conversation is logged',
  lc.verified === true && lc.summary === 'Call by Aryan: Connected' && await istOf(lc.at) === '2026-11-25 10:30:00' && lc.detail.call_id === recA.id
  && lc.detail.seconds === 75 && lc.detail.calls === 2 && lc.detail.direction === 'outgoing' && lc.detail.source === 'arka'
  && (await all(`select status, timeline_id from public.call_records where id = $1 or conversation_id = $1`, [recA.id])).every(c => c.status === 'logged' && Number(c.timeline_id) === Number(lc.id))
  && (await one(`select call_id from public.tasks where id = $1`, [cs1First.id])).call_id === recA.id, JSON.stringify(lc));
ok('logged once: call_logged', /call_logged/.test(await err('Aryan', `select public.lead_log($1, 'call', 'talked', null, '{}', '{}', null, null, $2)`, [CS1.id, recA.id])));
const cr2 = await syncAt('Aryan', IST('2026-11-25', '12:30'), [
  { device_id: 'cs-e', phone: '9811170301', direction: 'outgoing', started_at: IST('2026-11-25', '12:00'), seconds: 8, from_arka: false },
  { device_id: 'cs-f', phone: '9811170301', direction: 'outgoing', started_at: IST('2026-11-25', '12:20'), seconds: 0, from_arka: true }]);
const cs1Next = await openTask(CS1, 'follow_up');
ok('a short call from the dialpad is a try: one folded line, counted on his call task; a try from Arka waits for its outcome',
  cr2.map(c => c.status).join(',') === 'try,try' && cs1Next.tries === 1
  && (await one(`select summary, detail from public.timeline where lead_id = $1 and kind = 'call' and detail->>'try' = 'true'`, [CS1.id])).summary === 'Call by Aryan: under the talk line'
  && (await one(`select timeline_id from public.call_records where device_id = 'cs-f'`)).timeline_id === null, JSON.stringify(cr2));
const cr3 = await syncAt('Aryan', IST('2026-11-25', '13:00'), [{ device_id: 'cs-g', phone: '9811170301', direction: 'missed', started_at: IST('2026-11-25', '12:45'), seconds: 0 }]);
const missedLine = await one(`select * from public.timeline where lead_id = $1 and result = 'missed'`, [CS1.id]);
const cbTask = await openTask(CS1, 'call_back');
ok('a missed call: its own line, a call back due now for whoever has the next action, a missed_call push', cr3[0].status === 'missed'
  && missedLine.summary === 'Missed call from Call Lead One' && missedLine.verified === true && cbTask.owner_id === who.Aryan.staff
  && await istOf(cbTask.due_at) === '2026-11-25 13:00:00' && cbTask.reason === 'Missed call at 12:45 pm'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'missed_call' and ref_table = 'leads' and ref_id = $2`, [who.Aryan.staff, CS1.id])).length === 1,
  JSON.stringify([missedLine, cbTask]));
await syncAt('Aryan', IST('2026-11-25', '13:10'), [{ device_id: 'cs-h', phone: '9811170301', direction: 'rejected', started_at: IST('2026-11-25', '12:50'), seconds: 0 }]);
ok('another missed (or rejected) call: its line and push, never a second call back', (await all(`select 1 from public.timeline where lead_id = $1 and result = 'missed'`, [CS1.id])).length === 2
  && (await all(`select 1 from public.tasks where lead_id = $1 and kind = 'call_back' and status = 'open'`, [CS1.id])).length === 1
  && (await all(`select 1 from public.notifications where kind = 'missed_call' and ref_id = $1`, [CS1.id])).length === 2);
const cr4 = await syncAt('Aryan', IST('2026-11-25', '14:05'), [{ device_id: 'cs-i', phone: '9811120001', direction: 'incoming', started_at: IST('2026-11-25', '14:00'), seconds: 90 }]);
ok('a won customer\'s number: the call carries the job and the won lead', cr4[0].status === 'to_log' && cr4[0].lead_id === L1.id
  && (await one(`select job_id from public.call_records where device_id = 'cs-i'`)).job_id === J1.id, JSON.stringify(cr4));
ok('the input is checked: invalid_value', /invalid_value/.test(await err('Aryan', `select public.calls_sync('[{"phone": "9811170301"}]')`))
  && /invalid_value/.test(await err('Aryan', `select public.calls_sync('{}')`))
  && /invalid_value/.test(await err('Aryan', `select public.calls_sync('[{"device_id": "x", "direction": "outgoing", "started_at": "not a time"}]')`))
  && /invalid_value/.test(await err('Aryan', `select public.calls_sync('[{"device_id": "x", "direction": "outgoing", "started_at": "2026-11-25T10:00:00Z", "seconds": "long"}]')`)));
const phones = await asAll('Aryan', `select * from public.my_lead_phones()`);
const cs1Phone = phones.find(p => p.phone === '9811170301');
ok('the numbers his phone may match: his leads (with the caller card) and his customers; never another executive\'s', cs1Phone?.lead_id === CS1.id
  && cs1Phone.line === 'Contacted · with Aryan' && phones.some(p => p.phone === '9811120001' && p.job_id === J1.id && p.line.startsWith('Job ' + J1.job_no))
  && !phones.some(p => p.phone === '9811170302'), JSON.stringify([cs1Phone, phones.find(p => p.phone === '9811120001')]));
const settled = await one(`select private.calls_settle($1, $2) as n`, [who.Aryan.staff, IST('2026-11-25', '20:31')]);
const iLine = await one(`select t.* from public.timeline t join public.call_records c on c.timeline_id = t.id where c.device_id = 'cs-i'`);
ok('the day ends: a conversation with no outcome is unlogged, with its line "Spoke 2 min, no outcome given"', settled.n >= 2
  && (await one(`select status from public.call_records where device_id = 'cs-i'`)).status === 'unlogged'
  && iLine.summary === 'Spoke 2 min, no outcome given' && iLine.detail.unlogged === true && iLine.verified === true, JSON.stringify(iLine));
ok('and a try from Arka nobody logged gets its folded line, counted on his earliest call task (the call back)', (await one(`select t.summary, t.detail->>'source' as s
  from public.timeline t join public.call_records c on c.timeline_id = t.id where c.device_id = 'cs-f'`))?.s === 'arka'
  && (await one(`select tries from public.tasks where id = $1`, [cbTask.id])).tries === 1 && (await one(`select tries from public.tasks where id = $1`, [cs1Next.id])).tries === 1);
const unlogged = (await all(`select * from private.needs_attention($1, $2, $3) where kind = 'unlogged_calls'`, [CEO, who.Aryan.staff, IST('2026-11-25', '20:35')]));
ok('Needs attention: one row for Aryan with the count of today\'s calls with no outcome', unlogged.length === 1 && unlogged[0].detail.count === 1
  && unlogged[0].owner_id === who.Aryan.staff && unlogged[0].lead_id === null, JSON.stringify(unlogged));

console.log('\nBuild 14: Needs attention (the time limits in Settings, crm.sla)');
const NAT = IST('2026-11-26', '13:05');
const NA1 = await Lx('Late First', '9811170401', 'Gaurav', IST('2026-11-26', '10:00'));
const NA2 = await Lx('Late Follow', '9811170402', 'Gaurav', IST('2026-11-26', '10:00'));
await logAt('Gaurav', NA2, IST('2026-11-26', '10:20'), 'call', 'no_answer', { task: (await openTask(NA2, 'first_call')).id,
  next: { type: 'call', at: IST('2026-11-26', '10:30'), proposed: false, reason: 'Asked to call in 10 minutes' } });
await syncAt('Gaurav', IST('2026-11-26', '12:05'), [{ device_id: 'na-1', phone: '9811170402', direction: 'outgoing', started_at: IST('2026-11-26', '12:00'), seconds: 60 }]);
const NA3 = await Lx('No Executive', '9811170403', null, IST('2026-11-26', '09:30'), {}, who.Anjali.staff);
await one(`select private.survey_book($1, $2, $3, '2026-11-26', 'afternoon')`, [who.Anjali.staff, IST('2026-11-26', '10:00'), NA3.id]);
const NA4 = await Lx('Late Quote', '9811170404', 'Gaurav', IST('2026-11-26', '09:00'));
await one(`select private.quote_task($1, $2, $3, $1, $4)`, [who.Gaurav.staff, IST('2026-11-26', '09:10'), NA4.id, IST('2026-11-26', '12:00')]);
const NA5 = await Lx('No Next', '9811170405', 'Gaurav', IST('2026-11-26', '09:00'));
await db.query(`update public.tasks set status = 'cancelled', done_at = $2 where lead_id = $1`, [NA5.id, IST('2026-11-26', '09:30')]);
const naMine = async (viewer, staff = null) => (await all(`select * from private.needs_attention($1, $2, $3)`, [who[viewer].staff, staff, NAT]))
  .filter(r => [NA1.id, NA2.id, NA3.id, NA4.id, NA5.id].includes(r.lead_id));
const naAll = await naMine('Shravan');
const kindsFor = (rows, lead) => rows.filter(r => r.lead_id === lead.id).map(r => r.kind).sort().join(',');
ok('each limit: first call late, follow-up overdue, an outcome missing, a survey with no executive, no next action',
  kindsFor(naAll, NA1) === 'first_call_late' && kindsFor(naAll, NA2) === 'attempt_overdue,outcome_missing' && kindsFor(naAll, NA3) === 'first_call_late,survey_unassigned'
  && kindsFor(naAll, NA5) === 'no_next_action', JSON.stringify(naAll.map(r => [r.lead_name, r.kind])));
// Build 15 (note 27): a quote is late one working day after its time (crm.sla quote_late_minutes), not at once
const naQuoteNextDay = (await all(`select * from private.needs_attention($1, $2, $3)`, [who.Shravan.staff, null, IST('2026-11-27', '12:05')]))
  .filter(r => r.lead_id === NA4.id).map(r => r.kind);
ok('a quote is late one working day after its time, not at once', !kindsFor(naAll, NA4).includes('quote_late') && naQuoteNextDay.includes('quote_late'),
  JSON.stringify([kindsFor(naAll, NA4), naQuoteNextDay]));
const naOut = naAll.find(r => r.kind === 'outcome_missing');
ok('each row says whose it is, when it was due and how late', naOut.owner_id === who.Gaurav.staff && naOut.owner_name === 'Gaurav' && naOut.call_id !== null
  && naOut.late_minutes === 64 && naAll.find(r => r.kind === 'first_call_late').late_minutes === 180 && typeof naOut.detail.words === 'string', JSON.stringify(naOut));
ok('Every lead sees all; the watcher the sales team\'s and her own; an executive only his own', (await naMine('Anjali')).length === naAll.length
  && (await naMine('Aryan')).length === 0 && (await naMine('Anjali')).some(r => r.kind === 'survey_unassigned'));
ok('someone else\'s list: Every lead or the watcher (for those who work leads)', /not_allowed/.test(await err('Aryan', `select * from public.needs_attention($1)`, [who.Gaurav.staff]))
  && (await asAll('Anjali', `select * from public.needs_attention($1)`, [who.Gaurav.staff])).every(r => r.owner_id === who.Gaurav.staff));

console.log('\nBuild 14: the same number again (lead_find_by_phone, lead_add_enquiry, lead_reopen)');
const found = await asAll('Gaurav', `select * from public.lead_find_by_phone('+91 98111 20001')`);
ok('every lead with the number, even one he cannot open, with whose it is and its job', found.length === 1 && found[0].lead_id === L1.id
  && found[0].can_open === false && found[0].owner_name === 'Aryan' && found[0].status === 'won' && found[0].job_no === J1.job_no, JSON.stringify(found));
const FP = await Lx('Old Number', '9811170501', 'Gaurav');
await one(`select private.lead_mark_lost($1, now(), $2, 'Not interested')`, [who.Gaurav.staff, FP.id]);
const FP2 = await Lx('Old Number Again', '9811170501', 'Aryan');
const found2 = await asAll('Aryan', `select * from public.lead_find_by_phone('9811170501')`);
ok('newest first; a lost lead\'s number can come in again', found2.map(r => r.lead_id).join() === [FP2.id, FP.id].join() && found2[0].can_open && !found2[1].can_open);
ok('a number that is not a mobile number, or someone who does not add leads, is refused', /phone_invalid/.test(await err('Aryan', `select * from public.lead_find_by_phone('12345')`))
  && /not_allowed/.test(await err('Rajkumar', `select * from public.lead_find_by_phone('9811170501')`)));
const EQ = await Lx('Enquiry Lead', '9811170502', 'Gaurav');
await one(`select private.lead_log($1, now(), $2, 'call', 'no_answer', null, '{}', '{}', $3::jsonb, $4)`, [who.Gaurav.staff, EQ.id,
  JSON.stringify({ type: 'call', at: await inDay(2), proposed: true }), (await openTask(EQ, 'first_call')).id]);
const eq = await asOne('Anjali', `select * from public.lead_add_enquiry($1, 'whatsapp', '{"campaign": "Rooftop December"}', 'Asked again about the subsidy')`, [EQ.id]);
ok('a repeat enquiry joins its lead: the enquiry, a line, a call back for the next action\'s owner and an enquiry push', eq.source === 'whatsapp'
  && eq.campaign === 'Rooftop December' && eq.created_by === who.Anjali.staff
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'enquiry'`, [EQ.id])).summary === 'Enquiry again from WhatsApp, added by Anjali'
  && (await openTask(EQ, 'call_back'))?.owner_id === who.Gaurav.staff
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'enquiry' and ref_table = 'leads' and ref_id = $2`, [who.Gaurav.staff, EQ.id])).length === 1);
ok('the list counts its enquiries and their last source', (await asOne('Gaurav', `select enquiries, last_source from public.lead_list where id = $1`, [EQ.id])).enquiries === 2
  && (await asOne('Gaurav', `select last_source from public.lead_list where id = $1`, [EQ.id])).last_source === 'whatsapp');
ok('every lead has its first enquiry', (await one(`select count(*)::int as n from public.leads l where not exists (select 1 from public.enquiries e where e.lead_id = l.id)`)).n === 0);
ok('a closed lead takes no enquiry (open it again instead); the source is checked', /lead_closed/.test(await err('Anjali', `select public.lead_add_enquiry($1, 'website')`, [FP.id]))
  && /invalid_value/.test(await err('Anjali', `select public.lead_add_enquiry($1, 'fax')`, [EQ.id])));
ok('opening a lead again: New leads, Give leads or Every lead; with a reason; only a closed or Nurture lead',
  /not_allowed/.test(await err('Aryan', `select public.lead_reopen($1, 'x')`, [FP.id])) && /reason_required/.test(await err('Anjali', `select public.lead_reopen($1, ' ')`, [FP.id]))
  && /lead_not_closed/.test(await err('Anjali', `select public.lead_reopen($1, 'x')`, [EQ.id])));
const L4again = await asOne('Shravan', `select * from public.lead_reopen($1, 'Called back, ready now', 'call')`, [L4.id]);
ok('Lost, opened again: no owner, back with the telecaller and a first call for her, a new_lead push; the enquiry is kept',
  L4again.status === 'open' && L4again.owner_id === null && L4again.telecaller_id === who.Anjali.staff
  && (await openTask(L4again, 'first_call'))?.owner_id === who.Anjali.staff && (await openTask(L4again, 'first_call')).cadence === 'speed_to_lead'
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'new_lead' and ref_table = 'leads' and ref_id = $2`, [who.Anjali.staff, L4.id])).length === 1
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'status' order by id desc limit 1`, [L4.id])).summary === 'Opened again by Shravan: Called back, ready now'
  && (await one(`select source from public.enquiries where lead_id = $1 order by created_at desc limit 1`, [L4.id])).source === 'call'
  && !(await seen('Gaurav', 'leads', L4.id)));

console.log('\nBuild 14: moving the next action (task_move)');
const TM = await Lx('Move Lead', '9811170601', 'Aryan');
const tmTask = await openTask(TM, 'first_call');
ok('a move needs its reason and a time ahead', /reason_required/.test(await err('Aryan', `select public.task_move($1, now() + interval '1 day', ' ')`, [tmTask.id]))
  && /next_step_in_past/.test(await err('Aryan', `select public.task_move($1, now() - interval '1 hour', 'x')`, [tmTask.id])));
const tmTo = await inDay(1);
const moved = await asOne('Aryan', `select * from public.task_move($1, $2, 'Customer is travelling today')`, [tmTask.id, tmTo]);
const tmLine = await one(`select * from public.timeline where lead_id = $1 and kind = 'next_action'`, [TM.id]);
ok('moved: counted, with a Next action line (from, to, the reason)', moved.moved === 1 && moved.reason === 'Customer is travelling today'
  && tmLine.summary.startsWith('Next action moved by Aryan: ') && tmLine.detail.reason === 'Customer is travelling today'
  && (await one(`select $1::timestamptz = $2::timestamptz as v`, [tmLine.detail.to, tmTo])).v && tmLine.detail.from !== undefined);
ok('a new owner needs Give leads (and full access)', /not_allowed/.test(await err('Aryan', `select public.task_move($1, $2, 'x', $3)`, [tmTask.id, tmTo, who.Gaurav.staff]))
  && (await asOne('Shravan', `select * from public.task_move($1, $2, 'Gaurav is in the area', $3)`, [tmTask.id, tmTo, who.Gaurav.staff])).owner_id === who.Gaurav.staff
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'task' and ref_id = $2`, [who.Gaurav.staff, tmTask.id])).length === 1);
ok('visit tasks move with their visit: use_its_action', /use_its_action/.test(await err('Aryan', `select public.task_move($1, now() + interval '1 day', 'x')`,
  [(await openTask(V1, 'visit')).id])));

console.log('\nBuild 14: leave cover (staff_set_backup, apply_cover)');
ok('People set the backup; not oneself; an active person', /not_allowed/.test(await err('Aryan', `select public.staff_set_backup($1, $2)`, [who.Gaurav.staff, who.Anjali.staff]))
  && /backup_self/.test(await err('Shravan', `select public.staff_set_backup($1, $1)`, [who.Gaurav.staff]))
  && /not_staff/.test(await err('Shravan', `select public.staff_set_backup($1, $2)`, [who.Gaurav.staff, randomUUID()])));
ok('Anjali backs up Gaurav', (await asOne('Shravan', `select * from public.staff_set_backup($1, $2)`, [who.Gaurav.staff, who.Anjali.staff])).backup_id === who.Anjali.staff);
const AC = await Lx('Cover Lead', '9811170701', 'Gaurav', IST('2026-11-27', '09:00'));
const acFirst = await openTask(AC, 'first_call');
await one(`select private.task_new($1, $2, 'follow_up', 'Call Cover Lead tomorrow', $3, $1, $4)`, [who.Gaurav.staff, IST('2026-11-27', '09:00'), IST('2026-11-28', '11:00'), AC.id]);
ok('before an hour after the office opens nothing is covered', (await one(`select private.apply_cover($1) as n`, [IST('2026-11-27', '10:59')])).n === 0
  && (await one(`select cover_id from public.tasks where id = $1`, [acFirst.id])).cover_id === null);
await one(`select private.apply_cover($1)`, [IST('2026-11-27', '11:05')]);
const covered = await one(`select cover_id, (cover_until at time zone 'Asia/Kolkata')::text as u from public.tasks where id = $1`, [acFirst.id]);
ok('Gaurav has not checked in by 11: his calls due today or late are Anjali\'s until the end of the day, not tomorrow\'s', covered.cover_id === who.Anjali.staff
  && covered.u === '2026-11-28 00:00:00' && (await one(`select cover_id from public.tasks where lead_id = $1 and due_at > $2`, [AC.id, IST('2026-11-28', '00:00')])).cover_id === null
  && (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'covering' and ref_id = $2`, [who.Anjali.staff, who.Gaurav.staff])).length === 1);
await one(`select private.apply_cover($1)`, [IST('2026-11-27', '11:20')]);
ok('one covering push a day', (await all(`select 1 from public.notifications where to_staff = $1 and kind = 'covering' and ref_id = $2`, [who.Anjali.staff, who.Gaurav.staff])).length === 1);
const anjaliCover = (await all(`select * from private.my_day($1, $2)`, [who.Anjali.staff, IST('2026-11-27', '11:30')])).find(r => r.task_id === acFirst.id);
ok('the covered call is on Anjali\'s My Day, saying whose it is; she works the lead today', anjaliCover?.cover_for === who.Gaurav.staff && anjaliCover.is_helper === false
  && anjaliCover.can_open === true && await accessOf('Anjali', AC) === 'full', JSON.stringify(anjaliCover));
await logAt('Anjali', AC, IST('2026-11-27', '11:35'), 'call', 'no_answer', { task: acFirst.id, next: { type: 'call', at: IST('2026-11-27', '15:30'), proposed: false, reason: 'Covering for Gaurav' } });
ok('what she logs stays Gaurav\'s: the next call is his', (await one(`select owner_id from public.tasks where lead_id = $1 and status = 'open' and due_at = $2`, [AC.id, IST('2026-11-27', '15:30')])).owner_id === who.Gaurav.staff);
await one(`select private.task_new($1, $2, 'call_back', 'Call back Cover Lead', $3, $1, $4)`, [who.Gaurav.staff, IST('2026-11-27', '11:36'), IST('2026-11-27', '12:00'), AC.id]);
await one(`select private.apply_cover($1)`, [IST('2026-11-27', '11:50')]);
const cbCovered = await one(`select id, cover_id from public.tasks where lead_id = $1 and kind = 'call_back' and status = 'open'`, [AC.id]);
await checkIn('Gaurav', IST('2026-11-27', '11:55'));
ok('checking in ends the cover', cbCovered.cover_id === who.Anjali.staff && (await one(`select cover_id from public.tasks where id = $1`, [cbCovered.id])).cover_id === null);
await asOne('Shravan', `select * from public.staff_set_backup($1, $2)`, [who.Aryan.staff, who.Gaurav.staff]);
await one(`select private.apply_cover($1)`, [IST('2026-11-27', '12:00')]);
const aryanCovered = (await one(`select count(*)::int as n from public.tasks where owner_id = $1 and cover_id = $2 and status = 'open'`, [who.Aryan.staff, who.Gaurav.staff])).n;
ok('a cover never carries to the next day, and a day off has none', aryanCovered > 0 && (await one(`select private.apply_cover($1) as n`, [IST('2026-11-29', '12:00')])).n === 0
  && (await one(`select count(*)::int as n from public.tasks where owner_id = $1 and cover_id is not null and status = 'open'`, [who.Aryan.staff])).n === 0);
const coverTemp = await asOne('Shravan', `select * from public.staff_add('Cover Temp', null, array[$1]::uuid[])`, [await roleOf('sales_exec')]);
await asOne('Shravan', `select * from public.staff_set_backup($1, $2)`, [who.Aryan.staff, coverTemp.id]);
await db.query(`update public.tasks set cover_id = $1, cover_until = now() + interval '1 day' where id = $2`, [coverTemp.id, cbCovered.id]);
await asOne('Shravan', `select * from public.staff_archive($1, 'Cover Temp')`, [coverTemp.id]);
ok('archiving a backup clears the backup and the tasks they cover', (await one(`select backup_id from public.staff where id = $1`, [who.Aryan.staff])).backup_id === null
  && (await one(`select cover_id from public.tasks where id = $1`, [cbCovered.id])).cover_id === null);
await asOne('Shravan', `select * from public.staff_set_backup($1, null)`, [who.Gaurav.staff]);

console.log('\nBuild 14: a quote past its valid-until day (the daily job)');
const qms = await one(`select * from private.quote_add($1, $2, $3, null, '{"price": 150000, "status": "not_sent"}')`, [who.Aryan.staff, IST('2026-11-24', '09:00'), N1.id]);
await one(`select private.quote_mark_sent($1, $2, $3, 'WA-30', 'whatsapp')`, [who.Aryan.staff, IST('2026-11-24', '10:00'), qms.id]);
ok('a quote marked sent by hand holds 15 days too; the older quotes got theirs from the day they went',
  (await one(`select valid_until::text as v from public.quotes where id = $1`, [qms.id])).v === '2026-12-09'
  && (await one(`select count(*)::int as n from public.quotes where sent_at is not null and valid_until is null`)).n === 0);
const expired = await one(`select private.quotes_expire($1) as n`, [IST('2026-12-09', '05:45')]);
const requote = await openTask(P1, 'quote');
ok('the day after R-201\'s last day: the follow-ups end, the quote task asks for a re-quote', expired.n >= 1 && requote?.title === 'Re-quote: R-201 expired on 8 Dec'
  && requote.owner_id === who.Aryan.staff && requote.ref_id === qP1.id
  && (await all(`select 1 from public.tasks where lead_id = $1 and status = 'open' and cadence = 'proposal'`, [P1.id])).length === 0
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'quote' order by id desc limit 1`, [P1.id])).summary === 'Quote R-201 expired on Tue 8 Dec: re-quote',
  JSON.stringify(requote));
await one(`select private.quotes_expire($1)`, [IST('2026-12-10', '05:45')]);
ok('once per quote', (await all(`select 1 from public.tasks where lead_id = $1 and kind = 'quote'`, [P1.id])).length === 1);

console.log('\nBuild 14: My Day and the Leads list, what they show now');
const s2Day = (await all(`select * from private.my_day($1, $2)`, [who.Aryan.staff, IST('2026-11-23', '11:30')])).find(r => r.lead_id === S2.id);
ok('My Day: the action, the cadence step (attempt), the tries from the call log, whether it opens, lead or job', s2Day.action === 'call'
  && s2Day.attempt === 1 && s2Day.cadence === 'speed_to_lead' && s2Day.cadence_step === 1 && s2Day.cadence_of === 6 && s2Day.tries === 3
  && s2Day.cover_for === null && s2Day.can_open === true && s2Day.source === 'lead', JSON.stringify(s2Day));
const lp1 = await asOne('Aryan', `select *, quote_valid_until::text as valid_text from public.lead_list where id = $1`, [P1.id]);
ok('the Leads list: the next action and its cadence, the enquiries, the newest key event, the quote and its last day, the access',
  lp1.next_task_id === requote.id && lp1.next_action === 'quote' && lp1.next_kind === 'quote' && lp1.next_is_late === false && lp1.enquiries === 1
  && lp1.last_source === 'call' && lp1.last_activity_at !== null && lp1.quote_no === 'R-201' && lp1.valid_text === '2026-12-08'
  && lp1.access === 'full' && lp1.owner_name === 'Aryan' && lp1.telecaller_name === 'Anjali', JSON.stringify(lp1));
const lv1 = await asOne('Aryan', `select visit_id, visit_status, visit_at from public.lead_list where id = $1`, [V1.id]);
const lw1 = await asOne('Anjali', `select access, next_cadence, next_cadence_step, next_cadence_of, next_tries from public.lead_list where id = $1`, [S2.id]);
ok('its visit, and for a watcher the same columns with watch', lv1.visit_id !== null && lv1.visit_status === 'confirmed'
  && lw1.access === 'watch' && lw1.next_cadence === 'speed_to_lead' && lw1.next_tries === 3, JSON.stringify([lv1, lw1]));
ok('the old columns stay', ['owner_name', 'telecaller_name', 'stage_label', 'help_open', 'next_step', 'dots'].every(k => k in lp1));

console.log('\nBuild 14: Won from whoever works the lead');
await addPerson('Desk Caller', 'telecaller');
await asOne('Shravan', `select * from public.role_save(null, 'New leads desk', array['leads.new'])`);
await asOne('Shravan', `select public.staff_set_roles($1, array[$2]::uuid[])`, [who['Desk Caller'].staff, await roleOf('new_leads_desk')]);
const DL = await asOne('Desk Caller', `select * from public.lead_create('Desk Lead', '9811170801', 'Bodla', 'call')`);
ok('a lead added by someone with New leads (and no Give leads) is theirs to work as the telecaller', DL.owner_id === null && DL.telecaller_id === who['Desk Caller'].staff
  && await accessOf('Desk Caller', DL) === 'full');
const DJ = await asOne('Desk Caller', `select * from public.lead_mark_won($1, 150000, 'own_funds', 5000, 'upi', 'r/desk.jpg')`, [DL.id]);
ok('they record Won: the job is made', DJ.stage === 'booking' && (await one(`select status from public.leads where id = $1`, [DL.id])).status === 'won');
ok('an executive cannot record Won on a lead he does not work', /not_allowed/.test(await err('Aryan', `select public.lead_mark_won($1, 150000, 'own_funds', 5000, 'upi', 'r/x.jpg')`, [WL.id])));
const GW = await Lx('Gaurav Wins', '9811170802', 'Gaurav');
ok('and records it on his own', (await asOne('Gaurav', `select * from public.lead_mark_won($1, 150000, 'own_funds', 5000, 'cash', 'r/gw.jpg')`, [GW.id])).stage === 'booking'
  && (await one(`select status from public.leads where id = $1`, [GW.id])).status === 'won');

console.log('\nBuild 14: the live feed and the lead files');
const published = (await all(`select tablename from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public'`)).map(r => r.tablename);
const liveFile = join(root, '..', 'app', 'lib', 'core', 'data', 'live.dart');
const liveList = existsSync(liveFile) ? [...readFileSync(liveFile, 'utf8').split('const liveTables')[1].split('];')[0].matchAll(/'([a-z_]+)'/g)].map(m => m[1]) : [];
ok('every table the app watches is in the live feed, with call records and enquiries', liveList.length > 20 && liveList.every(t => published.includes(t))
  && published.includes('call_records') && published.includes('enquiries'), JSON.stringify(liveList.filter(t => !published.includes(t))));
const bucket = await one(`select public from storage.buckets where id = 'lead-files'`);
const putLeadFile = (name, path) => asFails(name, `insert into storage.objects (bucket_id, name, owner) values ('lead-files', $1, $2)`, [path, who[name].uid]);
const billPath = `${LG.id}/bill-1.jpg`;
ok('lead files are private; whoever works the lead uploads into its folder', bucket?.public === false && (await putLeadFile('Aryan', billPath)) === null);
ok('a watcher or someone else does not upload; only into a lead\'s folder', /row-level security/.test(await putLeadFile('Anjali', `${LG.id}/bill-2.jpg`))
  && /row-level security/.test(await putLeadFile('Gaurav', `${LG.id}/bill-3.jpg`)) && /row-level security/.test(await putLeadFile('Aryan', 'not-a-lead/bill.jpg')));
const seeLeadFile = async (name, path) => (await as(name, () => all(`select 1 from storage.objects where bucket_id = 'lead-files' and name = $1`, [path]))).length === 1;
ok('the watcher reads it; another executive does not', await seeLeadFile('Anjali', billPath) && await seeLeadFile('Aryan', billPath) && !(await seeLeadFile('Gaurav', billPath)));
ok('the bill photo needs its file, in the lead\'s own folder', /file_required/.test(await err('Aryan', `select public.lead_set_bill($1, $2)`, [LG.id, `${LG.id}/bill-9.jpg`]))
  && /invalid_value/.test(await err('Aryan', `select public.lead_set_bill($1, $2)`, [LG.id, `${TM.id}/bill-1.jpg`])));
ok('set, shown on the list, and taken off with null', (await asOne('Aryan', `select * from public.lead_set_bill($1, $2)`, [LG.id, billPath])).bill_photo_path === billPath
  && (await asOne('Aryan', `select bill_photo_path from public.lead_list where id = $1`, [LG.id])).bill_photo_path === billPath
  && (await asOne('Aryan', `select * from public.lead_set_bill($1, null)`, [LG.id])).bill_photo_path === null);

// ======================================================================== Build 15: db-platform (contract 4.1)
// The roles and their reach, the customers list, places and the location trail. Mukesh (Operations manager)
// and Sonveer (Founder) are added right after the migrations; nobody signs in as "Shravan (Manager)".

console.log('\nBuild 15: one login for Shravan, the Operations manager\'s rights (4.1)');
const MUK = who.Mukesh.staff;
const SON = who.Sonveer.staff;
const OPS_RIGHTS = ['jobs.all', 'jobs.reopen', 'jobs.loans', 'loans.files', 'documents.view', 'customers.edit', 'money.all', 'money.view',
  'money.refund', 'attendance.view_all', 'attendance.approve', 'tasks.give'];
const opsRights = await rightsOf('manager');
const catalogueOrder = (await all(`select key from public.rights order by array_position(array['leads', 'jobs', 'money', 'team'], area), position`))
  .map(r => r.key).filter(k => opsRights.includes(k));
ok('the Operations manager holds exactly the rights of 13 Nov, in the catalogue\'s order', opsRights.length === OPS_RIGHTS.length
  && OPS_RIGHTS.every(k => opsRights.includes(k)) && opsRights.join(',') === catalogueOrder.join(','), JSON.stringify(opsRights));
ok('he lost Every lead and Give leads; the role keeps its key and its name', !opsRights.includes('leads.all') && !opsRights.includes('leads.assign')
  && (await one(`select name from public.roles where key = 'manager'`)).name === 'Operations manager');
const founderRights = await rightsOf('founder');
ok('the Founder holds View everything, everyone\'s attendance and its approval', ['view.all', 'attendance.view_all', 'attendance.approve']
  .every(k => founderRights.includes(k)) && founderRights.length === 3, JSON.stringify(founderRights));
const mgrLogin = await one(`select * from public.staff where name = 'Shravan (Manager)'`);
ok('the "Shravan (Manager)" login is archived by the CEO, its roles kept for the history', mgrLogin.active === false && mgrLogin.archived_at !== null
  && mgrLogin.archived_by === CEO && await roleKeys('Shravan (Manager)') === 'manager'
  && (await one(`select count(*)::int as n from public.activity_log where action = 'staff.archived' and ref_id = $1`, [mgrLogin.id])).n === 1);
ok('the CEO keeps his own login and is never retired himself: owner_needed', (await one(`select active from public.staff where id = $1`, [CEO])).active === true
  && /owner_needed/.test(await fails(`select private.staff_retire_to_ceo($1, now())`, [CEO])));
// a second login with open work, retired the same way
await addPerson('Second Login', 'manager');
const SLL = await Lx('Retire Lead', '9811190001', 'Second Login');
const SLJ = await b14Job('Retire Job Customer');
const slStep = await stepRow(SLJ, 'updates_number');
await db.query(`update public.job_steps set owner_id = $1 where id = $2`, [who['Second Login'].staff, slStep.id]);
await db.query(`update public.tasks set owner_id = $1 where ref_table = 'job_steps' and ref_id = $2 and status = 'open'`, [who['Second Login'].staff, slStep.id]);
const slTask = await one(`select private.task_new($1, now(), 'other', 'Bring the stamp paper', now() + interval '1 day', $2, null, $3) as id`,
  [CEO, who['Second Login'].staff, SLJ.id]);
const slOpen = await one(`select private.staff_open_work($1) as w`, [who['Second Login'].staff]);
const retired = await one(`select * from private.staff_retire_to_ceo($1, now())`, [who['Second Login'].staff]);
ok('a second login with open work is retired: archived in the CEO\'s name', slOpen.w.leads === 1 && slOpen.w.tasks >= 2 && slOpen.w.steps === 1
  && retired.active === false && retired.archived_by === CEO && retired.archived_at !== null, JSON.stringify([slOpen, retired]));
ok('its open lead, its tasks and its job step go to the CEO, with a line on the lead',
  (await one(`select owner_id from public.leads where id = $1`, [SLL.id])).owner_id === CEO
  && (await one(`select owner_id from public.job_steps where id = $1`, [slStep.id])).owner_id === CEO
  && (await one(`select owner_id from public.tasks where id = $1`, [slTask.id])).owner_id === CEO
  && (await one(`select count(*)::int as n from public.tasks where owner_id = $1 and status = 'open'`, [who['Second Login'].staff])).n === 0
  && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'assigned' order by id desc limit 1`, [SLL.id])).summary
    === 'Given to Shravan by Shravan: Second Login was archived');
ok('retiring it again returns it as it is', (await one(`select * from private.staff_retire_to_ceo($1, now())`, [who['Second Login'].staff])).archived_at
  .getTime() === retired.archived_at.getTime());

console.log('\nBuild 15: the Operations manager works jobs and money, not leads (4.1)');
const allCount = async (t) => (await one(`select count(*)::int as n from public.${t}`)).n;
const hisCount = async (name, t) => (await asOne(name, `select count(*)::int as n from public.${t}`)).n;
ok('Mukesh sees no lead: not in leads, the Leads list, the lead lines of the timeline or the quotes', await hisCount('Mukesh', 'leads') === 0
  && await hisCount('Mukesh', 'lead_list') === 0 && await hisCount('Mukesh', 'quotes') === 0
  && (await asOne('Mukesh', `select count(*)::int as n from public.timeline where lead_id is not null and job_id is null`)).n === 0);
ok('and changes none: add, correct, log, give, a lead task', /not_allowed/.test(await err('Mukesh', `select public.lead_create('Ops Lead', '9811190002', 'Agra')`))
  && /not_allowed/.test(await err('Mukesh', `select public.lead_update($1, '{"area": "Agra"}')`, [WL.id]))
  && /not_allowed/.test(await err('Mukesh', `select public.lead_log($1, 'note', null, 'A note')`, [WL.id]))
  && /not_allowed/.test(await err('Mukesh', `select public.lead_assign($1, $2)`, [WL.id, who.Aryan.staff]))
  && /not_allowed/.test(await err('Mukesh', `select public.task_add('other', 'X', now() + interval '1 day', $1)`, [WL.id])));
ok('he sees every job with its steps, documents and money', await hisCount('Mukesh', 'jobs') === await allCount('jobs')
  && await hisCount('Mukesh', 'job_steps') === await allCount('job_steps') && await hisCount('Mukesh', 'documents') === await allCount('documents')
  && await hisCount('Mukesh', 'payment_steps') === await allCount('payment_steps') && await hisCount('Mukesh', 'collections') === await allCount('collections')
  && await hisCount('Mukesh', 'job_money') === await allCount('jobs'));
const OJ = await b14Job('Ops Manager Customer');
const opsStep = await stepRow(OJ, 'updates_number');
ok('he does a step and reopens one (Reopen any step)', (await asOne('Mukesh', `select * from public.job_step_done($1, null, null, null, '{}')`, [opsStep.id])).status === 'done'
  && (await asOne('Mukesh', `select * from public.job_step_reopen($1, 'Customer has a new number')`, [opsStep.id])).status === 'todo');
const opsRcpt = await asOne('Mukesh', `select * from public.receipt_record($1, 2000, 'upi', 'advance', 'customer', '{"reference": "UPI-OPS-1"}')`, [OJ.id]);
ok('he records, verifies and reverses a receipt (All money)', opsRcpt.amount !== null
  && (await asOne('Mukesh', `select * from public.collection_verify($1)`, [opsRcpt.id])).state === 'verified'
  && (await asOne('Mukesh', `select * from public.receipt_reverse($1, 'Entered twice')`, [opsRcpt.id])).reverses === opsRcpt.id);
ok('refunds are his (Refunds): the right passes, the credit decides', /refund_over_credit/.test(await err('Mukesh', `select public.receipt_refund($1, 50000, 'upi', 'UPI-R-1', 'Paid too much')`, [OJ.id]))
  && /not_allowed/.test(await err('Akansha', `select public.receipt_refund($1, 50000, 'upi', 'UPI-R-1', 'Paid too much')`, [OJ.id])));
ok('he works loan jobs (Loan jobs)', (await asOne('Mukesh', `select * from public.loan_save($1, '{"officer_name": "Mr Verma"}')`, [JL.id])).officer_name === 'Mr Verma');
ok('he gives tasks and plans trips (the right is his)', (await asOne('Mukesh', `select public.has_right('tasks.give') as v`)).v === true);
ok('he does not cancel a booking, change Settings, roles or people', /not_allowed/.test(await err('Mukesh', `select public.job_decide_cancel($1, true)`, [OJ.id]))
  && /not_allowed/.test(await err('Mukesh', `select public.settings_update('crm', '{"quote_valid_days": 20}')`))
  && /not_allowed/.test(await err('Mukesh', `select public.recipe_step_update('install', 'Install', 'installation_lead', null, 2, false)`))
  && /not_allowed/.test(await err('Mukesh', `select public.role_save(null, 'Ops helpers', '{}')`))
  && /not_allowed/.test(await err('Mukesh', `select public.staff_add('New Person', null, array[$1]::uuid[])`, [await roleOf('installer')])));
const opsReq = await ask('Gaurav', 'late', '2027-01-14', 'Bank visit for the Sharma loan first', '11:30');
ok('a request reaches the CEO, the Operations manager and the Founder', (await all(`select to_staff from public.notifications where kind = 'attendance_request' and ref_id = $1`, [opsReq.id]))
  .map(r => r.to_staff).filter(s => [CEO, MUK, SON].includes(s)).length === 3);
ok('the Operations manager approves it', (await asOne('Mukesh', `select * from public.attendance_decide($1, true)`, [opsReq.id])).status === 'approved');
const sonReq = await ask('Aryan', 'early_leave', '2027-01-14', 'Daughter\'s school function', '17:00');
ok('the Founder approves attendance requests too', (await asOne('Sonveer', `select * from public.attendance_decide($1, true)`, [sonReq.id])).status === 'approved');
const ownReq = await ask('Mukesh', 'late', '2027-01-15', 'Dentist in the morning', '11:00');
ok('nobody approves their own', /not_allowed/.test(await err('Mukesh', `select public.attendance_decide($1, true)`, [ownReq.id])));

console.log('\nBuild 15: View everything reads every record and changes none (4.1)');
await asOne('Shravan', `select * from public.role_save(null, 'Viewer', array['view.all'])`);
await addPerson('View Only', 'viewer');
const rlsTables = (await all(`select c.relname as t from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity order by 1`)).map(r => r.t);
const readsAll = async (name) => {
  const short = [];
  for (const t of rlsTables) {
    if (t === 'notifications') continue;
    const total = await allCount(t);
    const seenRows = await hisCount(name, t);
    if (seenRows !== total) short.push(`${t} ${seenRows}/${total}`);
  }
  return short;
};
const sonShort = await readsAll('Sonveer');
ok(`Sonveer reads every row of every table (${rlsTables.length - 1} tables)`, rlsTables.length > 40 && sonShort.length === 0, JSON.stringify(sonShort));
const voShort = await readsAll('View Only');
ok('so does someone whose only right is View everything', voShort.length === 0, JSON.stringify(voShort));
const viewsShort = [];
for (const v of ['lead_list', 'job_list', 'attendance_days_effective', 'customer_referrals', 'customer_list']) {
  const ceoRows = await hisCount('Shravan', v);   // the CEO sees every row of each (the referrals need someone signed in)
  if (await hisCount('View Only', v) !== ceoRows || ceoRows === 0) viewsShort.push(v);
}
ok('and every row of the lists, as the CEO does: leads, jobs, attendance, referrals, customers', viewsShort.length === 0, JSON.stringify(viewsShort));
ok('the job list shows him the price and what the customer paid', (await asOne('View Only', `select price, paid_by_customer from public.job_list where id = $1`, [J1.id])).price !== null);
ok('his notifications stay his own', (await asOne('Sonveer', `select count(*)::int as n from public.notifications where to_staff <> $1`, [SON])).n === 0
  && (await asOne('Sonveer', `select count(*)::int as n from public.notifications where to_staff = $1`, [SON])).n > 0);
const buckets = (await all(`select id from storage.buckets order by id`)).map(r => r.id);
for (const b of buckets) {
  const folder = b === 'job-files' ? `${J1.id}/money` : b === 'lead-files' ? WL.id : who.Aryan.staff;
  await db.query(`insert into storage.objects (bucket_id, name, owner) values ($1, $2, $3)`, [b, `${folder}/view-all-${b}.jpg`, who.Aryan.uid]);
}
const bucketShort = [];
for (const b of buckets) {
  const total = (await one(`select count(*)::int as n from storage.objects where bucket_id = $1`, [b])).n;
  const his = (await asOne('Sonveer', `select count(*)::int as n from storage.objects where bucket_id = $1`, [b])).n;
  if (his !== total || total === 0) bucketShort.push(`${b} ${his}/${total}`);
}
ok(`Sonveer reads every file in every storage bucket (${buckets.join(', ')})`, buckets.length >= 4 && bucketShort.length === 0, JSON.stringify(bucketShort));
ok('and uploads into none but his own photo and selfie folders', /row-level security/.test(await asFails('Sonveer', `insert into storage.objects (bucket_id, name) values ('job-files', $1)`, [`${J1.id}/steps/x.jpg`]))
  && /row-level security/.test(await asFails('Sonveer', `insert into storage.objects (bucket_id, name) values ('lead-files', $1)`, [`${WL.id}/x.jpg`]))
  && /row-level security/.test(await asFails('Sonveer', `insert into storage.objects (bucket_id, name) values ('selfies', $1)`, [`${who.Aryan.staff}/x.jpg`])));
const someStep = (await one(`select s.id from public.job_steps s join public.jobs j on j.id = s.job_id where s.status = 'todo' and j.state = 'active' limit 1`)).id;
const someCollection = (await one(`select id from public.collections where reverses is null and reversed_by is null and state = 'collected' limit 1`))?.id
  ?? (await one(`select id from public.collections limit 1`)).id;
const someDue = (await one(`select id from public.payment_steps where job_id = $1 limit 1`, [OJ.id])).id;
const someTask = (await one(`select id from public.tasks where status = 'open' and owner_id is not null limit 1`)).id;
const WRITES = [
  ['lead_create', `select public.lead_create('View All Lead', '9811190003', 'Agra')`],
  ['lead_update', `select public.lead_update($1, '{"area": "Agra"}')`, [WL.id]],
  ['lead_log', `select public.lead_log($1, 'note', null, 'A note')`, [WL.id]],
  ['lead_assign', `select public.lead_assign($1, $2)`, [WL.id, who.Aryan.staff]],
  ['lead_mark_lost', `select public.lead_mark_lost($1, 'Price')`, [WL.id]],
  ['survey_book', `select public.survey_book($1, $2::date, 'evening', null, $3)`, [WL.id, '2027-01-20', who.Gaurav.staff]],
  ['quote_add', `select public.quote_add($1, '{"price": 1}')`, [WL.id]],
  ['help_ask', `select public.help_ask($1, 'Please call')`, [WL.id]],
  ['task_add on a lead', `select public.task_add('other', 'X', now() + interval '1 day', $1)`, [WL.id]],
  ['task_done', `select public.task_done($1, 'Done')`, [someTask]],
  ['job_step_done', `select public.job_step_done($1, null, null, null, '{}')`, [someStep]],
  ['job_step_skip', `select public.job_step_skip($1, 'Not needed')`, [someStep]],
  ['job_next_stage', `select public.job_next_stage($1)`, [OJ.id]],
  ['job_add_person', `select public.job_add_person($1, $2, 'installer')`, [OJ.id, who.Rajkumar.staff]],
  ['document_mark', `select public.document_mark($1, 'pan', 'received', 'd/pan.jpg')`, [OJ.id]],
  ['job_ask_cancel', `select public.job_ask_cancel($1, 'Moving house')`, [OJ.id]],
  ['ticket_open', `select public.ticket_open($1, 'complaint', 'Inverter beeps')`, [OJ.id]],
  ['task_add on a job', `select public.task_add('other', 'X', now() + interval '1 day', null, $1)`, [OJ.id]],
  ['receipt_record', `select public.receipt_record($1, 100, 'upi', 'advance', 'customer', '{"reference": "U-VA-1"}')`, [OJ.id]],
  ['collection_verify', `select public.collection_verify($1)`, [someCollection]],
  ['receipt_reverse', `select public.receipt_reverse($1, 'x')`, [someCollection]],
  ['receipt_refund', `select public.receipt_refund($1, 10, 'cash', null, 'x')`, [OJ.id]],
  ['payment_variation_add', `select public.payment_variation_add($1, 5000, 'Raised structure', 'installation')`, [OJ.id]],
  ['payment_schedule', `select public.payment_schedule($1, now() + interval '2 days')`, [someDue]],
  ['loan_save', `select public.loan_save($1, '{"officer_name": "X"}')`, [JL.id]],
  ['job_decide_cancel', `select public.job_decide_cancel($1, false)`, [OJ.id]],
  ['staff_add', `select public.staff_add('New Person', null, array[$1]::uuid[])`, [await roleOf('installer')]],
  ['staff_update', `select public.staff_update($1, 'Aryan', true, false)`, [who.Aryan.staff]],
  ['staff_set_roles', `select public.staff_set_roles($1, array[$2]::uuid[])`, [who.Aryan.staff, await roleOf('sales_exec')]],
  ['staff_set_right', `select public.staff_set_right($1, 'leads.watch', true)`, [who.Aryan.staff]],
  ['staff_archive', `select public.staff_archive($1, 'Aryan', $2)`, [who.Aryan.staff, who.Gaurav.staff]],
  ['role_save', `select public.role_save(null, 'Viewers two', '{}')`],
  ['settings_update', `select public.settings_update('crm', '{"quote_valid_days": 20}')`],
  ['office_set', `select public.office_set(27.2006, 78.0068, 150, 'Office, Sanjay Place')`],
  ['place_save', `select public.place_save(null, 'bank', 'SBI Kamla Nagar', 27.22, 78.03, 100)`],
  ['recipe_step_update', `select public.recipe_step_update('install', 'Install', 'installation_lead', null, 2, false)`],
  ['insert into leads', `insert into public.leads (name, phones) values ('X', '{9811190004}')`],
  ['update jobs', `update public.jobs set stage = 'service' where id = $1`, [OJ.id]],
  ['insert into settings', `insert into public.settings (key, value) values ('view_all_test', '{}')`],
];
const sonWrote = [];
for (const [label, sql, params] of WRITES) {
  const e = await err('Sonveer', sql, params ?? []);
  if (!/not_allowed|permission denied|row-level security/.test(e)) sonWrote.push(`${label}: ${e || 'went through'}`);
}
ok(`every change refuses Sonveer (${WRITES.length} across leads, jobs, money, people and Settings)`, sonWrote.length === 0, JSON.stringify(sonWrote));
const voWrote = [];
for (const [label, sql, params] of WRITES.slice(0, 12)) {
  const e = await err('View Only', sql, params ?? []);
  if (!/not_allowed|permission denied|row-level security/.test(e)) voWrote.push(`${label}: ${e || 'went through'}`);
}
ok('and refuses whoever holds only View everything', voWrote.length === 0, JSON.stringify(voWrote));
const readPolicies = await all(`select schemaname || '.' || tablename || '.' || policyname as p, qual from pg_policies
  where cmd = 'SELECT' and 'authenticated' = any (roles) and (schemaname = 'public' or (schemaname = 'storage' and tablename = 'objects'))`);
// a phone's push token stays personal too (Build 16, G1)
// Build 20 (piece G): live location stays with the right location.live (R88: only the CEO sees it, for now)
const liveOnly = ['public.live_positions.live_positions_read', 'public.live_watches.live_watches_read', 'public.live_wakes.live_wakes_read'];
const noViewAll = readPolicies.filter(r => r.p !== 'public.notifications.notif_read' && r.p !== 'public.push_devices.push_devices_own'
  && !liveOnly.includes(r.p) && !/view\.all/.test(r.qual)).map(r => r.p);
ok(`every read policy lets View everything read (${readPolicies.length - 2 - liveOnly.length}, tables and buckets; notifications and push tokens stay personal, live location stays with location.live)`,
  readPolicies.length >= 46 && noViewAll.length === 0, JSON.stringify(noViewAll));
const viewAllFns = await all(`select p.proname, p.provolatile from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private') and p.prokind = 'f' and pg_get_functiondef(p.oid) like '%view.all%'`);
ok('no function that changes anything counts View everything: each one that names it is a read', viewAllFns.length >= 4
  && viewAllFns.every(f => f.provolatile === 's'), JSON.stringify(viewAllFns));
const monthNames = async (name) => (await asAll(name, `select name from public.attendance_month_report('2026-11-01', '2026-11-05')`)).map(r => r.name).join(',');
ok('the attendance month and streak show everyone to View everything', await monthNames('View Only') === await monthNames('Shravan')
  && (await monthNames('View Only')).split(',').length > 6
  && (await asOne('View Only', `select public.attendance_on_time_streak($1, '2026-10-30') as n`, [who.Akansha.staff])).n === 9);

console.log('\nBuild 15: the customers list (4.1, sprint 3a)');
const CLL = await Lx('List Customer', '9811190101', 'Aryan', null, { address: '12 Civil Lines', consumer_no: 'TP-778812', discom: 'Torrent Power' });
const CLJ = await b14Won(CLL, { price: 150000 });
const CLC = (await one(`select customer_id from public.jobs where id = $1`, [CLJ.id])).customer_id;
await Lx('Referred Friend', '9811190102', null, null, { referrer_customer_id: CLC });
await asOne('Shravan', `select * from public.ticket_open($1, 'complaint', 'Generation low since Monday', 'low_generation')`, [CLJ.id]);
const CL_KEYS = 'lead_id,name,phone,area,address,discom,consumer_no,pay_way,job_id,job_no,stage,stage_name,state,jobs,money_due,won_at,last_activity_at,referred_leads,open_tickets';
const clRow = (name) => asOne(name, `select * from public.customer_list where lead_id = $1`, [CLL.id]);
const clCeo = await clRow('Shravan');
const dueNow = (await one(`select coalesce(sum(greatest(amount_due - amount_paid, 0)) filter (where payer = 'customer' and is_due), 0)::numeric(12,2)::text as d
  from public.payment_steps where job_id = $1`, [CLJ.id])).d;
const clWon = (await one(`select won_at from public.leads where id = $1`, [CLL.id])).won_at;
ok('one row per won lead, with the contract\'s columns', Object.keys(clCeo).join(',') === CL_KEYS
  && (await asOne('Shravan', `select count(*)::int as n, count(distinct lead_id)::int as d from public.customer_list`)).n
     === (await one(`select count(*)::int as n from public.leads where status = 'won'`)).n
  && (await asOne('Shravan', `select count(*)::int as n, count(distinct lead_id)::int as d from public.customer_list`)).d
     === (await one(`select count(*)::int as n from public.leads where status = 'won'`)).n, JSON.stringify(Object.keys(clCeo)));
ok('the customer\'s contact and connection', clCeo.name === 'List Customer' && clCeo.phone === '9811190101' && clCeo.area === 'Sikandra'
  && clCeo.address === '12 Civil Lines' && clCeo.discom === 'Torrent Power' && clCeo.consumer_no === 'TP-778812' && clCeo.pay_way === 'own_funds', JSON.stringify(clCeo));
ok('the job with its stage and state, and how many', clCeo.job_id === CLJ.id && clCeo.job_no === CLJ.job_no && clCeo.stage === 'booking'
  && clCeo.stage_name === 'Booking' && clCeo.state === 'active' && clCeo.jobs === 1);
ok('the money due now, as the job\'s money says', Number(clCeo.money_due).toFixed(2) === Number(dueNow).toFixed(2)
  && Number((await asOne('Shravan', `select due_now from public.job_money where job_id = $1`, [CLJ.id])).due_now) === Number(clCeo.money_due), JSON.stringify([clCeo.money_due, dueNow]));
ok('won, last activity, referrals and open tickets', clCeo.won_at.getTime() === clWon.getTime() && clCeo.last_activity_at.getTime() >= clWon.getTime()
  && clCeo.referred_leads === 1 && clCeo.open_tickets === 1, JSON.stringify(clCeo));
await asOne('Aryan', `select * from public.lead_update($1, '{"area": "Civil Lines"}')`, [CLL.id]);
const clOps = await clRow('Mukesh');
ok('the Operations manager, who sees no leads, has the customer from the job and the customer record', clOps && clOps.name === 'List Customer'
  && clOps.phone === '9811190101' && clOps.area === 'Sikandra' && clOps.job_no === CLJ.job_no && Number(clOps.money_due) === Number(clCeo.money_due)
  && clOps.won_at.getTime() === CLJ.booked_at.getTime(), JSON.stringify(clOps));
ok('whoever sees the lead reads its newer details', (await clRow('Shravan')).area === 'Civil Lines' && (await clRow('Aryan')).area === 'Civil Lines');
const clPankaj = await clRow('Pankaj');
ok('someone on the job without money rights sees no money', clPankaj && clPankaj.job_no === CLJ.job_no && clPankaj.money_due === null, JSON.stringify(clPankaj));
ok('another executive does not see the customer', (await asAll('Gaurav', `select 1 from public.customer_list where lead_id = $1`, [CLL.id])).length === 0);
ok('View everything sees every customer with the money', (await clRow('View Only')).money_due !== null
  && await hisCount('Sonveer', 'customer_list') === await hisCount('Shravan', 'customer_list'));
ok('nobody signed out reads it', !(await one(`select has_table_privilege('anon', 'public.customer_list', 'select') as v`)).v);

console.log('\nBuild 15: places (place_save)');
const TP = await asOne('Shravan', `select * from public.place_save(null, 'discom', 'Torrent Power office, Sanjay Place', 27.2100, 78.0100, 120)`);
ok('Settings adds a place: kind, name, pin and radius, in use', TP.kind === 'discom' && TP.name === 'Torrent Power office, Sanjay Place'
  && TP.lat === 27.21 && TP.lng === 78.01 && TP.radius_m === 120 && TP.active === true);
const SBI = await asOne('Shravan', `select * from public.place_save(null, 'bank', '  SBI Kamla Nagar ', 27.2200, 78.0300, 100)`);
ok('the name is trimmed', SBI.name === 'SBI Kamla Nagar' && SBI.kind === 'bank');
const SBI2 = await asOne('Shravan', `select * from public.place_save($1, 'bank', 'SBI Kamla Nagar branch', 27.2200, 78.0300, 80, null)`, [SBI.id]);
const SBI3 = await asOne('Shravan', `select * from public.place_save($1, 'bank', 'SBI Kamla Nagar branch', 27.2200, 78.0300, 80, false)`, [SBI.id]);
ok('changed: a new name and radius (a null keeps it in use), then out of use', SBI2.id === SBI.id && SBI2.name === 'SBI Kamla Nagar branch'
  && SBI2.radius_m === 80 && SBI2.active === true && SBI3.active === false);
ok('only Settings saves places', /not_allowed/.test(await err('Aryan', `select public.place_save(null, 'bank', 'X', 27.2, 78.0, 100)`))
  && /not_allowed/.test(await err('Mukesh', `select public.place_save(null, 'bank', 'X', 27.2, 78.0, 100)`)));
ok('values are checked: kind, pin, name, radius; an unknown place', /invalid_value/.test(await err('Shravan', `select public.place_save(null, 'shop', 'X', 27.2, 78.0, 100)`))
  && /invalid_value/.test(await err('Shravan', `select public.place_save(null, 'bank', 'X', 97.2, 78.0, 100)`))
  && /invalid_value/.test(await err('Shravan', `select public.place_save(null, 'bank', 'X', null, 78.0, 100)`))
  && /name_required/.test(await err('Shravan', `select public.place_save(null, 'bank', '   ', 27.2, 78.0, 100)`))
  && /radius_invalid/.test(await err('Shravan', `select public.place_save(null, 'bank', 'X', 27.2, 78.0, 30)`))
  && /radius_invalid/.test(await err('Shravan', `select public.place_save(null, 'bank', 'X', 27.2, 78.0, 2000)`))
  && /not_found/.test(await err('Shravan', `select public.place_save($1, 'bank', 'X', 27.2, 78.0, 100)`, [randomUUID()])));
ok('everyone in the team reads them; nobody writes them directly', (await asAll('Aryan', `select 1 from public.places`)).length === 2
  && /permission denied/.test(await asFails('Shravan', `insert into public.places (kind, name, lat, lng) values ('other', 'X', 27.2, 78.0)`)));
ok('each save is in the activity log', (await one(`select count(*)::int as n from public.activity_log where ref_table = 'places' and action in ('place.added', 'place.changed')`)).n === 4);

console.log('\nBuild 15: the location trail (note 46)');
await db.exec(`update public.settings set value = jsonb_set(value, '{office}',
  '{"name":"Office, Sanjay Place","lat":27.2006,"lng":78.0068,"radius_m":150}') where key = 'attendance'`);
const D1 = '2027-01-12';   // a Tuesday no other test uses
const T = (t) => IST(D1, t);
const sync = (name, at, stops, now = null) => one(`select private.location_sync($1, $2::timestamptz, $3::jsonb, $4::jsonb) as n`,
  [who[name].staff, at, JSON.stringify(stops), now === null ? null : JSON.stringify(now)]).then(r => r.n);
const syncErr = (name, at, stops, now = null) => sync(name, at, stops, now).then(() => ({ message: '' }), e => ({ message: e.message, detail: e.detail }));
const stopAt = ([lat, lng], from, to, area = null) => ({ lat, lng, arrived_at: T(from), left_at: T(to), ...(area ? { area } : {}) });
const P_OFFICE = [27.2007, 78.0069], P_TORRENT = [27.2101, 78.0101], P_SITE = [27.1503, 78.0402], P_BODLA = [27.1900, 77.9800];
const P_FAR = [27.3000, 78.1000], P_SBI = [27.2201, 78.0301];
const SITE = await Lx('Trail Site Customer', '9811190201', 'Aryan', null, { lat: 27.1500, lng: 78.0400 });
const silentTo = async (name) => (await one(`select count(*)::int as n from public.notifications where kind = 'phone_silent' and ref_id = $1`, [who[name].staff])).n;
const approvers = (await one(`select count(*)::int as n from public.staff s where s.active and private.can(s.id, 'attendance.approve')`)).n;
ok('a person who is not tracked sends no trail: not_tracked', /not_tracked/.test(await err('Shravan', `select public.location_sync('[]')`))
  && /not_tracked/.test(await err('Sonveer', `select public.location_sync('[]')`)));
ok('a tracked person not checked in sends none: not_checked_in', /not_checked_in/.test(await err('Ravi (installer)', `select public.location_sync('[]')`))
  && /not_checked_in/.test((await syncErr('Pankaj', T('09:50'), [])).message));
await checkIn('Pankaj', T('09:55'));
await checkIn('Gaurav', T('10:00'));
const tp = async (at, name) => one(`select * from private.trail_people($1) where staff_id = $2`, [at, who[name].staff]);
const p1010 = await tp(T('10:10'), 'Pankaj');
ok('before any batch, the last seen is the check-in, and the phone is not silent yet', p1010.checked_in === true && p1010.silent === false
  && p1010.last_at.getTime() === p1010.check_in_at.getTime() && p1010.place_name === 'Office, Sanjay Place', JSON.stringify(p1010));
const s1025 = await one(`select private.phone_silent_check($1) as n`, [T('10:25')]);
const pBody = await one(`select title, body, to_staff from public.notifications where kind = 'phone_silent' and ref_id = $1 order by created_at, to_staff limit 1`, [who.Pankaj.staff]);
ok('20 minutes with nothing: each approver of attendance hears of each silent phone', s1025.n === 2 * approvers && approvers === 3
  && await silentTo('Pankaj') === 3 && await silentTo('Gaurav') === 3, JSON.stringify([s1025, approvers]));
ok('the push says since when, in plain words', pBody.title === 'Phone silent: Pankaj'
  && pBody.body === 'Nothing from the phone since the check-in at 9:55 am (30 minutes), while checked in.', JSON.stringify(pBody));
ok('never to the person, and once an hour', (await one(`select count(*)::int as n from public.notifications where kind = 'phone_silent' and to_staff = ref_id`)).n === 0
  && (await one(`select private.phone_silent_check($1) as n`, [T('10:35')])).n === 0);
const batch1 = [stopAt(P_OFFICE, '08:30', '09:30'), stopAt(P_OFFICE, '09:40', '10:20'), stopAt(P_TORRENT, '10:40', '11:25')];
ok('a batch saves its stops: one that ended before the check-in is left out', await sync('Pankaj', T('11:30'), batch1,
  { lat: P_TORRENT[0], lng: P_TORRENT[1], at: T('11:29') }) === 2);
ok('the same batch again saves nothing new', await sync('Pankaj', T('11:31'), batch1, { lat: P_TORRENT[0], lng: P_TORRENT[1], at: T('11:29') }) === 0);
const stopsOf = async (name) => (await one(`select count(*)::int as n from public.location_stops where staff_id = $1`, [who[name].staff])).n;
const before = await stopsOf('Pankaj');
const bad1 = await syncErr('Pankaj', T('11:32'), [{ lat: 27.2, arrived_at: T('11:00'), left_at: T('11:10') }]);
const bad2 = await syncErr('Pankaj', T('11:32'), [stopAt(P_BODLA, '11:00', '11:10'), stopAt(P_BODLA, '11:20', '11:15')]);
const bad3 = await syncErr('Pankaj', T('11:32'), [stopAt(P_BODLA, '11:00', '11:10')], { lat: 27.2, lng: 78.0, at: 'soon' });
const bad4 = await syncErr('Pankaj', T('11:32'), { stops: [] });
ok('a malformed batch saves nothing: invalid_value with where', bad1.message === 'invalid_value' && bad1.detail === 'p_stops[0]'
  && bad2.message === 'invalid_value' && bad2.detail === 'p_stops[1]' && bad3.detail === 'p_now' && bad4.detail === 'p_stops'
  && await stopsOf('Pankaj') === before, JSON.stringify([bad1, bad2, bad3, bad4]));
const s1140 = await one(`select private.phone_silent_check($1) as n`, [T('11:40')]);
ok('a phone that sent its batch is not silent; the other one, still silent, is told once a day (Build 20, R89)', s1140.n === 0
  && (await tp(T('11:40'), 'Pankaj')).silent === false && (await tp(T('11:40'), 'Gaurav')).silent === true
  && await silentTo('Pankaj') === 3 && await silentTo('Gaurav') === 3);
const batch2 = [stopAt(P_SITE, '11:50', '12:30'), stopAt(P_BODLA, '12:50', '13:10', 'Bodla'), stopAt(P_FAR, '13:30', '13:40'),
  stopAt(P_SBI, '13:45', '13:50', 'Kamla Nagar'), stopAt(P_OFFICE, '13:55', '14:30')];
ok('a batch without the position now: its stops are saved', await sync('Pankaj', T('14:00'), batch2) === 5);
const farKm = (await one(`select round((private.distance_m($1, $2, 27.2006, 78.0068) / 1000)::numeric, 1)::text as k`, P_FAR)).k;
const pday = await asAll('Pankaj', `select place_name, place_kind, place_id, lead_id, day::text as day, (arrived_at at time zone 'Asia/Kolkata')::time::text as a,
  (left_at at time zone 'Asia/Kolkata')::time::text as l from public.location_day(null, $1::date)`, [D1]);
const want = [
  ['Office, Sanjay Place', 'office', '09:55:00', '10:20:00'], ['Torrent Power office, Sanjay Place', 'discom', '10:40:00', '11:25:00'],
  ['Site: Trail Site Customer, Sikandra', 'site', '11:50:00', '12:30:00'], ['Bodla', 'area', '12:50:00', '13:10:00'],
  [`${farKm} km from the office`, 'area', '13:30:00', '13:40:00'], ['Kamla Nagar', 'area', '13:45:00', '13:50:00'],
  ['Office, Sanjay Place', 'office', '13:55:00', '14:00:00']];
ok('the day as stops, in order, each named: the office, a place, a lead\'s site, the area, how far', pday.length === 7
  && pday.every((s, i) => s.place_name === want[i][0] && s.place_kind === want[i][1] && s.a === want[i][2] && s.l === want[i][3] && s.day === D1),
  JSON.stringify(pday.map(s => [s.place_name, s.place_kind, s.a, s.l])));
ok('a stop that began before the check-in starts at it, one ahead of the clock ends now', pday[0].a === '09:55:00' && pday[6].l === '14:00:00');
ok('a place names its stops with its id, a site with its lead; a place out of use names none', pday[1].place_id === TP.id && pday[2].lead_id === SITE.id
  && pday[5].place_id === null && pday.filter(s => s.place_id === SBI.id).length === 0);
const p1405 = await tp(T('14:05'), 'Pankaj');
ok('the last seen is the newest position the phone sent, at the time it came', p1405.last_at.getTime() === (await one(`select $1::timestamptz as t`, [T('14:00')])).t.getTime()
  && p1405.place_name === 'Office, Sanjay Place' && p1405.silent === false, JSON.stringify(p1405));
const s1425 = await one(`select private.phone_silent_check($1) as n`, [T('14:25')]);
const p1425 = await tp(T('14:25'), 'Pankaj');
// on a day it was not told yet, the words say since that time (the morning's notices set aside, then put back)
await db.exec('begin');
await db.query(`delete from public.notifications where kind = 'phone_silent' and ref_id = $1`, [who.Pankaj.staff]);
const s1425b = await one(`select private.phone_silent_check($1) as n`, [T('14:25')]);
const pBody2 = await one(`select body from public.notifications where kind = 'phone_silent' and ref_id = $1 order by created_at desc limit 1`, [who.Pankaj.staff]);
await db.exec('rollback');
ok('silent again 20 minutes after its last batch, since that time; told already today, so no second notice', s1425.n === 0
  && p1425.silent === true && s1425b.n === approvers && await silentTo('Pankaj') === 3
  && pBody2.body === 'Nothing from the phone since 2:00 pm (25 minutes), while checked in.', JSON.stringify([s1425, s1425b, pBody2]));
await checkOut('Pankaj', T('18:50'));
ok('after the check-out: no batch (not_checked_in) and no silent phone', /not_checked_in/.test((await syncErr('Pankaj', T('18:55'), [])).message)
  && (await one(`select private.phone_silent_check($1) as n`, [T('19:00')])).n === 0 && await silentTo('Pankaj') === 3
  && (await tp(T('19:00'), 'Pankaj')).silent === false);
await db.exec('begin');
await db.query(`delete from public.notifications where kind = 'phone_silent'`);
const outside = [(await one(`select private.phone_silent_check($1) as n`, [T('19:30')])).n, (await one(`select private.phone_silent_check($1) as n`, [T('09:58')])).n];
await db.exec('rollback');
ok('outside office hours no notice goes, even for a silent phone (Build 20, R89)', outside[0] === 0 && outside[1] === 0
  && (await tp(T('19:30'), 'Gaurav')).silent === true, JSON.stringify(outside));
ok('the stops are read by the person, Everyone\'s attendance and View everything; not by another executive',
  (await asAll('Aryan', `select 1 from public.location_stops where staff_id = $1`, [who.Pankaj.staff])).length === 0
  && (await asAll('Anjali', `select 1 from public.location_stops where staff_id = $1`, [who.Pankaj.staff])).length === 7
  && (await asAll('View Only', `select 1 from public.location_stops where staff_id = $1`, [who.Pankaj.staff])).length === 7
  && /permission denied/.test(await asFails('Pankaj', `insert into public.location_stops (staff_id, day, lat, lng, place_name, place_kind, arrived_at, left_at)
       values ($1, current_date, 27.2, 78.0, 'X', 'area', now(), now())`, [who.Pankaj.staff])));
ok('location_day: your own day; anyone\'s with Everyone\'s attendance or View everything', /not_allowed/.test(await err('Aryan', `select public.location_day($1, $2::date)`, [who.Pankaj.staff, D1]))
  && (await asAll('Shravan', `select 1 from public.location_day($1, $2::date)`, [who.Pankaj.staff, D1])).length === 7
  && (await asAll('Mukesh', `select 1 from public.location_day($1, $2::date)`, [who.Pankaj.staff, D1])).length === 7
  && (await asAll('View Only', `select 1 from public.location_day($1, $2::date)`, [who.Pankaj.staff, D1])).length === 7);
ok('the signed-in phone sends its batch (Rajkumar, checked in today)', (await asOne('Rajkumar', `select public.location_sync('[]', $1::jsonb) as n`,
  [JSON.stringify({ lat: P_OFFICE[0], lng: P_OFFICE[1], at: new Date(Date.now()).toISOString() })])).n === 0);
const seenRows = await asAll('Shravan', `select * from public.team_last_seen()`);
const sauravSeen = seenRows.find(r => r.staff_id === who.Rajkumar.staff);
ok('team_last_seen: one line per tracked person, with where, when, checked in and silent', Object.keys(seenRows[0]).join(',') === 'staff_id,name,last_at,place_name,checked_in,silent'
  && seenRows.length === (await one(`select count(*)::int as n from public.staff where active and tracked`)).n
  && !seenRows.some(r => [CEO, MUK, SON].includes(r.staff_id))
  && sauravSeen.checked_in === true && sauravSeen.silent === false && sauravSeen.place_name === 'Office, Sanjay Place', JSON.stringify(sauravSeen));
ok('for Everyone\'s attendance and View everything only', /not_allowed/.test(await err('Aryan', `select * from public.team_last_seen()`))
  && (await asAll('View Only', `select * from public.team_last_seen()`)).length === seenRows.length
  && (await asAll('Mukesh', `select * from public.team_last_seen()`)).length === seenRows.length);
// the nightly deletion, on days long before every other test's
const pruneBefore = await one(`select count(*)::int as d, (select count(*)::int from public.location_points where at >= '2026-02-01') as p
  from public.attendance_days`);
await db.query(`insert into public.location_stops (staff_id, day, lat, lng, place_name, place_kind, arrived_at, left_at) values
  ($1, '2026-01-05', 27.2, 78.0, 'Old stop', 'area', '2026-01-05 05:00+00', '2026-01-05 05:30+00'),
  ($1, '2026-01-15', 27.2, 78.0, 'Recent stop', 'area', '2026-01-15 05:00+00', '2026-01-15 05:30+00')`, [who.Pankaj.staff]);
await db.query(`insert into public.location_points (staff_id, at, lat, lng) values ($1, '2026-01-05 05:00+00', 27.2, 78.0), ($1, '2026-01-15 05:00+00', 27.2, 78.0)`, [who.Pankaj.staff]);
await db.query(`insert into public.staff_location (staff_id, last_at, lat, lng, place_name) values ($1, '2026-01-05 05:00+00', 27.2, 78.0, 'Old place')`, [who.Akansha.staff]);
const pruned = await one(`select private.trail_prune($1) as n`, [IST('2026-01-20', '03:30')]);
ok('Settings keep the trail 7 days', (await one(`select value->>'trail_days' as d from public.settings where key = 'attendance'`)).d === '7');
ok('the nightly job deletes stops older than 7 days, with the old points and last seen', pruned.n === 1
  && (await all(`select place_name from public.location_stops where staff_id = $1 and day < '2026-02-01'`, [who.Pankaj.staff])).map(r => r.place_name).join() === 'Recent stop'
  && (await one(`select count(*)::int as n from public.location_points where at < '2026-02-01'`)).n === 1
  && (await all(`select 1 from public.staff_location where staff_id = $1`, [who.Akansha.staff])).length === 0
  && await stopsOf('Pankaj') === 8);
ok('the check-ins and check-outs on the attendance record stay', (await one(`select count(*)::int as d, (select count(*)::int from public.location_points where at >= '2026-02-01') as p
  from public.attendance_days`)).d === pruneBefore.d && (await one(`select count(*)::int as n from public.location_points where at >= '2026-02-01'`)).n === pruneBefore.p);
ok('the places and the trail are in the live feed', ['places', 'location_stops', 'staff_location'].every(t => published.includes(t)));
const newFns = await all(`select has_function_privilege('anon', p.oid, 'execute') as a, has_function_privilege('authenticated', p.oid, 'execute') as s
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname in ('place_save', 'location_sync', 'location_day', 'team_last_seen')`);
ok('the new functions are for staff only', newFns.length === 4 && newFns.every(f => !f.a && f.s));

// ================================================================ Build 15: leads and quotes (docs/build-15.md, 4.3)
{
  const B5 = (t) => IST('2026-12-07', t);   // a Monday
  const proposeSaid = async (name, lead, at, said, result = 'talked') => (await one(
    `select private.lead_next_proposal($1, $2::timestamptz, $3, $4, null, $5) as p`, [who[name].staff, at, lead.id, result, said])).p;

  console.log('\nBuild 15: what the customer said after a Connected call (note 24)');
  const SD1 = await Lx('Said One', '9811590001', 'Gaurav', B5('10:00'));
  const pVisit = await proposeSaid('Gaurav', SD1, B5('10:30'), 'wants_visit');
  ok('wants a visit: the next action is the site visit to book', pVisit.type === 'site_visit' && pVisit.at === null && pVisit.label === 'Book the site visit', JSON.stringify(pVisit));
  const pThink = await proposeSaid('Gaurav', SD1, B5('10:30'), 'thinking');
  ok('thinking it over: a call in 2 days, in office hours, and no visit asked for', pThink.type === 'call' && (await istOf(pThink.at)).startsWith('2026-12-09')
    && pThink.label === 'Call again in 2 days', JSON.stringify(pThink));
  const pLater = await proposeSaid('Gaurav', SD1, B5('10:30'), 'call_later');
  ok('call later: a call on the day the customer gives', pLater.type === 'call' && pLater.at === null && pLater.label === 'Call later', JSON.stringify(pLater));
  const pNot = await proposeSaid('Gaurav', SD1, B5('10:30'), 'not_interested');
  ok('not interested: Nurture for 30 days, which the person may turn into Lost', pNot.close === 'nurture' && pNot.until === '2027-01-06' && !('type' in pNot), JSON.stringify(pNot));
  ok('what the customer said goes with a Connected call only, from the four answers',
    /invalid_value/.test(await fails(`select private.lead_next_proposal($1, $2::timestamptz, $3, 'no_answer', null, 'thinking')`, [who.Gaurav.staff, B5('10:30'), SD1.id]))
    && /invalid_value/.test(await fails(`select private.lead_next_proposal($1, $2::timestamptz, $3, 'talked', null, 'maybe')`, [who.Gaurav.staff, B5('10:30'), SD1.id])));
  ok('a Build 14 phone asks as before, with no answer given', (await asOne('Gaurav', `select public.lead_next_proposal($1) as p`, [SD1.id])).p.type !== undefined
    && (await asOne('Gaurav', `select public.lead_next_proposal(p_lead => $1, p_result => 'talked') as p`, [SD1.id])).p.type === 'site_visit');
  const sd1First = await openTask(SD1, 'first_call');
  await logAt('Gaurav', SD1, B5('10:40'), 'call', 'talked', { task: sd1First.id, details: { said: 'thinking' }, next: { type: 'call', at: pThink.at, proposed: true } });
  const sdLine = await one(`select summary, detail from public.timeline where lead_id = $1 and kind = 'call'`, [SD1.id]);
  const sdOpen = await tasksOf(SD1.id, `and status = 'open'`);
  ok('logged: the line keeps what the customer said', /thinking it over/.test(sdLine.summary) && sdLine.detail.said === 'thinking', JSON.stringify(sdLine));
  ok('and the next action is the call in 2 days: no visit to book', sdOpen.length === 1 && ['follow_up', 'call_back', 'understand_call'].includes(sdOpen[0].kind)
    && (await istOf(sdOpen[0].due_at)).startsWith('2026-12-09'), JSON.stringify(sdOpen));
  ok('what the customer said is refused with any other result', /invalid_value/.test(await fails(
    `select private.lead_log($1, $2::timestamptz, $3, 'call', 'no_answer', null, '{}'::text[], '{"said": "thinking"}'::jsonb, null, null, null)`, [who.Gaurav.staff, B5('10:50'), SD1.id])));

  console.log('\nBuild 15: the Leads list: missing answers, the next action\'s person, landmark and best time (notes 25, 28)');
  const sdRow = () => asOne('Gaurav', `select missing, next_owner_name, landmark, best_time, check_id, check_late from public.lead_list where id = $1`, [SD1.id]);
  const sdRow0 = await sdRow();
  ok('a lead names the qualifying answers still missing, in the order they are asked',
    JSON.stringify(sdRow0.missing) === JSON.stringify(['monthly_bill', 'own_house', 'sanctioned_kw', 'discom', 'pay_way', 'decider', 'decides_by']), JSON.stringify(sdRow0));
  ok('and whose the next action is', sdRow0.next_owner_name === 'Gaurav' && sdRow0.check_id === null && sdRow0.check_late === false, JSON.stringify(sdRow0));
  await asOne('Gaurav', `select * from public.lead_update($1, $2::jsonb)`, [SD1.id, JSON.stringify({ monthly_bill: 2800, own_house: true, discom: 'Torrent Power', pay_way: 'own_funds',
    landmark: 'Opposite the water tank', best_time: 'After 6 pm' })]);
  const sdRow1 = await sdRow();
  ok('answers given leave the list; the landmark and the best time to call are kept', JSON.stringify(sdRow1.missing) === JSON.stringify(['sanctioned_kw', 'decider', 'decides_by'])
    && sdRow1.landmark === 'Opposite the water tank' && sdRow1.best_time === 'After 6 pm', JSON.stringify(sdRow1));
  await asOne('Gaurav', `select * from public.lead_update($1, '{"landmark": " "}')`, [SD1.id]);
  ok('a blank clears the field', (await sdRow()).landmark === null);
  const sla = (await one(`select private.crm()->'sla' as s`)).s;
  ok('Settings hold the limits for quotes and technical checks: one working day each (note 27)', sla.quote_late_minutes === 540 && sla.check_late_minutes === 540, JSON.stringify(sla));

  console.log('\nBuild 15: quote numbers, options and revisions (note 31), the quote\'s file (note 30)');
  const QL = await Lx('Quote Numbers', '9811590002', 'Gaurav', B5('11:00'));
  const qAdd = (lead, data, opt = {}) => one(`select * from private.quote_add($1, $2::timestamptz, $3, $4, $5::jsonb, $6, $7)`,
    [who.Gaurav.staff, opt.at ?? B5('11:10'), lead.id, opt.line ?? null, JSON.stringify(data), opt.option ?? null, opt.replaces ?? null]);
  const put = (path) => db.query(`insert into storage.objects (bucket_id, name) values ('lead-files', $1)`, [path]);   // the file, uploaded first
  const stateOf = async (q) => (await one(`select state from public.quotes where id = $1`, [q.id])).state;
  const q1 = await qAdd(QL, { price: 210000, system_kw: 4 });
  ok('the first quote takes the lead\'s number, with no letter', /^Q-\d{4}$/.test(q1.quote_no) && q1.state === 'current' && q1.option === null && q1.replaces === null,
    JSON.stringify([q1.quote_no, q1.state, q1.option, q1.revision]));
  const q2 = await qAdd(QL, { price: 260000, system_kw: 5 }, { option: 'B', at: B5('11:20') });
  ok('an option goes beside it with its letter; both are current', q2.quote_no === q1.quote_no + ' B' && q2.option === 'B' && q2.state === 'current' && await stateOf(q1) === 'current',
    JSON.stringify([q1.quote_no, q2.quote_no, q2.option]));
  ok('a letter already current is refused', /invalid_value/.test(await fails(`select private.quote_add($1, $2::timestamptz, $3, null, '{"price": 1}'::jsonb, 'B', null)`,
    [who.Gaurav.staff, B5('11:21'), QL.id])));
  const q3 = await qAdd(QL, { price: 255000, system_kw: 5 }, { replaces: q2.id, at: B5('11:30') });
  ok('a revision takes R2, the old one says Replaced, and what changed is worked out by Arka', q3.quote_no === q1.quote_no + ' B R2' && q3.revision === 2 && q3.replaces === q2.id
    && await stateOf(q2) === 'replaced' && q3.state === 'current' && q3.changes === 'price changed',
    JSON.stringify([q3.quote_no, q3.revision, q3.changes, await stateOf(q2)]));
  ok('a quote that is not current cannot be revised; one of another lead is not found',
    /invalid_value/.test(await fails(`select private.quote_add($1, $2::timestamptz, $3, null, '{"price": 1}'::jsonb, null, $4)`, [who.Gaurav.staff, B5('11:31'), QL.id, q2.id]))
    && /quote_not_found/.test(await fails(`select private.quote_add($1, $2::timestamptz, $3, null, '{"price": 1}'::jsonb, null, $4)`, [who.Gaurav.staff, B5('11:31'), SD1.id, q2.id])));
  const HN = await Lx('Hand Number', '9811590003', 'Gaurav', B5('11:00'));
  const h1 = await qAdd(HN, { price: 100000, system_kw: 3 });
  const h2 = await qAdd(HN, { price: 110000, system_kw: 4, quote_no: 'HAND-7' }, { at: B5('11:35') });
  ok('what changed names the size and the price, never typed by hand', /3 kW to 4 kW/.test(h2.changes ?? '') && /price/.test(h2.changes ?? ''), JSON.stringify(h2.changes));
  ok('a number typed by hand (Build 13 and 14 phones) is kept; with nothing named the new quote replaces the current one', h2.quote_no === 'HAND-7' && h2.state === 'current'
    && await stateOf(h1) === 'replaced', JSON.stringify([h1.quote_no, h2.quote_no, await stateOf(h1)]));
  ok('a quote\'s file is uploaded first', /file_required/.test(await fails(`select private.quote_attach($1, $2::timestamptz, $3, $4)`, [who.Gaurav.staff, B5('11:44'), q2.id, `${QL.id}/quotes/q-b.pdf`]) || ''));
  await put(`${QL.id}/quotes/q-b.pdf`);
  const qFile = await one(`select * from private.quote_attach($1, $2::timestamptz, $3, $4)`, [who.Gaurav.staff, B5('11:45'), q2.id, `${QL.id}/quotes/q-b.pdf`]);
  ok('the PDF or a photo of a quote is kept on it, a replaced one too', qFile.file_path === `${QL.id}/quotes/q-b.pdf`, JSON.stringify(qFile.file_path));
  ok('only a PDF or a photo in the lead\'s own quotes folder', /\w/.test(await fails(`select private.quote_attach($1, $2::timestamptz, $3, $4)`, [who.Gaurav.staff, B5('11:46'), q3.id, `${SD1.id}/quotes/x.pdf`]) || '')
    && /\w/.test(await fails(`select private.quote_attach($1, $2::timestamptz, $3, $4)`, [who.Gaurav.staff, B5('11:46'), q3.id, `${QL.id}/quotes/x.exe`]) || ''));
  ok('quote_attach needs the right to make quotes', /not_allowed/.test(await err('Akansha', `select public.quote_attach($1, $2)`, [q3.id, `${QL.id}/quotes/q.pdf`])));

  console.log('\nBuild 15: the technical check alongside the quote (note 26)');
  const tc = await asOne('Gaurav', `select * from public.site_check_ask($1, $2, array['roof_strength'], 'Old roof, please look')`, [QL.id, B5('16:00')]);
  const tcRow = await asOne('Gaurav', `select check_id, check_at, check_owner_name, check_late, next_kind, next_action from public.lead_list where id = $1`, [QL.id]);
  ok('the Leads list shows the open check and who has it; the next action is not the check', tcRow.check_id === tc.id && tcRow.check_owner_name === 'Rajkumar' && tcRow.check_late === false
    && tcRow.next_kind !== 'site_check', JSON.stringify(tcRow));
  const q4 = await qAdd(QL, { price: 205000, system_kw: 4 }, { replaces: q1.id, at: B5('12:00') });
  ok('a quote sent while the check is open is marked Before technical check, and takes the next revision', q4.before_check === true && q4.quote_no === q1.quote_no + ' R2',
    JSON.stringify([q4.quote_no, q4.before_check]));
  ok('a quote made with no check open is not marked', q1.before_check === false && q3.before_check === false);
  const naCheck = async (at) => (await all(`select * from private.needs_attention($1, null, $2::timestamptz)`, [CEO, at])).filter(r => r.lead_id === QL.id && r.kind === 'check_late');
  const naLate = await naCheck(IST('2026-12-08', '16:30'));
  ok('the check is late one working day after its time, in the installer\'s name', (await naCheck(B5('18:00'))).length === 0 && naLate.length === 1 && naLate[0].owner_name === 'Rajkumar',
    JSON.stringify(naLate));
  await asOne('Rajkumar', `select * from public.site_check_record($1, 'feasible_with_changes', 'Needs a raised structure, 6x8', 'Roof is fine')`, [tc.id]);
  const revise = await tasksOf(QL.id, `and status = 'open' and kind = 'quote'`);
  ok('Feasible with changes: the lead\'s owner gets Revise the quote', revise.length === 1 && revise[0].owner_id === who.Gaurav.staff && /^Revise the quote/.test(revise[0].title), JSON.stringify(revise));

  console.log('\nBuild 15: documents before booking, and the 12-month erasure (note 36)');
  for (const f of ['bill.jpg', 'aadhaar-front.jpg', 'pan.jpg']) await put(`${QL.id}/documents/${f}`);
  const dBill = await asOne('Gaurav', `select * from public.lead_document_add($1, 'bill', $2)`, [QL.id, `${QL.id}/documents/bill.jpg`]);
  const dAad = await asOne('Gaurav', `select * from public.lead_document_add($1, 'aadhaar_front', $2)`, [QL.id, `${QL.id}/documents/aadhaar-front.jpg`]);
  ok('a document is kept on a lead before it books', dBill.lead_id === QL.id && dBill.job_id === null && dBill.kind === 'bill' && dAad.lead_id === QL.id, JSON.stringify(dBill));
  ok('only in the lead\'s own folder, and only by those who work the lead', /\w/.test(await err('Gaurav', `select public.lead_document_add($1, 'pan', $2)`, [QL.id, `${SD1.id}/documents/pan.jpg`]))
    && /not_allowed/.test(await err('Aryan', `select public.lead_document_add($1, 'pan', $2)`, [QL.id, `${QL.id}/documents/pan.jpg`])));
  await as('Gaurav', () => db.query(`select public.lead_document_remove($1)`, [dAad.id]));
  ok('and taken off again', (await all(`select 1 from public.documents where id = $1`, [dAad.id])).length === 0);
  const QJ = await one(`select * from private.lead_mark_won($1, $2::timestamptz, $3, 255000, 'own_funds', 5000, 'cash', 'r/ql-token.jpg', null, $4)`, [who.Gaurav.staff, B5('15:00'), QL.id, q3.id]);
  const dJoined = await one(`select id, lead_id, status, file_path from public.documents where job_id = $1 and kind = 'bill'`, [QJ.id]);
  ok('when the lead books, its documents fill the job\'s checklist, with their files', dJoined?.status === 'received' && dJoined.file_path === `${QL.id}/documents/bill.jpg`
    && dJoined.lead_id === QL.id && (await all(`select 1 from public.documents where lead_id = $1 and job_id is null`, [QL.id])).length === 0
    && (await all(`select 1 from public.timeline where job_id = $1 and kind = 'document' and summary like 'From the lead:%'`, [QJ.id])).length === 1, JSON.stringify(dJoined));
  const qStates = await all(`select quote_no, state from public.quotes where lead_id = $1 order by quote_no`, [QL.id]);
  ok('and the quote the customer chose says Booked', qStates.filter(q => q.state === 'booked').length === 1 && await stateOf(q3) === 'booked', JSON.stringify(qStates));
  ok('a job\'s document is not taken off as a lead document', /not_a_lead_document/.test(await err('Gaurav', `select public.lead_document_remove($1)`, [dJoined.id])));
  const RT = await Lx('Old Enquiry', '9811590020', 'Gaurav', IST('2025-10-01', '11:00'));
  await put(`${RT.id}/documents/bill.jpg`);
  await one(`select * from private.lead_document_add($1, $2::timestamptz, $3, 'bill', $4)`, [who.Gaurav.staff, IST('2025-10-02', '11:00'), RT.id, `${RT.id}/documents/bill.jpg`]);
  const due = await all(`select * from private.retention_due($1::timestamptz, 100)`, [B5('02:00')]);
  ok('a lead that never booked is due 12 months after its last activity; a fresh one and a booked one are not',
    due.some(d => d.lead_id === RT.id) && !due.some(d => d.lead_id === SD1.id || d.lead_id === QL.id), JSON.stringify(due.map(d => [d.lead_id === RT.id, d.paths])));
  const erased = (await one(`select private.retention_erase($1, $2::timestamptz, 1) as r`, [RT.id, B5('02:05')])).r;
  const rtAfter = await one(`select name, status, files_erased_at from public.leads where id = $1`, [RT.id]);
  ok('erased: the documents go, the lead and its history stay', (await all(`select 1 from public.documents where lead_id = $1`, [RT.id])).length === 0
    && rtAfter.files_erased_at !== null && rtAfter.name === 'Old Enquiry' && (await all(`select 1 from public.timeline where lead_id = $1`, [RT.id])).length > 0, JSON.stringify([erased, rtAfter]));
  ok('and it is not due again', !(await all(`select * from private.retention_due($1::timestamptz, 100)`, [B5('03:00')])).some(d => d.lead_id === RT.id));
  ok('the erasure answers its own token only', /not_allowed/.test(await fails(`select public.retention_due('wrong-token')`) || ''));

  console.log('\nBuild 15: the Today feed (note 44)');
  const feed = await all(`select * from private.today_feed($1, $2::timestamptz, $3::timestamptz, null, 200)`, [CEO, B5('18:00'), B5('00:00')]);
  ok('what happened today, newest first: new leads, quotes sent, the booking', feed.some(r => r.kind === 'new_lead' && r.lead_id === SD1.id) && feed.some(r => r.kind === 'quote_sent' && r.lead_id === QL.id)
    && feed.some(r => r.kind === 'booking' && r.lead_id === QL.id && r.job_id === QJ.id) && feed.every((r, i) => i === 0 || new Date(feed[i - 1].at) >= new Date(r.at)),
    JSON.stringify(feed.slice(0, 8).map(r => [r.kind, r.title, r.line, r.staff_name])));
  const feedG = await all(`select * from private.today_feed($1, $2::timestamptz, $3::timestamptz, $4, 200)`, [CEO, B5('18:00'), B5('00:00'), who.Gaurav.staff]);
  ok('one person\'s only, when asked', feedG.length > 0 && feedG.every(r => r.staff_id === who.Gaurav.staff));
  ok('for the CEO and View everything only', /not_allowed/.test(await err('Gaurav', `select * from public.today_feed()`))
    && Array.isArray(await asAll('View Only', `select * from public.today_feed()`)) && Array.isArray(await asAll('Shravan', `select * from public.today_feed()`)));

  console.log('\nBuild 15: the lead intake for the website and Make.com (sprint 3b)');
  const intake = async (at, p) => (await one(`select private.lead_intake($1::timestamptz, $2::jsonb) as r`, [at, JSON.stringify(p)])).r;
  const in1 = await intake(B5('13:00'), { name: 'Intake One', phone: '+91 98115-90010', area: 'Kamla Nagar', source: 'meta_form', campaign: 'Diwali', ad: 'Reel 3',
    utm: { utm_source: 'facebook' }, form: { bill: '3000 to 5000' } });
  const inLead = await one(`select * from public.leads where id = $1`, [in1.lead_id]);
  ok('a new number is a new lead with the telecaller and her first call, with the ad\'s tags', in1.repeat === false && inLead.source === 'meta_form' && inLead.phones[0] === '9811590010'
    && inLead.telecaller_id !== null && inLead.owner_id === null && inLead.campaign === 'Diwali' && inLead.ad === 'Reel 3' && inLead.utm.utm_source === 'facebook'
    && (await tasksOf(in1.lead_id)).some(t => t.kind === 'first_call' && t.owner_id === inLead.telecaller_id), JSON.stringify([in1, inLead.source, inLead.telecaller_id, inLead.form_answers]));
  const in2 = await intake(B5('13:30'), { name: 'Intake 1', phone: '9811590010', source: 'website' });
  ok('the same number again is a repeat enquiry on the open lead, not a second lead', in2.repeat === true && in2.lead_id === in1.lead_id && !!in2.enquiry_id
    && (await one(`select count(*)::int as n from public.leads where '9811590010' = any (phones)`)).n === 1, JSON.stringify(in2));
  const in3 = await intake(B5('13:40'), { phone: '9811590011' });
  ok('with no name the lead is called after its source', (await one(`select name from public.leads where id = $1`, [in3.lead_id])).name === 'Website enquiry', JSON.stringify(in3));
  ok('a number that is not a mobile number is refused', /phone_invalid/.test(await fails(`select private.lead_intake($1::timestamptz, '{"name": "X", "phone": "12345"}'::jsonb)`, [B5('13:41')]) || ''));
  const intakeFn = await one(`select has_function_privilege('authenticated', 'public.lead_intake(jsonb)', 'execute') as s, has_function_privilege('anon', 'public.lead_intake(jsonb)', 'execute') as a`);
  ok('the intake is for the service key only', !intakeFn.s && !intakeFn.a, JSON.stringify(intakeFn));

  console.log('\nBuild 15: the quote task says where the quote stands; Revise the quote (note 32)');
  const RQ = await Lx('Quote Steps', '9811590004', 'Gaurav', B5('09:00'));
  await one(`select private.quote_task($1, $2::timestamptz, $3, $1, $4::timestamptz)`, [who.Gaurav.staff, B5('09:10'), RQ.id, B5('17:00')]);
  const prog = async () => (await openTask(RQ, 'quote'))?.progress;
  const p0 = await prog();
  const line = await one(`select * from private.requirement_save($1, $2::timestamptz, $3, null, $4::jsonb, 'call')`,
    [who.Gaurav.staff, B5('09:20'), RQ.id, JSON.stringify({ system_kw: 4, panel_watt: 540 })]);
  const p1 = await prog();
  const rq1 = await qAdd(RQ, { price: 220000, system_kw: 4, status: 'not_sent' }, { line: line.id, at: B5('09:30') });
  const p2 = await prog();
  ok('the quote task follows the three steps: the requirement, the quote, the sending', p0 === 'Requirement to confirm' && p1 === 'Requirement saved, quote to send'
    && p2 === 'Quote made, to send', JSON.stringify([p0, p1, p2]));
  await one(`select * from private.quote_mark_sent($1, $2::timestamptz, $3, null, 'whatsapp')`, [who.Gaurav.staff, B5('09:40'), rq1.id]);
  const afterSend = await tasksOf(RQ.id, `and kind = 'quote'`);
  ok('sent: the quote task is done', afterSend.length === 1 && afterSend[0].status === 'done', JSON.stringify(afterSend));
  await one(`select * from private.requirement_save($1, $2::timestamptz, $3, $4, '{"system_kw": 5}'::jsonb, 'call')`, [who.Gaurav.staff, B5('10:00'), RQ.id, line.id]);
  const rev = await openTask(RQ, 'quote');
  ok('a requirement changed under a sent quote brings the task back as Revise the quote, saying what changed', !!rev && /^Revise the quote: Quote Steps/.test(rev.title)
    && rev.reason === 'Requirement changed: system kw' && rev.progress === 'Requirement changed, quote to revise' && rev.owner_id === who.Gaurav.staff,
    JSON.stringify(rev && [rev.title, rev.reason, rev.progress]));
  const rq2 = await qAdd(RQ, { price: 265000, system_kw: 5 }, { line: line.id, at: B5('10:10') });
  ok('the new quote on that line is its revision, with what changed', rq2.quote_no === rq1.quote_no + ' R2' && rq2.replaces === rq1.id && /4 kW to 5 kW/.test(rq2.changes ?? '')
    && await stateOf(rq1) === 'replaced', JSON.stringify([rq1.quote_no, rq2.quote_no, rq2.changes]));

  console.log('\nBuild 15: survey photos in the lead\'s folder; the new limits in Settings (note 27)');
  const photosOk = async (lead, p) => (await one(`select private.survey_photos_ok($1, $2::jsonb) as ok`, [lead.id, JSON.stringify(p)])).ok;
  ok('survey photos sit in the lead\'s own survey folder', await photosOk(RQ, { roof_corners: [`${RQ.id}/survey/roof-1.jpg`, { path: `${RQ.id}/survey/roof-2.jpg` }] }) === true
    && await photosOk(RQ, { roof_corners: [`${SD1.id}/survey/roof-1.jpg`] }) === false && await photosOk(RQ, { roof_corners: [{ path: `${RQ.id}/documents/x.jpg` }] }) === false);
  const slaNow = (await one(`select private.crm()->'sla' as s`)).s;
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ sla: { ...slaNow, quote_late_minutes: 300, check_late_minutes: 600 } })]);
  const slaSet = (await one(`select private.crm()->'sla' as s`)).s;
  ok('the CEO changes the two limits in Settings', slaSet.quote_late_minutes === 300 && slaSet.check_late_minutes === 600, JSON.stringify(slaSet));
  ok('a limit out of its range is refused, with its key', (await setErr({ sla: { ...slaNow, quote_late_minutes: 0 } })).detail === 'sla.quote_late_minutes');
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ sla: { first_call_minutes: slaNow.first_call_minutes,
    attempt_overdue_minutes: slaNow.attempt_overdue_minutes, outcome_missing_minutes: slaNow.outcome_missing_minutes } })]);
  const slaOld = (await one(`select private.crm()->'sla' as s`)).s;
  ok('a Build 14 phone saves the group without the new limits, and they keep their values', slaOld.quote_late_minutes === 300 && slaOld.check_late_minutes === 600, JSON.stringify(slaOld));
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ sla: slaNow })]);

  console.log('\nBuild 15: View everything on the lead functions (4.3)');
  const vRow = await asOne('View Only', `select access from public.lead_list where id = $1`, [SD1.id]);
  ok('a holder of View everything sees a lead, as view', vRow?.access === 'view', JSON.stringify(vRow));
  ok('and reads anyone\'s My Day and Needs attention', Array.isArray(await asAll('View Only', `select * from public.my_day($1)`, [who.Gaurav.staff]))
    && Array.isArray(await asAll('View Only', `select * from public.needs_attention($1)`, [who.Gaurav.staff])));
  await put(`${SD1.id}/documents/b.jpg`);
  ok('but changes nothing on a lead', /not_allowed/.test(await err('View Only', `select public.lead_update($1, '{"area": "Agra"}')`, [SD1.id]))
    && /not_allowed/.test(await err('View Only', `select public.lead_document_add($1, 'bill', $2)`, [SD1.id, `${SD1.id}/documents/b.jpg`]))
    && /not_allowed/.test(await err('View Only', `select public.quote_add($1, '{"price": 1}')`, [SD1.id])));
}

// ================================================================ Build 15: the job process (docs/build-15.md, 4.2)
{
  // Arka's own steps (the team's own, added in Settings by the tests above, are left out)
  const keysOf = async (job, stage) => (await all(`select recipe_key from public.job_steps where job_id = $1 and stage = $2 and recipe_key not like 'custom\\_%'
    order by position`, [job.id, stage])).map(r => r.recipe_key).join(',');
  const done = async (job, key, value = null, values = null, by = CEO) => one(`select * from private.job_step_done($1, now(), $2, $3, null, null, $4::jsonb)`,
    [by, (await stepRow(job, key)).id, value, values ? JSON.stringify(values) : null]);
  const chk = async (name, job, key, answer, o = {}) => asOne(name, `select * from public.job_step_check($1, $2, $3, $4::date, $5::jsonb)`,
    [(await stepRow(job, key)).id, answer, o.note ?? null, o.next ?? null, o.issue ? JSON.stringify(o.issue) : null]);
  const stepText = (job, key) => one(`select status, owner_id, waiting_on, wait_days, next_check_on::text as next, wait_since is not null as waiting
    from public.job_steps where job_id = $1 and recipe_key = $2`, [job.id, key]);
  const openTaskOf = async (job, key) => one(`select * from public.tasks where ref_table = 'job_steps' and ref_id = $1 and status = 'open'`,
    [(await stepRow(job, key)).id]);
  const errAs = (name, sql, params = []) => as(name, async () => { try { await db.query(sql, params); return {}; } catch (e) { return e; } });

  console.log('\nBuild 15: the steps of a Torrent job, a DVVNL job and a bank loan job (12 and 13 Nov)');
  const LT = await b14Lead('Torrent Steps');
  const JT = await b14Won(LT);
  ok('Torrent, own funds: Registration in its order (the corrections only when needed)',
    await keysOf(JT, 'registration') === 'portal_register,agreement_made,agreement_stamped,agreement_sent,feasibility_report,agreement_approved');
  ok('Net meter: the DCR number, the upload, Torrent\'s survey, the estimate, the meter fitted by Torrent',
    await keysOf(JT, 'net_meter') === 'dcr_number,portal_upload,torrent_survey,estimate_paid,net_meter', await keysOf(JT, 'net_meter'));
  ok('Solar ON: switched on, the JCR made and submitted to Torrent, the last 15%, the handover, referrals',
    await keysOf(JT, 'solar_on') === 'switch_on,jcr_made,jcr_submitted,cash_last_15,handover,referral_ask', await keysOf(JT, 'solar_on'));
  ok('Subsidy: redeemed on the portal, then the central subsidy (CFA), then the UP subsidy',
    await keysOf(JT, 'subsidy') === 'subsidy_redeem,central_subsidy,state_subsidy', await keysOf(JT, 'subsidy'));
  const own = async (job, key) => (await stepRow(job, key)).owner_id;
  ok('who does them: the JCR made by Akansha, submitted by Pankaj; the handover and Torrent\'s survey Pankaj\'s; the redeem Akansha\'s',
    await own(JT, 'jcr_made') === who.Akansha.staff && await own(JT, 'jcr_submitted') === who.Pankaj.staff && await own(JT, 'handover') === who.Pankaj.staff
    && await own(JT, 'torrent_survey') === who.Pankaj.staff && await own(JT, 'subsidy_redeem') === who.Akansha.staff);
  const upProof = (await stepRow(JT, 'portal_upload')).proof;
  ok('the installation details are uploaded from both logins: a checklist of the two',
    upProof.length === 1 && upProof[0].type === 'checklist' && upProof[0].items.map(i => i.key).join(',') === 'vendor_login,consumer_login', JSON.stringify(upProof));

  const LD = await b14Lead('DVVNL Steps');
  await db.query(`update public.leads set discom = 'DVVNL' where id = $1`, [LD.id]);
  const JD = await b14Won(LD);
  ok('DVVNL: the file made, signed by the JE at the customer\'s subdivision and submitted at Kamla Nagar; no survey, no estimate, no meter step',
    await keysOf(JD, 'net_meter') === 'dcr_number,portal_upload,dvvnl_file,dvvnl_file_signed,dvvnl_file_submitted', await keysOf(JD, 'net_meter'));
  ok('DVVNL: no JCR steps in Solar ON (the JCR is in the file); its redeem check comes from the file',
    await keysOf(JD, 'solar_on') === 'switch_on,cash_last_15,handover,referral_ask' && await keysOf(JD, 'subsidy') === 'subsidy_redeem_dvvnl,central_subsidy,state_subsidy',
    [await keysOf(JD, 'solar_on'), await keysOf(JD, 'subsidy')].join(' | '));
  const dFile = await stepRow(JD, 'dvvnl_file');
  ok('the DVVNL file is Akansha\'s: the customer\'s subdivision first, then a checklist of its 10 documents, each with its kind of document',
    dFile.owner_id === who.Akansha.staff && dFile.proof[0].key === 'subdivision' && dFile.proof[0].type === 'text' && dFile.proof[0].required
    && dFile.proof[1].type === 'checklist' && dFile.proof[1].required
    && dFile.proof[1].items.map(i => i.key).join(',') === 'jcr,e_token,feasibility_letter,agreement,aadhaar,empanelment_letter,dcr,acknowledgement_letter,post_photo,bill'
    && dFile.proof[1].items.find(i => i.key === 'feasibility_letter').document_kind === 'feasibility_approval', JSON.stringify(dFile.proof));
  ok('the JE\'s signature and the submission are Pankaj\'s', await own(JD, 'dvvnl_file_signed') === who.Pankaj.staff && await own(JD, 'dvvnl_file_submitted') === who.Pankaj.staff);

  const LL = await b14Lead('Loan Steps');
  const JL = await b14Won(LL, { pay: 'bank_loan', token: 5000, bank: 90000 });
  ok('a loan job: the JanSamarth application, the bank file, its submission, the loan approval, the margin money',
    await keysOf(JL, 'payment') === 'jansamarth_apply,bank_file,bank_file_submitted,loan_sanctioned,loan_balance', await keysOf(JL, 'payment'));
  ok('and the WCR file at the bank once the WCR is signed', (await keysOf(JL, 'net_meter')).endsWith(',net_meter,wcr_bank'), await keysOf(JL, 'net_meter'));
  const bFile = await stepRow(JL, 'bank_file');
  ok('the bank file is Akansha\'s (12 documents); its submission and the approval checks are the executive\'s who won the lead',
    bFile.owner_id === who.Akansha.staff && bFile.proof[0].items.length === 12 && await own(JL, 'bank_file_submitted') === who.Aryan.staff
    && await own(JL, 'loan_sanctioned') === who.Aryan.staff && await own(JL, 'wcr_bank') === who.Aryan.staff);

  console.log('\nBuild 15: the loan job from the feasibility report to the bank\'s approval');
  await asOne('Aryan', `select * from public.loan_save($1, '{"bank": "SBI", "branch": "Kamla Nagar", "officer_name": "Mr. Bhardwaj", "officer_phone": "9837030001", "pre_check": {"cibil": 742}}', true)`, [JL.id]);
  await finishStage(JL.id);
  await done(JL, 'portal_register', 'PMSG/UP/2026/200001');
  await done(JL, 'agreement_made');
  ok('the loan application waits for the feasibility report', !(await openTaskOf(JL, 'jansamarth_apply'))
    && (await errAs('Akansha', `select public.job_step_done($1)`, [(await stepRow(JL, 'jansamarth_apply')).id])).detail === 'feasibility_report');
  await done(JL, 'feasibility_report');
  const jsTask = await openTaskOf(JL, 'jansamarth_apply');
  ok('right after the report it is Akansha\'s task at the JanSamarth portal, while the job is still in Registration',
    jsTask?.owner_id === who.Akansha.staff && (await one(`select stage from public.jobs where id = $1`, [JL.id])).stage === 'registration');
  await done(JL, 'jansamarth_apply');
  ok('the application made: the loan record moves on to the branch', (await one(`select step from public.loans where job_id = $1`, [JL.id])).step === 'branch_visit');
  ok('the bank file waits for the approval of feasibility, one of its 12 documents',
    (await errAs('Akansha', `select public.job_step_done($1)`, [bFile.id])).detail === 'discom_feasibility');
  for (const k of ['agreement_stamped', 'agreement_sent', 'agreement_approved']) await done(JL, k);
  // a holiday on the day the first check would fall on: the check moves to the next working day
  const hol = await dayIST(15);
  const holNew = !(await one(`select exists (select 1 from public.holidays where day = $1::date) as x`, [hol])).x;
  if (holNew) await db.query(`insert into public.holidays (day, name) values ($1::date, 'Test holiday for a first check')`, [hol]);
  await one(`select * from private.job_next_stage($1, now(), $2)`, [CEO, JL.id]);
  const fz = await stepText(JL, 'discom_feasibility');
  const fzTask = await openTaskOf(JL, 'discom_feasibility');
  ok('a check starts as a wait: on the portal, since now, first check in its days on a working day, a check task on that day',
    fz.waiting && fz.waiting_on === 'PM Surya Ghar portal' && fz.wait_days === 15 && fz.next === await workIST(15) && fz.next > hol
    && fzTask?.kind === 'check' && (await istOf(fzTask.due_at)).startsWith(await workIST(15))
    && (await all(`select 1 from public.timeline where job_id = $1 and kind = 'wait'`, [JL.id])).length === 1, JSON.stringify([fz, fzTask?.kind]));
  if (holNew) await db.query(`delete from public.holidays where day = $1::date`, [hol]);
  ok('only a check step takes a check', /not_a_check_step/.test(await err('Akansha', `select public.job_step_check($1, 'waiting')`, [bFile.id])));
  ok('still waiting needs the next check day, a later one', /next_check_required/.test(await err('Akansha', `select public.job_step_check($1, 'waiting')`,
    [(await stepRow(JL, 'discom_feasibility')).id])) && /date_in_past/.test(await err('Akansha', `select public.job_step_check($1, 'waiting', null, $2::date)`,
    [(await stepRow(JL, 'discom_feasibility')).id, await dayIST(0)])));
  await chk('Akansha', JL, 'discom_feasibility', 'waiting', { note: 'Not on the portal yet', next: await dayIST(3) });
  ok('still waiting: the check moves to the new day, with a wait line', (await stepText(JL, 'discom_feasibility')).next === await dayIST(3)
    && (await istOf((await openTaskOf(JL, 'discom_feasibility')).due_at)).startsWith(await dayIST(3))
    && (await all(`select 1 from public.timeline where job_id = $1 and kind = 'wait'`, [JL.id])).length === 2);
  await chk('Akansha', JL, 'discom_feasibility', 'done', { note: 'Approved on the portal' });
  ok('done: the approval is in and the bank file is Akansha\'s task now', (await stepRow(JL, 'discom_feasibility')).status === 'done'
    && (await openTaskOf(JL, 'bank_file'))?.owner_id === who.Akansha.staff);
  const all12 = bFile.proof[0].items.map(i => i.key);
  const bfTry = (vals) => errAs('Akansha', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [bFile.id, JSON.stringify(vals)]);
  ok('the bank file is done only with every document ticked present', (await bfTry({ documents: all12.slice(0, 11) })).message === 'proof_missing'
    && (await bfTry({ documents: all12.slice(0, 11) })).detail === 'documents');
  ok('a document not on its list is refused', (await bfTry({ documents: [...all12, 'cat_photo'] })).message === 'invalid_value');
  const bfDone = await asOne('Akansha', `select * from public.job_step_done($1, null, null, null, $2::jsonb)`, [bFile.id, JSON.stringify({ documents: [...all12].reverse() })]);
  ok('all 12 ticked: done, kept in the list\'s order', bfDone.status === 'done' && JSON.stringify(bfDone.values.documents) === JSON.stringify(all12));

  console.log('\nBuild 15: outside work at the bank, and Give to (notes 39, 40)');
  const subTask = await openTaskOf(JL, 'bank_file_submitted');
  const aryanOut = await asAll('Aryan', `select * from public.outside_work()`);
  const subRow = aryanOut.find(r => r.task_id === subTask?.id);
  ok('the submission is Aryan\'s outside task at the branch, with what to carry', subRow?.place_key === 'bank:SBI|Kamla Nagar' && subRow.place_name === 'SBI, Kamla Nagar'
    && subRow.carry === 'The bank file' && aryanOut.every(r => r.owner_id === who.Aryan.staff), JSON.stringify(subRow));
  const bw = await one(`select private.bank_branch_words('SBI', 'SBI Khandari') a, private.bank_branch_words('SBI', 'Kamla Nagar') b,
                               private.bank_branch_words(' SBI ', ' ') c, private.bank_branch_words(null, null) d`);
  ok('a branch typed with its bank is not said twice', bw.a === 'SBI Khandari' && bw.b === 'SBI, Kamla Nagar' && bw.c === 'SBI' && bw.d === null, JSON.stringify(bw));
  ok('Give to is for the three roles only', /not_allowed/.test(await err('Aryan', `select public.task_give($1, $2, 'busy')`, [subTask.id, who.Gaurav.staff])));
  ok('with a reason from the list', /invalid_value/.test(await err('Akansha', `select public.task_give($1, $2, 'lazy')`, [subTask.id, who.Gaurav.staff])));
  ok('and only an outside task', /not_an_outside_task/.test(await err('Akansha', `select public.task_give($1, $2, 'busy')`,
    [(await openTaskOf(JT, 'scan_documents')).id, who.Gaurav.staff])));
  const gave = (await asOne('Akansha', `select public.task_give($1, $2, 'going_there') as n`, [subTask.id, who.Gaurav.staff])).n;
  ok('given to Gaurav, already going there: the task and its step are his, a given line, and both are told', gave === 1
    && (await one(`select owner_id from public.tasks where id = $1`, [subTask.id])).owner_id === who.Gaurav.staff
    && await own(JL, 'bank_file_submitted') === who.Gaurav.staff
    && (await one(`select summary from public.timeline where job_id = $1 and kind = 'given'`, [JL.id]))?.summary.endsWith('already going there')
    && (await all(`select to_staff from public.notifications where kind = 'task_given' and ref_id = $1`, [subTask.id])).length === 2);
  ok('everyone reads their own outside work; the three roles anyone\'s', /not_allowed/.test(await err('Aryan', `select * from public.outside_work($1)`, [who.Gaurav.staff]))
    && (await asAll('Akansha', `select * from public.outside_work($1)`, [who.Gaurav.staff])).some(r => r.task_id === subTask.id));
  await asOne('Gaurav', `select * from public.job_step_done($1)`, [(await stepRow(JL, 'bank_file_submitted')).id]);
  const ls = await stepText(JL, 'loan_sanctioned');
  ok('submitted: the loan approval is a wait on the branch and its officer, expected to take up to 30 days, first check in 7, with Aryan',
    ls.waiting && ls.waiting_on === 'SBI, Kamla Nagar (Mr. Bhardwaj, 9837030001)' && ls.wait_days === 30 && ls.next === await workIST(7) && ls.owner_id === who.Aryan.staff
    && (await one(`select step from public.loans where job_id = $1`, [JL.id])).step === 'sanction', JSON.stringify(ls));
  await asOne('Aryan', `select * from public.loan_save($1, $2::jsonb)`, [JL.id, JSON.stringify({ officer_name: 'Mrs. Saxena', officer_phone: '9837030002' })]);
  ok('the loan\'s officer changes: the running wait names the new one; the lines already written keep the old',
    (await stepText(JL, 'loan_sanctioned')).waiting_on === 'SBI, Kamla Nagar (Mrs. Saxena, 9837030002)'
    && (await all(`select 1 from public.timeline where job_id = $1 and kind = 'wait' and summary like '%Mr. Bhardwaj%'`, [JL.id])).length === 1);
  await asOne('Aryan', `select * from public.loan_save($1, $2::jsonb)`, [JL.id, JSON.stringify({ officer_name: 'Mr. Bhardwaj', officer_phone: '9837030001' })]);

  console.log('\nBuild 15: issues found at the bank (note 42), and a rejected loan');
  await chk('Aryan', JL, 'loan_sanctioned', 'issue', { issue: { source: 'bank', type: 'co_applicant', note: 'The branch wants a co-applicant' } });
  const i1 = await one(`select *, due_on::text as due from public.issues where step_id = $1`, [(await stepRow(JL, 'loan_sanctioned')).id]);
  ok('the bank asked for something: an issue for the executive who gets it from the customer, due in 3 days (a working day), holding the step',
    i1.fixer_id === who.Aryan.staff && i1.holds_step && i1.status === 'open' && i1.due === await workIST(3) && i1.source === 'bank'
    && !(await openTaskOf(JL, 'loan_sanctioned')), JSON.stringify(i1));
  ok('the fixer has it as a task', (await one(`select owner_id, kind from public.tasks where ref_table = 'issues' and ref_id = $1 and status = 'open'`, [i1.id]))?.kind === 'issue');
  ok('on hold: no Still waiting, no Done (issue_open)', /issue_open/.test(await err('Aryan', `select public.job_step_check($1, 'waiting', null, $2::date)`,
    [(await stepRow(JL, 'loan_sanctioned')).id, await dayIST(2)])) && /issue_open/.test(await err('Shravan', `select public.job_step_done($1)`, [(await stepRow(JL, 'loan_sanctioned')).id])));
  ok('an issue is given by the three roles only', /not_allowed/.test(await err('Aryan', `select public.issue_give($1, $2, 'busy')`, [i1.id, who.Gaurav.staff])));
  await asOne('Akansha', `select * from public.issue_give($1, $2, 'free_today')`, [i1.id, who.Gaurav.staff]);
  ok('given: Gaurav fixes it now', (await one(`select fixer_id from public.issues where id = $1`, [i1.id])).fixer_id === who.Gaurav.staff
    && (await one(`select owner_id from public.tasks where ref_table = 'issues' and ref_id = $1 and status = 'open'`, [i1.id])).owner_id === who.Gaurav.staff);
  ok('resolved with a note or a photo', /note_required/.test(await err('Gaurav', `select public.issue_resolve($1, ' ')`, [i1.id])));
  await asOne('Gaurav', `select * from public.issue_resolve($1, 'Son added as co-applicant at the branch')`, [i1.id]);
  const back = await openTaskOf(JL, 'loan_sanctioned');
  ok('resolved: the step is free and Aryan checks again now', (await one(`select status from public.issues where id = $1`, [i1.id])).status === 'resolved'
    && back?.owner_id === who.Aryan.staff && back.kind === 'check' && (await istOf(back.due_at)).startsWith(await dayIST(0)), JSON.stringify(back));
  ok('rejected needs the reason', /reason_required/.test(await err('Aryan', `select public.job_step_check($1, 'rejected')`, [(await stepRow(JL, 'loan_sanctioned')).id])));
  await chk('Aryan', JL, 'loan_sanctioned', 'rejected', { note: 'CIBIL below the branch limit' });
  ok('rejected: the application, the bank file and its submission open again; the loan record goes back to JanSamarth',
    (await all(`select recipe_key from public.job_steps where job_id = $1 and recipe_key in ('jansamarth_apply', 'bank_file', 'bank_file_submitted') and status = 'todo'`, [JL.id])).length === 3
    && (await one(`select step from public.loans where job_id = $1`, [JL.id])).step === 'jan_samarth'
    && (await openTaskOf(JL, 'jansamarth_apply'))?.owner_id === who.Akansha.staff && !(await openTaskOf(JL, 'loan_sanctioned'))
    && !(await stepText(JL, 'loan_sanctioned')).waiting);
  await done(JL, 'jansamarth_apply');
  await done(JL, 'bank_file', null, { documents: all12 });
  await done(JL, 'bank_file_submitted');
  await chk('Aryan', JL, 'loan_sanctioned', 'done', { note: 'Sanctioned' });
  ok('applied again and approved: the step is done, the loan record past the sanction', (await stepRow(JL, 'loan_sanctioned')).status === 'done'
    && (await one(`select step from public.loans where job_id = $1`, [JL.id])).step === 'wcr_bank_visit');

  console.log('\nBuild 15: Torrent Registration, a trip to the Torrent office (note 40)');
  const LT2 = await b14Lead('Torrent Trip');
  const JT2 = await b14Won(LT2);
  let regNo = 300;
  for (const j of [JT, JT2]) {
    await finishStage(j.id);
    await done(j, 'portal_register', `PMSG/UP/2026/${++regNo}`);
    await done(j, 'agreement_made');
  }
  const stT = await openTaskOf(JT, 'agreement_stamped'), stT2 = await openTaskOf(JT2, 'agreement_stamped');
  const pOut = await asAll('Pankaj', `select * from public.outside_work()`);
  ok('Outside work: Pankaj\'s two stamp tasks at the Torrent office, each with what to carry',
    [stT.id, stT2.id].every(id => pOut.some(r => r.task_id === id && r.place_key === 'torrent_office' && r.place_name === 'Torrent office' && r.carry === 'The agreement')),
    JSON.stringify(pOut.map(r => [r.step_title, r.place_key, r.carry])));
  const along = await asAll('Pankaj', `select * from public.outside_along($1)`, [stT.id]);
  ok('take along: the other open task at the same place', along.some(r => r.task_id === stT2.id) && !along.some(r => r.task_id === stT.id));
  const day1 = await dayIST(1);
  ok('a trip is not in the past, and holds tasks of its place only', /date_in_past/.test(await err('Pankaj', `select public.trip_plan($1, 'torrent_office', $2::date, $3::uuid[])`,
    [who.Pankaj.staff, await dayIST(-1), [stT.id]])) && /not_an_outside_task/.test(await err('Pankaj', `select public.trip_plan($1, 'dvvnl_office', $2::date, $3::uuid[])`,
    [who.Pankaj.staff, day1, [stT.id]])));
  ok('a trip for someone else: the three roles only', /not_allowed/.test(await err('Aryan', `select public.trip_plan($1, 'torrent_office', $2::date, $3::uuid[])`,
    [who.Pankaj.staff, day1, [stT.id]])));
  const trip = await asOne('Pankaj', `select * from public.trip_plan($1, 'torrent_office', $2::date, $3::uuid[])`, [who.Pankaj.staff, day1, [stT.id]]);
  const trip2 = await asOne('Pankaj', `select * from public.trip_plan($1, 'torrent_office', $2::date, $3::uuid[])`, [who.Pankaj.staff, day1, [stT2.id]]);
  ok('Pankaj plans tomorrow\'s trip; planning again adds to the same trip, with a trip line on each job', trip.status === 'planned' && trip2.id === trip.id
    && (await all(`select 1 from public.trip_tasks where trip_id = $1 and task_id = any ($2::uuid[])`, [trip.id, [stT.id, stT2.id]])).length === 2
    && (await asAll('Pankaj', `select trip_id from public.outside_work() where task_id = $1`, [stT.id]))[0]?.trip_id === trip.id
    && (await all(`select 1 from public.timeline where kind = 'trip' and job_id = any ($1::uuid[])`, [[JT.id, JT2.id]])).length === 2);
  await asOne('Pankaj', `select * from public.job_step_done($1)`, [(await stepRow(JT, 'agreement_stamped')).id]);
  const tripDone = await asOne('Pankaj', `select * from public.trip_done($1)`, [trip.id]);
  ok('the trip done: each job says how much was done there; the task not done keeps its own date', tripDone.status === 'done'
    && (await one(`select count(*)::int as n from public.timeline where job_id = $1 and kind = 'trip' and summary like '%1 of 1 done here'`, [JT.id])).n === 1
    && (await one(`select count(*)::int as n from public.timeline where job_id = $1 and kind = 'trip' and summary like '%0 of 1 done here'`, [JT2.id])).n === 1
    && (await openTaskOf(JT2, 'agreement_stamped'))?.id === stT2.id && /trip_not_open/.test(await err('Pankaj', `select public.trip_done($1)`, [trip.id])));
  ok('the trips are read by the person and the three roles, not by others', (await asAll('Pankaj', `select 1 from public.trips where id = $1`, [trip.id])).length === 1
    && (await asAll('Akansha', `select 1 from public.trip_tasks where trip_id = $1 and task_id = any ($2::uuid[])`, [trip.id, [stT.id, stT2.id]])).length === 2
    && (await asAll('Aryan', `select 1 from public.trips where id = $1`, [trip.id])).length === 0);

  console.log('\nBuild 15: the job\'s team and its installation lead (note 29)');
  await addPerson('Vishal', 'installer');
  ok('the installation lead is picked by Every job, from the installers', /not_allowed/.test(await err('Aryan', `select public.job_set_installation_lead($1, $2)`, [JT.id, who.Vishal.staff]))
    && /invalid_value/.test(await err('Shravan', `select public.job_set_installation_lead($1, $2)`, [JT.id, who.Aryan.staff])));
  await asOne('Shravan', `select * from public.job_set_installation_lead($1, $2)`, [JT.id, who.Vishal.staff]);
  ok('picked: the installation steps are Vishal\'s, with a line on the job', await own(JT, 'serials') === who.Vishal.staff && await own(JT, 'install') === who.Vishal.staff
    && (await one(`select count(*)::int as n from public.timeline where job_id = $1 and kind = 'person' and summary like 'Installation lead: Vishal%'`, [JT.id])).n === 1);
  const team = await asAll('Shravan', `select * from public.job_team($1)`, [JT.id]);
  ok('the team ahead of time: Installation with Vishal (picked for this job), the DISCOM work with Pankaj (the rule), the executive (the job\'s own)',
    team.some(t => t.stage === 'installation' && t.role_key === 'installation_lead' && t.staff_id === who.Vishal.staff && t.source === 'job')
    && team.some(t => t.stage === 'registration' && t.role_key === 'inventory' && t.staff_name === 'Pankaj' && t.source === 'rule')
    && team.some(t => t.role_key === 'sales_exec' && t.staff_id === who.Aryan.staff && t.source === 'job')
    && team.every(t => t.stage_name), JSON.stringify(team.map(t => [t.stage, t.role_key, t.staff_name, t.source])));
  ok('a role nobody holds goes to the CEO', (await one(`select private.first_with_role('bank_coordinator') as s`)).s === CEO);
  ok('the team is read by whoever sees the job', /not_allowed/.test(await err('Gaurav', `select * from public.job_team($1)`, [JT.id])));

  console.log('\nBuild 15: the status card on a won lead, and passing a message (13 Nov)');
  const card = await asAll('Aryan', `select *, next_on::text as next from public.lead_job_status($1)`, [LT.id]);
  ok('the card: the job\'s stage, what is happening now and whose it is, with the phone and the next day',
    card.length === 1 && card[0].job_no === JT.job_no && card[0].stage === 'registration' && card[0].stage_name === 'Registration'
    && card[0].now_text === 'Stamped agreement uploaded on the portal' && card[0].owner_id === who.Akansha.staff && card[0].next !== null, JSON.stringify(card));
  ok('not for someone who does not see the lead', /not_allowed/.test(await err('Rajkumar', `select * from public.lead_job_status($1)`, [LT.id])));
  ok('a message needs its words', /note_required/.test(await err('Aryan', `select public.job_message($1, ' ')`, [JT.id])));
  const msg = await asOne('Aryan', `select * from public.job_message($1, $2)`, [JT.id, 'The customer asks when the agreement goes up']);
  ok('a message goes to whoever has the job now, as a task for today, with a line on the job and the lead',
    msg.kind === 'message' && msg.owner_id === who.Akansha.staff && msg.reason === 'The customer asks when the agreement goes up'
    && (await all(`select 1 from public.timeline where job_id = $1 and lead_id = $2 and kind = 'message'`, [JT.id, LT.id])).length === 1);
  const hold = await asOne('Pankaj', `select * from public.issue_raise($1, $2, 'discom', 'other', 'Torrent wants the old bill as well')`,
    [JT2.id, (await stepRow(JT2, 'agreement_stamped')).id]);
  ok('an issue on a step: the step\'s owner fixes what is not the customer\'s or a wrong document; the step is on hold',
    hold.fixer_id === who.Pankaj.staff && hold.holds_step && !(await openTaskOf(JT2, 'agreement_stamped')));
  const card2 = await asAll('Aryan', `select * from public.lead_job_status($1)`, [LT2.id]);
  ok('the card says the job is on hold, and why', card2[0]?.now_text === 'On hold: Other (DISCOM objection), Agreement stamped at Torrent or DVVNL', JSON.stringify(card2));
  const small = await asOne('Akansha', `select * from public.issue_raise($1, $2, 'ours', 'document_wrong', 'Wrong photo uploaded', '[]', null, null, false)`,
    [JT.id, (await stepRow(JT, 'feasibility_report')).id]);
  ok('a small issue: the wrong document to the document coordinator, and the step is not held', small.fixer_id === who.Akansha.staff && !small.holds_step
    && (await openTaskOf(JT, 'feasibility_report'))?.status === 'open');
  ok('called off by whoever raised it, with the reason', /reason_required/.test(await err('Akansha', `select public.issue_cancel($1, '')`, [small.id]))
    && (await asOne('Akansha', `select * from public.issue_cancel($1, 'Raised on the wrong job')`, [small.id])).status === 'cancelled');

  console.log('\nBuild 15: the Jobs side of Needs attention (note 43)');
  await db.query(`update public.tasks set due_at = now() - interval '3 days' where id = $1`, [(await openTaskOf(JT, 'feasibility_report')).id]);
  const LW = await b14Lead('Waiting Customer');
  const JW = await b14Won(LW);
  await finishStage(JW.id);
  await done(JW, 'portal_register', 'PMSG/UP/2026/400001');
  await finishStage(JW.id);
  await db.query(`update public.job_steps set wait_since = now() - interval '20 days', next_check_on = private.local_day(now()) + 1
                   where job_id = $1 and recipe_key = 'discom_feasibility'`, [JW.id]);
  const att = await asAll('Akansha', `select * from public.job_attention()`);
  const late = att.find(a => a.kind === 'step_late' && a.job_id === JT.id && a.step_title === 'Feasibility report with the survey photos (bank quotation on loan jobs)');
  ok('a late step, under its person, with how late', late?.owner_name === 'Akansha' && late.late_days === 3 && /^Due /.test(late.detail), JSON.stringify(late));
  const wait = att.find(a => a.kind === 'wait_overdue' && a.job_id === JW.id);
  ok('a wait past its expected days, though its check is tomorrow', wait?.late_days === 5 && /^Waiting on PM Surya Ghar portal for 20 days; expected 15$/.test(wait.detail)
    && wait.owner_id === who.Akansha.staff, JSON.stringify(wait));
  const io = att.find(a => a.kind === 'issue_open' && a.job_id === JT2.id);
  ok('an open issue, with its fixer, its type and how long it has been open', io?.owner_id === who.Pankaj.staff && /^Other \(DISCOM objection\), open 0 days: Torrent wants/.test(io.detail),
    JSON.stringify(io));
  ok('read by Every job, View everything and Give tasks; not by an executive', /not_allowed/.test(await err('Aryan', `select * from public.job_attention()`))
    && (await asAll('View Only', `select * from public.job_attention()`)).length === att.length && (await asAll('Shravan', `select * from public.job_attention()`)).length === att.length);

  console.log('\nBuild 15: a job already running on switch-over day (note 49)');
  const LI = await b14Lead('Running Before Arka');
  ok('a running job is entered by Settings only, at a known stage', /not_allowed/.test(await err('Aryan', `select public.job_import($1, 'installation', '{}')`, [LI.id]))
    && /stage_unknown/.test(await err('Shravan', `select public.job_import($1, 'moon', '{}')`, [LI.id])));
  const won = { price: 200000, pay_way: 'own_funds', token: 5000, token_mode: 'cash', receipt_path: 'r/old-token.jpg' };
  const receipts = [{ amount: 65000, mode: 'upi', kind: 'milestone', details: { reference: 'UPI-OLD-1' }, received_on: await dayIST(-30) },
                    { amount: 100000, mode: 'bank_transfer', kind: 'milestone', details: { reference: 'NEFT-OLD-2' }, received_on: await dayIST(-10) }];
  const JI = await asOne('Shravan', `select * from public.job_import($1, 'installation', $2::jsonb, $3::jsonb, 'Started in October')`,
    [LI.id, JSON.stringify(won), JSON.stringify(receipts)]);
  ok('entered at Installation: every step before it is marked Done before Arka', JI.stage === 'installation'
    && (await one(`select count(*)::int as n from public.job_steps where job_id = $1 and private.job_stage_pos(stage) < private.job_stage_pos('installation') and status = 'todo'`, [JI.id])).n === 0
    && (await one(`select count(*)::int as n from public.job_steps where job_id = $1 and note = 'Done before Arka'`, [JI.id])).n >= 10);
  const iPlan = await planOf(JI);
  ok('its money is in on the days it came and verified: the dues up to dispatch are clear', iPlan === 'token:5000:5000 booking:65000:65000 before_dispatch:100000:100000 after_installation:30000:0'
    && (await one(`select count(*)::int as n from public.collections where job_id = $1 and state = 'verified'`, [JI.id])).n === 3
    && (await one(`select private.dues_clear($1, 'payment') as v`, [JI.id])).v, iPlan);
  ok('the installation steps are open with their tasks; nothing from the booking was left open', (await openTaskOf(JI, 'dispatch'))?.status === 'open'
    && (await all(`select 1 from public.tasks t join public.job_steps s on s.id = t.ref_id where t.job_id = $1 and t.status = 'open' and s.stage <> 'installation'`, [JI.id])).length === 0);

  console.log('\nBuild 15: the DVVNL file, from the subdivision\'s JE to the division office at Kamla Nagar (14 Nov)');
  const LDV = await b14Lead('DVVNL File Trip');
  await db.query(`update public.leads set discom = 'DVVNL' where id = $1`, [LDV.id]);
  const JDV = await asOne('Shravan', `select * from public.job_import($1, 'net_meter', $2::jsonb, '[]'::jsonb, 'Installed in October')`,
    [LDV.id, JSON.stringify({ price: 180000, pay_way: 'own_funds', token: 5000, token_mode: 'cash', receipt_path: 'r/dv-token.jpg' })]);
  await done(JDV, 'dcr_number', '1234567890123477');
  await done(JDV, 'portal_upload', null, { uploaded: ['vendor_login', 'consumer_login'] });
  const dvDocs = ['jcr', 'e_token', 'feasibility_letter', 'agreement', 'aadhaar', 'empanelment_letter', 'dcr', 'acknowledgement_letter', 'post_photo', 'bill'];
  const noSub = await errAs('Akansha', `select public.job_step_done($1, null, null, null, $2::jsonb)`, [(await stepRow(JDV, 'dvvnl_file')).id,
    JSON.stringify({ documents: dvDocs })]);
  ok('the file is not done without the customer\'s subdivision', /proof_missing|value_required/.test(noSub.message ?? ''), noSub.message);
  await done(JDV, 'dvvnl_file', null, { subdivision: ' Shahganj ', documents: dvDocs }, who.Akansha.staff);
  ok('done: the job keeps the subdivision', (await one(`select discom_subdivision from public.jobs where id = $1`, [JDV.id])).discom_subdivision === 'Shahganj');
  const signTask = await openTaskOf(JDV, 'dvvnl_file_signed');
  const signRow = (await asAll('Pankaj', `select * from public.outside_work()`)).find(r => r.task_id === signTask?.id);
  ok('the JE\'s sign is Pankaj\'s outside task at that subdivision, with the file to carry', signRow?.place_key === 'dvvnl_sub:Shahganj'
    && signRow.place_name === 'DVVNL Shahganj subdivision' && signRow.carry === 'The DVVNL file', JSON.stringify(signRow));
  await done(JDV, 'dvvnl_file_signed', null, null, who.Pankaj.staff);
  const submitTask = await openTaskOf(JDV, 'dvvnl_file_submitted');
  const subRowDv = (await asAll('Pankaj', `select * from public.outside_work()`)).find(r => r.task_id === submitTask?.id);
  ok('signed: the submission is at the division office, Kamla Nagar, with the signed file', subRowDv?.place_key === 'dvvnl_division'
    && subRowDv.place_name === 'DVVNL division office, Kamla Nagar' && subRowDv.carry === 'The DVVNL file signed by the JE', JSON.stringify(subRowDv));
  ok('Give to takes the DVVNL places as DISCOM work', (await asOne('Akansha', `select public.task_give($1, $2, 'going_there', 'job_discom') as n`,
    [(await openTaskOf(JDV, 'dvvnl_file_submitted')).id, who.Gaurav.staff])).n === 1);
  await done(JDV, 'dvvnl_file_submitted', null, null, who.Gaurav.staff);
  ok('submitted: nothing left in Net meter (no survey, no estimate), and the redeem check on the portal starts',
    (await one(`select count(*)::int as n from public.job_steps where job_id = $1 and stage = 'net_meter' and status = 'todo'`, [JDV.id])).n === 0
    && (await stepText(JDV, 'subsidy_redeem_dvvnl')).waiting_on === 'PM Surya Ghar portal');
  ok('a subdivision not known yet reads as such', (await one(`select private.place_name('dvvnl_sub:') as n`)).n === 'DVVNL subdivision (ask the customer)');

  console.log('\nBuild 15: View everything changes nothing in the job process');
  const voWrites = [
    ['check', `select public.job_step_check($1, 'waiting', null, $2::date)`, [(await stepRow(JW, 'discom_feasibility')).id, await dayIST(4)]],
    ['issue', `select public.issue_raise($1, null, 'ours', 'other', 'x')`, [JW.id]],
    ['give', `select public.task_give($1, $2, 'busy')`, [stT2.id, who.Pankaj.staff]],
    ['trip', `select public.trip_plan($1, 'torrent_office', $2::date, $3::uuid[])`, [who.Pankaj.staff, day1, [stT2.id]]],
    ['lead', `select public.job_set_installation_lead($1, $2)`, [JW.id, who.Vishal.staff]],
    ['message', `select public.job_message($1, 'x')`, [JW.id]],
    ['import', `select public.job_import($1, 'installation', '{}')`, [LW.id]],
  ];
  const voDid = [];
  for (const who_ of ['View Only', 'Sonveer']) for (const [label, sql, params] of voWrites) {
    const e = await err(who_, sql, params);
    if (!/not_allowed/.test(e || '')) voDid.push(`${who_} ${label}: ${e || 'went through'}`);
  }
  ok('the Founder and View everything are refused every change: check, issue, give, trip, lead, message, import', voDid.length === 0, JSON.stringify(voDid));
}

console.log('\nBuild 16: the lead rating, Hot, Warm or Cold (part D1, solution section 2)');
{
  const mk = (name, phone, details) => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, JSON.stringify(details)]);
  const talk = async (lead, tags = []) => asOne('Anjali', `select * from public.lead_log_call($1, 'talked', null, $2::text[], $3)`, [lead, tags, await atDay(2, '11:00')]);
  const rate = (lead) => one(`select rating, rating_why, last_talk_at, dots from public.leads where id = $1`, [lead]);
  const backdate = async (lead, days) => {
    await one(`update public.timeline set at = now() - make_interval(days => $2) where lead_id = $1 and kind = 'call' and result = 'talked'`, [lead, days]);
    await one(`select private.lead_refresh($1)`, [lead]);
  };

  const RN = await mk('Rating New', '9811160001', { monthly_bill: 3000, own_house: true });
  const rn = await rate(RN.id);
  ok('a lead nobody has talked to has no rating yet (New)', rn.rating === null && rn.last_talk_at === null, JSON.stringify(rn));

  const RH = await mk('Rating Hot', '9811160002', { monthly_bill: 4200, own_house: true });
  await asOne('Anjali', `select * from public.lead_update($1, $2::jsonb)`, [RH.id, JSON.stringify({ decides_by: await dayIST(10) })]);
  await talk(RH.id);
  const rh = await rate(RH.id);
  ok('own house, a bill over 2,500, a talk today and decides within 15 days: Hot, with its reasons', rh.rating === 'hot'
    && rh.rating_why.why.includes('Own house') && rh.rating_why.why.includes('Bill ₹4,200 a month')
    && rh.rating_why.why.some(w => w.startsWith('Decides by ')) && rh.last_talk_at !== null, JSON.stringify(rh));
  ok('the lead score stays filled for Build 15 phones', rh.dots > 0);

  await asOne('Anjali', `select * from public.lead_add_note($1, 'Says the price is high', array['price'])`, [RH.id]);
  const rh2 = await rate(RH.id);
  ok('a risk is shown under the rating and does not change it', rh2.rating === 'hot' && rh2.rating_why.risks.includes('Said the price is too high'), JSON.stringify(rh2.rating_why));

  await backdate(RH.id, 8);
  ok('a Hot lead nobody spoke to for 7 days turns Warm by itself', (await rate(RH.id)).rating === 'warm');

  const RW = await mk('Rating Warm', '9811160003', { monthly_bill: 3000, own_house: true });
  await asOne('Anjali', `select * from public.lead_update($1, $2::jsonb)`, [RW.id, JSON.stringify({ decides_by: await dayIST(30) })]);
  await talk(RW.id);
  ok('a fit with a talk but no buying sign is Warm', (await rate(RW.id)).rating === 'warm');
  await backdate(RW.id, 25);
  const rw = await rate(RW.id);
  ok('21 days with no talk turn it Cold, and the reason says so', rw.rating === 'cold' && rw.rating_why.why.includes('No talk for 21 days'), JSON.stringify(rw));

  const RA = await mk('Rating Ask', '9811160004', {});
  await talk(RA.id, ['asked_quote_or_visit']);
  const ra = await rate(RA.id);
  ok('asked for the visit but the fit is not known: Warm, with what to ask', ra.rating === 'warm'
    && ['own_house', 'monthly_bill', 'decides_by'].every(k => ra.rating_why.ask.includes(k)), JSON.stringify(ra));
  await asOne('Anjali', `select * from public.lead_update($1, '{"own_house": false}')`, [RA.id]);
  ok('a rented house makes it Not a fit', (await rate(RA.id)).rating === 'not_fit');

  const RL = await mk('Rating Later', '9811160005', { monthly_bill: 5000, own_house: true });
  await asOne('Anjali', `select * from public.lead_update($1, $2::jsonb)`, [RL.id, JSON.stringify({ decides_by: await dayIST(90) })]);
  await talk(RL.id, ['asked_quote_or_visit']);
  const rl = await rate(RL.id);
  ok('decides after 60 days: Cold, even with a buying sign', rl.rating === 'cold' && rl.rating_why.why.includes('Decides after 60 days'), JSON.stringify(rl));

  const ll = await asOne('Anjali', `select * from public.lead_list where id = $1`, [RW.id]);
  ok('the Leads list carries the rating, its reasons and the last talk, after the old columns', ll.rating === 'cold'
    && Array.isArray(ll.rating_why.why) && ll.last_talk_at !== null && 'dots' in ll && 'missing' in ll, JSON.stringify(Object.keys(ll).slice(-6)));

  const rs = await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ rating: {
    bill_min: 3000, hot_decides_within_days: 10, hot_talk_within_days: 5, cold_decides_after_days: 45, cold_no_answer_tries: 4, cold_quiet_days: 30 } })]);
  ok('the rating\'s numbers are in Settings, Sales', rs.v.rating.cold_quiet_days === 30 && rs.v.rating.bill_min === 3000, JSON.stringify(rs.v.rating));
  ok('an unknown number is refused', /unknown_setting/.test(await err('Shravan', `select public.settings_update('crm', '{"rating": {"bill_min": 2500, "hot_decides_within_days": 15, "hot_talk_within_days": 7, "cold_decides_after_days": 60, "cold_no_answer_tries": 3, "cold_quiet_days": 21, "x": 1}}')`)));
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ rating: {
    bill_min: 2500, hot_decides_within_days: 15, hot_talk_within_days: 7, cold_decides_after_days: 60, cold_no_answer_tries: 3, cold_quiet_days: 21 } })]);
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_refresh($1)`, [RW.id])));
}

console.log('\nBuild 16: a Hot lead nobody touched shows on Needs attention (part D1, solution section 2)');
{
  const mk = (name, phone, details) => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, JSON.stringify(details)]);
  const talk = async (lead) => asOne('Anjali', `select * from public.lead_log_call($1, 'talked', null, array[]::text[], $2)`, [lead, await atDay(2, '11:00')]);
  const quiet = async (lead, days) => {
    await one(`update public.timeline set at = now() - make_interval(days => $2)
                where lead_id = $1 and kind in ('call', 'whatsapp', 'visit', 'survey', 'meeting')`, [lead, days]);
    await one(`update public.call_records set started_at = now() - make_interval(days => $2) where lead_id = $1`, [lead, days]);
    await one(`select private.lead_refresh($1)`, [lead]);
  };
  const rows = async (name) => (await asAll(name, `select * from public.needs_attention()`)).filter(r => r.kind === 'hot_quiet');

  const HQ = await mk('Quiet Hot', '9811160011', { monthly_bill: 4500, own_house: true });
  await asOne('Anjali', `select * from public.lead_update($1, $2::jsonb)`, [HQ.id, JSON.stringify({ decides_by: await dayIST(10) })]);
  await talk(HQ.id);
  ok('a Hot lead spoken to today is not on Needs attention', !(await rows('Shravan')).some(r => r.lead_id === HQ.id));

  await quiet(HQ.id, 4);
  const hq = await one(`select rating from public.leads where id = $1`, [HQ.id]);
  const seen = (await rows('Shravan')).find(r => r.lead_id === HQ.id);
  ok('a Hot lead with no touch for a working day shows, in the name of whoever works it', hq.rating === 'hot' && seen
    && seen.owner_name === 'Anjali' && seen.late_minutes > 0 && seen.detail.touched_at && /^Hot, no touch since /.test(seen.detail.words), JSON.stringify(seen));
  ok('the telecaller sees it on her own list too', (await rows('Anjali')).some(r => r.lead_id === HQ.id));
  ok('an executive who does not work it does not', !(await rows('Aryan')).some(r => r.lead_id === HQ.id));

  const WQ = await mk('Quiet Warm', '9811160012', { monthly_bill: 3000, own_house: true });
  await asOne('Anjali', `select * from public.lead_update($1, $2::jsonb)`, [WQ.id, JSON.stringify({ decides_by: await dayIST(30) })]);
  await talk(WQ.id);
  await quiet(WQ.id, 4);
  ok('a Warm lead with no touch is not on it', !(await rows('Shravan')).some(r => r.lead_id === WQ.id));

  const base = { bill_min: 2500, hot_decides_within_days: 15, hot_talk_within_days: 7, cold_decides_after_days: 60, cold_no_answer_tries: 3, cold_quiet_days: 21 };
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ rating: { ...base, hot_quiet_minutes: 5 * 540 } })]);
  ok('the limit is in Settings, Sales: five working days and the lead waits', !(await rows('Shravan')).some(r => r.lead_id === HQ.id));
  ok('a limit under half an hour is refused', /invalid_value/.test(await err('Shravan', `select public.settings_update('crm', $1::jsonb)`, [JSON.stringify({ rating: { ...base, hot_quiet_minutes: 10 } })])));
  const back = await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ rating: base })]);
  ok('a phone that does not send the limit keeps working, and one working day is the default', !('hot_quiet_minutes' in back.v.rating)
    && (await rows('Shravan')).some(r => r.lead_id === HQ.id));
  ok('the last contact is closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_last_contact($1)`, [HQ.id])));
}

console.log('\nBuild 16: the first call form (part D2, solution section 12)');
{
  const mk = (name, phone, details = {}) => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'meta_form', $3::jsonb)`, [name, phone, JSON.stringify(details)]);
  const fc = (lead, answers, end = null) => asOne('Anjali', `select public.lead_first_call($1, $2::jsonb, $3::jsonb) as r`, [lead, JSON.stringify(answers), end && JSON.stringify(end)]).then(x => x.r);
  const lead = (id) => one(`select * from public.leads where id = $1`, [id]);
  const lines = (id) => all(`select kind, summary from public.timeline where lead_id = $1 order by id`, [id]);
  const later = async (h) => (await one(`select (now() + make_interval(hours => $1))::text as t`, [h])).t;

  const F1 = await mk('First Call One', '9811160021', { monthly_bill: 4000 });
  const before = (await lines(F1.id)).length;
  const s1 = await fc(F1.id, { monthly_bill: 4200, size_wanted_kw: 4, system_type: 'on_grid', phase: 'single' });
  const l1 = await lead(F1.id);
  ok('saved as she types: the answers are on the lead, nothing is logged, and it says what is still a must', s1.saved
    && Number(l1.monthly_bill) === 4200 && Number(l1.size_wanted_kw) === 4 && l1.system_type === 'on_grid'
    && (await lines(F1.id)).length === before && ['own_house', 'pay_way', 'decides_by'].every(k => s1.missing.includes(k)), JSON.stringify(s1));
  ok('an answer Arka does not know is refused, and so is a value off its list', /unknown_answer/.test(await err('Anjali', `select public.lead_first_call($1, '{"colour": "blue"}')`, [F1.id]))
    && /invalid_value/.test(await err('Anjali', `select public.lead_first_call($1, '{"system_type": "grid"}')`, [F1.id])));

  const s2 = await fc(F1.id, { pay_way: 'bank_loan', registry: 'own_name', bill_same_name: true, applicant_over_age: false });
  const l2 = await lead(F1.id);
  ok('a bank loan with the registry and the bill in one name, under 55: Loan looks fine, and the pre-check counts as done',
    s2.precheck.verdict === 'fine' && l2.loan_precheck_done === true, JSON.stringify(s2.precheck));
  const s3 = await fc(F1.id, { registry: 'family_name', bill_same_name: false, applicant_over_age: true });
  ok('a family member\'s registry, the bill in another name, 55 or more: possible, with a note for each', s3.precheck.verdict === 'note'
    && s3.precheck.notes.length === 3 && s3.precheck.notes[0] === '55 or more: a co-applicant may be needed', JSON.stringify(s3.precheck));
  const s4 = await fc(F1.id, { registry: 'none', itr: null });
  ok('no registry: the result waits for the ITR answer', s4.precheck === null);
  const s5 = await fc(F1.id, { itr: false });
  ok('no registry and no ITR: the loan will not work, and Arka says what to offer', s5.precheck.verdict === 'no'
    && /offer own funds/.test(s5.precheck.notes[0]), JSON.stringify(s5.precheck));
  await fc(F1.id, { registry: 'own_name', bill_same_name: true, applicant_over_age: false, itr: null });

  const s6 = await fc(F1.id, { decides_when: 'this_month', decider: 'With family' });
  const l6 = await lead(F1.id);
  const monthEnd = (await one(`select (date_trunc('month', private.local_day(now())) + interval '1 month - 1 day')::date::text as d`)).d;
  ok('This month sets the decision day to the month\'s last day', l6.decides_when === 'this_month' && String(l6.decides_by).slice(0, 10) === monthEnd || l6.decides_by?.toISOString?.().slice(0, 10) === monthEnd, JSON.stringify([l6.decides_by, monthEnd]));
  const first = await openTask(F1, 'first_call');
  ok('the call cannot end while a must is open', /answers_required/.test(await err('Anjali', `select public.lead_first_call($1, '{}', $2::jsonb)`, [F1.id, JSON.stringify({ next: { type: 'call', at: await later(48), reason: 'She asked for Friday' } })])));
  const e1 = await fc(F1.id, { own_house: true }, { note: 'Wants it before summer', task: first.id, next: { type: 'call', at: await later(48), reason: 'She asked for Friday' } });
  const l7 = await lead(F1.id);
  const ls = await lines(F1.id);
  ok('with the musts in, the call ends: the first call time, the answers on Activity, the Connected call logged', e1.saved && l7.first_call_at
    && ls.some(x => x.kind === 'details' && x.summary.startsWith('First call: bill ₹4,200 a month, 4 kW on-grid, single phase, own house, bank loan (loan looks fine), decides this month'))
    && e1.line.kind === 'call' && /Connected/.test(e1.line.summary)
    && (await one(`select status from public.tasks where id = $1`, [first.id])).status === 'done', JSON.stringify([ls.slice(-2), e1.line?.summary]));
  ok('the rating follows at once: own house, a bill over 2,500, a talk today, decides this month', ['hot', 'warm'].includes(l7.rating) && l7.last_talk_at !== null, l7.rating);
  ok('the Leads list carries the answers after the rating', await asOne('Anjali', `select size_wanted_kw, precheck, decides_when, first_call_at from public.lead_list where id = $1`, [F1.id])
    .then(r => Number(r.size_wanted_kw) === 4 && r.precheck.verdict === 'fine' && r.decides_when === 'this_month' && r.first_call_at !== null));

  const F2 = await mk('First Call Rented', '9811160022');
  const e2 = await fc(F2.id, { own_house: false }, { next: { close: 'disqualified', reason: 'Rented house' } });
  ok('a house that is not their own needs no other answer; the lead is Not a fit', e2.saved && (await lead(F2.id)).rating === 'not_fit');
  const F3 = await mk('First Call Not Now', '9811160023');
  const e3 = await fc(F3.id, {}, { next: { close: 'nurture', reason: 'Not now', until: await dayIST(30) } });
  ok('an ending that closes the lead (Not now) needs no musts', e3.saved && (await lead(F3.id)).status === 'later');
  ok('someone who does not work the lead cannot use it', /not_allowed/.test(await err('Aryan', `select public.lead_first_call($1, '{"monthly_bill": 3000}')`, [F3.id])));

  await asOne('Shravan', `select public.settings_update('crm', '{"loan_precheck": {"max_age": 60}}') as v`);
  const F4 = await mk('First Call Age', '9811160024');
  const s8 = await fc(F4.id, { pay_way: 'bank_loan', registry: 'own_name', bill_same_name: true, applicant_over_age: true });
  ok('the age limit is in Settings, Sales, and the note says it', s8.precheck.notes[0] === '60 or more: a co-applicant may be needed', JSON.stringify(s8.precheck));
  await asOne('Shravan', `select public.settings_update('crm', '{"loan_precheck": {"max_age": 55}}') as v`);
  ok('Details takes the new answers too (lead_update)', await asOne('Anjali', `select * from public.lead_update($1, '{"structure": "zam", "size_wanted_kw": 5}')`, [F4.id])
    .then(r => r.structure === 'zam' && Number(r.size_wanted_kw) === 5));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.loan_precheck('own_name', true, false, null)`))
    && /permission denied/.test(await err('Aryan', `select private.first_call_words($1)`, [F4.id])));
}

console.log('\nBuild 16: closing a lead with a reason (part D3, solution section 13)');
{
  const mk = (name, phone) => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', '{}')`, [name, phone]);
  const close = (lead, reason, facts = {}, note = null) => asOne('Anjali', `select * from public.lead_close($1, $2, $3::jsonb, $4)`, [lead, reason, JSON.stringify(facts), note]);
  const reasons = (await one(`select value->'close_reasons' as r from public.settings where key = 'crm'`)).r;
  ok('the reasons are in Settings, Sales, in groups, each with how it closes and what it asks', Object.keys(reasons).length === 20
    && reasons.bought_elsewhere.closes === 'lost' && reasons.bought_elsewhere.asks.includes('why_bought')
    && reasons.postponed.closes === 'nurture' && reasons.rented_house.closes === 'disqualified' && reasons.other.closes === 'pick');

  const C1 = await mk('Close Bought', '9811160031');
  const c1 = await close(C1.id, 'bought_elsewhere', { installer: 'Sunrise Solar', price: 182000, why_bought: 'price' }, 'Went with a cheaper panel');
  ok('Bought from another installer: Lost, with the installer, the price and why, counted by its key', c1.status === 'lost'
    && c1.close_reason === 'Bought from another installer' && c1.close_reason_key === 'bought_elsewhere'
    && c1.competitor === 'Sunrise Solar' && Number(c1.competitor_price) === 182000 && c1.close_facts.why_bought === 'price', JSON.stringify(c1));
  const C2 = await mk('Close Later', '9811160032');
  ok('a Nurture reason needs the call-back day', /date_required/.test(await err('Anjali', `select public.lead_close($1, 'postponed', '{}')`, [C2.id])));
  const c2 = await close(C2.id, 'postponed', { until: await dayIST(40) });
  ok('The plan is postponed: Nurture until that day', c2.status === 'later' && String(c2.revive_on).length > 0 && c2.close_reason_key === 'postponed');
  const C3 = await mk('Close Rented', '9811160033');
  const c3 = await close(C3.id, 'rented_house');
  ok('Rented house: Disqualified', c3.status === 'not_a_fit' && c3.close_reason_key === 'rented_house');
  const C4 = await mk('Close Other', '9811160034');
  ok('Other must be typed and says how it closes', /reason_required|invalid_value/.test(await err('Anjali', `select public.lead_close($1, 'other', '{"closes": "lost"}')`, [C4.id]))
    && /invalid_value/.test(await err('Anjali', `select public.lead_close($1, 'other', '{"words": "Moving to Delhi"}')`, [C4.id])));
  const c4 = await close(C4.id, 'other', { words: 'Moving to Delhi', closes: 'lost' });
  ok('Other: the typed words, closed as the person picked', c4.status === 'lost' && c4.close_reason === 'Moving to Delhi' && c4.close_reason_key === 'other');
  const C5 = await mk('Close Wrong', '9811160035');
  ok('a fact the reason does not ask is refused, and so is an unknown reason', /invalid_value/.test(await err('Anjali', `select public.lead_close($1, 'not_interested', '{"bank": "SBI"}')`, [C5.id]))
    && /unknown_reason/.test(await err('Anjali', `select public.lead_close($1, 'moon', '{}')`, [C5.id])));
  await asOne('Aryan', `select 1 as x`);
  ok('someone who does not work the lead cannot close it', /not_allowed/.test(await err('Aryan', `select public.lead_close($1, 'not_interested')`, [C5.id])));
  const old = await asOne('Anjali', `select * from public.lead_mark_lost($1, 'Was only asking')`, [C5.id]);
  ok('an old phone\'s typed reason that matches a label is counted under it', old.status === 'lost' && old.close_reason_key === 'only_asking');
  const C6 = await mk('Close Typed', '9811160036');
  const typed = await asOne('Anjali', `select * from public.lead_mark_lost($1, 'Too busy this year')`, [C6.id]);
  ok('one that matches none keeps its words and no key', typed.close_reason === 'Too busy this year' && typed.close_reason_key === null);
  ok('the installers named before come back as picks', (await asOne('Anjali', `select public.close_installers() as n`)).n.includes('Sunrise Solar'));

  const retired = { ...reasons, outside_area: { ...reasons.outside_area, retired: true } };
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ close_reasons: retired })]);
  const C7 = await mk('Close Retired', '9811160037');
  ok('a retired reason is no longer offered', /unknown_reason/.test(await err('Anjali', `select public.lead_close($1, 'outside_area')`, [C7.id])));
  ok('a reason with a wrong group or closing is refused in Settings', /invalid_value/.test(await err('Shravan', `select public.settings_update('crm', $1::jsonb)`,
    [JSON.stringify({ close_reasons: { ...reasons, x_y: { group: 'moon', label: 'X', closes: 'lost', asks: [], order: 1 } } })])));
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ close_reasons: reasons })]);
  ok('the Leads list carries the key and the facts at the end', await asOne('Anjali', `select close_reason_key, close_facts from public.lead_list where id = $1`, [C1.id])
    .then(r => r.close_reason_key === 'bought_elsewhere' && r.close_facts.installer === 'Sunrise Solar'));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_close($1, now(), $2, 'x')`, [who.Aryan.staff, C7.id])));
}

console.log('\nBuild 16: Progress in place of the stage line (part E1, solution section 3)');
{
  const mk = (name, phone) => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', '{"monthly_bill": 3000, "own_house": true}')`, [name, phone]);
  const prog = (lead, who_ = 'Anjali') => asOne(who_, `select public.lead_progress($1) as p`, [lead]).then(r => r.p);
  ok('the stage words: Visit booked and Visit done', (await all(`select label from public.stage_names where pipeline = 'lead' and key in ('survey_booked', 'survey_done') order by position`))
    .map(r => r.label).join(',') === 'Visit booked,Visit done');
  const P1 = await mk('Progress One', '9811160041');
  const p1 = await prog(P1.id);
  ok('a new lead: not reached, no visit, no quote, open', p1.contact.state === 'not_reached' && p1.visit.state === 'not_booked'
    && p1.survey === null && p1.quote.state === 'not_asked' && p1.booking.state === 'open', JSON.stringify(p1));
  await asOne('Anjali', `select * from public.lead_log_call($1, 'talked', null, '{}', $2)`, [P1.id, await atDay(2, '11:00')]);
  const p2 = await prog(P1.id);
  ok('after a Connected call: Connected, with when and who', p2.contact.state === 'connected' && p2.contact.by === 'Anjali' && p2.contact.at);
  await one(`insert into public.quotes (lead_id, version, quote_no, status, price, discount, sent_at, valid_until, made_by, made_at)
             values ($1, 1, 'Q-9001', 'sent', 205000, 5000, now(), private.local_day(now()) + 15, $2, now())`, [P1.id, who.Aryan.staff]);
  const p3 = await prog(P1.id);
  const l3 = await asOne('Anjali', `select visit_state, quote_before_visit from public.lead_list where id = $1`, [P1.id]);
  ok('a quote sent before any visit: the quote line says so, the visit keeps its own answer', p3.quote.state === 'sent' && p3.quote.no === 'Q-9001'
    && Number(p3.quote.amount) === 200000 && p3.quote.before_visit === true && p3.visit.state === 'not_booked'
    && l3.visit_state === 'not_booked' && l3.quote_before_visit === true, JSON.stringify([p3.quote, l3]));
  await asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [P1.id, await workIST(2), who.Aryan.staff]);
  const p4 = await prog(P1.id);
  ok('a visit booked: Booked, with the time and the executive', p4.visit.state === 'booked' && p4.visit.at && p4.visit.by === 'Aryan', JSON.stringify(p4.visit));
  await one(`update public.survey_bookings set status = 'met' where lead_id = $1`, [P1.id]);
  const p5 = await prog(P1.id);
  ok('the visit met: Done; the quote still says it went first', p5.visit.state === 'done' && p5.quote.before_visit === true);
  const PH = await mk('Progress Hidden', '9811160042');
  ok('someone who may not open the lead gets nothing', /not_allowed/.test(await err('Aryan', `select public.lead_progress($1)`, [PH.id])));
  ok('the list reads the visit through a public function that answers only for leads the person may open',
    (await asAll('Aryan', `select * from public.lead_visit_facts($1)`, [PH.id])).length === 0
    && (await asAll('Anjali', `select * from public.lead_visit_facts($1)`, [PH.id])).length === 1);
}

console.log('\nBuild 16: the site visit step by step (part F1, solution sections 4 and 5)');
{
  const mk = (name, phone, details = '{}') => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, details]);
  const book = async (lead) => asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [lead, await workIST(2), who.Aryan.staff]);
  const v = (id) => one(`select * from public.survey_bookings where id = $1`, [id]);
  const V1 = await mk('Visit Steps One', '9811160051', '{"lat": 27.2006, "lng": 78.0068}');
  const b1 = await book(V1.id);
  const c1 = await asOne('Aryan', `select * from public.visit_confirm($1, 'no_answer')`, [b1.id]);
  ok('no answer before leaving: a try is counted and the visit stays', c1.confirm_tries === 1 && c1.status === b1.status, JSON.stringify([c1.confirm_tries, c1.status, b1.status]));
  const c2 = await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [b1.id]);
  ok('confirmed on the call', c2.status === 'confirmed' && c2.confirm_result === 'confirmed');
  const l1 = await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [b1.id]);
  ok('Start the trip: the time and the place', l1.left_at && l1.left_lat === 27.21);
  const V2 = await mk('Visit Steps Two', '9811160052');
  const b2 = await book(V2.id);
  ok('one trip at a time', /trip_open/.test(await err('Aryan', `select public.visit_leave($1)`, [b2.id])));
  ok('the meeting needs I have reached first', /not_reached/.test(await err('Aryan', `select public.visit_start_without_code($1, 'code_off', 'x.jpg')`, [b1.id])));
  const r1 = await asOne('Aryan', `select * from public.visit_reach($1, 27.2008, 78.0069)`, [b1.id]);
  ok('I have reached: checked against the site\'s pin, the code off until the WhatsApp number', r1.reached_at && r1.reached_distance_m < 60 && r1.code_state === 'off', JSON.stringify([r1.reached_distance_m, r1.code_state]));
  ok('the code answers code_off while its switch is off', /code_off/.test(await err('Aryan', `select public.visit_code_check($1, '1234')`, [b1.id])));
  ok('without the code the meeting needs the photo', /proof_required/.test(await err('Aryan', `select public.visit_start_without_code($1, 'code_off', '')`, [b1.id])));
  const m1 = await asOne('Aryan', `select * from public.visit_start_without_code($1, 'code_off', $2)`, [b1.id, `${V1.id}/visit/door.jpg`]);
  ok('the meeting starts with the photo, Not verified', m1.meeting_started_at && m1.verified === false && m1.proof_path.endsWith('door.jpg'));
  const e1 = await asOne('Aryan', `select * from public.visit_end($1, 'met')`, [b1.id]);
  ok('the end: the visit is met, its line says the minutes and Not verified, Progress says Done', e1.status === 'met' && e1.meeting_ended_at
    && (await one(`select summary from public.timeline where lead_id = $1 and kind = 'survey' order by id desc limit 1`, [V1.id])).summary.includes('not verified')
    && (await asOne('Anjali', `select visit_state from public.lead_list where id = $1`, [V1.id])).visit_state === 'done');
  const r2 = await asOne('Aryan', `select * from public.visit_reach($1, 27.25, 78.05)`, [b2.id]);
  ok('a site with no pin takes the place of I have reached as its pin', r2.reached_distance_m === null
    && (await one(`select lat from public.leads where id = $1`, [V2.id])).lat === 27.25);
  await asOne('Aryan', `select * from public.visit_wait($1)`, [b2.id]);
  ok('Customer not here: Leave only after the wait', /wait_not_over/.test(await err('Aryan', `select public.visit_end($1, 'not_there')`, [b2.id])));
  await one(`update public.survey_bookings set wait_started_at = now() - interval '16 minutes' where id = $1`, [b2.id]);
  const e2 = await asOne('Aryan', `select * from public.visit_end($1, 'not_there')`, [b2.id]);
  ok('after the wait: the customer was not there, and a call to book it again today', e2.status === 'couldnt_meet' && e2.missed_reason === 'not_there'
    && (await one(`select count(*)::int as n from public.tasks where lead_id = $1 and status = 'open' and title like 'Book the visit again%'`, [V2.id])).n === 1);
  const V3 = await mk('Visit Steps Three', '9811160053');
  const b3 = await book(V3.id);
  const o3 = await asOne('Aryan', `select * from public.visit_confirm($1, 'other_time', $2::date, 'evening', null, 'Wants the evening')`, [b3.id, await workIST(3)]);
  ok('another time: moved, counted as moved by the customer', o3.moves_by_customer === 1 && o3.slot === 'evening');
  const h3 = await asOne('Anjali', `select * from public.visit_hand_over($1, $2, 'Aryan is on leave')`, [b3.id, who.Gaurav.staff]);
  ok('cannot go: given to another executive with the reason, counted as moved by us', h3.executive_id === who.Gaurav.staff && h3.handed_from === who.Aryan.staff && h3.moves_by_us === 1);
  ok('the visit\'s steps are for its executive or whoever gives leads out', /not_allowed/.test(await err('Aryan', `select public.visit_late($1, 15)`, [b3.id])));
  const lt = await asOne('Gaurav', `select * from public.visit_late($1, 20)`, [b3.id]);
  ok('running late: the minutes are kept', lt.late_minutes === 20);
  const nr = await asOne('Gaurav', `select * from public.visit_confirm($1, 'not_reachable')`, [b3.id]);
  ok('not reachable before leaving: back to be booked again, with a call today', nr.status === 'couldnt_meet' && nr.missed_reason === 'not_reachable');
  ok('a visit that is over takes no more steps', /visit_not_open/.test(await err('Gaurav', `select public.visit_leave($1)`, [b3.id])));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.visit_for($1, $2)`, [who.Aryan.staff, b3.id])));
}

// ================================================================ Build 16, F1 rest: the visit across the day (docs/build-16.md)
{
  const mk = (name, phone, details = '{}') => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, details]);
  const book = async (lead) => asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [lead, await workIST(2), who.Aryan.staff]);
  const callTask = (b) => one(`select status, outcome from public.tasks where ref_id = $1 and kind = 'call_before_visit' order by created_at desc limit 1`, [b]);
  const W1 = await mk('Visit Day One', '9811160061', '{"lat": 27.2006, "lng": 78.0068}');
  const w1 = await book(W1.id);
  ok('a booked visit has its call before leaving', (await callTask(w1.id))?.status === 'open');
  await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [w1.id]);
  const ct = await callTask(w1.id);
  ok('confirmed on the call: the call before leaving closes itself', ct.status === 'done' && ct.outcome === 'Confirmed on the call', JSON.stringify(ct));
  const m1 = await asOne('Anjali', `select * from public.visit_move($1, $2::date, 'evening', '17:00', $3, null, 'customer')`, [w1.id, await workIST(3), who.Aryan.staff]);
  ok('a move asked by the customer is counted as his', m1.moves_by_customer === 1 && m1.moves_by_us === 0 && m1.slot === 'evening');
  const m2 = await asOne('Anjali', `select * from public.visit_move($1, $2::date, 'morning', '11:00', $3, 'Aryan has a meeting', 'us')`, [w1.id, await workIST(4), who.Aryan.staff]);
  ok('a move asked by us is counted apart', m2.moves_by_customer === 1 && m2.moves_by_us === 1);
  ok('who asked must be the customer or us', /invalid_value/.test(await err('Anjali', `select public.visit_move($1, $2::date, 'morning', null, $3, null, 'nobody')`, [w1.id, await workIST(4), who.Aryan.staff])));
  await one(`insert into public.timeline (lead_id, at, kind, summary, result) values ($1, now(), 'call', 'Talked', 'talked')`, [W1.id]);
  await asOne('Anjali', `select * from public.visit_move($1, $2::date, 'evening', '17:30', $3, null, 'customer')`, [w1.id, await workIST(5), who.Aryan.staff]);
  const r1 = await one(`select rating_why from public.leads where id = $1`, [W1.id]);
  ok('two moves by the customer show as a risk on the lead', (r1.rating_why?.risks ?? []).includes('Moved the visit 2 times'), JSON.stringify(r1.rating_why));
  const W2 = await mk('Visit Day Two', '9811160062', '{"lat": 27.2006, "lng": 78.0068}');
  const w2 = await book(W2.id);
  await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [w2.id]);
  ok('the trip starting closes the call before leaving too', (await callTask(w2.id)).status === 'done');
  await asOne('Aryan', `select * from public.visit_reach($1, 27.2008, 78.0069)`, [w2.id]);
  await asOne('Aryan', `select * from public.visit_start_without_code($1, 'code_off', $2)`, [w2.id, `${W2.id}/visit/door.jpg`]);
  await one(`update public.survey_bookings set meeting_started_at = now() - interval '3 hours' where id = $1`, [w2.id]);
  const n = (await one(`select private.visits_close_open() as n`)).n;
  const c2 = await one(`select * from public.survey_bookings where id = $1`, [w2.id]);
  ok('8:30 pm: a meeting left open closes as No result given', n >= 1 && c2.status === 'met' && c2.left_open === true && c2.meeting_ended_at, JSON.stringify([n, c2.status, c2.left_open]));
  const na = await asAll('Aryan', `select kind, lead_id, detail from public.needs_attention() where kind = 'visit_no_result'`);
  ok('and shows in Needs attention until its result is given', na.some((r) => r.lead_id === W2.id && /left open, no result given/.test(r.detail.words)), JSON.stringify(na));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.visits_close_open()`)));
}

// ================================================================ Build 16, F2 and Step 2 C: the end of the meeting, the quote desk
{
  const mk = (name, phone, details = '{}') => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, details]);
  const book = async (lead) => asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [lead, await workIST(2), who.Aryan.staff]);
  const meet = async (lead) => {
    const b = await book(lead.id);
    await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [b.id]);
    await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [b.id]);
    await asOne('Aryan', `select * from public.visit_reach($1, 27.2008, 78.0069)`, [b.id]);
    await asOne('Aryan', `select * from public.visit_start_without_code($1, 'code_off', $2)`, [b.id, `${lead.id}/visit/door.jpg`]);
    return b;
  };
  const line = (lead) => asOne('Aryan', `select * from public.requirement_save($1, null, $2::jsonb, 'visit')`, [lead.id, JSON.stringify({ system_type: 'on_grid', system_kw: 3 })]);
  const photos = (lead) => ({ house_front: [`${lead.id}/survey/front.jpg`], roof_corners: [`${lead.id}/survey/r1.jpg`, `${lead.id}/survey/r2.jpg`], meter_bill: [`${lead.id}/survey/meter.jpg`] });
  const end = (b, data) => as('Aryan', () => one(`select public.meeting_end($1, $2::jsonb) as r`, [b.id, JSON.stringify(data)]));

  const M1 = await mk('Meeting End One', '9811160071', '{"lat": 27.2006, "lng": 78.0068}');
  const b1 = await meet(M1);
  ok('End the meeting needs the requirement', /requirement_required/.test(await err('Aryan', `select public.meeting_end($1, $2::jsonb)`, [b1.id, JSON.stringify({ photos: photos(M1), quote: 'me' })])));
  await line(M1);
  ok('and the photos: the house front, the roof from two corners, the meter', /photos_required/.test(await err('Aryan', `select public.meeting_end($1, $2::jsonb)`, [b1.id, JSON.stringify({ photos: { house_front: [`${M1.id}/survey/front.jpg`] }, quote: 'me' })])));
  ok('the one way out, Other, needs its words', /photos_required/.test(await err('Aryan', `select public.meeting_end($1, $2::jsonb)`, [b1.id, JSON.stringify({ no_photos: { reason: 'other' }, quote: 'me' })])));
  const e1 = (await end(b1, { photos: photos(M1), ready: 'ready', quote: 'office', quote_note: 'Wants a 3 kW quote with the subsidy', budget: 180000 })).r;
  const rq = await one(`select * from public.quote_requests where id = $1`, [e1.request]);
  const t1 = await one(`select owner_id, due_at, ref_table from public.tasks where id = $1`, [rq.task_id]);
  ok('the office makes it: a quote request on the quote desk, the CEO\'s by default, with his task', rq.state === 'asked' && rq.maker_id === who.Shravan.staff
    && t1.owner_id === who.Shravan.staff && t1.ref_table === 'quote_requests' && Number(rq.budget) === 180000, JSON.stringify([rq.state, rq.maker_id, t1]));
  const due = await one(`select $1::timestamptz = private.local_at(private.working_day_from(private.local_day($2::timestamptz) + 1),
    ($2::timestamptz at time zone 'Asia/Kolkata')::time) as ok, rq.due_hours, rq.urgent from public.quote_requests rq where rq.id = $3`, [rq.due_at, rq.asked_at, rq.id]);
  ok('the office makes it: due in 24 hours, the same time the next working day (request R53)', due.ok && due.due_hours === 24 && !due.urgent, JSON.stringify(due));
  const sv = await one(`select * from public.surveys where booking_id = $1`, [b1.id]);
  ok('the meeting is recorded: the photos, how ready, the visit done', sv && sv.ready === 'ready' && sv.keen === 'hot' && sv.photos.roof_corners.length === 2
    && (await one(`select status from public.survey_bookings where id = $1`, [b1.id])).status === 'done');
  const ro = await err('Anjali', `select public.quote_request_add($1)`, [M1.id]);
  ok('one open request a lead', /request_open/.test(ro), ro);
  ok('only the desk gives a request to someone', /not_allowed/.test(await err('Aryan', `select public.quote_request_assign($1, $2)`, [rq.id, who.Gaurav.staff])));
  ok('and only to someone who makes quotes', /not_a_maker/.test(await err('Shravan', `select public.quote_request_assign($1, $2)`, [rq.id, who.Rajkumar.staff])));
  const ga = await asOne('Shravan', `select * from public.quote_request_assign($1, $2, null, 'Use the Waaree kit')`, [rq.id, who.Gaurav.staff]);
  ok('given to Gaurav: his task now', ga.maker_id === who.Gaurav.staff && ga.assigned_by === who.Shravan.staff
    && (await one(`select owner_id from public.tasks where id = $1`, [rq.task_id])).owner_id === who.Gaurav.staff);
  ok('Being made, by its maker', (await asOne('Gaurav', `select * from public.quote_request_start($1)`, [rq.id])).state === 'making');
  const q1 = await asOne('Gaurav', `select * from public.quote_add($1, $2::jsonb)`, [M1.id, JSON.stringify({ price: 180000, system_kw: 3, kit: 'Waaree 540 x 6', status: 'not_sent' })]);
  const rq2 = await one(`select * from public.quote_requests where id = $1`, [rq.id]);
  const send = await one(`select * from public.tasks where ref_id = $1 and owner_id = $2 and status = 'open'`, [rq.id, who.Aryan.staff]);
  ok('made, not sent: Ready, the maker\'s task done, Aryan gets Send the quote', rq2.state === 'ready' && rq2.quote_id === q1.id
    && (await one(`select status from public.tasks where id = $1`, [rq.task_id])).status === 'done' && send && send.title.startsWith('Send the quote'));
  await asOne('Aryan', `select * from public.quote_mark_sent($1, null, 'whatsapp')`, [q1.id]);
  const st = [(await one(`select state from public.quote_requests where id = $1`, [rq.id])).state, (await one(`select status from public.tasks where id = $1`, [send.id])).status];
  ok('sent by Aryan: the request is Sent and his task closes', st[0] === 'sent' && st[1] !== 'open', JSON.stringify(st));

  const M2 = await mk('Meeting End Two', '9811160072', '{"lat": 27.2006, "lng": 78.0068}');
  const b2 = await meet(M2);
  await line(M2);
  const e2 = (await end(b2, { no_photos: { reason: 'price_first' }, ready: 'needs_time', decides_on: await workIST(10), quote: 'me' })).r;
  const sv2 = await one(`select * from public.surveys where booking_id = $1`, [b2.id]);
  ok('photos not allowed, with the reason: the meeting ends, the quote task is his', sv2.no_photos_reason === 'price_first' && e2.task
    && (await one(`select owner_id from public.tasks where id = $1`, [e2.task])).owner_id === who.Aryan.staff);
  ok('needs time: the day he named, a follow-up then', (await one(`select decides_by::text as d from public.leads where id = $1`, [M2.id])).d === await workIST(10)
    && (await one(`select count(*)::int as n from public.tasks where lead_id = $1 and kind = 'follow_up' and status = 'open'`, [M2.id])).n >= 1);
  const q2 = await asOne('Aryan', `select * from public.quote_add($1, $2::jsonb)`, [M2.id, JSON.stringify({ price: 175000, system_kw: 3, kit: 'Waaree 540 x 6' })]);
  ok('a quote from a visit without photos is an estimate, roof not seen', q2.is_estimate === true);

  const M3 = await mk('Meeting End Three', '9811160073', '{"lat": 27.2006, "lng": 78.0068}');
  const b3 = await meet(M3);
  const e3 = (await end(b3, { close: true, notes: 'Not interested' })).r;
  ok('not interested: no musts, the meeting is recorded and a next step stays until the close', e3.survey
    && (await one(`select count(*)::int as n from public.tasks where lead_id = $1 and status = 'open'`, [M3.id])).n >= 1);

  const M4 = await mk('Meeting End Four', '9811160074', '{"lat": 27.2006, "lng": 78.0068}');
  const b4 = await meet(M4);
  await one(`update public.survey_bookings set meeting_started_at = now() - interval '3 hours' where id = $1`, [b4.id]);
  await one(`select private.visits_close_open()`);
  await line(M4);
  const e4 = (await end(b4, { photos: photos(M4), ready: 'ready', quote: 'office' })).r;
  ok('a meeting closed at 8:30 pm takes its result later', e4.survey && e4.request);
  await one(`update public.quote_requests set due_at = now() - interval '5 minutes' where id = $1`, [e4.request]);
  const late = await asAll('Shravan', `select kind, lead_id from public.needs_attention() where kind in ('quote_request_late', 'quote_late')`);
  ok('a late quote request shows in Needs attention, once', late.filter((x) => x.lead_id === M4.id).map((x) => x.kind).join() === 'quote_request_late', JSON.stringify(late));
  const cx = await asOne('Aryan', `select * from public.quote_request_cancel($1, 'The customer bought elsewhere')`, [e4.request]);
  ok('called off by its asker, with the reason; its task goes too', cx.state === 'cancelled'
    && (await one(`select status from public.tasks where id = $1`, [cx.task_id])).status === 'cancelled');
  const night = await one(`select private.quote_request_due(private.local_at(private.local_day(now()), '17:30')) as d`);
  ok('asked at 5:30 pm: due at 5:30 pm the next working day', (await one(`select to_char($1 at time zone 'Asia/Kolkata', 'HH24:MI') as t,
    private.local_day($1) = private.working_day_from(private.local_day(now()) + 1) as next`, [night.d])).t === '17:30');
  ok('the CEO holds the quote desk', (await one(`select private.can($1, 'quotes.desk') as c`, [who.Shravan.staff])).c === true);
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.quote_desk_owner()`)));
}

// ================================================================ Build 16, F3: the site's location
{
  const mk = (name, phone, details = '{}') => asOne('Anjali', `select * from public.lead_create($1, $2, 'Agra', 'website', $3::jsonb)`, [name, phone, details]);
  const book = async (lead) => asOne('Anjali', `select * from public.survey_book($1, $2::date, 'morning', '11:30', $3)`, [lead, await workIST(2), who.Aryan.staff]);
  const P1 = await mk('Location One', '9811160081');
  const s1 = await asOne('Anjali', `select * from public.lead_set_location($1, 27.1767, 78.0081, 'pasted', 'https://maps.google.com/?q=27.1767,78.0081')`, [P1.id]);
  ok('a pasted location: the pin, where it came from, who set it', s1.lat === 27.1767 && s1.pin_source === 'pasted' && s1.pin_set_by === who.Anjali.staff && s1.pin_confirmed_at === null
    && (await one(`select summary from public.timeline where lead_id = $1 order by id desc limit 1`, [P1.id])).summary.startsWith('Location set by Anjali'));
  ok('a place outside India is refused', /outside_india/.test(await err('Anjali', `select public.lead_set_location($1, 51.5, -0.12)`, [P1.id])));
  ok('only who works the lead sets it', /not_allowed/.test(await err('Gaurav', `select public.lead_set_location($1, 27.18, 78.01)`, [P1.id])));
  const b1 = await book(P1.id);
  await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [b1.id]);
  await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [b1.id]);
  await asOne('Aryan', `select * from public.visit_reach($1, 27.1768, 78.0082)`, [b1.id]);
  ok('reached within 200 m: the pasted pin is confirmed at the site', (await one(`select pin_confirmed_at from public.leads where id = $1`, [P1.id])).pin_confirmed_at);
  ok('a confirmed pin is not replaced without a clear yes', /pin_confirmed/.test(await err('Anjali', `select public.lead_set_location($1, 27.19, 78.03)`, [P1.id])));
  const s2 = await asOne('Anjali', `select * from public.lead_set_location($1, 27.19, 78.03, 'shared', null, true)`, [P1.id]);
  ok('with the yes it is replaced, and is a guide again', s2.lat === 27.19 && s2.pin_source === 'shared' && s2.pin_confirmed_at === null);
  await one(`update public.survey_bookings set status = 'cancelled' where id = $1`, [b1.id]);   // one trip at a time
  const P2 = await mk('Location Two', '9811160082');
  await asOne('Anjali', `select * from public.lead_set_location($1, 27.25, 78.10)`, [P2.id]);
  const b2 = await book(P2.id);
  await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [b2.id]);
  await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [b2.id]);
  const r2 = await asOne('Aryan', `select * from public.visit_reach($1, 27.2008, 78.0069)`, [b2.id]);
  ok('reached far from a pasted pin: the distance shows, the pin stays a guide', r2.reached_distance_m > 1000
    && (await one(`select pin_confirmed_at from public.leads where id = $1`, [P2.id])).pin_confirmed_at === null);
  const mv = await asOne('Aryan', `select * from public.visit_move_pin($1)`, [b2.id]);
  const l2 = await one(`select lat, pin_source, pin_confirmed_at from public.leads where id = $1`, [P2.id]);
  ok('one tap moves the pin to the site; a move over 1 km is kept for the CEO', mv.pin_moved_m > 1000 && l2.lat === 27.2008 && l2.pin_source === 'site' && l2.pin_confirmed_at);
  await one(`update public.survey_bookings set status = 'cancelled' where id = $1`, [b2.id]);
  const P3 = await mk('Location Three', '9811160083');
  const b3 = await book(P3.id);
  await asOne('Aryan', `select * from public.visit_confirm($1, 'confirmed')`, [b3.id]);
  await asOne('Aryan', `select * from public.visit_leave($1, 27.21, 78.02)`, [b3.id]);
  await asOne('Aryan', `select * from public.visit_reach($1, 27.30, 78.20)`, [b3.id]);
  ok('no pin yet: I have reached sets it, set at the site', (await one(`select pin_source from public.leads where id = $1`, [P3.id])).pin_source === 'site');
  ok('the far-away warning is 60 km in Settings', (await one(`select (value->'location'->>'far_km')::int as k from public.settings where key = 'crm'`)).k === 60);
  const crm = (await one(`select value from public.settings where key = 'crm'`)).value;
  const wa = { intro: 'a', bill_ask: 'b', documents_list: 'c', visit_confirm: 'd', quote_follow_up: 'e', nurture: 'f', referral_ask: 'g', location_ask: 'Please send the location' };
  const se = await err('Shravan', `select public.settings_update('crm', $1::jsonb)`, [JSON.stringify({ whatsapp: wa })]);
  ok('Settings take the saved message that asks for the location', !se, String(se));
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as r`, [JSON.stringify({ whatsapp: crm.whatsapp ?? wa })]).catch(() => null);
}

// ================================================================ Build 16, G1: push notifications
{
  const tok = 'fcm-token-anjali-' + 'x'.repeat(40);
  await as('Anjali', () => one(`select public.push_register($1, 'android')`, [tok]));
  ok('a phone registers its token', (await asAll('Anjali', `select token from public.push_devices`)).some((r) => r.token === tok));
  ok('another person does not see it', !(await asAll('Aryan', `select token from public.push_devices`)).some((r) => r.token === tok));
  ok('a token must look like one', /invalid_value/.test(await err('Anjali', `select public.push_register('short')`)));
  const hook = (await one(`select token from private.hooks where name = 'push'`)).token;
  const L = await asOne('Shravan', `select * from public.lead_create('Push Lead One', '9811160091', 'Agra', 'website', '{}'::jsonb)`);
  const due = (await one(`select public.push_due($1) as r`, [hook])).r.push;
  const mine = due.filter((p) => p.to_staff === who.Anjali.staff && p.kind === 'new_lead');
  ok('a new lead waits to be pushed to Anjali\'s phone, with her token', mine.length >= 1 && mine[0].tokens.includes(tok), JSON.stringify(due.map((p) => p.kind)));
  const done = (await one(`select public.push_done($1, $2::uuid[], $3::text[]) as r`, [hook, mine.map((p) => p.id), []])).r;
  ok('once sent it is not sent again', done.sent >= 1 && !(await one(`select public.push_due($1) as r`, [hook])).r.push.some((p) => p.id === mine[0].id));
  ok('the job\'s calls need the hook token', /not_allowed/.test(await fails(`select public.push_due('wrong')`)));
  const dial = await as('Anjali', () => one(`select public.dial_on_phone($1, '9811160091') as d`, [L.id]));
  ok('Call on the tablet: a dial notice for her own phone', dial.d === true
    && (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and kind = 'dial'`, [who.Anjali.staff])).n === 1);
  ok('without a phone registered the tablet shows the number', (await as('Aryan', () => one(`select public.dial_on_phone($1, '9811160091') as d`, [L.id])).catch(() => ({ d: null }))).d !== true);
  await one(`insert into public.tasks (kind, title, due_at, owner_id, lead_id, status) values ('call_before_visit', 'Call before you leave: Push Lead One', now() - interval '1 minute', $1, $2, 'open')`, [who.Anjali.staff, L.id]);
  const n = (await one(`select private.push_time_to_leave() as n`)).n;
  ok('time to leave: the call before leaving that fell due gives one notice', n === 1 && (await one(`select private.push_time_to_leave() as n`)).n === 0);
  await one(`select public.push_done($1, '{}'::uuid[], $2::text[])`, [hook, [tok]]);
  ok('a token Firebase says is gone is removed', !(await asAll('Anjali', `select token from public.push_devices`)).some((r) => r.token === tok));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.push_kick()`)));
}

// ================================================================ Build 16, Step 2 D: the technical survey
{
  const L = await asOne('Shravan', `select * from public.lead_create('Tech Survey One', '9811160101', 'Agra', 'website', '{"lat": 27.2006, "lng": 78.0068}'::jsonb)`);
  await asOne('Shravan', `select * from public.lead_assign($1, $2)`, [L.id, who.Aryan.staff]).catch(() => null);
  const at = new Date(Date.now() + 26 * 3600e3).toISOString();
  const c = await asOne('Shravan', `select * from public.site_check_ask($1, $2::timestamptz, array['roof_strength'], 'Check the roof')`, [L.id, at]);
  ok('a new survey reaches the technician with a push', (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and kind = 'site_check' and ref_id = $2`, [c.installer_id, c.id])).n === 1);
  const tech = Object.keys(who).find((k) => who[k].staff === c.installer_id);
  ok('only its technician moves it on', /not_allowed/.test(await err('Aryan', `select public.site_check_leave($1)`, [c.id])));
  const lv = await asOne(tech, `select * from public.site_check_leave($1, 27.21, 78.02)`, [c.id]);
  ok('on the way: the time and the place', lv.left_at && lv.left_lat === 27.21);
  const rc = await asOne(tech, `select * from public.site_check_reach($1, 27.2008, 78.0069)`, [c.id]);
  ok('reached: checked against the site\'s pin', rc.reached_at && rc.reached_distance_m < 60);
  const sv = await asOne(tech, `select * from public.site_check_survey($1, $2::jsonb)`, [c.id, JSON.stringify({ roof_type: 'rcc', roof_length_ft: 30, shade: 'Water tank, north-east', earthing: 'Front lawn', photos: { roof_corners: [`${L.id}/survey/r1.jpg`] } })]);
  ok('the guided form keeps what he found', sv.form.roof_type === 'rcc' && sv.form.roof_length_ft === 30 && sv.form.photos.roof_corners.length === 1);
  ok('a key the form does not know is refused', /unknown_answer/.test(await err(tech, `select public.site_check_survey($1, '{"colour": "blue"}')`, [c.id])));
  const sv2 = await asOne(tech, `select * from public.site_check_survey($1, '{"structure_needed": "Elevated 8 ft"}')`, [c.id]);
  ok('a second save adds to the first', sv2.form.roof_type === 'rcc' && sv2.form.structure_needed === 'Elevated 8 ft');
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.site_check_for($1, $2)`, [who.Aryan.staff, c.id])));
}

// ================================================================ Build 16, finishing: the follow-ups after a quote by the rating
console.log('\nBuild 16: the follow-ups after a quote by the rating (solution section 2)');
{
  const rated = async (name, phone, decides, tags) => {
    const L = await Lx(name, phone, 'Aryan', IST('2026-11-27', '10:00'), { monthly_bill: 4200, own_house: true });
    await one(`select private.lead_update($1, $2, $3, $4::jsonb)`, [who.Aryan.staff, IST('2026-11-27', '10:05'), L.id, JSON.stringify({ decides_by: decides })]);
    await one(`insert into public.timeline (lead_id, at, kind, summary, result, tags) values ($1, $2, 'call', 'Talked', 'talked', $3::text[])`, [L.id, IST('2026-11-27', '10:10'), tags]);
    await one(`select private.lead_refresh($1)`, [L.id]);
    return L;
  };
  const ratingOf = async (L) => (await one(`select rating from public.leads where id = $1`, [L.id])).rating;
  const H = await rated('Quote Days Hot', '9811160201', '2026-12-02', ['asked_quote_or_visit']);
  const C = await rated('Quote Days Cold', '9811160202', '2027-02-20', []);
  ok('one Hot lead and one Cold lead', await ratingOf(H) === 'hot' && await ratingOf(C) === 'cold');
  await one(`select * from private.quote_add($1, $2, $3, null, '{"price": 200000, "system_kw": 3.24, "quote_no": "R-301"}')`, [who.Aryan.staff, IST('2026-11-30', '15:00'), H.id]);
  await one(`select * from private.quote_add($1, $2, $3, null, '{"price": 200000, "system_kw": 3.24, "quote_no": "R-302"}')`, [who.Aryan.staff, IST('2026-11-30', '15:00'), C.id]);
  const hfu = await openTask(H, 'follow_up');
  const cfu = await openTask(C, 'follow_up');
  ok('Hot: 4 follow-ups after the quote, the first on day 1', hfu.cadence === 'proposal' && hfu.cadence_step === 1 && hfu.cadence_of === 4
    && await istOf(hfu.due_at) === '2026-12-01 11:00:00', JSON.stringify(hfu));
  const hp = await propose('Aryan', H, IST('2026-12-01', '11:05'), 'no_answer', hfu.id);
  await db.query(`update public.tasks set cadence_step = 3 where id = $1`, [hfu.id]);
  const hp4 = await propose('Aryan', H, IST('2026-12-04', '11:05'), 'no_answer', hfu.id);
  ok('Hot: then day 2, 4 and 7', hp.step === 2 && hp.of === 4 && await istOf(hp.at) === '2026-12-02 11:00:00'
    && hp4.step === 4 && await istOf(hp4.at) === '2026-12-07 11:00:00' && hp4.label === 'Follow-up 4 of 4 after the quote', JSON.stringify([hp, hp4]));
  ok('Cold: 2 follow-ups after the quote, the first on day 3', cfu.cadence_of === 2 && await istOf(cfu.due_at) === '2026-12-03 11:00:00', JSON.stringify(cfu));
  const cp = await propose('Aryan', C, IST('2026-12-03', '11:05'), 'no_answer', cfu.id);
  await db.query(`update public.tasks set cadence_step = 2 where id = $1`, [cfu.id]);
  const cp2 = await propose('Aryan', C, IST('2026-12-10', '11:05'), 'no_answer', cfu.id);
  ok('Cold: then day 10, then Nurture', cp.step === 2 && cp.of === 2 && await istOf(cp.at) === '2026-12-10 11:00:00'
    && cp2.close === 'nurture' && cp2.until === '2027-01-09' && cp2.why.startsWith('Cold, the follow-ups after the quote are done'), JSON.stringify([cp, cp2]));
  const base = { bill_min: 2500, hot_decides_within_days: 15, hot_talk_within_days: 7, cold_decides_after_days: 60, cold_no_answer_tries: 3, cold_quiet_days: 21 };
  const sq = await asOne('Shravan', `select public.settings_update('crm', $1::jsonb) as v`, [JSON.stringify({ rating: { ...base, hot_quote_days: [1, 2, 3, 5], cold_quote_days: [4, 12] } })]);
  const cfirst = await one(`select private.quote_days($1) as d`, [C.id]);
  ok('the days by rating are in Settings, Sales, and the rules read them', JSON.stringify(sq.v.rating.hot_quote_days) === '[1,2,3,5]'
    && JSON.stringify(cfirst.d) === '[4,12]', JSON.stringify([sq.v.rating, cfirst]));
  ok('days out of order or out of range are refused', /invalid_value/.test(await err('Shravan', `select public.settings_update('crm', $1::jsonb)`, [JSON.stringify({ rating: { ...base, cold_quote_days: [10, 3] } })]))
    && /invalid_value/.test(await err('Shravan', `select public.settings_update('crm', $1::jsonb)`, [JSON.stringify({ rating: { ...base, hot_quote_days: [0, 2] } })])));
  await asOne('Shravan', `select public.settings_update('crm', $1::jsonb)`, [JSON.stringify({ rating: base })]);
  ok('the new private function is closed to staff', /permission denied/.test(await err('Aryan', `select private.quote_days($1)`, [C.id])));
}

// ================================================================ Build 17, Q2a: the product list of the quote maker
console.log('\nBuild 18: the panels and inverters offered for now (request R68)');
{
  const offered = async (c) => all(`select b.name as brand, p.label, p.specs, coalesce(p.warranty_years, b.warranty_years) as years, p.is_default
                                      from public.products p join public.product_brands b on b.id = p.brand_id
                                     where p.category = $1 and not p.retired and not b.retired order by b.position, p.position`, [c]);
  const pan = await offered('panel');
  const names = pan.map((r) => `${r.brand} ${r.specs.watt}${r.specs.dcr ? ' DCR' : ' non-DCR'}`).sort();
  ok('only his panels: Waaree 585, 605, 615 DCR; Adani 620 DCR, 630 non-DCR; Reliance 710 non-DCR; Premier 600, 620 DCR',
    JSON.stringify(names) === JSON.stringify(['Adani 620 DCR', 'Adani 630 non-DCR', 'Premier Energies 600 DCR', 'Premier Energies 620 DCR',
      'Reliance 710 non-DCR', 'Waaree 585 DCR', 'Waaree 605 DCR', 'Waaree 615 DCR'])
    && pan.find((r) => r.is_default).specs.watt === 585, JSON.stringify(names));
  const inv = await offered('inverter');
  const hav = inv.filter((r) => r.brand === 'Havells').map((r) => `${r.specs.kw} ${r.specs.phase}`);
  ok('inverters: Deye from his two lists and Havells from 2 to 5 kW, nothing else',
    inv.every((r) => r.brand === 'Deye' || r.brand === 'Havells')
    && JSON.stringify(hav) === JSON.stringify(['2.2 single', '3 single', '3.3 single', '4 single', '5 single', '5 three'])
    && inv.filter((r) => r.brand === 'Deye' && r.specs.type === 'hybrid').length === 21
    && inv.filter((r) => r.brand === 'Deye' && r.specs.type !== 'hybrid').length === 31, JSON.stringify([hav, inv.length]));
  const deye = (kw, type, phase) => inv.find((r) => r.brand === 'Deye' && r.specs.kw === kw && r.specs.type === type && r.specs.phase === phase);
  const zam = await one(`select warranty_years from public.products where category = 'structure' and specs->>'material' = 'zam'`);
  ok('Deye on-grid 10 years up to 10 kW and 8 above; ZAM 25 years', Number(deye(10, 'on_grid', 'three').years) === 10
    && Number(deye(12, 'on_grid', 'three').years) === 8 && Number(zam.warranty_years) === 25);
  ok('a 5 kW single phase Deye comes with 1 or 2 MPPTs; a big hybrid takes Deye lithium only',
    inv.filter((r) => r.brand === 'Deye' && r.specs.kw === 5 && r.specs.type === 'on_grid' && r.specs.phase === 'single').length === 2
    && /Deye high-voltage lithium battery only/.test(deye(25, 'hybrid', 'three').specs.spec));
}

console.log('\nBuild 17: the product list (solution sections 19 and 20)');
{
  const cat = async (c) => all(`select b.name as brand, p.label, p.specs, p.is_default, p.retired, coalesce(p.warranty_years, b.warranty_years) as years
                                  from public.products p join public.product_brands b on b.id = p.brand_id where p.category = $1 order by b.position, p.position`, [c]);
  const defBrand = async (c) => (await one(`select name from public.product_brands where category = $1 and is_default`, [c])).name;
  const inv = await cat('inverter');
  // 26 makes since Build 20: JSW holds the ZAM and hot-dip structures
  ok('the starting list: Quote Maker\'s makes and models, with Deye the default inverter', (await one(`select count(*)::int as n from public.product_brands`)).n === 26
    && (await one(`select count(*)::int as n from public.products`)).n >= 120 && await defBrand('inverter') === 'Deye' && await defBrand('panel') === 'Waaree'
    && inv.some((r) => r.brand === 'Deye' && r.label === '3 kW on-grid, single phase' && Number(r.years) === 10) // 10 years since Build 18
    && inv.some((r) => r.brand === 'Deye' && r.specs.type === 'hybrid' && r.specs.kw === 5 && r.specs.phase === 'single'),
    JSON.stringify([(await one(`select count(*)::int as n from public.product_brands`)).n, (await one(`select count(*)::int as n from public.products`)).n, await defBrand('inverter'), await defBrand('panel'), inv.filter((r) => r.brand === 'Deye').slice(0, 3)]));
  const boxes = [...new Set((await cat('box')).map((r) => r.brand))].join(',');
  const cables = [...new Set((await cat('cable')).map((r) => r.brand))].join(',');
  const earth = (await cat('earthing')).find((r) => r.is_default);
  const st = await cat('structure');
  ok('Bharat\'s rules: boxes Havells or Waaree, cables Havells or Polycab, 2 m copper bonded rods, HDG 150 mm by default, Pre-GI off the subsidy list',
    boxes === 'Havells,Waaree' && cables === 'Havells,Polycab' && earth.specs.rod === 'copper' && earth.specs.length_m === 2
    && st.find((r) => r.is_default).specs.width_mm === 150 && st.find((r) => r.specs.material === 'zam').specs.width_mm === 160
    && st.find((r) => r.specs.material === 'pregi').specs.psg_ok === false, JSON.stringify([boxes, cables, earth]));
  const kits = await all(`select * from public.quote_kits order by position`);
  const k3 = kits.find((k) => k.system_type === 'on_grid' && Number(k.system_kw) === 3);
  ok('twelve starting kits, named by Arka: "3 kW on-grid: Waaree 585 W x 6, Deye 3 kW" (the 585 W since Build 18)', kits.length === 12 && k3.name === '3 kW on-grid: Waaree 585 W x 6, Deye 3 kW'
    && k3.parts.panel.count === 6 && k3.parts.earthing.pits === 3 && kits.filter((k) => k.system_type === 'hybrid').every((k) => k.parts.battery?.product_id), JSON.stringify(k3));
  ok('everyone reads the list; only the product list right changes it', (await asAll('Aryan', `select id from public.products`)).length >= 120
    && /not_allowed/.test(await err('Aryan', `select public.product_brand_save(null, '{"category": "panel", "name": "Tata"}')`))
    && /permission denied/.test(await err('Aryan', `insert into public.product_brands (category, name) values ('panel', 'Tata')`)));
  const tata = await asOne('Shravan', `select * from public.product_brand_save(null, '{"category": "panel", "name": "Tata", "warranty_years": 12, "power_years": 30}')`);
  ok('a make is added; the same name again is refused', tata.name === 'Tata' && !tata.is_default
    && /name_taken/.test(await err('Shravan', `select public.product_brand_save(null, '{"category": "panel", "name": " waaree "}')`)));
  const t545 = await asOne('Shravan', `select * from public.product_save(null, $1::jsonb)`, [JSON.stringify({ brand_id: tata.id, specs: { watt: 545, cell: 'topcon', dcr: true } })]);
  ok('a model needs only its specs: Arka writes its label', t545.label === '545 W TOPCon, DCR' && t545.category === 'panel');
  ok('a model without its watt, or with a field its category does not have, is refused',
    /invalid_value/.test(await err('Shravan', `select public.product_save(null, $1::jsonb)`, [JSON.stringify({ brand_id: tata.id, specs: { cell: 'topcon' } })]))
    && /invalid_value/.test(await err('Shravan', `select public.product_save(null, $1::jsonb)`, [JSON.stringify({ brand_id: tata.id, specs: { watt: 550, colour: 'blue' } })])));
  const pasted = await asOne('Shravan', `select public.products_add($1::jsonb) as r`, [JSON.stringify([
    { category: 'panel', brand: 'Vikram Solar', specs: { watt: 590, cell: 'topcon', dcr: true }, typed: 'Vikram  590' },
    { category: 'panel', brand: 'waaree', label: '580 W TOPCon bifacial, DCR', specs: { watt: 580, cell: 'topcon', bifacial: true, dcr: true } }])]);
  ok('Paste a list: a new make and model added, one already there skipped, the typed words marked added',
    pasted.r.added === 1 && pasted.r.brands === 1 && pasted.r.skipped === 1
    && (await one(`select state from public.product_aliases where category = 'panel' and typed = 'vikram 590'`)).state === 'added', JSON.stringify(pasted.r));
  const poly = await one(`select b.id from public.product_brands b where b.category = 'cable' and b.name = 'Polycab'`);
  await asOne('Shravan', `select public.product_default('brand', $1)`, [poly.id]);
  ok('one default make in a category', await defBrand('cable') === 'Polycab'
    && (await one(`select count(*)::int as n from public.product_brands where category = 'cable' and is_default`)).n === 1);
  const w580 = await one(`select id from public.products where category = 'panel' and is_default`);
  await asOne('Shravan', `select public.product_retire('product', $1)`, [w580.id]);
  const gone = await one(`select retired, is_default from public.products where id = $1`, [w580.id]);
  await asOne('Shravan', `select public.product_retire('product', $1, false)`, [w580.id]);
  ok('a model is retired, never deleted, and stops being the default', gone.retired && !gone.is_default
    && !(await one(`select retired from public.products where id = $1`, [w580.id])).retired);
  const battery = await one(`select id from public.products where category = 'battery' limit 1`);
  ok('a kit with a part from another category is refused', /invalid_value/.test(await err('Shravan', `select public.quote_kit_save(null, $1::jsonb)`,
    [JSON.stringify({ system_type: 'on_grid', system_kw: 4, phase: 'single', parts: { panel: { product_id: battery.id, count: 7 } } })])));
  const kit = await asOne('Shravan', `select * from public.quote_kit_save(null, $1::jsonb)`, [JSON.stringify({ system_type: 'on_grid', system_kw: 4, phase: 'single',
    parts: { panel: { product_id: t545.id, count: 8 } } })]);
  ok('Save as kit: Arka names it from its parts', kit.name === '4 kW on-grid: Tata 545 W x 8', kit.name);
  const same = await asOne('Shravan', `select * from public.product_alias_set('panel', 'Waree 580', 'same_as', $1)`, [w580.id]);
  const left = await asOne('Shravan', `select * from public.product_alias_set('panel', 'local 400', 'left')`);
  ok('typed in quotes: Same as a model, or Leave', same.typed === 'waree 580' && same.product_id === w580.id && left.state === 'left' && left.product_id === null
    && /invalid_value/.test(await err('Shravan', `select public.product_alias_set('panel', 'x', 'same_as', null)`)));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.product_label('panel', '{"watt": 500}')`)));
}

// ================================================================ Build 17, Q1 and Q3: the quote maker
console.log('\nBuild 17: the quote maker, its numbers and who makes it by when (solution section 20, request R53)');
{
  const prod = async (cat, where) => one(`select p.*, b.name as brand from public.products p join public.product_brands b on b.id = p.brand_id
                                           where p.category = $1 and ${where} limit 1`, [cat]);
  const pan = await prod('panel', `(p.specs->>'watt')::int = 580 and b.name = 'Waaree'`);
  const inv3 = await prod('inverter', `b.name = 'Deye' and p.specs->>'type' = 'on_grid' and (p.specs->>'kw')::numeric = 3 and p.specs->>'phase' = 'single'`);
  const hyb5 = await prod('inverter', `b.name = 'Deye' and p.specs->>'type' = 'hybrid' and (p.specs->>'kw')::numeric = 5 and p.specs->>'phase' = 'single'`);
  const bat = await prod('battery', `p.is_default`);
  const hdg = await prod('structure', `p.specs->>'material' = 'hdg' and p.is_default`);
  const zam = await prod('structure', `p.specs->>'material' = 'zam'`);
  const part = (p, extra = {}) => ({ product_id: p.id, brand: p.brand, label: p.label, ...p.specs, ...extra });
  const partsA = { panel: part(pan, { count: 6 }), inverter: part(inv3, { auto: true }), structure: part(hdg, { height: '6x8' }),
    cable: { makes: ['Havells', 'Polycab'], sqmm: 4, scope: 'acdc' }, box: { makes: ['Havells', 'Waaree'] },
    earthing: { rod: 'copper', length_m: 2, pits: 3 } };
  const M = await Lx('Manoj Tiwari Quote', '9811977701', 'Aryan', null, { monthly_bill: 3200, sanctioned_kw: 3, phase: 'single', own_house: true });
  const A = await asOne('Aryan', `select * from public.requirement_save($1, null, $2::jsonb, 'visit')`,
    [M.id, JSON.stringify({ system_type: 'on_grid', system_kw: 3, parts: partsA })]);
  const lead = await one(`select quote_file_no from public.leads where id = $1`, [M.id]);
  ok('the first option has no letter, and the customer\'s quote file takes its number at the first save', A.letter === null
    && /^STG\/Q\/26-27\/0\d{3}$/.test(lead.quote_file_no) && Number(lead.quote_file_no.slice(-4)) >= 101, JSON.stringify([A.letter, lead]));
  ok('the old part columns follow the parts, so Build 16 reads the same line', A.panel_brand === 'Waaree' && A.panel_count === 6
    && A.panel_watt === '580' && Number(A.inverter_kw) === 3 && A.inverter_type === 'on_grid_string' && A.structure_material === 'hdg'
    && A.structure_height === '6x8' && A.panel_in_list === true && A.name === '3 kW on-grid', JSON.stringify(A));
  const B = await asOne('Aryan', `select * from public.requirement_save($1, null, $2::jsonb, 'visit')`, [M.id, JSON.stringify({ copy_of: A.id,
    system_type: 'hybrid', system_kw: 5, parts: { ...partsA, inverter: part(hyb5, { auto: true }), battery: part(bat, { count: 1 }), panel: part(pan, { count: 9 }) } })]);
  ok('Add an option: B, started from A, with its battery', B.letter === 'B' && B.system_type === 'hybrid' && B.battery_brand === 'Deye'
    && Number(B.battery_kwh) === 5.12 && B.battery_type === 'lfp' && B.parts.earthing.pits === 3 && B.name === '5 kW hybrid, 5.12 kWh battery', JSON.stringify(B));
  const inc = await err('Aryan', `select public.quote_issue($1)`, [A.id]);
  ok('a quote with no price is not ready: what is missing is named', /quote_incomplete/.test(inc));
  ok('a discount above the role\'s limit is refused', /discount_over_limit/.test(await err('Aryan', `select public.requirement_save($1, $2, '{"price": 200000, "discount": 60000}'::jsonb)`, [M.id, A.id])));
  await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"price": 190000, "discount": 1000, "terms": {"subsidy": "auto"}}'::jsonb)`, [M.id, A.id]);
  const q1 = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  ok('the quote of option A: the file number, a copy of the parts and the price', q1.quote_no === lead.quote_file_no && q1.status === 'not_sent'
    && q1.revision === 1 && q1.parts.panel.count === 6 && Number(q1.net_cost) === 189000 && q1.terms.subsidy === 'auto', JSON.stringify(q1));
  await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"price": 192000}'::jsonb)`, [M.id, A.id]);
  const q1b = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  ok('a draft never sent is simply changed', q1b.id === q1.id && q1b.quote_no === q1.quote_no && Number(q1b.price) === 192000);
  await asOne('Aryan', `select * from public.quote_mark_sent($1, null, 'whatsapp')`, [q1.id]);
  const again = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  ok('Send again: a sent quote with nothing changed is the same quote', again.id === q1.id && again.status === 'sent');
  const v0 = (await one(`select version from public.requirement_lines where id = $1`, [A.id])).version;
  const pk = await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"pdf_kind": "full"}'::jsonb)`, [M.id, A.id]);
  const again2 = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  ok('Short or Full alone is no new version: the sent quote stays the same quote', pk.version === v0 && pk.pdf_kind === 'full'
    && again2.id === q1.id && again2.revision === 1, JSON.stringify([v0, pk.version, pk.pdf_kind, again2.revision]));
  await asOne('Aryan', `select * from public.requirement_save($1, $2, $3::jsonb)`, [M.id, A.id, JSON.stringify({ price: 199000, parts: { ...partsA, structure: part(zam, { height: '6x8' }) } })]);
  const q2 = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  const old = await one(`select state from public.quotes where id = $1`, [q1.id]);
  ok('a change after sending makes Rev 2, with what changed in words', q2.quote_no === lead.quote_file_no + ' Rev 2' && q2.revision === 2
    && q2.replaces === q1.id && old.state === 'replaced' && q2.changes === 'HDG to ZAM; ₹1,91,000 to ₹1,98,000', JSON.stringify([q2.quote_no, q2.changes]));
  await asOne('Aryan', `select * from public.requirement_save($1, $2, '{"price": 452000}'::jsonb)`, [M.id, B.id]);
  const qb = await asOne('Aryan', `select * from public.quote_issue($1)`, [B.id]);
  ok('option B is numbered -B', qb.quote_no === lead.quote_file_no + '-B' && qb.option === 'B', qb.quote_no);
  ok('the lead list carries the file number', (await asOne('Aryan', `select quote_file_no from public.lead_list where id = $1`, [M.id])).quote_file_no === lead.quote_file_no);
  await one(`update public.quotes set status = 'booked' where id = $1`, [qb.id]);
  const other = await one(`select status, note from public.quotes where id = $1`, [q2.id]);
  ok('Booked on one option: the others close as Not chosen', other.status === 'lost' && other.note === 'Not chosen', JSON.stringify(other));

  const N = await Lx('Finish Later Lead', '9811977702', 'Aryan', null, { monthly_bill: 2500 });
  ok('his own quote, due in the past, is refused', /date_in_past/.test(await err('Aryan', `select public.quote_finish_later($1, $2::jsonb)`,
    [N.id, JSON.stringify({ who: 'me', due_at: new Date(Date.now() - 3600e3).toISOString() })])));
  const pick = await one(`select private.local_at(private.working_day_from(private.local_day(now()) + 1), '15:00') as at`);
  const me = await asOne('Aryan', `select public.quote_finish_later($1, $2::jsonb) as r`, [N.id, JSON.stringify({ who: 'me', due_at: pick.at })]);
  const mt = await one(`select owner_id, due_at, title from public.tasks where id = $1`, [me.r.task]);
  ok('I finish it later: his task, due at the time he picked', mt.owner_id === who.Aryan.staff && new Date(mt.due_at).getTime() === new Date(pick.at).getTime()
    && mt.title === 'Make the quote: Finish Later Lead', JSON.stringify(mt));
  const L2 = await asOne('Aryan', `select * from public.requirement_save($1, null, '{"system_type": "on_grid", "system_kw": 4}'::jsonb, 'call')`, [N.id]);
  const of = await asOne('Aryan', `select public.quote_finish_later($1, $2::jsonb) as r`, [N.id, JSON.stringify({ who: 'office', due_hours: 6, line_id: L2.id, note: '10 kWh battery, or 5?' })]);
  const rq = await one(`select r.*, r.due_at = private.office_add(r.asked_at, 360) as six from public.quote_requests r where r.id = $1`, [of.r.request]);
  ok('the office makes it, urgent in 6 office hours, for the option named', rq.urgent && rq.due_hours === 6 && rq.six && rq.line_id === L2.id
    && rq.note === '10 kWh battery, or 5?' && rq.maker_id === who.Shravan.staff, JSON.stringify(rq));
  const sat = await one(`select (private.quote_office_due($1, 24) at time zone 'Asia/Kolkata')::text as a, (private.quote_office_due($2, 2) at time zone 'Asia/Kolkata')::text as b,
    (private.quote_office_due($3, 6) at time zone 'Asia/Kolkata')::text as c`, [IST('2026-11-21', '18:30'), IST('2026-11-25', '18:30'), IST('2026-11-26', '10:31')]);
  ok('24 hours skips the closed day; urgent hours count office hours only', sat.a === '2026-11-23 18:30:00' && sat.b === '2026-11-26 11:30:00'
    && sat.c === '2026-11-26 16:31:00', JSON.stringify(sat));
  const dt = await asOne('Aryan', `select public.quote_due_times() as d`);
  ok('the tiles show the times each choice gives', dt.d.office.map((o) => o.hours).join() === '24,6,2' && dt.d.tomorrow && dt.d.own_default
    && new Date(dt.d.office[2].at) < new Date(dt.d.office[0].at), JSON.stringify(dt.d));
  const old16 = await asOne('Anjali', `select * from public.quote_request_add($1, '{"urgent": true}'::jsonb)`, [(await Lx('Old Phone Urgent', '9811977703', 'Anjali')).id]);
  ok('an old phone\'s Urgent is 2 office hours', old16.urgent && old16.due_hours === 2);

  await asOne('Aryan', `select * from public.requirement_save($1, $2, $3::jsonb)`, [N.id, L2.id, JSON.stringify({ parts: { panel: { typed: true, text: 'Vikram  545 W', count: 8 } } })]);
  const typed = await asAll('Shravan', `select * from public.product_typed_list(7)`);
  ok('typed in quotes: what the team typed, for the office to add or merge', typed.some((t) => t.category === 'panel' && t.typed === 'vikram 545 w' && t.times >= 1 && t.last_by === 'Aryan'),
    JSON.stringify(typed));
  ok('only the product list right sees it', /not_allowed/.test(await err('Aryan', `select * from public.product_typed_list()`)));
  await asOne('Shravan', `select * from public.product_alias_set('panel', 'Vikram 545 W', 'left')`);
  ok('once left, it leaves the list', !(await asAll('Shravan', `select * from public.product_typed_list(7)`)).some((t) => t.typed === 'vikram 545 w'));

  const sq = await asOne('Shravan', `select public.settings_update('quote', '{"pdf": "full", "payments": {"booking": 40, "dispatch": 50, "after": 10}}'::jsonb) as v`);
  ok('Settings, Quote Maker: the PDF and the payments', sq.v.pdf === 'full' && sq.v.payments.booking === 40 && sq.v.numbers.prefix === 'STG/Q');
  ok('four WhatsApp texts: the first quote, a revision, the same again, and another option (request R55)', ['new', 'revised', 'again', 'option'].every((k) => sq.v.messages[k].startsWith('*Namaste {name} ji*'))
    && sq.v.messages.option.includes('one more option'));
  ok('payments that do not come to 100 are refused', /invalid_value/.test(await err('Shravan', `select public.settings_update('quote', '{"payments": {"booking": 40, "dispatch": 50, "after": 20}}'::jsonb)`)));
  const sd = await asOne('Shravan', `select public.settings_update('crm', '{"quote_due": {"own_today": "18:30", "own_switch": "16:00", "own_tomorrow": "11:00", "office_hours": 48, "urgent_hours": [3, 6]}}'::jsonb) as v`);
  const d2 = await one(`select (private.quote_due($1) at time zone 'Asia/Kolkata')::text as a`, [IST('2026-11-25', '16:30')]);
  ok('the due times sit in Settings, Sales, and the rules read them', sd.v.quote_due.office_hours === 48 && d2.a === '2026-11-26 11:00:00', JSON.stringify(d2));
  await asOne('Shravan', `select public.settings_update('crm', '{"quote_due": {"own_today": "19:00", "own_switch": "17:00", "own_tomorrow": "12:00", "office_hours": 24, "urgent_hours": [2, 6]}}'::jsonb)`);
  await asOne('Shravan', `select public.settings_update('quote', $1::jsonb)`, [JSON.stringify({ pdf: 'short', payments: { booking: 35, dispatch: 50, after: 15 }, numbers: { prefix: 'STG/Q', digits: 4, next_fy: '26-27', next: 300 } })]);
  const P = await Lx('Number Jump Lead', '9811977704', 'Aryan');
  await asOne('Aryan', `select * from public.requirement_save($1, null, '{"system_type": "on_grid", "system_kw": 2}'::jsonb)`, [P.id]);
  ok('the next number in Settings starts Arka above Quote Maker\'s last one', (await one(`select quote_file_no from public.leads where id = $1`, [P.id])).quote_file_no === 'STG/Q/26-27/0300');
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.quote_file_for($1, now())`, [P.id]))
    && /permission denied/.test(await err('Aryan', `select private.quote_office_due(now(), 6)`)));
}

console.log('\nBuild 18: follow-ups that cannot be gamed (part F, solution section 21)');
{
  await db.exec(`update public.settings set value = jsonb_set(value, '{follow_ups,on}', 'true') where key = 'crm'`);
  const D = (d, t) => IST(d, t);                       // Mon 7 Dec 2026 and the days after
  const M = (t) => D('2026-12-07', t);
  const fu = async (lead, due, owner = 'Aryan') => (await one(
    `select private.task_new($1, $2::timestamptz, 'follow_up', 'Call ' || $3, $4::timestamptz, $5, p_lead => $6) as id`,
    [CEO, M('09:00'), lead.name, due, who[owner].staff, lead.id])).id;
  const task = (id) => one(`select * from public.tasks where id = $1`, [id]);
  const moveAt = (name, id, at, to, reason, kind = null, owner = null) => one(
    `select * from private.task_move($1, $2::timestamptz, $3, $4::timestamptz, $5, $6, $7)`, [who[name].staff, at, id, to, reason, owner, kind]);
  const moveErr = (name, id, at, to, reason, kind = null) => fails(
    `select private.task_move($1, $2::timestamptz, $3, $4::timestamptz, $5, null, $6)`, [who[name].staff, at, id, to, reason, kind]);
  const talkOn = (name, lead, at, secs = 90) => one(
    `insert into public.call_records (staff_id, lead_id, phone, direction, started_at, seconds, source, device_id, status)
     values ($1, $2, $3, 'outgoing', $4::timestamptz, $5, 'dialpad', $6, 'to_log') returning id`,
    [who[name].staff, lead.id, lead.phones[0], at, secs, 'fu-' + randomUUID()]);

  const clear = (lead) => one(`update public.tasks set status = 'cancelled', outcome = 'Test' where lead_id = $1 and status = 'open'`, [lead.id]);
  const F1 = await Lx('Rules One', '9811988801', 'Aryan', M('09:00'));
  await clear(F1);
  const t1 = await fu(F1, M('11:00'));
  ok('a follow-up keeps the day it was due from the start', String((await task(t1)).due_first) === String((await task(t1)).due_at));

  // rule 2: my day is full, once, to the next working day
  const m1 = await moveAt('Aryan', t1, M('10:00'), D('2026-12-08', '11:00'), 'My day is full', 'mine');
  ok('my day is full: moved to the next working day, the due day stays', m1.moved_by_us === 1
    && (await istOf(m1.due_first)) === '2026-12-07 11:00:00' && (await istOf(m1.due_at)) === '2026-12-08 11:00:00');
  ok('my day is full only once for each follow-up', /moved_already/.test(await moveErr('Aryan', t1, M('10:05'), D('2026-12-08', '12:00'), 'My day is full', 'mine')));
  const t2 = await fu(F1, M('12:00'));
  ok('my day is full goes to the next working day at most', /too_far/.test(await moveErr('Aryan', t2, M('10:00'), D('2026-12-09', '11:00'), 'My day is full', 'mine')));
  ok('an old phone\'s My schedule is my day is full', /too_far/.test(await moveErr('Aryan', t2, M('10:00'), D('2026-12-10', '11:00'), 'My schedule')));
  ok('not reachable is a try, never a move', /try_instead/.test(await moveErr('Aryan', t2, M('10:00'), D('2026-12-08', '11:00'), 'Not reachable'))
    && /try_instead/.test(await moveErr('Aryan', t2, M('10:00'), D('2026-12-08', '11:00'), 'x', 'not_reachable')));

  // the customer asked: after a conversation, up to 30 days, and that day is the new due day
  ok('the customer asked needs a conversation in the last 24 hours', /talk_first/.test(await moveErr('Aryan', t2, M('10:00'), D('2026-12-11', '11:00'), 'Customer asked')));
  await talkOn('Aryan', F1, M('10:20'));
  const c1 = await moveAt('Aryan', t2, M('10:30'), D('2026-12-11', '11:00'), 'Customer asked', 'customer');
  ok('after a Connected call the customer sets the day: the new due day, counted as theirs', c1.moved_by_customer === 1
    && (await istOf(c1.due_first)) === '2026-12-11 11:00:00' && c1.moved_by_us === 0);
  ok('the customer\'s day is 30 days away at most, then Nurture', /nurture_instead/.test(await moveErr('Aryan', t2, M('10:40'), D('2027-01-20', '11:00'), 'x', 'customer')));

  // waiting on our side: the open quote; the follow-up wakes when it is done
  const t3 = await fu(F1, M('15:00'));
  ok('waiting on our side needs open work on the lead', /nothing_to_wait_on/.test(await moveErr('Aryan', t3, M('10:00'), M('18:00'), 'x', 'waiting')));
  const q1 = (await one(`select private.quote_task($1, $2::timestamptz, $3, $4, $5::timestamptz) as id`, [CEO, M('10:00'), F1.id, CEO, M('19:00')])).id;
  const w1 = await moveAt('Aryan', t3, M('10:10'), M('18:00'), 'Waiting on the quote', 'waiting');
  ok('waiting on the quote: it waits on that work', w1.waits_on === q1);
  await one(`update public.tasks set status = 'done', done_at = now() where id = $1`, [q1]);
  const w2 = await task(t3);
  ok('the quote done: the follow-up wakes, due now, with that as its due day', w2.waits_on === null && String(w2.due_first) === String(w2.due_at)
    && w2.reason === 'The quote is ready');
  await one(`update public.tasks set status = 'cancelled' where id = $1`, [t3]);   // woken on the real clock; out of the way

  // passing it on is not a move
  const g1 = await moveAt('Shravan', t2, M('11:00'), c1.due_at, 'Aryan is away', 'give', who.Gaurav.staff);
  ok('given to someone else: the same due day, not counted as a move', g1.owner_id === who.Gaurav.staff && g1.moved === c1.moved
    && String(g1.due_first) === String(c1.due_first));

  // rule 1: late counts from the day it was due
  const na = async (at) => (await all(`select * from private.needs_attention($1, null, $2::timestamptz)`, [CEO, at])).find((r) => r.task_id === t1);
  ok('moved to Tuesday, it is not late on Monday', !(await na(M('16:00'))));
  const late = await na(D('2026-12-08', '14:00'));
  ok('when Tuesday passes it is late since Monday', late && late.kind === 'attempt_overdue' && (await istOf(late.due_at)) === '2026-12-07 11:00:00'
    && late.late_minutes === 27 * 60, JSON.stringify(late));

  // 2 working days late: Late with the team (Build 19: a notice once, no help request; note 95)
  const lateNotices = async () => (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and title = 'Late with the team'`,
    [who.Anjali.staff])).n;
  await one(`select private.follow_ups_rescue($1::timestamptz)`, [D('2026-12-08', '15:00')]);
  ok('nothing a day late', !(await task(t1)).rescued_at);
  const n0 = await lateNotices();
  await one(`select private.follow_ups_rescue($1::timestamptz)`, [D('2026-12-09', '12:00')]);
  ok('2 working days late: the follow-up is marked and Anjali gets one notice, no help request (Build 19)', (await task(t1)).rescued_at !== null
    && (await lateNotices()) === n0 + 1 && (await one(`select count(*)::int as n from public.help_requests where lead_id = $1`, [F1.id])).n === 0);
  const tb = (await all(`select * from private.needs_attention($1, null, $2::timestamptz)`, [who.Anjali.staff, D('2026-12-09', '12:00')]))
    .find((r) => r.task_id === t1);
  ok('it shows on her list Late with the team (take_back)', tb && tb.detail.take_back === true, JSON.stringify(tb));
  await one(`select private.follow_ups_rescue($1::timestamptz)`, [D('2026-12-09', '13:00')]);
  ok('marked once', (await lateNotices()) === n0 + 1);

  // rule 3: a try counts only when Arka sees it
  const F2 = await Lx('Rules Two', '9811988802', 'Aryan', M('09:00'));
  await clear(F2);
  const t4 = await fu(F2, M('11:00'));
  const ty = await logAt('Aryan', F2, M('11:05'), 'call', 'no_answer', { task: t4, next: { type: 'call', at: M('15:00'), proposed: true } });
  ok('a typed No answer is kept as a note and moves no date', ty.kind === 'note' && ty.summary === 'Typed call by Aryan: No answer, not counted as a try'
    && (await task(t4)).status === 'open' && (await istOf((await task(t4)).due_at)) === '2026-12-07 11:00:00', ty.summary);
  ok('a typed line goes back 24 hours at most', /too_far_back/.test(await fails(
    `select private.lead_log($1, $2::timestamptz, $3, 'note', null, 'Met at the shop', '{}', $4::jsonb)`,
    [who.Aryan.staff, M('12:00'), F2.id, JSON.stringify({ at: D('2026-12-05', '12:00') })])));
  ok('past the next working day only the customer sets the day', /talk_first/.test(await fails(
    `select private.lead_log($1, $2::timestamptz, $3, 'whatsapp', null, null, '{}', '{"sent": ["brochure"]}'::jsonb, $4::jsonb, $5)`,
    [who.Aryan.staff, M('12:10'), F2.id, JSON.stringify({ type: 'call', at: D('2026-12-11', '11:00'), reason: 'Friday' }), t4])));
  const wa = await logAt('Aryan', F2, M('12:15'), 'whatsapp', null, { details: { sent: ['brochure'] }, task: t4,
    next: { type: 'call', at: D('2026-12-08', '11:00'), reason: 'Tomorrow' } });
  ok('the next working day needs no conversation', wa.kind === 'whatsapp');

  // rule 5: only the customer says Not now
  ok('Nurture with no conversation is refused', /talk_first/.test(await fails(
    `select private.lead_log($1, $2::timestamptz, $3, 'note', null, 'Not now', '{}', '{}'::jsonb, $4::jsonb)`,
    [who.Aryan.staff, M('12:30'), F2.id, JSON.stringify({ close: 'nurture', until: '2027-01-15', reason: 'Not now' })])));
  ok('an old phone\'s Nurture and Lost need one too', /talk_first/.test(await err('Aryan', `select public.lead_mark_later($1, '2027-01-15', 'Later')`, [F2.id]))
    && /talk_first/.test(await err('Aryan', `select public.lead_mark_lost($1, 'Not interested')`, [F2.id])));
  ok('a reason that quotes the customer needs a conversation in the last 7 days', /talk_first/.test(await fails(
    `select private.lead_close($1, $2::timestamptz, $3, 'price_over_budget', '{"budget": 150000}'::jsonb)`, [who.Aryan.staff, M('12:40'), F2.id])));
  await talkOn('Aryan', F2, M('12:45'));
  const cl = await one(`select * from private.lead_close($1, $2::timestamptz, $3, 'price_over_budget', '{"budget": 150000}'::jsonb)`,
    [who.Aryan.staff, M('12:50'), F2.id]);
  ok('after a conversation it closes', cl.status === 'lost' && cl.close_reason_key === 'price_over_budget');

  // the eight picks
  const F3 = await Lx('Rules Three', '9811988803', 'Aryan', M('09:00'));
  await clear(F3);
  const pick = async (said) => (await one(`select private.lead_next_proposal($1, $2::timestamptz, $3, 'talked', null, $4) as p`,
    [who.Aryan.staff, M('13:00'), F3.id, said])).p;
  const pc = await pick('comparing'), pf = await pick('family_money'), pr = await pick('ready_to_book'), pq = await pick('wants_quote'), pt = await pick('thinking');
  ok('comparing: a call the next day', pc.type === 'call' && (await istOf(pc.at)).startsWith('2026-12-08'), JSON.stringify(pc));
  ok('waiting on family or money: a call in 2 days', pf.type === 'call' && (await istOf(pf.at)).startsWith('2026-12-09'), JSON.stringify(pf));
  ok('ready to book: Collect the booking', pr.type === 'collect_booking' && pr.label === 'Collect the booking');
  ok('wants a quote: the quote', pq.type === 'quote');
  ok('thinking it over: the day they decide is asked', pt.type === 'call' && pt.at === null && pt.label === 'Call on the day they decide');
  await logAt('Aryan', F3, M('13:05'), 'call', 'talked', { details: { said: 'family_money' }, next: { type: 'call', at: pf.at, proposed: true } });
  ok('waiting on family or money shows as a risk', (await one(`select rating_why from public.leads where id = $1`, [F3.id])).rating_why.risks.includes('Waiting on family or money'));

  // Collect the booking: a day within 3 days, closed only by Won
  ok('Collect the booking is due within 3 days', /too_far/.test(await fails(
    `select private.lead_log($1, $2::timestamptz, $3, 'call', 'talked', null, '{}', '{"said": "ready_to_book"}'::jsonb, $4::jsonb)`,
    [who.Aryan.staff, M('13:10'), F3.id, JSON.stringify({ type: 'collect_booking', at: D('2026-12-14', '11:00') })])));
  await logAt('Aryan', F3, M('13:15'), 'call', 'talked', { details: { said: 'ready_to_book' }, next: { type: 'collect_booking', at: D('2026-12-09', '17:00') } });
  const cb = await openTask(F3, 'collect_booking');
  ok('ready to book: Collect the booking for the executive, the day he picked', cb && cb.owner_id === who.Aryan.staff
    && (await istOf(cb.due_at)) === '2026-12-09 17:00:00' && cb.title === 'Collect the booking: Rules Three');
  ok('the Done tick does not close it', /use_its_action/.test(await err('Aryan', `select public.task_done($1, 'Paid')`, [cb.id])));
  await one(`update public.leads set status = 'won' where id = $1`, [F3.id]);
  ok('Won closes it as Booked', (await task(cb.id)).status === 'done' && (await task(cb.id)).outcome === 'Booked');

  // rule 4: our silence never cools a lead
  const F4 = await Lx('Rules Four', '9811988804', 'Aryan', M('09:00'));
  await clear(F4);
  await one(`insert into public.timeline (at, by_staff, lead_id, kind, summary, result, verified) values (now() - interval '25 days', $1, $2, 'call', 'Call', 'talked', true)`,
    [who.Aryan.staff, F4.id]);
  await one(`select private.lead_refresh($1)`, [F4.id]);
  ok('no talk for 25 days and nobody tried: it keeps its rating', (await one(`select rating from public.leads where id = $1`, [F4.id])).rating === 'warm');
  await one(`insert into public.timeline (at, by_staff, lead_id, kind, summary, result, verified) values (now() - interval '1 day', $1, $2, 'call', 'Call', 'no_answer', true)`,
    [who.Aryan.staff, F4.id]);
  await one(`select private.lead_refresh($1)`, [F4.id]);
  const r4 = await one(`select rating, rating_why from public.leads where id = $1`, [F4.id]);
  ok('a try with no answer after the quiet days: Cold', r4.rating === 'cold' && r4.rating_why.why.includes('No talk for 21 days'), JSON.stringify(r4));

  // spot checks and the scorecard
  const picked = (await one(`select private.spot_checks_pick($1::timestamptz) as n`, [D('2026-12-09', '10:07')])).n;
  const open = await asAll('Anjali', `select * from public.spot_checks_open()`);
  ok('every Monday Arka picks Connected calls to check, for Anjali', picked >= 1 && open.some((c) => c.staff_name === 'Aryan' && c.what === 'call'), JSON.stringify(open));
  ok('the one checked does not see them', (await asAll('Aryan', `select * from public.spot_checks`)).length === 0);
  const sc = open.find((c) => c.staff_name === 'Aryan');
  ok('Nobody came needs a word', /note_required/.test(await err('Anjali', `select public.spot_check_done($1, 'nobody_came')`, [sc.id])));
  const done = await one(`select * from private.spot_check_done($1, $2::timestamptz, $3, 'not_happy', 'Says nobody explained the subsidy')`,
    [who.Anjali.staff, D('2026-12-09', '12:00'), sc.id]);
  ok('anything but Confirmed goes to the CEO', done.result === 'not_happy'
    && (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and title like 'Spot check:%'`, [CEO])).n >= 1);
  const card = await asAll('Shravan', `select * from public.scorecard('2026-12-07', '2026-12-13')`);
  const aryan = card.find((r) => r.name === 'Aryan');
  ok('the scorecard: moved by us, typed logs, spot checks flagged', aryan && aryan.moved_by_us >= 1 && aryan.typed >= 1 && aryan.spot_flagged === 1, JSON.stringify(aryan));
  ok('each person sees only their own row', (await asAll('Aryan', `select * from public.scorecard('2026-12-07', '2026-12-13')`)).every((r) => r.name === 'Aryan'));

  // the switch and the numbers in Settings, Sales
  const fs = await asOne('Shravan', `select public.settings_update('crm', '{"follow_ups": {"on": false, "customer_window_hours": 24, "customer_max_days": 30, "typed_back_hours": 24, "conversation_days": 7, "rescue_after_days": 2, "spot_checks_per_week": 2, "collect_booking_days": 3, "customer_asks_risk": 3}}'::jsonb) as v`);
  const t5 = await fu(F1, M('17:00'));
  await moveAt('Aryan', t5, M('10:00'), D('2026-12-08', '11:00'), 'My schedule');
  const off = await moveAt('Aryan', t5, M('10:05'), D('2026-12-15', '11:00'), 'My schedule');
  ok('with the rules off a follow-up moves as before', fs.v.follow_ups.on === false && off.moved === 2);
  await asOne('Shravan', `select public.settings_update('crm', '{"follow_ups": {"on": true, "customer_window_hours": 24, "customer_max_days": 30, "typed_back_hours": 24, "conversation_days": 7, "rescue_after_days": 2, "spot_checks_per_week": 2, "collect_booking_days": 3, "customer_asks_risk": 3}}'::jsonb)`);
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.fu()`))
    && /permission denied/.test(await err('Aryan', `select private.follow_ups_rescue()`))
    && /permission denied/.test(await err('Aryan', `select private.lead_log_b15($1, now(), $1, 'note')`, [F1.id])));
}

console.log('\nBuild 19: the next action, Arka plans, people report (request R72, solution sections 23 and 24)');
{
  const D = (d, t) => IST(d, t);
  const M = (t) => D('2026-12-14', t);                 // Mon 14 Dec 2026
  const task = (id) => one(`select * from public.tasks where id = $1`, [id]);
  const clear = (lead) => one(`update public.tasks set status = 'cancelled', outcome = 'Test' where lead_id = $1 and status = 'open'`, [lead.id]);
  const fu = async (lead, due, owner = 'Aryan') => (await one(
    `select private.task_new($1, $2::timestamptz, 'follow_up', 'Call ' || $3, $4::timestamptz, $5, p_lead => $6) as id`,
    [CEO, M('09:00'), lead.name, due, who[owner].staff, lead.id])).id;
  const callRec = async (name, lead, at, secs) => (await one(
    `insert into public.call_records (staff_id, lead_id, phone, direction, started_at, seconds, source, device_id, status)
     values ($1, $2, $3, 'outgoing', $4::timestamptz, $5, 'dialpad', $6, 'to_log') returning id`,
    [who[name].staff, lead.id, lead.phones[0], at, secs, 'b19-' + randomUUID()])).id;
  const logErr = (name, lead, at, kind, result, o = {}) => fails(
    `select private.lead_log($1, $2::timestamptz, $3, $4, $5, $6, $7::text[], $8::jsonb, $9::jsonb, $10, $11)`,
    [who[name].staff, at, lead.id, kind, result, o.note ?? null, o.tags ?? [], JSON.stringify(o.details ?? {}),
     o.next ? JSON.stringify(o.next) : null, o.task ?? null, o.call ?? null]);
  const openOf = async (lead, name) => (await one(`select count(*)::int as n from public.tasks where lead_id = $1 and status = 'open' and owner_id = $2`,
    [lead.id, who[name].staff])).n;

  ok('the minimum talk time sits in Settings, Sales: 20 seconds', (await one(`select value from public.settings where key = 'crm'`)).value.calls.min_talk_seconds === 20);
  ok('the CEO is named Shravan; the role stays on People', (await one(`select name from public.staff where id = $1`, [CEO])).name === 'Shravan');

  // a call shorter than the minimum talk time is a try, never Connected
  const N1 = await Lx('Next One', '9811999901', 'Aryan', M('09:00'));
  await clear(N1);
  const n1 = await fu(N1, M('11:00'));
  const short = await callRec('Aryan', N1, M('11:00'), 3);
  ok('a 3 second call cannot be logged Connected (too_short)', /too_short/.test(await logErr('Aryan', N1, M('11:01'), 'call', 'talked',
    { call: short, task: n1, details: { said: 'comparing' }, next: { type: 'call', at: D('2026-12-15', '11:00'), reason: 'Tomorrow' } })));
  ok('a call back asked in a few seconds is kept, but it is not a talk: a day past tomorrow is refused', /talk_first/.test(await logErr('Aryan', N1,
    M('11:02'), 'call', 'call_back', { call: short, task: n1, next: { type: 'call', at: D('2026-12-17', '11:00'), reason: 'Thursday' } })));
  const long = await callRec('Aryan', N1, M('11:10'), 95);
  ok('the plan decides the type: after the talk a WhatsApp in place of the call is refused (plan_decides)', /plan_decides/.test(await logErr('Aryan', N1,
    M('11:12'), 'call', 'talked', { call: long, task: n1, details: { said: 'comparing' }, next: { type: 'whatsapp', at: D('2026-12-15', '11:00'), reason: 'WhatsApp' } })));
  const l1 = await logAt('Aryan', N1, M('11:12'), 'call', 'talked', { call: long, task: n1, details: { said: 'comparing' },
    next: { type: 'call', at: D('2026-12-15', '11:00'), reason: 'Tomorrow' } });
  ok('a call over the minimum is Connected', l1.result === 'talked' && l1.verified === true);

  // with no talk the step stays the plan's; the CEO may change it, counted; a replacement keeps the old day
  const N2 = await Lx('Next Two', '9811999902', 'Aryan', M('09:00'));
  await clear(N2);
  const n2 = await fu(N2, M('11:00'));
  ok('with no talk another type is refused', /plan_decides/.test(await logErr('Aryan', N2, M('10:00'), 'note', null,
    { note: 'Will WhatsApp', task: n2, next: { type: 'whatsapp', at: M('15:00'), reason: 'WhatsApp instead' } })));
  await logAt('Shravan', N2, M('10:05'), 'note', null, { note: 'He reads WhatsApp', task: n2,
    next: { type: 'whatsapp', at: M('15:00'), reason: 'He reads WhatsApp', owner: who.Aryan.staff } });
  const w2 = await openTask(N2, 'whatsapp');
  ok('the CEO may pick another type; without an outcome it keeps the day the old one was due, a move by us', w2 && w2.moved_by_us === 1
    && (await istOf(w2.due_first)) === '2026-12-14 11:00:00' && (await istOf(w2.due_at)) === '2026-12-14 15:00:00', JSON.stringify(w2));
  ok('a second replacement without an outcome is refused (moved_already)', /moved_already/.test(await logErr('Shravan', N2, M('10:10'), 'note', null,
    { note: 'Evening', task: w2.id, next: { type: 'whatsapp', at: M('18:00'), reason: 'Evening', owner: who.Aryan.staff } })));
  ok('the replacement is on the scorecard as moved by us', (await one(`select count(*)::int as n from public.timeline where lead_id = $1 and kind = 'next_action'
    and detail->>'kind' = 'mine' and detail->>'reason' = 'Replaced'`, [N2.id])).n === 1);

  // a typed site visit is a note; an office visit is a talk only when checked in at the office that day
  const N3 = await Lx('Next Three', '9811999903', 'Aryan', M('09:00'));
  await clear(N3);
  const n3 = await fu(N3, M('11:00'));
  ok('a typed site visit does not let the customer set a day', /talk_first/.test(await logErr('Aryan', N3, M('12:00'), 'site_visit', null,
    { details: { met: 'Mr Rao' }, task: n3, next: { type: 'call', at: D('2026-12-21', '11:00'), reason: 'He decides Monday' } })));
  ok('nor close the lead', /talk_first/.test(await logErr('Aryan', N3, M('12:01'), 'site_visit', null,
    { details: { met: 'Mr Rao' }, task: n3, next: { close: 'nurture', until: '2027-01-20', reason: 'Not now' } })));
  ok('an office visit typed while not checked in at the office is not a talk', /talk_first/.test(await logErr('Aryan', N3, M('12:10'), 'office_visit', null,
    { details: { met: 'Mr Rao' }, task: n3, next: { type: 'call', at: D('2026-12-21', '11:00'), reason: 'He decides Monday' } })));
  await one(`insert into public.attendance_days (staff_id, day, check_in_at, check_in_lat, check_in_lng, away) values ($1, '2026-12-14', $2::timestamptz, 27.2, 78.0, false)
             on conflict (staff_id, day) do update set check_in_at = excluded.check_in_at, away = false`, [who.Aryan.staff, M('09:30')]);
  const ov = await logAt('Aryan', N3, M('12:20'), 'office_visit', null, { details: { met: 'Mr Rao' }, task: n3,
    next: { type: 'call', at: D('2026-12-21', '11:00'), reason: 'He decides Monday' } });
  ok('checked in at the office that day, the office visit is a talk: the customer sets the day', ov.detail.checked_in === true
    && (await istOf((await openTask(N3, 'follow_up')).due_at)) === '2026-12-21 11:00:00', JSON.stringify(ov.detail));

  // a typed talk sets the customer's day, and does not close the lead
  const N4 = await Lx('Next Four', '9811999904', 'Aryan', M('09:00'));
  await clear(N4);
  const n4 = await fu(N4, M('11:00'));
  const tt = await logAt('Aryan', N4, M('11:05'), 'whatsapp_call', 'talked', { details: { said: 'thinking' }, task: n4,
    next: { type: 'call', at: D('2026-12-18', '11:00'), reason: 'Decides Friday' } });
  ok('a typed WhatsApp call sets the customer\'s day', tt.verified === false && (await istOf((await openTask(N4, 'follow_up')).due_at)) === '2026-12-18 11:00:00');
  ok('but a typed talk does not close the lead: Not now and the customer\'s reasons need a talk Arka saw',
    /talk_first/.test(await err('Aryan', `select public.lead_mark_later($1, '2027-01-20', 'Later')`, [N4.id]))
    && /talk_first/.test(await fails(`select private.lead_close($1, $2::timestamptz, $3, 'price_over_budget', '{"budget": 150000}'::jsonb)`,
      [who.Aryan.staff, M('11:20'), N4.id])));

  // Hand back: Take it, Try once
  const today = (await one(`select private.local_day(now())::text as d`)).d;
  const handedBack = async () => ((await asAll('Shravan', `select * from public.scorecard($1::date, $1::date)`, [today])).find((r) => r.name === 'Aryan') || {}).handed_back;
  const hb0 = await handedBack();
  const H1 = await Lx('Hand One', '9811999905', 'Aryan', M('09:00'));
  ok('hand back takes a reason from the list', /invalid_value/.test(await err('Aryan', `select public.lead_hand_back($1, 'bored')`, [H1.id])));
  ok('other needs a few words', /reason_required/.test(await err('Aryan', `select public.lead_hand_back($1, 'other')`, [H1.id])));
  ok('only the one who works the lead hands it back', /not_allowed/.test(await err('Gaurav', `select public.lead_hand_back($1, 'too_busy')`, [H1.id])));
  const hb = await asOne('Aryan', `select * from public.lead_hand_back($1, 'cant_reach', 'take', 'Tried 4 times')`, [H1.id]);
  const ht = await openTask(H1, 'follow_up');
  ok('Take it (Build 20: Give up the lead): the lead is Anjali\'s at once, with a call on her day and the reason; his tasks on it close', hb.owner_id === who.Anjali.staff
    && ht && ht.owner_id === who.Anjali.staff && ht.reason === 'Given up by Aryan: can\'t reach them: Tried 4 times' && (await openOf(H1, 'Aryan')) === 0,
    JSON.stringify(ht));
  const H2 = await Lx('Hand Two', '9811999906', 'Aryan', M('09:00'));
  const h2 = await asOne('Aryan', `select * from public.lead_hand_back($1, 'language', 'try')`, [H2.id]);
  const cv = await one(`select * from public.tasks where lead_id = $1 and status = 'open' and owner_id = $2`, [H2.id, who.Aryan.staff]);
  ok('Try once (Build 20: a cover call): the lead stays his; his follow-up goes on Anjali\'s day', h2.owner_id === who.Aryan.staff
    && cv && cv.cover_id === who.Anjali.staff && cv.cover_kind === 'asked', JSON.stringify(cv));
  ok('one at a time', /covered_already/.test(await err('Aryan', `select public.lead_hand_back($1, 'language', 'try')`, [H2.id])));
  const hb1 = await handedBack();
  ok('the scorecard counts the lead given up as handed back (the cover call has its own column)', hb1 === hb0 + 1, JSON.stringify([hb0, hb1]));
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_hand_back($1, now(), $2, 'too_busy')`,
    [who.Aryan.staff, H1.id])) && /permission denied/.test(await err('Aryan', `select private.spoke_proven_since($1, now())`, [H1.id])));
}

// ================================================================ Build 20: remove or withdraw an option of the quote file
console.log('\nBuild 20: remove an option never sent, withdraw a sent one (request R73, note 106)');
{
  const R = await Lx('Remove Option Lead', '9811920001', 'Aryan', null, { monthly_bill: 3000, sanctioned_kw: 3, phase: 'single' });
  const save = (data, line = null) => asOne('Aryan', `select * from public.requirement_save($1, $2, $3::jsonb, 'visit')`, [R.id, line, JSON.stringify(data)]);
  const prod = async (cat, where) => one(`select p.*, b.name as brand from public.products p join public.product_brands b on b.id = p.brand_id
                                           where p.category = $1 and ${where} limit 1`, [cat]);
  const part = (p, extra = {}) => ({ product_id: p.id, brand: p.brand, label: p.label, ...p.specs, ...extra });
  const pan = await prod('panel', `(p.specs->>'watt')::int = 580 and b.name = 'Waaree'`);
  const inv3 = await prod('inverter', `b.name = 'Deye' and p.specs->>'type' = 'on_grid' and (p.specs->>'kw')::numeric = 3 and p.specs->>'phase' = 'single'`);
  const hdg = await prod('structure', `p.specs->>'material' = 'hdg' and p.is_default`);
  const parts = { panel: part(pan, { count: 6 }), inverter: part(inv3, { auto: true }), structure: part(hdg, { height: '6x8' }),
    cable: { makes: ['Havells', 'Polycab'], sqmm: 4, scope: 'acdc' }, box: { makes: ['Havells'] }, earthing: { rod: 'copper', length_m: 2, pits: 3 } };
  const A = await save({ system_type: 'on_grid', system_kw: 3, price: 180000, parts });
  const B = await save({ copy_of: A.id, system_kw: 4, price: 230000 });
  const C = await save({ copy_of: A.id, system_kw: 5, price: 280000 });
  const qB = await asOne('Aryan', `select * from public.quote_issue($1)`, [B.id]);
  ok('only those working the lead remove an option', /not_allowed/.test(await err('Gaurav', `select public.quote_option_remove($1)`, [B.id])));
  const rb = await asOne('Aryan', `select public.quote_option_remove($1) as r`, [B.id]);
  const lb = await one(`select active, removed_by, removed_reason from public.requirement_lines where id = $1`, [B.id]);
  ok('never sent: Remove takes the option out of the file and its draft goes', rb.r.how === 'removed' && rb.r.letter === 'B' && lb.active === false
    && lb.removed_by === who.Aryan.staff && (await one(`select count(*)::int as n from public.quotes where id = $1`, [qB.id])).n === 0, JSON.stringify([rb.r, lb]));
  ok('a removed option cannot go twice', /not_found/.test(await err('Aryan', `select public.quote_option_remove($1)`, [B.id])));
  const qA = await asOne('Aryan', `select * from public.quote_issue($1)`, [A.id]);
  await asOne('Aryan', `select * from public.quote_mark_sent($1, null, 'whatsapp')`, [qA.id]);
  ok('sent: Withdraw needs the reason', /reason_required/.test(await err('Aryan', `select public.quote_option_remove($1, '  ')`, [A.id])));
  const ra = await asOne('Aryan', `select public.quote_option_remove($1, 'Wrong panel make') as r`, [A.id]);
  const qa = await one(`select status, note from public.quotes where id = $1`, [qA.id]);
  ok('sent: Withdraw keeps the quote on record, closed with the reason, and takes the option out of the file', ra.r.how === 'withdrawn'
    && qa.status === 'lost' && qa.note === 'Withdrawn: Wrong panel make'
    && (await one(`select active from public.requirement_lines where id = $1`, [A.id])).active === false, JSON.stringify([ra.r, qa]));
  const tl = await one(`select summary from public.timeline where lead_id = $1 and kind = 'quote' order by id desc limit 1`, [R.id]);
  ok('the lead\'s timeline says what went, by whom and why', tl.summary === 'Option A, 3 kW on-grid, withdrawn by Aryan: Wrong panel make', tl.summary);
  const D = await save({ copy_of: C.id, system_kw: 6, price: 320000 });
  ok('a removed option\'s letter is not given again', D.letter === 'D', D.letter);
  const qC = await asOne('Aryan', `select * from public.quote_issue($1)`, [C.id]);
  await one(`update public.quotes set status = 'booked' where id = $1`, [qC.id]);
  ok('a booked option cannot go', /quote_booked/.test(await err('Aryan', `select public.quote_option_remove($1, 'changed mind')`, [C.id])));
  ok('the new private function is closed to staff', /permission denied/.test(await err('Aryan', `select private.quote_option_remove($1, now(), $2)`,
    [who.Aryan.staff, D.id])));
}

// ================================================================ Build 20: the lead code
console.log('\nBuild 20: the lead code, AG and a running number (request R89, note 151)');
{
  const all = await db.query(`select code, created_at from public.leads order by created_at, id`);
  const nums = all.rows.map(r => Number(r.code.replace(/\D/g, '')));
  ok('every lead has a code: two letters and a number', all.rows.every(r => /^[A-Z]{2,3}\d{4,}$/.test(r.code)), JSON.stringify(all.rows.slice(0, 3)));
  ok('no two leads share a number', new Set(nums).size === nums.length);
  const L1 = await Lx('Code Lead One', '9811930001', 'Aryan');
  const L2 = await Lx('Code Lead Two', '9811930002', 'Aryan');
  const n1 = Number(L1.code.replace(/\D/g, '')), n2 = Number(L2.code.replace(/\D/g, ''));
  ok('a new lead takes the next number, with the letters AG', /^AG\d+$/.test(L1.code) && n2 === n1 + 1 && n1 > Math.max(...nums), JSON.stringify([L1.code, L2.code]));
  await one(`update public.leads set code = 'XX1' where id = $1`, [L1.id]);
  ok('a code never changes', (await one(`select code from public.leads where id = $1`, [L1.id])).code === L1.code);
  ok('the letters are a setting, checked', (await setErr({ lead_code_letters: '' })).message === 'invalid_value' && (await setErr({ lead_code_letters: 'ABCD' })).message === 'invalid_value');
  await asOne('Shravan', `select public.settings_update('crm', '{"lead_code_letters": "mt"}') as v`);
  const L3 = await Lx('Code Lead Three', '9811930003', 'Aryan');
  ok('new letters apply to new leads only, and the series goes on', L3.code === 'MT' + (n2 + 1)
    && (await one(`select code from public.leads where id = $1`, [L2.id])).code === L2.code, L3.code);
  await asOne('Shravan', `select public.settings_update('crm', '{"lead_code_letters": "AG"}') as v`);
  ok('the lead list carries the code', (await asOne('Aryan', `select code from public.lead_list where id = $1`, [L1.id])).code === L1.code);
  ok('the new private functions are closed to staff', /permission denied/.test(await err('Aryan', `select private.lead_code_letters()`)));
}

// ================================================================ Build 20: after the visit (section 25)
console.log('\nBuild 20: after the visit, the feedback call, cover calls, Give up the lead (section 25, request R87)');
{
  const D = (d, t) => IST(d, t);
  const Mo = (t) => D('2026-12-21', t), Tu = (t) => D('2026-12-22', t), We = (t) => D('2026-12-23', t), Th = (t) => D('2026-12-24', t);
  const task = (id) => one(`select * from public.tasks where id = $1`, [id]);
  const clear = (lead) => one(`update public.tasks set status = 'cancelled', outcome = 'Test' where lead_id = $1 and status = 'open'`, [lead.id]);
  const fu = async (lead, due, owner = 'Aryan', at = Mo('09:00')) => (await one(
    `select private.task_new($1, $2::timestamptz, 'follow_up', 'Call ' || $3, $4::timestamptz, $5, p_lead => $6) as id`,
    [CEO, at, lead.name, due, who[owner].staff, lead.id])).id;
  const meet = async (lead, ended, exec = 'Aryan') => {
    const b = await one(`select * from private.survey_book($1, $2::timestamptz, $3, $4::date, 'morning', '11:00', $5)`,
      [CEO, D('2026-12-20', '10:00'), lead.id, ended.slice(0, 10), who[exec].staff]);
    await one(`update public.survey_bookings set meeting_started_at = $2::timestamptz - interval '40 minutes', status = 'confirmed' where id = $1`, [b.id, ended]);
    await one(`update public.survey_bookings set meeting_ended_at = $2::timestamptz, status = 'met' where id = $1`, [b.id, ended]);
    return one(`select * from public.visit_feedback where booking_id = $1`, [b.id]);
  };
  const rec = (name, f, at, result, concern = null, note = null, call = null) => one(
    `select * from private.visit_feedback_record($1, $2::timestamptz, $3, $4, $5, $6, $7)`, [who[name].staff, at, f.id, result, concern, note, call]);
  const recErr = (name, f, at, result, concern = null, note = null) => fails(
    `select private.visit_feedback_record($1, $2::timestamptz, $3, $4, $5, $6)`, [who[name].staff, at, f.id, result, concern, note]);
  const ist = async (ts) => (await one(`select to_char($1::timestamptz at time zone 'Asia/Kolkata', 'Dy HH24:MI') as t`, [ts])).t;

  // Part 1: the feedback call
  const F1 = await Lx('Feedback One', '9811940001', 'Aryan', Mo('09:00'));
  const f1 = await meet(F1, Mo('11:30'));
  const t1 = await task(f1.task_id);
  ok('a meeting that ends makes one feedback call for the telecaller, labelled Visit feedback', f1.caller_id === who.Anjali.staff
    && t1.kind === 'visit_feedback' && t1.owner_id === who.Anjali.staff && t1.title === 'Visit feedback' && /^Visit by Aryan, /.test(t1.reason), JSON.stringify([f1, t1.title, t1.reason]));
  ok('ended before 4 pm: due the same working day', (await ist(f1.due_at)) === 'Mon 19:00', await ist(f1.due_at));
  {
    const ns = await one(`select l.next_step, private.next_action_owner(l.id) as who from public.leads l where l.id = $1`, [F1.id]);
    const gs = await asOne('Aryan', `select next_kind from public.lead_summary($1)`, [F1.id]);
    const gm = await asOne('Aryan', `select next_owner_name from public.lead_more($1)`, [F1.id]);
    ok('the feedback call is never the lead\'s next action: its next step, the Leads list and a reminder skip it',
      ns.next_step !== 'Visit feedback' && ns.who !== who.Anjali.staff && gs.next_kind !== 'visit_feedback' && gm.next_owner_name !== 'Anjali',
      JSON.stringify([ns, gs, gm]));
  }
  const F2 = await Lx('Feedback Two', '9811940002', 'Aryan', Mo('09:00'));
  const f2 = await meet(F2, Mo('17:10'));
  ok('ended after 4 pm: due by 1 pm the next working day', (await ist(f2.due_at)) === 'Tue 13:00', await ist(f2.due_at));
  ok('only the caller (or the CEO) records it', /not_allowed/.test(await recErr('Gaurav', f1, Mo('12:00'), 'went_well')));
  ok('a concern needs its kind', /concern_required/.test(await recErr('Anjali', f1, Mo('12:00'), 'concern')));
  const r1 = await rec('Anjali', f1, Mo('12:05'), 'went_well');
  const line1 = await one(`select summary, kind, result from public.timeline where lead_id = $1 and kind = 'feedback' order by id desc limit 1`, [F1.id]);
  ok('Went well: one line, the task done', r1.result === 'went_well' && (await task(f1.task_id)).status === 'done'
    && line1.summary === 'Visit feedback by Anjali: went well', JSON.stringify(line1));
  ok('a feedback is recorded once', /feedback_done/.test(await recErr('Anjali', f1, Mo('12:10'), 'went_well')));

  // a concern: pinned, the executive's next follow-up due the next working day at the latest, on Needs attention after 2 days
  await clear(F2);
  const later = await fu(F2, Th('11:00'));
  const r2 = await rec('Anjali', f2, Tu('10:00'), 'concern', 'price', 'Thinks ZAM costs too much');
  const moved = await task(later);
  ok('Has a concern: kept with its words, and the follow-up comes to the next working day', r2.concern === 'price' && r2.note === 'Thinks ZAM costs too much'
    && (await ist(moved.due_at)) === 'Wed 11:00' && moved.reason === 'Concern: price', JSON.stringify([await ist(moved.due_at), moved.reason]));
  const na = (name, at) => one(`select coalesce(json_agg(n), '[]'::json) as rows from private.needs_attention($1, null, $2::timestamptz) n
     where n.kind = 'concern_open' and n.lead_id = $3`, [who[name].staff, at, F2.id]);
  ok('a concern open 2 working days is on the CEO\'s Needs attention, not the executive\'s', (await na('Shravan', Th('12:00'))).rows.length === 1
    && (await na('Aryan', Th('12:00'))).rows.length === 0 && (await na('Shravan', We('12:00'))).rows.length === 0);
  await one(`select private.log_event($1, $2::timestamptz, 'call', 'Call by Aryan: talked', p_lead => $3, p_result => 'talked')`, [who.Aryan.staff, We('15:00'), F2.id]);
  ok('a Connected talk after it closes the concern', (await one(`select concern_closed_at from public.visit_feedback where id = $1`, [f2.id])).concern_closed_at !== null
    && (await na('Shravan', Th('12:00'))).rows.length === 0);

  // did not happen: to the CEO only, until he decides
  const F3 = await Lx('Feedback Three', '9811940003', 'Aryan', Mo('09:00'));
  const f3 = await meet(F3, Mo('12:00'));
  await rec('Anjali', f3, Mo('15:00'), 'did_not_happen', null, 'Nobody came');
  ok('Did not happen: no line on the lead', (await one(`select count(*)::int as n from public.timeline where lead_id = $1 and kind = 'feedback'`, [F3.id])).n === 0);
  ok('the executive does not see it, the CEO does', (await asAll('Aryan', `select id from public.visit_feedback where id = $1`, [f3.id])).length === 0
    && (await asAll('Shravan', `select id from public.visit_feedback where id = $1`, [f3.id])).length === 1);
  const disp = await one(`select count(*)::int as n from private.needs_attention($1, null, $2::timestamptz) n where n.kind = 'visit_disputed'`, [CEO, Mo('16:00')]);
  ok('it is on the CEO\'s Needs attention', disp.n === 1);
  ok('only the CEO decides', /not_allowed/.test(await fails(`select private.visit_dispute_decide($1, now(), $2, false)`, [who.Anjali.staff, f3.id])));
  await one(`select private.visit_dispute_decide($1, $2::timestamptz, $3, false, 'Checked with the customer')`, [CEO, Mo('17:00'), f3.id]);
  ok('decided not done: one line on the lead, and the executive sees it now', (await one(`select summary from public.timeline where lead_id = $1 and kind = 'feedback'`, [F3.id])).summary
    === 'Visit of Mon 21 Dec by Aryan marked as not done by Shravan' && (await asAll('Aryan', `select id from public.visit_feedback where id = $1`, [f3.id])).length === 1,
    (await one(`select summary from public.timeline where lead_id = $1 and kind = 'feedback'`, [F3.id])).summary);
  const sc = await one(`select visits_disputed from private.scorecard($1, $2::timestamptz, $3::timestamptz, $3::timestamptz) where staff_id = $4`,
    [CEO, Mo('00:00'), Tu('00:00'), who.Aryan.staff]);
  ok('the scorecard counts it once decided', sc.visits_disputed === 1, JSON.stringify(sc));

  // no answer: a try; 3 tries, Not reached
  const F4 = await Lx('Feedback Four', '9811940004', 'Aryan', Mo('09:00'));
  const f4 = await meet(F4, Mo('11:00'));
  const a1 = await rec('Anjali', f4, Mo('12:00'), 'no_answer');
  ok('No answer is a try: the call comes back in 2 office hours', a1.tries === 1 && a1.result === null && (await ist((await task(f4.task_id)).due_at)) === 'Mon 14:00');
  await rec('Anjali', f4, Mo('15:00'), 'no_answer');
  const a3 = await rec('Anjali', f4, Tu('11:00'), 'no_answer');
  ok('after 3 tries: Not reached, closed', a3.result === 'not_reached' && (await task(f4.task_id)).status === 'done');

  // a booking needs no feedback call
  const F5 = await Lx('Feedback Five', '9811940005', 'Aryan', Mo('09:00'));
  const f5 = await meet(F5, Mo('11:00'));
  await one(`update public.leads set status = 'won', won_at = $2::timestamptz where id = $1`, [F5.id, Mo('11:30')]);
  ok('the lead won: the feedback call closes as Booked', (await one(`select result from public.visit_feedback where id = $1`, [f5.id])).result === 'booked'
    && (await task(f5.task_id)).status === 'cancelled');

  // Part 3: the cover call, asked
  const C1 = await Lx('Cover One', '9811940011', 'Aryan', Mo('09:00'));
  const C2 = await Lx('Cover Two', '9811940012', 'Aryan', Mo('09:00'));
  const C3 = await Lx('Cover Three', '9811940013', 'Aryan', Mo('09:00'));
  for (const c of [C1, C2, C3]) await clear(c);
  const c1 = await fu(C1, Tu('11:00')), c2 = await fu(C2, Tu('12:00')), c3 = await fu(C3, Tu('13:00'));
  const ask = (name, t, at, why, until) => one(`select * from private.cover_ask($1, $2::timestamptz, $3, $4, $5::timestamptz)`, [who[name].staff, at, t, why, until]);
  ok('only the owner asks a cover call for his follow-up', /not_allowed/.test(await fails(`select private.cover_ask($1, $2::timestamptz, $3, 'at_site', $4::timestamptz)`,
    [who.Gaurav.staff, Mo('10:00'), c1, Tu('18:00')])));
  const k1 = await ask('Aryan', c1, Mo('10:00'), 'at_site', Tu('18:00'));
  ok('asked: the follow-up goes on the office caller\'s day, the lead stays his', k1.cover_id === who.Anjali.staff && k1.cover_kind === 'asked'
    && k1.cover_reason === 'at_site' && k1.owner_id === who.Aryan.staff && (await one(`select owner_id from public.leads where id = $1`, [C1.id])).owner_id === who.Aryan.staff);
  await ask('Aryan', c2, Mo('10:05'), 'no_pickup', Tu('18:00'));
  ok('2 asked covers open at a time', /covers_full/.test(await fails(`select private.cover_ask($1, $2::timestamptz, $3, 'asked_office', $4::timestamptz)`,
    [who.Aryan.staff, Mo('10:10'), c3, Tu('18:00')])));
  const md = await one(`select count(*)::int as n from private.my_day($1, $2::timestamptz) where task_id = $3 and cover_for = $4`, [who.Anjali.staff, Tu('09:00'), c1, who.Aryan.staff]);
  ok('it is on her My Day, covering for him', md.n === 1);
  const call1 = await one(`insert into public.call_records (staff_id, lead_id, phone, direction, started_at, seconds, source, device_id, status)
     values ($1, $2, $3, 'outgoing', $4::timestamptz, 140, 'dialpad', $5, 'to_log') returning id`, [who.Anjali.staff, C1.id, C1.phones[0], Tu('11:00'), 'b20-' + randomUUID()]);
  await logAt('Anjali', C1, Tu('11:03'), 'call', 'talked', { call: call1.id, task: c1, details: { said: 'thinking' },
    next: { type: 'call', at: Th('11:00'), reason: 'Decides Thursday' } });
  const after = await one(`select owner_id from public.tasks where lead_id = $1 and status = 'open' and kind = 'follow_up'`, [C1.id]);
  ok('her call closes it and the next step goes back to the executive by itself', (await task(c1)).status === 'done' && after.owner_id === who.Aryan.staff, JSON.stringify(after));
  const sca = await one(`select covers_asked from private.scorecard($1, $2::timestamptz, $3::timestamptz, $3::timestamptz) where staff_id = $4`,
    [CEO, Mo('00:00'), Tu('00:00'), who.Aryan.staff]);
  ok('the scorecard counts covers asked', sca.covers_asked === 2, JSON.stringify(sca));

  // the cover call by itself: up to 3 a day for each executive, of follow-ups 2 working days late
  await one(`update public.tasks set status = 'cancelled', outcome = 'Test' where owner_id = $1 and status = 'open'`, [who.Gaurav.staff]);
  const G = [];
  for (let i = 0; i < 4; i++) { const g = await Lx('Late Cover ' + i, '981194002' + i, 'Gaurav', D('2026-12-14', '09:00')); await clear(g); G.push(g); }
  const gt = [];
  for (const g of G) gt.push(await fu(g, D('2026-12-16', '11:00'), 'Gaurav', D('2026-12-15', '09:00')));
  const nCov = (await one(`select private.covers_late($1::timestamptz) as n`, [Mo('10:30')])).n;
  const covered = (await one(`select count(*)::int as n from public.tasks where id = any ($1::uuid[]) and cover_kind = 'late' and cover_id = $2`, [gt, who.Anjali.staff])).n;
  ok('3 of his 4 late follow-ups become cover calls today; the 4th stays on Needs attention', nCov >= 3 && covered === 3, JSON.stringify([nCov, covered]));
  ok('a second run the same day adds none for him', (await one(`select private.covers_late($1::timestamptz) as n`, [Mo('11:00')])).n === 0
    || (await one(`select count(*)::int as n from public.tasks where id = any ($1::uuid[]) and cover_kind = 'late'`, [gt])).n === 3);
  const lateNA = await one(`select coalesce(json_agg(n.detail->'covered'), '[]'::json) as c from private.needs_attention($1, null, $2::timestamptz) n
     where n.kind = 'attempt_overdue' and n.task_id = any ($3::uuid[])`, [CEO, Mo('11:00'), gt]);
  ok('Needs attention says which are covered', lateNA.c.filter(x => x === true).length === 3 && lateNA.c.filter(x => x === false).length === 1, JSON.stringify(lateNA.c));

  // Part 4: Give up the lead, and Hand back for old phones
  const U1 = await Lx('Give Up One', '9811940031', 'Aryan', Mo('09:00'));
  await clear(U1);
  await fu(U1, Tu('11:00'));
  ok('Give up needs a reason from the list', /invalid_value/.test(await fails(`select private.lead_give_up($1, now(), $2, 'bored')`, [who.Aryan.staff, U1.id])));
  const gu = await one(`select * from private.lead_give_up($1, $2::timestamptz, $3, 'too_far')`, [who.Aryan.staff, Mo('10:00'), U1.id]);
  const gut = await one(`select title, reason, owner_id from public.tasks where lead_id = $1 and status = 'open'`, [U1.id]);
  ok('given up: with the office caller, to give to another executive or keep', gu.owner_id === who.Anjali.staff && gut.title === 'Give to an executive'
    && gut.reason === 'Given up by Aryan: too far' && gut.owner_id === who.Anjali.staff, JSON.stringify(gut));
  ok('the CEO is told', (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and title = 'Given up: Give Up One'`, [CEO])).n === 1);
  const H1 = await Lx('Hand Back Try', '9811940032', 'Aryan', Mo('09:00'));
  await clear(H1);
  const h1 = await fu(H1, Tu('11:00'));
  await one(`select * from private.lead_hand_back($1, $2::timestamptz, $3, 'cant_reach', 'try')`, [who.Aryan.staff, Mo('10:00'), H1.id]);
  ok('old phones: Try once asks a cover call on the open follow-up', (await task(h1)).cover_kind === 'asked' && (await task(h1)).cover_reason === 'no_pickup');
  const H2 = await Lx('Hand Back Take', '9811940033', 'Aryan', Mo('09:00'));
  await one(`select * from private.lead_hand_back($1, $2::timestamptz, $3, 'too_far', 'take')`, [who.Aryan.staff, Mo('10:00'), H2.id]);
  ok('old phones: Take it gives the lead up', (await one(`select owner_id from public.leads where id = $1`, [H2.id])).owner_id === who.Anjali.staff);

  // spot checks only for typed talks
  await one(`delete from public.spot_checks`);
  const S1 = await Lx('Spot Typed', '9811940041', 'Gaurav', Mo('09:00'));
  const S2 = await Lx('Spot Logged', '9811940042', 'Gaurav', Mo('09:00'));
  await one(`select private.log_event($1, $2::timestamptz, 'call', 'Call by Gaurav: talked', p_lead => $3, p_result => 'talked', p_verified => false)`, [who.Gaurav.staff, Mo('11:00'), S1.id]);
  await one(`select private.log_event($1, $2::timestamptz, 'call', 'Call by Gaurav: talked', p_lead => $3, p_result => 'talked', p_verified => true)`, [who.Gaurav.staff, Mo('11:05'), S2.id]);
  await one(`select private.spot_checks_pick($1::timestamptz)`, [Mo('18:00')]);
  const picked = (await db.query(`select lead_id from public.spot_checks where staff_id = $1`, [who.Gaurav.staff])).rows.map(r => r.lead_id);
  ok('the weekly spot checks pick only typed talks', picked.includes(S1.id) && !picked.includes(S2.id), JSON.stringify(picked));

  ok('the new private functions are closed to staff', /permission denied/.test(await err('Anjali', `select private.covers_late()`))
    && /permission denied/.test(await err('Anjali', `select private.office_caller(null, null)`)));
}

// ================================================================ Build 20: leave
console.log('\nBuild 20: leave, asked or put, the cover and the day\'s numbers (request R89)');
{
  const Fr8 = (t) => IST('2027-04-09', t), Mo = (t) => IST('2027-04-12', t), Tu = (t) => IST('2027-04-13', t);
  const We = (t) => IST('2027-04-14', t), Th = (t) => IST('2027-04-15', t), Fr = (t) => IST('2027-04-16', t);
  const leave = (id) => one(`select * from public.leaves where id = $1`, [id]);
  const askL = (name, at, from, to, reason, part = 'full', note = null) => one(
    `select * from private.leave_ask($1, $2::timestamptz, $3::date, $4::date, $5, $6, $7)`, [who[name].staff, at, from, to, reason, part, note]);
  const askErr = (name, at, from, to, reason, part = 'full') => fails(
    `select private.leave_ask($1, $2::timestamptz, $3::date, $4::date, $5, $6)`, [who[name].staff, at, from, to, reason, part]);
  const put = (by, name, at, from, to, reason, part = 'full') => one(
    `select * from private.leave_put($1, $2::timestamptz, $3, $4::date, $5::date, $6, $7)`, [who[by].staff, at, who[name].staff, from, to, reason, part]);
  const decideL = (by, l, at, yes) => one(`select * from private.leave_decide($1, $2::timestamptz, $3, $4)`, [who[by].staff, at, l.id, yes]);
  const decideErr = (by, l, at, yes) => fails(`select private.leave_decide($1, $2::timestamptz, $3, $4)`, [who[by].staff, at, l.id, yes]);
  const day = (name, d) => one(`select * from public.attendance_days where staff_id = $1 and day = $2::date`, [who[name].staff, d]);

  // asking and deciding
  const g1 = await askL('Gaurav', Fr8('09:00'), '2027-04-13', '2027-04-14', 'family', 'full', "Sister's wedding");
  ok('anyone asks for leave: it waits for those who approve attendance', g1.status === 'pending' && g1.part === 'full' && g1.note === "Sister's wedding");
  ok('those who approve attendance are told, not the person', (await one(`select count(*)::int as n from public.notifications where ref_id = $1 and kind = 'attendance_request'
     and title = 'Leave: Gaurav' and body = 'Tue 13 Apr to Wed 14 Apr · Family: Sister''s wedding' and to_staff = $2`, [g1.id, CEO])).n === 1
    && (await one(`select count(*)::int as n from public.notifications where ref_id = $1 and to_staff = $2`, [g1.id, who.Gaurav.staff])).n === 0);
  ok('a leave starts today or later', /date_in_past/.test(await askErr('Gaurav', Fr8('09:00'), '2027-04-08', '2027-04-08', 'sick')));
  ok('up to 15 days in one request', /leave_too_long/.test(await askErr('Gaurav', Fr8('09:00'), '2027-05-03', '2027-05-18', 'personal'))
    && (await askErr('Gaurav', Fr8('09:00'), '2027-05-03', '2027-05-17', 'personal')) === null);
  ok('a half day is one day', /half_one_day/.test(await askErr('Gaurav', Fr8('09:00'), '2027-06-07', '2027-06-08', 'sick', 'first_half')));
  ok('the reason is one of the picks', /invalid_value/.test(await askErr('Gaurav', Fr8('09:00'), '2027-06-07', '2027-06-07', 'holiday')));
  ok('no second leave on the same days', /leave_overlaps/.test(await askErr('Gaurav', Fr8('09:00'), '2027-04-14', '2027-04-15', 'sick')));
  await askL('Rajkumar', Fr8('09:00'), '2027-04-16', '2027-04-16', 'personal', 'first_half');
  ok('a first half and a second half of one day may both stand, and make a full day',
    (await askErr('Rajkumar', Fr8('09:00'), '2027-04-16', '2027-04-16', 'family', 'second_half')) === null
    && (await one(`select private.leave_part($1, '2027-04-16', true) as p`, [who.Rajkumar.staff])).p === 'full'
    && (await one(`select private.leave_part($1, '2027-04-16') as p`, [who.Rajkumar.staff])).p === null);
  ok('only those who approve attendance decide', /not_allowed/.test(await decideErr('Aryan', g1, Fr8('10:00'), true)));
  const m1 = await askL('Mukesh', Fr8('09:00'), '2027-04-12', '2027-04-12', 'personal');
  ok('nobody decides their own leave, nor puts themselves on leave', /not_allowed/.test(await decideErr('Mukesh', m1, Fr8('10:00'), true))
    && /not_allowed/.test(await fails(`select private.leave_put($1, $2::timestamptz, $1, '2027-04-12'::date, '2027-04-12'::date, 'sick')`, [CEO, Fr8('10:00')])));
  ok('another approver decides it', (await decideL('Sonveer', m1, Fr8('10:00'), true)).status === 'approved');
  const g1a = await decideL('Shravan', g1, Fr8('10:00'), true);
  ok('approved: the person is told', g1a.status === 'approved' && (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and ref_id = $2
     and title = 'Leave approved: Tue 13 Apr to Wed 14 Apr · Family: Sister''s wedding' and body = 'By Shravan'`, [who.Gaurav.staff, g1.id])).n === 1);
  ok('a leave is decided once', /leave_not_pending/.test(await decideErr('Mukesh', g1, Fr8('10:05'), false)));

  // the visits of those days, for the approver
  const GV = await Lx('Leave Visit', '9811950001', 'Gaurav', Fr8('09:00'));
  await one(`select * from private.survey_book($1, $2::timestamptz, $3, '2027-04-13'::date, 'morning', '11:00', $4)`, [CEO, Fr8('09:30'), GV.id, who.Gaurav.staff]);
  ok('the visits booked on those days are listed for the approver and the person, no one else',
    (await asAll('Shravan', `select lead_name from public.leave_visits($1)`, [g1.id])).map(r => r.lead_name).join() === 'Leave Visit'
    && (await asAll('Gaurav', `select lead_name from public.leave_visits($1)`, [g1.id])).length === 1
    && (await asAll('Aryan', `select lead_name from public.leave_visits($1)`, [g1.id])).length === 0);

  // the cover from the start of the day
  const GL = await Lx('Leave Cover', '9811950002', 'Gaurav', Fr8('09:00'));
  await one(`update public.tasks set status = 'cancelled', outcome = 'Test' where lead_id = $1 and status = 'open'`, [GL.id]);
  const tue = (await one(`select private.task_new($1, $2::timestamptz, 'follow_up', 'Call Leave Cover', $3::timestamptz, $4, p_lead => $5) as id`,
    [CEO, Fr8('10:00'), Tu('15:00'), who.Gaurav.staff, GL.id])).id;
  const thu = (await one(`select private.task_new($1, $2::timestamptz, 'follow_up', 'Call Leave Cover again', $3::timestamptz, $4, p_lead => $5) as id`,
    [CEO, Fr8('10:00'), Th('11:00'), who.Gaurav.staff, GL.id])).id;
  const coverer = (await one(`select private.office_caller($1, $2, $3::timestamptz) as c`, [GL.id, who.Gaurav.staff, Tu('09:30')])).c;
  await one(`select private.apply_cover($1::timestamptz)`, [Tu('09:30')]);
  const tt = await one(`select cover_id, cover_kind, cover_until from public.tasks where id = $1`, [tue]);
  ok('on leave: the calls due that day are covered from the start of the day, not an hour after it opens',
    tt.cover_id === coverer && coverer !== null && coverer !== who.Gaurav.staff && tt.cover_kind === 'leave'
    && (await istOf(tt.cover_until)) === '2027-04-14 00:00:00', JSON.stringify([tt, await istOf(tt.cover_until)]));
  ok('a call due after the leave is not', (await one(`select cover_id from public.tasks where id = $1`, [thu])).cover_id === null);
  ok('whoever covers gets one notice a day', (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and kind = 'covering'
     and title = 'Cover calls for Gaurav'`, [coverer])).n === 1);

  // checking in ends only an absence cover
  const AL = await Lx('Leave Asked', '9811950003', 'Aryan', Fr8('09:00'));
  await one(`update public.tasks set status = 'cancelled', outcome = 'Test' where lead_id = $1 and status = 'open'`, [AL.id]);
  const asked = (await one(`select private.task_new($1, $2::timestamptz, 'follow_up', 'Call Leave Asked', $3::timestamptz, $4, p_lead => $5) as id`,
    [CEO, Fr8('10:00'), Mo('16:00'), who.Aryan.staff, AL.id])).id;
  const absent = (await one(`select private.task_new($1, $2::timestamptz, 'follow_up', 'Call Leave Asked again', $3::timestamptz, $4, p_lead => $5) as id`,
    [CEO, Fr8('10:00'), Mo('17:00'), who.Aryan.staff, AL.id])).id;
  await one(`update public.tasks set cover_id = $2, cover_until = $3::timestamptz, cover_kind = 'asked', cover_at = $4::timestamptz where id = $1`,
    [asked, who.Anjali.staff, Tu('13:00'), Fr8('15:00')]);
  await one(`update public.tasks set cover_id = $2, cover_until = $3::timestamptz, cover_kind = 'leave', cover_at = $4::timestamptz where id = $1`,
    [absent, who.Anjali.staff, Tu('00:00'), Mo('09:00')]);
  await checkIn('Aryan', Mo('10:02'));
  ok('checking in ends an absence cover, never a cover call he asked for', (await one(`select cover_id from public.tasks where id = $1`, [absent])).cover_id === null
    && (await one(`select cover_id from public.tasks where id = $1`, [asked])).cover_id === who.Anjali.staff);

  // the day's numbers: half days move the office hours, a full day counts nothing
  await put('Shravan', 'Akansha', Fr8('11:00'), '2027-04-12', '2027-04-12', 'personal', 'first_half');
  const ak = await checkIn('Akansha', Mo('14:38'));
  ok('a first half: the day starts at 2:30 pm, so 2:38 pm is on time', ak.late_actual_minutes === 8 && ak.late_counted_minutes === 0, JSON.stringify(ak));
  const pk = await askL('Pankaj', Fr8('09:00'), '2027-04-13', '2027-04-13', 'sick', 'second_half');
  await decideL('Mukesh', pk, Fr8('12:00'), true);
  await checkIn('Pankaj', Tu('10:04'));
  const po2 = await checkOut('Pankaj', Tu('14:00'));
  ok('a second half: the day ends at 2:30 pm, so leaving at 2 pm is 30 minutes early', po2.early_minutes_unapproved === 30 && po2.early_minutes_approved === 0, JSON.stringify(po2));
  await put('Mukesh', 'Rajkumar', Fr8('11:00'), '2027-04-14', '2027-04-14', 'family', 'first_half');
  const sv = await checkIn('Rajkumar', We('14:50'));
  ok('late after a first half counts from 2:30 pm', sv.late_actual_minutes === 20 && sv.late_counted_minutes === 120, JSON.stringify(sv));
  await put('Shravan', 'Rajkumar', Fr8('11:00'), '2027-04-15', '2027-04-15', 'sick');
  const sf = await checkIn('Rajkumar', Th('11:30'));
  ok('a full day of leave counts nothing late', sf.late_actual_minutes === 0 && sf.late_counted_minutes === 0, JSON.stringify(sf));
  await checkIn('Anjali', Fr('15:00'));
  ok('before the leave: 5 hours late', (await day('Anjali', '2027-04-16')).late_counted_minutes === 300);
  const an = await askL('Anjali', Fr('15:05'), '2027-04-16', '2027-04-16', 'family', 'first_half');
  ok('asked for the same day it waits; the day is not counted again yet', an.status === 'pending' && (await day('Anjali', '2027-04-16')).late_counted_minutes === 300);
  await decideL('Shravan', an, Fr('15:10'), true);
  const and = await day('Anjali', '2027-04-16');
  ok('approved after the check-in: the day is counted again from 2:30 pm', and.late_actual_minutes === 30 && and.late_counted_minutes === 120, JSON.stringify(and));

  // the month: leave days, never absent
  const wd = (await one(`select count(*)::int as n from generate_series('2027-04-01'::date, '2027-04-16'::date, interval '1 day') g
     where private.is_working_day(g::date, private.att_settings())`)).n;
  const rep = await asOne('Shravan', `select * from public.attendance_month_report('2027-04-01', '2027-04-16') where name = 'Gaurav'`);
  ok('the month report counts the leave days, and they are not absent', rep.leave_days === 2 && rep.half_leave_days === 0
    && rep.absent_days + rep.leave_days === wd, JSON.stringify([rep, wd]));
  ok('the month report still reads only your own row without the right', (await asAll('Gaurav', `select name from public.attendance_month_report('2027-04-01', '2027-04-16')`))
    .map(r => r.name).join() === 'Gaurav');

  // calling off: a leave that has begun is shortened, a day taken stays
  const ar = await put('Shravan', 'Aryan', Fr8('11:00'), '2027-04-19', '2027-04-21', 'out_of_town');
  const arc = await one(`select * from private.leave_cancel($1, $2::timestamptz, $3)`, [who.Aryan.staff, IST('2027-04-20', '12:00'), ar.id]);
  ok('called off once begun: shortened to yesterday', arc.status === 'approved'
    && (await one(`select to_day::text as d from public.leaves where id = $1`, [ar.id])).d === '2027-04-19', JSON.stringify(arc));
  const gc = await one(`select * from private.leave_cancel($1, $2::timestamptz, $3)`, [CEO, Fr8('12:00'), (await askL('Gaurav', Fr8('11:30'), '2027-05-24', '2027-05-24', 'sick')).id]);
  ok('called off before it begins: cancelled, and the person is told', gc.status === 'cancelled'
    && (await one(`select count(*)::int as n from public.notifications where to_staff = $1 and ref_id = $2 and title like 'Leave called off:%'`, [who.Gaurav.staff, gc.id])).n === 1);
  ok('only the person or an approver calls it off', /not_allowed/.test(await fails(`select private.leave_cancel($1, $2::timestamptz, $3)`, [who.Aryan.staff, Fr8('12:00'), g1.id])));

  // row security, the pickers, the office caller and the new lead's telecaller
  ok('a leave is read by the person and by those who approve attendance, not by the team',
    (await asOne('Aryan', `select count(*)::int as n from public.leaves where staff_id <> $1`, [who.Aryan.staff])).n === 0
    && (await asOne('Gaurav', `select count(*)::int as n from public.leaves where staff_id = $1`, [who.Gaurav.staff])).n >= 2
    && (await asOne('Shravan', `select count(*)::int as n from public.leaves`)).n === (await one(`select count(*)::int as n from public.leaves`)).n);
  const today = (await one(`select private.local_day(now())::text as d`)).d;
  await one(`select * from private.leave_put($1, now(), $2, $3::date, $3::date, 'sick')`, [CEO, who.Anjali.staff, today]);
  const ahead = await asAll('Aryan', `select * from public.leaves_ahead()`);
  ok('everyone sees who is on leave from today on, never why', ahead.some(r => r.staff_id === who.Anjali.staff && r.part === 'full') && !('reason' in (ahead[0] || {})),
    JSON.stringify(ahead));
  const AN = await Lx('Leave Office', '9811950004', 'Gaurav');
  ok('the office caller is never someone on leave', (await one(`select l.telecaller_id = $2 as t, private.office_caller(l.id, $3) as c from public.leads l where l.id = $1`,
    [AN.id, who.Anjali.staff, who.Gaurav.staff])).c !== who.Anjali.staff);
  const NL = await Lx('Leave New Lead', '9811950005', null, null, {}, who.Gaurav.staff);
  ok('a new lead does not go to a telecaller on leave', NL.telecaller_id !== who.Anjali.staff && NL.telecaller_id !== null, JSON.stringify([NL.telecaller_id]));

  // the app's calls
  const plus20 = (await one(`select (private.local_day(now()) + 20)::text as d`)).d;
  const mine = await asOne('Gaurav', `select * from public.leave_ask($1::date, $1::date, 'personal')`, [plus20]);
  ok('the app asks with leave_ask and calls off with leave_cancel', mine.status === 'pending'
    && (await asOne('Gaurav', `select * from public.leave_cancel($1)`, [mine.id])).status === 'cancelled');
  ok('the leave rules are closed to staff', /permission denied/.test(await err('Aryan', `select private.leave_part($1, current_date)`, [who.Aryan.staff]))
    && /permission denied/.test(await err('Aryan', `select private.on_leave($1)`, [who.Aryan.staff])));
}

// ================================================================ Build 20: the simple quote (piece Q)
console.log('\nBuild 20: the simple quote: the front page, the pages, the structures, the 1 m rods (request R90)');
{
  const q1 = await asOne('Shravan', `select public.settings_update('quote', $1::jsonb) as v`,
    [JSON.stringify({ front: 'c', pages: { short: ['steps', 'front'], full: ['offer', 'price'] } })]);
  ok('Settings, Quote Maker: the front page, and the pages of each kind in their order (notes 111, 114 and 126)',
    q1.v.front === 'c' && q1.v.pages.short.join() === 'steps,front' && q1.v.pages.full.join() === 'offer,price' && q1.v.pdf === 'short', JSON.stringify(q1.v.pages));
  const qErr = (patch) => err('Shravan', `select public.settings_update('quote', $1::jsonb)`, [JSON.stringify(patch)]);
  ok('a quote shows one page at least, each once, of its own pages', /invalid_value/.test(await qErr({ pages: { short: [] } }))
    && /invalid_value/.test(await qErr({ pages: { short: ['front', 'front'] } }))
    && /invalid_value/.test(await qErr({ pages: { short: ['savings'] } }))
    && /invalid_value/.test(await qErr({ pages: { short: 'front' } }))
    && /unknown_setting/.test(await qErr({ pages: { letter: ['front'] } }))
    && /invalid_value/.test(await qErr({ front: 'b' })));
  ok('the other settings check as before', /invalid_value/.test(await err('Shravan', `select public.settings_update('crm', $1::jsonb)`,
    [JSON.stringify({ quote_due: { own_today: '19:00', own_switch: '17:00', own_tomorrow: '12:00', office_hours: 24, urgent_hours: [] } })]))
    && /invalid_value/.test(await qErr({ payments: { booking: 40, dispatch: 50, after: 20 } })));
  await asOne('Shravan', `select public.settings_update('quote', $1::jsonb)`,
    [JSON.stringify({ front: 'a', pages: { short: ['front', 'steps'], full: ['offer', 'system', 'savings', 'price', 'next'] } })]);
  const st = await all(`select p.specs->>'material' as m, p.warranty_years::float as y, b.name as make, b.is_default as d
                          from public.products p join public.product_brands b on b.id = p.brand_id where p.category = 'structure'`);
  const jsw = st.filter((r) => r.m === 'zam' || r.m === 'hdg');
  ok('ZAM and hot-dip are JSW\'s, the default make; hot-dip 15 years for now, ZAM 25 (request R86)', jsw.length >= 2
    && jsw.every((r) => r.make === 'JSW' && r.d === true) && jsw.filter((r) => r.m === 'hdg').every((r) => r.y === 15)
    && jsw.filter((r) => r.m === 'zam').every((r) => r.y === 25) && st.some((r) => r.m === 'pregi' && r.make !== 'JSW'), JSON.stringify(st));
  ok('earthing rods of 1 m, copper bonded and GI (note 115)',
    (await one(`select count(*)::int as n from public.products where category = 'earthing' and (specs->>'length_m')::numeric = 1`)).n === 2);
  ok('the settings check is closed to staff',
    /permission denied/.test(await err('Aryan', `select private.setting_check('x', '{"t": "pages", "values": ["front"]}'::jsonb, '["front"]'::jsonb)`)));
}

// ================================================================ Build 20: live location (piece G)
console.log('\nBuild 20: live location: the phone\'s key, the 10-minute points, the switch, the map\'s request (requests R88 to R90)');
{
  const LD = '2027-02-16';   // a Tuesday no other test uses
  const L = (t) => IST(LD, t);
  const keyOf = (c) => c.repeat(64);
  const KA = keyOf('a'), KB = keyOf('b'), KS = keyOf('s'), KT = keyOf('t');
  const anon = async (sql, params = []) => { await db.exec('set role anon'); try { return await one(sql, params); } finally { await db.exec('reset role'); } };
  const anonErr = async (sql, params = []) => { await db.exec('set role anon'); try { return await fails(sql, params); } finally { await db.exec('reset role'); } };
  const pt = (t, [lat, lng], extra = {}) => ({ lat, lng, at: L(t), acc: 12, speed: 0, heading: 90, battery: 64, mocked: false, ...extra });
  const push = (at, key, points = [], stops = [], live = null, state = null) => one(`select private.location_push($1::timestamptz, $2, $3::jsonb, $4::jsonb, $5::jsonb, $6::jsonb) as r`,
    [at, key, JSON.stringify(points), JSON.stringify(stops), live === null ? null : JSON.stringify(live), state === null ? null : JSON.stringify(state)]).then((x) => x.r);
  const pushErr = (...a) => push(...a).then(() => ({ message: '' }), (e) => ({ message: e.message, detail: e.detail }));
  const P_HOME = [27.2600, 78.0500], P_OFF = [27.2006, 78.0068], P_ROAD = [27.2100, 78.0200];

  ok('location.live is the owner\'s right only: not the Founder\'s, the manager\'s or View everything\'s',
    (await one(`select private.can($1, 'location.live') as c`, [who.Shravan.staff])).c === true
    && (await one(`select private.can($1, 'location.live') as c`, [who.Sonveer.staff])).c === false
    && (await one(`select private.can($1, 'location.live') as c`, [who.Mukesh.staff])).c === false
    && (await one(`select private.can($1, 'location.live') as c`, [who['View Only'].staff])).c === false);
  const att = (await one(`select value from public.settings where key = 'attendance'`)).value;
  ok('a position every 10 minutes, in Settings (5 to 60); Live location is off and is not a plain setting',
    att.trail_minutes === 10 && att.live_on === false
    && /invalid_value/.test(await err('Shravan', `select public.settings_update('attendance', '{"trail_minutes": 4}'::jsonb)`))
    && (await asOne('Shravan', `select public.settings_update('attendance', '{"trail_minutes": 15}'::jsonb) as v`)).v.trail_minutes === 15
    && /unknown_setting/.test(await err('Shravan', `select public.settings_update('attendance', '{"live_on": true}'::jsonb)`)));
  await asOne('Shravan', `select public.settings_update('attendance', '{"trail_minutes": 10}'::jsonb)`);

  // the phone's key
  ok('a key is long enough or refused', /invalid_value/.test(await err('Aryan', `select public.device_key_register('short')`)));
  const kA = await asOne('Aryan', `select public.device_key_register($1) as id`, [KA]);
  const kRow = await one(`select * from public.device_keys where id = $1`, [kA.id]);
  ok('the database keeps the key\'s SHA-256, not the key', kRow.key_hash === createHash('sha256').update(KA).digest('hex')
    && kRow.staff_id === who.Aryan.staff && !JSON.stringify(kRow).includes(KA));
  ok('nobody reads the hash from the app; the person, attendance and the CEO read the row',
    /permission denied/.test(await err('Aryan', `select key_hash from public.device_keys`))
    && (await asAll('Aryan', `select id from public.device_keys where staff_id = $1`, [who.Aryan.staff])).length === 1
    && (await asAll('Ravi (installer)', `select id from public.device_keys where staff_id = $1`, [who.Aryan.staff])).length === 0
    && (await asAll('Mukesh', `select id from public.device_keys where staff_id = $1`, [who.Aryan.staff])).length === 1);
  await asOne('Aryan', `select public.device_key_register($1) as id`, [KB]);
  const ks1 = await all(`select key_hash, revoked_at from public.device_keys where staff_id = $1 order by made_at, key_hash`, [who.Aryan.staff]);
  ok('a new phone\'s key ends the old one\'s', ks1.length === 2 && ks1.filter((k) => k.revoked_at === null).length === 1
    && (await pushErr(L('09:00'), KA)).message === 'not_allowed');
  await asOne('Aryan', `select public.device_key_register($1) as id`, [KA]);
  await asOne('Ravi (installer)', `select public.device_key_register($1) as id`, [KT]);
  await asOne('Rajkumar', `select public.device_key_register($1) as id`, [KT]);
  ok('a phone handed over signs for whoever signed in there; the old phone signs again once back',
    (await one(`select staff_id from public.device_keys where key_hash = $1`, [createHash('sha256').update(KT).digest('hex')])).staff_id === who.Rajkumar.staff
    && (await one(`select count(*)::int as n from public.device_keys where staff_id = $1 and revoked_at is null`, [who.Aryan.staff])).n === 1
    && (await one(`select revoked_at from public.device_keys where id = $1`, [kA.id])).revoked_at === null);
  await asOne('Rajkumar', `select public.device_key_drop($1)`, [KT]);
  await asOne('Sonveer', `select public.device_key_register($1) as id`, [KS]);

  // what the service sends
  ok('a wrong key: not_allowed; someone not tracked: not_tracked', (await pushErr(L('09:00'), keyOf('z'))).message === 'not_allowed'
    && (await pushErr(L('09:00'), KT)).message === 'not_allowed' && (await pushErr(L('09:00'), KS)).message === 'not_tracked');
  const r0 = await push(L('09:31'), KA, [pt('09:20', P_HOME), pt('09:30', P_HOME)]);
  const aPts = async (name) => (await asAll(name, `select at, after_hours from public.location_points where staff_id = $1 and kind = 'track'
    and at >= $2 and at < $3 order by at`, [who.Aryan.staff, L('00:00'), IST('2027-02-17', '00:00')]));
  ok('before the check-in: the points are kept as after hours, Last seen stays; not watched, the step is 10 minutes',
    r0.saved === 2 && r0.live === false && r0.step === 10 && r0.checked_in === false
    && (await all(`select after_hours from public.location_points where staff_id = $1 and kind = 'track' and at >= $2`, [who.Aryan.staff, L('00:00')])).every((x) => x.after_hours === true)
    && (await one(`select count(*)::int as n from public.staff_location where staff_id = $1 and last_at >= $2`, [who.Aryan.staff, L('00:00')])).n === 0, JSON.stringify(r0));
  await checkIn('Aryan', L('10:00'));
  const r1 = await push(L('10:21'), KA, [pt('10:10', P_OFF), pt('10:20', P_ROAD, { speed: 6.1 })]);
  const seen1 = await one(`select last_at, place_name from public.staff_location where staff_id = $1`, [who.Aryan.staff]);
  ok('inside the check-in: Last seen moves to the newest point, at the time it was taken, named as a stop is',
    r1.saved === 2 && r1.checked_in === true && seen1.last_at.getTime() === new Date(L('10:20')).getTime()
    && seen1.place_name === (await one(`select place_name from private.stop_place($1, $2, null)`, P_ROAD)).place_name, JSON.stringify([r1, seen1]));
  ok('the same points again are kept once', (await push(L('10:22'), KA, [pt('10:10', P_OFF), pt('10:20', P_ROAD)])).saved === 0);
  const nPts = async () => (await one(`select count(*)::int as n from public.location_points where staff_id = $1`, [who.Aryan.staff])).n;
  const before = await nPts();
  const b1 = await pushErr(L('10:23'), KA, { lat: 1 });
  const b2 = await pushErr(L('10:23'), KA, [pt('10:22', P_OFF), pt('10:22', [100, 78])]);
  const b3 = await pushErr(L('10:23'), KA, [pt('10:22', P_OFF, { at: IST('2027-02-12', '10:00') })]);
  const b4 = await pushErr(L('10:23'), KA, [], [], { lat: 27.2 });
  const b5 = await pushErr(L('10:23'), KA, [pt('10:22', P_OFF)], [], null, ['on']);
  const b6 = await pushErr(L('10:23'), KA, [pt('10:22', P_OFF, { mocked: 'yes' })]);
  const b7 = await pushErr(L('10:23'), KA, [], [{ lat: 27.2, lng: 78.0, arrived_at: L('10:15'), left_at: L('10:05') }]);
  ok('a malformed call saves nothing: invalid_value with where', b1.detail === 'p_points' && b2.detail === 'p_points[1]' && b3.detail === 'p_points[0]'
    && b4.detail === 'p_live' && b5.detail === 'p_state' && b6.detail === 'p_points[0]' && b7.detail === 'p_stops[0]'
    && [b1, b2, b3, b4, b5, b6, b7].every((b) => b.message === 'invalid_value') && await nPts() === before, JSON.stringify([b1, b2, b3, b4, b5, b6, b7]));
  const stopsBefore = (await one(`select count(*)::int as n from public.location_stops where staff_id = $1`, [who.Aryan.staff])).n;
  const r2 = await push(L('10:31'), KA, [pt('10:30', P_ROAD)], [{ lat: P_OFF[0], lng: P_OFF[1], arrived_at: L('09:50'), left_at: L('10:15') }]);
  ok('its stops are kept as location_sync keeps them: one that began before the check-in starts at it', r2.stops === 1
    && (await one(`select count(*)::int as n from public.location_stops where staff_id = $1 and arrived_at = $2`, [who.Aryan.staff, L('10:00')])).n === 1
    && (await one(`select count(*)::int as n from public.location_stops where staff_id = $1`, [who.Aryan.staff])).n === stopsBefore + 1);
  ok('Last seen and Silent read the points: silent 20 minutes after the newest one', (await tp(L('10:45'), 'Aryan')).silent === false
    && (await tp(L('10:51'), 'Aryan')).silent === true);

  // who reads what
  ok('the points after hours are the CEO\'s only; those inside the check-in are read as before',
    (await aPts('Shravan')).length === 5 && (await aPts('Mukesh')).length === 3 && (await aPts('View Only')).length === 3
    && (await aPts('Aryan')).length === 3 && (await aPts('Ravi (installer)')).length === 0);
  ok('location_trail: the day\'s points in order, the same way', (await asAll('Shravan', `select * from public.location_trail($1, $2::date)`, [who.Aryan.staff, LD])).length === 5
    && (await asAll('Mukesh', `select * from public.location_trail($1, $2::date)`, [who.Aryan.staff, LD])).length === 3
    && (await asAll('Aryan', `select * from public.location_trail(null, $1::date)`, [LD])).length === 3
    && /not_allowed/.test(await err('Ravi (installer)', `select public.location_trail($1, $2::date)`, [who.Aryan.staff, LD])));

  // the phone check
  const notReady = { location_on: true, always: false, battery_ok: true, notices: true };
  await push(L('10:40'), KA, [], [], null, notReady);
  await push(L('11:40'), KA, [], [], null, notReady);
  const nr = await all(`select to_staff, title, body from public.notifications where kind = 'phone_not_ready' and ref_id = $1`, [who.Aryan.staff]);
  const ph1 = (await asAll('Shravan', `select * from public.office_phones()`)).find((r) => r.staff_id === who.Aryan.staff);
  ok('a phone not ready while checked in: one notice a day to the CEO, in words; Settings shows what to fix', nr.length === 1
    && nr[0].to_staff === who.Shravan.staff && nr[0].title === 'Phone not ready: Aryan' && nr[0].body === 'Location is not allowed all the time.'
    && ph1.ready === false && ph1.missing.join() === 'Location is not allowed all the time' && ph1.has_key === true, JSON.stringify([nr, ph1]));
  await push(L('11:41'), KA, [], [], null, { location_on: true, always: true, battery_ok: true, notices: true });
  const phs = await asAll('Mukesh', `select * from public.office_phones()`);
  ok('fixed: Ready; a phone never signed in on Build 20 is not', phs.find((r) => r.staff_id === who.Aryan.staff).ready === true
    && phs.find((r) => r.staff_id === who.Pankaj.staff).has_key === false && phs.find((r) => r.staff_id === who.Pankaj.staff).ready === false
    && !phs.some((r) => r.staff_id === who.Shravan.staff)
    && /not_allowed/.test(await err('Ravi (installer)', `select * from public.office_phones()`)));

  // after the check-out
  await checkOut('Aryan', L('18:00'));
  const r3 = await push(L('18:31'), KA, [pt('18:25', P_HOME)], [{ lat: P_OFF[0], lng: P_OFF[1], arrived_at: L('17:40'), left_at: L('18:20') }]);
  const last3 = (await one(`select last_at from public.staff_location where staff_id = $1`, [who.Aryan.staff])).last_at;
  const stop3 = await one(`select left_at from public.location_stops where staff_id = $1 and arrived_at = $2`, [who.Aryan.staff, L('17:40')]);
  ok('after the check-out: the point is after hours, Last seen stays; the last stop, sent late, ends at the check-out',
    r3.checked_in === false && r3.saved === 1 && last3.getTime() === new Date(L('10:30')).getTime()
    && stop3 && stop3.left_at.getTime() === new Date(L('18:00')).getTime()
    && (await aPts('Mukesh')).length === 3 && (await aPts('Shravan')).length === 6, JSON.stringify([r3, last3, stop3]));
  const llM = (await asAll('Mukesh', `select * from public.location_latest()`)).find((r) => r.staff_id === who.Aryan.staff);
  const llS = (await asAll('Shravan', `select * from public.location_latest()`)).find((r) => r.staff_id === who.Aryan.staff);
  ok('the map\'s pins: attendance sees Last seen; the CEO sees the newest at any hour, marked after hours',
    llM.at.getTime() === new Date(L('10:30')).getTime() && llM.after_hours === false && llM.live === false && llM.battery === 64
    && llS.at.getTime() === new Date(L('18:25')).getTime() && llS.after_hours === true && llS.lat === P_HOME[0], JSON.stringify([llM, llS]));
  ok('the pins are read by attendance and the CEO only', /not_allowed/.test(await err('Ravi (installer)', `select * from public.location_latest()`))
    && (await asAll('View Only', `select * from public.location_latest()`)).length > 0);

  // live, his side
  ok('the map\'s request needs Live location on: live_off', /live_off/.test(await err('Shravan', `select public.live_watch()`)));
  ok('only location.live switches it', /not_allowed/.test(await err('Mukesh', `select public.live_switch(true)`))
    && /not_allowed/.test(await err('View Only', `select public.live_switch(true)`)) && /not_allowed/.test(await err('Sonveer', `select public.live_switch(true)`)));
  ok('he switches it on; it is in the activity log', (await asOne('Shravan', `select public.live_switch(true) as v`)).v === true
    && (await one(`select value->>'live_on' as v from public.settings where key = 'attendance'`)).v === 'true'
    && (await one(`select count(*)::int as n from public.activity_log where action = 'settings.updated' and detail->>'live_on' = 'true'`)).n === 1);
  const KG = keyOf('g');
  await asOne('Gaurav', `select public.device_key_register($1) as id`, [KG]);
  const tokG = 'fcm-token-gaurav-' + 'y'.repeat(40);
  await as('Gaurav', () => one(`select public.push_register($1, 'android')`, [tokG]));
  const w1 = await asOne('Shravan', `select public.live_watch() as w`);
  const wakes1 = await all(`select staff_id, why from public.live_wakes where pushed_at is null`);
  ok('his map watches every office phone for two minutes and wakes the quiet ones', w1.w.woken >= 1
    && wakes1.some((w) => w.staff_id === who.Gaurav.staff && w.why === 'live')
    && (await one(`select count(*)::int as n from public.live_watches where watcher = $1 and staff_id is null and until > now()`, [who.Shravan.staff])).n === 1, JSON.stringify([w1, wakes1]));
  const w2 = await asOne('Shravan', `select public.live_watch() as w`);
  ok('renewed within the two minutes: the same watch, no second wake within the minute', w2.w.woken === 0
    && (await one(`select count(*)::int as n from public.live_watches where watcher = $1`, [who.Shravan.staff])).n === 1);
  const hook = (await one(`select token from private.hooks where name = 'push'`)).token;
  const dueW = (await one(`select public.push_due($1) as r`, [hook])).r.wake;
  const mineW = dueW.filter((w) => w.staff_id === who.Gaurav.staff);
  ok('the server function gets the wake with the phone\'s token', mineW.length === 1 && mineW[0].tokens.includes(tokG), JSON.stringify(dueW));
  await one(`select public.push_done($1, '{}'::uuid[], '{}'::text[], $2::uuid[])`, [hook, mineW.map((w) => w.id)]);
  ok('once sent it is not sent again; the old call (three arguments) still works',
    !(await one(`select public.push_due($1) as r`, [hook])).r.wake.some((w) => w.staff_id === who.Gaurav.staff)
    && (await one(`select public.push_done($1, '{}'::uuid[], '{}'::text[]) as r`, [hook])).r.sent === 0);
  const nowIso = () => new Date(Date.now()).toISOString();
  const live1 = await anon(`select public.location_push($1, '[]'::jsonb, '[]'::jsonb, $2::jsonb) as r`,
    [KG, JSON.stringify({ lat: 27.2150, lng: 78.0250, at: nowIso(), acc: 8, speed: 6.1, heading: 45, battery: 62, mocked: false })]);
  const lpS = await asAll('Shravan', `select * from public.live_positions where staff_id = $1`, [who.Gaurav.staff]);
  ok('the phone, signed with its key and no session, answers live: its position now is the live one', live1.r.live === true && !!live1.r.until
    && lpS.length === 1 && lpS[0].lat === 27.215 && lpS[0].battery === 62, JSON.stringify([live1, lpS]));
  const kept = (await one(`select count(*)::int as n from public.location_points where staff_id = $1 and lat = 27.215`, [who.Gaurav.staff])).n;
  ok('a live position is not kept in the trail; only the newest is, and only he reads it', kept === 0
    && (await asAll('Mukesh', `select * from public.live_positions`)).length === 0 && (await asAll('View Only', `select * from public.live_positions`)).length === 0);
  const llLive = (await asAll('Shravan', `select * from public.location_latest()`)).find((r) => r.staff_id === who.Gaurav.staff);
  const llMukesh = (await asAll('Mukesh', `select * from public.location_latest()`)).find((r) => r.staff_id === who.Gaurav.staff);
  ok('his pin is live, with speed and accuracy; the manager\'s is not', llLive.live === true && llLive.speed === 6.1 && llLive.accuracy_m === 8
    && llLive.lat === 27.215 && llMukesh.live === false && llMukesh.lat !== 27.215, JSON.stringify([llLive, llMukesh]));
  await asOne('Shravan', `select public.live_unwatch()`);
  const live2 = await anon(`select public.location_push($1) as r`, [KG]);
  ok('his map closed: the phone falls back to the trail at its next call', live2.r.live === false);
  await asOne('Shravan', `select public.live_watch($1) as w`, [who.Gaurav.staff]);
  ok('he may watch one person', (await anon(`select public.location_push($1) as r`, [KG])).r.live === true
    && (await anon(`select public.location_push($1) as r`, [KA])).r.live === false
    && /invalid_value/.test(await err('Shravan', `select public.live_watch($1)`, [who.Sonveer.staff])));
  await asOne('Shravan', `select public.live_switch(false)`);
  ok('switched off: nothing stays live and the phones are told', (await one(`select count(*)::int as n from public.live_positions`)).n === 0
    && (await anon(`select public.location_push($1) as r`, [KG])).r.live === false
    && /live_off/.test(await err('Shravan', `select public.live_watch()`)));

  // the server's check every 15 minutes
  const q1 = (await one(`select private.wake_quiet(now() + interval '20 minutes') as n`)).n;
  const q2 = (await one(`select private.wake_quiet(now() + interval '25 minutes') as n`)).n;
  ok('a tracked phone quiet for 15 minutes gets a wake, at any hour; not again within 15 minutes', q1 === 1 && q2 === 0
    && (await one(`select why from public.live_wakes where staff_id = $1 order by made_at desc limit 1`, [who.Gaurav.staff])).why === 'quiet', JSON.stringify([q1, q2]));
  ok('the nightly prune keeps the wakes a day', (await one(`select private.trail_prune(now() + interval '2 days') as n`)).n >= 0
    && (await one(`select count(*)::int as n from public.live_wakes`)).n === 0);
  ok('the new private functions are closed to staff',
    /permission denied/.test(await err('Aryan', `select private.location_push(now(), 'x', null, null, null, null)`))
    && /permission denied/.test(await err('Aryan', `select private.key_hash('x')`))
    && /permission denied/.test(await err('Aryan', `select private.wake_quiet(now())`))
    && /permission denied/.test(await anonErr(`select private.device_staff('x')`)));
  ok('signed out, only the service\'s call opens: the map\'s functions need a session',
    /permission denied/.test(await anonErr(`select public.live_watch()`)) && /permission denied/.test(await anonErr(`select * from public.location_latest()`))
    && /permission denied/.test(await anonErr(`select public.device_key_register($1)`, [KB])));
}


console.log('\nSuryaX on the leads: Use SuryaX, the leads to pick, the plans kept on the lead (request R94)');
{
  const anonErr = async (sql, params = []) => { await db.exec('set role anon'); try { return await fails(sql, params); } finally { await db.exec('reset role'); } };
  const sx = (await all(`select key, scope, area from public.rights where key = 'suryax.use'`))[0];
  ok('Use SuryaX is a right of one person, switched on the person\'s page', sx && sx.scope === 'person' && sx.area === 'team', JSON.stringify(sx));
  ok('whoever holds People and roles has it from the start; a sales executive does not',
    (await asOne('Shravan', `select public.suryax_me() as m`)).m.use === true
    && (await asOne('Gaurav', `select public.suryax_me() as m`)).m.use === false);
  const SL = await asOne('Anjali', `select * from public.lead_create('Surya Prakash', '9811199901', 'Kamla Nagar', 'call', '{}', $1)`, [who.Gaurav.staff]);
  const SLother = await asOne('Anjali', `select * from public.lead_create('Other Lead', '9811199902', 'Sikandra', 'call', '{}', $1)`, [who.Aryan.staff]);
  ok('without the switch SuryaX is closed to him', /suryax_off/.test(await err('Gaurav', `select public.suryax_leads()`))
    && /suryax_off/.test(await err('Gaurav', `select public.roof_plans_mine()`)));
  ok('only People and roles switch it', /not_allowed/.test(await err('Gaurav', `select public.staff_set_right($1, 'suryax.use', true)`, [who.Gaurav.staff])));
  for (const n of ['Gaurav', 'Aryan', 'Anjali']) await asOne('Shravan', `select public.staff_set_right($1, 'suryax.use', true)`, [who[n].staff]);
  ok('switched on, his login opens SuryaX with his name', (await asOne('Gaurav', `select public.suryax_me() as m`)).m.name === 'Gaurav');

  // the leads to pick from: those he works, found by the code's number, the name or part of the phone number
  const code = (await one(`select code from public.leads where id = $1`, [SL.id])).code;
  const num = code.replace(/\D/g, '');
  const pick = async (q) => (await asOne('Gaurav', `select public.suryax_leads($1) as r`, [q])).r;
  const all1 = (await asOne('Gaurav', `select public.suryax_leads() as r`)).r;
  ok('he picks from the leads he works, not another executive\'s', all1.some((l) => l.id === SL.id) && !all1.some((l) => l.id === SLother.id), JSON.stringify(all1.map((l) => l.code)));
  ok('a lead is found by its code with or without the letters, its name, or part of its phone number',
    (await pick(num)).some((l) => l.id === SL.id) && (await pick(code)).some((l) => l.id === SL.id)
    && (await pick('surya pra')).some((l) => l.id === SL.id) && (await pick('99901')).some((l) => l.id === SL.id)
    && (await pick('zzzz')).length === 0);
  await asOne('Gaurav', `select * from public.requirement_save($1, null, $2::jsonb, 'visit')`, [SL.id, JSON.stringify({
    system_type: 'on_grid', system_kw: 3, subsidy: 'central_and_state', panel_brand: 'Waaree', panel_watt: '620', panel_count: 5,
    panel_in_list: true, structure_material: 'zam', structure_mounting: 'elevated', structure_height: '6x8' })]);
  const facts = (await asOne('Gaurav', `select public.suryax_lead($1) as r`, [SL.id])).r;
  ok('the lead\'s facts for a new plan: its code, name, phone, and the newest requirement\'s size, panel and structure',
    facts.code === code && facts.name === 'Surya Prakash' && facts.phones[0] === '9811199901' && facts.works === true
    && Number(facts.requirement.system_kw) === 3 && facts.requirement.panel_watt === '620' && facts.requirement.structure_material === 'zam'
    && facts.plans.length === 0, JSON.stringify(facts));
  ok('another executive\'s lead is not open to him', /not_allowed/.test(await err('Gaurav', `select public.suryax_lead($1)`, [SLother.id])));

  // saving: the whole plan, its version counted; a save from an older version is refused, never overwritten
  const plan = { v: 5, id: 'plan-sx001', site: { customer: 'Surya Prakash' }, blocks: [], tables: [] };
  const summary = { kwp: 3.1, panels: 5, panel: 'Waaree 620 W', structure: 'Prefab kit, ZAM, 3 kW set', fits: true };
  const save = (name, id, lead, base, p = plan) => asOne(name, `select public.roof_plan_save($1, $2, $3, $4::jsonb, $5::jsonb, 'Surya Prakash', '6.0.0') as r`,
    [id, lead, base, JSON.stringify(p), JSON.stringify(summary)]);
  const s1 = (await save('Gaurav', 'plan-sx001', SL.id, 0)).r;
  const s2 = (await save('Gaurav', 'plan-sx001', SL.id, 1)).r;
  ok('the first save keeps the plan on the lead as version 1, the next as version 2', s1.version === 1 && s2.version === 2 && s1.lead_id === SL.id, JSON.stringify([s1, s2]));
  const stale = await as('Gaurav', async () => { try { await db.query(`select public.roof_plan_save('plan-sx001', $1, 1, '{"v": 5}'::jsonb)`, [SL.id]); return null; } catch (e) { return e; } });
  ok('a save from an older version is refused with the newest version, and nothing is overwritten',
    stale && /stale_version/.test(stale.message) && stale.detail === '2'
    && (await one(`select version, plan->'site'->>'customer' as c from public.roof_plans where id = 'plan-sx001'`)).c === 'Surya Prakash');
  const SL2 = await asOne('Anjali', `select * from public.lead_create('Second Lead', '9811199903', 'Agra', 'call', '{}', $1)`, [who.Gaurav.staff]);
  ok('a plan stays on its lead', /other_lead/.test(await err('Gaurav', `select public.roof_plan_save('plan-sx001', $1, 2, '{"v": 5}'::jsonb)`, [SL2.id])));
  ok('only whoever works the lead saves a plan on it', /not_allowed/.test(await err('Aryan', `select public.roof_plan_save('plan-sx002', $1, 0, '{"v": 5}'::jsonb)`, [SL.id]))
    && /not_allowed/.test(await err('Anjali', `select public.roof_plan_save('plan-sx002', $1, 0, '{"v": 5}'::jsonb)`, [SL.id])));
  ok('a plan bigger than 1.5 MB is refused, and a name that is not an id',
    /plan_too_big/.test(await err('Gaurav', `select public.roof_plan_save('plan-sx003', $1, 0, $2::jsonb)`, [SL.id, JSON.stringify({ v: 5, big: 'x'.repeat(1600000) })]))
    && /invalid_value/.test(await err('Gaurav', `select public.roof_plan_save('a b', $1, 0, '{"v": 5}'::jsonb)`, [SL.id])));

  // reading: whoever sees the lead; the lead page reads the table itself
  const got = (await asOne('Anjali', `select public.roof_plan_get('plan-sx001') as r`)).r;
  ok('whoever watches the lead opens the plan, with the lead\'s code and who saved it last',
    got.version === 2 && got.code === code && got.updated_by === 'Gaurav' && got.plan.site.customer === 'Surya Prakash', JSON.stringify({ ...got, plan: undefined }));
  ok('another executive does not', /not_allowed/.test(await err('Aryan', `select public.roof_plan_get('plan-sx001')`)));
  ok('row security: the table shows the plan to those who see the lead only',
    (await asAll('Gaurav', `select id, summary from public.roof_plans`)).length === 1 && (await asAll('Anjali', `select id from public.roof_plans`)).length === 1
    && (await asAll('Aryan', `select id from public.roof_plans`)).length === 0 && (await asAll('View Only', `select id from public.roof_plans`)).length === 1);
  ok('nobody writes the table directly', /permission denied/.test(await err('Gaurav', `insert into public.roof_plans (id, lead_id, plan, made_by, made_at, updated_by, updated_at)
    values ('plan-x1', $1, '{}', $2, now(), $2, now())`, [SL.id, who.Gaurav.staff]))
    && /permission denied/.test(await err('Gaurav', `update public.roof_plans set version = 9`)));
  const mine = (await asOne('Gaurav', `select public.roof_plans_mine() as r`)).r;
  ok('a new phone lists his plans, with the lead\'s code, newest first', mine.length === 1 && mine[0].id === 'plan-sx001' && mine[0].code === code && mine[0].version === 2);
  ok('the lead\'s facts now list its plan', (await asOne('Gaurav', `select public.suryax_lead($1) as r`, [SL.id])).r.plans[0].id === 'plan-sx001');
  ok('the new private functions are closed to staff and the public ones to the signed out',
    /permission denied/.test(await err('Gaurav', `select private.roof_plan_save($1, now(), 'plan-x2', $2, 0, '{}'::jsonb, '{}'::jsonb, null, null)`, [who.Gaurav.staff, SL.id]))
    && /permission denied/.test(await err('Gaurav', `select private.suryax_need($1)`, [who.Gaurav.staff]))
    && /permission denied/.test(await anonErr(`select public.suryax_leads()`)) && /permission denied/.test(await anonErr(`select public.roof_plan_get('plan-sx001')`)));
  await asOne('Shravan', `select public.staff_set_right($1, 'suryax.use', false)`, [who.Gaurav.staff]);
  ok('switched off, SuryaX closes for him; his plan stays on the lead', /suryax_off/.test(await err('Gaurav', `select public.roof_plans_mine()`))
    && (await one(`select count(*)::int as n from public.roof_plans where lead_id = $1`, [SL.id])).n === 1);

  // Request R95: the Project Coordinator, the technical survey in SuryaX, the design PDF's link
  console.log('\nThe Project Coordinator and the roof design: the survey in SuryaX, the PDF link (request R95)');
  const anon2 = async (sql, params = []) => { await db.exec('set role anon'); try { return await fails(sql, params); } finally { await db.exec('reset role'); } };
  const pc = await one(`select r.name, r.key, r.is_system from public.roles r where r.key = 'installation_lead'`);
  ok('the role of the technical survey and the installation is named Project Coordinator', pc.name === 'Project Coordinator' && pc.is_system === true);
  ok('its person is Rajkumar, and the sample name is gone',
    (await one(`select count(*)::int as n from public.staff where name = 'Saurav'`)).n === 0
    && (await one(`select private.first_with_role('installation_lead') as id`)).id === who.Rajkumar.staff);
  ok('he has Use SuryaX from the start', (await asOne('Rajkumar', `select public.suryax_me() as m`)).m.use === true);
  ok('before a survey is asked of him, another executive\'s lead is closed to him',
    !(await asOne('Rajkumar', `select public.suryax_leads() as r`)).r.some((l) => l.id === SL2.id)
    && /not_allowed/.test(await err('Rajkumar', `select public.suryax_lead($1)`, [SL2.id]))
    && /not_allowed/.test(await err('Rajkumar', `select public.roof_plan_save('plan-pc001', $1, 0, '{"v": 5}'::jsonb)`, [SL2.id])));
  await asOne('Shravan', `select public.staff_set_right($1, 'suryax.use', true)`, [who.Gaurav.staff]);
  const askAt = (await one(`select now() + interval '3 hours' as t`)).t;
  const tsv = await asOne('Gaurav', `select * from public.site_check_ask($1, $2, array['shadow_area', 'structure_height'], 'Roof plan before the quote')`, [SL2.id, askAt]);
  ok('the technical survey a sales executive asks goes to the Project Coordinator', tsv.installer_id === who.Rajkumar.staff && tsv.status === 'asked');
  const pcLeads = (await asOne('Rajkumar', `select public.suryax_leads() as r`)).r;
  ok('the lead of his survey is in his SuryaX list, first, with the survey\'s time',
    pcLeads.length > 0 && pcLeads[0].id === SL2.id && !!pcLeads[0].survey_at, JSON.stringify(pcLeads.map((l) => [l.code, l.survey_at])));
  const pcFacts = (await asOne('Rajkumar', `select public.suryax_lead($1) as r`, [SL2.id])).r;
  ok('he reads the lead\'s facts with what the survey asks', pcFacts.name === 'Second Lead' && pcFacts.works === true
    && pcFacts.survey && pcFacts.survey.id === tsv.id && pcFacts.survey.what.includes('shadow_area') && pcFacts.survey.asked_by === 'Gaurav', JSON.stringify(pcFacts.survey));
  const pcSave = (await asOne('Rajkumar', `select public.roof_plan_save('plan-pc001', $1, 0, $2::jsonb, $3::jsonb, 'Second Lead', '6.1.0') as r`,
    [SL2.id, JSON.stringify({ v: 5, id: 'plan-pc001', site: { customer: 'Second Lead' } }), JSON.stringify({ kwp: 4.96, panels: 8, fits: true })])).r;
  ok('and saves the roof plan on it', pcSave.version === 1 && pcSave.lead_id === SL2.id);
  ok('the table shows it to him and to the lead\'s executive, and his list of plans has it',
    (await asAll('Rajkumar', `select id from public.roof_plans where id = 'plan-pc001'`)).length === 1
    && (await asAll('Gaurav', `select id from public.roof_plans where id = 'plan-pc001'`)).length === 1
    && (await asAll('Aryan', `select id from public.roof_plans where id = 'plan-pc001'`)).length === 0
    && (await asOne('Rajkumar', `select public.roof_plans_mine() as r`)).r.some((p) => p.id === 'plan-pc001'));
  ok('the executive opens the surveyor\'s plan and saves the next version', (await asOne('Gaurav', `select public.roof_plan_get('plan-pc001') as r`)).r.updated_by === 'Rajkumar'
    && (await asOne('Gaurav', `select public.roof_plan_save('plan-pc001', $1, 1, '{"v": 5, "id": "plan-pc001"}'::jsonb) as r`, [SL2.id])).r.version === 2);
  ok('a lead with no survey of his stays closed', /not_allowed/.test(await err('Rajkumar', `select public.roof_plan_save('plan-pc002', $1, 0, '{"v": 5}'::jsonb)`, [SLother.id])));

  // the design PDF: one link per plan, a Google Drive address, written by whoever may save the plan
  const ready = (await asOne('Rajkumar', `select public.roof_plan_pdf_ready('plan-pc001') as r`)).r;
  ok('before the upload the server learns the lead\'s code and name, the version and that no PDF is kept yet',
    ready.name === 'Second Lead' && /^AG\d+$/.test(ready.code) && ready.version === 2 && ready.pdf_file === null, JSON.stringify(ready));
  const link1 = 'https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUvWxYz012345/view?usp=drivesdk';
  const set1 = (await asOne('Rajkumar', `select public.roof_plan_pdf_set('plan-pc001', $1, '1AbCdEfGhIjKlMnOpQrStUvWxYz012345') as r`, [link1])).r;
  const row1 = await one(`select version, pdf_link, pdf_file, pdf_version, pdf_by, pdf_at is not null as at from public.roof_plans where id = 'plan-pc001'`);
  ok('the link is written on the plan with the version it shows and who shared it; the plan\'s version stays',
    set1.pdf_link === link1 && row1.version === 2 && row1.pdf_version === 2 && row1.pdf_by === who.Rajkumar.staff && row1.at === true
    && row1.pdf_file === '1AbCdEfGhIjKlMnOpQrStUvWxYz012345', JSON.stringify(row1));
  ok('the next PDF finds the file to replace', (await asOne('Gaurav', `select public.roof_plan_pdf_ready('plan-pc001') as r`)).r.pdf_file === '1AbCdEfGhIjKlMnOpQrStUvWxYz012345');
  ok('only a Google Drive address is taken, and only a version the plan has',
    /invalid_value/.test(await err('Rajkumar', `select public.roof_plan_pdf_set('plan-pc001', 'https://example.com/x.pdf')`))
    && /invalid_value/.test(await err('Rajkumar', `select public.roof_plan_pdf_set('plan-pc001', 'http://drive.google.com/file/d/abcdefgh')`))
    && /invalid_value/.test(await err('Rajkumar', `select public.roof_plan_pdf_set('plan-pc001', $1, null, 9)`, [link1])));
  ok('whoever cannot save the plan cannot set its link', /not_allowed/.test(await err('Aryan', `select public.roof_plan_pdf_set('plan-pc001', $1)`, [link1]))
    && /not_allowed/.test(await err('Aryan', `select public.roof_plan_pdf_ready('plan-pc001')`))
    && /not_found/.test(await err('Rajkumar', `select public.roof_plan_pdf_ready('plan-none')`)));
  ok('the lead\'s facts and the opened plan carry the link', (await asOne('Gaurav', `select public.suryax_lead($1) as r`, [SL2.id])).r.plans[0].pdf_link === link1
    && (await asOne('Gaurav', `select public.roof_plan_get('plan-pc001') as r`)).r.pdf_link === link1);
  ok('the new functions are closed to the signed out, the private ones to staff',
    /permission denied/.test(await anon2(`select public.roof_plan_pdf_ready('plan-pc001')`))
    && /permission denied/.test(await anon2(`select public.roof_plan_pdf_set('plan-pc001', $1)`, [link1]))
    && /permission denied/.test(await err('Rajkumar', `select private.roof_plan_pdf_set($1, now(), 'plan-pc001', $2, null, null)`, [who.Rajkumar.staff, link1]))
    && /permission denied/.test(await err('Rajkumar', `select private.roof_plan_pdf_ready($1, 'plan-pc001')`, [who.Rajkumar.staff])));

  // Request R96: the design link, the page the customer opens and what he answers on it
  console.log('\nThe design link: made, opened, approved, a change asked for (request R96)');
  const page = async (sql, params = []) => { await db.exec('set role anon'); try { return (await db.query(sql, params)).rows[0]; } finally { await db.exec('reset role'); } };
  const pageErr = async (sql, params = []) => { await db.exec('set role anon'); try { return await fails(sql, params); } finally { await db.exec('reset role'); } };
  const design = { v: 1, who: { name: 'Second Lead', city: 'Agra' }, sum: { kwp: 4.96, count: 8 } };
  const make = (name, plan, version, d = design) => asOne(name, `select public.design_link_make($1, $2, $3::jsonb, 'SuryaX 6.20.0') as r`, [plan, version, JSON.stringify(d)]);
  const notes = async (kind) => (await all(`select s.name, n.title, n.body, n.ref_table from public.notifications n join public.staff s on s.id = n.to_staff where n.kind = $1 order by n.created_at, s.name`, [kind]));
  const lines = async () => (await all(`select summary, note, by_staff from public.timeline where lead_id = $1 and kind = 'document' order by id`, [SL2.id]));
  ok('a phone that is behind Arka cannot make a link: it syncs first', /stale_version/.test(await err('Gaurav', `select public.design_link_make('plan-pc001', 1, '{"v":1}'::jsonb)`)));
  ok('whoever does not work the lead cannot make one, and nothing is made of a plan that is not there',
    /not_allowed/.test(await err('Aryan', `select public.design_link_make('plan-pc001', 2, '{"v":1}'::jsonb)`))
    && /not_found/.test(await err('Gaurav', `select public.design_link_make('plan-none', 1, '{"v":1}'::jsonb)`))
    && /invalid_value/.test(await err('Gaurav', `select public.design_link_make('plan-pc001', 2, '[1]'::jsonb)`))
    && /design_too_big/.test(await err('Gaurav', `select public.design_link_make('plan-pc001', 2, $1::jsonb)`, [JSON.stringify({ big: 'x'.repeat(950000) })])));
  const d1 = (await make('Gaurav', 'plan-pc001', 2)).r;
  ok('a link is made: ten letters and digits nobody can guess, Design 1 of the plan, not opened, not approved',
    /^[2-9A-HJKMNP-Z]{10}$/.test(d1.code) && d1.rev === 1 && d1.plan_version === 2 && d1.opened === 0 && d1.approved === null && d1.made_by === 'Gaurav' && d1.requests.length === 0, JSON.stringify(d1));
  const d1b = (await make('Rajkumar', 'plan-pc001', 2, { ...design, again: true })).r;
  ok('the same plan and version give the same link, its page drawn from what was sent last', d1b.code === d1.code && d1b.rev === 1
    && (await one(`select design->>'again' as a from public.design_pages where code = $1`, [d1.code])).a === 'true');
  const sent1 = (await asOne('Gaurav', `select public.design_link_sent($1) as r`, [d1.code])).r;
  await asOne('Rajkumar', `select public.design_link_sent($1) as r`, [d1.code]);
  ok('sent to the customer: when and by whom; the log keeps the first time', d1.sent_at === null && sent1.sent_by === 'Gaurav' && !!sent1.sent_at && sent1.viewing === false
    && (await lines()).filter((x) => x.summary === 'Design link sent: Design 1').length === 1 && /not_allowed/.test(await err('Aryan', `select public.design_link_sent($1)`, [d1.code])));
  ok('two hundred codes are two hundred different ones', (await one(`select count(distinct private.design_code())::int as n from generate_series(1, 200)`)).n === 200
    && (await one(`select bool_and(private.design_code() ~ '^[2-9A-HJKMNP-Z]{10}$') as ok from generate_series(1, 200)`)).ok === true);

  // the page, with no login
  const look = (await page(`select public.design_page($1) as r`, [d1.code])).r;
  ok('the page gets the design by its code, small letters too; a look by the staff counts nothing',
    look.design.who.name === 'Second Lead' && look.rev === 1 && look.approved === null && look.newer === null && look.asked.length === 0
    && (await page(`select public.design_page($1) as r`, [d1.code.toLowerCase()])).r.rev === 1
    && (await one(`select opened from public.design_links where code = $1`, [d1.code])).opened === 0, JSON.stringify({ ...look, design: undefined }));
  ok('a code nobody made answers nothing', (await page(`select public.design_page('AAAAAAAAAA') as r`)).r === null && (await page(`select public.design_page('') as r`)).r === null
    && (await page(`select public.design_page(null) as r`)).r === null);
  const V1 = randomUUID(), V2 = randomUUID();
  await page(`select public.design_page($1, $2) as r`, [d1.code, V1]);
  await page(`select public.design_page($1, $2) as r`, [d1.code, V1]);
  const open1 = await one(`select opened, first_opened is not null as f, seen_at is not null as s from public.design_links where code = $1`, [d1.code]);
  ok('a sitting is one opening, however often its page loads; the staff see that the page is on a screen now', open1.opened === 1 && open1.f && open1.s
    && (await asOne('Gaurav', `select public.design_links_of('plan-pc001') as r`)).r[0].viewing === true, JSON.stringify(open1));
  const told = await notes('design_opened');
  ok('the lead\'s executive, who made it, is told once, with the lead to open', told.length === 1 && told[0].name === 'Gaurav' && told[0].title === 'Design opened: Second Lead' && told[0].ref_table === 'leads', JSON.stringify(told));
  await page(`select public.design_page($1, $2) as r`, [d1.code, V2]);
  ok('a second sitting the same day is counted, not told again', (await one(`select opened from public.design_links where code = $1`, [d1.code])).opened === 2 && (await notes('design_opened')).length === 1);
  await db.query(`update public.design_links set told_at = told_at - interval '13 hours' where code = $1`, [d1.code]);
  await page(`select public.design_page($1, $2) as r`, [d1.code, randomUUID()]);
  ok('after 12 hours it is told again', (await notes('design_opened')).length === 2 && (await notes('design_opened'))[1].title === 'Design opened again: Second Lead');
  await db.query(`update public.design_visits set last_at = last_at - interval '30 seconds' where code = $1 and visit = $2`, [d1.code, V1]);
  const seen1 = (await page(`select public.design_page_seen($1, $2, 'sun', 25) as r`, [d1.code, V1])).r;
  await page(`select public.design_page_seen($1, $2, 'sun', 60) as r`, [d1.code, V1]);
  await page(`select public.design_page_seen($1, $2, 'x''; drop', 60) as r`, [d1.code, V1]);
  const time1 = await one(`select seconds, parts from public.design_links where code = $1`, [d1.code]);
  ok('the page says which part is on the screen; no more seconds than have passed, no part of its own making',
    seen1.rev === 1 && time1.parts.sun >= 25 && time1.parts.sun <= 29 && Object.keys(time1.parts).length === 1 && time1.seconds <= 32, JSON.stringify(time1));
  ok('a sitting nobody opened adds nothing', (await page(`select public.design_page_seen($1, $2, 'sun', 60) as r`, [d1.code, randomUUID()])).r.rev === 1
    && (await one(`select seconds from public.design_links where code = $1`, [d1.code])).seconds === time1.seconds);

  // a change asked for
  const asked = (await page(`select public.design_page_request($1, $2, 'Second Lead', $3::jsonb) as r`, [d1.code, ' Please keep the corner\nby the tank free. ', JSON.stringify({ p: [1200, 3400, 6000], on: 'house' })])).r;
  const row = (await asOne('Gaurav', `select public.design_links_of('plan-pc001') as r`)).r[0].requests[0];
  ok('a change the customer asks for is kept with his words and the spot on the roof', asked.asked.length === 1 && asked.asked[0].done === false
    && row.text === 'Please keep the corner\nby the tank free.' && row.name === 'Second Lead' && row.pin.p[1] === 3400 && row.done_at === null, JSON.stringify([asked, row]));
  ok('the executive is told in his words', (await notes('design_change')).length === 1 && (await notes('design_change'))[0].body.startsWith('Please keep the corner'));
  ok('an empty one, one too long and a spot too large are refused',
    /invalid_value/.test(await pageErr(`select public.design_page_request($1, ' ')`, [d1.code])) && /invalid_value/.test(await pageErr(`select public.design_page_request($1, $2)`, [d1.code, 'x'.repeat(1001)]))
    && /invalid_value/.test(await pageErr(`select public.design_page_request($1, 'move it', null, $2::jsonb)`, [d1.code, JSON.stringify({ p: 'x'.repeat(1200) })]))
    && /not_found/.test(await pageErr(`select public.design_page_request('AAAAAAAAAA', 'move it')`)));
  const doneOne = (await asOne('Gaurav', `select public.design_request_done($1) as r`, [row.id])).r;
  ok('he marks it done, or open again', doneOne.requests[0].done_at !== null
    && (await asOne('Gaurav', `select public.design_request_done($1, false) as r`, [row.id])).r.requests[0].done_at === null
    && /not_allowed/.test(await err('Aryan', `select public.design_request_done($1)`, [row.id])));

  // the plan changes: a new design with a link of its own
  await asOne('Gaurav', `select public.roof_plan_save('plan-pc001', $1, 2, '{"v": 5, "id": "plan-pc001", "n": 3}'::jsonb) as r`, [SL2.id]);
  const d2 = (await make('Gaurav', 'plan-pc001', 3)).r;
  const old = (await page(`select public.design_page($1) as r`, [d1.code])).r;
  ok('a changed plan is Design 2 with its own link; the old link keeps its design and names the new one',
    d2.rev === 2 && d2.code !== d1.code && old.design.again === true && old.newer.code === d2.code && old.newer.rev === 2, JSON.stringify([d2, { ...old, design: undefined }]));
  ok('the new design answers what was asked on the one before', old.asked[0].done === true);
  const sign = { w: 600, h: 200, s: [[10, 20, 40, 60, 90, 30], [120, 80, 140, 90]] };
  ok('a design that was replaced cannot be approved', /replaced/.test(await pageErr(`select public.design_page_approve($1, 'Second Lead')`, [d1.code]))
    && /replaced/.test(await err('Gaurav', `select public.design_link_approve($1, 'paper')`, [d1.code])));
  ok('a name is needed, and a signature is strokes', /invalid_value/.test(await pageErr(`select public.design_page_approve($1, ' ')`, [d2.code]))
    && /invalid_value/.test(await pageErr(`select public.design_page_approve($1, 'Second Lead', '{"s": "x"}'::jsonb)`, [d2.code])));
  const yes = (await page(`select public.design_page_approve($1, $2, $3::jsonb) as r`, [d2.code, '  Second   Lead ', JSON.stringify(sign)])).r;
  ok('the customer approves the newest one: his name, the server\'s time, by the link', yes.approved.name === 'Second Lead' && yes.approved.how === 'link' && !!yes.approved.at, JSON.stringify(yes));
  ok('a second approval answers with the first', (await page(`select public.design_page_approve($1, 'Somebody Else') as r`, [d2.code])).r.approved.name === 'Second Lead');
  const told2 = await notes('design_approved');
  ok('the executive is told of the approval', told2.length === 1 && told2[0].body === 'Design 2 approved by Second Lead.', JSON.stringify(told2));
  await make('Gaurav', 'plan-pc001', 3, { v: 1, changed: 'after the approval' });
  ok('what was approved never changes', (await one(`select design ? 'changed' as c from public.design_pages where code = $1`, [d2.code])).c === false);
  ok('his approval cannot be written over or taken back by the staff', /approved_by_client/.test(await err('Gaurav', `select public.design_link_approve($1, 'paper', 'X Y')`, [d2.code]))
    && /approved_by_client/.test(await err('Gaurav', `select public.design_link_approve($1, null)`, [d2.code])));
  const links = (await asOne('Gaurav', `select public.design_links_of('plan-pc001') as r`)).r;
  ok('the plan\'s links, the newest first, with the signature', links.length === 2 && links[0].rev === 2 && links[0].approved.sign.s.length === 2 && links[1].approved === null, JSON.stringify(links.map((x) => [x.rev, x.approved && x.approved.name])));
  const mineL = (await asOne('Gaurav', `select public.design_links_mine() as r`)).r;
  ok('his list has the newest link of each plan, with the lead, without the signature', mineL.length === 1 && mineL[0].code === d2.code && mineL[0].lead_name === 'Second Lead' && !('sign' in mineL[0].approved), JSON.stringify(mineL));
  ok('whoever does not see the lead sees none of it', /not_allowed/.test(await err('Aryan', `select public.design_links_of('plan-pc001')`))
    && (await asOne('Aryan', `select public.design_links_mine() as r`)).r.length === 0
    && (await asAll('Aryan', `select code from public.design_links`)).length === 0 && (await asAll('Gaurav', `select code from public.design_links`)).length === 2
    && (await asAll('Gaurav', `select id from public.design_requests`)).length === 1);

  // on paper or by a reply; switching a link off
  await asOne('Gaurav', `select public.roof_plan_save('plan-pc001', $1, 3, '{"v": 5, "id": "plan-pc001", "n": 4}'::jsonb) as r`, [SL2.id]);
  const d3 = (await make('Gaurav', 'plan-pc001', 4)).r;
  const paper = (await asOne('Gaurav', `select public.design_link_approve($1, 'paper', 'Second Lead') as r`, [d3.code])).r;
  ok('an approval on paper is written with who wrote it, and can be taken back', paper.approved.how === 'paper' && paper.approved.by === 'Gaurav'
    && (await asOne('Gaurav', `select public.design_link_approve($1, null) as r`, [d3.code])).r.approved === null
    && /invalid_value/.test(await err('Gaurav', `select public.design_link_approve($1, 'link')`, [d3.code])));
  const visit3 = (await asOne('Gaurav', `select public.design_link_approve($1, 'visit', 'Second Lead', $2::jsonb) as r`, [d3.code, JSON.stringify(sign)])).r;
  ok('an approval at the visit keeps the signature drawn on his phone; taken back, the signature goes too', visit3.approved.how === 'visit' && visit3.approved.by === 'Gaurav' && visit3.approved.sign.s.length === 2
    && /invalid_value/.test(await err('Gaurav', `select public.design_link_approve($1, 'visit', 'Second Lead', '[1]'::jsonb)`, [d3.code]))
    && (await asOne('Gaurav', `select public.design_link_approve($1, null) as r`, [d3.code])).r.approved === null
    && (await one(`select sign from public.design_pages where code = $1`, [d3.code])).sign === null, JSON.stringify(visit3.approved));
  const before3 = (await notes('design_approved')).length;
  await asOne('Rajkumar', `select public.design_link_approve($1, 'paper', 'Second Lead') as r`, [d3.code]);
  const told3 = (await notes('design_approved')).slice(before3);
  ok('an approval recorded by one is told to the other, not to who recorded it', told3.length === 1 && told3[0].name === 'Gaurav' && told3[0].body === 'Design 3 approved on paper, recorded by Rajkumar.',
    JSON.stringify(told3));
  await asOne('Rajkumar', `select public.design_link_approve($1, null) as r`, [d3.code]);
  const off = (await asOne('Gaurav', `select public.design_link_off($1) as r`, [d3.code])).r;
  ok('a link switched off answers nothing, and the design before it is the newest again', off.off === true
    && (await page(`select public.design_page($1) as r`, [d3.code])).r === null && (await page(`select public.design_page_seen($1, $2) as r`, [d3.code, V1])).r === null
    && (await page(`select public.design_page($1) as r`, [d2.code])).r.newer === null
    && /not_found/.test(await pageErr(`select public.design_page_approve($1, 'Second Lead')`, [d3.code])));
  ok('made again, it is on again', (await make('Gaurav', 'plan-pc001', 4)).r.off === false && (await page(`select public.design_page($1) as r`, [d3.code])).r.rev === 3);
  const log = await lines();
  ok('the lead\'s log says it all in plain words', ['Design link made: Design 1', 'Design 1 opened by the customer', 'Change to Design 1 asked for on the design link by Second Lead', 'Design link made: Design 2',
    'Design 2 approved on the design link by Second Lead', 'Design 3 approved on paper by Second Lead'].every((t) => log.some((x) => x.summary === t)), JSON.stringify(log.map((x) => x.summary)));
  // the address of the page: typed once, on every phone with the login check
  ok('no address of the page yet, and who may set it', (await asOne('Gaurav', `select public.suryax_me() as m`)).m.design_page === ''
    && (await asOne('Shravan', `select public.suryax_me() as m`)).m.settings === true && (await asOne('Rajkumar', `select public.suryax_me() as m`)).m.settings === false);
  ok('typed by Shravan it is on every phone', (await asOne('Shravan', `select public.design_host(' Suryax-Design.example.workers.dev ') as h`)).h === 'suryax-design.example.workers.dev'
    && (await asOne('Rajkumar', `select public.suryax_me() as m`)).m.design_page === 'suryax-design.example.workers.dev' && (await asOne('Rajkumar', `select public.suryax_me() as m`)).m.use === true);
  ok('nobody else sets it, and only a host is taken', /not_allowed/.test(await err('Rajkumar', `select public.design_host('evil.example.com')`))
    && /invalid_value/.test(await err('Shravan', `select public.design_host('https://design.example.com')`)) && /invalid_value/.test(await err('Shravan', `select public.design_host('design')`))
    && /invalid_value/.test(await err('Shravan', `select public.design_host('design.example.com/d')`)) && /permission denied/.test(await pageErr(`select public.design_host('design.example.com')`)));
  ok('blank takes it away', (await asOne('Shravan', `select public.design_host('') as h`)).h === null && (await asOne('Gaurav', `select public.suryax_me() as m`)).m.design_page === '');
  ok('the three notices ring', (await one(`select private.push_kinds() @> array['design_opened', 'design_approved', 'design_change', 'new_lead', 'site_check'] as ok`)).ok === true);
  ok('signed out, only the page\'s four functions open; the tables and the staff\'s functions stay closed',
    /permission denied/.test(await pageErr(`select public.design_link_make('plan-pc001', 4, '{}'::jsonb)`)) && /permission denied/.test(await pageErr(`select public.design_links_of('plan-pc001')`))
    && /permission denied/.test(await pageErr(`select public.design_link_approve($1, 'paper')`, [d3.code])) && /permission denied/.test(await pageErr(`select * from public.design_links`))
    && /permission denied/.test(await pageErr(`select * from public.design_pages`)) && /permission denied/.test(await pageErr(`select private.design_page(now(), $1, null)`, [d3.code])));
  ok('the design and the sittings are read by whoever sees the lead, and written by nobody directly',
    (await asAll('Gaurav', `select code from public.design_pages`)).length === 3 && (await asAll('Aryan', `select code from public.design_pages`)).length === 0
    && (await asAll('Gaurav', `select code from public.design_visits`)).length === 3 && (await asAll('Aryan', `select code from public.design_visits`)).length === 0
    && /permission denied/.test(await err('Gaurav', `update public.design_links set opened = 0`)) && /permission denied/.test(await err('Gaurav', `delete from public.design_pages`)));
  // the same design under a newer version of the plan
  const savePlan = (base, n) => asOne('Gaurav', `select public.roof_plan_save('plan-pc001', $1, $2, $3::jsonb) as r`, [SL2.id, base, JSON.stringify({ v: 5, id: 'plan-pc001', n })]);
  await savePlan(4, 5);
  const d4 = (await make('Gaurav', 'plan-pc001', 5, { ...design, mark: 'abc.1' })).r;
  await savePlan(5, 6);
  const d4b = (await make('Gaurav', 'plan-pc001', 6, { ...design, mark: 'abc.1' })).r;
  await savePlan(6, 7);
  const d5 = (await make('Gaurav', 'plan-pc001', 7, { ...design, mark: 'xyz.2' })).r;
  ok('a plan saved again without a change to its design keeps its link; a changed one gets the next', d4.rev === 4 && d4.mark === 'abc.1' && d4b.code === d4.code && d4b.rev === 4 && d4b.plan_version === 6
    && d5.rev === 5 && d5.code !== d4.code, JSON.stringify([d4, d4b, d5]));
  await asOne('Shravan', `select public.staff_set_right($1, 'suryax.use', false)`, [who.Gaurav.staff]);
}

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
