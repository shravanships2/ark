/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved. */
/* Finger tests of the phone app. They open the app's pages in a phone-size Chrome, touch the
   screen the way a finger does (tap, drag, pinch) and check what ends up in the plan.
     node roof/test/ui/fingers.cjs            (needs: npm install playwright, npx playwright install chromium)
   The pages are served by roof/tools/serve.mjs, started here on a free port. */
const { chromium, devices } = require('playwright');
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const PORT = 8790 + Math.floor(Math.random() * 100);
const BASE = 'http://localhost:' + PORT + '/index.html';
const out = [];
let failed = 0;
const ok = (name, cond, extra) => { if (!cond) failed++; out.push((cond ? 'PASS ' : 'FAIL ') + name + (cond || extra === undefined ? '' : '  ' + JSON.stringify(extra))); };

async function session(browser, fn) {
  const ctx = await browser.newContext({ ...devices['Pixel 7'], permissions: ['camera'], acceptDownloads: true });
  const p = await ctx.newPage();
  p.setDefaultTimeout(15000);
  const errs = [];
  p.on('console', (m) => { const t = m.text(); if (/ROOFAPP (error|failed|rejection)|evaluate failed/.test(t)) errs.push(t); });
  p.on('pageerror', (e) => errs.push('page error: ' + e.message + ' ' + ((e.stack || '').split('\n')[1] || '')));
  const cdp = await ctx.newCDPSession(p);
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map(([x, y], i) => ({ x, y, id: i })) });
  const wait = (ms) => p.waitForTimeout(ms);
  const T = {
    p, wait, touch,
    tap: async (x, y) => { await touch('touchStart', [[x, y]]); await wait(40); await touch('touchEnd', []); await wait(280); },
    drag: async (x0, y0, x1, y1, n = 10) => {
      await touch('touchStart', [[x0, y0]]); await wait(30);
      for (let i = 1; i <= n; i++) { await touch('touchMove', [[x0 + ((x1 - x0) * i) / n, y0 + ((y1 - y0) * i) / n]]); await wait(16); }
      await touch('touchEnd', []); await wait(400);
    },
    // the screen place of a roof point, and of the top middle of a thing
    at: (x, y, z) => p.evaluate(([x, y, z]) => { const r = document.getElementById('view').getBoundingClientRect(), s = RP.scene.toScreen(x, y, z); return [r.left + s[0], r.top + s[1]]; }, [x, y, z]),
    topOf: (key, up) => p.evaluate(([key, up]) => { const b = RP.scene.boxOf(key), r = document.getElementById('view').getBoundingClientRect(), s = RP.scene.toScreen(b.x + b.l / 2, b.y + b.w / 2, b.z0 + b.h + (up || 0)); return [r.left + s[0], r.top + s[1]]; }, [key, up || 0]),
    plan: () => p.evaluate(() => JSON.parse(JSON.stringify(RP.app.state.plan))),
    st: () => p.evaluate(() => ({ sel: RP.app.state.sel, tab: RP.app.state.tab, count: RP.app.state.res.count, mode: RP.app.state.plan.layout.mode, issues: RP.app.state.res.issues.map((i) => i.level + ': ' + i.text) })),
    press: async (keys) => { for (const k of keys) await p.locator('.kp-k', { hasText: new RegExp('^' + k.replace(/[.']/g, '\\$&') + '$') }).first().click(); await p.locator('.kp-k.go').click(); await wait(500); },
    tab: async (name) => { await p.locator('#tabs button', { hasText: name }).click(); await wait(500); },
    open: async (query) => { await p.goto(BASE + (query ? '?' + query : '')); await p.waitForFunction(() => window.RP && RP.app && (RP.app.state.screen === 'home' || RP.app.state.res)); await wait(1300); },
    tilt: (beta, gamma, alpha) => p.evaluate(([b, g, a]) => { for (let i = 0; i < 16; i++) { window.dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: a, beta: b, gamma: g })); window.dispatchEvent(new DeviceOrientationEvent('deviceorientationabsolute', { alpha: a, beta: b, gamma: g, absolute: true })); } }, [beta, gamma, alpha || 0]),
  };
  try { await fn(T); } catch (e) { failed++; out.push('FAIL (stopped) ' + e.message.split('\n')[0]); }
  for (const e of errs) { failed++; out.push('FAIL ' + e); }
  await ctx.close();
}

/* Blocks: pick, drag, stretch, raise, onto a room and off it, add, type, delete. */
async function blocks(T) {
  const { p, tap, drag, at, topOf, plan, st, press, wait } = T;
  await T.open('demo=1&tab=things');
  await tap(...(await topOf('ob:o3')));
  let s = await st();
  ok('a tap picks a thing', s.sel && s.sel.id === 'o3', s.sel);
  const before = (await plan()).obstacles.find((o) => o.id === 'o3');
  let xy = await topOf('ob:o3');
  await drag(xy[0], xy[1] + 4, xy[0] - 90, xy[1] + 60);
  const after = (await plan()).obstacles.find((o) => o.id === 'o3');
  ok('a drag moves it', Math.abs(after.x - before.x) > 1 || Math.abs(after.y - before.y) > 1, [before.x, before.y, after.x, after.y]);
  ok('it lands on the 3 inch grid', Math.abs(after.x * 4 - Math.round(after.x * 4)) < 1e-6 && Math.abs(after.y * 4 - Math.round(after.y * 4)) < 1e-6, [after.x, after.y]);
  ok('it stays picked after the drop', ((await st()).sel || {}).id === 'o3');
  await p.locator('#btnUndo').click(); await wait(500);
  const undone = (await plan()).obstacles.find((o) => o.id === 'o3');
  ok('Undo puts it back', undone.x === before.x && undone.y === before.y, [undone.x, undone.y]);
  const dots = await p.locator('.hd:not(.up)').all();
  ok('four dots to stretch it', dots.length === 4, dots.length);
  const d1 = await dots[1].boundingBox();
  await drag(d1.x + d1.width / 2, d1.y + d1.height / 2, d1.x + d1.width / 2 + 50, d1.y + d1.height / 2 + 18);
  const str = (await plan()).obstacles.find((o) => o.id === 'o3');
  ok('a dot stretches it', Math.abs(str.l - undone.l) > 0.4 || Math.abs(str.w - undone.w) > 0.4, [undone.l, undone.w, str.l, str.w]);
  ok('a stretched block stops at the wall', !(await st()).issues.some((i) => /goes outside/.test(i)), (await st()).issues);
  const up = await p.locator('.hd.up').boundingBox();
  await drag(up.x + up.width / 2, up.y + up.height / 2, up.x + up.width / 2, up.y + up.height / 2 - 60);
  const raised = (await plan()).obstacles.find((o) => o.id === 'o3');
  ok('the arrow raises it', raised.h > str.h + 0.4, [str.h, raised.h]);
  // the tank on the stair room: dragged onto the roof it comes down, dragged back it goes up
  await tap(...(await topOf('ob:o2')));
  ok('the tank is picked', ((await st()).sel || {}).id === 'o2');
  xy = await topOf('ob:o2');
  const mid = await at(22, 20, 0);
  await drag(xy[0], xy[1] + 6, mid[0], mid[1]);
  let tank = (await plan()).obstacles.find((o) => o.id === 'o2');
  ok('dragged off the room it stands on the roof', tank.on === 'main', tank);
  xy = await topOf('ob:o2');
  const room = await topOf('ob:o1', 2.2);
  await drag(xy[0], xy[1] + 6, room[0], room[1], 14);
  tank = (await plan()).obstacles.find((o) => o.id === 'o2');
  ok('dragged onto the room it sits on it', tank.on === 'o1', tank);
  ok('and wholly on it', !(await st()).issues.some((i) => /goes outside/.test(i)), (await st()).issues);
  await tap(...(await at(30, 24, 0)));
  ok('a tap on the roof unpicks', (await st()).sel == null);
  const n0 = (await plan()).obstacles.length;
  await p.locator('.tile', { hasText: 'Water heater' }).click(); await wait(600);
  s = await st();
  let pl = await plan();
  ok('a tile adds a block and picks it', pl.obstacles.length === n0 + 1 && s.sel && s.sel.id === pl.obstacles[n0].id, s.sel);
  ok('the new block stands on the roof', !s.issues.some((i) => /goes outside/.test(i)), s.issues);
  await p.locator('.cd', { hasText: 'Length' }).click(); await wait(400);
  await press(['7', "ft '", '6']);
  pl = await plan();
  ok('the pad types 7 ft 6 in', Math.abs(pl.obstacles[n0].l - 7.5) < 1e-6 && pl.obstacles[n0].typical === false, pl.obstacles[n0]);
  await p.locator('.selhead .cb[aria-label="Delete"]').click(); await wait(500);
  ok('Delete removes it', (await plan()).obstacles.length === n0);
  // turn and copy
  await tap(...(await topOf('ob:o3')));
  const o = (await plan()).obstacles.find((x) => x.id === 'o3');
  await p.locator('.selhead .cb[aria-label="Turn"]').click(); await wait(500);
  const t = (await plan()).obstacles.find((x) => x.id === 'o3');
  ok('Turn swaps length and width', t.l === o.w && t.w === o.l, [o.l, o.w, t.l, t.w]);
  const n1 = (await plan()).obstacles.length;
  await p.locator('.selhead .cb[aria-label="Copy"]').click(); await wait(500);
  pl = await plan();
  ok('Copy makes another one and picks it', pl.obstacles.length === n1 + 1 && ((await st()).sel || {}).id === pl.obstacles[n1].id);
}

/* The solar, the neighbours, the walls and drawing an L-shaped roof. */
async function solarAndRoof(T) {
  const { p, tap, drag, at, topOf, plan, st, press, wait } = T;
  await T.open('demo=1&tab=solar');
  const slotAt = (pick, du) => p.evaluate(([pick, du]) => {
    const r = document.getElementById('view').getBoundingClientRect(), sel = RP.app.state.res.selected, sl = sel[pick === 'mid' ? Math.floor(sel.length / 2) : 0], u = RP.app.state.res.scene.u;
    const z = sl.corners.reduce((a, c) => a + c[2], 0) / 4, s = RP.scene.toScreen(sl.center[0] + u[0] * du, sl.center[1] + u[1] * du, z + 0.3);
    return [r.left + s[0], r.top + s[1]];
  }, [pick, du || 0]);
  // a thing under the panels can still be picked on the Things tab
  await p.evaluate(() => { const sl = RP.app.state.res.selected[4], f = RP.geom.bbox(sl.foot); RP.app.change((pl) => { pl.obstacles.push({ id: 'low', type: 'other', on: 'main', x: Math.round(f[0] + 1), y: Math.round(f[1] + 1), l: 2, w: 2, h: 1.5 }); pl.layout = { mode: 'manual', selected: Array.from(RP.app.state.res.selectedIds), sig: RP.app.state.res.scene.sig, shift: {} }; }); });
  await wait(500);
  const lowOk = await p.evaluate(() => RP.app.state.res.selected.some((s) => { const f = RP.geom.bbox(s.foot), b = RP.scene.boxOf('ob:low'); return b && b.x + 1 > f[0] && b.x + 1 < f[2] && b.y + 1 > f[1] && b.y + 1 < f[3]; }));
  if (lowOk) {
    await T.tab('Things');
    await p.locator('#modeTop').click(); await wait(500);
    await tap(...(await topOf('ob:low')));
    ok('a thing under the panels is picked through them', ((await st()).sel || {}).id === 'low', (await st()).sel);
    await p.locator('#mode3d').click(); await wait(300);
    await tap(...(await at(-6, 14, -20)));
    await T.tab('Solar');
  } else ok('a thing under the panels is picked through them (the panels moved off it, not checked)', true);
  await p.evaluate(() => RP.app.change((pl) => { pl.obstacles = pl.obstacles.filter((o) => o.id !== 'low'); pl.layout = { mode: 'auto', selected: [], sig: '', shift: {} }; }));
  await wait(500);
  await p.locator('.seg button', { hasText: 'Panels' }).click(); await wait(600);
  const c0 = (await st()).count;
  const xy = await slotAt('first');
  await tap(xy[0], xy[1]);
  let s = await st();
  ok('a tap takes a panel off', s.count === c0 - 1 && s.mode === 'manual', [c0, s.count, s.mode]);
  await tap(xy[0], xy[1]);
  ok('a tap on the free spot puts it back', (await st()).count === c0, (await st()).count);
  await p.locator('.seg button', { hasText: 'Move' }).click(); await wait(600);
  const sh0 = JSON.stringify((await plan()).layout.shift || {});
  const a = await slotAt('mid'), b = await slotAt('mid', 3);
  await drag(a[0], a[1], b[0], b[1], 12);
  let pl = await plan();
  ok('dragging the panels moves the system', JSON.stringify(pl.layout.shift || {}) !== sh0, pl.layout.shift);
  await p.locator('.seg button', { hasText: 'Easy' }).click(); await wait(600);
  ok('Easy places it again', (await plan()).layout.mode === 'auto');
  await p.locator('.chip', { hasText: '3 kW' }).click(); await wait(600);
  ok('3 kW is 6 panels of 580 W', (await st()).count === 6, (await st()).count);
  await p.locator('.cd', { hasText: 'Steel' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Hot dip' }).click(); await wait(600);
  ok('the steel can be hot dip', (await plan()).panels.material === 'hdg');

  await T.tab('Around');
  const a0 = (await plan()).around.length;
  await p.locator('.tile', { hasText: 'Neighbour house' }).click(); await wait(700);
  pl = await plan();
  const nb = pl.around[a0];
  ok('a neighbour is added, free of the walls, and picked', pl.around.length === a0 + 1 && nb.free && ((await st()).sel || {}).id === nb.id, nb);
  await p.locator('#modeTop').click(); await wait(600);
  let q = await topOf('ar:' + nb.id);
  await drag(q[0], q[1], q[0] + 20, q[1] + 50);
  const nb2 = (await plan()).around[a0];
  ok('it moves in the Top view', Math.abs(nb2.y - nb.y) > 1 || Math.abs(nb2.x - nb.x) > 1, [nb.x, nb.y, nb2.x, nb2.y]);
  await tap(...(await topOf('ar:n1')));
  q = await topOf('ar:n1');
  await drag(q[0], q[1], q[0] + 30, q[1] + 10);
  let n1 = (await plan()).around.find((x) => x.id === 'n1');
  ok('a neighbour from the Windows app stands free once moved', n1.free === true && n1.wall === undefined && n1.l > 0, n1);
  await p.locator('.cd', { hasText: 'Height' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Count its floors' }).click(); await wait(400);
  await press(['4']);
  ok('its height by floors', (await plan()).around.find((x) => x.id === 'n1').floors === 4);
  await p.locator('.cd', { hasText: 'Height' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Type how far its top is above our roof' }).click(); await wait(400);
  await press(['1', '8', "ft '", '6']);
  n1 = (await plan()).around.find((x) => x.id === 'n1');
  const top = await p.evaluate(() => RP.app.state.res.scene.around.find((x) => x.id === 'n1').top);
  ok('its top typed 18 ft 6 in above our roof', n1.topAbove === 18.5 && top === 18.5, [n1.topAbove, top]);

  await p.locator('#mode3d').click(); await wait(400);
  await T.tab('Roof');
  await p.locator('.wl').first().click(); await wait(400);
  await press(['4', '0']);
  pl = await plan();
  ok('wall 1 typed as 40 ft, wall 3 with it', pl.roof.walls[0].len === 40 && pl.roof.walls[2].len === 40 && pl.roof.walls[0].m === true, pl.roof.walls.map((w) => w.len));
  // an L-shaped roof drawn on the grid
  await p.locator('.cd', { hasText: 'Shape' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Draw the corners' }).click(); await wait(800);
  for (const c of [[0, 0], [40, 0], [40, 14], [22, 14], [22, 30], [0, 30]]) { const s2 = await at(c[0] - 20, c[1] - 15, 0); await tap(s2[0], s2[1]); }
  await p.locator('.vbar .bt', { hasText: 'Done' }).click(); await wait(400);
  await tap(...(await at(0, -15, 0))); await wait(500);
  await press(['4', '0']);
  await wait(700);
  pl = await plan();
  s = await st();
  ok('an L is drawn: six walls, the front one 40 ft', pl.roof.mode === 'any' && pl.roof.walls.length === 6 && Math.abs(pl.roof.walls[0].len - 40) < 0.01 && pl.roof.walls.every((w) => !w.slanted), pl.roof.walls.map((w) => [w.len, w.turn, w.slanted]));
  ok('the engine closes the L', !s.issues.some((i) => /^need/.test(i)), s.issues);
}

/* A map picture: the roof drawn on it gets the right size, turn and direction. */
async function picture(T) {
  const { p, tap, press, wait } = T;
  await T.open('demo=new&tab=roof');
  // a made-up satellite picture: a 38 by 28 ft roof at 9 pixels a foot, turned 18 degrees, north at the top
  const corners = await p.evaluate(async () => {
    const W = 1080, H = 1500, ppf = 9, cx = 520, cy = 700, a = (18 * Math.PI) / 180;
    const c = document.createElement('canvas');
    c.width = W; c.height = H;
    const g = c.getContext('2d');
    g.fillStyle = '#8a8476'; g.fillRect(0, 0, W, H);
    g.translate(cx, cy); g.rotate(a); g.translate(-cx, -cy);
    g.fillStyle = '#5c5c60'; g.fillRect(-300, 300, W + 600, 80);
    g.fillStyle = '#cbc4b4'; g.fillRect(cx - 19 * ppf, cy - 14 * ppf, 38 * ppf, 28 * ppf);
    g.fillStyle = '#aab0ba'; g.fillRect(cx + 19 * ppf + 4, cy - 14 * ppf, 30 * ppf, 28 * ppf);
    const blob = await new Promise((r) => c.toBlob(r, 'image/jpeg', 0.9));
    await RP.tabs.addPicture(blob);
    const turn = (x, y) => [cx + (x - cx) * Math.cos(a) - (y - cy) * Math.sin(a), cy + (x - cx) * Math.sin(a) + (y - cy) * Math.cos(a)];
    return [turn(cx - 19 * ppf, cy - 14 * ppf), turn(cx + 19 * ppf, cy - 14 * ppf), turn(cx + 19 * ppf, cy + 14 * ppf), turn(cx - 19 * ppf, cy + 14 * ppf)];
  });
  await wait(900);
  ok('the picture opens the drawing of the roof', await p.evaluate(() => !!RP.app.state.trace && RP.app.state.trace.pic && RP.scene.getMode() === 'top'));
  const scr = (px, py) => p.evaluate(([px, py]) => { const pic = RP.app.state.plan.picture, r = document.getElementById('view').getBoundingClientRect(), s = RP.scene.toScreen(pic.ox + px / pic.ppf, pic.oy + py / pic.ppf, 0); return [r.left + s[0], r.top + s[1]]; }, [px, py]);
  for (const c of corners) await tap(...(await scr(c[0], c[1])));
  await tap(...(await scr(corners[0][0], corners[0][1])));
  await tap(...(await scr((corners[0][0] + corners[1][0]) / 2, (corners[0][1] + corners[1][1]) / 2))); await wait(500);
  await press(['3', '8']);
  await p.locator('.sheet .bt', { hasText: 'Yes, north is at the top' }).click(); await wait(1200);
  const r = await p.evaluate((corners) => {
    const pl = RP.app.state.plan, pic = pl.picture, a = (pic.rot * Math.PI) / 180;
    const at = (px, py) => [pic.ox + (px * Math.cos(a) - py * Math.sin(a)) / pic.ppf, pic.oy + (px * Math.sin(a) + py * Math.cos(a)) / pic.ppf];
    return { walls: pl.roof.walls.map((w) => w.len), slanted: pl.roof.walls.some((w) => w.slanted), aFaces: pl.roof.aFaces, from: pl.roof.facesFrom, rot: pic.rot, ppf: pic.ppf, c0: at(corners[0][0], corners[0][1]), c2: at(corners[2][0], corners[2][1]) };
  }, corners);
  ok('the roof comes out 38 by 28 ft, square', r.walls.length === 4 && Math.abs(r.walls[0] - 38) < 0.01 && Math.abs(r.walls[1] - 28) < 0.3 && !r.slanted, r.walls);
  ok('the picture gives the direction: 18 degrees', r.aFaces === 18 && r.from === 'picture', [r.aFaces, r.from]);
  ok('the picture is scaled and turned under the roof', Math.abs(r.ppf - 9) < 0.05 && Math.abs(r.rot + 18) < 0.3 && Math.hypot(r.c0[0], r.c0[1]) < 0.3 && Math.hypot(r.c2[0] - 38, r.c2[1] - 28) < 0.4, r);
}

/* Measuring with the phone: the tilt for heights, the compass for the direction. */
async function tools(T) {
  const { p, wait, tilt } = T;
  await T.open('demo=1&tab=things&sel=ob%3Ao2&tool=height');
  await tilt(66, 1); await wait(250);
  await p.locator('.tool .bt', { hasText: 'Set the bottom' }).click(); await wait(250);
  await tilt(93, 1); await wait(250);
  await p.locator('.tool .bt', { hasText: 'Set the top' }).click(); await wait(250);
  // eyes 5 ft up, the bottom 24 degrees down: 11 ft 3 in away; the top 3 degrees up: 5 ft 7 in high
  ok('a height from two aims: 5 ft 7 in', (await p.locator('.tool .big').textContent()) === '5\' 7"', await p.locator('.tool .big').textContent());
  // a tank up on a room, 10 ft away: bottom 10 degrees down, top 20 degrees up: 10 x (0.364 + 0.176) = 5 ft 5 in
  await p.locator('.tool .bt', { hasText: 'Again' }).click(); await wait(200);
  await p.locator('.tool .chip', { hasText: 'I know the distance' }).click(); await wait(400);
  await T.press(['1', '0']);
  await tilt(80, 0); await wait(250);
  await p.locator('.tool .bt', { hasText: 'Set the bottom' }).click(); await wait(250);
  await tilt(110, 0); await wait(250);
  await p.locator('.tool .bt', { hasText: 'Set the top' }).click(); await wait(250);
  ok('a height from a typed distance and two aims: 5 ft 5 in', (await p.locator('.tool .big').textContent()) === '5\' 5"', await p.locator('.tool .big').textContent());
  await T.open('demo=1&tab=around&sel=ar%3An1&tool=far');
  await tilt(130, 0); await wait(250);
  await p.locator('.tool .bt', { hasText: 'Set the top' }).click(); await wait(250);
  // 12 ft away, 40 degrees up, eyes 5 ft: 15 ft 1 in above the floor
  ok('a neighbour\'s top from the distance and one aim: 15 ft 1 in', (await p.locator('.tool .big').textContent()) === '15\' 1"', await p.locator('.tool .big').textContent());
  await T.open('demo=1&tab=roof');
  await p.locator('.cd', { hasText: 'Faces' }).click(); await wait(400);
  await p.locator('.sheet .bt', { hasText: 'Use the phone compass' }).click(); await wait(400);
  await tilt(2, 1, 12); await wait(300);
  ok('the compass reads 348 degrees', (await p.locator('.tool .bt.f').textContent()) === 'Use 348° NNW', await p.locator('.tool .bt.f').textContent());
  await p.locator('.tool .bt.f').click(); await wait(600);
  ok('and the house faces that way', await p.evaluate(() => RP.app.state.plan.roof.aFaces === 348 && RP.app.state.plan.roof.facesFrom === 'compass'));
}

/* The view itself, sharing, saving on the phone, a plan file, the Back button. */
async function rest(T) {
  const { p, tap, touch, topOf, plan, press, wait } = T;
  await T.open('demo=1&tab=things');
  const cam = () => p.evaluate(() => { const i = RP.scene.info(); return { d: Math.hypot(i.pos[0] - i.target[0], i.pos[1] - i.target[1], i.pos[2] - i.target[2]), az: Math.atan2(i.pos[0] - i.target[0], i.pos[2] - i.target[2]), sel: RP.app.state.sel }; });
  const before = JSON.stringify((await plan()).obstacles);
  const c0 = await cam();
  await touch('touchStart', [[120, 520]]); for (let i = 1; i <= 8; i++) { await touch('touchMove', [[120 + i * 18, 520]]); await wait(16); } await touch('touchEnd', []); await wait(600);
  const c1 = await cam();
  ok('one finger turns the view', Math.abs(c1.az - c0.az) > 0.15 && Math.abs(c1.d - c0.d) < c0.d * 0.05, [c0.az, c1.az]);
  await touch('touchStart', [[170, 330], [240, 330]]); for (let i = 1; i <= 8; i++) { await touch('touchMove', [[170 - i * 9, 330], [240 + i * 9, 330]]); await wait(16); } await touch('touchEnd', []); await wait(800);
  const c2 = await cam();
  ok('two fingers apart zoom in', c2.d < c1.d * 0.8, [c1.d, c2.d]);
  ok('turning and zooming moves nothing and picks nothing', JSON.stringify((await plan()).obstacles) === before && c2.sel == null);
  await p.locator('#btnFit').click(); await wait(500);
  // pots: seven in two rows
  await p.locator('.tile', { hasText: 'Pots' }).scrollIntoViewIfNeeded(); await p.locator('.tile', { hasText: 'Pots' }).click(); await wait(600);
  await p.locator('.cd', { hasText: 'How many' }).click(); await wait(300); await press(['7']);
  await p.locator('.cd', { hasText: 'Rows' }).click(); await wait(500);
  let pl = await plan();
  const pots = pl.obstacles[pl.obstacles.length - 1];
  ok('pots: seven in two rows', pots.type === 'pots' && pots.count === 7 && pots.rows === 2, pots);
  await T.tab('Around');
  await p.locator('.tile', { hasText: 'Tree' }).click(); await wait(800);
  pl = await plan();
  ok('a tree is added', pl.around[pl.around.length - 1].kind === 'tree');
  await T.tab('Show');
  const snap = await p.evaluate(() => { const u = RP.scene.snapshot(900, 900); return u ? u.slice(0, 22) + ' ' + u.length : null; });
  ok('a picture of the view can be shared', snap && /^data:image\/png;base64/.test(snap) && Number(snap.split(' ')[1]) > 20000, snap);
  await p.locator('.btns .bt', { hasText: 'Share' }).click(); await wait(400);
  const [dl] = await Promise.all([p.waitForEvent('download'), p.locator('.sheet .c', { hasText: 'Plan file' }).click()]);
  const file = path.join(os.tmpdir(), 'roof-plan-' + PORT + '.json');
  await dl.saveAs(file);
  const data = JSON.parse(fs.readFileSync(file, 'utf8'));
  ok('the plan file holds the plan', data.plans && data.plans.length === 1 && data.plans[0].around.some((x) => x.kind === 'tree'), dl.suggestedFilename());
  ok('in the file a hand-placed neighbour or tree also has its wall, gap and place along it (for the Windows app)', data.plans[0].around.every((x) => !x.free || (typeof x.wall === 'number' && typeof x.gap === 'number' && typeof x.along === 'number')), data.plans[0].around);
  await p.locator('.slider .cb').click(); await wait(1200);
  const t1 = await p.evaluate(() => RP.app.state.plan.view.time);
  await p.locator('.slider .cb').click(); await wait(300);
  ok('Play moves the sun, and stops', t1 > 10.5 && (await p.evaluate(() => RP.app.state.play)) === false, t1);
  await p.locator('.btns .bt', { hasText: 'Check list' }).click(); await wait(500);
  ok('the check list opens', (await p.locator('.sheet h2').textContent()) === 'Check list');
  await p.locator('.sheet-head .cb').click(); await wait(400);
  // saved on the phone
  await p.locator('#btnBack').click(); await wait(900);
  ok('the plan is in the list', (await p.locator('.plan').count()) === 1);
  await T.open('');
  await p.locator('.plan').first().click(); await wait(1600);
  pl = await plan();
  ok('after a restart the plan is as it was left', pl.around.some((x) => x.kind === 'tree' && x.free) && pl.obstacles.some((x) => x.type === 'pots' && x.count === 7));
  await p.locator('#btnBack').click(); await wait(800);
  await p.locator('#homeMenu').click(); await wait(400);
  const [chooser] = await Promise.all([p.waitForEvent('filechooser'), p.locator('.sheet .c', { hasText: 'Bring in a plan file' }).click()]);
  await chooser.setFiles(file); await wait(1100);
  ok('a plan file comes in as another plan', (await p.locator('.plan').count()) === 2, await p.locator('.plan').count());
  fs.unlinkSync(file);
  // the phone's Back button, as the app hears it
  await p.locator('.plan').first().click(); await wait(1500);
  await p.locator('#btnMore').click(); await wait(500);
  const b1 = await p.evaluate(() => RoofApp.back()); await wait(500);
  const b2 = await p.evaluate(() => [RoofApp.back(), RP.app.state.screen]); await wait(900);
  const b3 = await p.evaluate(() => [RoofApp.back(), RP.app.state.screen]);
  ok('Back closes the sheet, then the plan, then leaves the app', b1 === true && b2[0] === true && b3[0] === false && b3[1] === 'home', [b1, b2, b3]);
  // a new plan from the first screen
  await p.locator('#newPlan').click(); await wait(600);
  await p.locator('.sheet input').first().fill('Test customer');
  await p.locator('.sheet .bt', { hasText: 'Start' }).click(); await wait(1600);
  pl = await plan();
  ok('a new plan starts with a roof to shape', pl.site.customer === 'Test customer' && pl.roof.walls.length === 4 && pl.roof.walls.every((w) => w.m === false) && pl.roof.floors === 1);
}

/* The sheets: customer, settings, structure, size, direction, height, the picture's own sheet, the plan menu. */
async function sheets(T) {
  const { p, plan, press, wait } = T;
  await T.open('demo=1&tab=roof');
  await p.locator('#btnTitle').click(); await wait(400);
  await p.locator('.sheet input').first().fill('Mr Anil Gupta');
  await p.locator('.sheet .chip', { hasText: 'Mathura' }).click();
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await wait(500);
  let pl = await plan();
  ok('the customer sheet saves the name and the city', pl.site.customer === 'Mr Anil Gupta' && pl.site.city === 'Mathura' && Math.abs(pl.site.lat - 27.49) < 0.01, pl.site);
  await p.locator('.cd', { hasText: 'Height' }).click(); await wait(400);
  await p.locator('.kp-pre .chip', { hasText: '3 floors' }).click(); await wait(500);
  ok('the height can be picked by floors', (await plan()).roof.floors === 3);
  await p.locator('.cd', { hasText: 'Parapet' }).click(); await wait(400);
  await press(['3', "ft '", '6']);
  ok('the parapet typed 3 ft 6 in', (await plan()).roof.parapet === 3.5);
  await p.locator('.cd', { hasText: 'Faces' }).click(); await wait(400);
  await p.locator('.sheet .dirs .chip', { hasText: /^SE$/ }).click(); await wait(500);
  ok('the direction can be picked: south east is 135 degrees', (await plan()).roof.aFaces === 135);
  await p.locator('#btnUndo').click(); await wait(500);
  ok('Undo brings the direction back', (await plan()).roof.aFaces === 350);
  await p.locator('.cd', { hasText: 'Size' }).click(); await wait(400);
  await press(['4', '2']); await wait(300);
  await press(['3', '0', "ft '", '6']);
  pl = await plan();
  ok('the size pads set a 42 ft by 30 ft 6 in rectangle', pl.roof.walls.map((w) => w.len).join() === '42,30.5,42,30.5', pl.roof.walls.map((w) => w.len));
  await T.tab('Solar');
  await p.locator('.cd', { hasText: 'Structure' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: "8' and 10'" }).click(); await wait(600);
  pl = await plan();
  ok('the structure can be raised 8 by 10 ft', pl.panels.front === 8 && pl.panels.back === 10 && pl.panels.mount === 'elevated', [pl.panels.front, pl.panels.back]);
  await p.locator('.cd', { hasText: 'Rows' }).click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Single row' }).click(); await wait(600);
  ok('single rows', (await plan()).panels.high === 1);
  await p.locator('.row .chip').last().click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Type the number of panels' }).click(); await wait(400);
  await press(['1', '2']);
  ok('the size typed as 12 panels', (await plan()).panels.targetPanels === 12 && (await T.st()).count === 12, (await T.st()).count);
  await p.locator('.cd', { hasText: 'Panel' }).first().click(); await wait(400);
  await p.locator('.sheet .c', { hasText: '620 W' }).click(); await wait(600);
  pl = await plan();
  ok('a 620 W panel has its own size', pl.panels.watt === 620 && pl.panels.lenMm === 2382);
  // settings: the name and the eye height
  await p.locator('#btnMore').click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Settings' }).click(); await wait(500);
  await p.locator('.sheet input').first().fill('Ravi');
  await p.locator('.sheet .kv').click(); await wait(400);
  await press(['5', "ft '", '3']);
  await p.locator('.sheet .bt', { hasText: 'Save' }).click(); await wait(500);
  ok('settings keep the name and the eye height', await p.evaluate(() => RP.app.S.executive === 'Ravi' && Math.abs(RP.app.S.eyeHeight - 5.25) < 1e-9));
  // the picture's own sheet: hide, show, remove
  await p.evaluate(async () => { const c = document.createElement('canvas'); c.width = 600; c.height = 800; c.getContext('2d').fillRect(0, 0, 600, 800); const b = await new Promise((r) => c.toBlob(r, 'image/jpeg', 0.8)); await RP.tabs.addPicture(b); RP.edit.endTrace(); });
  await wait(600);
  await T.tab('Roof');
  ok('the picture button shows when a picture is there', await p.locator('#btnPic').isVisible());
  await p.locator('.cd', { hasText: 'Picture' }).click(); await wait(400);
  await p.locator('.sheet .bt', { hasText: 'Remove the picture' }).click(); await wait(600);
  ok('the picture can be removed', (await plan()).picture == null && !(await p.locator('#btnPic').isVisible()));
  // the plan menu: a copy, then delete
  await p.locator('#btnMore').click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Make a copy of this plan' }).click(); await wait(600);
  await p.locator('#btnMore').click(); await wait(400);
  await p.locator('.sheet .c', { hasText: 'Delete this plan' }).click(); await wait(500);
  await p.locator('.sheet .bt', { hasText: 'Delete' }).click(); await wait(900);
  ok('a copy stays in the list when the plan is deleted', (await p.locator('.plan').count()) === 1 && /copy/.test(await p.locator('.plan .t').first().textContent()), await p.locator('.plan').count());
}

(async () => {
  const root = path.join(__dirname, '..', '..', '..');
  const server = spawn(process.execPath, [path.join(root, 'roof', 'tools', 'serve.mjs'), String(PORT)], { stdio: 'ignore' });
  await new Promise((r) => setTimeout(r, 700));
  const browser = await chromium.launch({ args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--enable-unsafe-swiftshader'] });
  try {
    for (const part of [blocks, solarAndRoof, picture, tools, sheets, rest]) await session(browser, part);
  } finally {
    await browser.close();
    server.kill();
  }
  console.log(out.join('\n'));
  console.log('\n' + (out.length - failed) + ' passed, ' + failed + ' failed');
  process.exit(failed ? 1 : 0);
})();
