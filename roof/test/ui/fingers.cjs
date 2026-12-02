/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved. */
/* Finger tests of the phone app. They open the app's pages in a phone-size Chrome, touch the
   screen the way a finger does (tap, hold, drag, pinch, twist) and check what ends up in the plan.
     node roof/test/ui/fingers.cjs            (needs: npm install playwright, npx playwright install chromium)
   The pages are served by roof/tools/serve.mjs, started here on a free port. */
const { chromium, devices } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');

const PORT = 8790 + Math.floor(Math.random() * 100);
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
    tables: () => p.evaluate(() => RP.app.state.res.tables.map((g) => ({ id: g.id, ours: g.ours, on: g.on, cx: g.t.cx, cy: g.t.cy, az: g.t.az, count: g.count, ok: g.fit.ok, why: g.fit.why, base: g.base, back: g.back, rows: g.rows, cols: g.cols, foot: g.foot }))),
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
  // by hand: one column more on the picked table
  let tb = (await T.tables()).filter((t) => t.ours);
  await tap(...(await scr(tb[0].cx, tb[0].cy, tb[0].base + tb[0].back)));
  ok('a tap picks the table', ((await st()).sel || {}).kind === 'table', (await st()).sel);
  await p.locator('.stp button', { hasText: '+' }).click(); await wait(500);
  s = await st();
  ok('one column more makes it placed by hand', s.solar === 'hand', s.solar);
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
  ok('the knob turns the table, or says why it cannot', /Faces|wall|roof|mumty|leg/i.test(during) && ((turned > 30 && t3.ok) || /stays as it was/.test(toast)), [t2.az, t3.az, during, toast]);
  await p.locator('#btnUndo').click(); await wait(400);
  // leave out a panel
  const cnt = (await st()).count;
  await p.locator('.acts2 .chip', { hasText: 'Leave out panels' }).click(); await wait(500);
  const tt = (await T.tables()).find((t) => t.id === t0.id);
  const pn = await p.evaluate((id) => { const g = RP.app.state.res.tables.find((x) => x.id === id); const q = g.panels.find((x) => !x.skip); return q.mid; }, tt.id);
  await tap(...(await scr(pn[0], pn[1], pn[2])));
  ok('a tap leaves a panel out', (await st()).count === cnt - 1, [(await st()).count, cnt]);
  await tap(...(await scr(pn[0], pn[1], pn[2])));
  ok('a tap on the empty spot puts it back', (await st()).count === cnt, (await st()).count);
}

/* The camera: one finger slides, a pinch zooms, a twist turns, a double tap comes closer, the
   Turn pad turns; none of it moves a block. */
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
}

/* The rest: a new plan, the number pad's units, tracing a building, the sheets, the Back button. */
async function rest(T) {
  const { p, tap, st, wait } = T;
  await T.open('');
  await p.locator('#newPlan').click(); await wait(500);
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
  // the check list and the settings open
  await T.open('demo=1&tab=share');
  await p.locator('.tile', { hasText: 'Check list' }).click(); await wait(500);
  ok('the check list opens', (await p.locator('.sheet .ck').count()) === 5);
  await p.evaluate(() => RoofApp.back()); await wait(300);
  await p.locator('.kv', { hasText: 'Settings' }).click(); await wait(500);
  ok('the settings open', (await p.locator('.sheet .kv').count()) > 8);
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
    for (const [name, fn] of [['blocks', blocks], ['panels', panels], ['camera', camera], ['rest', rest], ['picture', picture], ['late', late]]) { out.push('== ' + name); await session(browser, fn); }
  } finally { await browser.close(); srv.kill(); }
  console.log(out.join('\n'));
  console.log(failed ? failed + ' failed' : 'all passed');
  process.exit(failed ? 1 : 0);
})();
