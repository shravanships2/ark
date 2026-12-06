/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Flat geometry in millimetres: outlines as lists of [x, y] corners, counter-clockwise seen from
   above (x to the right, y to the back of the house). */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const EPS = 1e-6;

  function area(p) {
    let a = 0;
    for (let i = 0, n = p.length; i < n; i++) { const q = p[i], r = p[(i + 1) % n]; a += q[0] * r[1] - r[0] * q[1]; }
    return a / 2;
  }
  const ccw = (p) => (area(p) < 0 ? p.slice().reverse() : p.slice());
  function centroid(p) {
    let a = 0, cx = 0, cy = 0;
    for (let i = 0, n = p.length; i < n; i++) {
      const q = p[i], r = p[(i + 1) % n], c = q[0] * r[1] - r[0] * q[1];
      a += c; cx += (q[0] + r[0]) * c; cy += (q[1] + r[1]) * c;
    }
    if (Math.abs(a) < EPS) { let x = 0, y = 0; for (const q of p) { x += q[0]; y += q[1]; } return [x / p.length, y / p.length]; }
    return [cx / (3 * a), cy / (3 * a)];
  }
  function bbox(p) {
    let a = Infinity, b = Infinity, c = -Infinity, d = -Infinity;
    for (const q of p) { if (q[0] < a) a = q[0]; if (q[1] < b) b = q[1]; if (q[0] > c) c = q[0]; if (q[1] > d) d = q[1]; }
    return [a, b, c, d];
  }
  const bbOverlap = (a, b, m) => a[0] - (m || 0) <= b[2] && b[0] - (m || 0) <= a[2] && a[1] - (m || 0) <= b[3] && b[1] - (m || 0) <= a[3];

  function inPoly(p, x, y) {
    let inside = false;
    for (let i = 0, j = p.length - 1; i < p.length; j = i++) {
      const xi = p[i][0], yi = p[i][1], xj = p[j][0], yj = p[j][1];
      if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
    }
    return inside;
  }

  const cross = (ax, ay, bx, by) => ax * by - ay * bx;
  /* do segments ab and cd cross (touching counts) */
  function segX(a, b, c, d) {
    const d1 = cross(d[0] - c[0], d[1] - c[1], a[0] - c[0], a[1] - c[1]);
    const d2 = cross(d[0] - c[0], d[1] - c[1], b[0] - c[0], b[1] - c[1]);
    const d3 = cross(b[0] - a[0], b[1] - a[1], c[0] - a[0], c[1] - a[1]);
    const d4 = cross(b[0] - a[0], b[1] - a[1], d[0] - a[0], d[1] - a[1]);
    if (((d1 > EPS && d2 < -EPS) || (d1 < -EPS && d2 > EPS)) && ((d3 > EPS && d4 < -EPS) || (d3 < -EPS && d4 > EPS))) return true;
    return false;
  }
  /* does segment ab touch the inside of polygon p */
  function segHitsPoly(a, b, p) {
    if (inPoly(p, a[0], a[1]) || inPoly(p, b[0], b[1])) return true;
    for (let i = 0, n = p.length; i < n; i++) if (segX(a, b, p[i], p[(i + 1) % n])) return true;
    return false;
  }
  /* do two polygons share any area */
  function overlap(p, q) {
    if (!bbOverlap(bbox(p), bbox(q))) return false;
    for (const v of p) if (inPoly(q, v[0], v[1])) return true;
    for (const v of q) if (inPoly(p, v[0], v[1])) return true;
    for (let i = 0; i < p.length; i++) for (let j = 0; j < q.length; j++) if (segX(p[i], p[(i + 1) % p.length], q[j], q[(j + 1) % q.length])) return true;
    // the same outline twice
    const c = centroid(p);
    return inPoly(q, c[0], c[1]) && inPoly(p, c[0], c[1]);
  }
  /* is p wholly inside q (edges may touch) */
  function inside(p, q, tol) {
    const t = tol == null ? 0.5 : tol;
    for (const v of p) if (!inPoly(q, v[0], v[1]) && distToPoly(q, v) > t) return false;
    for (let i = 0; i < p.length; i++) for (let j = 0; j < q.length; j++) if (segX(p[i], p[(i + 1) % p.length], q[j], q[(j + 1) % q.length])) {
      // a crossing only counts when it is real, not a touch along an edge within the tolerance
      const a = p[i], b = p[(i + 1) % p.length];
      const mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
      if (!inPoly(q, mid[0], mid[1]) && distToPoly(q, mid) > t) return false;
      const c = q[j], d = q[(j + 1) % q.length], m2 = [(c[0] + d[0]) / 2, (c[1] + d[1]) / 2];
      if (inPoly(p, m2[0], m2[1]) && distToPoly(p, m2) > t) return false;
    }
    return true;
  }

  function distSeg(p, a, b) {
    const dx = b[0] - a[0], dy = b[1] - a[1], l2 = dx * dx + dy * dy;
    let t = l2 > EPS ? ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2 : 0;
    t = Math.max(0, Math.min(1, t));
    return Math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy);
  }
  function distToPoly(q, p) {
    let d = Infinity;
    for (let i = 0, n = q.length; i < n; i++) d = Math.min(d, distSeg(p, q[i], q[(i + 1) % n]));
    return d;
  }
  /* shortest distance between two outlines (0 when they overlap) */
  function polyDist(p, q) {
    if (overlap(p, q)) return 0;
    let d = Infinity;
    for (const v of p) d = Math.min(d, distToPoly(q, v));
    for (const v of q) d = Math.min(d, distToPoly(p, v));
    return d;
  }

  /* edge i of a counter-clockwise outline: its direction (unit), outward normal, length */
  function edge(p, i) {
    const a = p[i], b = p[(i + 1) % p.length];
    const dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1;
    return { a, b, d: [dx / l, dy / l], n: [dy / l, -dx / l], len: Math.hypot(dx, dy) };
  }
  /* where two lines meet (point and direction each), or null when parallel */
  function lineX(p, d, q, e) {
    const den = cross(d[0], d[1], e[0], e[1]);
    if (Math.abs(den) < 1e-9) return null;
    const t = cross(q[0] - p[0], q[1] - p[1], e[0], e[1]) / den;
    return [p[0] + d[0] * t, p[1] + d[1] * t];
  }
  /* the outline moved in by d (out when d is negative), sharp corners; null when it vanishes */
  function inset(p, d) {
    if (!d) return p.map((v) => v.slice());
    const n = p.length, lines = [];
    for (let i = 0; i < n; i++) { const e = edge(p, i); lines.push({ o: [e.a[0] - e.n[0] * d, e.a[1] - e.n[1] * d], d: e.d }); }
    const out = [];
    for (let i = 0; i < n; i++) {
      const L0 = lines[(i + n - 1) % n], L1 = lines[i];
      const x = lineX(L0.o, L0.d, L1.o, L1.d);
      out.push(x || L1.o.slice());
    }
    const a0 = area(p), a1 = area(out);
    if (a0 > 0 && (a1 <= EPS || (d > 0 && a1 > a0))) return null;
    // a corner pushed past the next one: the inset outline folds over itself
    for (let i = 0; i < n; i++) {
      const e0 = edge(p, i), a = out[i], b = out[(i + 1) % n];
      if ((b[0] - a[0]) * e0.d[0] + (b[1] - a[1]) * e0.d[1] < -1) return null;
    }
    return out;
  }

  /* the same, each wall pushed in by its own distance (0: that wall stays) */
  function insetEdges(p, ds) {
    const n = p.length;
    if (!ds || ds.length !== n) return inset(p, (ds && ds[0]) || 0);
    if (ds.every((d) => !d)) return p.map((v) => v.slice());
    const lines = [];
    for (let i = 0; i < n; i++) { const e = edge(p, i), d = ds[i] || 0; lines.push({ o: [e.a[0] - e.n[0] * d, e.a[1] - e.n[1] * d], d: e.d }); }
    const out = [];
    for (let i = 0; i < n; i++) {
      const L0 = lines[(i + n - 1) % n], L1 = lines[i];
      out.push(lineX(L0.o, L0.d, L1.o, L1.d) || L1.o.slice());
    }
    if (area(p) > 0 && area(out) <= EPS) return null;
    for (let i = 0; i < n; i++) {
      const e0 = edge(p, i), a = out[i], b = out[(i + 1) % n];
      if ((b[0] - a[0]) * e0.d[0] + (b[1] - a[1]) * e0.d[1] < -1) return null;
    }
    return out;
  }
  /* the part of a convex outline on the side of the line through a where (q - a) . n <= d */
  function clipHalf(p, a, n, d) {
    const out = [], f = (q) => (q[0] - a[0]) * n[0] + (q[1] - a[1]) * n[1] - d;
    for (let i = 0; i < p.length; i++) {
      const q = p[i], r = p[(i + 1) % p.length], fq = f(q), fr = f(r);
      if (fq <= 0) out.push(q);
      if ((fq < 0 && fr > 0) || (fq > 0 && fr < 0)) { const t = fq / (fq - fr); out.push([q[0] + (r[0] - q[0]) * t, q[1] + (r[1] - q[1]) * t]); }
    }
    return out;
  }

  const rot = (v, c, a) => {
    const s = Math.sin(a), co = Math.cos(a), x = v[0] - c[0], y = v[1] - c[1];
    return [c[0] + x * co - y * s, c[1] + x * s + y * co];
  };
  /* a rectangle centred at (cx, cy), l along the direction a (radians), w across */
  function rect(cx, cy, l, w, a) {
    const u = [Math.cos(a || 0), Math.sin(a || 0)], v = [-u[1], u[0]];
    const hl = l / 2, hw = w / 2;
    return [[-hl, -hw], [hl, -hw], [hl, hw], [-hl, hw]].map(([s, t]) => [cx + u[0] * s + v[0] * t, cy + u[1] * s + v[1] * t]);
  }
  function circle(cx, cy, r, n) {
    const out = [], k = n || 20;
    for (let i = 0; i < k; i++) { const t = (i / k) * Math.PI * 2; out.push([cx + r * Math.cos(t), cy + r * Math.sin(t)]); }
    return out;
  }
  /* the part of polygon p inside the convex polygon c (counter-clockwise) */
  function clipConvex(p, c) {
    let out = p;
    for (let i = 0; i < c.length && out.length; i++) {
      const a = c[i], b = c[(i + 1) % c.length];
      const side = (q) => cross(b[0] - a[0], b[1] - a[1], q[0] - a[0], q[1] - a[1]);
      const next = [];
      for (let j = 0; j < out.length; j++) {
        const P = out[j], Q = out[(j + 1) % out.length], sp = side(P), sq = side(Q);
        if (sp >= 0) next.push(P);
        if ((sp >= 0) !== (sq >= 0)) { const t = sp / (sp - sq); next.push([P[0] + (Q[0] - P[0]) * t, P[1] + (Q[1] - P[1]) * t]); }
      }
      out = next;
    }
    return out;
  }
  function selfCrosses(p) {
    const n = p.length;
    for (let i = 0; i < n; i++) for (let j = i + 2; j < n; j++) {
      if (i === 0 && j === n - 1) continue;
      if (segX(p[i], p[(i + 1) % n], p[j], p[(j + 1) % n])) return true;
    }
    return false;
  }
  /* corners in a straight line, or on top of each other, taken out */
  function tidy(p, tol) {
    const t = tol || 2;
    let out = p.filter((v, i) => Math.hypot(v[0] - p[(i + 1) % p.length][0], v[1] - p[(i + 1) % p.length][1]) > t);
    let again = true;
    while (again && out.length > 3) {
      again = false;
      for (let i = 0; i < out.length; i++) {
        const a = out[(i + out.length - 1) % out.length], b = out[i], c = out[(i + 1) % out.length];
        if (distSeg(b, a, c) < t) { out.splice(i, 1); again = true; break; }
      }
    }
    return out;
  }
  const angDeg = (d) => (Math.atan2(d[1], d[0]) * 180) / Math.PI;
  const norm180 = (a) => { let x = ((a % 360) + 360) % 360; if (x > 180) x -= 360; return x; };
  const norm360 = (a) => ((a % 360) + 360) % 360;
  const round = (p) => p.map((v) => [Math.round(v[0]), Math.round(v[1])]);

  RP.geo = { EPS, area, ccw, centroid, bbox, bbOverlap, inPoly, segX, segHitsPoly, overlap, inside, distSeg, distToPoly, polyDist, edge, lineX, inset, insetEdges, clipHalf, rot, rect, circle, clipConvex, selfCrosses, tidy, angDeg, norm180, norm360, round };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.geo;
})(typeof globalThis !== 'undefined' ? globalThis : this);
