/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* A shape from what a tape can give. Draw makes an outline wall by wall: a wall along one of four
   directions with its length, or a slanted wall to a point tapped roughly, with or without its
   length. A tape cannot measure an angle, so none is asked: the corners are worked out from the
   lengths, the diagonals typed and the walls known to be square to each other, as the corners that
   agree best with all of them (least squares). Lengths in mm. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const DIRS = { r: 0, u: 90, l: 180, d: 270 };

  /* rough: corners as drawn. meas: { len: [{ a, b, L, diag }] (a, b corner numbers),
     rel: [{ i, j, d }] (wall j runs d degrees round from wall i), square: [corner numbers] }.
     Corner 0 stays at the origin and wall 0 along +x. Levenberg-Marquardt. */
  function solve(rough, meas, opt) {
    const n = rough.length, o = Object.assign({ sLen: 10, sDiag: 15, sSq: 0.004, sDraw: 3000 }, opt || {});
    const len = meas.len || [], rel = meas.rel || [], square = meas.square || [];
    const pack = (P) => [P[1][0]].concat(...P.slice(2).map((p) => [p[0], p[1]]));
    const unpack = (v) => { const P = [[0, 0], [v[0], 0]]; for (let i = 2; i < n; i++) P.push([v[1 + (i - 2) * 2], v[2 + (i - 2) * 2]]); return P; };
    const a0 = Math.atan2(rough[1][1] - rough[0][1], rough[1][0] - rough[0][0]), ca = Math.cos(-a0), sa = Math.sin(-a0);
    const R = rough.map((p) => { const x = p[0] - rough[0][0], y = p[1] - rough[0][1]; return [x * ca - y * sa, x * sa + y * ca]; });
    const dirOf = (P, i) => { const p = P[i], q = P[(i + 1) % n], l = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1; return [(q[0] - p[0]) / l, (q[1] - p[1]) / l]; };
    const res = (v) => {
      const P = unpack(v), r = [];
      for (const m of len) r.push((Math.hypot(P[m.b][0] - P[m.a][0], P[m.b][1] - P[m.a][1]) - m.L) / (m.diag ? o.sDiag : o.sLen));
      for (const m of rel) {              // the sine of how far wall j is from d degrees round from wall i
        const di = dirOf(P, m.i), dj = dirOf(P, m.j), t = (m.d * Math.PI) / 180, ex = di[0] * Math.cos(t) - di[1] * Math.sin(t), ey = di[0] * Math.sin(t) + di[1] * Math.cos(t);
        r.push((ex * dj[1] - ey * dj[0]) / o.sSq);
        r.push(Math.min(0, ex * dj[0] + ey * dj[1]) / o.sSq);     // and not the other way round
      }
      for (const i of square) {
        const p = P[(i + n - 1) % n], q = P[i], t = P[(i + 1) % n], ux = p[0] - q[0], uy = p[1] - q[1], wx = t[0] - q[0], wy = t[1] - q[1];
        r.push((ux * wx + uy * wy) / ((Math.hypot(ux, uy) || 1) * (Math.hypot(wx, wy) || 1)) / o.sSq);
      }
      const v0 = pack(R);
      for (let i = 0; i < v.length; i++) r.push((v[i] - v0[i]) / o.sDraw);   // the drawing: a very weak pull
      return r;
    };
    let v = pack(R), lam = 1e-3, r = res(v), cost = r.reduce((a, b) => a + b * b, 0), it = 0;
    for (; it < 200; it++) {
      const m = v.length, J = [];
      for (let j = 0; j < m; j++) { const h = 1e-3 * Math.max(1, Math.abs(v[j]) * 1e-3), w = v.slice(); w[j] += h; const r2 = res(w); J.push(r2.map((x, k) => (x - r[k]) / h)); }
      const A = [], g = [];
      for (let i = 0; i < m; i++) { A.push([]); g.push(-J[i].reduce((a, x, k) => a + x * r[k], 0)); for (let j = 0; j < m; j++) A[i].push(J[i].reduce((a, x, k) => a + x * J[j][k], 0)); }
      let done = false;
      for (let tries = 0; tries < 12; tries++) {
        const M = A.map((row, i) => row.map((x, j) => x + (i === j ? lam * (A[i][i] + 1e-9) : 0))), b = g.slice();
        for (let i = 0; i < m; i++) {
          let p = i;
          for (let k = i + 1; k < m; k++) if (Math.abs(M[k][i]) > Math.abs(M[p][i])) p = k;
          [M[i], M[p]] = [M[p], M[i]]; [b[i], b[p]] = [b[p], b[i]];
          for (let k = i + 1; k < m; k++) { const f = M[k][i] / (M[i][i] || 1e-12); for (let j = i; j < m; j++) M[k][j] -= f * M[i][j]; b[k] -= f * b[i]; }
        }
        const d = new Array(m);
        for (let i = m - 1; i >= 0; i--) { let s = b[i]; for (let j = i + 1; j < m; j++) s -= M[i][j] * d[j]; d[i] = s / (M[i][i] || 1e-12); }
        const w = v.map((x, i) => x + d[i]), r2 = res(w), c2 = r2.reduce((a, x) => a + x * x, 0);
        if (c2 < cost) { const step = Math.max(...d.map(Math.abs)); v = w; r = r2; done = cost - c2 < 1e-12 || step < 1e-4; cost = c2; lam = Math.max(lam / 5, 1e-9); break; }
        lam *= 5;
        if (tries === 11) done = true;
      }
      if (done) break;
    }
    const P = unpack(v), miss = len.map((m) => Math.hypot(P[m.b][0] - P[m.a][0], P[m.b][1] - P[m.a][1]) - m.L);
    const ang = P.map((q, i) => { const p = P[(i + n - 1) % n], t = P[(i + 1) % n]; return (Math.acos(Math.max(-1, Math.min(1, ((p[0] - q[0]) * (t[0] - q[0]) + (p[1] - q[1]) * (t[1] - q[1])) / ((Math.hypot(p[0] - q[0], p[1] - q[1]) || 1) * (Math.hypot(t[0] - q[0], t[1] - q[1]) || 1))))) * 180) / Math.PI; });
    return { P, miss, ang, it, free: 2 * n - 3, known: len.length + rel.length + square.length, worst: Math.max(0, ...miss.map(Math.abs)) };
  }

  /* The walls as drawn, in order: { dir: 'r' | 'u' | 'l' | 'd', L } or a slanted wall
     { to: [x, y] (tapped, rough), L (may be missing) }. The last wall, back to the start, is not
     drawn: it is worked out. `extra`: lengths typed after closing: { len: [{ a, b, L, diag }] }.
     Square walls that do not come back square to the start are a slip of the pad, unless
     opts.slant says the last wall really slants.
     Returns { pts (whole mm, in the drawing's own frame from the start corner), walls: [{ L, typed,
     slant }] with the closing wall last, ok, exact (false: more numbers are needed), need (what to
     measure next), issues: [text] } */
  function walk(walls, extra, opts) {
    const n = walls.length + 1, issues = [];
    let slip = false;
    if (walls.length < 2) return { ok: false, pts: [], walls: [], issues: ['Add at least two walls.'] };
    const vec = (dir) => { const t = (DIRS[dir] * Math.PI) / 180; return [Math.round(Math.cos(t)), Math.round(Math.sin(t))]; };
    // the drawing as it stands: straight walls by their numbers, slanted ones to where they were tapped
    const rough = [[0, 0]];
    for (const w of walls) {
      const p = rough[rough.length - 1];
      if (w.dir) { const d = vec(w.dir); rough.push([p[0] + d[0] * w.L, p[1] + d[1] * w.L]); }
      else if (w.L) { const dx = w.to[0] - p[0], dy = w.to[1] - p[1], l = Math.hypot(dx, dy) || 1; rough.push([p[0] + (dx / l) * w.L, p[1] + (dy / l) * w.L]); }
      else rough.push([w.to[0], w.to[1]]);
    }
    const typed = (extra && extra.len) || [];
    const slanted = walls.some((w) => !w.dir);
    let P = rough, exact = true, need = null;
    if (!slanted && !typed.length) {
      // every wall square: the shape must come back to the start along one of the four directions
      const last = rough[n - 1], dx = -last[0], dy = -last[1], off = Math.min(Math.abs(dx), Math.abs(dy));
      if (off > 30) { if (!(opts && opts.slant)) { issues.push(squareMiss(walls, dx, dy)); slip = true; } }
      else if (off > 0) { P = rough.map((p) => p.slice()); if (Math.abs(dx) < Math.abs(dy)) P[n - 1][0] = 0; else P[n - 1][1] = 0; }
    } else {
      const len = [], rel = [];
      walls.forEach((w, i) => { if (w.L) len.push({ a: i, b: i + 1, L: w.L }); });
      for (const m of typed) len.push(m);
      const ref = walls.findIndex((w) => w.dir);
      walls.forEach((w, i) => { if (w.dir && i !== ref) rel.push({ i: ref, j: i, d: DIRS[w.dir] - DIRS[walls[ref].dir] }); });
      const s = solve(rough, { len, rel });
      // back into the frame of the drawing: wall 0 as it was drawn
      const a = Math.atan2(rough[1][1], rough[1][0]), c = Math.cos(a), sn = Math.sin(a);
      P = s.P.map((p) => [p[0] * c - p[1] * sn, p[0] * sn + p[1] * c]);
      const known = len.length + rel.length, free = 2 * n - 3;
      if (known < free) {
        exact = false;
        const noLen = walls.findIndex((w) => !w.dir && !w.L);
        const has = (x, y) => typed.some((m) => (m.a === x && m.b === y) || (m.a === y && m.b === x));
        if (noLen >= 0) need = { wall: noLen };
        else if (!has(n - 1, 0)) need = { wall: n - 1 };
        else { for (let k = 0; k < n && !need; k++) { const x = k, y = (k + 2) % n; if (n > 3 && !has(x, y)) need = { a: x, b: y }; } }
      }
      len.forEach((m, k) => { if (Math.abs(s.miss[k]) > 15) issues.push((m.diag ? 'The diagonal ' + (m.a + 1) + ' to ' + (m.b + 1) : 'Wall ' + (m.a + 1)) + ' is inconsistent with the other measurements by ' + Math.round(Math.abs(s.miss[k])) + ' mm.'); });
    }
    const pts = P.map((p) => [Math.round(p[0]), Math.round(p[1])]);
    const out = [];
    for (let i = 0; i < n; i++) {
      const p = pts[i], q = pts[(i + 1) % n], w = walls[i];
      const t = typed.find((m) => !m.diag && ((m.a === i && m.b === (i + 1) % n) || (m.b === i && m.a === (i + 1) % n)));
      out.push({ L: Math.round(Math.hypot(q[0] - p[0], q[1] - p[1])), typed: !!((w && w.L) || t), slant: w ? !w.dir : Math.min(Math.abs(q[0] - p[0]), Math.abs(q[1] - p[1])) > 30 });
    }
    let area = 0;
    for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; area += p[0] * q[1] - q[0] * p[1]; }
    if (Math.abs(area) < 1e4) issues.push('The walls do not enclose an area yet.');
    if (crosses(pts)) issues.push('Walls cross each other.');
    return { ok: !issues.length, slip, pts, walls: out, exact, need, issues, diag: n >= 4 ? Math.round(Math.hypot(pts[2][0] - pts[0][0], pts[2][1] - pts[0][1])) : null };
  }
  /* why square walls do not close: which two sides differ, in mm */
  function squareMiss(walls, dx, dy) {
    const sum = { r: 0, l: 0, u: 0, d: 0 }, nums = { r: [], l: [], u: [], d: [] };
    walls.forEach((w, i) => { sum[w.dir] += w.L; nums[w.dir].push(i + 1); });
    // the last wall closes one direction; the other must already agree
    const hor = Math.abs(sum.r - sum.l), ver = Math.abs(sum.u - sum.d);
    const pick = Math.abs(dx) < Math.abs(dy) ? ['r', 'l', hor] : ['u', 'd', ver];
    const a = nums[pick[0]], b = nums[pick[1]];
    const side = (x) => (x.length === 1 ? 'wall ' + x[0] : 'walls ' + x.join(' + '));
    if (a.length && b.length) return (a.length === 1 && b.length === 1 ? 'Walls ' + a[0] + ' and ' + b[0] : 'Opposite sides (' + side(a) + ' and ' + side(b) + ')') + ' differ by ' + Math.round(pick[2]).toLocaleString('en-IN') + ' mm. Check the lengths, or mark the last wall as slanted.';
    return 'The shape does not close: off by ' + Math.round(Math.min(Math.abs(dx), Math.abs(dy))) + ' mm.';
  }
  function crosses(p) {
    const n = p.length, X = (a, b, c, d) => { const o = (u, v, w) => Math.sign((v[0] - u[0]) * (w[1] - u[1]) - (v[1] - u[1]) * (w[0] - u[0])); return o(a, b, c) * o(a, b, d) < 0 && o(c, d, a) * o(c, d, b) < 0; };
    for (let i = 0; i < n; i++) for (let j = i + 2; j < n; j++) { if (i === 0 && j === n - 1) continue; if (X(p[i], p[(i + 1) % n], p[j], p[(j + 1) % n])) return true; }
    return false;
  }

  RP.shapefit = { DIRS, solve, walk };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.shapefit;
})(typeof globalThis !== 'undefined' ? globalThis : this);
