/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Shadows and shade loss. A point on a panel is in shade when the line from it towards
   the sun hits a wall, an item on the roof, a neighbour, a tree or another panel row. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geom, SUN = RP.sun;
  const rad = SUN.rad;

  // Agra/Mathura: relative monthly output (kWh per kWp) and the share of sunlight that is direct beam.
  const MONTH_KWH = [118, 128, 160, 166, 166, 146, 121, 116, 126, 140, 126, 114];
  const BEAM_SHARE = [0.55, 0.62, 0.65, 0.65, 0.62, 0.55, 0.4, 0.4, 0.5, 0.62, 0.58, 0.52];
  const YEAR = 2026;

  function sunVec(p, aFaces) {
    const t = rad(p.az - aFaces), ce = Math.cos(rad(p.el));
    return [ce * Math.sin(t), -ce * Math.cos(t), Math.sin(rad(p.el))];
  }

  function panelOcc(slot) {
    const n = slot.n, o = slot.o;
    let zmax = -Infinity, zmin = Infinity;
    for (const c of slot.corners) { zmax = Math.max(zmax, c[2]); zmin = Math.min(zmin, c[2]); }
    return {
      id: slot.id, row: slot.row, surf: slot.surf, o, e1: slot.e1, e2: slot.e2, n, zmin,
      d: n[0] * o[0] + n[1] * o[1] + n[2] * o[2],
      l1: slot.e1[0] ** 2 + slot.e1[1] ** 2 + slot.e1[2] ** 2,
      l2: slot.e2[0] ** 2 + slot.e2[1] ** 2 + slot.e2[2] ** 2,
      bb: G.bbox(slot.foot), zmax,
    };
  }

  function blocked(P, s, prisms, panels) {
    for (let i = 0; i < prisms.length; i++) {
      const pr = prisms[i];
      if (P[2] >= pr.z1) continue;
      const t0 = Math.max(0, (pr.z0 - P[2]) / s[2]);
      const t1 = (pr.z1 - P[2]) / s[2];
      if (t1 <= t0) continue;
      const xa = P[0] + t0 * s[0], ya = P[1] + t0 * s[1], xb = P[0] + t1 * s[0], yb = P[1] + t1 * s[1];
      const bb = pr.bb;
      if ((xa > xb ? xa : xb) < bb[0] || (xa < xb ? xa : xb) > bb[2] || (ya > yb ? ya : yb) < bb[1] || (ya < yb ? ya : yb) > bb[3]) continue;
      const iv = G.rayConvex(P[0], P[1], s[0], s[1], pr.poly);
      if (!iv) continue;
      if (Math.min(t1, iv[1]) > Math.max(t0, iv[0]) + 1e-9) return true;
    }
    if (panels) {
      for (let i = 0; i < panels.length; i++) {
        const q = panels[i];
        const tz = (q.zmax - P[2]) / s[2];
        if (tz <= 0) continue;
        const xb = P[0] + tz * s[0], yb = P[1] + tz * s[1];
        const bb = q.bb;
        if ((P[0] > xb ? P[0] : xb) < bb[0] || (P[0] < xb ? P[0] : xb) > bb[2] || (P[1] > yb ? P[1] : yb) < bb[1] || (P[1] < yb ? P[1] : yb) > bb[3]) continue;
        const n = q.n;
        const den = n[0] * s[0] + n[1] * s[1] + n[2] * s[2];
        if (Math.abs(den) < 1e-12) continue;
        const t = (q.d - (n[0] * P[0] + n[1] * P[1] + n[2] * P[2])) / den;
        if (t <= 1e-6) continue;
        const wx = P[0] + t * s[0] - q.o[0], wy = P[1] + t * s[1] - q.o[1], wz = P[2] + t * s[2] - q.o[2];
        const a1 = (wx * q.e1[0] + wy * q.e1[1] + wz * q.e1[2]) / q.l1;
        if (a1 < 0 || a1 > 1) continue;
        const a2 = (wx * q.e2[0] + wy * q.e2[1] + wz * q.e2[2]) / q.l2;
        if (a2 >= 0 && a2 <= 1) return true;
      }
    }
    return false;
  }

  function samples(slot, nu, ns) {
    const out = [], o = slot.o, e1 = slot.e1, e2 = slot.e2, n = slot.n;
    for (let j = 0; j < ns; j++)
      for (let i = 0; i < nu; i++) {
        const a = (i + 0.5) / nu, b = (j + 0.5) / ns;
        out.push([
          o[0] + a * e1[0] + b * e2[0] + n[0] * 1e-4,
          o[1] + a * e1[1] + b * e2[1] + n[1] * 1e-4,
          o[2] + a * e1[2] + b * e2[2] + n[2] * 1e-4,
        ]);
      }
    return out;
  }

  /* Panels that can shade a panel: rows in front of it on the same roof (rows behind and the
     same row cannot), and any higher panels on other roofs. Only panels near enough to reach it
     with the sun 3 degrees up or more (lower sun carries almost no energy). */
  const REACH = 1 / Math.tan(rad(3));
  function frontPanels(occs, slot) {
    let zmin = Infinity;
    for (const c of slot.corners) zmin = Math.min(zmin, c[2]);
    const bb = G.bbox(slot.foot);
    return occs.filter((q) => {
      if (q.id === slot.id || !(q.surf === slot.surf ? q.row < slot.row : q.zmax > zmin)) return false;
      const reach = (q.zmax - zmin) * REACH;
      if (reach <= 0) return false;
      const dx = Math.max(0, q.bb[0] - bb[2], bb[0] - q.bb[2]), dy = Math.max(0, q.bb[1] - bb[3], bb[1] - q.bb[3]);
      return dx * dx + dy * dy <= reach * reach;
    });
  }

  function annualTimes(loc) {
    const out = [];
    for (let m = 1; m <= 12; m++)
      for (let h = 5.5; h <= 19.5; h += 1) {
        const p = SUN.at(loc, YEAR, m, 21, h);
        if (p.el <= 3) continue;
        out.push({ m: m - 1, p, dni: SUN.dni(p.el) });
      }
    return out;
  }

  /* Yearly shade loss (fraction of output) for each slot.
     withPanels: list of slots that are panels and can shade each other. */
  function yearlyLoss(scene, slots, opts) {
    opts = opts || {};
    const nu = opts.nu || 3, ns = opts.ns || 2;
    const times = annualTimes(scene.loc);
    const occs = opts.withPanels ? opts.withPanels.map(panelOcc) : null;
    const res = [];
    for (const slot of slots) {
      const pts = samples(slot, nu, ns);
      const front = occs ? frontPanels(occs, slot) : null;
      const tot = new Float64Array(12), sh = new Float64Array(12);
      for (const t of times) {
        const s = sunVec(t.p, scene.aFaces);
        const cosI = slot.n[0] * s[0] + slot.n[1] * s[1] + slot.n[2] * s[2];
        if (cosI <= 0) continue;
        const w = t.dni * cosI;
        let k = 0;
        for (const P of pts) if (blocked(P, s, scene.prisms, front)) k++;
        tot[t.m] += w;
        sh[t.m] += (w * k) / pts.length;
      }
      let num = 0, den = 0;
      for (let m = 0; m < 12; m++) {
        const lossM = tot[m] > 0 ? (BEAM_SHARE[m] * sh[m]) / tot[m] : 0;
        num += MONTH_KWH[m] * lossM;
        den += MONTH_KWH[m];
      }
      res.push(num / den);
    }
    return res;
  }

  /* Panels that get any shade on 21 December between checkFrom and checkTo (clock time). */
  function winterCheck(scene, slots, panelsAll, S) {
    const occs = panelsAll.map(panelOcc);
    const times = [];
    for (let h = S.checkFrom; h <= S.checkTo + 1e-9; h += 0.25) {
      const p = SUN.at(scene.loc, YEAR, 12, 21, h);
      if (p.el > 1) times.push({ h, s: sunVec(p, scene.aFaces) });
    }
    return slots.map((slot) => {
      const pts = samples(slot, 3, 3);
      const front = frontPanels(occs, slot);
      let first = null, last = null;
      for (const t of times) {
        const s = t.s;
        if (slot.n[0] * s[0] + slot.n[1] * s[1] + slot.n[2] * s[2] <= 0) continue;
        let hit = false;
        for (const P of pts) if (blocked(P, s, scene.prisms, front)) { hit = true; break; }
        if (hit) { if (first == null) first = t.h; last = t.h; }
      }
      return first == null ? null : { from: first, to: last };
    });
  }

  /* Output of the chosen direction and tilt compared with the company's standard setup
     (15 degrees, facing south), which is what the units-per-kWp figure assumes. */
  const factorCache = {};
  function directionFactor(tiltDeg, phi, loc) {
    const key = [tiltDeg, Math.round(phi), loc.lat, loc.lon].join(',');
    if (factorCache[key]) return factorCache[key];
    const times = annualTimes(loc);
    const poa = (tilt, az) => {
      const n = [Math.sin(rad(tilt)) * Math.sin(rad(az)), Math.sin(rad(tilt)) * Math.cos(rad(az)), Math.cos(rad(tilt))];
      const beam = new Float64Array(12), horiz = new Float64Array(12);
      for (const t of times) {
        const p = t.p, ce = Math.cos(rad(p.el));
        const s = [ce * Math.sin(rad(p.az)), ce * Math.cos(rad(p.az)), Math.sin(rad(p.el))];
        const c = n[0] * s[0] + n[1] * s[1] + n[2] * s[2];
        beam[t.m] += t.dni * Math.max(0, c);
        horiz[t.m] += t.dni * s[2];
      }
      return (m) => BEAM_SHARE[m] * (beam[m] / horiz[m]) + (1 - BEAM_SHARE[m]) * (1 + Math.cos(rad(tilt))) / 2;
    };
    const cur = poa(tiltDeg, phi), ref = poa(15, 180);
    let num = 0, den = 0;
    for (let m = 0; m < 12; m++) { num += MONTH_KWH[m] * (cur(m) / ref(m)); den += MONTH_KWH[m]; }
    return (factorCache[key] = num / den);
  }

  /* Shadow outlines at one moment on every roof (main roof floor, upper floors, mumty roof), for drawing.
     Each roof only gets shadows from things that reach above it. */
  function roofShadows(scene, panelSlots, s) {
    const out = [];
    if (s[2] <= 0) return out;
    for (const surf of scene.surfaces) {
      const zS = surf.z;
      const k = (z) => { const d = (z - zS) / s[2]; return [-d * s[0], -d * s[1]]; };
      const fixed = [], panels = [];
      for (const pr of scene.prisms) {
        if (pr.z1 <= zS + 1e-6) continue;
        const d0 = k(Math.max(pr.z0, zS)), d1 = k(pr.z1);
        const pts = [];
        for (const p of pr.poly) {
          pts.push([p[0] + d0[0], p[1] + d0[1]]);
          pts.push([p[0] + d1[0], p[1] + d1[1]]);
        }
        fixed.push(G.hull(pts));
      }
      for (const sl of panelSlots) {
        if (Math.max(...sl.corners.map((c) => c[2])) <= zS + 1e-6) continue;
        const q = sl.corners.map((c) => { const d = k(Math.max(c[2], zS)); return [c[0] + d[0], c[1] + d[1]]; });
        panels.push(G.ccw(q));
      }
      out.push({ id: surf.id, fixed, panels });
    }
    return out;
  }

  /* Shaded cells on each panel at one moment, for drawing (nu x ns grid). */
  function panelShadeCells(scene, panelSlots, s, nu, ns) {
    const occs = panelSlots.map(panelOcc);
    return panelSlots.map((slot) => {
      const cells = [];
      const cosI = slot.n[0] * s[0] + slot.n[1] * s[1] + slot.n[2] * s[2];
      if (s[2] <= 0 || cosI <= 0) return { back: true, cells };
      const front = frontPanels(occs, slot);
      const pts = samples(slot, nu, ns);
      pts.forEach((P, idx) => { if (blocked(P, s, scene.prisms, front)) cells.push(idx); });
      return { back: false, cells };
    });
  }

  RP.shade = { sunVec, blocked, samples, yearlyLoss, winterCheck, directionFactor, roofShadows, panelShadeCells, panelOcc, MONTH_KWH, BEAM_SHARE, YEAR };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.shade;
})(typeof globalThis !== 'undefined' ? globalThis : this);
