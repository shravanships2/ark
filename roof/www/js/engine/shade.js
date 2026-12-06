/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Sun and shade, worked out from the geometry, not from the picture. A point on a panel is in
   shade when the line from it to the sun meets a block, a parapet, a tree crown or another panel.
   Most things stop the sun whole. A tree crown and a lattice tower stop a share of it (`op`).
   The 3D view draws its shadows with the same sun, so what is seen is what is counted. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, SUN = RP.sun;
  const rad = (d) => (d * Math.PI) / 180, deg = (r) => (r * 180) / Math.PI;

  // Agra and Mathura: units per kWp by month and the share of the light that comes straight from
  // the sun (the rest comes from the whole sky and is hardly cut by a neighbour)
  const MONTH_KWH = [118, 128, 160, 166, 166, 146, 121, 116, 126, 140, 126, 114];
  const BEAM_SHARE = [0.55, 0.62, 0.65, 0.65, 0.62, 0.55, 0.4, 0.4, 0.5, 0.62, 0.58, 0.52];
  const YEAR = 2026;

  /* the sun's direction in the plan frame, for a front facing `faces` (compass degrees) */
  function vec(az, el, faces) {
    const th = rad(az - faces - 180), ce = Math.cos(rad(el));
    return [ce * Math.sin(th), ce * Math.cos(th), Math.sin(rad(el))];
  }
  const at = (loc, m, d, h) => SUN.at(loc, YEAR, m, d, h);

  const cache = new Map();
  function times(loc, kind, from, to) {
    const key = [kind, loc.lat, loc.lon, from, to].join(',');
    if (cache.has(key)) return cache.get(key);
    const out = [];
    if (kind === 'dec') for (let h = from; h <= to + 1e-9; h += 1 / 6) out.push({ h, p: at(loc, 12, 21, h) });
    else if (kind === 'decCoarse') for (let h = from; h <= to + 1e-9; h += 0.5) out.push({ h, p: at(loc, 12, 21, h) });
    else if (kind === 'year') {
      for (let m = 1; m <= 12; m++) for (let h = 5.5; h <= 19.5; h += 1) { const p = at(loc, m, 21, h); if (p.el > 3) out.push({ m: m - 1, h, p, dni: SUN.dni(p.el) }); }
    } else if (kind === 'yearCoarse') {
      for (const m of [12, 2, 4, 6, 8, 10]) for (let h = 6.5; h <= 17.5; h += 1) { const p = at(loc, m, 21, h); if (p.el > 3) out.push({ m: m - 1, h, p, dni: SUN.dni(p.el) }); }
    }
    for (const t of out) t.s = null;
    cache.set(key, out);
    return out;
  }
  const withVec = (list, faces) => list.map((t) => Object.assign({}, t, { s: vec(t.p.az, t.p.el, faces) }));

  /* ---------- what throws shade ---------- */
  function prism(poly, z0, z1, id) { return { poly, z0, z1, bb: G.bbox(poly), id }; }
  function casters(W, tables, opts) {
    const o = opts || {}, out = [];
    for (const w of W.all || W.list) {
      const up = o.boost ? o.boost(w) || 0 : 0;
      if (w.shape === 'zone') continue;
      if (w.shape === 'hole') {
        if (w.h > 0) { const inn = G.inset(w.poly, -120) || w.poly; out.push(prism(inn, w.z0, w.z1, w.id)); }
        continue;
      }
      if (w.shape === 'tree') {
        // the trunk whole, the crown in slices of its own outline, stopping the share its leaves stop
        const t = RP.plan.treeOf(w.b, w.h);
        if (t.trunk > 0) out.push(prism(G.circle(w.c[0], w.c[1], t.trunkR, 6), w.z0, w.z0 + t.trunk, w.id));
        t.slices.forEach((s, i) => out.push(Object.assign(prism(G.circle(w.c[0], w.c[1], s.r, 12), w.z0 + s.z0, w.z0 + s.z1 + (i === t.slices.length - 1 ? up : 0), w.id), { op: t.op })));
        continue;
      }
      if (w.shape === 'tower') {
        const t = RP.plan.towerOf(w.b, w.h);
        for (const s of t.parts) out.push(Object.assign(prism(G.rect(w.c[0], w.c[1], s.w, s.w, 0), w.z0 + s.z0, w.z0 + s.z1, w.id), s.op < 1 ? { op: s.op } : {}));
        continue;
      }
      if (w.shape === 'sheet') { out.push(prism(w.poly, w.z1 - 60, w.z1 + up, w.id)); continue; }
      const poly = w.round ? G.circle(w.c[0], w.c[1], (w.b.d || 1000) / 2, 16) : w.poly;
      out.push(prism(poly, w.z0, w.z1 + (w.par ? 0 : up), w.id));
      if (w.par) {
        const p = w.poly, q = w.inner, n = p.length;
        if (q && q.length === n)
          for (let i = 0; i < n; i++) { const pe = w.par.edges ? w.par.edges[i] : w.par; if (pe.h > 0) out.push(prism(G.ccw([p[i], p[(i + 1) % n], q[(i + 1) % n], q[i]]), w.z1, w.z1 + pe.h + up, w.id)); }
      }
    }
    for (const g of tables || []) {
      if (o.skipTables && o.skipTables.has(g.id)) continue;
      for (const p of g.panels) {
        if (p.skip) continue;
        const zs = p.corners.map((c) => c[2]);
        out.push({ quad: true, o: p.o, e1: p.e1, e2: p.e2, n: p.n, d: p.n[0] * p.o[0] + p.n[1] * p.o[1] + p.n[2] * p.o[2], l1: p.e1[0] ** 2 + p.e1[1] ** 2 + p.e1[2] ** 2, l2: p.e2[0] ** 2 + p.e2[1] ** 2 + p.e2[2] ** 2, z0: Math.min(...zs), z1: Math.max(...zs), bb: G.bbox(p.foot), id: g.id });
      }
    }
    return out;
  }

  function hits(P, s, c) {
    if (P[2] >= c.z1) return false;
    if (c.quad) {
      const den = c.n[0] * s[0] + c.n[1] * s[1] + c.n[2] * s[2];
      if (Math.abs(den) < 1e-9) return false;
      const t = (c.d - (c.n[0] * P[0] + c.n[1] * P[1] + c.n[2] * P[2])) / den;
      if (t <= 1) return false;
      const x = P[0] + s[0] * t - c.o[0], y = P[1] + s[1] * t - c.o[1], z = P[2] + s[2] * t - c.o[2];
      const a = (x * c.e1[0] + y * c.e1[1] + z * c.e1[2]) / c.l1, b = (x * c.e2[0] + y * c.e2[1] + z * c.e2[2]) / c.l2;
      return a >= 0 && a <= 1 && b >= 0 && b <= 1;
    }
    const t0 = Math.max(1e-3, (c.z0 - P[2]) / s[2]), t1 = (c.z1 - P[2]) / s[2];
    if (t1 <= t0) return false;
    const ax = P[0] + s[0] * t0, ay = P[1] + s[1] * t0, bx = P[0] + s[0] * t1, by = P[1] + s[1] * t1;
    if (Math.max(ax, bx) < c.bb[0] || Math.min(ax, bx) > c.bb[2] || Math.max(ay, by) < c.bb[1] || Math.min(ay, by) > c.bb[3]) return false;
    return G.segHitsPoly([ax, ay], [bx, by], c.poly);
  }
  /* how much of the sun is stopped on the way to P: 0 none, 1 all. One tree or tower counts once,
     however many of its parts the line passes through (its densest part first in the list). */
  function shadeAt(P, s, cs) {
    let clear = 1, seen = null;
    for (let i = 0; i < cs.length; i++) {
      const c = cs[i];
      if (c.op < 1 && seen && seen.indexOf(c.id) >= 0) continue;
      if (!hits(P, s, c)) continue;
      if (!(c.op < 1)) return 1;
      clear *= 1 - c.op;
      (seen || (seen = [])).push(c.id);
    }
    return 1 - clear;
  }
  /* in shade, for the 21 December check and for choosing a place: half the sun or more is stopped */
  const blocked = (P, s, cs) => shadeAt(P, s, cs) >= 0.5;
  /* casters that can reach a point at height z at all */
  const above = (cs, z) => cs.filter((c) => c.z1 > z);

  /* points spread over one panel, a hair above the glass */
  function samples(p, nu, ns) {
    const out = [];
    for (let i = 0; i < nu; i++) for (let j = 0; j < ns; j++) {
      const a = (i + 0.5) / nu, b = (j + 0.5) / ns;
      out.push([p.o[0] + p.e1[0] * a + p.e2[0] * b + p.n[0] * 5, p.o[1] + p.e1[1] * a + p.e2[1] * b + p.n[1] * 5, p.o[2] + p.e1[2] * a + p.e2[2] * b + p.n[2] * 5]);
    }
    return out;
  }

  /* Every panel of our tables: shade on the check day (21 December, 9 to 3 by default) and the
     share of the year's sunlight it gets (its Sun score). opts.boost raises blocks whose height is
     not sure, for the doubt check. */
  function panelsShade(W, tables, plan, S, opts) {
    const o = opts || {}, loc = S.location, faces = W.faces;
    const dec = withVec(times(loc, 'dec', S.checkFrom, S.checkTo), faces);
    const year = o.decOnly ? [] : withVec(times(loc, 'year'), faces);
    const all = casters(W, tables, { boost: o.boost });
    const out = new Map();
    let n = 0, loss = 0, decPanels = 0;
    for (const g of tables) {
      if (!g.ours) continue;
      const list = [];
      for (const p of g.panels) {
        if (p.skip) continue;
        const pts = samples(p, 3, 2), cs = above(all, p.corners.reduce((a, c) => Math.min(a, c[2]), Infinity));
        const decAt = [];
        let decHits = 0;
        for (const t of dec) {
          let k = 0;
          for (const P of pts) if (blocked(P, t.s, cs)) k++;
          if (k) { decAt.push(t.h); decHits += k; }
        }
        let tot = new Float64Array(12), lit = new Float64Array(12);
        for (const t of year) {
          const cosI = p.n[0] * t.s[0] + p.n[1] * t.s[1] + p.n[2] * t.s[2];
          if (cosI <= 0) continue;
          const w = t.dni * cosI;
          for (const P of pts) { tot[t.m] += w; lit[t.m] += w * (1 - shadeAt(P, t.s, cs)); }
        }
        let el = 0, den = 0;
        for (let m = 0; m < 12; m++) { const lb = tot[m] > 0 ? 1 - lit[m] / tot[m] : 0; el += MONTH_KWH[m] * BEAM_SHARE[m] * lb; den += MONTH_KWH[m]; }
        const pl = o.decOnly ? 0 : el / den;
        list.push({ i: p.i, dec: decAt.length ? decHits / (dec.length * pts.length) : 0, decAt, loss: pl, score: 1 - pl });
        n++; loss += pl; if (decAt.length) decPanels++;
      }
      out.set(g.id, list);
    }
    return { panels: out, loss: n ? loss / n : 0, score: n ? 1 - loss / n : 1, decPanels, n };
  }

  /* how much sun a spot of a roof gets, on a grid, at the height of the low and the high edge of
     the panels: for choosing where the panels go. Returns a grid in the table's own frame. */
  async function roofMap(W, tables, surf, opts) {
    const o = opts || {}, S = o.S, loc = S.location, faces = W.faces;
    const dec = withVec(times(loc, 'decCoarse', S.checkFrom, S.checkTo), faces);
    const year = withVec(times(loc, 'yearCoarse'), faces);
    const all = casters(W, tables, { skipTables: o.skipTables });
    const n = o.normal;
    const step = o.step;
    const bb = G.bbox(surf.inner);
    const nx = Math.max(1, Math.ceil((bb[2] - bb[0]) / step) + 1), ny = Math.max(1, Math.ceil((bb[3] - bb[1]) / step) + 1);
    const lv = [o.zLo, o.zHi];
    const sun = [new Float32Array(nx * ny), new Float32Array(nx * ny)], decS = [new Uint8Array(nx * ny), new Uint8Array(nx * ny)];
    const cs = [above(all, o.zLo), above(all, o.zHi)];
    let tw = 0;
    const wts = year.map((t) => { const c = Math.max(0, n[0] * t.s[0] + n[1] * t.s[1] + n[2] * t.s[2]); tw += t.dni * c; return t.dni * c; });
    let tick = Date.now();
    for (let j = 0; j < ny; j++) {
      for (let i = 0; i < nx; i++) {
        const x = bb[0] + i * step, y = bb[1] + j * step;
        if (!G.inPoly(surf.inner, x, y) && G.distToPoly(surf.inner, [x, y]) > step) continue;
        for (let k = 0; k < 2; k++) {
          const P = [x, y, lv[k]];
          let lit = 0;
          for (let q = 0; q < year.length; q++) if (wts[q] > 0) lit += wts[q] * (1 - shadeAt(P, year[q].s, cs[k]));
          sun[k][j * nx + i] = tw > 0 ? lit / tw : 1;
          let d = 0;
          for (const t of dec) if (blocked(P, t.s, cs[k])) { d = 1; break; }
          decS[k][j * nx + i] = d;
        }
      }
      if (o.pause && Date.now() - tick > 40) { await o.pause(); tick = Date.now(); if (o.cancelled && o.cancelled()) return null; }
    }
    const look = (x, y, z) => {
      const fi = (x - bb[0]) / step, fj = (y - bb[1]) / step;
      const i = Math.max(0, Math.min(nx - 1, Math.round(fi))), j = Math.max(0, Math.min(ny - 1, Math.round(fj)));
      const f = Math.max(0, Math.min(1, (z - o.zLo) / Math.max(1, o.zHi - o.zLo)));
      const idx = j * nx + i;
      return { sun: sun[0][idx] * (1 - f) + sun[1][idx] * f, dec: f < 0.5 ? decS[0][idx] : decS[1][idx] };
    };
    return { look, nx, ny, step, bb };
  }

  /* How a panel's facing and tilt change a year's units against the usual 15 degrees to the south. */
  const factorCache = {};
  function directionFactor(tiltDeg, facing, loc) {
    const key = [Math.round(tiltDeg * 10), Math.round(facing), loc.lat, loc.lon].join(',');
    if (factorCache[key]) return factorCache[key];
    const tl = times(loc, 'year');
    const poa = (tilt, az) => {
      const n = [Math.sin(rad(tilt)) * Math.sin(rad(az)), Math.sin(rad(tilt)) * Math.cos(rad(az)), Math.cos(rad(tilt))];
      const beam = new Float64Array(12), horiz = new Float64Array(12);
      for (const t of tl) {
        const p = t.p, ce = Math.cos(rad(p.el));
        const s = [ce * Math.sin(rad(p.az)), ce * Math.cos(rad(p.az)), Math.sin(rad(p.el))];
        beam[t.m] += t.dni * Math.max(0, n[0] * s[0] + n[1] * s[1] + n[2] * s[2]);
        horiz[t.m] += t.dni * s[2];
      }
      return (m) => BEAM_SHARE[m] * (beam[m] / horiz[m]) + (1 - BEAM_SHARE[m]) * (1 + Math.cos(rad(tilt))) / 2;
    };
    const cur = poa(tiltDeg, facing), ref = poa(15, 180);
    let num = 0, den = 0;
    for (let m = 0; m < 12; m++) { num += MONTH_KWH[m] * (cur(m) / ref(m)); den += MONTH_KWH[m]; }
    return (factorCache[key] = num / den);
  }

  /* the sun at the plan's day and time, and the hours of daylight that day */
  function dayOf(key) {
    if (key === 'today') { const d = new Date(); return { m: d.getMonth() + 1, d: d.getDate(), key }; }
    const [m, d] = String(key || '12-21').split('-').map(Number);
    return { m: m || 12, d: d || 21, key };
  }
  function sunAt(loc, faces, dayKey, hours) {
    const D = dayOf(dayKey), p = at(loc, D.m, D.d, hours);
    return { az: p.az, el: p.el, s: vec(p.az, p.el, faces) };
  }
  function daylight(loc, dayKey) {
    const D = dayOf(dayKey);
    let rise = 6, set = 18, prev = null;
    for (let h = 4; h <= 21; h += 1 / 12) {
      const e = at(loc, D.m, D.d, h).el;
      if (prev != null && prev <= 0 && e > 0) rise = h;
      if (prev != null && prev > 0 && e <= 0) set = h;
      prev = e;
    }
    return { rise, set };
  }
  /* how far a building can throw shade, as a multiple of how much taller it is, by direction
     (between the check hours, all year): [[bearing, multiple], ...] */
  function reach(loc, from, to) {
    const key = ['reach', loc.lat, loc.lon, from, to].join(',');
    if (cache.has(key)) return cache.get(key);
    const best = new Map();
    for (let m = 1; m <= 12; m++) for (const d of [1, 11, 21]) for (let h = from; h <= to + 1e-9; h += 1 / 12) {
      const p = at(loc, m, d, h);
      if (p.el <= 1) continue;
      const b = Math.round(p.az / 5) * 5 % 360, k = 1 / Math.tan(rad(p.el));
      if (!best.has(b) || best.get(b) < k) best.set(b, k);
    }
    const out = Array.from(best.entries()).sort((a, b) => a[0] - b[0]);
    cache.set(key, out);
    return out;
  }

  RP.shade = { MONTH_KWH, BEAM_SHARE, YEAR, vec, times, casters, hits, blocked, samples, panelsShade, roofMap, directionFactor, dayOf, sunAt, daylight, reach };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.shade;
})(typeof globalThis !== 'undefined' ? globalThis : this);
