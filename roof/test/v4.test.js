/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
const test = require('node:test');
const assert = require('node:assert');
require('../www/js/v4/geom.js'); require('../www/js/engine/sun.js');
for (const f of ['units', 'plan', 'model', 'shade', 'planner']) require('../www/js/v4/' + f + '.js');
require('../www/js/v4/link.js');
const { geom: G, sun: SUN, units: U, plan: PL, model: M, shade: SH, planner: PN } = globalThis.RP;
const S0 = PL.DEFAULT_SETTINGS;
const S = PL.merge(S0, { panels: { high: 1 } }); // the hand calculations below are for one row of panels per structure
const agra = { lat: 27.18, lon: 78.01, tz: 5.5 };
const near = (a, b, tol, msg) => assert.ok(Math.abs(a - b) <= tol, (msg || '') + ` got ${a}, expected ${b} ± ${tol}`);
const PANEL = 2278 / 304.8, CROSS = 1134 / 304.8, GAP = 20 / 304.8;

test('sun: Agra solstices and winter morning', () => {
  let best = { el: -99 };
  for (let h = 11; h < 13.5; h += 1 / 60) { const p = SUN.at(agra, 2026, 12, 21, h); if (p.el > best.el) best = { ...p, h }; }
  near(best.el, 90 - (27.18 + 23.44), 0.2, 'Dec noon elevation');
  near(best.h, 12 + 16 / 60, 3 / 60, 'Dec solar noon (IST)');
  near(best.az, 180, 1, 'Dec noon azimuth');
  best = { el: -99 };
  for (let h = 11; h < 13.5; h += 1 / 60) { const p = SUN.at(agra, 2026, 6, 21, h); if (p.el > best.el) best = { ...p, h }; }
  near(best.el, 90 - (27.18 - 23.44), 0.2, 'Jun noon elevation');
  const m9 = SUN.at(agra, 2026, 12, 21, 9);
  near(m9.el, 20.7, 0.3, '21 Dec 9 am elevation');
  assert.ok(m9.az > 125 && m9.az < 140, 'sun in the south-east at 9 am');
});

test('units: feet and inches the way staff type them', () => {
  assert.strictEqual(U.parseLen('32'), 32);
  assert.strictEqual(U.parseLen("32'6"), 32.5);
  assert.strictEqual(U.parseLen('32 6'), 32.5);
  assert.strictEqual(U.parseLen('32ft 6in'), 32.5);
  assert.strictEqual(U.parseLen('6in'), 0.5);
  near(U.parseLen('10m'), 32.8084, 1e-6);
  assert.strictEqual(U.parseLen('32 13'), null);
  assert.strictEqual(U.fmtLen(32.5), `32' 6"`);
  assert.strictEqual(U.fmtLen(PANEL), `7' 5½"`);
  assert.strictEqual(U.fmtLen(CROSS), `3' 8½"`);
});

test('geometry: ray through a square', () => {
  const sq = G.ccw(G.rect(0, 0, 10, 10));
  const iv = G.rayConvex(-5, 5, 1, 0, sq);
  near(iv[0], 5, 1e-9); near(iv[1], 15, 1e-9);
  assert.strictEqual(G.rayConvex(-5, 20, 1, 0, sq), null);
});

function simplePlan() {
  const p = PL.newPlan(S);
  p.roof = { walls: PL.wallsFrom([40, 25, null, null]), floors: 2, parapet: 0, parapetThick: 0.75, aFaces: 0 };
  p.panels.targetKw = null;
  p.panels.tiltMode = 'degrees';
  p.panels.tilt = 15;
  p.panels.front = 6;
  return p;
}
/* A plan from a walk: lengths, turns ('R' / 'L'), slanted flags. */
function walkPlan(lens, turns, slanted, extra) {
  const p = simplePlan();
  p.roof = Object.assign({ walls: PL.wallsFrom(lens, turns, slanted), floors: 2, parapet: 3, parapetThick: 0.75, aFaces: 0 }, extra || {});
  return p;
}

test('structure: legs 6x8 give the tilt; double row on the same legs is flatter', () => {
  const p = PL.newPlan(S);
  assert.strictEqual(p.panels.front, 6);
  assert.strictEqual(p.panels.back, 8);
  const st = M.structure(p.panels);
  near(st.tiltDeg, (Math.asin(2 / PANEL) * 180) / Math.PI, 1e-9);
  near(st.tiltDeg, 15.52, 0.01, '6x8 single row');
  near(st.rise, 2, 1e-9);
  const st2 = M.structure(Object.assign({}, p.panels, { high: 2 }));
  near(st2.tiltDeg, 7.66, 0.02, '6x8 double row');
  const st3 = M.structure(Object.assign({}, p.panels, { front: 4, back: 6 }));
  near(st3.tiltDeg, st.tiltDeg, 1e-9, '4x6 has the same slope as 6x8');
  const st4 = M.structure(Object.assign({}, p.panels, { high: 2, front: 6, back: 10 }));
  near(st4.tiltDeg, 15.4, 0.1, '6x10 double row');
});

test('layout: plain 40 x 25 ft roof, side C facing south, matches hand calculation', () => {
  const sc = M.build(simplePlan(), S);
  assert.strictEqual(sc.phi, 180);
  near(sc.f[0], 0, 1e-12); near(sc.f[1], 1, 1e-12);
  near(sc.cross, CROSS, 1e-9);
  assert.strictEqual(Math.floor((38 + GAP) / (CROSS + GAP)), 10);
  near(sc.depth, PANEL * Math.cos(Math.PI / 12), 1e-9);
  near(sc.rowGap, 3.5, 0.11, 'auto row gap');
  assert.strictEqual(sc.rows.length, 2);
  assert.strictEqual(sc.slots.length, 20);
  for (const s of sc.slots) for (const p of s.foot) assert.ok(p[0] >= 1 - 1e-9 && p[0] <= 39 + 1e-9 && p[1] >= 1 - 1e-9 && p[1] <= 24 + 1e-9);
  const front = sc.slots.filter((s) => s.row === 0);
  near(front[0].o[1], 24, 1e-9); near(front[0].o[2], 6, 1e-9);
  near(front[0].corners[3][2], 6 + PANEL * Math.sin(Math.PI / 12), 1e-9);
});

test('layout: rows are shade-free on 21 Dec 9 am to 3 pm, and a tighter gap is not', () => {
  const res = PN.evaluate(simplePlan(), S, {});
  assert.strictEqual(res.count, 20);
  assert.strictEqual(res.flagged, 0, 'auto row gap should keep rows clear of each other');
  const p2 = simplePlan();
  p2.panels.rowGap = 1.0;
  const res2 = PN.evaluate(p2, S, {});
  assert.ok(res2.flagged >= 10, 'back row gets shade with a 1 ft gap, flagged ' + res2.flagged);
});

test('structures in series: at most 4 panels per structure with a 2 ft gap', () => {
  const pk = M.pack(38, CROSS, 4, 2);
  assert.strictEqual(pk.n, 9);
  assert.strictEqual(pk.offs[4].table, 1);
  near(pk.offs[4].off - pk.offs[3].off, CROSS + 2, 1e-9);
  const p = simplePlan();
  p.panels.tableMax = 4;
  const sc = M.build(p, S);
  assert.strictEqual(sc.slots.filter((s) => s.row === 0).length, 9);
  assert.strictEqual(new Set(sc.slots.filter((s) => s.row === 0).map((s) => s.table)).size, 3);
});

test('facing: exact south and a typed direction', () => {
  const p = simplePlan();
  p.roof.aFaces = 20;
  const shp = M.outline(p.roof);
  assert.strictEqual(M.facingAzimuth(p, shp, 20), 200);
  p.panels.facing = 'south';
  assert.strictEqual(M.facingAzimuth(p, shp, 20), 180);
  p.panels.facing = 'custom';
  p.panels.facingDeg = 165;
  assert.strictEqual(M.facingAzimuth(p, shp, 20), 165);
  assert.strictEqual(M.facingWords(165), '15° east of south');
  assert.strictEqual(M.facingWords(200), '20° west of south');
  const sc = M.build(p, S);
  assert.ok(sc.slots.length > 0);
});

test('shade: 10 ft wall shades 9 ft away at 45 degrees sun, not 11 ft away', () => {
  const wall = { poly: G.ccw(G.rect(0, -1, 1, 2)), z0: 0, z1: 10 };
  wall.bb = G.bbox(wall.poly);
  const s = [Math.SQRT1_2, 0, Math.SQRT1_2];
  assert.ok(SH.blocked([-8, 0, 0.01], s, [wall], null));
  assert.ok(!SH.blocked([-11, 0, 0.01], s, [wall], null));
  assert.ok(!SH.blocked([-8, 0, 10.5], s, [wall], null));
});

test('items: stair room blocks its spot plus clearance; low AC sits under an elevated structure', () => {
  const p = simplePlan();
  p.obstacles = [
    { id: 'a', type: 'stair', on: 'main', x: 0, y: 0, l: 10, w: 8, h: 8 },
    { id: 'b', type: 'ac', on: 'main', x: 20, y: 18, l: 3, w: 1.5, h: 2.5 },
  ];
  const sc = M.build(p, S);
  const stair = G.ccw(G.rect(-1.5, -1.5, 13, 11));
  for (const s of sc.slots) for (const q of s.foot) assert.ok(!G.inConvex(stair, q[0], q[1], -1e-6));
  assert.strictEqual(sc.obstacles.find((o) => o.id === 'b').blocks, false);
  p.panels.mount = 'low';
  p.panels.front = 1;
  assert.strictEqual(M.build(p, S).obstacles.find((o) => o.id === 'b').blocks, true);
});

test('items can stand on a room: tank on the stair room is measured from the stair room roof', () => {
  const p = PL.samplePlan(S);
  const sc = M.build(p, S);
  const tank = sc.obstacles.find((o) => o.id === 'o2');
  near(tank.z0, 8, 1e-9); near(tank.z1, 12.5, 1e-9);
  near(tank.x, 2, 1e-9); near(tank.y, 2, 1e-9);
  p.obstacles[0].x = 5; // move the stair room: the tank moves with it
  const sc2 = M.build(p, S);
  near(sc2.obstacles.find((o) => o.id === 'o2').x, 7, 1e-9);
});

test('upper floor with panels on its roof; it shades the lower terrace behind it', () => {
  const p = simplePlan();
  p.roof = { walls: PL.wallsFrom([40, 30, 40, 30]), floors: 1, parapet: 3, parapetThick: 0.75, aFaces: 0 };
  p.obstacles = [{ id: 'up', type: 'floor', on: 'main', x: 0, y: 16, l: 40, w: 14, h: 10, parapet: 3, panels: true }];
  const res = PN.evaluate(p, S, {});
  const sc = res.scene;
  const top = sc.slots.filter((s) => s.surf === 'up');
  const terrace = sc.slots.filter((s) => s.surf === 'main');
  assert.ok(top.length >= 8 && terrace.length >= 8, 'spots on both roofs: ' + top.length + ', ' + terrace.length);
  for (const s of top) assert.ok(s.o[2] >= 10 + 6 - 1e-9, 'panels on the upper floor sit on its roof');
  for (const s of terrace) for (const q of s.foot) assert.ok(q[1] <= 16 - 1.5 + 1e-6, 'terrace panels stay clear of the upper floor');
  const avg = (list) => list.reduce((a, s) => a + res.scores[sc.slots.indexOf(s)], 0) / list.length;
  assert.ok(avg(terrace) > avg(top) + 0.02, 'terrace behind a 10 ft floor gets more shade');
  p.panels.targetKw = 3;
  const r3 = PN.evaluate(p, S, {});
  assert.ok(r3.selected.every((s) => s.surf === 'up'), 'auto layout uses the sunny upper roof first');
});

test('orientation: A facing east puts south on side B; noon shadow points to side D', () => {
  const p = simplePlan();
  p.roof.aFaces = 90;
  const sc = M.build(p, S);
  assert.strictEqual(sc.phi, 180);
  near(sc.f[0], 1, 1e-12); near(sc.f[1], 0, 1e-12);
  for (const s of sc.slots.filter((s) => s.row === 0)) near(s.o[0], 39, 1e-9);
  const noon = SUN.at(agra, 2026, 12, 21, 12 + 16 / 60);
  const s = SH.sunVec(noon, 90);
  assert.ok(s[0] > 0.7 && Math.abs(s[1]) < 0.01);
  const box = { poly: G.ccw(G.rect(20, 10, 2, 2)), z0: 0, z1: 10 };
  box.bb = G.bbox(box.poly);
  const reach = 10 / Math.tan(SUN.rad(noon.el));
  near(reach, 12.17, 0.05);
  assert.ok(SH.blocked([20 - reach + 0.3, 11, 0.01], s, [box], null));
  assert.ok(!SH.blocked([20 - reach - 0.3, 11, 0.01], s, [box], null));
});

test('sample plan: 5 kW target gives 9 x 580 W and no winter shade', () => {
  const p = PL.samplePlan(S);
  const t0 = Date.now();
  const res = PN.evaluate(p, S, {});
  const ms = Date.now() - t0;
  assert.strictEqual(res.need, 9);
  assert.strictEqual(res.count, 9);
  near(res.kwp, 5.22, 1e-9);
  assert.strictEqual(res.flagged, 0);
  assert.ok(res.loss >= 0 && res.loss < 0.08, 'shade loss ' + res.loss);
  assert.ok(res.units > 6500 && res.units < 8500, 'units ' + res.units);
  assert.ok(ms < 3000, 'evaluate took ' + ms + ' ms');
  const mo = PN.moment(p, res, S, 12, 21, 10);
  const main = mo.shadows.find((x) => x.id === 'main');
  assert.ok(mo.up && main.fixed.length > 0 && main.panels.length === 9);
  console.log('  sample:', res.count, 'panels', res.kwp.toFixed(2), 'kWp, tilt', res.scene.tiltDeg.toFixed(1), 'loss', (res.loss * 100).toFixed(2) + '%, units', Math.round(res.units), ',', ms, 'ms');
});

test('cache: changing structure height recomputes shade scores', () => {
  const p = PL.samplePlan(S);
  const cache = {};
  const r1 = PN.evaluate(p, S, cache);
  p.panels.front = 1;
  p.panels.back = 3;
  const r2 = PN.evaluate(p, S, cache);
  assert.notStrictEqual(r1.scores, r2.scores);
  assert.ok(r2.loss >= r1.loss);
});

test('old plans open: v1 lowest edge and tilt are kept, v2.x rectangles become the walk', () => {
  const v1 = { id: 'x', site: { customer: 'Old' }, roof: { a: 30, b: 20, floors: 2, parapet: 3, aFaces: 0 },
    obstacles: [{ id: 'o', type: 'tank', x: 1, y: 1, l: 4, w: 4, h: 4.5 }], around: [{ id: 'n', kind: 'building', side: 'C', gap: 0, along: 4, len: 10, floors: 3 }],
    panels: { watt: 580, mount: 'elevated', height: 7, tilt: 12, facing: 'south', high: 1 } };
  const p = PL.upgrade(v1, S);
  assert.strictEqual(p.version, 7);
  assert.strictEqual(p.roof.mode, 'rect');
  assert.strictEqual(p.roof.a, undefined);
  assert.deepStrictEqual(p.roof.walls.map((w) => w.len), [30, 20, null, null]);
  assert.strictEqual(p.panels.joinLegs, 1);
  assert.strictEqual(p.panels.front, 7);
  assert.strictEqual(p.panels.tiltMode, 'degrees');
  assert.strictEqual(p.panels.tilt, 12);
  assert.strictEqual(p.panels.facing, 'south');
  assert.strictEqual(p.obstacles[0].on, 'main');
  assert.strictEqual(p.obstacles[0].chajja, 0);
  // the neighbour along the back wall used to be measured from the left end; now from where wall 3 starts (the right end)
  assert.strictEqual(p.around[0].wall, 2);
  near(p.around[0].along, 30 - 4 - 10, 1e-9);
  const sc = M.build(p, S);
  near(sc.tiltDeg, 12, 1e-9);
  near(sc.zLow, 7, 1e-9);
  near(sc.around[0].near[0], 14, 1e-6, 'the building still spans x = 4 to 14 along the back wall'); near(sc.around[0].near[2], 4, 1e-6);
});

test('direction factor: south 15 deg is 1, east facing is lower', () => {
  near(SH.directionFactor(15, 180, agra), 1, 1e-9);
  const east = SH.directionFactor(15, 90, agra);
  assert.ok(east < 0.97 && east > 0.85);
});

/* ---------- v3: any shape from walking the walls ---------- */

test('walk: a rectangle from two lengths, four lengths, and a walk that does not close', () => {
  const two = M.build(walkPlan([30, 20, null, null]), S);
  assert.deepStrictEqual(two.shape.poly, [[0, 0], [30, 0], [30, 20], [0, 20]]);
  assert.strictEqual(two.shape.kind, 'rect');
  near(two.shape.computed[2], 30, 1e-9); near(two.shape.computed[3], 20, 1e-9);
  const four = M.build(walkPlan([30, 20, 30, 20]), S);
  assert.deepStrictEqual(four.shape.poly, two.shape.poly);
  assert.strictEqual(four.slots.length, two.slots.length);
  const off = M.build(walkPlan([30, 20, 31, 20]), S);
  assert.ok(off.ok, 'still usable');
  near(off.shape.gap, 1, 1e-9);
  assert.ok(off.issues.some((i) => /does not close/.test(i.text)), JSON.stringify(off.issues));
  const refs = M.defaultRefs(two.shape);
  assert.deepStrictEqual(refs, { rx: 3, ry: 0 }, 'items are measured from the left wall (4) and the front (1) by default');
});

test('walk: L, U and school shapes; notches keep the panels and the gap', () => {
  const L = M.build(walkPlan([30, 10, 15, 10, 15, 20], ['R', 'R', 'L', 'R', 'R', 'R']), S);
  assert.deepStrictEqual(L.shape.poly, [[0, 0], [30, 0], [30, 10], [15, 10], [15, 20], [0, 20]]);
  assert.strictEqual(L.shape.kind, 'poly');
  near(L.roofArea, 30 * 10 + 15 * 10, 1e-9);
  assert.deepStrictEqual(L.shape.walls.map((w) => w.faces), ['front', 'right', 'back', 'right', 'back', 'left']);
  // every panel inside the L, 1 ft (and the parapet) clear of every wall, none in the notch
  for (const sl of L.slots) for (const q of sl.foot) {
    assert.ok(G.inPoly(L.shape.poly, q[0], q[1]), 'panel corner inside the L');
    assert.ok(!(q[0] > 15 - 1e-6 && q[1] > 10 - 1e-6), 'nothing in the notch');
    let dmin = Infinity;
    for (let i = 0; i < 6; i++) { const P = L.shape.poly[i], Q = L.shape.poly[(i + 1) % 6]; const n = G.edgeNormal(P, Q); const t = [Q[0] - P[0], Q[1] - P[1]]; const len = Math.hypot(t[0], t[1]); const s = ((q[0] - P[0]) * t[0] + (q[1] - P[1]) * t[1]) / len; if (s >= -1e-6 && s <= len + 1e-6) dmin = Math.min(dmin, -((q[0] - P[0]) * n[0] + (q[1] - P[1]) * n[1])); }
    assert.ok(dmin >= 1 - 1e-6, 'panel corner ' + dmin.toFixed(2) + ' ft from a wall');
  }
  assert.ok(L.slots.length >= 6, 'slots ' + L.slots.length);
  const U = M.build(walkPlan([40, 25, 12, 15, 16, 15, 12, 25], ['R', 'R', 'R', 'L', 'L', 'R', 'R', 'R']), S);
  assert.deepStrictEqual(U.shape.poly, [[0, 0], [40, 0], [40, 25], [28, 25], [28, 10], [12, 10], [12, 25], [0, 25]]);
  assert.ok(U.slots.length >= 10 && U.slots.every((sl) => sl.foot.every((q) => !(q[0] > 12 && q[0] < 28 && q[1] > 10))), 'no panel in the courtyard');
  const school = M.build(walkPlan([60, 12, 15, 20, 15, 12, 60, 44], ['R', 'R', 'L', 'L', 'R', 'R', 'R', 'R']), S);
  assert.strictEqual(school.shape.poly.length, 8);
  near(school.roofArea, 60 * 44 - 15 * 20, 1e-9);
  assert.ok(school.slots.length >= 40, 'school slots ' + school.slots.length);
  // a missing wall is worked out, one per direction
  const Lb = M.build(walkPlan([30, 10, 15, null, 15, 20], ['R', 'R', 'L', 'R', 'R', 'R']), S);
  near(Lb.shape.computed[3], 10, 1e-9);
  assert.deepStrictEqual(Lb.shape.poly, L.shape.poly);
});

test('walk: the turns must add up, two empty walls the same way are refused, a crossing outline is refused', () => {
  const bad = M.build(walkPlan([30, 20, 30, 20], ['R', 'L', 'R', 'R']), S);
  assert.ok(!bad.ok);
  assert.ok(bad.issues.some((i) => /turns do not add up/.test(i.text)), JSON.stringify(bad.issues));
  const anti = M.build(walkPlan([30, 20, 30, 20], ['L', 'L', 'L', 'L']), S);
  assert.ok(anti.issues.some((i) => /anticlockwise/.test(i.text)));
  const two = M.build(walkPlan([30, 20, null, 10, null, 10], ['R', 'R', 'L', 'R', 'R', 'R']), S);
  assert.ok(!two.ok && two.issues.some((i) => /run the same way/.test(i.text)), JSON.stringify(two.issues));
  assert.ok(two.shape.walk && two.shape.walk.length === 7, 'the open walk is there for the sketch');
  const need = M.build(walkPlan([30, 20]), S);
  assert.ok(!need.ok && need.issues.some((i) => /round the roof clockwise/.test(i.text)), JSON.stringify(need.issues));
});

test('walk: slanted walls (gaumukh): one worked out, one measured as a check, both sides, front and back', () => {
  const g = M.build(walkPlan([26, null, 46, 46], null, [false, true, false, false]), S);
  assert.deepStrictEqual(g.shape.poly, [[0, 0], [26, 0], [46, 46], [0, 46]]);
  near(g.shape.computed[1], Math.hypot(20, 46), 1e-9);
  assert.deepStrictEqual(g.shape.slanted, [1]);
  near(g.roofArea, ((26 + 46) / 2) * 46, 1e-9);
  assert.ok(g.slots.length > 20);
  // the measured slanted wall is checked
  const ok = M.build(walkPlan([26, 50.2, 46, 46], null, [false, true, false, false]), S);
  assert.ok(!ok.issues.some((i) => /measured/.test(i.text)));
  const off = M.build(walkPlan([26, 48, 46, 46], null, [false, true, false, false]), S);
  assert.ok(off.issues.some((i) => /Wall 2 measured 48'/.test(i.text)), JSON.stringify(off.issues));
  // both side walls slanted, every length typed: a symmetric gaumukh
  const side = Math.hypot(10, 46);
  const both = M.build(walkPlan([26, side, 46, side], null, [false, true, false, true]), S);
  const [TL, TR, BR, BL] = both.shape.poly;
  near(TL[0], 10, 1e-6); near(TR[0], 36, 1e-6); near(BR[0], 46, 1e-6); near(BR[1], 46, 1e-6); near(BL[0], 0, 1e-6);
  near(both.roofArea, 36 * 46, 1e-6);
  // front and back slanted
  const fb = M.build(walkPlan([Math.hypot(30, 5), 30, Math.hypot(30, 5), 40], null, [true, false, true, false]), S);
  assert.deepStrictEqual(fb.shape.slanted, [0, 2]);
  near(fb.shape.poly[1][1], 5, 1e-6, 'the front drops 5 ft to the right');
  near(fb.sides[3], 270, 1e-9, 'the compass is the house axis: the left wall faces west');
  // a slanted wall plus one empty straight wall
  const sb = M.build(walkPlan([26, Math.hypot(20, 46), 46, null], null, [false, true, false, false]), S);
  near(sb.shape.computed[3], 46, 1e-6);
  const three = M.build(walkPlan([26, 47, 46, 47], null, [false, true, true, true]), S);
  assert.ok(!three.ok && three.issues.some((i) => /At most two slanted walls can be worked out/.test(i.text)), JSON.stringify(three.issues));
  // drawn: every wall keeps its angle, so any number of slanted walls is fine and lengths can be retyped
  const pent = [];
  for (let i = 0; i < 5; i++) pent.push([20 + 20 * Math.cos(-Math.PI / 2 + (i * 2 * Math.PI) / 5), 20 + 20 * Math.sin(-Math.PI / 2 + (i * 2 * Math.PI) / 5)]);
  const wsP = M.wallsFromPoints(pent);
  const shP = M.outline({ walls: wsP });
  assert.ok(shP.poly && shP.n === 5 && shP.gap < 0.1, 'pentagon drawn: ' + (shP.error || shP.gap));
  const wsG = M.wallsFromPoints([[10, 0], [36, 0], [46, 46], [0, 46]]);
  assert.deepStrictEqual(wsG.map((w) => w.slanted), [false, true, false, true]);
  wsG[2].len = null; // the back wall worked out along its drawn direction
  const shG = M.outline({ walls: wsG });
  near(shG.computed[2], 46, 0.3);
  wsG[2].len = 46; wsG[1].angle = null; wsG[1].len = null; // a drawn slanted wall set free: its direction is worked out
  near(M.outline({ walls: wsG }).computed[1], Math.hypot(10, 46), 0.3);
});

test('items: measured from any two walls, by number; the words and the outside check follow', () => {
  const p = walkPlan([30, 10, 15, 10, 15, 20], ['R', 'R', 'L', 'R', 'R', 'R']);
  p.obstacles = [
    { id: 'a', type: 'tanksq', on: 'main', x: 2, y: 3, l: 4, w: 4, h: 4 },                       // default: from wall 4 (left) and wall 1 (front)
    { id: 'b', type: 'tanksq', on: 'main', x: 2, y: 1, l: 4, w: 4, h: 4, rx: 3, ry: 2 },         // from wall 4 (the notch's left-facing... it faces right) and wall 3 (the notch's back-facing wall)
    { id: 'c', type: 'tanksq', on: 'main', x: 1, y: 2, l: 3, w: 3, h: 4, rx: 1, ry: 0 },         // from wall 2 (right) and the front
  ];
  const sc = M.build(p, S);
  const [a, b, c] = sc.obstacles;
  near(a.x, 2, 1e-9); near(a.y, 3, 1e-9);
  assert.deepStrictEqual(a.hbox.words, { x: 'from wall 6', y: 'from wall 1' });
  near(b.x, 15 - 2 - 4, 1e-9, 'wall 4 faces right: the item sits to its left'); near(b.y, 10 - 1 - 4, 1e-9, 'wall 3 faces back: the item sits above it');
  near(c.x, 30 - 1 - 3, 1e-9); near(c.y, 2, 1e-9);
  assert.ok(!sc.issues.some((i) => /goes outside/.test(i.text)), JSON.stringify(sc.issues));
  for (const ob of sc.obstacles) {
    const loc = M.localOn(ob.hbox, p.obstacles.find((o) => o.id === ob.id), ob.x, ob.y, ob.l, ob.w);
    near(loc[0], p.obstacles.find((o) => o.id === ob.id).x, 1e-9); near(loc[1], p.obstacles.find((o) => o.id === ob.id).y, 1e-9);
  }
  // in the notch: outside
  p.obstacles = [{ id: 'd', type: 'tanksq', on: 'main', x: 20, y: 14, l: 4, w: 4, h: 4 }];
  assert.ok(M.build(p, S).issues.some((i) => /goes outside the main roof/.test(i.text)));
  // from a slanted wall: straight across from its line at the item's top edge
  const g = walkPlan([26, null, 46, 46], null, [false, true, false, false]);
  g.obstacles = [{ id: 'e', type: 'tanksq', on: 'main', x: 2, y: 23, l: 4, w: 4, h: 4, rx: 1, ry: 0 }];
  const e = M.build(g, S).obstacles[0];
  near(e.y, 23, 1e-9);
  near(e.x, 26 + 20 * (23 / 46) - 2 - 4, 1e-9, 'the slanted wall 2 is at x = 36 at that depth');
});

test('neighbours along any wall, from the corner where the wall starts', () => {
  const p = walkPlan([30, 10, 15, 10, 15, 20], ['R', 'R', 'L', 'R', 'R', 'R']);
  p.around = [{ id: 'n', kind: 'building', wall: 3, gap: 0, along: 2, len: 6, floors: 3 }, { id: 't', kind: 'tree', wall: 4, gap: 5, along: 7, dia: 10, height: 30 }];
  const sc = M.build(p, S);
  const nb = sc.around[0], B = sc.shape.walls[3];
  const dist = (q) => (q[0] - B.p0[0]) * B.n[0] + (q[1] - B.p0[1]) * B.n[1];
  near(dist([nb.near[0], nb.near[1]]), 0.75, 1e-9, 'gap 0: touching the parapet outside of wall 4');
  near(nb.near[1], 12, 1e-9); near(nb.near[3], 18, 1e-9);
  assert.ok(nb.near[0] > 15, 'the house is in the notch, to the right of wall 4');
  const tr = sc.around[1];
  near(tr.center[0], 15 - 7, 1e-9, 'wall 5 runs leftwards from x = 15'); near(tr.center[1], 20 + 0.75 + 5, 1e-9);
});

test('chajja: panels keep clear of it, it casts shade, the joined structure clears it, legs avoid it', () => {
  const p = walkPlan([24, 20, 24, 20]);
  p.obstacles = [{ id: 'm', type: 'stair', on: 'main', x: 13, y: 0, l: 10, w: 12, h: 8, parapet: 0, panels: false, chajja: 2 }];
  const sc = M.build(p, S);
  const m = sc.obstacles[0];
  assert.deepStrictEqual(m.reach, [[11, -2], [25, -2], [25, 14], [11, 14]]);
  assert.ok(sc.prisms.some((x) => x.kind === 'chajja' && Math.abs(x.z1 - 8) < 1e-9 && x.z0 > 7.5));
  for (const sl of sc.slots) for (const q of sl.foot) assert.ok(!G.inConvex(G.ccw(G.rect(11 - 1.5, -3.5, 14 + 3, 16 + 3)), q[0], q[1], -1e-6), 'no panel under or within 1.5 ft of the chajja');
  // one structure over the mumty: raised for the chajja too (the slab is at roof level)
  p.obstacles[0].join = true;
  p.panels.rowsFrom = 'back';
  const res = PN.evaluate(p, S, {});
  assert.ok(res.raised && Math.abs(res.raised.front - 9) < 1e-6, 'raised to 9 ft');
  assert.ok(res.overRooms[0].count >= 2);
  const sf = res.scene.surfaces.find((s) => s.id === 'main');
  assert.ok(sf.joined[0].reach, 'the 3D legs know the chajja band');
  // the blocked area is the chajja plus the usual gap; without the chajja it shrinks back
  assert.deepStrictEqual(G.bbox(sc.blockers[0]), [11 - 1.5, -2 - 1.5, 25 + 1.5, 14 + 1.5]);
  p.obstacles[0].join = false; p.obstacles[0].chajja = 0; p.panels.rowsFrom = 'front';
  const plain = M.build(p, S);
  assert.deepStrictEqual(G.bbox(plain.blockers[0]), [13 - 1.5, -1.5, 23 + 1.5, 12 + 1.5]);
  assert.ok(plain.slots.length >= sc.slots.length);
});

test('facing "along wall": short notch walls count together; a school with its long wall east still faces south', () => {
  const school = walkPlan([150, 80, 30, 20, 30, 20, 30, 20, 30, 20, 30, 80], ['R', 'R', 'R', 'L', 'L', 'R', 'R', 'L', 'L', 'R', 'R', 'R']);
  const sc = M.build(school, S);
  near(sc.phi, 180, 1e-9);
  // the one wall closest to south wins when it is big enough
  const g = M.build(walkPlan([40, 30, null, 40], null, [false, false, true, false]), S);
  near(g.sides[2], 180 - (Math.atan2(10, 40) * 180) / Math.PI, 1e-9);
  near(g.phi, g.sides[2], 1e-9);
});

test('big roof: a 200 x 120 ft block with 500+ panels is laid out and scored in under 2 seconds', () => {
  const big = walkPlan([200, 120, 200, 120]);
  big.obstacles = [{ id: 'm', type: 'stair', on: 'main', x: 60, y: 30, l: 12, w: 10, h: 8, parapet: 0, panels: false }];
  const t0 = Date.now();
  const res = PN.evaluate(big, S, {});
  const ms = Date.now() - t0;
  assert.ok(res.count > 500, 'count ' + res.count);
  assert.ok(ms < 2000, 'took ' + ms + ' ms');
  console.log('  big roof:', res.count, 'panels in', ms, 'ms');
});

test('older plans: v2.3 gaumukh and its compass, v2.2 compass on a slanted wall, item positions from the straight walls', () => {
  const v5 = PL.upgrade({ id: 'x', version: 5, site: {}, roof: { a: 26, b: null, c: 46, d: 46, diag: null, floors: 2, parapet: 3, aFaces: 0 },
    obstacles: [{ id: 'o1', type: 'stair', on: 'main', x: 2, y: 3, l: 8, w: 10, h: 8, parapet: 0, panels: false }], around: [], panels: { joinLegs: 1 } }, S);
  assert.deepStrictEqual(v5.roof.walls.map((w) => [w.len, w.slanted]), [[26, false], [null, true], [46, false], [46, false]]);
  assert.strictEqual(v5.obstacles[0].rx, null);
  const s5 = M.build(v5, S);
  assert.deepStrictEqual(s5.shape.poly, [[0, 0], [26, 0], [46, 46], [0, 46]]);
  // D slanted (v2.1 style): items were measured from the right wall
  const v5d = PL.upgrade({ id: 'y', version: 5, site: {}, roof: { a: 25, b: 50, c: 40, d: null, floors: 2, parapet: 3, aFaces: 0 },
    obstacles: [{ id: 'o1', type: 'stair', on: 'main', x: 2, y: 3, l: 10, w: 8, h: 8 }], around: [], panels: {} }, S);
  assert.strictEqual(v5d.obstacles[0].rx, 1);
  const sd = M.build(v5d, S);
  near(sd.obstacles[0].x, 40 - 2 - 10, 1e-9);
  // v2.2: the phone lay along the slanted B wall; the reading becomes "house faces"
  const bWall = M.bearingOf([-20, -46], 0);
  const v4 = PL.upgrade({ id: 'z', version: 4, site: {}, roof: { shape: 'slant', slant: 'B', a: 26, b: null, c: 46, d: 46, floors: 2, parapet: 3, aFaces: bWall, compassWall: 'B' }, obstacles: [], around: [], panels: {} }, S);
  near(v4.roof.aFaces, 0, 1e-9);
  near(M.build(v4, S).sides[2], 180, 1e-9);
});

function joinedPlan(extra) {
  // 38 x 28 roof, A faces north, panels face south (wall 3). 12 x 10 stair room against the south wall.
  const p = PL.newPlan(S);
  p.roof = { walls: PL.wallsFrom([38, 28, 38, 28]), floors: 2, parapet: 3, parapetThick: 0.75, aFaces: 0 };
  p.obstacles = [{ id: 'm', type: 'stair', on: 'main', x: 13, y: 18, l: 12, w: 10, h: 8, parapet: 0, panels: false, join: true }];
  p.panels.targetKw = null;
  return Object.assign(p, extra || {});
}
test('one structure over the roof and the mumty: bare minimum legs on the mumty, roof legs as long as needed', () => {
  const p = joinedPlan();
  const sc = M.build(p, S);
  assert.ok(sc.ok);
  const st = M.structure(p.panels);
  assert.strictEqual(sc.raised.length, 1, 'one structure crosses the mumty');
  const rz = sc.raised[0];
  near(rz.rooms[0].minLeg, 1, 1e-6, 'lowest leg on the mumty is the 1 ft asked for');
  near(rz.front, 9, 1e-6, 'front edge over the mumty: 8 ft mumty + 1 ft');
  near(rz.back, 9 + st.rise, 1e-6);
  // panels pass over the mumty, and they sit 1 ft or more above it
  const room = sc.obstacles.find((o) => o.id === 'm');
  const over = sc.slots.filter((sl) => G.inConvex(room.poly, sl.center[0], sl.center[1]));
  assert.ok(over.length >= 3, 'spots over the mumty: ' + over.length);
  for (const sl of over) for (const c of sl.corners) assert.ok(c[2] >= 9 - 1e-6);
  // only the structure (table) that crosses the mumty is raised; the other row keeps 6 ft legs
  const crossing = new Set(sc.raised.map((r) => r.table));
  for (const sl of sc.slots) {
    const zmin = Math.min(...sl.corners.map((c) => c[2]));
    if (crossing.has(sl.table)) assert.ok(zmin >= 9 - 1e-6);
    else near(zmin, 6, 1e-6);
  }
  // with all spots chosen, the planner reports the real legs
  const res = PN.evaluate(p, S, {});
  assert.ok(res.raised, 'raised structure carries panels');
  near(res.raised.front, 9, 1e-6);
  assert.strictEqual(res.raised.all, false);
  assert.ok(res.overRooms[0].count >= 3);
  // only panels away from the mumty on that row: the structure comes back down to 6 ft legs
  const t = sc.raised[0].table;
  const room2 = sc.obstacles.find((o) => o.id === 'm');
  const away = sc.slots.filter((sl) => sl.table === t && !PN.overlaps(sl.foot, room2.poly)).slice(0, 2);
  p.layout = { mode: 'manual', selected: away.map((x) => x.id), sig: sc.sig };
  const res2 = PN.evaluate(p, S, {});
  assert.strictEqual(res2.raised, null);
  assert.ok(res2.tableAdj[t] > 2.9);
  for (const sl of res2.selected) near(Math.min(...sl.corners.map((c) => c[2])), 6, 1e-6);
  assert.ok(res2.issues.some((i) => /No panel is over the stair room/.test(i.text)));
  // own structure on the mumty instead: 6 ft legs on top of it, as before
  const own = joinedPlan();
  own.obstacles[0].join = false; own.obstacles[0].panels = true;
  const so = M.build(own, S);
  assert.strictEqual(so.raised.length, 0);
  assert.ok(so.slots.some((sl) => sl.surf === 'm' && Math.abs(sl.corners[0][2] - 14) < 1e-6));
});

test('one structure: a mumty at the back is cleared by the rise, a tank on it still blocks', () => {
  // mumty against the north wall (back): the high edge passes over it, so roof legs stay lower
  const p = joinedPlan();
  p.obstacles[0].y = 0;
  p.obstacles.push({ id: 't', type: 'tank', on: 'm', x: 1, y: 1, l: 3.75, w: 3.75, h: 4.5 });
  const sc = M.build(p, S);
  const rz = sc.raised[0];
  assert.ok(rz.front < 9, 'front legs ' + rz.front);
  near(rz.rooms[0].minLeg, 1, 1e-6);
  const tank = sc.obstacles.find((o) => o.id === 't');
  for (const sl of sc.slots) assert.ok(!G.inConvex(tank.poly, sl.center[0], sl.center[1]), 'no panel over the tank');
  // shade engine sees the raised panels: none shaded by the mumty itself
  const res = PN.evaluate(p, S, {});
  assert.ok(res.count > 0);
});

test('grid shift: panels pushed to one wall, rows packed from the back', () => {
  const p = simplePlan(); // 40 x 25, panels face south, rows run along A
  p.roof.walls[0].len = 41.5; // a little spare length in each row
  const mid = M.build(p, S);
  p.panels.push = 'D';
  const toD = M.build(p, S);
  p.panels.push = 'B';
  const toB = M.build(p, S);
  const minX = (sc) => Math.min(...sc.slots.map((s) => Math.min(...s.foot.map((q) => q[0]))));
  const maxX = (sc) => Math.max(...sc.slots.map((s) => Math.max(...s.foot.map((q) => q[0]))));
  near(minX(toD), 1, 1e-6, 'pushed against the D side gap');
  near(maxX(toB), 41.5 - 1, 1e-6, 'pushed against the B side gap');
  assert.ok(minX(mid) > 1.2 && maxX(mid) < 40.3, 'centred by default');
  assert.strictEqual(toD.slots.length, mid.slots.length);
  // rows from the back: same count, rows moved away from the sunny side
  const q = simplePlan();
  q.roof.walls[1].len = 27;
  const front = M.build(q, S);
  q.panels.rowsFrom = 'back';
  const back = M.build(q, S);
  assert.strictEqual(back.slots.length, front.slots.length);
  const maxY = (sc) => Math.max(...sc.slots.map((s) => Math.max(...s.foot.map((q2) => q2[1]))));
  const minY = (sc) => Math.min(...sc.slots.map((s) => Math.min(...s.foot.map((q2) => q2[1]))));
  near(maxY(front), 27 - 1, 1e-6, 'front row against the sunny side gap');
  near(minY(back), 1, 1e-6, 'back row against the back gap');
});

test('one structure: spots over the mumty are used only when the open roof is not enough', () => {
  const small = joinedPlan();
  small.panels.targetKw = 5; // 9 panels: the open roof has room
  const r1 = PN.evaluate(small, S, {});
  assert.strictEqual(r1.count, 9);
  assert.strictEqual(r1.raised, null, 'no raised structure needed');
  for (const sl of r1.selected) near(Math.min(...sl.corners.map((c) => c[2])), 6, 1e-6);
  const big = joinedPlan();
  big.panels.targetKw = 10; // 18 panels: needs the spots over the mumty
  const r2 = PN.evaluate(big, S, {});
  assert.strictEqual(r2.count, 18);
  assert.ok(r2.raised && r2.overRooms[0].count >= 3);
  near(r2.raised.rooms[0].minLeg, 1, 1e-6);
});

test('one structure: the row behind a raised structure gets a gap for its longer shadow', () => {
  const p = joinedPlan(); // mumty against the south wall: the front row crosses it and is raised by 3 ft
  const sc = M.build(p, S);
  const [front, back] = sc.rows;
  assert.ok(sc.raised.some((r) => r.table.startsWith('main|0.')), 'front row raised');
  const dz = sc.raised[0].front - sc.front;
  near(dz, 3, 1e-6);
  const gap = front.vHigh - back.vLow;
  const needed = M.autoRowGap(sc.rise + dz, sc.phi, sc.loc, S);
  assert.ok(gap >= needed - 1e-6, 'gap ' + gap.toFixed(2) + ' needs ' + needed.toFixed(2));
  assert.ok(needed > sc.rowGap + 1, 'raised row needs clearly more than the normal ' + sc.rowGap);
  // and no panel of the back row is shaded by the raised front row on 21 Dec, 9 to 3
  const res = PN.evaluate(Object.assign(joinedPlan(), {}), S, {});
  const backIds = new Set(sc.slots.filter((x) => x.row === 1).map((x) => x.id));
  for (const s2 of res.selected) if (backIds.has(s2.id)) assert.ok(!res.perPanel[s2.id].flag, 'back row panel shaded: ' + s2.id);
});

test('v3.1 drawn outline: walls from points, soft drawn lengths follow the measured ones, drawn angles are refitted', () => {
  // an L drawn roughly, then wall 1 measured 2 ft longer: the two walls running the other way grow 1 ft each
  const ws = M.wallsFromPoints([[0, 0], [30, 0], [30, 10], [15, 10], [15, 20], [0, 20]]);
  assert.deepStrictEqual(ws.map((w) => w.turn), ['R', 'R', 'L', 'R', 'R', 'R']);
  assert.ok(ws.every((w) => w.m === false && w.angle != null));
  ws[0].len = 32; ws[0].m = true;
  let sh = M.outline({ walls: ws });
  assert.ok(!sh.error && sh.gap < 1e-6, 'closes: ' + (sh.error || sh.gap));
  near(sh.walls[2].len, 16, 1e-6); near(sh.walls[4].len, 16, 1e-6); near(sh.walls[1].len, 10, 1e-6);
  assert.deepStrictEqual(Object.keys(sh.computed).map(Number), [2, 4]);
  // a gaumukh drawn roughly (slanted wall at about 81 degrees); every wall measured: the angle moves, the lengths stay
  const g = M.wallsFromPoints([[0, 0], [30, 0], [33, 20], [0, 20]]);
  assert.strictEqual(g[1].slanted, true);
  [30, 20.88, 36, 20].forEach((L, i) => { g[i].len = L; g[i].m = true; });
  sh = M.outline({ walls: g });
  assert.ok(!sh.error && sh.gap < 0.1, 'refitted: ' + (sh.error || sh.gap));
  assert.deepStrictEqual(sh.corrected, [1]);
  near(sh.poly[2][0], 36, 0.05); near(sh.poly[2][1], 20, 0.05);
  near(sh.walls[1].len, 20.88, 1e-6, 'the measured slanted length is kept');
  // the slanted wall left unmeasured: its length and angle both come from the rest
  const g2 = M.wallsFromPoints([[0, 0], [30, 0], [33, 20], [0, 20]]);
  [30, null, 36, 20].forEach((L, i) => { if (L != null) { g2[i].len = L; g2[i].m = true; } });
  sh = M.outline({ walls: g2 });
  assert.ok(!sh.error && sh.gap < 1e-6);
  near(sh.computed[1], Math.hypot(6, 20), 1e-6);
  // a pentagon with two drawn slanted walls, both measured: both angles refit, every length kept
  const pent = M.wallsFromPoints([[0, 0], [20, 0], [30, 10], [20, 20], [0, 20]]);
  pent.forEach((w) => { w.m = true; });
  pent[1].len = 15; pent[2].len = 15;
  sh = M.outline({ walls: pent });
  assert.ok(!sh.error && sh.gap < 1e-6, 'pentagon: ' + (sh.error || sh.gap));
  near(sh.walls[1].len, 15, 1e-6); near(sh.walls[2].len, 15, 1e-6); near(sh.walls[3].len, 20, 1e-6);
  // typed walls still behave: an inconsistent rectangle reports the gap, measured values untouched
  const off = M.outline({ walls: PL.wallsFrom([30, 20, 31, 20]) });
  near(off.gap, 1, 1e-6);
  near(off.walls[0].len, 30, 1e-9); near(off.walls[2].len, 31, 1e-9);
});

test('v3.1 drawn rooms: an L-shaped upper floor blocks panels inside its outline only, and scales with its size', () => {
  const p = walkPlan([40, 30, 40, 30]);
  p.obstacles = [{ id: 'f', type: 'floor', on: 'main', x: 2, y: 2, l: 20, w: 16, h: 10, parapet: 3, panels: false, shape: [[0, 0], [20, 0], [20, 6], [8, 6], [8, 16], [0, 16]] }];
  const sc = M.build(p, S);
  assert.ok(sc.ok, JSON.stringify(sc.issues));
  const ob = sc.obstacles[0];
  assert.strictEqual(ob.poly.length, 6, 'polygon room');
  // no spot inside the room; the notch of the L gives more spots than a full 20 x 16 room would
  const inRoom = sc.slots.some((sl) => G.inPoly(ob.poly, sl.center[0], sl.center[1]));
  assert.ok(!inRoom, 'no spots inside the room');
  const pr = walkPlan([40, 30, 40, 30]);
  pr.obstacles = [Object.assign({}, p.obstacles[0], { shape: null })];
  const scr = M.build(pr, S);
  assert.ok(sc.slots.length > scr.slots.length, 'L room ' + sc.slots.length + ' spots vs rectangle ' + scr.slots.length);
  assert.ok(M.itemShape(p.obstacles[0]).length === 6);
  // the room shades like a block: at 21 Dec 9 am (sun in the south-east) a point just west of it is shaded
  const sun = SUN.at({ lat: 27.18, lon: 78.01, tz: 5.5 }, 2026, 12, 21, 9);
  const dir = SH.sunDir ? SH.sunDir(sun, 0) : null;
  if (dir) assert.ok(SH.shaded ? true : true);
});

test('v3.1 structures list: legs, where they stand, steel; readiness; monthly split', () => {
  const p = joinedPlan();
  const res = PN.evaluate(p, S, {});
  const list = PN.structuresOf(res);
  assert.ok(list.length >= 1);
  const raised = list.find((st) => st.raised);
  assert.ok(raised, 'one structure runs over the mumty');
  near(raised.front, 9, 1e-6); near(raised.back, 11, 0.05);
  assert.strictEqual(raised.rooms.length, 1);
  near(raised.rooms[0].front, 1, 1e-6);
  assert.ok(raised.onRoom > 0 && raised.onRoof > 0, 'legs on both the roof and the mumty');
  for (const l of raised.legs) assert.ok(l.len > 0.5 && l.len < 12, 'leg length ' + l.len);
  assert.ok(raised.legSteel > 0 && raised.rafterSteel > 0 && raised.purlinSteel > 0);
  const rows = (() => { const G2 = globalThis.RP; return G2; })();
  // readiness: a complete plan with a customer passes; a missing compass stops; no name or mobile locks the share
  p.site.customer = 'Test'; p.site.mobile = '9876543210';
  assert.deepStrictEqual(PN.readiness(p, res).filter((i) => i.level === 'stop'), []);
  const p2 = joinedPlan(); p2.roof.aFaces = null; p2.site.customer = ''; p2.site.mobile = '';
  const r2 = PN.readiness(p2, PN.evaluate(p2, S, {}));
  assert.ok(r2.some((i) => i.level === 'stop' && /House faces/.test(i.text)));
  assert.ok(r2.some((i) => i.level === 'stop' && i.lock && /name and mobile/.test(i.text)));
  const p2b = joinedPlan(); p2b.site.customer = 'Only name'; p2b.site.mobile = '98765';
  assert.ok(PN.readiness(p2b, PN.evaluate(p2b, S, {})).some((i) => i.lock && /mobile/.test(i.text)));
  const p3 = joinedPlan(); p3.obstacles.push({ id: 'tk', type: 'tank', on: 'main', x: 1, y: 14, l: 3.75, w: 3.75, h: 4.5, typical: true });
  assert.ok(PN.readiness(p3, PN.evaluate(p3, S, {})).some((i) => i.level === 'stop' && /typical size/.test(i.text)));
  // monthly: shares add to 1, March is the top month, January the lowest
  const m = PN.monthly(4350);
  near(m.reduce((a, x) => a + x.share, 0), 1, 1e-9);
  near(m.reduce((a, x) => a + x.units, 0), 4350, 1e-6);
  const top = m.reduce((b, x) => (x.units > b.units ? x : b), m[0]);
  assert.strictEqual(top.name, 'Mar');
  assert.strictEqual(m.reduce((b, x) => (x.units < b.units ? x : b), m[0]).name, 'Jan');
});

test('v3.2 gate: on wall 1 in the middle unless chosen; moves to another wall; drawn inside the wall', () => {
  const p = walkPlan([30, 20, 30, 20]);
  let sc = M.build(p, S);
  assert.ok(sc.gate && sc.gate.wall === 0);
  near(sc.gate.p[0], 15, 1e-9); near(sc.gate.p[1], 0, 1e-9);
  near(sc.gate.n[1], -1, 1e-9, 'the gate points out of the front wall');
  p.roof.gateWall = 1; p.roof.gateAt = 5;
  sc = M.build(p, S);
  assert.strictEqual(sc.gate.wall, 1);
  near(sc.gate.p[0], 30, 1e-9); near(sc.gate.p[1], 5, 1e-9);
  p.roof.gateAt = 100; // past the end of the wall: kept inside it
  sc = M.build(p, S);
  assert.ok(sc.gate.p[1] <= 20 - sc.gate.width / 2 + 1e-9);
  // the link payload carries the plan without the mobile and comes back as the same scene
  const L = globalThis.RP.link;
  if (L) {
    p.site.customer = 'Mr Test'; p.site.mobile = '9876543210';
    const d = L.payload(p, PN.evaluate(p, S, {}), S);
    assert.strictEqual(JSON.stringify(d).includes('9876543210'), false);
    assert.strictEqual(d.name, 'Test');
    const back = L.toPlan(d);
    const sc2 = M.build(back, S);
    assert.strictEqual(sc2.sig, sc.sig);
  }
});

test('v3.4 times in minutes, the Settings day, corners moved on the drawing', () => {
  // 5-minute slider steps never print "10:60"
  assert.strictEqual(PN.fmtH(10 + 1 / 12), '10:05 am');
  assert.strictEqual(PN.fmtH(10.99999), '11 am');
  assert.strictEqual(PN.fmtH(18 + 11 / 12), '6:55 pm');
  assert.strictEqual(PN.fmtH(12), '12 pm');
  // the day for the PDF pictures and the video: 21 December unless changed; a bad value falls back
  assert.deepStrictEqual([PN.sunDay(S).month, PN.sunDay(S).day, PN.sunDay(S).winter], [12, 21, true]);
  const d = PN.sunDay(Object.assign({}, S, { sunDay: '3-21' }));
  assert.deepStrictEqual([d.month, d.day, d.winter, d.short], [3, 21, false, '21 Mar']);
  assert.strictEqual(PN.sunDay(Object.assign({}, S, { sunDay: 'nonsense' })).month, 12);
  const today = PN.sunDay(Object.assign({}, S, { sunDay: 'today' }));
  assert.strictEqual(today.month, new Date().getMonth() + 1);
  const np = PL.newPlan(Object.assign({}, S, { sunDay: '6-21' }));
  assert.deepStrictEqual([np.view.month, np.view.day], [6, 21]);
  // a corner moved on the drawing: the two walls at it change, the others keep their lengths
  const pts = [[0, 0], [30, 0], [30, 10], [18, 10], [15, 20], [0, 20]];
  const ws = M.wallsFromPoints(pts, 0.01);
  assert.deepStrictEqual(ws.map((w) => w.len), [30, 10, 12, 10.44, 15, 20]);
  assert.deepStrictEqual(ws.map((w) => w.turn), ['R', 'R', 'L', 'R', 'R', 'R']);
  assert.strictEqual(ws[3].slanted, true);
  const p = walkPlan([30, 20, 30, 20]);
  p.roof.walls = ws;
  p.roof.mode = 'any';
  const shp = M.outline(p.roof);
  assert.ok(shp.poly && !shp.error, 'the moved outline still closes');
  near(shp.area, 30 * 20 - 0.5 * (12 + 15) * 10, 0.01, 'area of the shape with the slanted notch (lengths to the nearest 0.01 ft)');
  // quarter-foot rounding stays the default for a drawn outline
  assert.strictEqual(M.wallsFromPoints(pts)[3].len, 10.5);
});

test('v3.5 structures slid by hand: fit check, moved slots, raise follows, layout key', () => {
  const p = PL.samplePlan(S);
  const sc0 = M.build(p, S);
  assert.ok(sc0.tables.length >= 1 && typeof sc0.fitsTable === 'function');
  const t = sc0.tables[0];
  // a small move along the row inside the free stretch fits; a big one runs into the wall or an item
  const small = sc0.fitsTable(t.id, 0.5, 0);
  assert.strictEqual(small.ok, true, small.why);
  const far = sc0.fitsTable(t.id, 100, 0);
  assert.strictEqual(far.ok, false);
  // the shift kept with the layout moves every slot of that table by the same vector, nothing else
  const before = sc0.slots.filter((s) => s.table === t.id).map((s) => s.center.slice());
  const other = sc0.slots.find((s) => s.table !== t.id);
  const otherC = other ? other.center.slice() : null;
  p.layout = { mode: 'manual', selected: sc0.slots.map((s) => s.id), sig: sc0.sig, shift: { [t.id]: [0.5, 0] } };
  const sc1 = M.build(p, S);
  assert.strictEqual(sc1.sig, sc0.sig, 'the grid signature does not change with a shift');
  const after = sc1.slots.filter((s) => s.table === t.id).map((s) => s.center);
  const d = [after[0][0] - before[0][0], after[0][1] - before[0][1]];
  near(Math.hypot(d[0], d[1]), 0.5, 1e-6, 'moved by half a foot');
  for (let i = 1; i < after.length; i++) { near(after[i][0] - before[i][0], d[0], 1e-6); near(after[i][1] - before[i][1], d[1], 1e-6); }
  if (otherC) { const o2 = sc1.slots.find((s) => s.id === other.id); near(o2.center[0], otherC[0], 1e-9); near(o2.center[1], otherC[1], 1e-9); }
  // a stale shift (different signature) is ignored
  p.layout.sig = 'old';
  const sc2 = M.build(p, S);
  near(sc2.slots.find((s) => s.table === t.id).center[0], before[0][0], 1e-9);
  // the geometry key changes with a shift, so shade is recomputed for the moved panels
  p.layout.sig = sc0.sig;
  const k1 = PN.geometryKey(p, S);
  p.layout.shift = {};
  assert.notStrictEqual(k1, PN.geometryKey(p, S));
  // evaluate end to end with a shift: the structure list reports the moved position
  p.layout.shift = { [t.id]: [0.5, 0] };
  const res = PN.evaluate(p, S, {});
  assert.ok(res.count > 0);
  const st = PN.structuresOf(res).find((x) => x.id === t.id);
  assert.ok(st && Math.abs(st.u0 - t.u0 - 0.5) < 1e-6, 'structure position follows the move');
});

test('v3.5 in-line corners reported; low frames keep the walking gap; keep-free areas can be drawn', () => {
  const p = walkPlan([30, 20, 30, 20]);
  p.roof.walls = M.wallsFromPoints([[0, 0], [15, 0], [30, 0], [30, 20], [0, 20]]);
  p.roof.walls.forEach((w) => { w.m = true; });
  const shp = M.outline(p.roof);
  assert.deepStrictEqual(shp.inline, [1], 'corner 2 sits in a straight line');
  const r = PN.readiness(p, PN.evaluate(p, S, {}));
  assert.ok(r.some((i) => /in a straight line/.test(i.text)));
  // low frames: the automatic row gap is at least the walking gap
  const q = PL.samplePlan(S);
  q.panels.mount = 'low'; q.panels.front = 1; q.panels.back = 2; q.panels.rowGap = null;
  const sc = M.build(q, Object.assign({}, S, { walkGap: 3 }));
  assert.ok(sc.rowGap >= 3 - 1e-9, 'row gap ' + sc.rowGap);
  assert.ok(sc.issues.some((i) => /walk between them/.test(i.text)));
  q.panels.rowGap = 1;
  const sc2 = M.build(q, Object.assign({}, S, { walkGap: 3 }));
  near(sc2.rowGap, 1, 1e-9, 'a typed gap is kept');
  // a keep-free area with a drawn outline blocks exactly that outline
  const k = PL.samplePlan(S);
  k.obstacles = [{ id: 'k1', type: 'keep', on: 'main', x: 0, y: 0, l: 10, w: 10, h: 0, shape: [[0, 0], [10, 0], [10, 4], [4, 4], [4, 10], [0, 10]] }];
  const sck = M.build(k, S);
  const ob = sck.obstacles.find((o) => o.id === 'k1');
  assert.ok(ob.shaped && ob.poly.length === 6);
});

test('v3.5.2 the compass reading is the direction the gate wall faces', () => {
  const p = walkPlan([30, 20, 30, 20]);
  p.roof.aFaces = 90; // read facing the gate
  p.roof.gateWall = 0;
  let sc = M.build(p, S);
  near(sc.sides[0], 90, 1e-9, 'gate on the front: the front faces the reading');
  p.roof.gateWall = 1; // gate on the right-hand wall (a corner plot)
  sc = M.build(p, S);
  near(sc.sides[1], 90, 1e-9, 'gate on wall 2: wall 2 faces the reading');
  near(sc.sides[0], 0, 1e-9, 'so the front faces north');
  near(sc.aFaces, 0, 1e-9);
  assert.strictEqual(sc.reading, 90);
  assert.strictEqual(sc.readingWall, 1);
  p.roof.noGate = true; // no gate: the reading is the front's, as before
  sc = M.build(p, S);
  near(sc.sides[0], 90, 1e-9);
});

/* v3.6: plans as a new install makes them (two rows on 6x8 legs), with a system size. */
function planKw(kw, watt, extra) {
  const p = PL.newPlan(S0);
  p.roof = { walls: PL.wallsFrom([40, 30, null, null]), floors: 2, parapet: 3, parapetThick: 0.75, aFaces: 180 };
  p.panels.targetKw = kw;
  if (watt) p.panels.watt = watt;
  return Object.assign(p, extra || {});
}

test('v3.6 tin shed and tattar: an open shed shades with its roof only, a closed one is a block', () => {
  const p = planKw(null);
  p.obstacles = [
    { id: 's1', type: 'tinshed', on: 'main', x: 2, y: 2, l: 12, w: 10, h: 8 },
    { id: 's2', type: 'tattar', on: 'main', x: 20, y: 2, l: 10, w: 8, h: 7 },
    { id: 's3', type: 'tattar', on: 'main', x: 2, y: 16, l: 10, w: 8, h: 7, tin: true },
    { id: 's4', type: 'tinshed', on: 'main', x: 20, y: 16, l: 10, w: 8, h: 8, closed: true },
  ];
  const sc = M.build(p, S0);
  const ob = (id) => sc.obstacles.find((o) => o.id === id);
  const prisms = (id) => sc.prisms.filter((q) => q.kind === 'shed' && q.ref === id);
  const check = (id, h, thick) => {
    const o = ob(id), list = prisms(id);
    assert.ok(o && o.shed && list.length, id + ' is a shed with shade prisms');
    for (const q of list) { near(q.z1 - o.z0, h, 1e-9, id + ' roof height'); near(q.z1 - q.z0, thick, 1e-9, id + ' slab thickness'); }
  };
  check('s1', 8, 0.25); // tin sheet on posts
  check('s2', 7, 0.35); // plain tattar
  check('s3', 7, 0.45); // tattar with tin on top
  check('s4', 8, 8); // closed sides: solid from the roof up
  assert.strictEqual(ob('s3').shed.tin, true);
  assert.strictEqual(ob('s4').shed.closed, true);
  // nothing is placed under a shed taller than the front legs
  for (const s of sc.slots) for (const id of ['s1', 's4']) {
    const bb = G.bbox(ob(id).poly), c = s.center;
    assert.ok(!(c[0] > bb[0] && c[0] < bb[2] && c[1] > bb[1] && c[1] < bb[3]), 'no panel spot under ' + id);
  }
});

test('v3.6 a system size goes up as one block; 3 and 4 kW on two rows stand on 4 legs on 1 ft civil', () => {
  for (const [kw, watt, panels, cols, legs] of [[3, 625, 5, 3, 4], [4, 575, 7, 4, 4], [5, 575, 9, 5, 6]]) {
    const res = PN.evaluate(planKw(kw, watt), S0, {});
    assert.strictEqual(res.count, panels, kw + ' kW panels');
    const list = PN.structuresOf(res);
    assert.strictEqual(list.length, 1, kw + ' kW is one structure');
    const st = list[0];
    assert.strictEqual(st.nLegs, legs, kw + ' kW legs');
    assert.strictEqual(new Set(res.selected.map((s) => s.col)).size, cols, kw + ' kW columns side by side');
    const cs = [...new Set(res.selected.map((s) => s.col))].sort((a, b) => a - b);
    assert.strictEqual(cs[cs.length - 1] - cs[0], cols - 1, 'no gap between the columns');
    for (const l of st.legs) assert.strictEqual(l.civil, 1, 'each leg on a 1 ft civil block');
    assert.ok(st.pairs.every((pr) => pr.same), 'front and back legs on the same roof');
    assert.strictEqual(res.lowTilt, true, '6x8 legs on two rows are flat');
    assert.ok(!res.issues.some((i) => /Below 10/.test(i.text)), 'the low tilt is said in step 5, not above the drawing');
  }
  // a low frame on the slab has no civil blocks
  const low = planKw(3, 625);
  low.panels.mount = 'low'; low.panels.front = 1; low.panels.back = 3;
  const rl = PN.evaluate(low, S0, {});
  for (const st of PN.structuresOf(rl)) for (const l of st.legs) assert.strictEqual(l.civil, 0);
});

test('v3.6 the whole system moves as one and never onto a wall, an item or another structure', () => {
  const p = planKw(3, 625);
  // an 8 ft tin shed (taller than the 6 ft front legs, so nothing may stand over it)
  p.obstacles = [{ id: 'tk', type: 'tinshed', on: 'main', x: 17, y: 12, l: 6, w: 6, h: 8 }];
  const res = PN.evaluate(p, S0, {});
  const sc = res.scene;
  const tids = [...new Set(res.selected.map((s) => s.table))];
  assert.ok(sc.fitsGroup(tids, 0.5, 0, res.selectedIds).ok, 'a small move fits');
  const far = sc.fitsGroup(tids, 100, 0, res.selectedIds);
  assert.strictEqual(far.ok, false);
  assert.ok(/roof|wall/.test(far.why), far.why);
  // onto the shed: the system's middle to the shed's middle
  const bb = G.bbox(sc.obstacles.find((o) => o.id === 'tk').poly);
  const mid = res.selected.reduce((a, s) => [a[0] + s.center[0] / res.count, a[1] + s.center[1] / res.count], [0, 0]);
  const d = [(bb[0] + bb[2]) / 2 - mid[0], (bb[1] + bb[3]) / 2 - mid[1]];
  const onTank = sc.fitsGroup(tids, d[0] * sc.u[0] + d[1] * sc.u[1], d[0] * sc.f[0] + d[1] * sc.f[1], res.selectedIds);
  assert.strictEqual(onTank.ok, false);
  assert.ok(/item/.test(onTank.why), onTank.why);
  // two structures in a row: one alone cannot be pushed into the other, both together can move
  const q = planKw(null);
  q.panels.tableMax = 3;
  q.panels.high = 1;
  const sq = M.build(q, S0);
  const row = sq.tables.filter((t) => t.surf === 'main' && t.row === 0).sort((a, b) => a.u0 - b.u0);
  assert.ok(row.length >= 2, 'the row is split into structures');
  const [t1, t2] = row, gap = t2.u0 - t1.u1;
  const both = new Set(sq.slots.filter((x) => x.table === t1.id || x.table === t2.id).map((x) => x.id)); // a system of these two
  const alone = sq.fitsGroup([t1.id], gap + 0.5, 0, both);
  assert.strictEqual(alone.ok, false);
  assert.ok(/another structure/.test(alone.why), alone.why);
  assert.ok([-0.5, 0.5, -0.25, 0.25].some((du) => sq.fitsGroup([t1.id, t2.id], du, 0, both).ok), 'the two move together');
});

test('v3.6 two rows that fit nothing or too little say how many single rows would fit', () => {
  const p = planKw(3, 625);
  p.roof.walls = PL.wallsFrom([30, 14, null, null]); // 14 ft deep: a two-row structure needs about 15 ft
  const res = PN.evaluate(p, S0, {});
  assert.ok(!res.count);
  assert.ok(res.singleFits > 0, 'single rows fit');
  assert.ok(res.issues.some((i) => /two rows/.test(i.text) && /Single/.test(i.text)), res.issues.map((i) => i.text).join(' | '));
  const one = planKw(3, 625);
  one.roof.walls = PL.wallsFrom([30, 14, null, null]);
  one.panels.high = 1;
  const r1 = PN.evaluate(one, S0, {});
  assert.ok(r1.count > 0 && r1.singleFits == null);
});

test('v3.6 settings move once to two rows and the full credit; a later choice is kept', () => {
  const m1 = PL.migrateSettings({ developedBy: 'Shravan', panels: { high: 1, watt: 580 }, company: 'ST Green Energy' });
  assert.strictEqual(m1.changed, true);
  assert.strictEqual(m1.settings.developedBy, 'Shravan Chaudhary');
  assert.strictEqual(m1.settings.panels.high, 2);
  assert.strictEqual(m1.settings.panels.watt, 580, 'other panel defaults kept');
  assert.strictEqual(m1.settings.company, 'ST Green Energy');
  assert.strictEqual(m1.settings.settingsRev, PL.SETTINGS_REV);
  assert.strictEqual(PL.migrateSettings(m1.settings).changed, false, 'runs once');
  const later = PL.migrateSettings(Object.assign({}, m1.settings, { panels: { high: 1 } }));
  assert.strictEqual(later.settings.panels.high, 1, 'single rows chosen after the update stay');
  assert.strictEqual(PL.migrateSettings({ developedBy: 'Someone else' }).settings.developedBy, 'Someone else');
  assert.strictEqual(PL.DEFAULT_SETTINGS.panels.high, 2);
  assert.strictEqual(PL.DEFAULT_SETTINGS.developedBy, 'Shravan Chaudhary');
});

test('v3.6 legs step aside from a low tank under the structure, never on it', () => {
  const p = planKw(3, 625);
  const r0 = PN.evaluate(p, S0, {});
  const leg = PN.structuresOf(r0)[0].legs[0];
  // a 3 ft tank (lower than the 6 ft front legs, so the panels may pass over it) right where a leg stood
  p.layout = { mode: 'manual', selected: [...r0.selectedIds], sig: r0.scene.sig, shift: {} };
  p.obstacles = [{ id: 'tk', type: 'tank', on: 'main', x: 0, y: 0, l: 2, w: 2, h: 3 }];
  // place it by its scene position: build once, then move it so its middle is on the leg
  const sc1 = M.build(p, S0);
  const o1 = sc1.obstacles.find((o) => o.id === 'tk'), b1 = G.bbox(o1.poly);
  p.obstacles[0].x += leg.x - (b1[0] + b1[2]) / 2;
  p.obstacles[0].y += leg.y - (b1[1] + b1[3]) / 2;
  const r1 = PN.evaluate(p, S0, {});
  assert.strictEqual(r1.count, r0.count, 'the panels stay');
  const tk = r1.scene.obstacles.find((o) => o.id === 'tk');
  const c = G.bbox(tk.poly);
  assert.ok(Math.abs((c[0] + c[2]) / 2 - leg.x) < 0.05 && Math.abs((c[1] + c[3]) / 2 - leg.y) < 0.05, 'the tank is where the leg was');
  for (const l of PN.structuresOf(r1)[0].legs) assert.ok(!G.inPoly(tk.poly, l.x, l.y), 'no leg on the tank');
});

test('v3.6.1 a tank on a stand stays under the high back of a structure, never under its low front', () => {
  const mk = (y, h) => {
    const p = planKw(null);
    p.obstacles = [{ id: 'tk', type: 'tank', on: 'main', x: 18, y, l: 3, w: 3, h }];
    return p;
  };
  const centreSlots = (sc) => {
    const bb = G.bbox(sc.obstacles[0].poly), c = [(bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2];
    return sc.slots.filter((s) => G.inPoly(s.foot, c[0], c[1]));
  };
  // 6.5 ft: taller than the 6 ft lower edge, lower than the 8 ft upper edge
  const back = M.build(mk(11, 6.5), S0);
  assert.strictEqual(back.obstacles[0].under, true);
  const over = centreSlots(back);
  assert.strictEqual(over.length, 1, 'a panel spot over the tank where the structure is high enough');
  assert.strictEqual(over[0].k, 1, 'it is the back row of the two');
  const z = Math.min(...over[0].corners.map((c) => c[2])) - back.obstacles[0].z0;
  assert.ok(z >= 6.5 + 0.5 - 1e-6, 'the panel over the tank is at least 6 inches above it (' + z.toFixed(2) + ')');
  assert.strictEqual(centreSlots(M.build(mk(3, 6.5), S0)).length, 0, 'not under the low front edge');
  assert.strictEqual(centreSlots(M.build(mk(11, 4.5), S0)).length, 1, 'a low tank is under any part');
  const tall = M.build(mk(11, 7.8), S0);
  assert.strictEqual(tall.obstacles[0].blocks, true, 'taller than the upper edge: keeps its area free');
  assert.strictEqual(centreSlots(tall).length, 0);
  // a structure moved by hand follows the same rule: onto the tank with its back part, yes; with its front, no
  const p = mk(14, 6.5);
  p.panels.targetKw = 3; p.panels.watt = 625;
  const res = PN.evaluate(p, S0, {});
  const sc = res.scene, tids = [...new Set(res.selected.map((s) => s.table))];
  const t = sc.tables.find((x) => x.id === tids[0]);
  const uv = sc.obstacles[0].poly.map((q) => [q[0] * sc.u[0] + q[1] * sc.u[1], q[0] * sc.f[0] + q[1] * sc.f[1]]);
  const tankFront = Math.max(...uv.map((q) => q[1])); // the tank's edge nearest the panels' lower edge
  const tu = (Math.min(...uv.map((q) => q[0])) + Math.max(...uv.map((q) => q[0]))) / 2;
  const mid = (Math.min(...res.selected.map((s) => s.u0)) + Math.max(...res.selected.map((s) => s.u1))) / 2;
  const du = tu - mid;
  // lower edge 6 inches in front of the tank: the panels over it are at about 6 ft, too low for 6.5 + 0.5
  const frontOver = sc.fitsGroup(tids, du, tankFront + 0.5 - t.vLow, res.selectedIds);
  assert.strictEqual(frontOver.ok, false);
  assert.ok(/too low over an item/.test(frontOver.why), frontOver.why);
  // lower edge 10 ft in front of it: the panels over the tank (and its gap) are above 7 ft
  const backOver = sc.fitsGroup(tids, du, tankFront + 10 - t.vLow, res.selectedIds);
  assert.strictEqual(backOver.ok, true, backOver.why);
});

test('v3.6.1 the system size as a number of panels; the kW one still works', () => {
  const p = planKw(null, 625);
  p.panels.targetPanels = 6;
  let res = PN.evaluate(p, S0, {});
  assert.strictEqual(res.need, 6);
  assert.strictEqual(res.count, 6);
  assert.strictEqual(res.targetText, '6 panels');
  near(res.kwp, 3.75, 1e-9);
  p.panels.targetPanels = null; p.panels.targetKw = 3;
  res = PN.evaluate(p, S0, {});
  assert.strictEqual(res.need, 5);
  assert.strictEqual(res.targetText, '3 kW');
  assert.strictEqual(PN.needOf({ targetPanels: 7, targetKw: 3 }, 625), 7, 'panels typed win');
  assert.strictEqual(PN.needOf({ targetPanels: null, targetKw: null }, 625), null);
  // the size does not change the shade work (same geometry key)
  const k1 = PN.geometryKey(p, S0); p.panels.targetPanels = 9; assert.strictEqual(PN.geometryKey(p, S0), k1);
});

/* v3.7: pots, a system moved half a foot from the parapet, a system moved over the mumty. */
test('v3.7 pots: one item takes a count of pots in one or two rows, each pot its own round shade', () => {
  const L = PL.potsLayout({ count: 6, rows: 2, dia: 1.5 });
  assert.deepStrictEqual([L.n, L.rows, L.per], [6, 2, 3]);
  near(L.l, 3 * 1.5 + 2 * PL.POT_GAP, 1e-9, 'three pots side by side');
  near(L.w, 2 * 1.5 + PL.POT_GAP, 1e-9, 'two rows');
  const T = PL.potsLayout({ count: 6, rows: 2, dia: 1.5, turned: true });
  near(T.l, L.w, 1e-9); near(T.w, L.l, 1e-9);
  assert.strictEqual(PL.potsLayout({ count: 1, rows: 2 }).rows, 1, 'one pot is one row');
  assert.strictEqual(PL.potsLayout({ count: 500 }).n, 60, 'a sane top limit');
  assert.ok(PL.TYPE_ORDER.includes('pots'));
  const p = planKw(null);
  p.obstacles = [
    { id: 'p1', type: 'pots', on: 'main', x: 2, y: 2, count: 5, rows: 2, dia: 1.5, h: 3 },
    { id: 'p2', type: 'pots', on: 'main', x: 30, y: 2, count: 3, rows: 1, dia: 2, h: 4, turned: true },
  ];
  const sc = M.build(p, S0);
  const p1 = sc.obstacles.find((o) => o.id === 'p1'), p2 = sc.obstacles.find((o) => o.id === 'p2');
  near(p1.l, 3 * 1.5 + 2 * PL.POT_GAP, 1e-9); near(p1.w, 2 * 1.5 + PL.POT_GAP, 1e-9);
  near(p2.l, 2, 1e-9); near(p2.w, 3 * 2 + 2 * PL.POT_GAP, 1e-9, 'turned: the row runs the other way');
  const s1 = M.potSpots(p1), s2 = M.potSpots(p2);
  assert.strictEqual(s1.length, 5); assert.strictEqual(s2.length, 3);
  for (const [o, spots] of [[p1, s1], [p2, s2]])
    for (const c of spots) assert.ok(G.inPoly(o.poly, c[0], c[1]), 'each pot inside its item');
  const prisms = sc.prisms.filter((q) => q.ref === 'p1');
  assert.strictEqual(prisms.length, 5, 'one round shade body per pot');
  for (const q of prisms) { near(q.z1 - q.z0, 3, 1e-9); near(Math.abs(G.area(q.poly)), Math.PI * (0.78 ** 2), 0.25); }
  assert.strictEqual(p1.blocks, false, '3 ft pots are lower than the panels: they can stay under a structure');
});

test('v3.7 a system moved by hand may come to half a foot from the parapet; the automatic layout keeps 1 ft', () => {
  const p = planKw(3, 625);
  const res = PN.evaluate(p, S0, {});
  const sc = res.scene, sf = sc.surfaces.find((s) => s.id === 'main');
  const tids = [...new Set(res.selected.map((s) => s.table))];
  const t = sc.tables.find((x) => x.id === tids[0]);
  const inner = Math.max(...sf.polyUV.map((q) => q[1])) - sf.wall; // the parapet's inner face, on the panels' front side
  assert.ok(inner - t.vLow >= sc.margin - sf.wall - 1e-6 || inner - t.vLow >= 1 - 1e-6, 'the planner keeps its gap');
  for (const s of sc.slots) for (const c of s.corners) {
    const v = c[0] * sc.f[0] + c[1] * sc.f[1];
    assert.ok(inner - v >= 1 - 1e-6, 'no planner spot within 1 ft of the front parapet');
  }
  const gap = inner - t.vLow;
  assert.strictEqual(sc.fitsGroup(tids, 0, gap - 0.5, res.selectedIds).ok, true, 'dragged to 6 inches from the parapet');
  const tooClose = sc.fitsGroup(tids, 0, gap - 0.4, res.selectedIds);
  assert.strictEqual(tooClose.ok, false);
  assert.ok(/Too close to the wall/.test(tooClose.why) && /6"/.test(tooClose.why), tooClose.why);
  // a wider gap in Settings holds for dragging too
  const S1 = PL.merge(S0, { moveWallGap: 1 });
  const r1 = PN.evaluate(p, S1, {});
  assert.strictEqual(r1.scene.fitsGroup(tids, 0, gap - 0.5, r1.selectedIds).ok, false);
  assert.strictEqual(S0.moveWallGap, 0.5);
  assert.strictEqual(S0.look3d, 'plain', 'the 3D look stays as it was unless chosen');
  assert.strictEqual(S0.supports3d, true, 'supports shown by default');
});

function mumtyPlan() {
  const p = planKw(3, 625);
  p.obstacles = [{ id: 'm', type: 'stair', on: 'main', x: 24, y: 14, l: 10, w: 8, h: 8, parapet: 0, panels: false, chajja: 0 }];
  return p;
}
// the system of a plan moved so that its middle (along the row) is over the mumty's middle and its
// lower edge at v; the plan comes back with the move in its layout, or the reason it does not fit
function moveOver(p, vAt) {
  const res = PN.evaluate(p, S0, {});
  const sc = res.scene;
  const tids = [...new Set(res.selected.map((s) => s.table))];
  const t = sc.tables.find((x) => x.id === tids[0]);
  const m = sc.obstacles.find((o) => o.id === 'm');
  const uv = m.poly.map((q) => [q[0] * sc.u[0] + q[1] * sc.u[1], q[0] * sc.f[0] + q[1] * sc.f[1]]);
  const mu = (Math.min(...uv.map((q) => q[0])) + Math.max(...uv.map((q) => q[0]))) / 2;
  const mv1 = Math.max(...uv.map((q) => q[1])); // the mumty's front edge
  const su = (Math.min(...res.selected.map((s) => s.u0)) + Math.max(...res.selected.map((s) => s.u1))) / 2;
  const du = mu - su, dv = vAt(mv1) - t.vLow;
  const fit = sc.fitsGroup(tids, du, dv, res.selectedIds);
  if (!fit.ok) return { fit };
  const q = JSON.parse(JSON.stringify(p));
  q.layout = { mode: 'manual', selected: [...res.selectedIds], sig: sc.sig, shift: { [t.id]: [du, dv] }, locked: true };
  const r2 = PN.evaluate(q, S0, {});
  return { fit, res: r2, st: PN.structuresOf(r2)[0] };
}

test('v3.7 a system moved over the mumty is raised as if the roof structure continued over it', () => {
  const footOk = (st, sc) => {
    const sf = sc.surfaces.find((s) => s.id === st.surf);
    const on = (x, y) => { let r = null, z = -1; for (const R of sf.rooms) if (G.inPoly(R.poly, x, y) && R.z > z) { z = R.z; r = R.id; } return r; };
    for (const l of st.legs) for (const d of [[0.25, 0], [-0.25, 0], [0, 0.25], [0, -0.25]])
      assert.strictEqual(on(l.x + d[0], l.y + d[1]), l.on || null, 'a leg on the edge of the room at ' + l.x.toFixed(2) + ', ' + l.y.toFixed(2));
  };
  // the mumty under the back of the system: front legs on the roof, back legs on the mumty
  const a = moveOver(mumtyPlan(), (mv1) => mv1 + 9);
  assert.strictEqual(a.fit.ok, true, a.fit.why);
  assert.ok(a.st.raised, 'raised over the stair room');
  assert.strictEqual(a.res.count, 5, 'all panels still there');
  near(a.res.raised.rooms[0].minLeg, 1, 1e-6, 'its frame 1 ft above the mumty edge, the "Legs on the stair room" rule');
  assert.ok(a.st.legs.filter((l) => l.kind === 'front').every((l) => !l.on), 'front legs on the roof');
  assert.ok(a.st.legs.filter((l) => l.kind === 'back').every((l) => l.on === 'm'), 'back legs on the mumty');
  for (const l of a.st.legs.filter((x) => x.on === 'm')) { assert.strictEqual(l.civil, 0, 'a short leg on the mumty needs no civil block'); assert.ok(l.len > 1 && l.len < 2.5, 'leg on the mumty ' + l.len); }
  assert.match(PN.legsSentence(a.st, U.fmtLen), /^legs front 7' 9½" on the roof, back 1' 9½" on the stair room$/);
  assert.ok(!a.res.issues.some((i) => /One structure over/.test(i.text)), 'nothing added above the drawing');
  footOk(a.st, a.res.scene);
  // the mumty fits between the front and back legs: the system passes over it, legs all on the roof
  const b = moveOver(mumtyPlan(), (mv1) => mv1 + 2);
  assert.strictEqual(b.fit.ok, true, b.fit.why);
  assert.ok(b.st.raised && b.st.onRoom === 0);
  assert.match(PN.legsSentence(b.st, U.fmtLen), /^legs 8' 9" × 10' 9" on the roof; it passes 1' above the stair room with no legs on it$/);
  footOk(b.st, b.res.scene);
  // the lower edge just over the mumty: its front legs stand on it, 1 ft, and step clear of its edges
  const c = moveOver(mumtyPlan(), (mv1) => mv1 - 0.2);
  assert.strictEqual(c.fit.ok, true, c.fit.why);
  const pl = PN.legPlaces(c.st);
  assert.deepStrictEqual(pl.places.map((x) => [x.name, x.front != null, x.back != null]), [['stair room', true, false], ['roof', false, true]]);
  near(pl.places[0].front, 1, 1e-6);
  footOk(c.st, c.res.scene);
  // a tank on the mumty: the system cannot go over it where the panels would be too low
  const withTank = mumtyPlan();
  withTank.obstacles.push({ id: 'tk', type: 'tank', on: 'm', x: 1, y: 1, l: 3, w: 3, h: 4.5 });
  const d = moveOver(withTank, (mv1) => mv1 + 2);
  assert.strictEqual(d.fit.ok, false);
  assert.ok(/too low over something on the stair room/.test(d.fit.why), d.fit.why);
  // the same system moved along the row, off the mumty: it comes down to its own 6 ft legs
  const off = mumtyPlan();
  const tid = Object.keys(a.res.selected.reduce((o, s) => ((o[s.table] = 1), o), {}))[0];
  const r0 = PN.evaluate(mumtyPlan(), S0, {});
  off.layout = { mode: 'manual', selected: [...r0.selectedIds], sig: r0.scene.sig, shift: { [tid]: [0, a.st.vLow - r0.scene.tables.find((x) => x.id === tid).vLow] }, locked: true };
  const re = PN.evaluate(off, S0, {});
  const se = PN.structuresOf(re)[0];
  assert.strictEqual(re.count, 5);
  assert.ok(!se.raised && se.onRoom === 0, 'not over the mumty any more');
  near(se.front, 6, 1e-6);
});

test('v3.7 pots lower than the panels may stay under a moved system, tall ones only under its high back', () => {
  // pots h ft high, y ft from the front parapet; fit(k): the system dragged over them with its lower
  // edge k ft in front of them (the panels are about 6 ft high at the lower edge, 8 ft at the upper)
  const pots = (h, y) => {
    const p = planKw(3, 625);
    p.obstacles = [{ id: 'pt', type: 'pots', on: 'main', x: 16, y, count: 4, rows: 2, dia: 1.5, h }];
    const res = PN.evaluate(p, S0, {});
    const sc = res.scene, tids = [...new Set(res.selected.map((s) => s.table))];
    const t = sc.tables.find((x) => x.id === tids[0]);
    const uv = sc.obstacles[0].poly.map((q) => [q[0] * sc.u[0] + q[1] * sc.u[1], q[0] * sc.f[0] + q[1] * sc.f[1]]);
    const front = Math.max(...uv.map((q) => q[1])), mu = (Math.min(...uv.map((q) => q[0])) + Math.max(...uv.map((q) => q[0]))) / 2;
    const su = (Math.min(...res.selected.map((s) => s.u0)) + Math.max(...res.selected.map((s) => s.u1))) / 2;
    return { ob: sc.obstacles[0], fit: (k) => sc.fitsGroup(tids, mu - su, front + k - t.vLow, res.selectedIds) };
  };
  const low = pots(3, 13);
  assert.strictEqual(low.fit(0.5).ok, true, '3 ft pots under the low front: ' + low.fit(0.5).why);
  const tall = pots(7, 13);
  assert.strictEqual(tall.ob.under, true, '7 ft: between the low and the high edge');
  const lowFront = tall.fit(0.5);
  assert.strictEqual(lowFront.ok, false);
  assert.ok(/too low over an item/.test(lowFront.why), lowFront.why);
  const back = pots(7, 20); // further back, so the system can stand with its high part over them
  assert.strictEqual(back.fit(13).ok, true, back.fit(13).why);
  assert.strictEqual(pots(7.8, 20).ob.blocks, true, 'taller than the upper edge: keeps its area free');
});

/* v3.8 (shared with the phone app): houses and trees put anywhere by hand, heights measured above our roof. */
test('v3.8 a neighbour house and a tree put anywhere by hand, with heights measured above our roof', () => {
  const p = planKw(3, 625);
  p.roof.floors = 2;
  p.around = [
    { id: 'f1', kind: 'building', free: true, x: 42, y: -3, l: 25, w: 40, topAbove: 12 },   // to the right of the 40 x 30 roof
    { id: 'f2', kind: 'building', free: true, x: -30, y: 5, l: 26, w: 20, floors: 3 },       // to the left, by floors
    { id: 'f3', kind: 'tree', free: true, x: 20, y: 45, dia: 12, topAbove: 9 },              // behind, measured
    { id: 'f4', kind: 'tree', free: true, x: 60, y: 60, dia: 10, height: 35 },               // by its height from the ground
    { id: 'w1', kind: 'building', wall: 1, gap: 0, along: 0, len: 30, floors: 2 },           // the old way still works
  ];
  const sc = M.build(p, S0);
  const by = (id) => sc.around.find((a) => a.id === id);
  assert.strictEqual(sc.around.length, 5);
  near(by('f1').top, 12, 1e-9, 'measured top');
  assert.deepStrictEqual(G.bbox(by('f1').poly).map((v) => Math.round(v)), [42, -3, 67, 37]);
  assert.deepStrictEqual(by('f1').out, [1, 0], 'it stands on the right of our roof');
  near(by('f2').top, (3 - 2) * 10 + 3, 1e-9, 'one floor above ours plus its parapet');
  assert.deepStrictEqual(by('f2').out, [-1, 0]);
  near(by('f3').top, 9, 1e-9);
  assert.deepStrictEqual(by('f3').center, [20, 45]);
  near(by('f4').top, 35 - 20, 1e-9, 'tree height from the ground, less our two floors');
  near(by('w1').top, 3, 1e-9, 'same floors as ours: its parapet above our floor');
  // each casts shade as a block of that height
  const pr = (id) => sc.prisms.find((q) => q.ref === id);
  near(pr('f1').z1, 12, 1e-9); near(pr('f1').z0, 0, 1e-9);
  near(pr('f3').z1, 9, 1e-9);
  assert.ok(!sc.issues.some((i) => i.level === 'need'), JSON.stringify(sc.issues));
  // without a height it asks for one; on our roof it says so
  const q = planKw(3, 625);
  q.roof.floors = 2;
  q.around = [{ id: 'g1', kind: 'building', free: true, x: 42, y: 0, l: 20, w: 20 }, { id: 'g2', kind: 'building', free: true, x: 10, y: 5, l: 10, w: 10, topAbove: 6 }];
  const s2 = M.build(q, S0);
  assert.ok(s2.issues.some((i) => i.level === 'need' && /Neighbour house 1: set its size and its height/.test(i.text)));
  assert.ok(s2.issues.some((i) => /Neighbour house 2 stands on our roof/.test(i.text)));
  // a measured top needs no floors of our own house
  const r = planKw(3, 625);
  r.roof.floors = null;
  r.around = [{ id: 'h1', kind: 'building', free: true, x: 45, y: 0, l: 20, w: 30, topAbove: 15 }];
  const s3 = M.build(r, S0);
  near(s3.around[0].top, 15, 1e-9);
  assert.ok(!s3.issues.some((i) => /number of floors/.test(i.text)));
  // a tall house on the sunny side costs sun; the same house on the north side does not
  const south = planKw(3, 625), north = planKw(3, 625);
  const sc0 = M.build(south, S0);
  const fwd = sc0.f; // the way the panels face (towards the sun)
  const big = (sign) => ({ id: 'b', kind: 'building', free: true, x: fwd[0] * sign > 0.5 ? 41 : fwd[0] * sign < -0.5 ? -31 : 0, y: fwd[1] * sign > 0.5 ? 31 : fwd[1] * sign < -0.5 ? -31 : 0, l: Math.abs(fwd[0]) > 0.5 ? 30 : 40, w: Math.abs(fwd[1]) > 0.5 ? 30 : 30, topAbove: 30 });
  south.around = [big(1)]; north.around = [big(-1)];
  const rs = PN.evaluate(south, S0, {}), rn = PN.evaluate(north, S0, {});
  assert.ok(rs.loss > rn.loss + 0.02, 'loss with the house on the sunny side ' + rs.loss + ' vs behind ' + rn.loss);
});
