/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Panel tables. A table is one structure: rows up the slope, columns side by side, on legs. It
   stands on the top of one block, can sit anywhere on it and be turned to any angle. It fits when
   it keeps the wall gap from the inside face of the walls, clears what is under it, and every leg
   stands on the roof or on a room (never on a tank, a duct or the edge of a room). A raised table
   that runs over a room or the mumty is lifted by itself to pass over it.
   Table: { id, ours, on, cx, cy, az (degrees, the direction the rows run, from x), rows, cols,
            portrait, skip: [slot numbers left empty], front, back (heights of the low and high
            edge above the roof), kind: 'raised' | 'low', raise (false: never lift by itself) }
   A table of the prefabricated kit has size ('2x3', '2x4', '2x5') in place of rows, cols, front and
   back: its columns, heights and tilt are the kit's (engine/kit.js) for the panel of the plan, its
   legs never step aside, and it is checked on its steel: civil blocks on the slab and on nothing,
   nothing in the way of the steel, each wall passed over only where it is low enough. Glass past
   the outside of the house is told (fit.out), never hidden and never allowed over a neighbour. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, K = RP.kit;
  const mmT = (v) => (RP.units ? RP.units.mm(Math.round(v)) : String(Math.round(v)));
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
  const usedSlots = (t, g) => {
    const n = g ? g.rows * g.cols : Math.max(1, t.rows | 0) * Math.max(1, t.cols | 0);
    const skip = new Set((t.skip || []).filter((i) => i >= 0 && i < n));
    return { n, skip, count: n - skip.size };
  };

  /* the shape of a table, before it is checked: footprint, panels, slope */
  function shape(plan, t, W) {
    const so = plan.solar;
    let gap = so.gap || 20, gapS = gap, rows, cols, pl, pw, Ls, Wu, tilt, rise, front0, back0, kg = null, drop = UNDER;
    if (t.size) {
      const kit = so.kit || K.KIT, st = so.structure || {};
      const P = { L: so.L, W: so.W, T: so.T || 35 }, civil = Object.assign({}, st.civil || K.CIVIL, t.civil || {});
      kg = K.geom(kit, K.sizeOf(kit, t.size) ? t.size : Object.keys(kit.sizes)[0], P, civil);
      rows = 2; cols = Math.max(1, kg.cols); pl = P.L; pw = P.W; gap = kit.panelGapX; gapS = kg.rowGap;
      Ls = kg.Ls; Wu = cols * pw + (cols - 1) * gap; tilt = kg.tilt; rise = Ls * Math.sin(tilt); front0 = kg.front0; back0 = kg.back0; drop = kg.underDrop;
    } else {
      ({ pl, pw } = dims(plan, t));
      rows = Math.max(1, t.rows | 0); cols = Math.max(1, t.cols | 0);
      Ls = rows * pl + (rows - 1) * gap; Wu = cols * pw + (cols - 1) * gap;
      rise = Math.max(0, Math.min((t.back || 0) - (t.front || 0), Ls * 0.8));
      tilt = Math.asin(rise / Ls); front0 = t.front || 0; back0 = front0 + rise;
    }
    const Dv = Ls * Math.cos(tilt);
    const a = rad(t.az || 0), u = [Math.cos(a), Math.sin(a)], v = [-u[1], u[0]];
    const S = W.by.get(t.on);
    const base = S ? S.top : 0;
    const at = (su, sv) => [t.cx + u[0] * su + v[0] * sv, t.cy + u[1] * su + v[1] * sv];
    const local = (p) => [(p[0] - t.cx) * u[0] + (p[1] - t.cy) * u[1], (p[0] - t.cx) * v[0] + (p[1] - t.cy) * v[1]];
    const foot = [at(-Wu / 2, -Dv / 2), at(Wu / 2, -Dv / 2), at(Wu / 2, Dv / 2), at(-Wu / 2, Dv / 2)];
    // the glass with the ends of the purlins that pass it at the sides
    const hw = kg ? Math.max(Wu, kg.line) / 2 : Wu / 2;
    const steelFoot = kg ? [at(-hw, -Dv / 2), at(hw, -Dv / 2), at(hw, Dv / 2), at(-hw, Dv / 2)] : foot;
    // the rectangle round its civil blocks
    const bu = kg ? kg.blocksU / 2 : 0, bw = kg ? kg.civil.w / 2 : 0;
    const blockFoot = kg ? [at(-bu, kg.vF - bw), at(bu, kg.vF - bw), at(bu, kg.vB + bw), at(-bu, kg.vB + bw)] : null;
    // facing: the compass bearing the panels look to (the low edge's side)
    const facing = G.norm360(W.faces - (t.az || 0));
    return { t, id: t.id, blockFoot, ours: t.ours !== false, on: t.on, surf: S, base, rows, cols, pl, pw, gap, gapU: gap, gapS, Ls, Wu, Dv, rise, tilt, tiltDeg: deg(tilt), front0, back0, drop, a, u, v, at, local, foot, steelFoot, facing, kg, size: kg ? kg.key : null, kind: kg ? 'prefab' : t.kind || 'raised' };
  }

  /* the glass of each panel at a lift dz: corners in 3D, its plane, its footprint */
  function panels(g, dz) {
    const out = [], { skip } = usedSlots(g.t, g);
    const z0 = g.base + g.front0 + (dz || 0), ct = Math.cos(g.tilt), st = Math.sin(g.tilt);
    for (let r = 0; r < g.rows; r++) for (let c = 0; c < g.cols; c++) {
      const i = r * g.cols + c;
      const u0 = -g.Wu / 2 + c * (g.pw + g.gapU), u1 = u0 + g.pw;
      const s0 = r * (g.pl + g.gapS), s1 = s0 + g.pl;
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
  const glassTop = (g, v, dz) => g.base + g.front0 + (dz || 0) + (v + g.Dv / 2) * Math.tan(g.tilt);
  const under = (g, v, dz) => glassTop(g, v, dz) - g.drop;
  /* the lowest steel or glass of a kit table over the depths v0 to v1: under the rafters it is the
     rafter, past their ends only the glass */
  function lowOver(g, v0, v1) {
    const kg = g.kg;
    if (!kg) return under(g, v0, 0);
    const glass = (v) => glassTop(g, v, 0) - ((kg.panel.T || 35) + 4) / kg.cos;
    const r0 = kg.at(0, 0)[0], r1 = kg.at(kg.kit.frame.rafter, 0)[0];
    let low = Infinity;
    if (v0 < r0) low = Math.min(low, glass(v0));
    if (v1 > r0 && v0 < r1) low = Math.min(low, under(g, Math.max(v0, r0), 0));
    if (v1 > r1 && v0 >= r1) low = Math.min(low, glass(v0));
    return low;
  }

  /* what stands where the table would go: every block above the roof it stands on */
  function obstacles(g, W, margin) {
    const S = g.surf;
    if (!S) return [];
    const below = new Set();
    for (let x = S; x; x = x.parent ? W.by.get(x.parent) : null) below.add(x.id);
    const area = margin ? G.inset(g.foot, -margin) || g.foot : g.foot;
    const bb = G.bbox(area);
    return (W.all || W.list).filter((w) => !below.has(w.id) && !below.has(w.of) && w.top >= g.base - 1 && G.bbOverlap(w.bb, bb) && G.overlap(w.poly, area));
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

  /* ---------- a table of the prefabricated kit ---------- */
  /* its columns: fixed by the kit, a civil block under each; F1, F2.. the front ones from the left
     seen from the low edge, B1, B2.. the back ones */
  function kitLegs(g) {
    const kg = g.kg, cv = kg.civil, f = kg.kit.frame, out = [];
    kg.us.forEach((su, i) => {
      for (const [v, top, len, front] of [[kg.vF, kg.colTopF, f.colFront, true], [kg.vB, kg.colTopB, f.colBack, false]]) {
        const xy = g.at(su, v);
        out.push({ x: xy[0], y: xy[1], su, v, z0: g.base + kg.base, z1: g.base + top, len, on: null, onLabel: null, civil: cv.h > 0, front, name: (front ? 'F' : 'B') + (i + 1), blockL: cv.l, blockW: cv.w, blockH: cv.h, sq: G.rect(xy[0], xy[1], cv.l, cv.w, g.a) });
      }
    });
    return { ok: true, list: out, pairs: kg.us.length };
  }
  const lower = (t) => t.toLowerCase().replace(/\bac\b/g, 'AC');
  const legWord = (l) => (l.front ? 'Front' : 'Back') + ' block ' + l.name.slice(1);

  /* is a kit table fit to build where it is: { ok, why, mm, kind, legs, over (things it stands over),
     walls: [{ i, over, above }] (walls its glass passes over), out: [{ i, mm, above }] (glass past
     the outside of the house: allowed by nothing but the geometry, and always told) } */
  function checkKit(plan, g, W, S, ourOthers) {
    const res = { ok: false, why: '', mm: 0, dz: 0, over: [], legs: null, walls: [], out: [], kind: '' };
    const no = (why, mm, kind) => { res.why = why; res.mm = Math.round(mm || 0); res.kind = kind || 'wall'; return res; };
    const Sf = g.surf, kg = g.kg;
    if (!Sf) return no('Not on a roof');
    if (Sf.shape !== 'prism') return no('Panels go on a flat roof');
    const L = kitLegs(g);
    res.legs = L;
    if (kg.bad) return no(kg.bad, 0, 'kit');
    const clear = S.clearance != null ? S.clearance : 150, steelClear = S.steelClear != null ? S.steelClear : 50;
    const gapW = plan.solar.wallGap != null ? plan.solar.wallGap : S.wallGap;
    const poly = Sf.poly, inner = Sf.inner, n = poly.length, same = inner.length === n;
    const wallH = (i) => (Sf.par && Sf.par.edges[i] ? Sf.par.edges[i].h : 0);
    // 1. every civil block on the slab, inside the walls
    for (const leg of L.list) {
      let worst = null;
      for (const q of leg.sq) {
        if (G.inPoly(inner, q[0], q[1])) continue;
        let best = null;
        for (let i = 0; i < inner.length; i++) { const e = G.edge(inner, i), d = G.distSeg(q, e.a, e.b); if (!best || d < best.d) best = { d, i }; }
        if (!worst || best.d > worst.d) worst = best;
      }
      if (worst && worst.d > 1) return no(legWord(leg) + ' is ' + mmT(worst.d) + ' mm ' + (same && wallH(worst.i) > 0 ? 'on wall ' : 'off the roof at wall ') + (worst.i + 1), worst.d, 'leg');
    }
    // 2. no block on a thing, a duct or a kept free area
    const obs = obstacles(g, W, 320);
    for (const leg of L.list) for (const w of obs) {
      if (!G.overlap(w.poly, leg.sq)) continue;
      return no(legWord(leg) + ' is on the ' + lower(w.label) + (w.shape === 'zone' ? ' area' : ''), 0, 'leg');
    }
    // 3. nothing in the way of the steel, and room above what stands under the table
    const f = kg.kit.frame;
    const rearLow = g.base + kg.colTopB - (kg.kit.rearTop || 200) - kg.rearRise;
    const rearStrip = kg.us.length > 1 ? [g.at(kg.us[0], kg.vB - 30), g.at(kg.us[kg.us.length - 1], kg.vB - 30), g.at(kg.us[kg.us.length - 1], kg.vB + 100), g.at(kg.us[0], kg.vB + 100)] : null;
    const sideLow = g.base + kg.colTopB - f.side.colDown, sideV = kg.at(f.D + f.A / kg.cos - f.side.rafterBack, 0)[0];
    for (const w of obs) {
      if (w.shape === 'hole') continue;
      if (w.shape === 'zone') { if (G.overlap(w.poly, g.foot)) return no('Over the ' + lower(w.label) + ' area', 0, 'item'); continue; }
      const top = w.z1 + (w.par ? w.par.h : 0), name = lower(w.label);
      const part = G.clipConvex(G.ccw(w.poly), g.steelFoot);
      if (part.length >= 3 && Math.abs(G.area(part)) > 100) {
        let vmin = Infinity, vmax = -Infinity;
        for (const q of part) { const lv = g.local(q)[1]; vmin = Math.min(vmin, lv); vmax = Math.max(vmax, lv); }
        const lowSteel = lowOver(g, vmin, vmax), highGlass = glassTop(g, vmax, 0);
        if (top + clear <= lowSteel + 0.5) res.over.push(w);
        else if (w.z0 > g.base + 1 && w.z0 >= highGlass + clear - 0.5) res.under = (res.under || []).concat([w]);
        else if (top < lowSteel) return no('Too low over the ' + name + ': ' + mmT(top + clear - lowSteel) + ' mm short', top + clear - lowSteel, 'item');
        else return no('The ' + name + ' is in the way: it is ' + mmT(top - g.base) + ' mm high and the steel there is at ' + mmT(lowSteel - g.base), top + clear - lowSteel, 'item');
      }
      if (rearStrip && top + steelClear > rearLow && w.z0 < g.base + kg.colTopB && G.overlap(w.poly, rearStrip)) return no('The ' + name + ' is in the way of the rear bracing', 0, 'item');
      if (top + steelClear > sideLow && w.z0 < g.base + kg.colTopB) for (const su of kg.us) {
        const strip = [g.at(su - 40, sideV), g.at(su + 40, sideV), g.at(su + 40, kg.vB), g.at(su - 40, kg.vB)];
        if (G.overlap(w.poly, strip)) return no('The ' + name + ' is in the way of a side bracing', 0, 'item');
      }
    }
    // 4. the walls, each with its own height: over a wall only with room above it, else the wall gap
    for (let i = 0; i < n; i++) {
      const e = same ? G.edge(inner, i) : G.edge(poly, i), h = wallH(i);
      let part = G.clipHalf(g.steelFoot, e.a, [-e.n[0], -e.n[1]], gapW);          // nearer than the wall gap, or past the wall
      part = G.clipHalf(part, e.a, [-e.d[0], -e.d[1]], gapW);
      part = G.clipHalf(part, e.b, e.d, gapW);
      if (part.length < 3 || Math.abs(G.area(part)) < 100) continue;
      const span = (pp) => { let a = Infinity, b = -Infinity; for (const q of pp) { const lv = g.local(q)[1]; a = Math.min(a, lv); b = Math.max(b, lv); } return [a, b]; };
      let sMin = Infinity;
      for (const q of part) sMin = Math.min(sMin, inward(q, e));
      const vs = span(part), low = lowOver(g, vs[0], vs[1]);
      // over the wall itself (its thickness): what is lowest there
      const tW = Sf.par && Sf.par.edges[i] ? Sf.par.edges[i].t : 0;
      const strip = G.clipHalf(G.clipHalf(part, e.a, [-e.n[0], -e.n[1]], 0), e.a, e.n, Math.max(tW, 1));
      const lowWall = strip.length >= 3 ? lowOver(g, ...span(strip)) : low;
      const wallTop = g.base + h;
      if (h > 0 && low < wallTop + clear - 0.5) {
        if (sMin < -0.5) return no('Wall ' + (i + 1) + ' is too high to pass over: ' + mmT(wallTop + clear - low) + ' mm short', wallTop + clear - low, 'wall');
        return no((sMin < 1 ? 'Touches wall ' : 'Too close to wall ') + (i + 1) + ': ' + Math.round(Math.max(0, sMin)) + ' mm, ' + gapW + ' mm needed', gapW - sMin, 'wall');
      }
      if (sMin < -0.5) res.walls.push({ i, over: Math.round(-sMin), above: Math.round(lowWall - wallTop), h });
    }
    // 5. past the outside of the house: never over another building; elsewhere told, in mm
    const rootW = W.by.get(Sf.root) || Sf, housePoly = rootW.poly;
    let outMax = 0, outAt = -1;
    for (const q of g.steelFoot) {
      if (G.inPoly(poly, q[0], q[1]) || G.inPoly(housePoly, q[0], q[1])) continue;
      let best = null;
      for (let i = 0; i < n; i++) { const e = G.edge(poly, i), d = G.distSeg(q, e.a, e.b); if (!best || d < best.d) best = { d, i }; }
      if (best && best.d > outMax) { outMax = best.d; outAt = best.i; }
    }
    if (outMax > 1) {
      const bb = G.bbox(g.steelFoot);
      for (const w of W.all || W.list) {
        if (w.own || w.shape === 'zone' || w.shape === 'tree' || !G.bbOverlap(w.bb, bb) || !G.overlap(w.poly, g.steelFoot)) continue;
        return no('Overhangs ' + (w.kind === 'neighbour' ? w.label : 'the ' + lower(w.label)), outMax, 'neighbour');
      }
      const wl = res.walls.find((x) => x.i === outAt);
      res.out.push({ i: outAt, mm: Math.round(outMax), above: wl ? wl.above : null });
    }
    // 6. our other tables on the same roof: no steel or glass crossing
    for (const o of ourOthers || []) {
      if (o.on !== g.on) continue;
      if (G.overlap(o.steelFoot || o.foot, g.steelFoot)) return no('On ' + (o.name || 'another table'), 0, 'table');
    }
    res.ok = true;
    return res;
  }
  /* the right check for the table: the kit's, or the cut structure's */
  const fits = (plan, g, W, S, others) => (g.kg ? checkKit(plan, g, W, S, others) : check(plan, g, W, S, others));
  /* the fit of a kit table in a few words: "Fits. Panels overhang wall 1 by 710 mm, clearance 1,282 mm" */
  function fitText(g) {
    const f = g.fit;
    if (!f) return '';
    if (!f.ok) return f.why;
    if (f.out && f.out.length) { const o = f.out[0]; return 'Fits. Panels overhang wall ' + (o.i + 1) + ' by ' + mmT(o.mm) + ' mm' + (o.above != null ? ', clearance ' + mmT(o.above) + ' mm' : ''); }
    if (f.walls && f.walls.length) { const o = f.walls[0]; return 'Fits. Panels extend ' + mmT(o.over) + ' mm over wall ' + (o.i + 1) + ', clearance ' + mmT(o.above) + ' mm'; }
    if (f.dz) return 'Lifted ' + f.dz + ' mm to pass over the ' + f.over.map((w) => w.label.toLowerCase()).join(' and ');
    return 'Fits';
  }

  /* every table of the plan, shaped and checked */
  function build(plan, W, S) {
    const all = plan.tables.map((t) => shape(plan, t, W));
    all.forEach((g, i) => { g.name = (g.ours ? 'Table ' : 'Existing panels ') + (all.filter((x) => x.ours === g.ours).indexOf(g) + 1); g.index = i; });
    for (const g of all) {
      const others = g.ours ? all.filter((o) => o.ours && o !== g) : [];
      g.fit = g.ours ? (g.kg ? checkKit(plan, g, W, S, others) : check(plan, g, W, S, others)) : { ok: true, dz: 0, over: [], legs: null };
      if (g.kg && !g.ours) g.fit.legs = kitLegs(g);
      else if (!g.ours) { const obs = obstacles(g, W, 0); const L = legs(g, obs, 0); g.fit.legs = L.ok ? L : { list: [] }; }
      const dz = g.fit.dz || 0;
      g.dz = dz;
      // the lowest and the highest point of the glass above the roof
      g.front = g.kg ? g.kg.lowEdge : (g.t.front || 0) + dz;
      g.back = g.kg ? g.kg.topEdge : (g.t.back || 0) + dz;
      if (g.kg) g.steel = K.members(g.kg);
      g.panels = panels(g, dz);
      g.count = g.panels.filter((p) => !p.skip).length;
      g.kw = (g.count * (plan.solar.watt || 580)) / 1000;
      g.legs = g.fit.legs ? g.fit.legs.list : [];
      if (!g.legs.length && g.fit.ok === false) { const L = g.kg ? kitLegs(g) : legs(g, [], dz); g.legs = L.list; }
    }
    return all;
  }

  /* a new table of our system with the plan's structure */
  function makeTable(plan, on, at, az, rows, cols, size) {
    const st = plan.solar.structure, base = { id: RP.plan.newId(plan, 't'), ours: true, on, cx: Math.round(at[0]), cy: Math.round(at[1]), az: Math.round((az || 0) * 10) / 10 };
    if (st.kind === 'prefab') return Object.assign(base, { size: size || sizesOf(plan)[0] || '2x3', skip: [] });
    return Object.assign(base, { rows: rows || st.rows || 2, cols: cols || 2, portrait: st.portrait, skip: [], front: st.front, back: st.back, kind: st.kind });
  }
  /* the table sizes of the plan's steel set that carry its panel, smallest first: ['2x3', '2x4', '2x5'] */
  function sizesOf(plan) {
    const kit = plan.solar.kit || K.KIT, st = plan.solar.structure || {}, set = kit.sets[st.set] || kit.sets.hdg;
    return set.sizes.filter((k) => kit.sizes[k] && K.across(kit, k, plan.solar.W) > 0).sort((a, b) => K.slots(kit, a, plan.solar.W) - K.slots(kit, b, plan.solar.W));
  }
  const panelsWanted = (plan) => {
    const tg = plan.solar.target;
    if (!tg) return Infinity;
    if (tg.panels) return Math.max(1, Math.round(tg.panels));
    if (tg.kw) return Math.max(1, Math.ceil((tg.kw * 1000) / (plan.solar.watt || 580) - 1e-9));
    return Infinity;
  };

  RP.solar = { STRUCTURES, MAX_SPAN, CIVIL, UNDER, shape, panels, under, glassTop, obstacles, legs, check, kitLegs, checkKit, lowOver, fits, fitText, build, makeTable, sizesOf, panelsWanted, usedSlots, dims };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.solar;
})(typeof globalThis !== 'undefined' ? globalThis : this);
