/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Geometry helpers. Roof frame: x to the right along Side A, y down towards Side C,
   z up from the roof floor. All lengths in feet. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const EPS = 1e-9;

  const rect = (x, y, w, h) => [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];

  function circle(cx, cy, r, n) {
    n = n || 20;
    const R = r / Math.cos(Math.PI / n); // circumscribed so the polygon covers the circle
    const out = [];
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2;
      out.push([cx + R * Math.cos(a), cy + R * Math.sin(a)]);
    }
    return out;
  }

  function area(poly) {
    let s = 0;
    for (let i = 0; i < poly.length; i++) {
      const p = poly[i], q = poly[(i + 1) % poly.length];
      s += p[0] * q[1] - q[0] * p[1];
    }
    return s / 2;
  }

  const ccw = (poly) => (area(poly) < 0 ? poly.slice().reverse() : poly);

  function hull(points) {
    const pts = points.map((p) => [p[0], p[1]]).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    if (pts.length < 3) return pts;
    const cross = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const lower = [], upper = [];
    for (const p of pts) {
      while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], p) <= EPS) lower.pop();
      lower.push(p);
    }
    for (let i = pts.length - 1; i >= 0; i--) {
      const p = pts[i];
      while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], p) <= EPS) upper.pop();
      upper.push(p);
    }
    upper.pop(); lower.pop();
    return lower.concat(upper); // counter-clockwise (positive signed area)
  }

  /* Keep the part of a polygon where a*x + b*y <= c. */
  function clipHalf(poly, a, b, c) {
    const out = [];
    for (let i = 0; i < poly.length; i++) {
      const P = poly[i], Q = poly[(i + 1) % poly.length];
      const dp = a * P[0] + b * P[1] - c, dq = a * Q[0] + b * Q[1] - c;
      if (dp <= 0) out.push(P);
      if ((dp < 0 && dq > 0) || (dp > 0 && dq < 0)) {
        const t = dp / (dp - dq);
        out.push([P[0] + t * (Q[0] - P[0]), P[1] + t * (Q[1] - P[1])]);
      }
    }
    return out;
  }

  /* Clip polygon to a rectangle [x0,x1] x [y0,y1]. */
  function clipRect(poly, x0, y0, x1, y1) {
    let p = clipHalf(poly, -1, 0, -x0);
    if (p.length) p = clipHalf(p, 1, 0, x1);
    if (p.length) p = clipHalf(p, 0, -1, -y0);
    if (p.length) p = clipHalf(p, 0, 1, y1);
    return p;
  }

  /* Parameter interval [tin, tout] where p + t*d lies inside convex CCW polygon, or null. */
  function rayConvex(px, py, dx, dy, poly) {
    let tin = -Infinity, tout = Infinity;
    const n = poly.length;
    for (let i = 0; i < n; i++) {
      const A = poly[i], B = poly[(i + 1) % n];
      const nx = B[1] - A[1], ny = -(B[0] - A[0]); // outward normal for CCW
      const num = nx * (A[0] - px) + ny * (A[1] - py);
      const den = nx * dx + ny * dy;
      if (Math.abs(den) < EPS) {
        if (num < 0) return null;
      } else if (den > 0) {
        const t = num / den;
        if (t < tout) tout = t;
      } else {
        const t = num / den;
        if (t > tin) tin = t;
      }
      if (tin > tout) return null;
    }
    return [tin, tout];
  }

  function inConvex(poly, x, y, tol) {
    tol = tol || 0;
    const n = poly.length;
    for (let i = 0; i < n; i++) {
      const A = poly[i], B = poly[(i + 1) % n];
      const nx = B[1] - A[1], ny = -(B[0] - A[0]);
      const len = Math.hypot(nx, ny) || 1;
      if ((nx * (x - A[0]) + ny * (y - A[1])) / len > tol) return false;
    }
    return true;
  }

  /* Point in any simple polygon (ray casting). */
  function inPoly(poly, x, y) {
    let inside = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      const xi = poly[i][0], yi = poly[i][1], xj = poly[j][0], yj = poly[j][1];
      if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
    }
    return inside;
  }

  function bbox(poly) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const p of poly) {
      if (p[0] < x0) x0 = p[0];
      if (p[0] > x1) x1 = p[0];
      if (p[1] < y0) y0 = p[1];
      if (p[1] > y1) y1 = p[1];
    }
    return [x0, y0, x1, y1];
  }

  /* Outward unit normal of edge P->Q of a counter-clockwise polygon (positive area). */
  function edgeNormal(P, Q) {
    const nx = Q[1] - P[1], ny = -(Q[0] - P[0]);
    const l = Math.hypot(nx, ny) || 1;
    return [nx / l, ny / l];
  }

  /* Convex CCW polygon grown outwards by d (sharp corners), e.g. the outside of a parapet. */
  function grow(poly, d) {
    const n = poly.length;
    const lines = poly.map((P, i) => {
      const nn = edgeNormal(P, poly[(i + 1) % n]);
      return { n: nn, c: nn[0] * P[0] + nn[1] * P[1] + d };
    });
    return poly.map((P, i) => {
      const L1 = lines[(i + n - 1) % n], L2 = lines[i];
      const det = L1.n[0] * L2.n[1] - L1.n[1] * L2.n[0];
      if (Math.abs(det) < 1e-9) return [P[0] + L2.n[0] * d, P[1] + L2.n[1] * d];
      return [(L1.c * L2.n[1] - L2.c * L1.n[1]) / det, (L1.n[0] * L2.c - L2.n[0] * L1.c) / det];
    });
  }

  /* Convex CCW polygon shrunk inwards by d: every wall moved in by d. Empty if nothing is left. */
  function shrink(poly, d) {
    let out = poly.slice();
    const n = poly.length;
    for (let i = 0; i < n && out.length; i++) {
      const P = poly[i], nn = edgeNormal(P, poly[(i + 1) % n]);
      out = clipHalf(out, nn[0], nn[1], nn[0] * P[0] + nn[1] * P[1] - d);
    }
    return out.length >= 3 && Math.abs(area(out)) > 1e-6 ? out : [];
  }

  /* Smallest inside angle of a polygon, in degrees. */
  function minAngle(poly) {
    let m = 180;
    const n = poly.length;
    for (let i = 0; i < n; i++) {
      const A = poly[(i + n - 1) % n], B = poly[i], Cc = poly[(i + 1) % n];
      const u = [A[0] - B[0], A[1] - B[1]], v = [Cc[0] - B[0], Cc[1] - B[1]];
      const c = (u[0] * v[0] + u[1] * v[1]) / ((Math.hypot(u[0], u[1]) * Math.hypot(v[0], v[1])) || 1);
      m = Math.min(m, (Math.acos(Math.max(-1, Math.min(1, c))) * 180) / Math.PI);
    }
    return m;
  }

  /* Is a polygon convex (no inward corner)? */
  function isConvex(poly) {
    const n = poly.length;
    let sign = 0;
    for (let i = 0; i < n; i++) {
      const A = poly[i], B = poly[(i + 1) % n], C = poly[(i + 2) % n];
      const c = (B[0] - A[0]) * (C[1] - B[1]) - (B[1] - A[1]) * (C[0] - B[0]);
      if (Math.abs(c) < 1e-9) continue;
      if (sign === 0) sign = Math.sign(c);
      else if (Math.sign(c) !== sign) return false;
    }
    return true;
  }

  /* Ear clipping: a simple polygon (any orientation) as triangles, each a small convex polygon
     with the same orientation as the input. Used so an L-shaped room still casts exact shadows. */
  function triangulate(poly) {
    const n = poly.length;
    if (n < 3) return [];
    if (isConvex(poly)) return [poly.slice()];
    const pos = area(poly) > 0;
    const idx = [];
    for (let i = 0; i < n; i++) idx.push(i);
    const out = [];
    const cross = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
    const inside = (a, b, c, p) => {
      const s1 = cross(a, b, p), s2 = cross(b, c, p), s3 = cross(c, a, p);
      return (s1 >= -1e-9 && s2 >= -1e-9 && s3 >= -1e-9) || (s1 <= 1e-9 && s2 <= 1e-9 && s3 <= 1e-9);
    };
    let guard = 0;
    while (idx.length > 3 && guard++ < 10000) {
      let clipped = false;
      for (let k = 0; k < idx.length; k++) {
        const i0 = idx[(k + idx.length - 1) % idx.length], i1 = idx[k], i2 = idx[(k + 1) % idx.length];
        const a = poly[i0], b = poly[i1], c = poly[i2];
        const cr = cross(a, b, c);
        if ((pos && cr <= 1e-9) || (!pos && cr >= -1e-9)) continue; // not a convex corner
        let ok = true;
        for (const j of idx) {
          if (j === i0 || j === i1 || j === i2) continue;
          if (inside(a, b, c, poly[j])) { ok = false; break; }
        }
        if (!ok) continue;
        out.push([a, b, c]);
        idx.splice(k, 1);
        clipped = true;
        break;
      }
      if (!clipped) break;
    }
    if (idx.length === 3) out.push([poly[idx[0]], poly[idx[1]], poly[idx[2]]]);
    return out;
  }

  RP.geom = { EPS, rect, circle, area, ccw, hull, clipHalf, clipRect, rayConvex, inConvex, inPoly, bbox, edgeNormal, grow, shrink, minAngle, isConvex, triangulate };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.geom;
})(typeof globalThis !== 'undefined' ? globalThis : this);
