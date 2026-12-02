/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved. */
/* The engine of the Blocks app: lengths in mm, the site stacked, tables and their fit, the shade,
   the panels placed by themselves.   node --test roof/test/blocks.test.js */
const test = require('node:test');
const assert = require('node:assert');
for (const f of ['units', 'geo', 'sun', 'plan', 'solar', 'shade', 'layout', 'report']) require('../www/js/engine/' + f + '.js');
const { units: U, geo: G, plan: PL, solar: SO, shade: SH, layout: LY, report: R } = globalThis.RP;
const RP = globalThis.RP;
const S = PL.mergeDeep(PL.SETTINGS, {});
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
