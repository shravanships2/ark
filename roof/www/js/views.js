/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The best view of our roof, worked out by the app. It looks at the panels from the side they face,
   where the glass shows, turned a little to the side that also shows the front of the house, and
   high enough to see over the parapet. A building, a tree or a tower between the camera and the
   roof moves it to the next angle, then higher. Our house and its panels then fill the view.
   Used when a plan opens, by Fit, when the day plays, and for every 3D picture of the design
   document, so a picture never depends on where the screen was left. */
(function (root) {
  const RP = root.RP, G = RP.geo;
  const VW = (RP.views = {});
  if (!root.THREE) return;
  const CAM = RP.cam;
  const yawTo = (v) => Math.atan2(-v[0], v[1]);   // the view turned to look along the plan direction v
  const turn = (a) => { while (a > Math.PI) a -= 2 * Math.PI; while (a < -Math.PI) a += 2 * Math.PI; return a; };
  const parTop = (w) => w.z1 + (w.par ? Math.max(w.par.h || 0, ...(w.par.edges || []).map((e) => e.h || 0)) : 0);
  VW.yawTo = yawTo;

  /* What a view must show, mm [x0, y0, z0, x1, y1, z1]: our building with what stands on its roof,
     and the panels. o.walls: mm of wall below the roof to show (default the whole house);
     o.tables: the panels and their steel only (o.table: one table); o.pad: mm more on each side. */
  VW.box = function (res, o) {
    o = o || {};
    const W = res.W, H = W.house, pts = [];
    let z0 = Infinity, z1 = -Infinity;
    if (H && !o.tables && !o.table) {
      for (const w of W.list) {
        if (!w.own || w.shape === 'zone' || w.shape === 'hole') continue;
        for (const q of w.poly) pts.push(q);
        z1 = Math.max(z1, parTop(w));
      }
      z0 = o.walls != null ? Math.max(0, H.top - o.walls) : 0;
    }
    for (const g of o.table ? [o.table] : res.ours) {
      for (const q of g.steelFoot || g.foot) pts.push(q);
      z0 = Math.min(z0, g.base);
      for (const p of g.panels) z1 = Math.max(z1, p.corners[2][2], p.corners[3][2]);
    }
    if (!pts.length) { const b = W.bb; return [b[0], b[1], 0, b[2], b[3], Math.min(W.zmax || 6000, 12000)]; }
    const bb = G.bbox(pts), pad = o.pad || 0;
    return [bb[0] - pad, bb[1] - pad, Math.max(0, z0 - (o.padZ || 0)), bb[2] + pad, bb[3] + pad, z1 + (o.padZ || 0)];
  };

  /* the corners of everything built on the site (mm, [x, y, z]), for a view of the whole site: the
     camera then fits what is there, not the empty corners of a box round it. zTop: no higher than this */
  VW.sitePoints = function (W, zTop) {
    const out = [];
    for (const w of W.list) {
      if (w.shape === 'zone' || w.shape === 'hole') continue;
      const top = Math.min(zTop || Infinity, w.shape === 'tree' || w.shape === 'tower' ? w.z1 : parTop(w));
      let poly = w.poly;
      if (w.shape === 'tree') { const R = RP.plan.treeOf(w.b, w.h).R; poly = []; for (let i = 0; i < 8; i++) poly.push([w.c[0] + Math.cos((i * Math.PI) / 4) * R, w.c[1] + Math.sin((i * Math.PI) / 4) * R]); }
      for (const q of poly) out.push([q[0], q[1], w.z0], [q[0], q[1], top]);
    }
    return out;
  };

  /* the things that may stand between a camera and the roof: { poly, bb, z0, z1, op (how much of the
     view it takes: a wall all of it, leaves most, a lattice tower some), id } */
  function blockers(W) {
    const out = [];
    for (const w of W.list) {
      if (w.shape === 'zone' || w.shape === 'hole') continue;
      if (w.shape === 'tree') {
        const tr = RP.plan.treeOf(w.b, w.h), poly = [];
        for (let i = 0; i < 12; i++) { const a = (i / 12) * Math.PI * 2; poly.push([w.c[0] + Math.cos(a) * tr.R * 0.85, w.c[1] + Math.sin(a) * tr.R * 0.85]); }
        out.push({ id: w.id, poly, bb: G.bbox(poly), z0: w.z0 + tr.trunk, z1: w.z1, op: tr.op });
      } else if (w.shape === 'tower') {
        const tw = RP.plan.towerOf(w.b, w.h), r = Math.max(tw.base, tw.top) / 2, poly = [];
        for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; poly.push([w.c[0] + Math.cos(a) * r, w.c[1] + Math.sin(a) * r]); }
        out.push({ id: w.id, poly, bb: G.bbox(poly), z0: w.z0, z1: w.z1, op: tw.form === 'mono' ? 0.5 : 0.3 });
      } else {
        // our own building up to its roof only: its parapet is what a view looks over, not into
        const top = w.own && w.k.room ? w.z1 : parTop(w);
        out.push({ id: w.id, poly: w.poly, bb: w.bb, z0: w.z0, z1: top, op: 1 });
      }
    }
    return out;
  }
  const cross = (a, b, c, d) => {
    const d1 = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]), d2 = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0]);
    const d3 = (d[0] - c[0]) * (a[1] - c[1]) - (d[1] - c[1]) * (a[0] - c[0]), d4 = (d[0] - c[0]) * (b[1] - c[1]) - (d[1] - c[1]) * (b[0] - c[0]);
    return d1 * d2 < 0 && d3 * d4 < 0;
  };
  /* does the line from a to b (mm, 3D) pass through the thing? */
  function hits(a, b, o) {
    let t0 = 0, t1 = 1;
    const dz = b[2] - a[2];
    if (Math.abs(dz) < 1e-6) { if (a[2] < o.z0 || a[2] > o.z1) return false; }
    else {
      let ta = (o.z0 - a[2]) / dz, tb = (o.z1 - a[2]) / dz;
      if (ta > tb) { const x = ta; ta = tb; tb = x; }
      t0 = Math.max(t0, ta); t1 = Math.min(t1, tb);
      if (t0 >= t1) return false;
    }
    const p = [a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0], q = [a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1];
    if (Math.max(p[0], q[0]) < o.bb[0] || Math.min(p[0], q[0]) > o.bb[2] || Math.max(p[1], q[1]) < o.bb[1] || Math.min(p[1], q[1]) > o.bb[3]) return false;
    if (G.inPoly(o.poly, p[0], p[1]) || G.inPoly(o.poly, q[0], q[1])) return true;
    const n = o.poly.length;
    for (let i = 0; i < n; i++) if (cross(p, q, o.poly[i], o.poly[(i + 1) % n])) return true;
    return false;
  }
  /* the points a view should reach: the panels (their high and low edges), else the roof */
  function targets(res, only) {
    const out = [], H = res.W.house;
    for (const g of only ? [only] : res.ours) {
      for (const p of g.panels) {
        if (p.skip) continue;
        const c = p.corners, mid = (i, j) => [(c[i][0] + c[j][0]) / 2, (c[i][1] + c[j][1]) / 2, (c[i][2] + c[j][2]) / 2 + 30];
        out.push({ p: mid(0, 1), w: 1 }, { p: mid(2, 3), w: 1 }, { p: [p.mid[0], p.mid[1], p.mid[2] + 30], w: 1 });
      }
    }
    if (H && !only) {
      const inner = G.inset(H.inner || H.poly, 800) || H.poly, z = H.top + 1100;
      for (const q of inner) out.push({ p: [q[0], q[1], z], w: out.length ? 0.4 : 1 });
      out.push({ p: [H.c[0], H.c[1], z], w: out.length ? 0.6 : 1 });
    }
    return out;
  }
  /* the share of the targets a camera at `from` (mm) sees, 0 to 1; 0 when it stands inside a thing */
  function seen(list, from, aims) {
    for (const o of list) if (from[2] > o.z0 && from[2] < o.z1 && G.inPoly(o.poly, from[0], from[1])) return 0;
    let got = 0, all = 0;
    for (const t of aims) {
      let k = 1;
      for (const o of list) {
        // the block the point stands on or above is not in the way of it
        if (t.p[2] >= o.z1 - 10 && G.inPoly(o.poly, t.p[0], t.p[1])) continue;
        if (hits(from, t.p, o)) { k *= 1 - o.op; if (k < 0.05) break; }
      }
      got += t.w * k; all += t.w;
    }
    return all ? got / all : 1;
  }

  /* The yaws to try, best first: from the front of the panels (or of the house when there are none),
     a little to the side that shows more of the front of the house, then the other side, then
     straighter or further round; last from behind. */
  function yaws(res, side) {
    const g = res.ours[0];
    let front;
    if (g) {
      // the average of the ways our tables face
      let x = 0, y = 0;
      for (const t of res.ours) { x += t.v[0] * t.count; y += t.v[1] * t.count; }
      front = Math.hypot(x, y) > 1e-6 ? yawTo([x, y]) : yawTo(g.v);
    } else front = 0;
    // the side nearer the street front of the house (yaw 0 looks at wall 1 from the road)
    let s = Math.abs(turn(front + 0.62)) <= Math.abs(turn(front - 0.62)) ? 1 : -1;
    if (side) s *= side;
    const list = [];
    for (const d of [0.62, -0.62, 0.35, -0.35, 0.95, -0.95, 0, 1.3, -1.3]) list.push({ yaw: turn(front + d * s), off: Math.abs(d) });
    for (const d of [2.5, -2.5, Math.PI]) list.push({ yaw: turn(front + d * s), off: 2 + Math.abs(d) / 10 });
    return list;
  }

  /* The best pose for the view (aspect: width / height of the picture). o.pitch: the tilt to start
     from; o.side: 1 or -1 for the second side of the house; o.box: what to show; o.margin: share of
     the view kept free round it. Returns { yaw, pitch, pos, seen }. */
  VW.best = function (res, o) {
    o = o || {};
    const W = res.W, list = blockers(W), aims = targets(res, o.table);
    const box = o.box || VW.box(res, { walls: o.walls != null ? o.walls : 2200, pad: o.pad != null ? o.pad : 400 });
    const p0 = o.pitch != null ? o.pitch : 0.88;
    const cands = [];
    const ys = o.yaws ? o.yaws.map((y, i) => ({ yaw: y, off: i * 0.3 })) : yaws(res, o.side || 0);
    // o.avoid: yaws already used (a second picture should not repeat the first)
    const near = (y) => (o.avoid || []).some((a) => Math.abs(turn(y - a)) < 0.5);
    for (const dp of [0, 0.22, 0.45]) for (const y of ys) cands.push({ yaw: y.yaw, pitch: Math.min(CAM.PMAX - 0.05, p0 + dp), cost: y.off * 0.06 + dp * 0.1 + (near(y.yaw) ? 0.6 : 0) });
    let best = null;
    for (const c of cands) {
      const pose = CAM.frame(box, { yaw: c.yaw, pitch: c.pitch, aspect: o.aspect, margin: o.margin, points: o.points });
      const p = pose.pos, from = [p.x * 1000, -p.z * 1000, p.y * 1000];
      const s = seen(list, from, aims);
      const score = s - c.cost;
      if (!best || score > best.score + 1e-9) best = Object.assign(pose, { seen: s, score });
      // the first angle that sees all but a sliver is the one
      if (s >= 0.97 && best === pose && !near(c.yaw)) break;
    }
    return best;
  };

  /* the best view on the screen now: o.now (no glide), o.play (higher, for the shadows of the day) */
  VW.go = function (o) {
    o = o || {};
    const st = RP.app.state;
    if (!st.res) return;
    const make = () => VW.best(st.res, o.play ? { pitch: 0.92, pad: 2200, walls: 3000 } : { pitch: 0.8, pad: 1800, margin: 0.06 });
    CAM.go(make(), { now: o.now, make, ms: o.play ? 700 : 520 });
  };

  /* Where a person may stand to show the size of things: on the roof beside the first table, clear
     of walls, things and the table itself; how 'under': under its panels, between two frames.
     { x, y, z, face (plan direction the person looks) } or null */
  VW.personSpot = function (res, how) {
    const g = res.ours.find((t) => t.kg) || res.ours[0], S = g && g.surf;
    if (!g || !S || !S.inner) return null;
    const room = G.inset(S.inner, 350);
    if (!room) return null;
    const half = Math.max(g.Wu, g.kg ? g.kg.line : 0) / 2, dv = g.Dv / 2, kg = g.kg;
    const things = res.W.list.filter((w) => w.parent === S.id && w.shape !== 'zone');
    const free = (q) => G.inPoly(room, q[0], q[1]) && !things.some((w) => G.inPoly(w.poly, q[0], q[1]) || G.distToPoly(w.poly, q) < 350);
    const mid = g.at(0, 0);
    // under the panels of a kit table, between two frames: the room left below them shows
    if (how === 'under' && kg && kg.us.length > 1) {
      const sv = kg.vF + (kg.vB - kg.vF) * 0.45;
      for (let i = 0; i + 1 < kg.us.length; i++) {
        const q = g.at((kg.us[i] + kg.us[i + 1]) / 2, sv);
        if (!free(q)) continue;
        const f = g.at((kg.us[i] + kg.us[i + 1]) / 2, kg.vF - 1000);
        return { x: q[0], y: q[1], z: S.top, face: [f[0] - q[0], f[1] - q[1]], under: true };
      }
    }
    const tries = [[-half - 550, -dv - 450], [half + 550, -dv - 450], [-half - 650, 0], [half + 650, 0], [-half + 400, -dv - 750], [half - 400, -dv - 750], [0, -dv - 800], [-half - 600, dv + 300], [half + 600, dv + 300], [-half * 0.5, dv + 600], [half * 0.5, dv + 600]];
    for (const [su, sv] of tries) {
      const q = g.at(su, sv);
      if (!free(q)) continue;
      if (res.ours.some((t) => G.inPoly(t.steelFoot || t.foot, q[0], q[1]) || G.distToPoly(t.steelFoot || t.foot, q) < 250)) continue;
      return { x: q[0], y: q[1], z: S.top, face: [mid[0] - q[0], mid[1] - q[1]] };
    }
    // a roof the table fills: under the low edge of the panels, between two front columns
    if (kg && kg.us.length > 1 && how !== 'under') {
      for (let i = 0; i + 1 < kg.us.length; i++) {
        const su = (kg.us[i] + kg.us[i + 1]) / 2, q = g.at(su, kg.vF - 350);
        if (!free(q)) continue;
        const f = g.at(su, kg.vF - 2000);
        return { x: q[0], y: q[1], z: S.top, face: [f[0] - q[0], f[1] - q[1]] };
      }
    }
    return null;
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
