/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved. */
/* The engine of the Blocks app: lengths in mm, the site stacked, tables and their fit, the shade,
   the panels placed by themselves.   node --test roof/test/blocks.test.js */
const test = require('node:test');
const assert = require('node:assert');
for (const f of ['units', 'geo', 'sun', 'kit', 'plan', 'solar', 'shade', 'layout', 'report']) require('../www/js/engine/' + f + '.js');
const { units: U, geo: G, plan: PL, solar: SO, shade: SH, layout: LY, report: R } = globalThis.RP;
const RP = globalThis.RP;
// the older tests are about a structure cut on site (raised 6 x 8); the kit has its own tests below
const S = PL.mergeDeep(PL.SETTINGS, { structure: { kind: 'raised' } });
const SK = PL.mergeDeep(PL.SETTINGS, {});
const near = (a, b, tol, msg) => assert.ok(Math.abs(a - b) <= tol, (msg || '') + ' ' + a + ' vs ' + b);

test('lengths: the pad units to mm and back', () => {
  assert.equal(U.parse("12'6", 'ft'), 3810);
  assert.equal(U.parse('12', 'ft'), 3658);
  assert.equal(U.parse("12'6½", 'ft'), 3823);
  assert.equal(U.parse("0'6", 'ft'), 152);
  assert.equal(U.parse("12'13", 'ft'), null);
  assert.equal(U.parse('3810', 'mm'), 3810);
  assert.equal(U.parse('3.81', 'm'), 3810);
  assert.equal(U.any('3.81 m'), 3810);
  assert.equal(U.any("12' 6\""), 3810);
  assert.equal(U.ft(3810), "12' 6\"");
  assert.equal(U.ft(3048), "10'");
  assert.equal(U.mm(3810), '3,810');
  assert.equal(U.inUnit(3810, 'ft'), "12'6");
});

test('geometry: inset, inside, clip', () => {
  const sq = [[0, 0], [1000, 0], [1000, 1000], [0, 1000]];
  const i = G.inset(sq, 100);
  assert.deepEqual(G.round(i), [[100, 100], [900, 100], [900, 900], [100, 900]]);
  assert.equal(G.inset(sq, 600), null);
  assert.ok(G.inside([[100, 100], [200, 100], [200, 200], [100, 200]], sq));
  assert.ok(!G.inside([[900, 100], [1100, 100], [1100, 200], [900, 200]], sq));
  const L = [[0, 0], [2000, 0], [2000, 1000], [1000, 1000], [1000, 2000], [0, 2000]];
  assert.ok(G.inset(L, 100), 'an L shape insets');
  assert.ok(!G.inside([[1100, 1100], [1900, 1100], [1900, 1900], [1100, 1900]], L), 'the notch of an L is outside');
  near(Math.abs(G.area(G.clipConvex(L, sq))), 1e6, 1);
});

test('the site: blocks stand on blocks', () => {
  const p = PL.samplePlan(S);
  const W = PL.world(p, S);
  const house = W.house;
  assert.equal(house.label, 'House');
  assert.equal(house.z1, 6400, 'two floors of 3,200');
  const mumty = W.list.find((w) => w.kind === 'mumty' && w.own);
  assert.equal(mumty.z0, 6400);
  assert.equal(mumty.z1, 8800);
  const tank = W.list.find((w) => w.kind === 'tank' && w.parent === mumty.id);
  assert.equal(tank.z0, 8800, 'the tank stands on the mumty');
  assert.ok(tank.own, 'a tank on our mumty is ours');
  const n1 = W.list.find((w) => w.label === 'Neighbour 1');
  assert.equal(n1.z1, 12800);
  assert.ok(!n1.own);
  const ntank = W.list.find((w) => w.kind === 'tank' && !w.own);
  assert.ok(ntank.z0 > 12800, 'their tank on their mumty');
  // a loop is cut
  const q = PL.clone(p);
  q.blocks.find((b) => b.id === house.id).on = tank.id;
  assert.doesNotThrow(() => PL.world(q, S));
});

test('stretching a wall and typing a length keep a rectangle square', () => {
  const pts = [[0, 0], [9000, 0], [9000, 12000], [0, 12000]];
  const a = PL.stretchPts(pts, 1, 500);
  assert.deepEqual(a, [[0, 0], [9500, 0], [9500, 12000], [0, 12000]]);
  const b = PL.edgeLenPts(pts, 0, 10000);
  assert.deepEqual(b, [[0, 0], [10000, 0], [10000, 12000], [0, 12000]]);
  const c = PL.edgeLenPts(pts, 1, 11000);
  assert.deepEqual(c, [[0, 0], [9000, 0], [9000, 11000], [0, 11000]]);
  assert.ok(PL.isRect(c));
});

function flatSite(o) {
  const p = PL.newPlan(S, { l: o.l || 8000, w: o.w || 12000, floors: 1, faces: 180 });
  p.blocks[0].par = o.par === false ? null : { h: 900, t: 150 };
  p.solar.target = o.target || { panels: 6 };
  return p;
}

test('a table keeps the wall gap from the inside face of the parapet', () => {
  const p = flatSite({});
  const W = PL.world(p, S);
  const t = SO.makeTable(p, p.blocks[0].id, [4000, 6000], 0, 2, 3);
  p.tables.push(t);
  let g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(g.fit.ok, g.fit.why);
  near(g.Wu, 3 * 1134 + 2 * 20, 0.5);
  near(g.tiltDeg, 7.66, 0.05, 'two rows on 6 x 8 legs');
  // push it to the left wall: inside face at 150, gap 300, so its edge may come to x = 450
  const half = g.Wu / 2;
  t.cx = Math.round(450 + half - 1);
  g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(!g.fit.ok);
  assert.match(g.fit.why, /wall 4/);
  t.cx = Math.round(450 + half + 1);
  g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(g.fit.ok, g.fit.why);
  // off the roof
  t.cx = -2000;
  g = SO.build(p, PL.world(p, S), S)[0];
  assert.match(g.fit.why, /Off the roof/);
});

test('a raised table over the mumty lifts itself, its legs stand on the mumty or step aside', () => {
  const p = flatSite({});
  const h = p.blocks[0];
  const W0 = PL.world(p, S);
  const mumty = PL.makeBlock(p, 'mumty', [2000, 6000], { on: h.id, l: 2500, w: 2000 });
  p.blocks.push(mumty);
  const t = SO.makeTable(p, h.id, [2700, 6000], 0, 2, 3);
  p.tables.push(t);
  const g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(g.fit.ok, g.fit.why);
  assert.ok(g.dz > 0, 'lifted');
  assert.ok(g.fit.over.some((w) => w.kind === 'mumty'));
  // over the front edge of the mumty (y = 5000) the underside clears its top by 300
  const v = g.local([2000, 5000])[1];
  const under = SO.under(g, v, g.dz);
  near(under, 3200 + 2400 + 300, 2, 'clears the mumty by 300');
  // a tank where a leg would go: the pair steps along
  const tank = PL.makeBlock(p, 'tank', [0, 0], { on: h.id });
  const leg = g.legs[0];
  tank.cx = Math.round(leg.x); tank.cy = Math.round(leg.y); tank.d = 500; tank.h = 600;
  p.blocks.push(tank);
  const g2 = SO.build(p, PL.world(p, S), S)[0];
  if (g2.fit.ok) for (const L of g2.legs) assert.ok(Math.hypot(L.x - tank.cx, L.y - tank.cy) > 250 + 140, 'no leg on the tank');
  else assert.match(g2.fit.why, /tank|leg/i);
  // a low table cannot go over the mumty
  p.tables[0].kind = 'low'; p.tables[0].front = 305; p.tables[0].back = 914;
  const g3 = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(!g3.fit.ok);
});

test('shade: a 1 m pole in Agra on 21 December throws 2.64 m at 9 am', () => {
  const p = flatSite({ l: 20000, w: 20000, par: false });
  const pole = PL.makeBlock(p, 'pole', [10000, 10000], { on: p.blocks[0].id, h: 1000, d: 20 });
  pole.d = 20;
  p.blocks.push(pole);
  const W = PL.world(p, S);
  const cs = SH.casters(W, []);
  const sun = SH.sunAt(S.location, 180, '12-21', 9);
  near(sun.el, 20.7, 0.2);
  const dir = [-sun.s[0], -sun.s[1]], l = Math.hypot(dir[0], dir[1]);
  const top = W.house.top;
  const at = (d) => [10000 + (dir[0] / l) * d, 10000 + (dir[1] / l) * d, top + 1];
  assert.ok(SH.blocked(at(2500), sun.s, cs), 'in its shadow at 2.5 m');
  assert.ok(!SH.blocked(at(2800), sun.s, cs), 'clear at 2.8 m');
});

test('the panels are placed by themselves, with the sun and no winter shade', async () => {
  const p = PL.samplePlan(S);
  p.solar.target = { kw: 3 };
  const r = await LY.place(p, S);
  assert.equal(r.placed, 6, JSON.stringify(r));
  const res = R.evaluate(p, S);
  assert.equal(res.count, 6);
  assert.ok(res.ours.every((g) => g.fit.ok), res.ours.map((g) => g.fit.why).join());
  R.shadeOf(p, S, res);
  // 3.48 kW: about 5,200 units with no shade; the tall neighbours take some of it
  assert.ok(res.units > 3500 && res.units < 5300, 'units a year ' + res.units);
  assert.ok(res.shade.score > 0.8 && res.shade.score <= 1);
  const msg = R.message(p, S, res);
  assert.match(msg, /3\.48 kW, 6 panels of 580 W/);
  // all that fit on a plain roof makes more
  const q = flatSite({ target: null });
  q.solar.target = null;
  const r2 = await LY.place(q, S);
  assert.ok(r2.placed >= 12, 'all that fit: ' + r2.placed);
  const res2 = R.evaluate(q, S);
  assert.ok(res2.ours.every((g) => g.fit.ok));
  // an odd count leaves one spot empty at an end
  const z = flatSite({ target: { panels: 5 } });
  await LY.place(z, S);
  const rz = R.evaluate(z, S);
  assert.equal(rz.count, 5);
  assert.equal(z.tables[0].skip.length, 1);
});

test('a size too big for one table is split', async () => {
  const p = PL.newPlan(S, { l: 5000, w: 14000, floors: 1, faces: 180 });
  p.blocks[0].par = { h: 900, t: 150 };
  p.solar.target = { panels: 12 };
  const r = await LY.place(p, S);
  assert.equal(r.placed, 12, JSON.stringify(r));
  assert.ok(p.tables.filter((t) => t.ours).length >= 2);
  const res = R.evaluate(p, S);
  assert.ok(res.ours.every((g) => g.fit.ok), res.ours.map((g) => g.fit.why).join());
});

test('an old plan (the app before the blocks) is read into blocks', async () => {
  // the old engine in its own RP
  const keep = globalThis.RP;
  globalThis.RP = {};
  const load = (f) => { const p = require.resolve(f); delete require.cache[p]; require(p); };
  for (const f of ['../www/js/v4/geom.js', '../www/js/engine/sun.js', '../www/js/v4/units.js', '../www/js/v4/plan.js', '../www/js/v4/model.js']) load(f);
  const O = globalThis.RP;
  globalThis.RP = keep;
  load('../www/js/v4/convert.js');
  const old = O.plan.samplePlan();
  const p = globalThis.RP.v4.fromOld(old, O, S);
  PL.normalise(p, S);
  const W = PL.world(p, S);
  assert.equal(W.house.kind, 'house');
  const sc = O.model.build(old, O.plan.DEFAULT_SETTINGS);
  near(W.house.area, Math.abs(O.geom.area(sc.outerPoly || sc.roofPoly)) * 304.8 * 304.8, 5e4, 'the same house area');
  assert.ok(W.list.filter((w) => w.parent === W.house.id).length >= 2, 'things on the roof');
  const mumty = W.list.find((w) => w.kind === 'mumty');
  assert.ok(mumty && mumty.parent === W.house.id);
  // the front wall is wall 1, facing the same way
  assert.equal(p.site.faces, old.roof.aFaces);
  near(W.frontAngle, 0, 0.01);
  // panels placed again
  await LY.place(p, S);
  const res = R.evaluate(p, S);
  assert.ok(res.count > 0 && res.ours.every((g) => g.fit.ok), res.ours.map((g) => g.fit.why).join());
});

test('the duct (tattar): legs may stand on its cover, not in an open one', () => {
  const p = flatSite({});
  const h = p.blocks[0];
  const t = SO.makeTable(p, h.id, [4000, 6000], 0, 2, 3);
  p.tables.push(t);
  const g0 = SO.build(p, PL.world(p, S), S)[0];
  const leg = g0.legs[0];
  const duct = PL.makeBlock(p, 'duct', [Math.round(leg.x), Math.round(leg.y)], { on: h.id, l: 900, w: 900 });
  assert.equal(duct.cover, 'tattar');
  assert.equal(duct.kerb, 0);
  p.blocks.push(duct);
  let g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(g.fit.ok, g.fit.why);
  assert.ok(g.legs.some((L) => Math.hypot(L.x - leg.x, L.y - leg.y) < 1), 'a leg stands on the tattar where it was');
  duct.cover = 'open';
  g = SO.build(p, PL.world(p, S), S)[0];
  assert.ok(g.fit.ok ? g.legs.every((L) => !RP.geo.inPoly(duct.pts, L.x, L.y)) : /leg/.test(g.fit.why), 'no leg in an open duct');
});

/* ---------- the prefabricated kit, the panels, walls of their own height, chajjas, Draw ---------- */
require('../www/js/engine/shapefit.js');
const K = RP.kit, SF = RP.shapefit;
const B = { L: 2382, W: 1134, T: 35 };     // the panel ASK draws: Waaree, Adani and Premier G12R

test('the kit: tilt, heights and reach as on the dealer drawing', () => {
  const g = K.geom(K.KIT, '2x3', B, { h: 300 });
  near(g.tiltDeg, 12.39, 0.01, 'tilt');
  near(g.lowEdge, 1976, 1, 'low edge'); near(g.topEdge, 3036, 1, 'top edge');
  near(g.pastFront, 990, 1, 'glass past the front column'); near(g.pastBack, 956, 1, 'past the back column');
  assert.equal(g.rowGap, 18);
  const a = K.geom(K.KIT, '2x3', { L: 2278, W: 1134, T: 35 }, { h: 300 });
  assert.equal(a.rowGap, 122); near(a.lowEdge, 1987, 1); near(a.topEdge, 3025, 1);
  // a taller civil block lifts everything by the same amount
  near(K.geom(K.KIT, '2x3', B, { h: 450 }).topEdge - g.topEdge, 150, 0.01);
  // a panel too long for the two purlin pairs is refused
  assert.ok(K.geom(K.KIT, '2x3', { L: 2465, W: 1134, T: 35 }, {}).bad);
});

test('the kit: panels across follow the panel width', () => {
  assert.deepEqual(['2x3', '2x4', '2x5'].map((k) => K.across(K.KIT, k, 1134)), [3, 4, 5]);
  assert.deepEqual(['2x3', '2x4', '2x5'].map((k) => K.across(K.KIT, k, 1303)), [2, 3, 4]);
  const gr = K.groups();
  assert.equal(gr.length, 3);
  assert.equal(gr[0].label, '2382 × 1134');                 // the size most of our panels share
  assert.equal(gr[0].panels.length, 3);
});

test('the kit: the material list equals both invoices', () => {
  const list = (t) => K.bomSum(Object.entries(t).flatMap(([k, n]) => Array.from({ length: n }, () => K.bom(K.KIT, k, { panels: K.slots(K.KIT, k, 1134) }))));
  const h = list({ '2x5': 8, '2x4': 8, '2x3': 20 });
  assert.deepEqual(h.columns, { 1800: 88, 2400: 88 });
  assert.deepEqual(h.purlins, { 2470: 64, 3050: 64, 3630: 80 });
  assert.deepEqual(h.rear, { 2440: 20, 2500: 16, 2575: 16 });
  assert.equal(h.rafters, 88); assert.equal(h.side, 88);
  assert.equal(h.m10, 1336); assert.equal(h.m8, 1312);     // ordered 1400 and 1350
  const z = list({ '2x5': 10, '2x3': 20 });
  assert.deepEqual(z.columns, { 1800: 70, 2400: 70 });
  assert.deepEqual(z.purlins, { 3050: 80, 3630: 80 });
  assert.deepEqual(z.rear, { 2440: 20, 2500: 20 });
  assert.equal(z.m10, 1060); assert.equal(z.m8, 1040);
  assert.deepEqual(K.mixes(K.KIT, 'hdg', 1134, 14)[0].sizes, ['2x4', '2x3']);
  assert.deepEqual(K.mixes(K.KIT, 'zam', 1134, 8)[0].sizes, ['2x5']);
});

/* a house l x w with one parapet height, the panel ASK draws, one 2x3 with its middle at (cx, cy) */
function kitSite(l, w, parH, at, edit) {
  const plan = PL.newPlan(SK, { l, w, floors: 1, faces: 180 });
  Object.assign(plan.solar, B, { watt: 620 });
  const house = plan.blocks[0];
  if (parH) house.par = { h: parH, t: 130 };
  if (edit) edit(plan, house);
  const t = SO.makeTable(plan, house.id, at, 0, null, null, '2x3');
  plan.tables.push(t);
  const res = R.evaluate(plan, SK);
  return { plan, res, g: res.tables[0], house };
}
const KG = K.geom(K.KIT, '2x3', B, { h: 300 });
const cyFor = (frontColY) => frontColY - KG.vF;      // the table's middle for a front column at y

test('a kit table by a low wall: its glass passes over it, and that is told', () => {
  // front blocks against a 700 wall: the column 280 from the outside of the wall
  const { g } = kitSite(8000, 12000, 700, [4000, cyFor(280)]);
  assert.ok(g.fit.ok, g.fit.why);
  assert.equal(g.kind, 'prefab'); assert.equal(g.count, 6); assert.equal(g.legs.length, 4);
  near(g.fit.out[0].mm, 710, 3, 'outside the house');
  assert.equal(g.fit.out[0].i, 0);
  near(g.fit.walls[0].above, 1282, 5, 'above the wall');   // the rafter is what is lowest over the wall
  assert.match(SO.fitText(g), /^Fits\. Panels overhang wall 1 by 7\d\d mm, clearance 1,2\d\d mm/);
  // standing back so the glass ends inside the wall: nothing to tell
  const b = kitSite(8000, 12000, 700, [4000, cyFor(1300)]).g;
  assert.ok(b.fit.ok); assert.equal(b.fit.out.length, 0); assert.equal(b.fit.walls.length, 0);
});

test('a kit table by a high wall must stand back', () => {
  let g = kitSite(8000, 12000, 2200, [4000, cyFor(280)]).g;
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /Wall 1 is too high to pass over/);
  g = kitSite(8000, 12000, 2200, [4000, cyFor(130 + 990 + 100)]).g;        // glass 100 from the wall
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /Too close to wall 1/);
  g = kitSite(8000, 12000, 2200, [4000, cyFor(130 + 990 + 320)]).g;
  assert.ok(g.fit.ok, g.fit.why);
});

test('each wall its own parapet: the front low, the others high', () => {
  const { g, res, house } = kitSite(8000, 12000, 2200, [4000, cyFor(280)], (plan, h) => { h.par.hs = [700, null, null, null]; });
  const w = res.W.by.get(house.id);
  assert.deepEqual(w.par.edges.map((e) => e.h), [700, 2200, 2200, 2200]);
  assert.ok(g.fit.ok, g.fit.why);
  // no parapet on the front wall: the roof runs to the edge there
  const w2 = kitSite(8000, 12000, 900, [4000, 6000], (plan, h) => { h.par.hs = [0, null, null, null]; }).res.W.by.get(house.id) || null;
  const s2 = kitSite(8000, 12000, 900, [4000, 6000], (plan, h) => { h.par.hs = [0, null, null, null]; });
  const inner = s2.res.W.by.get(s2.house.id).inner;
  near(Math.min(...inner.map((q) => q[1])), 0, 0.5); near(Math.min(...inner.map((q) => q[0])), 130, 0.5);
  // the casters carry one wall prism per wall with a parapet
  const cs = SH.casters(s2.res.W, []);
  assert.equal(cs.filter((c) => c.z1 > 3200 + 800).length, 3);
});

test('a civil block may not stand on a wall, a tank, a duct or a kept free area', () => {
  let g = kitSite(8000, 12000, 700, [4000, cyFor(240)]).g;                     // 40 on the wall
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /Front block \d is 40 mm on wall 1/);
  const put = (kind, o) => kitSite(8000, 12000, 700, [4000, 6000], (plan, h) => { plan.blocks.push(PL.makeBlock(plan, kind, [4000 - 1090, 6000 + KG.vF], Object.assign({ on: h.id }, o || {}))); }).g;
  g = put('tank'); assert.ok(!g.fit.ok); assert.match(g.fit.why, /Front block 1 is on the tank/);
  g = put('duct'); assert.ok(!g.fit.ok); assert.match(g.fit.why, /is on the duct/);
  g = put('free'); assert.ok(!g.fit.ok); assert.match(g.fit.why, /keep free area/);
});

test('things under a kit table need room below the steel', () => {
  const mid = (kind, o) => kitSite(8000, 12000, 700, [4000, 6000], (plan, h) => { plan.blocks.push(PL.makeBlock(plan, kind, [4000, 6000], Object.assign({ on: h.id }, o || {}))); }).g;
  let g = mid('box', { l: 600, w: 600, h: 1500 });
  assert.ok(g.fit.ok, g.fit.why); assert.equal(g.fit.over.length, 1);
  g = mid('box', { l: 600, w: 600, h: 2300 });
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /box|thing/i);
  // a tall thing right behind a back column, between the back columns: the rear bracing
  g = kitSite(8000, 12000, 700, [4000, 6000], (plan, h) => { plan.blocks.push(PL.makeBlock(plan, 'box', [4000, 6000 + KG.vB + 30], { on: h.id, l: 300, w: 100, h: 1900 })); }).g;
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /rear bracing/);
});

test('a chajja on a side of a mumty is a slab of its own: for the fit and for the shade', () => {
  const site = kitSite(8000, 12000, 700, [4000, 5000], (plan, h) => {
    const m = PL.makeBlock(plan, 'mumty', [4000, 10500], { on: h.id, l: 3000, w: 2500, h: 3000 });
    m.ch = { out: 600, t: 100, down: 0, es: [true, false, false, false] };       // its front wall only
    plan.blocks.push(m);
  });
  const W = site.res.W;
  assert.equal(W.extra.length, 1);
  const c = W.extra[0];
  assert.equal(c.label, 'Chajja of the mumty'); near(c.z1, 3200 + 3000, 1); near(c.h, 100, 0.1);
  near(Math.min(...c.poly.map((q) => q[1])), 10500 - 1250 - 600, 1);
  assert.ok(SH.casters(W, []).some((x) => x.id === c.id));
  // every side: four slabs that meet at the corners
  site.plan.blocks[1].ch.es = null;
  assert.equal(PL.world(site.plan, SK).extra.length, 4);
  // a table whose top edge would run into the slab is stopped (a lower slab it would pass over)
  const t = site.plan.tables[0];
  t.cy = 10500 - 1250 - 600 - KG.Dv / 2 + 300;
  const g = R.evaluate(site.plan, SK).tables[0];
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /chajja of the mumty/);
});

test('glass may never be over a neighbour', () => {
  const g = kitSite(8000, 12000, 700, [4000, cyFor(280)], (plan) => { const n = PL.makeBlock(plan, 'neighbour', [4000, -3000], { l: 8000, w: 6000, floors: 1 }); plan.blocks.push(n); }).g;
  assert.ok(!g.fit.ok); assert.match(g.fit.why, /^Overhangs Neighbour/);
});

test('trees and towers: the shape decides the shadow, leaves and lattice stop a share of the sun', async () => {
  const make = (add) => {
    const plan = PL.newPlan(SK, { l: 9000, w: 12000, floors: 1, faces: 180 });
    Object.assign(plan.solar, B, { watt: 580, target: { kw: 3 } });
    plan.tables.push(SO.makeTable(plan, plan.blocks[0].id, [4500, 4000], 0, null, null, '2x3'));
    if (add) add(plan);
    const res = R.evaluate(plan, SK);
    R.shadeOf(plan, SK, res);
    return res.shade;
  };
  const tree = (o) => (plan) => { const b = PL.makeBlock(plan, 'tree', [4500, -3500], { d: 7000, h: 12000 }); Object.assign(b, o); plan.blocks.push(b); };
  const open = make(null), dense = make(tree({})), thin = make(tree({ leaves: 'thin' })), palm = make(tree({ form: 'palm', trunk: 10000, d: 3500 }));
  assert.ok(open.score > 0.995 && open.decPanels === 0);
  assert.ok(dense.decPanels > 0 && dense.score < thin.score && thin.score < open.score, [dense.score, thin.score, open.score].join(' '));
  assert.equal(thin.decPanels, 0);                       // under half the sun stopped: not counted as in shade, but the units are less
  assert.ok(palm.score > dense.score);                   // a bare trunk with a small crown at the top
  // a crown of each form: the tall one is leaves from near the ground, the palm only at the top
  assert.ok(PL.treeOf({ form: 'tall', trunk: 500, d: 2500 }, 9000).slices[0].z0 === 500);
  assert.ok(PL.treeOf({ form: 'palm', trunk: 99999, d: 3000 }, 10000).trunk <= 9200);
  assert.ok(PL.treeOf({ form: 'wide', d: 9000 }, 10000).slices[0].r > PL.treeOf({ form: 'wide', d: 9000 }, 10000).slices[5].r);
  // a lattice tower to the south: a thin net of shadow, a single pole: a full narrow one
  const tower = (o) => (plan) => { const b = PL.makeBlock(plan, 'tower', [4500, -6000], { h: 30000 }); Object.assign(b, o); plan.blocks.push(b); };
  const lat = make(tower({})), mono = make(tower({ form: 'mono', d: 900, top: 450 }));
  assert.equal(lat.decPanels, 0); assert.ok(lat.score < open.score && lat.score > dense.score, lat.score + ' ' + open.score);
  assert.ok(mono.score < open.score);
  const tw = PL.towerOf({ d: 3000, top: 900 }, 30000);
  assert.equal(tw.form, 'lattice'); assert.ok(tw.parts[0].op === 0.6 && tw.parts[1].op === 0.25 && tw.parts[1].w === 3000);
});

test('sets joined by their purlins: frames, bracing, places, what the store gives', () => {
  const kit = K.KIT;
  // two 3 kW sets: purlins 3,630 + 3,630 lapped 150; the columns at the joint stand 725 + 725 - 150 apart
  const z = K.sizeOf(kit, '2x3+2x3');
  assert.deepEqual(z.J, [2180, 1300, 2180]); assert.equal(K.lineOf(kit, '2x3+2x3'), 7110); assert.equal(z.kw, 6);
  assert.deepEqual([K.across(kit, '2x3+2x3', 1134), K.across(kit, '2x3+2x3', 1303)], [6, 5]);
  const g = K.geom(kit, '2x3+2x3', B, { h: 300 });
  assert.deepEqual(g.us, [-2830, -650, 650, 2830]); assert.equal(g.count, 12); near(g.topEdge, KG.topEdge, 0.01);
  const m = K.members(g);
  assert.deepEqual(m.filter((x) => x.type === 'rear').map((x) => [x.bay, x.nominal]), [[0, 2440], [2, 2440]]);   // none across the joint
  assert.equal(m.filter((x) => x.type === 'column').length, 8); assert.equal(m.filter((x) => x.type === 'purlin').length, 8);
  // the 4 kW set has its end columns 75 from the purlin ends: two of them share the frame at the joint
  assert.deepEqual(K.sizeOf(kit, '2x4+2x4').J, [2320, 2320, 2320, 2320]);
  assert.deepEqual(K.sizeOf(kit, '2x5+2x5').J, [2250, 2250, 1300, 2250, 2250]);
  // ends that do not match are not joined: the table would sit off its middle
  assert.equal(K.sizeOf(kit, '2x3+2x4'), null); assert.equal(K.joinKey(kit, ['2x3', '2x4']), null);
  // what the store gives is the two sets, with the bolts of the four purlin joints
  const b2 = K.bom(kit, '2x3+2x3', { panels: 10 }), b1 = K.bom(kit, '2x3', { panels: 0 });
  assert.equal(b2.rafters, 2 * b1.rafters); assert.deepEqual(b2.purlins, { 3630: 8 }); assert.equal(b2.m8, 10 * 4 + 4 * 4);
  // the choice for a system: the sets that add up to it first, joined before separate
  const first = (watt, kw) => K.options(kit, 'hdg', 1134, Math.ceil((kw * 1000) / watt - 1e-9), kw, 6)[0].tables;
  assert.deepEqual(first(620, 3), ['2x3']); assert.deepEqual(first(620, 5), ['2x5']);
  // 6 kW (Bharat, 6 Dec): with 600 W and up, 10 panels on one 5 kW set; below 600 W, 11 panels on two 3 kW sets joined
  assert.deepEqual(first(620, 6), ['2x5']); assert.deepEqual(first(600, 6), ['2x5']); assert.deepEqual(first(580, 6), ['2x3+2x3']);
  assert.deepEqual(K.options(kit, 'hdg', 1134, 10, 6, 6).slice(1, 3).map((o) => o.tables), [['2x3+2x3'], ['2x3', '2x3']], 'then two 3 kW sets joined, then two tables');
  assert.deepEqual(K.options(kit, 'zam', 1134, 10, 6, 6)[0].tables, ['2x5'], 'ZAM has the 5 kW set too');
  assert.deepEqual(first(620, 8), ['2x4+2x4']); assert.deepEqual(first(620, 10), ['2x5+2x5']);
  assert.deepEqual(K.options(kit, 'zam', 1134, 13, 8, 6)[0].tables, ['2x5+2x3']);
  // asked in panels, not kW: fewest empty places as before
  assert.deepEqual(K.options(kit, 'hdg', 1134, 10, null, 6)[0].tables, ['2x5']);
});

test('the kit placed by the app: sizes from the count, never past the house line', async () => {
  const plan = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(plan.solar, B, { watt: 620, target: { panels: 14 } });
  plan.blocks[0].par = { h: 900, t: 150 };
  const out = await LY.place(plan, SK, {});
  assert.equal(out.placed, 14);
  assert.deepEqual(plan.tables.map((t) => t.size).sort(), ['2x3', '2x4']);
  const res = R.evaluate(plan, SK);
  for (const g of res.ours) { assert.ok(g.fit.ok, g.fit.why); assert.equal(g.fit.out.length, 0); }
  // 600 W and up: a 3 kW system is 5 panels, on the 3 kW set with one place left empty
  const p5 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(p5.solar, B, { watt: 620, target: { kw: 3 } });
  const o5 = await LY.place(p5, SK, {});
  assert.equal(o5.placed, 5); assert.deepEqual(p5.tables.map((t) => t.size), ['2x3']); assert.equal(p5.tables[0].skip.length, 1);
  // the empty place in the middle of the front row (Bharat, 6 Dec): slot 1 is row 0 (front), column 1
  assert.deepEqual(p5.tables[0].skip, [1]);
  // more than one column of places left empty: 3 panels on the 3 kW set, and 11 on a 4 kW and a 3 kW set
  const p3 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(p3.solar, B, { watt: 620, target: { panels: 3 } });
  const o3 = await LY.place(p3, SK, {});
  assert.equal(o3.placed, 3); assert.equal(p3.tables[0].skip.length, 3); assert.equal(new Set(p3.tables[0].skip).size, 3);
  const p11 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(p11.solar, B, { watt: 580, target: { kw: 6 } });
  p11.solar.sets = ['2x3', '2x4'];
  const o11 = await LY.place(p11, SK, {});
  assert.equal(o11.placed, 11); assert.deepEqual(p11.tables.map((t) => t.size), ['2x4', '2x3']); assert.equal(p11.tables[1].skip.length, 3);
  // 6 kW (Bharat, 6 Dec): with 600 W and up, 10 panels on one 5 kW set, no place empty
  const p6 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(p6.solar, B, { watt: 620, target: { kw: 6 } });
  const f6 = await LY.place(p6, SK, {});
  assert.equal(f6.placed, 10); assert.deepEqual(p6.tables.map((t) => [t.size, t.skip]), [['2x5', []]]);
  // below 600 W, 11 panels: two 3 kW sets joined by their purlins into one table (5 Dec), the one empty
  // place in the middle of the front row of one set
  const P580 = { L: 2278, W: 1134, T: 35 };
  const j6 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(j6.solar, P580, { watt: 580, target: { kw: 6 } });
  const o6j = await LY.place(j6, SK, {});
  assert.equal(o6j.placed, 11); assert.deepEqual(j6.tables.map((t) => t.size), ['2x3+2x3']); assert.deepEqual(j6.tables[0].skip, [1]);
  const r6 = R.evaluate(j6, SK);
  assert.ok(r6.ours[0].fit.ok, r6.ours[0].fit.why); assert.equal(r6.ours[0].legs.length, 8);
  // picked by hand they stand as two tables; on a roof too narrow for the joined table the app takes two by itself
  j6.solar.sets = ['2x3', '2x3'];
  const o6 = await LY.place(j6, SK, {});
  assert.equal(o6.placed, 11); assert.deepEqual(j6.tables.map((t) => t.size), ['2x3', '2x3']);
  const n6 = PL.newPlan(SK, { l: 6400, w: 16000, floors: 1, faces: 180 });
  Object.assign(n6.solar, P580, { watt: 580, target: { kw: 6 } });
  const s6 = await LY.place(n6, SK, {});
  assert.equal(s6.placed, 11); assert.deepEqual(n6.tables.map((t) => t.size), ['2x3', '2x3']);
  assert.equal(n6.tables.reduce((a, t) => a + t.skip.length, 0), 1);
  // the one 5 kW set fits a roof where the joined 3 kW sets do not
  const w6 = PL.newPlan(SK, { l: 6400, w: 16000, floors: 1, faces: 180 });
  Object.assign(w6.solar, B, { watt: 620, target: { kw: 6 } });
  await LY.place(w6, SK, {});
  assert.deepEqual(w6.tables.map((t) => t.size), ['2x5']);
  // 1303 wide panels: the same frames carry 2, 3 and 4 across
  const p2 = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 });
  Object.assign(p2.solar, { L: 2384, W: 1303, T: 35, watt: 720, target: { panels: 8 } });
  const o2 = await LY.place(p2, SK, {});
  assert.equal(o2.placed, 8); assert.deepEqual(p2.tables.map((t) => t.size), ['2x5']);
});

test('empty places: the middle of each set by default, the front row or the end as Settings say', async () => {
  const one = (o) => { const p = PL.newPlan(SK, { l: 9000, w: 14000, floors: 1, faces: 180 }); Object.assign(p.solar, B, { watt: 620 }, o); return p; };
  // the front row, and the old way (whole columns from the end with less sun)
  const f5 = one({ target: { kw: 3 } });
  await LY.place(f5, Object.assign({}, SK, { emptyAt: 'front' }), {});
  assert.deepEqual(f5.tables[0].skip, [1]);
  const e5 = one({ target: { kw: 3 } });
  await LY.place(e5, Object.assign({}, SK, { emptyAt: 'end' }), {});
  assert.equal(e5.tables[0].skip.length, 1);
  assert.ok([0, 2, 3, 5].includes(e5.tables[0].skip[0]), 'at an end: ' + e5.tables[0].skip);
  // two empty places on one set: the whole middle column; on a 4 kW set the two middle places of the back row
  const g3 = { rows: 2, cols: 3, kg: null }, g4 = { rows: 2, cols: 4, kg: null };
  const flat = () => 0;
  assert.deepEqual(LY.emptyPlaces(g3, 1, flat, flat), [1], 'the front row when nothing is said');
  assert.deepEqual(LY.emptyPlaces(g3, 2, flat, flat, 'back'), [1, 4]);
  assert.deepEqual(LY.emptyPlaces(g4, 2, flat, flat, 'back'), [5, 6]);
  assert.deepEqual(LY.emptyPlaces(g4, 1, (i) => (i === 6 ? -1 : 0), flat, 'back'), [6], 'of the two middle places, the one with less sun');
  // a place in shade on 21 December stays empty before the middle one
  assert.deepEqual(LY.emptyPlaces(g3, 1, flat, (i) => (i === 3 ? 1 : 0), 'back'), [3]);
  // joined sets: one place each; wide panels over the joint make the table one set
  const kit = K.KIT, P = { L: 2278, W: 1134, T: 35 };
  const kj = K.geom(kit, '2x3+2x3', P, { h: 300 });
  const gj = { rows: 2, cols: kj.cols, kg: kj, pw: 1134, gapU: kit.panelGapX, Wu: kj.cols * 1134 + (kj.cols - 1) * kit.panelGapX };
  assert.deepEqual(LY.setsOf(gj), [[0, 1, 2], [3, 4, 5]]);
  assert.deepEqual(LY.emptyPlaces(gj, 2, flat, flat, 'back'), [7, 10]);
  const kw = K.geom(kit, '2x3+2x3', { L: 2384, W: 1303, T: 35 }, { h: 300 });
  const gw = { rows: 2, cols: kw.cols, kg: kw, pw: 1303, gapU: kit.panelGapX, Wu: kw.cols * 1303 + (kw.cols - 1) * kit.panelGapX };
  assert.deepEqual(LY.setsOf(gw), [[0, 1, 2, 3, 4]]);
  assert.deepEqual(LY.emptyPlaces(gw, 1, flat, flat, 'back'), [7]);
  // 4 kW sets share a frame at the joint: split there
  const k4 = K.geom(kit, '2x4+2x4', P, { h: 300 });
  const g44 = { rows: 2, cols: k4.cols, kg: k4, pw: 1134, gapU: kit.panelGapX, Wu: k4.cols * 1134 + (k4.cols - 1) * kit.panelGapX };
  assert.equal(LY.setsOf(g44).length, 2);
});

test('the coordinator\'s paper roof: one small pocket for a 2x3 facing south, none for the bigger tables', () => {
  // the paper has south up: the far end of the plan (y = 12810) is the south, so the front wall at y = 0 faces north
  const plan = PL.newPlan(SK, { l: 4380, w: 12810, floors: 1, faces: 0 });
  Object.assign(plan.solar, B, { watt: 620 });
  const h = plan.blocks[0];
  h.par = { h: 700, t: 130 };
  const add = (kind, x0, x1, y0, y1, hh) => plan.blocks.push(PL.makeBlock(plan, kind, [(x0 + x1) / 2, (y0 + y1) / 2], { on: h.id, l: x1 - x0, w: y1 - y0, h: hh }));
  add('mumty', 2670, 4380, 6320, 12810, 2300); add('mumty', 3130, 4380, 4950, 6320, 2280);
  add('box', 0, 1200, 2320, 4040, 550); add('ac', 0, 900, 1920, 2320, 550); add('ac', 0, 1100, 12310, 12810, 600);
  const W = PL.world(plan, SK), south = G.norm360(W.faces - 180);
  const r3 = LY.fitsHere(plan, SK, W, W.house, '2x3', south, []);
  assert.ok(r3.ok && !r3.out, JSON.stringify(r3));
  assert.ok(r3.playU <= 300 && r3.playV <= 500, 'a tight place: ' + r3.playU + ' x ' + r3.playV);
  // the place it gives does fit
  plan.tables.push(SO.makeTable(plan, h.id, r3.at, south, null, null, '2x3'));
  assert.ok(R.evaluate(plan, SK).tables[0].fit.ok);
  for (const size of ['2x4', '2x5']) {
    const r = LY.fitsHere(plan, SK, W, W.house, size, south, []);
    assert.ok(!r.ok); assert.match(r.why, /civil blocks need 4,[89]\d0 across, roof has 4,120/);
  }
  // facing east it fits only with glass outside the house, and that is said
  const e = LY.fitsHere(plan, SK, W, W.house, '2x3', G.norm360(W.faces - 90), []);
  assert.ok(e.ok && e.out > 0);
});

test('Draw: square walls close by themselves, and a slip is named', () => {
  let s = SF.walk([{ dir: 'r', L: 4380 }, { dir: 'u', L: 12810 }, { dir: 'l', L: 4380 }]);
  assert.ok(s.ok); assert.deepEqual(s.pts, [[0, 0], [4380, 0], [4380, 12810], [0, 12810]]);
  assert.equal(s.walls[3].L, 12810); assert.equal(s.walls[3].typed, false); assert.equal(s.diag, 13538);
  s = SF.walk([{ dir: 'r', L: 4380 }, { dir: 'u', L: 12810 }, { dir: 'l', L: 4830 }]);
  assert.ok(!s.ok); assert.match(s.issues[0], /Walls 1 and 3 differ by 450 mm/);
  // an L shape: five walls drawn, the sixth worked out
  s = SF.walk([{ dir: 'r', L: 8000 }, { dir: 'u', L: 5000 }, { dir: 'l', L: 3500 }, { dir: 'u', L: 4000 }, { dir: 'l', L: 4500 }]);
  assert.ok(s.ok); assert.equal(s.walls[5].L, 9000);
});

test('Draw: slanted walls from tape lengths and a diagonal, no angle asked', () => {
  // a trapezium: three square walls, the app works out the slanted one
  let s = SF.walk([{ dir: 'r', L: 6000 }, { dir: 'u', L: 4000 }, { dir: 'l', L: 5000 }]);
  assert.ok(!s.ok && s.slip);                       // asked first: a slip, or does the last wall slant?
  s = SF.walk([{ dir: 'r', L: 6000 }, { dir: 'u', L: 4000 }, { dir: 'l', L: 5000 }], null, { slant: true });
  assert.ok(s.ok); assert.equal(s.walls[3].L, 4123); assert.equal(s.walls[3].slant, true);
  // any four sided roof: two walls tapped roughly with their lengths; then the last wall and a diagonal typed
  const walls = [{ dir: 'r', L: 5206 }, { to: [6300, 3500], L: 3954 }, { to: [-100, 4900], L: 6343 }];
  s = SF.walk(walls);
  assert.equal(s.exact, false); assert.deepEqual(s.need, { wall: 3 });
  s = SF.walk(walls, { len: [{ a: 3, b: 0, L: 4612 }] });
  assert.equal(s.exact, false); assert.deepEqual(s.need, { a: 0, b: 2 });
  s = SF.walk(walls, { len: [{ a: 3, b: 0, L: 4612 }, { a: 0, b: 2, L: 7082, diag: true }] });
  assert.ok(s.ok, s.issues.join(' ')); assert.equal(s.exact, true);
  const truth = [[0, 0], [5200, 0], [5900, 3900], [-400, 4600]];           // the readings were up to 10 mm off
  s.pts.forEach((p, i) => assert.ok(Math.hypot(p[0] - truth[i][0], p[1] - truth[i][1]) < 25, 'corner ' + (i + 1) + ' ' + p));
  // numbers that cannot all be right are named
  s = SF.walk(walls, { len: [{ a: 3, b: 0, L: 4612 }, { a: 0, b: 2, L: 7082, diag: true }, { a: 1, b: 3, L: 9000, diag: true }] });
  assert.ok(!s.ok); assert.match(s.issues.join(' '), /inconsistent with the other measurements/);
});
