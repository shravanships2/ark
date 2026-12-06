/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved. */
/* Finger tests of the phone app. They open the app's pages in a phone-size Chrome, touch the
   screen the way a finger does (tap, hold, drag, pinch, twist) and check what ends up in the plan.
     node roof/test/ui/fingers.cjs            (needs: npm install playwright, npx playwright install chromium)
   The pages are served by roof/tools/serve.mjs, started here on a free port. */
const { chromium, devices } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');

const PORT = 8790 + Math.floor(Math.random() * 100);
// some flows only: node roof/test/ui/fingers.cjs kit panels
const ONLY = process.argv.slice(2);
const BASE = 'http://localhost:' + PORT + '/index.html';
const out = [];
let failed = 0;
const ok = (name, cond, extra) => { if (!cond) failed++; out.push((cond ? 'PASS ' : 'FAIL ') + name + (cond || extra === undefined ? '' : '  ' + JSON.stringify(extra))); };

async function session(browser, fn) {
  const ctx = await browser.newContext({ ...devices['Pixel 7'], deviceScaleFactor: 1, permissions: ['camera'] });
  const p = await ctx.newPage();
  p.setDefaultTimeout(20000);
  const errs = [];
  p.on('console', (m) => { const t = m.text(); if (/ROOFAPP (error|failed|rejection)/.test(t)) errs.push(t.slice(0, 400)); });
  p.on('pageerror', (e) => errs.push('page error: ' + e.message + ' ' + ((e.stack || '').split('\n')[1] || '')));
  const cdp = await ctx.newCDPSession(p);
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y], i) => ({ x, y, id: i })) });
  const wait = (ms) => p.waitForTimeout(ms);
  const T = {
    p, wait, touch,
    tap: async (x, y) => { await touch('touchStart', [[x, y]]); await wait(40); await touch('touchEnd', []); await wait(380); },
    drag: async (x0, y0, x1, y1, n = 12, hold = 0) => {
      await touch('touchStart', [[x0, y0]]); await wait(30 + hold);
      for (let i = 1; i <= n; i++) { await touch('touchMove', [[x0 + ((x1 - x0) * i) / n, y0 + ((y1 - y0) * i) / n]]); await wait(18); }
      await touch('touchEnd', []); await wait(600);
    },
    two: async (a0, b0, a1, b1, n = 12) => {
      await touch('touchStart', [a0, b0]); await wait(40);
      for (let i = 1; i <= n; i++) { const k = i / n; await touch('touchMove', [[a0[0] + (a1[0] - a0[0]) * k, a0[1] + (a1[1] - a0[1]) * k], [b0[0] + (b1[0] - b0[0]) * k, b0[1] + (b1[1] - b0[1]) * k]]); await wait(18); }
      await touch('touchEnd', []); await wait(500);
    },
    // a plan point (mm) on the screen, in page pixels
    scr: (x, y, z) => p.evaluate(([x, y, z]) => { const r = document.getElementById('view').getBoundingClientRect(), s = RP.scene.toScreen(x, y, z); return s ? [r.left + s[0], r.top + s[1]] : null; }, [x, y, z]),
    blocks: () => p.evaluate(() => RP.app.state.res.W.list.map((w) => ({ id: w.id, kind: w.kind, own: w.own, c: w.c, top: w.top, z0: w.z0, h: w.h, on: w.parent, area: w.area, poly: w.poly, b: w.b }))),
    tables: () => p.evaluate(() => RP.app.state.res.tables.map((g) => ({ size: g.size, id: g.id, ours: g.ours, on: g.on, cx: g.t.cx, cy: g.t.cy, az: g.t.az, count: g.count, ok: g.fit.ok, why: g.fit.why, base: g.base, back: g.back, rows: g.rows, cols: g.cols, foot: g.foot }))),
    st: () => p.evaluate(() => { const s = RP.app.state; return { sel: s.sel, tab: s.tab, mode: s.mode, busy: s.busy, count: s.res.count, solar: s.plan.solar.mode, target: s.plan.solar.target, undo: s.undo.length, cam: RP.cam.state() }; }),
    idle: () => p.waitForFunction(() => RP.app.state.res && !RP.app.state.busy, null, { timeout: 30000 }),
    open: async (query) => { await p.goto(BASE + (query ? '?' + query : '')); await p.waitForFunction(() => window.RP && RP.app && (RP.app.state.screen === 'home' || (RP.app.state.res && !RP.app.state.busy && RP.app.state.res.count > 0))); await wait(900); },
    press: async (keys) => { for (const k of keys) await p.locator('.kp-k', { hasText: new RegExp('^' + k.replace(/[.'+]/g, '\\$&') + '$') }).first().click(); await p.locator('.kp-k.go').click(); await wait(500); },
    cell: (label) => p.locator('.cards .cd', { has: p.locator('small', { hasText: new RegExp('^' + label) }) }).first(),
  };
  try { await fn(T); } catch (e) { failed++; out.push('FAIL (stopped) ' + e.message.split('\n')[0]); }
  for (const e of errs) { failed++; out.push('FAIL ' + e); }
  await ctx.close();
}

const find = (list, kind, own) => list.find((b) => b.kind === kind && (own === undefined || b.own === own));

/* Blocks: pick, move with the things on them, hold to lift, onto a block and off it, stretch,
   raise, turn, type in mm and in feet, add a duct, delete and undo. */
async function blocks(T) {
  const { p, tap, drag, scr, st, wait } = T;
  await T.open('demo=1');
  // the drags below are planned on the three-quarter view from the street (the opening view of 5.2):
  // the best view of 5.3 looks from the side the panels face, where the table stands before the mumty
  await p.evaluate(() => RP.cam.fit(RP.app.fitBox(), { now: true })); await wait(300);
  let bl = await T.blocks();
  const house = find(bl, 'house'), mumty = find(bl, 'mumty', true), tank = bl.find((b) => b.kind === 'tank' && b.on === mumty.id);
  await tap(...(await scr(mumty.c[0], mumty.c[1], mumty.top)));
  ok('a tap picks the mumty', (await st()).sel && (await st()).sel.id === mumty.id, (await st()).sel);
  // move it 1.5 m along and 1 m forward: the tank on it comes along
  let a = await scr(mumty.c[0], mumty.c[1], mumty.top), b2 = await scr(mumty.c[0] + 1500, mumty.c[1] - 1000, mumty.top);
  await drag(a[0], a[1], b2[0], b2[1]);
  bl = await T.blocks();
  const m2 = bl.find((b) => b.id === mumty.id), t2 = bl.find((b) => b.id === tank.id);
  const dx = m2.c[0] - mumty.c[0], dy = m2.c[1] - mumty.c[1];
  ok('a drag moves the picked block', Math.hypot(dx, dy) > 600, [dx, dy]);
  ok('the tank on it moves with it', Math.abs(t2.c[0] - tank.c[0] - dx) < 2 && Math.abs(t2.c[1] - tank.c[1] - dy) < 2, [t2.c, tank.c, dx, dy]);
  ok('it stays on the house', m2.on === house.id);
  await p.locator('#btnUndo').click(); await wait(500);
  ok('Undo puts it back', (await T.blocks()).find((b) => b.id === mumty.id).c[0] === mumty.c[0]);
  // hold the tank on the mumty, then drag it down onto the roof
  await tap(...(await scr(house.c[0] + 2000, house.c[1] - 3000, house.top)));
  a = await scr(tank.c[0], tank.c[1], tank.top);
  const roof = await scr(house.c[0] + 1000, house.c[1] + 500, house.top);
  await drag(a[0], a[1], roof[0], roof[1], 14, 520);
  bl = await T.blocks();
  let tk = bl.find((b) => b.id === tank.id);
  ok('held and dragged off the mumty, the tank stands on the roof', tk.on === house.id, tk.on);
  ok('the held tank is picked', ((await st()).sel || {}).id === tank.id);
  // and back up onto the mumty
  a = await scr(tk.c[0], tk.c[1], tk.top);
  const mt = await scr(mumty.c[0] + 300, mumty.c[1] + 200, mumty.top);
  await drag(a[0], a[1], mt[0], mt[1], 14);
  tk = (await T.blocks()).find((b) => b.id === tank.id);
  ok('dragged onto the mumty it stands on it', tk.on === mumty.id, tk.on);
  // stretch the mumty with a dot
  await tap(...(await scr(mumty.c[0] - 600, mumty.c[1] - 600, mumty.top)));
  ok('the mumty is picked again', ((await st()).sel || {}).id === mumty.id);
  const dots = await p.locator('.hd:not(.up):not(.turn)').all();
  ok('a dot on each wall of the mumty', dots.length === 4, dots.length);
  let best = null;
  for (const d of dots) { const bb = await d.boundingBox(); if (!best || bb.y > best.y) best = bb; }
  await drag(best.x + best.width / 2, best.y + best.height / 2, best.x + best.width / 2 + 10, best.y + best.height / 2 + 45);
  const m3 = (await T.blocks()).find((b) => b.id === mumty.id);
  ok('a dot stretches it', Math.abs(m3.area - mumty.area) > 2e5, [mumty.area, m3.area]);
  // raise it with the arrow
  const up = await p.locator('.hd.up').boundingBox();
  await drag(up.x + up.width / 2, up.y + up.height / 2, up.x + up.width / 2, up.y + up.height / 2 - 50);
  const m4 = (await T.blocks()).find((b) => b.id === mumty.id);
  ok('the arrow raises it', m4.h > m3.h + 200, [m3.h, m4.h]);
  ok('the tank on it goes up with it', (await T.blocks()).find((b) => b.id === tank.id).z0 === m4.z0 + m4.h, 0);
  // type its height in mm, then in feet and inches
  await T.cell('Height').click(); await wait(400);
  await T.press(['2', '7', '0', '0']);
  ok('typed in mm', (await T.blocks()).find((b) => b.id === mumty.id).h === 2700);
  await T.cell('Height').click(); await wait(400);
  await p.locator('.kp-seg button', { hasText: 'ft in' }).click(); await wait(150);
  await T.press(['8', "ft '", '6']);
  ok("typed as 8'6 it is 2,591 mm", (await T.blocks()).find((b) => b.id === mumty.id).h === 2591, (await T.blocks()).find((b) => b.id === mumty.id).h);
  // turn it with the knob a little: it clicks square to the walls again near 90
  const kn = await p.locator('.hd.turn').boundingBox();
  const c = await scr(m4.c[0], m4.c[1], m4.top);
  const r = Math.hypot(kn.x + kn.width / 2 - c[0], kn.y + kn.height / 2 - c[1]);
  const a0 = Math.atan2(kn.y + kn.height / 2 - c[1], kn.x + kn.width / 2 - c[0]);
  const a1 = a0 + 0.45;
  await drag(kn.x + kn.width / 2, kn.y + kn.height / 2, c[0] + Math.cos(a1) * r, c[1] + Math.sin(a1) * r, 14);
  const m5 = (await T.blocks()).find((b) => b.id === mumty.id);
  const ang = (q) => (Math.atan2(q[1][1] - q[0][1], q[1][0] - q[0][0]) * 180) / Math.PI;
  ok('the knob turns it', Math.abs(ang(m5.poly) - ang(m4.poly)) > 5, [ang(m4.poly), ang(m5.poly)]);
  await p.locator('#btnUndo').click(); await wait(400);
  // add a duct where the view looks
  await p.evaluate(() => RP.app.select(null)); await wait(300);
  await p.locator('#btnAdd').click(); await wait(500);
  await p.locator('.sheet .chip', { hasText: 'Duct' }).click(); await wait(700);
  bl = await T.blocks();
  const ducts = bl.filter((b) => b.kind === 'duct');
  ok('Add, Duct puts a new duct on a roof', ducts.length === 2 && ducts.every((d) => d.on), ducts.map((d) => d.on));
  ok('the new duct is picked', ((await st()).sel || {}).id === ducts[1].id);
  await p.locator('.acts2 .chip', { hasText: 'Delete' }).click(); await wait(500);
  ok('Delete takes it away', (await T.blocks()).filter((b) => b.kind === 'duct').length === 1);
  await p.locator('#btnUndo').click(); await wait(500);
  ok('Undo brings it back', (await T.blocks()).filter((b) => b.kind === 'duct').length === 2);
}

/* Panels: the size places them again (also after a hand move), a table dragged, turned, a drop
   where it does not fit stays where it was, panels left out. */
async function panels(T) {
  const { p, tap, drag, scr, st, wait } = T;
  await T.open('demo=1&tab=solar');
  await p.locator('.chip', { hasText: '5 kW' }).click();
  await T.idle(); await wait(400);
  let s = await st();
  ok('5 kW places 9 panels of 580 W', s.count === 9, s.count);
  // by hand: another table size of the kit on the picked table
  let tb = (await T.tables()).filter((t) => t.ours);
  ok('one table of the kit, the 5 kW one with a place left empty', tb.length === 1 && tb[0].size === '2x5', tb.map((t) => t.size));
  await tap(...(await scr(tb[0].cx, tb[0].cy, tb[0].base + tb[0].back)));
  ok('a tap picks the table', ((await st()).sel || {}).kind === 'table', (await st()).sel);
  await p.locator('.stp button', { hasText: /^6$/ }).click(); await wait(500);
  s = await st();
  ok('another table size makes it placed by hand', s.solar === 'hand' && s.count === 6, [s.solar, s.count]);
  // the size asked again: placed again, by the app (the bug of build 11)
  await p.locator('.selhead .cb').click(); await wait(300);
  await p.locator('.chip', { hasText: '4 kW' }).click();
  await T.idle(); await wait(400);
  s = await st();
  ok('a new size after a hand change places the panels again', s.count === 7 && s.solar === 'auto', [s.count, s.solar]);
  // drag the table along the roof
  tb = (await T.tables()).filter((t) => t.ours);
  const t0 = tb[0];
  const a = await scr(t0.cx, t0.cy, t0.base + t0.back);
  await tap(...a);
  const b = await scr(t0.cx, t0.cy + 1200, t0.base + t0.back);
  await drag(a[0], a[1], b[0], b[1], 14);
  let t1 = (await T.tables()).find((t) => t.id === t0.id);
  ok('a drag moves the table', Math.hypot(t1.cx - t0.cx, t1.cy - t0.cy) > 400, [t0.cx, t0.cy, t1.cx, t1.cy]);
  ok('it still fits', t1.ok, t1.why);
  ok('moved by hand', (await st()).solar === 'hand');
  // dropped off the roof it stays where it was
  const c = await scr(t1.cx, t1.cy, t1.base + t1.back);
  const off = await scr(t1.cx - 14000, t1.cy, t1.base + t1.back);
  await drag(c[0], c[1], off[0], off[1], 14);
  const t2 = (await T.tables()).find((t) => t.id === t0.id);
  ok('dropped where it does not fit, it stays', Math.abs(t2.cx - t1.cx) < 2 && Math.abs(t2.cy - t1.cy) < 2, [t1.cx, t2.cx]);
  // turn it a quarter with the knob
  const kn = await p.locator('.hd.turn').boundingBox();
  const cc = await scr(t2.cx, t2.cy, t2.base + t2.back);
  const k = [kn.x + kn.width / 2, kn.y + kn.height / 2];
  const r = Math.hypot(k[0] - cc[0], k[1] - cc[1]), a0 = Math.atan2(k[1] - cc[1], k[0] - cc[0]);
  const steps = [];
  for (let i = 1; i <= 16; i++) { const an = a0 - (Math.PI / 2) * (i / 16); steps.push([cc[0] + Math.cos(an) * r, cc[1] + Math.sin(an) * r]); }
  await T.touch('touchStart', [k]); await wait(40);
  for (const q of steps) { await T.touch('touchMove', [q]); await wait(18); }
  const during = await p.evaluate(() => { const n = document.querySelector('.tagf'); return n && !n.hidden ? n.textContent : ''; });
  await T.touch('touchEnd', []); await wait(300);
  const toast = await p.evaluate(() => { const n = document.querySelector('.toast.in'); return n ? n.textContent : ''; });
  await wait(300);
  const t3 = (await T.tables()).find((t) => t.id === t0.id);
  const turned = Math.abs(((((t3.az - t2.az) % 360) + 540) % 360) - 180);
  ok('the knob turns the table, or says why it cannot', /Faces|wall|roof|mumty|leg|block|way|over|low/i.test(during) && ((turned > 30 && t3.ok) || /stays as it was/.test(toast)), [t2.az, t3.az, during, toast]);
  await p.locator('#btnUndo').click(); await wait(400);
  // leave out a panel
  const cnt = (await st()).count;
  await p.locator('.acts2 .chip', { hasText: 'Remove panels' }).click(); await wait(500);
  const tt = (await T.tables()).find((t) => t.id === t0.id);
  const pn = await p.evaluate((id) => { const g = RP.app.state.res.tables.find((x) => x.id === id); const q = g.panels.find((x) => !x.skip); return q.mid; }, tt.id);
  await tap(...(await scr(pn[0], pn[1], pn[2])));
  ok('a tap leaves a panel out', (await st()).count === cnt - 1, [(await st()).count, cnt]);
  await tap(...(await scr(pn[0], pn[1], pn[2])));
  ok('a tap on the empty spot puts it back', (await st()).count === cnt, (await st()).count);
}

/* The prefabricated kit and what came with it: the panel picked by size, Fit check, the sets, existing panels, the Steel
   view, a parapet wall by wall, a chajja, and a shape drawn wall by wall with arrows and numbers. */
async function kit(T) {
  const { p, tap, scr, st, wait } = T;
  await T.open('demo=1&tab=solar');
  // the sample site open and its panels placed (on a slow machine the list of plans shows first)
  await p.waitForFunction(() => { const s = RP.app.state; return s.screen === 'edit' && s.res && !s.busy && s.res.ours.length > 0 && s.tab === 'solar'; }, null, { timeout: 60000 });
  await wait(400);
  const cell = (label) => p.locator('.cd', { has: p.locator('small', { hasText: new RegExp('^' + label) }) }).first();
  let g = await p.evaluate(() => { const x = RP.app.state.res.ours[0]; return { size: x.size, kind: x.kind, legs: x.legs.length, steel: (x.steel || []).length, tilt: x.tiltDeg, low: x.front, top: x.back }; });
  ok('the demo stands on the kit: a 3 kW table, 4 columns, tilt 12.4', g.kind === 'prefab' && g.size === '2x3' && g.legs === 4 && Math.abs(g.tilt - 12.39) < 0.02 && g.steel > 15, g);
  // a wider panel: the same frames carry fewer across
  await cell('Panel').click(); await wait(400);
  await p.locator('.sheet .chips', { hasText: 'Avaada' }).locator('.chip').first().click();
  await T.idle(); await wait(500);
  let tb = (await T.tables()).filter((t) => t.ours);
  const so = await p.evaluate(() => { const s = RP.app.state.plan.solar; return [s.watt, s.L, s.W, s.panel]; });
  ok('a 720 W panel is 2384 by 1303', so[0] === 720 && so[1] === 2384 && so[2] === 1303, so);
  ok('5 panels of 720 W stand on the 4 kW frames, three across', tb.length === 1 && tb[0].size === '2x4' && tb[0].cols === 3 && tb[0].count === 5, tb.map((t) => [t.size, t.cols, t.count]));
  await p.locator('#btnUndo').click(); await T.idle(); await wait(400);
  // Fit check
  await p.locator('button', { hasText: 'Fit check' }).click(); await wait(700);
  const rows = await p.locator('.sheet .kv').allTextContents();
  ok('Fit check lists the three sets and two of each joined', rows.length === 6 && rows.filter((r) => /joined/.test(r)).length === 3 && rows.every((r) => /Fits, margin|Does not fit:|Fits with/.test(r)), rows);
  const before = (await T.tables()).filter((t) => t.ours).length;
  const fitRow = p.locator('.sheet .kv.ok').first();
  if (await fitRow.count()) {
    await fitRow.click(); await wait(700);
    tb = (await T.tables()).filter((t) => t.ours);
    ok('a tap on a size that fits puts that table there', tb.length === before + 1 && tb.every((t) => t.ok), tb.map((t) => [t.size, t.ok, t.why]));
    await p.locator('#btnUndo').click(); await wait(500);
  } else { await p.locator('.sheet .cb').first().click(); await wait(300); }
  // the sets of a bigger system: the app's choice, then a combination picked by hand
  await p.locator('.tray .chip', { hasText: /^6 kW$/ }).click(); await T.idle(); await wait(500);
  tb = (await T.tables()).filter((t) => t.ours);
  ok('6 kW of 580 W: 11 panels on two 3 kW sets joined into one table', tb.length === 1 && tb[0].size === '2x3+2x3' && tb[0].count === 11 && tb[0].ok, tb.map((t) => [t.size, t.count, t.ok, t.why]));
  await p.evaluate(() => RP.app.select({ kind: 'table', id: RP.app.state.res.ours[0].id })); await wait(400);
  ok('the card of a joined table names its sets', /2 × 3 kW joined/.test(await p.locator('.selhead').innerText()) && (await T.cell('Sets').count()) === 1, await p.locator('.selhead').innerText());
  await p.evaluate(() => RP.app.select(null)); await wait(300);
  await cell('Sets').click(); await wait(400);
  await p.locator('.sheet .kv', { hasText: '4 kW + 3 kW' }).click(); await T.idle(); await wait(600);
  tb = (await T.tables()).filter((t) => t.ours);
  ok('picked as a 4 kW and a 3 kW set: 8 and 3 panels', tb.map((t) => t.size + ':' + t.count).sort().join() === '2x3:3,2x4:8' && tb.every((t) => t.ok), tb.map((t) => [t.size, t.count, t.ok, t.why]));
  await p.locator('.tray .chip', { hasText: /^3 kW$/ }).click(); await T.idle(); await wait(500);
  ok('a new system size goes back to Automatic', (await p.evaluate(() => !RP.app.state.plan.solar.sets)) && (await T.tables()).filter((t) => t.ours).length === 1);
  // existing panels: columns and rows by plus and minus, no structure asked
  await p.evaluate(() => RP.app.select({ kind: 'table', id: RP.app.state.res.tables.find((g) => !g.ours).id })); await wait(500);
  const th0 = (await T.tables()).find((t) => !t.ours).count;
  await p.locator('.stp button[aria-label="Columns: one more"]').click(); await wait(400);
  await p.locator('.stp button[aria-label="Rows: one more"]').click(); await wait(400);
  const th1 = (await T.tables()).find((t) => !t.ours).count;
  ok('existing panels: 4 by 2 becomes 5 by 3', th0 === 8 && th1 === 15, [th0, th1]);
  const theirs = await p.locator('.cards .cd > small').allTextContents();
  ok('the card of existing panels has five cells and no structure', theirs.join() === 'Columns,Rows,Low edge,High edge,Faces', theirs);
  // Steel view
  await p.evaluate(() => RP.app.select(null));
  await p.locator('#btnSteel').click(); await wait(300);
  ok('Steel view shows the steel through the glass', await p.evaluate(() => RP.app.state.steel === true));
  await p.locator('#btnSteel').click(); await wait(300);
  // a parapet wall by wall
  const ids = await p.evaluate(() => { const W = RP.app.state.res.W; return { house: W.house.id, mumty: W.list.find((w) => w.kind === 'mumty' && w.own).id }; });
  await p.evaluate((id) => { RP.app.state.tab = 'build'; RP.app.select({ kind: 'block', id }); }, ids.house);
  ok('the house card says which way the house faces', await cell('House facing').count() === 1);
  await cell('Parapet').click(); await wait(400);
  await p.locator('.sheet .kv', { hasText: 'Wall 1 ·' }).click(); await wait(400);
  await p.locator('.kp-pre .chip', { hasText: 'No parapet' }).click(); await wait(600);
  let par = await p.evaluate((id) => RP.app.block(id).par.edges.map((e) => e.h), ids.house);
  ok('wall 1 has no parapet, the others keep theirs', par[0] === 0 && par[1] === 900 && par.length === 4, par);
  await cell('Parapet').click(); await wait(400);
  await p.locator('.sheet .kv', { hasText: 'Wall 2 ·' }).click(); await wait(400);
  await T.press(['1', '5', '0', '0']);
  par = await p.evaluate((id) => RP.app.block(id).par.edges.map((e) => e.h), ids.house);
  ok('wall 2 is 1,500 high', par[1] === 1500 && par[2] === 900, par);
  // a chajja on the mumty
  await p.evaluate((id) => RP.app.select({ kind: 'block', id }), ids.mumty);
  await cell('Chajja').click(); await wait(400);
  await p.locator('.sheet .kv').first().click(); await wait(400);
  await p.locator('.kp-pre .chip', { hasText: '600' }).click(); await wait(600);
  let ex = await p.evaluate(() => RP.app.state.res.W.extra.map((c) => [c.label, Math.round(c.h)]));
  ok('a chajja all round the mumty: four slabs', ex.length === 4 && ex[0][0] === 'Chajja of the mumty' && ex[0][1] === 100, ex);
  await cell('Chajja').click(); await wait(400);
  await p.locator('.sheet .chips .chip', { hasText: 'Wall 1' }).click(); await wait(900);
  ex = await p.evaluate(() => RP.app.state.res.W.extra.length);
  ok('on wall 1 only: one slab', ex === 1, ex);
  if (await p.locator('.sheet .cb').count()) { await p.locator('.sheet .cb').first().click(); await wait(300); }
  // Draw: the mumty again, wall by wall
  await p.locator('.acts2 .chip', { hasText: 'Draw' }).click(); await wait(1300);
  ok('Draw is on', (await st()).mode === 'draw');
  const key = async (t) => { await p.locator('.dw-pad .dk', { hasText: new RegExp('^' + t + '$') }).first().click(); await wait(60); };
  const before2 = await p.evaluate((id) => RP.app.block(id).b.pts[0], ids.mumty);
  await key('→'); for (const d of '3400') await key(d);
  await key('↑'); for (const d of '1450') await key(d);
  await key('←'); for (const d of '3400') await key(d);
  await key('Close'); await wait(400);
  await p.locator('button', { hasText: 'Use this shape' }).click(); await T.idle(); await wait(500);
  let pts = await p.evaluate((id) => RP.app.block(id).b.pts, ids.mumty);
  const sides = pts.map((q, i) => Math.round(Math.hypot(pts[(i + 1) % pts.length][0] - q[0], pts[(i + 1) % pts.length][1] - q[1])));
  ok('three walls drawn, the fourth worked out: 3,400 by 1,450', pts.length === 4 && sides.join() === '3400,1450,3400,1450' && pts[0][0] === before2[0] && pts[0][1] === before2[1], [pts, sides]);
  ok('Draw is over and the chajja is all round again', (await st()).mode == null && (await p.evaluate(() => RP.app.state.res.W.extra.length)) === 4);
  // a slip of the pad is asked about; a slanted last wall is taken when it is said to be one
  await p.locator('.acts2 .chip', { hasText: 'Draw' }).click(); await wait(1300);
  await key('→'); for (const d of '3400') await key(d);
  await key('↑'); for (const d of '1450') await key(d);
  await key('←'); for (const d of '2400') await key(d);
  await key('Close'); await wait(400);
  const note = await p.locator('.tray .nt').textContent();
  ok('square walls that do not close are named', /Walls 1 and 3 differ by 1,000 mm/.test(note), note);
  await p.locator('button', { hasText: 'Last wall is slanted' }).click(); await wait(400);
  await p.locator('button', { hasText: 'Use this shape' }).click(); await T.idle(); await wait(500);
  pts = await p.evaluate((id) => RP.app.block(id).b.pts, ids.mumty);
  const last = Math.round(Math.hypot(pts[0][0] - pts[3][0], pts[0][1] - pts[3][1]));
  ok('a trapezium: the slanted wall comes to 1,761', pts.length === 4 && last === 1761, [pts, last]);
  // a slanted wall by a tap on the view, then its length
  await p.locator('.acts2 .chip', { hasText: 'Draw' }).click(); await wait(1300);
  await key('→'); for (const d of '3000') await key(d);
  await key('Slanted'); 
  const o = await p.evaluate((id) => { const b = RP.app.block(id).b.pts, e = RP.geo.edge(b, 0); return { o: b[0], d: e.d, z: RP.app.block(id).z0 }; }, ids.mumty);
  const at = (x, y) => scr(o.o[0] + o.d[0] * x - o.d[1] * y, o.o[1] + o.d[1] * x + o.d[0] * y, o.z);
  await tap(...(await at(3300, 1400)));
  for (const d of '1500') await key(d);
  await key('←'); for (const d of '3000') await key(d);
  await key('Close'); await wait(400);
  const need = await p.locator('.tray .btns').textContent();
  ok('a slanted wall: the app asks for the last wall from the tape', /Enter wall 4/.test(need), need);
  await p.locator('.cb.gray').first().click(); await wait(300);
  ok('leaving Draw changes nothing', (await st()).mode == null && (await p.evaluate((id) => RP.app.block(id).b.pts.length, ids.mumty)) === 4);
  // the settings of the kit and the panels open
  await p.evaluate(() => RP.kitui.kit()); await wait(500);
  ok('the kit numbers are in Settings', /2,732 mm/.test(await p.locator('.sheet').last().textContent()));
  await p.locator('.sheet .cb').last().click(); await wait(300);
  await p.evaluate(() => RP.kitui.panels()); await wait(500);
  ok('the panels are in Settings, by size', /2,382 × 1,134/.test(await p.locator('.sheet').last().textContent()));
}

/* Version 5.2 and later: the guide and its examples, tree shapes and the tower, the design document,
   the Settings for its approval page and its additional notes. */
async function more(T) {
  const { p, wait } = T;
  // the guide from the home screen: an example with its sketch and steps, opened as a plan
  await T.open('');
  await p.locator('#homeMenu').click(); await wait(400);
  await p.locator('.sheet button', { hasText: 'How to use' }).click(); await wait(500);
  ok('the guide lists five worked examples', (await p.locator('.sheet .kv').count()) === 5);
  await p.locator('.sheet .kv', { hasText: 'two 3 kW sets joined' }).click(); await wait(800);
  const fig = await p.evaluate(() => { const i = document.querySelector('.gd-fig'); return i ? [i.naturalWidth, i.naturalHeight, i.complete] : null; });
  ok('an example shows the sketch from the site and its steps', fig && fig[0] === 760 && fig[1] > 400 && (await p.locator('.gd-steps li').count()) >= 5, fig);
  await p.locator('.sheet .bt', { hasText: 'Open this example' }).click();
  await p.waitForFunction(() => RP.app.state.screen === 'edit' && RP.app.state.res && !RP.app.state.busy && RP.app.state.res.ours.length > 0, null, { timeout: 30000 }); await wait(600);
  let tb = (await T.tables()).filter((t) => t.ours);
  ok('the 6 kW example opens with two 3 kW sets joined, 11 panels of 580 W', tb.length === 1 && tb[0].size === '2x3+2x3' && tb[0].count === 11 && tb[0].ok, tb.map((t) => [t.size, t.count, t.ok, t.why]));
  const sk = await p.evaluate(() => RP.app.state.plan.tables.filter((t) => t.ours !== false).map((t) => t.skip));
  ok('its one empty place is in the middle of the front row of a set', JSON.stringify(sk) === '[[1]]', sk);
  // Settings, Placing the panels: the empty place in the back row instead; the panels are placed again by themselves
  await p.evaluate(() => RP.share.settings('place')); await wait(500);
  await p.locator('.sheet .kv', { hasText: 'Empty places on a set' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Middle of the back row' }).first().click(); await wait(600);
  await p.waitForFunction(() => !RP.app.state.busy, null, { timeout: 30000 }); await wait(400);
  const sk2 = await p.evaluate(() => RP.app.state.plan.tables.filter((t) => t.ours !== false).map((t) => t.skip));
  ok('Settings put it in the middle of the back row', JSON.stringify(sk2) === '[[7]]', sk2);
  await p.evaluate(() => { RP.app.S.emptyAt = 'front'; RP.app.saveSettings(); RoofApp.back(); }); await wait(300);
  // trees and the tower
  await T.open('demo=1&example=around&tab=build');
  let bl = await T.blocks();
  const tree = bl.find((b) => b.kind === 'tree'), tower = bl.find((b) => b.kind === 'tower');
  ok('the example has trees of two shapes and a mobile tower', bl.filter((b) => b.kind === 'tree').map((b) => b.b.form).sort().join() === 'tall,wide' && tower && tower.h === 30000);
  await p.evaluate((id) => RP.app.select({ kind: 'block', id }), tree.id); await wait(500);
  await T.cell('Shape').click(); await wait(400);
  await p.locator('.sheet .opt, .sheet button', { hasText: 'Palm' }).first().click(); await T.idle(); await wait(500);
  bl = await T.blocks();
  const palm = bl.find((b) => b.id === tree.id).b;
  ok('a tree changes to a palm: a long trunk and a small crown', palm.form === 'palm' && palm.trunk > 0.7 * palm.h, palm);
  await T.cell('Leaves').click(); await wait(400);
  await p.locator('.sheet .opt, .sheet button', { hasText: 'Thin' }).first().click(); await T.idle(); await wait(400);
  ok('its leaves can be thin', (await T.blocks()).find((b) => b.id === tree.id).b.leaves === 'thin');
  await p.evaluate((id) => RP.app.select({ kind: 'block', id }), tower.id); await wait(500);
  ok('the tower card has its type and top width', (await T.cell('Type').count()) === 1 && (await T.cell('Top').count()) === 1);
  await p.evaluate(() => RP.app.select(null)); await wait(300);
  // the design document: project details, the preview, the PDF
  await p.evaluate(() => RP.app.setTab('share')); await wait(400);
  await p.locator('.kv', { hasText: 'Project details' }).click(); await wait(500);
  await p.locator('.sheet .chip', { hasText: 'Ground floor' }).click();
  await p.locator('.sheet .chip', { hasText: 'EMI' }).click();
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await T.idle(); await wait(400);
  const d = await p.evaluate(() => RP.app.state.plan.doc);
  ok('project details are kept on the plan', d && d.inverter === 'Ground floor' && d.payment === 'EMI', d);
  await p.locator('.tile', { hasText: 'Design PDF' }).click();
  await p.waitForFunction(() => { const b = document.querySelector('.docv-foot .bt.f'); return b && !b.disabled; }, null, { timeout: 60000 });
  const pages = await p.locator('.docv-page img').count();
  ok('the preview shows all eleven pages before anything is sent', pages === 11 && /11 pages/.test(await p.locator('.docv-note').innerText()), pages);
  const pdf = await p.evaluate(async () => {
    const pages = await RP.doc.build(), bytes = await RP.doc.pdf(pages, 'Test');
    let head = '', tail = ''; for (let i = 0; i < 8; i++) head += String.fromCharCode(bytes[i]); for (let i = bytes.length - 6; i < bytes.length; i++) tail += String.fromCharCode(bytes[i]);
    return { n: pages.length, small: Math.min(...pages.map((q) => q.blob.size)), size: bytes.length, head, tail, titles: pages.map((q) => q.title), logo: pages.filter((q) => q.marks && q.marks.logo).length, credit: pages.filter((q) => q.marks && q.marks.credit).map((q) => q.n) };
  });
  ok('the PDF holds eleven pages, each a picture', pdf.n === 11 && pdf.small > 15000 && pdf.head === '%PDF-1.4' && /%%EOF/.test(pdf.tail) && pdf.size > 300000, pdf);
  ok('its pages are the views asked for', ['Project details', 'Top view', '3D views', 'Roof dimensions', 'Shadow objects', 'Structure layout plan', 'Side view', 'Structure colour coding', 'Notes and approval'].every((t) => pdf.titles.includes(t)), pdf.titles);
  ok('the ST Green logo heads every page', pdf.logo === pdf.n, [pdf.logo, pdf.n]);
  ok('the credit is on page 1 only', JSON.stringify(pdf.credit) === '[1]', pdf.credit);
  await p.locator('.docv-bar .ib').click(); await wait(300);
  ok('the preview closes', (await p.locator('.docv').count()) === 0);
  // the 3D pictures do not follow the screen: built again after the camera, the time and the Steel view changed
  const same = await p.evaluate(async () => {
    const A = RP.app;
    const marks = async () => { const out = {}; for (const q of await RP.doc.build()) if (['Design summary', 'Top view', '3D views', 'Side view'].includes(q.title)) { const b = new Uint8Array(await q.blob.arrayBuffer()); let h = 7; for (let i = 0; i < b.length; i += 7) h = (Math.imul(h, 31) + b[i]) >>> 0; out[q.title] = h; } return out; };
    const a = await marks();
    RP.cam.setState({ yaw: 2.9, pitch: 0.2, pos: [30, 3, 25] }); A.setTime(16.8); A.state.steel = true; A.rebuild();
    const b = await marks();
    A.state.steel = false; A.rebuild();
    return { a, b, time: A.state.plan.view.time };
  });
  ok('the 3D pictures of the document are the same whatever the screen shows', JSON.stringify(same.a) === JSON.stringify(same.b) && Object.keys(same.a).length === 4, same);
  // Settings, Design PDF, Notes and approval page: left out (10 pages), or as a PDF of its own
  await p.evaluate(() => RP.share.settings('pdf')); await wait(500);
  await p.locator('.sheet .kv', { hasText: 'Notes and approval page' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Not included' }).click(); await wait(700);
  ok('Settings, Design PDF: the approval page can be left out', await p.evaluate(() => RP.app.S.approval === 'none'));
  await p.evaluate(() => RoofApp.back()); await wait(300);
  const none = await p.evaluate(async () => (await RP.doc.build()).map((q) => q.title));
  ok('left out, the PDF has ten pages and no approval page', none.length === 10 && !none.includes('Notes and approval'), none);
  await p.evaluate(() => { RP.app.S.approval = 'separate'; RP.app.saveSettings(); });
  await p.locator('.tile', { hasText: 'Design PDF' }).click();
  await p.waitForFunction(() => { const b = document.querySelector('.docv-foot .bt.f'); return b && !b.disabled; }, null, { timeout: 60000 });
  const sep = { pages: await p.locator('.docv-page img').count(), last: await p.locator('.docv-page small').last().innerText(), button: await p.locator('.docv-sheet button', { hasText: 'Share the approval sheet' }).count(), note: await p.locator('.docv-note').innerText() };
  ok('as its own PDF: ten pages, then the approval sheet with a button of its own', sep.pages === 11 && sep.last === 'Notes and approval' && sep.button === 1 && /^10 pages and the approval sheet/.test(sep.note), sep);
  await p.locator('.docv-bar .ib').click(); await wait(300);
  await p.evaluate(() => { RP.app.S.approval = 'last'; RP.app.saveSettings(); });
  // App settings, Design PDF, Additional notes: SolarSquare's points 1, 3 and 5; one added, one removed
  await p.evaluate(() => RP.share.settings('pdf')); await wait(500);
  await p.locator('.sheet .kv', { hasText: 'Additional notes' }).click(); await wait(500);
  const p0 = await p.locator('.sheet textarea.pt').evaluateAll((l) => l.map((e) => e.value));
  ok('Additional notes opens with the three points, word for word', p0.length === 3 && p0[0] === 'Additional charges to be included in the project cost and to be paid along with Design Approval Payment' && p0[1] === '16-20 meters will be added in the Budgets for each floor beyond G+2 including all cables and conduits' && /^We have assumed the shortest possible cable routing\. .* following Design Approval$/.test(p0[2]), p0);
  await p.locator('.sheet .bt', { hasText: 'Add a point' }).click(); await wait(300);
  await p.locator('.sheet textarea.pt').last().fill('  Civil work on the roof   is done by ST Green.  ');
  await p.locator('.sheet .pt-row').nth(1).locator('.ib').click(); await wait(300);
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await wait(700);
  const pts = await p.evaluate(() => RP.doc.pointsOf());
  ok('the points are saved in their order, spaces tidied', pts.length === 3 && /^Additional charges to be included/.test(pts[0]) && /^We have assumed/.test(pts[1]) && pts[2] === 'Civil work on the roof is done by ST Green.', pts);
  ok('the Design PDF part shows the new count', /3 points/.test(await p.locator('.sheet .kv', { hasText: 'Additional notes' }).last().innerText()));
  await p.evaluate(() => RoofApp.back()); await wait(300);
  // App settings, Company: a logo of the company's own, on Home and at the head of every page, and back
  await p.evaluate(() => RP.share.settings('company')); await wait(500);
  const png = await p.evaluate(() => { const c = document.createElement('canvas'); c.width = 400; c.height = 120; const g = c.getContext('2d'); g.fillStyle = '#ffffff'; g.fillRect(0, 0, 400, 120); g.fillStyle = '#1565C0'; g.fillRect(10, 10, 160, 100); return c.toDataURL('image/png').split(',')[1]; });
  const [fc] = await Promise.all([p.waitForEvent('filechooser'), p.locator('.sheet .chip', { hasText: 'Change logo' }).click()]);
  await fc.setFiles({ name: 'logo.png', mimeType: 'image/png', buffer: Buffer.from(png, 'base64') }); await wait(600);
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await wait(600);
  const lg = await p.evaluate(async () => { const pages = await RP.doc.build(null, { sheet: true }); return { saved: /^data:image\/png;base64,/.test(RP.app.S.company.logo || ''), logo: pages[0].marks.logo, home: document.getElementById('homeLogo').src === RP.app.S.company.logo }; });
  ok('App settings, Company: a logo picked on the phone is kept, shown on Home and on the pages', lg.saved && lg.logo && lg.home, lg);
  await p.evaluate(() => RP.share.settings('company')); await wait(500);
  await p.locator('.sheet .chip', { hasText: 'Use the ST Green logo' }).click(); await wait(200);
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await wait(500);
  ok('Use the ST Green logo goes back to it', await p.evaluate(() => !RP.app.S.company.logo && /img\/stg-logo\.svg$/.test(document.getElementById('homeLogo').src)));
}

/* The camera: one finger slides, a pinch zooms, a twist turns, a double tap comes closer, the
   Turn pad turns; Top gives a flat plan where the fingers work the same; none of it moves a block. */
async function camera(T) {
  const { p, tap, drag, st, wait } = T;
  await T.open('demo=1');
  const plan0 = JSON.stringify(await p.evaluate(() => RP.app.state.plan.blocks));
  const vr = await p.locator('#view').boundingBox();
  const mid = [vr.x + vr.width / 2, vr.y + vr.height * 0.55];
  let c0 = (await st()).cam;
  // one finger on the ground beside the house: slides
  await drag(vr.x + 60, vr.y + vr.height - 90, vr.x + 160, vr.y + vr.height - 40, 12);
  let c1 = (await st()).cam;
  ok('one finger slides the view', Math.hypot(c1.pos[0] - c0.pos[0], c1.pos[2] - c0.pos[2]) > 0.5 && Math.abs(c1.yaw - c0.yaw) < 1e-6, [c0.pos, c1.pos]);
  // pinch out: closer
  const d0 = Math.hypot(...c1.pos);
  await T.two([mid[0] - 30, mid[1]], [mid[0] + 30, mid[1]], [mid[0] - 110, mid[1]], [mid[0] + 110, mid[1]]);
  let c2 = (await st()).cam;
  ok('a pinch zooms', Math.abs(Math.hypot(...c2.pos) - d0) > 1, [d0, Math.hypot(...c2.pos)]);
  // twist
  await T.two([mid[0] - 80, mid[1]], [mid[0] + 80, mid[1]], [mid[0] - 70, mid[1] + 40], [mid[0] + 70, mid[1] - 40]);
  const c3 = (await st()).cam;
  ok('a twist turns the view', Math.abs(c3.yaw - c2.yaw) > 0.2, [c2.yaw, c3.yaw]);
  // two fingers up together: tilts
  await T.two([mid[0] - 60, mid[1] + 40], [mid[0] + 60, mid[1] + 40], [mid[0] - 60, mid[1] - 60], [mid[0] + 60, mid[1] - 60], 14);
  const c4 = (await st()).cam;
  ok('two fingers up tilt the view', Math.abs(c4.pitch - c3.pitch) > 0.15, [c3.pitch, c4.pitch]);
  // double tap: closer
  const dd = Math.hypot(...c4.pos);
  await T.touch('touchStart', [mid]); await wait(30); await T.touch('touchEnd', []); await wait(90);
  await T.touch('touchStart', [mid]); await wait(30); await T.touch('touchEnd', []); await wait(700);
  const c5 = (await st()).cam;
  ok('a double tap comes closer', Math.hypot(...c5.pos) < dd - 0.5 || Math.hypot(c5.pos[0] - c4.pos[0], c5.pos[1] - c4.pos[1], c5.pos[2] - c4.pos[2]) > 1, [dd, Math.hypot(...c5.pos)]);
  // the Turn pad
  const tp = await p.locator('#turnPad').boundingBox();
  await drag(tp.x + tp.width / 2, tp.y + tp.height / 2, tp.x + tp.width / 2 - 120, tp.y + tp.height / 2, 12);
  const c6 = (await st()).cam;
  ok('the Turn pad turns the view', Math.abs(c6.yaw - c5.yaw) > 0.3, [c5.yaw, c6.yaw]);
  ok('the camera never went inside a block', await p.evaluate(() => { const c = RP.cam.state(), x = c.pos[0] * 1000, y = -c.pos[2] * 1000, z = c.pos[1] * 1000; return !RP.app.state.res.W.list.some((w) => w.shape === 'prism' && z < w.z1 && z > w.z0 && RP.geo.inPoly(w.poly, x, y)); }));
  ok('none of it moved a block', JSON.stringify(await p.evaluate(() => RP.app.state.plan.blocks)) === plan0);
  // zoom right in on a wall: the camera stops before it
  const W = await T.blocks();
  const n1 = W.find((b) => b.kind === 'neighbour');
  for (let i = 0; i < 6; i++) await T.two([mid[0] - 20, mid[1]], [mid[0] + 20, mid[1]], [mid[0] - 150, mid[1]], [mid[0] + 150, mid[1]], 8);
  ok('zooming in hard never goes inside', await p.evaluate(() => { const c = RP.cam.state(), x = c.pos[0] * 1000, y = -c.pos[2] * 1000, z = c.pos[1] * 1000; return !RP.app.state.res.W.list.some((w) => w.shape === 'prism' && z < w.z1 && z > w.z0 + 1 && RP.geo.inPoly(w.poly, x, y)); }), n1 && n1.id);
  // Fit and Play: the best view, worked out by the app, wherever the camera was
  const turned = (a, b) => Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));
  await p.locator('#btnFit').click(); await wait(900);
  let v = await p.evaluate(() => { const b = RP.views.best(RP.app.state.res, { pitch: 0.8, pad: 1800, margin: 0.06 }); return { c: RP.cam.state(), b: { yaw: b.yaw, pitch: b.pitch, seen: b.seen } }; });
  ok('Fit goes to the best view of the roof', turned(v.c.yaw, v.b.yaw) < 1e-3 && Math.abs(v.c.pitch - v.b.pitch) < 1e-3 && v.b.seen > 0.8, v);
  const g = await p.evaluate(() => { const t = RP.app.state.res.ours[0]; return RP.views.yawTo(t.v); });
  ok('it looks at the panels from the side they face', turned(v.c.yaw, g) < 1.4, [v.c.yaw, g]);
  await p.evaluate(() => RP.cam.setState({ yaw: -2.6, pitch: 0.15, pos: [-25, 4, -20] }));
  await p.evaluate(() => RP.app.play(true)); await wait(1100); await p.evaluate(() => RP.app.play(false));
  v = await p.evaluate(() => { const b = RP.views.best(RP.app.state.res, { pitch: 0.92, pad: 2200, walls: 3000 }); return { c: RP.cam.state(), b: { yaw: b.yaw, pitch: b.pitch } }; });
  ok('playing the day turns the view to the best angle for the shadows', turned(v.c.yaw, v.b.yaw) < 1e-3 && Math.abs(v.c.pitch - v.b.pitch) < 1e-3, v);
  // the Steel view: a worker under the panels for scale
  await p.locator('#btnSteel').click(); await wait(500);
  const man = await p.evaluate(() => { let n = 0; RP.scene.three.scene.traverse((o) => { if (o.isMesh && !o.userData.kind && o.parent && o.parent.type === 'Group' && o.parent.parent && o.parent.children.length > 20) n++; }); return { n, spot: RP.views.personSpot(RP.app.state.res, 'under') }; });
  ok('the Steel view shows a worker standing under the panels', man.n >= 20 && man.spot && man.spot.under, man);
  await p.locator('#btnSteel').click(); await wait(300);
  // Top: a flat plan, straight down with no perspective. The fingers work in it as in 3D.
  await p.evaluate(() => RP.app.select(null)); await wait(300);
  await p.locator('#btnTop').click(); await wait(1000);
  const fl = await p.evaluate(() => ({ flat: RP.scene.isFlat(), pitch: RP.cam.state().pitch }));
  ok('Top shows a flat plan', fl.flat && fl.pitch > 1.56, fl);
  const W0 = await T.blocks(), house0 = find(W0, 'house'), ac0 = find(W0, 'ac');
  const acS = await T.scr(ac0.c[0], ac0.c[1], ac0.top);
  await tap(...acS);
  ok('a tap picks in the flat plan', ((await st()).sel || {}).id === ac0.id, (await st()).sel);
  const dir = house0.c[0] >= ac0.c[0] ? 1 : -1;
  await drag(acS[0], acS[1], acS[0] + dir * 40, acS[1], 12);
  const ac1 = (await T.blocks()).find((b) => b.id === ac0.id);
  ok('a drag moves the picked block the way the finger went', (ac1.c[0] - ac0.c[0]) * dir > 400 && Math.abs(ac1.c[1] - ac0.c[1]) < 400, [ac0.c, ac1.c]);
  await p.locator('#btnUndo').click(); await wait(400);
  await p.evaluate(() => RP.app.select(null)); await wait(300);
  const f0 = [vr.x + vr.width * 0.3, vr.y + vr.height * 0.5], f1 = [f0[0] + 90, f0[1] - 60];
  const gp = await p.evaluate(([x, y]) => RP.scene.pick(x, y).p, [f0[0] - vr.x, f0[1] - vr.y]);
  await drag(f0[0], f0[1], f1[0], f1[1], 10);
  const gs = await T.scr(gp[0], gp[1], gp[2]);
  ok('one finger slides the flat plan: the point under the finger stays under it', !!gs && Math.hypot(gs[0] - f1[0], gs[1] - f1[1]) < 4 && (await p.evaluate(() => RP.scene.isFlat())), { gp, gs, f1 });
  const y0 = (await st()).cam.pos[1];
  await T.two([mid[0] - 30, mid[1]], [mid[0] + 30, mid[1]], [mid[0] - 100, mid[1]], [mid[0] + 100, mid[1]]);
  const z1 = await p.evaluate(() => ({ flat: RP.scene.isFlat(), y: RP.cam.state().pos[1] }));
  ok('a pinch zooms the flat plan and it stays flat', z1.flat && z1.y < y0 - 1, [y0, z1]);
  await T.two([mid[0] - 60, mid[1] + 40], [mid[0] + 60, mid[1] + 40], [mid[0] - 60, mid[1] - 60], [mid[0] + 60, mid[1] - 60], 14);
  const t1 = await p.evaluate(() => ({ flat: RP.scene.isFlat(), pitch: RP.cam.state().pitch }));
  ok('two fingers up tilt it back to 3D', !t1.flat && t1.pitch < 1.45, t1);
  ok('none of the flat plan moved a block', JSON.stringify(await p.evaluate(() => RP.app.state.plan.blocks)) === plan0);
}

/* The rest: a new plan, the number pad's units, tracing a building, the sheets, the Back button. */
async function rest(T) {
  const { p, tap, st, wait } = T;
  await T.open('');
  ok('the Home screen carries the ST Green logo', await p.evaluate(() => { const i = document.querySelector('img[src$="stg-logo.svg"]'); return !!i && i.complete && i.naturalWidth > 0 && i.getBoundingClientRect().height > 30; }));
  await p.locator('#newPlan').click(); await wait(500);
  const fls = await p.locator('.sheet .chip', { hasText: /^G(\+\d)?$/ }).allTextContents();
  ok('New plan offers G to G+5', fls.join() === 'G,G+1,G+2,G+3,G+4,G+5', fls);
  await p.locator('.sheet input').first().fill('Test Customer');
  await p.locator('.sheet .w', { hasText: 'Front' }).click(); await wait(400);
  await p.locator('.kp-seg button', { hasText: 'm' }).last().click();
  await T.press(['7', '.', '5']);
  await p.locator('.sheet .chip', { hasText: 'G+2' }).click();
  await p.locator('.sheet .bt', { hasText: 'Start' }).first().click();
  await p.waitForFunction(() => RP.app.state.screen === 'edit' && RP.app.state.res && !RP.app.state.busy);
  await wait(800);
  const bl = await T.blocks();
  const h = bl.find((b) => b.kind === 'house');
  ok('a new plan: house of 7.5 m front, G+2', Math.round(h.poly[1][0] - h.poly[0][0]) === 7500 && h.b.floors === 3, [h.poly, h.b.floors]);
  ok('the panels are placed on a new plan', (await st()).count === 6, (await st()).count);
  ok('no parapet unless asked', !h.b.par);
  // trace a neighbour on the ground beside the house
  await p.locator('.cd', { hasText: 'Trace' }).click(); await wait(900);
  ok('Trace starts tracing', (await st()).mode === 'trace');
  const pts = [[-5500, 0], [-500, 0], [-500, 8000], [-5500, 8000]];
  for (const q of pts) await tap(...(await T.scr(q[0], q[1], 15)));
  await tap(...(await T.scr(pts[0][0], pts[0][1], 15)));
  await wait(400);
  await p.locator('.sheet .c', { hasText: 'A neighbour' }).click(); await wait(500);
  await p.locator('.sheet .c', { hasText: 'G+3' }).click(); await wait(500);
  const nb = (await T.blocks()).find((b) => b.kind === 'neighbour');
  ok('a traced neighbour, G+3', nb && nb.b.floors === 4 && Math.abs(Math.abs(nb.area) - 5000 * 8000) < 3e6, nb && [nb.area, nb.b.floors]);
  await p.locator('.btns .bt', { hasText: 'Done' }).click(); await wait(300);
  ok('Done ends tracing', (await st()).mode == null);
  // the Back button: closes a sheet, then unpicks, then leaves the plan
  await tap(...(await T.scr(h.c[0], h.c[1], h.top)));
  await p.locator('#btnAdd').isHidden();
  await p.evaluate(() => RP.build.addSheet()); await wait(400);
  await p.evaluate(() => RoofApp.back()); await wait(400);
  ok('Back closes the sheet', (await p.locator('.sheet.in').count()) === 0);
  await p.evaluate(() => RoofApp.back()); await wait(300);
  ok('Back unpicks', (await st()).sel == null);
  await p.evaluate(() => RoofApp.back()); await wait(700);
  ok('Back leaves the plan for the list', await p.evaluate(() => RP.app.state.screen === 'home'));
  ok('the plan is in the list', (await p.locator('.plan').count()) >= 1);
  // the check list opens; the plan holds this customer's details only, the App settings are on Home
  await T.open('demo=1&tab=share');
  await p.locator('.tile', { hasText: 'Check list' }).click(); await wait(500);
  ok('the check list opens', (await p.locator('.sheet .ck').count()) === 5);
  await p.evaluate(() => RoofApp.back()); await wait(300);
  const shareRows = await p.locator('.kv .k').evaluateAll((l) => l.map((e) => e.firstChild.textContent));
  ok('the plan has Project details and no settings of the app', shareRows.includes('Project details') && !shareRows.some((t) => /settings/i.test(t)), shareRows);
  await p.locator('#btnMore').click(); await wait(400);
  const pm = await p.locator('.sheet.in button').allTextContents();
  ok('the plan menu has no settings of the app either', pm.length > 3 && !pm.some((t) => /settings/i.test(t)), pm);
  await p.evaluate(() => RoofApp.back()); await wait(300);
  await p.evaluate(() => RoofApp.back()); await wait(700);
  await p.locator('#homeMenu').click(); await wait(400);
  await p.locator('.sheet button', { hasText: 'App settings' }).click(); await wait(500);
  const parts = await p.locator('.sheet .kv[data-part] .k').evaluateAll((l) => l.map((e) => e.firstChild.textContent));
  ok('App settings open from Home, in seven parts', parts.join() === 'Company,Design PDF,Panels and structure,Placing the panels,Buildings,Sun and generation,This phone', parts);
  ok('App settings name the version and the developer', /^Version .*Developed by Shravan Chaudhary\.$/.test(await p.locator('.sheet .cap').last().innerText()));
  await p.locator('.sheet .kv[data-part="equip"]').click(); await wait(600);
  const eq = await p.locator('.sheet').last().textContent();
  ok('a part opens on its own sheet', /Panel models/.test(eq) && /Structure kit/.test(eq) && !/Empty places/.test(eq), eq.slice(0, 200));
  await p.evaluate(() => RoofApp.back()); await wait(300);
  ok('Back goes to the list of parts', (await p.locator('.sheet.in .kv[data-part]').count()) === 7);
}

/* The map picture: start a plan from it, trace the house, tap its front wall, type its length:
   the house takes the traced shape and the picture the scale of the tape. */
async function picture(T) {
  const { p, tap, st, wait } = T;
  await T.open('');
  await p.locator('#newPlan').click(); await wait(400);
  await p.locator('.sheet input').first().fill('Picture Test');
  const fc = p.waitForEvent('filechooser');
  await p.locator('.sheet .bt', { hasText: 'Start from a map picture' }).click();
  await (await fc).setFiles(path.join(__dirname, '..', '..', 'android', 'app', 'src', 'main', 'res', 'mipmap-xxxhdpi', 'ic_launcher.png'));
  await p.waitForFunction(() => RP.app.state.plan && RP.app.state.plan.picture, null, { timeout: 15000 });
  await wait(1200);
  ok('the picture lies under the site', await p.evaluate(() => !!RP.app.state.plan.picture.key));
  await p.locator('.cd', { hasText: 'Trace' }).click(); await wait(900);
  const pc = await p.evaluate(() => RP.app.state.plan.picture);
  const pts = [[pc.ox - 4000, pc.oy - 5000], [pc.ox + 4000, pc.oy - 5000], [pc.ox + 4000, pc.oy + 5000], [pc.ox - 4000, pc.oy + 5000]];
  for (const q of pts) await tap(...(await T.scr(q[0], q[1], 15)));
  await tap(...(await T.scr(pts[0][0], pts[0][1], 15)));
  await p.locator('.sheet .c .t').getByText('Our house', { exact: true }).click(); await wait(500);
  await p.locator('.wl.plain').first().click(); await wait(500);
  await T.press(['9', '0', '0', '0']);
  const hs = await p.evaluate(() => { const w = RP.app.state.res.W.house, e = RP.geo.edge(w.poly, 0); return { front: Math.round(e.len), m: w.b.m }; });
  ok('the traced house takes the taped front wall', hs.front === 9000 && hs.m.e0 === 1, hs);
  ok('panels on the traced house', (await st()).count > 0);
}

/* A phone that lays the screen out late: the 3D view has no size yet when the plan opens (seen on the
   emulator: the camera went nowhere and the view stayed empty). Once the view has its size the site
   is on it. */
async function late(T) {
  const { p, wait } = T;
  await p.addInitScript(() => {
    document.addEventListener('DOMContentLoaded', () => {
      const s = document.createElement('style');
      s.textContent = '#view{width:0 !important;height:0 !important;min-height:0 !important;flex:0 0 0 !important;overflow:hidden !important}';
      document.head.appendChild(s);
      setTimeout(() => s.remove(), 2500);
    });
  });
  await T.open('demo=1&view=top');
  await wait(3000);
  const c = await p.evaluate(() => ({ cam: RP.cam.state(), blind: RP.cam.blind, size: RP.scene.size() }));
  ok('a view with no size at first: the camera is still somewhere', c.cam.pos.every(Number.isFinite) && !c.blind && c.size[1] > 100, c);
  const h = await p.evaluate(() => { const w = RP.app.state.res.W.house; return [w.c[0], w.c[1], w.top]; });
  const s = await T.scr(h[0], h[1], h[2]);
  const r = await p.evaluate(() => { const b = document.getElementById('view').getBoundingClientRect(); return [b.left, b.top, b.right, b.bottom]; });
  ok('and the house is on the screen', !!s && s[0] > r[0] && s[0] < r[2] && s[1] > r[1] && s[1] < r[3], { s, r });
}

(async () => {
  const srv = spawn('node', [path.join(__dirname, '..', '..', 'tools', 'serve.mjs'), String(PORT)], { stdio: 'ignore' });
  await new Promise((r) => setTimeout(r, 800));
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  try {
    for (const [name, fn] of [['blocks', blocks], ['panels', panels], ['kit', kit], ['more', more], ['camera', camera], ['rest', rest], ['picture', picture], ['late', late]]) { if (ONLY.length && !ONLY.includes(name)) continue; out.push('== ' + name); await session(browser, fn); }
  } finally { await browser.close(); srv.kill(); }
  console.log(out.join('\n'));
  console.log(failed ? failed + ' failed' : 'all passed');
  process.exit(failed ? 1 : 0);
})();
