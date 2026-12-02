/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Panel tables. A table is one structure: rows up the slope, columns side by side, on legs. It
   stands on the top of one block, can sit anywhere on it and be turned to any angle. It fits when
   it keeps the wall gap from the inside face of the walls, clears what is under it, and every leg
   stands on the roof or on a room (never on a tank, a duct or the edge of a room). A raised table
   that runs over a room or the mumty is lifted by itself to pass over it.
   Table: { id, ours, on, cx, cy, az (degrees, the direction the rows run, from x), rows, cols,
            portrait, skip: [slot numbers left empty], front, back (heights of the low and high
            edge above the roof), kind: 'raised' | 'low', raise (false: never lift by itself) } */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo;
  const rad = (d) => (d * Math.PI) / 180, deg = (r) => (r * 180) / Math.PI;

  const MAX_SPAN = 4877;   // 16 ft at most between two pairs of legs
  const LEG_IN = 150;      // the end legs this far in from the end of the table
  const LEG_EDGE = 150;    // legs this far in from the low and the high edge
  const CIVIL = 300;       // the civil block under a raised leg, square and high
  const UNDER = 100;       // from the glass down to the underside of the purlins
  const MAX_LIFT = 3500;

  const STRUCTURES = [
    { key: '4x6', label: 'Raised 4 × 6', kind: 'raised', front: 1219, back: 1829 },
    { key: '6x8', label: 'Raised 6 × 8', kind: 'raised', front: 1829, back: 2438 },
    { key: '6x10', label: 'Raised 6 × 10', kind: 'raised', front: 1829, back: 3048 },
    { key: '8x10', label: 'Raised 8 × 10', kind: 'raised', front: 2438, back: 3048 },
    { key: '1x3', label: 'Low 1 × 3', kind: 'low', front: 305, back: 914 },
  ];

  function dims(plan, t) {
    const s = plan.solar, portrait = t.portrait != null ? t.portrait : s.structure.portrait;
    return portrait ? { pl: s.L, pw: s.W } : { pl: s.W, pw: s.L };
  }
  const usedSlots = (t) => {
    const n = Math.max(1, t.rows | 0) * Math.max(1, t.cols | 0);
    const skip = new Set((t.skip || []).filter((i) => i >= 0 && i < n));
    return { n, skip, count: n - skip.size };
  };

  /* the shape of a table, before it is checked: footprint, panels, slope */
  function shape(plan, t, W) {
    const gap = plan.solar.gap || 20;
    const { pl, pw } = dims(plan, t);
    const rows = Math.max(1, t.rows | 0), cols = Math.max(1, t.cols | 0);
    const Ls = rows * pl + (rows - 1) * gap, Wu = cols * pw + (cols - 1) * gap;
    const rise = Math.max(0, Math.min((t.back || 0) - (t.front || 0), Ls * 0.8));
    const tilt = Math.asin(rise / Ls), Dv = Ls * Math.cos(tilt);
    const a = rad(t.az || 0), u = [Math.cos(a), Math.sin(a)], v = [-u[1], u[0]];
    const S = W.by.get(t.on);
    const base = S ? S.top : 0;
    const at = (su, sv) => [t.cx + u[0] * su + v[0] * sv, t.cy + u[1] * su + v[1] * sv];
    const local = (p) => [(p[0] - t.cx) * u[0] + (p[1] - t.cy) * u[1], (p[0] - t.cx) * v[0] + (p[1] - t.cy) * v[1]];
    const foot = [at(-Wu / 2, -Dv / 2), at(Wu / 2, -Dv / 2), at(Wu / 2, Dv / 2), at(-Wu / 2, Dv / 2)];
    // facing: the compass bearing the panels look to (the low edge's side)
    const facing = G.norm360(W.faces - (t.az || 0));
    return { t, id: t.id, ours: t.ours !== false, on: t.on, surf: S, base, rows, cols, pl, pw, gap, Ls, Wu, Dv, rise, tilt, tiltDeg: deg(tilt), a, u, v, at, local, foot, facing, kind: t.kind || 'raised' };
  }

  /* the glass of each panel at a lift dz: corners in 3D, its plane, its footprint */
  function panels(g, dz) {
    const out = [], { skip } = usedSlots(g.t);
    const z0 = g.base + (g.t.front || 0) + (dz || 0), ct = Math.cos(g.tilt), st = Math.sin(g.tilt);
    for (let r = 0; r < g.rows; r++) for (let c = 0; c < g.cols; c++) {
      const i = r * g.cols + c;
      const u0 = -g.Wu / 2 + c * (g.pw + g.gap), u1 = u0 + g.pw;
      const s0 = r * (g.pl + g.gap), s1 = s0 + g.pl;
      const P = (su, s) => { const q = g.at(su, -g.Dv / 2 + s * ct); return [q[0], q[1], z0 + s * st]; };
      const A = P(u0, s0), B = P(u1, s0), C = P(u1, s1), D = P(u0, s1);
      const e1 = [B[0] - A[0], B[1] - A[1], B[2] - A[2]], e2 = [D[0] - A[0], D[1] - A[1], D[2] - A[2]];
      let n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]];
      const ln = Math.hypot(n[0], n[1], n[2]) || 1;
      n = [n[0] / ln, n[1] / ln, n[2] / ln];
      out.push({ i, r, c, skip: skip.has(i), corners: [A, B, C, D], o: A, e1, e2, n, foot: [A, B, C, D].map((q) => [q[0], q[1]]), mid: [(A[0] + C[0]) / 2, (A[1] + C[1]) / 2, (A[2] + C[2]) / 2] });
    }
    return out;
  }
  /* height of the underside at the local depth v (from -Dv/2 at the low edge) */
  const under = (g, v, dz) => g.base + (g.t.front || 0) + (dz || 0) + (v + g.Dv / 2) * Math.tan(g.tilt) - UNDER;

  /* what stands where the table would go: every block above the roof it stands on */
  function obstacles(g, W, margin) {
    const S = g.surf;
    if (!S) return [];
    const below = new Set();
    for (let x = S; x; x = x.parent ? W.by.get(x.parent) : null) below.add(x.id);
    const area = margin ? G.inset(g.foot, -margin) || g.foot : g.foot;
    const bb = G.bbox(area);
    return W.list.filter((w) => !below.has(w.id) && w.top >= g.base - 1 && G.bbOverlap(w.bb, bb) && G.overlap(w.poly, area));
  }

  /* inward distance of point q from edge e (negative: outside the wall) */
  const inward = (q, e) => -((q[0] - e.a[0]) * e.n[0] + (q[1] - e.a[1]) * e.n[1]);

  /* where the legs go: pairs across the table, a front and a back leg each; a pair that would
     land on a thing or on the edge of a room steps along the row */
  function legs(g, obs, dz) {
    const vf = -g.Dv / 2 + Math.min(LEG_EDGE, g.Dv / 4), vb = g.Dv / 2 - Math.min(LEG_EDGE, g.Dv / 4);
    const lim = g.Wu / 2 - Math.min(LEG_IN, g.Wu / 4);
    const span = 2 * lim, n = Math.max(2, Math.ceil(span / MAX_SPAN) + 1);
    const want = [];
    for (let k = 0; k < n; k++) want.push(-lim + (span * k) / (n - 1));
    const half = (g.kind === 'raised' ? CIVIL : 200) / 2;
    const standOn = (p) => {
      // the square under the leg: on the roof, on top of a room, or not possible
      const sq = G.rect(p[0], p[1], half * 2, half * 2, g.a);
      let on = null;
      for (const w of obs) {
        if (!G.overlap(w.poly, sq)) continue;
        if (w.shape === 'zone') return { bad: w };
        // a covered duct (tattar) is part of the roof: a leg may stand on it; an open one it may not
        if (w.shape === 'hole' && (w.b.cover || 'tattar') !== 'open') continue;
        if (w.k.room && w.shape === 'prism' && G.inside(sq, w.poly, 1)) { if (!on || w.top > on.top) on = w; continue; }
        return { bad: w };
      }
      return { on };
    };
    const pairAt = (su) => {
      const f = standOn(g.at(su, vf)), b = standOn(g.at(su, vb));
      return f.bad || b.bad ? { bad: f.bad || b.bad } : { su, f: f.on, b: b.on };
    };
    const placed = [];
    let bad = null;
    const tryNear = (su, end) => {
      for (let k = 0; k <= 15; k++) for (const sg of k ? [1, -1] : [1]) {
        const d = sg * k * 100;
        if (end && Math.sign(d) === Math.sign(su) && d) continue; // the end pairs only step in
        const x = su + d;
        if (Math.abs(x) > lim + 1) continue;
        const p = pairAt(x);
        if (!p.bad) return p;
        if (!k) bad = p.bad;
      }
      return null;
    };
    for (let k = 0; k < want.length; k++) {
      const p = tryNear(want[k], k === 0 || k === want.length - 1);
      if (!p) return { ok: false, bad, list: [] };
      placed.push(p);
    }
    // a pair that stepped aside may leave too long a span: one more pair in the middle
    for (let guard = 0; guard < 4; guard++) {
      placed.sort((a, b) => a.su - b.su);
      let i = -1;
      for (let k = 0; k + 1 < placed.length; k++) if (placed[k + 1].su - placed[k].su > MAX_SPAN + 300) { i = k; break; }
      if (i < 0) break;
      const p = tryNear((placed[i].su + placed[i + 1].su) / 2, false);
      if (!p) return { ok: false, bad, list: [] };
      placed.push(p);
    }
    placed.sort((a, b) => a.su - b.su);
    // dedupe pairs that ended up on top of each other
    const list = [];
    for (const p of placed) if (!list.length || p.su - list[list.length - 1].su > 200) list.push(p);
    const out = [];
    for (const p of list) for (const [v, on] of [[vf, p.f], [vb, p.b]]) {
      const xy = g.at(p.su, v), top = under(g, v, dz);
      const civil = g.kind === 'raised' && !on;
      const baseZ = on ? on.top : g.base + (civil ? CIVIL : 0);
      out.push({ x: xy[0], y: xy[1], su: p.su, v, z0: baseZ, z1: top, len: top - baseZ, on: on ? on.id : null, onLabel: on ? on.label : null, civil, front: v < 0 });
    }
    return { ok: true, list: out, pairs: list.length };
  }

  /* is the table fit to build where it is: { ok, why, mm, dz, over, legs } */
  function check(plan, g, W, S, ourOthers) {
    const res = { ok: false, why: '', mm: 0, dz: 0, over: [], legs: null };
    const Sf = g.surf;
    const no = (why, mm, kind) => { res.why = why; res.mm = Math.round(mm || 0); res.kind = kind || 'wall'; return res; };
    if (!Sf) return no('Not on a roof');
    if (Sf.shape !== 'prism') return no('Panels go on a flat roof');
    const gapW = plan.solar.wallGap != null ? plan.solar.wallGap : S.wallGap;
    const inner = Sf.inner, ni = inner.length;
    // 1. inside the walls, the wall gap from their inside face
    let worst = null;
    for (const q of g.foot) {
      if (G.inPoly(inner, q[0], q[1])) {
        for (let i = 0; i < ni; i++) {
          const e = G.edge(inner, i), s = inward(q, e);
          const t = (q[0] - e.a[0]) * e.d[0] + (q[1] - e.a[1]) * e.d[1];
          if (t < -gapW || t > e.len + gapW || s < -1) continue;
          if (s < gapW - 0.5 && (!worst || gapW - s > worst.short)) worst = { short: gapW - s, i, s };
        }
      } else {
        let best = null;
        for (let i = 0; i < ni; i++) { const e = G.edge(inner, i), d = G.distSeg(q, e.a, e.b); if (!best || d < best.d) best = { d, i }; }
        return no('Off the roof at wall ' + (best.i + 1), gapW + best.d, 'wall');
      }
    }
    if (worst) return no((worst.s < 1 ? 'Touches wall ' : 'Too close to wall ') + (worst.i + 1) + ': ' + Math.round(Math.max(0, worst.s)) + ' mm, ' + gapW + ' mm needed', worst.short, 'wall');
    for (let i = 0; i < ni; i++) { const e = G.edge(inner, i); if (G.segX(e.a, e.b, g.foot[0], g.foot[2]) || G.segX(e.a, e.b, g.foot[1], g.foot[3])) return no('Over the corner at wall ' + (i + 1), 0, 'wall'); }
    // 2. what is under it; over a room a raised table lifts itself
    const low = g.kind === 'low';
    const margin = low ? (S.itemGap || 300) : 0;
    const obs = obstacles(g, W, margin || 160);
    const clear = S.clearance || 150, roomClear = S.roomClear || 300;
    let dz = 0;
    const lowest = (w) => {
      const part = G.clipConvex(G.ccw(w.poly), g.foot);
      if (part.length < 3 || Math.abs(G.area(part)) < 100) return null;
      let vmin = Infinity;
      for (const q of part) vmin = Math.min(vmin, g.local(q)[1]);
      return vmin;
    };
    for (const w of obs) {
      if (w.shape === 'zone') { if (G.overlap(w.poly, g.foot)) return no('On the ' + w.label.toLowerCase() + ' area', 0, 'item'); continue; }
      if (w.shape === 'hole') { if (low && (w.b.cover || 'tattar') === 'open' && G.overlap(w.poly, g.foot)) return no('Over the open duct', 0, 'item'); continue; }
      if (low) { if (G.overlap(w.poly, G.inset(g.foot, -margin) || g.foot)) return no((G.overlap(w.poly, g.foot) ? 'On the ' : 'Too close to the ') + w.label.toLowerCase(), 0, 'item'); continue; }
      if (!w.k.room || g.t.raise === false) continue;
      const vmin = lowest(w);
      if (vmin == null) continue;
      const need = w.z1 + (w.par ? w.par.h : 0) + roomClear - under(g, vmin, 0);
      if (need > dz) dz = need;
      res.over.push(w);
    }
    if (dz > MAX_LIFT) return no('Too high to pass over the ' + (res.over[0] ? res.over[0].label.toLowerCase() : 'room'), dz - MAX_LIFT, 'item');
    res.dz = Math.max(0, Math.round(dz));
    if (!low) for (const w of obs) {
      if (w.shape === 'zone' || w.shape === 'hole') continue;
      const vmin = lowest(w);
      if (vmin == null) continue;
      const top = w.z1 + (w.par ? w.par.h : 0);
      const short = top + (w.k.room ? roomClear : clear) - under(g, vmin, res.dz);
      if (short > 0.5) return no('Too low over the ' + w.label.toLowerCase() + ': ' + Math.round(short) + ' mm short', short, 'item');
    }
    // 3. the legs
    const L = legs(g, obs, res.dz);
    if (!L.ok) return no('A leg lands on the ' + (L.bad ? L.bad.label.toLowerCase() : 'edge of something'), 0, 'leg');
    res.legs = L;
    // 4. our other tables on the same roof
    for (const o of ourOthers || []) {
      if (o.on !== g.on) continue;
      if (G.overlap(G.inset(o.foot, -100) || o.foot, g.foot)) return no('On ' + (o.name || 'another table'), 0, 'table');
    }
    res.ok = true;
    return res;
  }

  /* every table of the plan, shaped and checked */
  function build(plan, W, S) {
    const all = plan.tables.map((t) => shape(plan, t, W));
    all.forEach((g, i) => { g.name = (g.ours ? 'Table ' : 'Their panels ') + (all.filter((x) => x.ours === g.ours).indexOf(g) + 1); g.index = i; });
    for (const g of all) {
      const others = g.ours ? all.filter((o) => o.ours && o !== g) : [];
      g.fit = g.ours ? check(plan, g, W, S, others) : { ok: true, dz: 0, over: [], legs: null };
      if (!g.ours) { const obs = obstacles(g, W, 0); const L = legs(g, obs, 0); g.fit.legs = L.ok ? L : { list: [] }; }
      const dz = g.fit.dz || 0;
      g.dz = dz;
      g.front = (g.t.front || 0) + dz;
      g.back = (g.t.back || 0) + dz;
      g.panels = panels(g, dz);
      g.count = g.panels.filter((p) => !p.skip).length;
      g.kw = (g.count * (plan.solar.watt || 580)) / 1000;
      g.legs = g.fit.legs ? g.fit.legs.list : [];
      if (!g.legs.length && g.fit.ok === false) { const L = legs(g, [], dz); g.legs = L.list; }
    }
    return all;
  }

  /* a new table of our system with the plan's structure */
  function makeTable(plan, on, at, az, rows, cols) {
    const st = plan.solar.structure;
    return { id: RP.plan.newId(plan, 't'), ours: true, on, cx: Math.round(at[0]), cy: Math.round(at[1]), az: Math.round((az || 0) * 10) / 10, rows: rows || st.rows || 2, cols: cols || 2, portrait: st.portrait, skip: [], front: st.front, back: st.back, kind: st.kind };
  }
  const panelsWanted = (plan) => {
    const tg = plan.solar.target;
    if (!tg) return Infinity;
    if (tg.panels) return Math.max(1, Math.round(tg.panels));
    if (tg.kw) return Math.max(1, Math.ceil((tg.kw * 1000) / (plan.solar.watt || 580) - 1e-9));
    return Infinity;
  };

  RP.solar = { STRUCTURES, MAX_SPAN, CIVIL, UNDER, shape, panels, under, obstacles, legs, check, build, makeTable, panelsWanted, usedSlots, dims };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.solar;
})(typeof globalThis !== 'undefined' ? globalThis : this);
