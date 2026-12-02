/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Placing the panels by themselves. For the size asked (kW, a number of panels, or all that fit)
   the app tries every spot of every roof of our house where panels may go, along the walls or
   square to the south, and keeps the one with the most sun and no shade on 21 December 9 to 3.
   A size that does not fit as one table is split over two or more. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, PL = RP.plan, SO = RP.solar, SH = RP.shade;
  const rad = (d) => (d * Math.PI) / 180;

  /* the ways a table may run on a roof: along its walls, the one facing nearest the south (and a
     second when a roof is not square), or square to the south */
  function directions(plan, surf, W) {
    if (plan.solar.facing === 'south') return [G.norm360(W.faces - 180)];
    const cand = new Map();
    for (let i = 0; i < surf.inner.length; i++) {
      const e = G.edge(surf.inner, i);
      if (e.len < 1200) continue;
      const a = G.angDeg(e.d);
      for (let k = 0; k < 4; k++) {
        const az = G.norm360(a + 90 * k), off = Math.abs(G.norm180(G.norm360(W.faces - az) - 180));
        const key = Math.round(az) % 360;
        if (!cand.has(key) || cand.get(key).len < e.len) cand.set(key, { az, off, len: e.len });
      }
    }
    const list = [...cand.values()].sort((a, b) => a.off - b.off || b.len - a.len);
    if (!list.length) return [G.norm360(W.faces - 180)];
    return list.filter((x) => x.off <= list[0].off + 10).slice(0, 2).map((x) => x.az);
  }

  /* the roofs of our house where panels may go */
  function roofs(W) {
    return W.ours.filter((w) => w.shape === 'prism' && (w.b.solar != null ? w.b.solar : w.k.solar) && w.area > 3e6);
  }

  async function place(plan, S, opts) {
    const o = opts || {};
    const pause = o.pause || null, cancelled = o.cancelled || (() => false);
    plan.tables = plan.tables.filter((t) => t.ours === false);
    plan.solar.mode = 'auto';
    const want = SO.panelsWanted(plan);
    const W = PL.world(plan, S);
    const surfs = roofs(W);
    if (!surfs.length) return { placed: 0, want, why: 'No roof of the house takes panels. Pick a roof and turn on Panels on it.' };
    const st = plan.solar.structure;
    const theirs = SO.build(plan, W, S).filter((g) => !g.ours);
    const maps = new Map();
    const placed = [];
    let left = want, got = 0;
    for (let round = 0; round < 6 && left > 0; round++) {
      const best = await bestTable(plan, S, W, surfs, left, placed, maps, { pause, cancelled, st, theirs });
      if (cancelled()) return null;
      if (!best) break;
      plan.tables.push(best.t);
      placed.push(best.g);
      left -= best.count; got += best.count;
      if (want === Infinity && best.count <= 1) break;
    }
    return { placed: got, want, why: got < want && want !== Infinity ? (got ? 'Only ' + got + ' of ' + want + ' panels fit.' : 'The panels do not fit on the roof.') : '' };
  }

  async function bestTable(plan, S, W, surfs, n, placed, maps, ctx) {
    const st = ctx.st;
    const rowsFirst = Math.max(1, Math.min(3, st.rows || 2));
    const rowsList = [];
    for (let r = rowsFirst; r >= 1; r--) rowsList.push(r);
    // 1. the whole size as one table, with the rows asked or fewer
    if (n !== Infinity) {
      for (const R of rowsList) {
        const C = Math.ceil(n / R);
        const b = await search(plan, S, W, surfs, R, C, n, placed, maps, ctx);
        if (b) return b;
        if (ctx.cancelled()) return null;
      }
    }
    // 2. the biggest table that fits, for a split or for "all that fit"
    let best = null;
    for (const R of rowsList.slice(0, 1).concat(rowsList.slice(1))) {
      let lo = 1, hi = n === Infinity ? 40 : Math.ceil(n / R) - 1, found = null;
      if (hi < 1) continue;
      while (lo <= hi) {
        const mid = Math.floor((lo + hi) / 2);
        const b = await search(plan, S, W, surfs, R, mid, Math.min(n, R * mid), placed, maps, Object.assign({ any: true }, ctx));
        if (ctx.cancelled()) return null;
        if (b) { found = mid; lo = mid + 1; } else hi = mid - 1;
      }
      if (found) {
        const b = await search(plan, S, W, surfs, R, found, Math.min(n, R * found), placed, maps, ctx);
        if (b && (!best || b.count > best.count)) best = b;
        if (best && best.count >= R * 2) break;
      }
    }
    return best;
  }

  /* the best place for one table of R rows and C columns holding `count` panels, on any roof */
  async function search(plan, S, W, surfs, R, C, count, placed, maps, ctx) {
    let best = null;
    for (const surf of surfs) {
      for (const az of directions(plan, surf, W)) {
        const t0 = SO.makeTable(plan, surf.id, surf.c, az, R, C);
        const g0 = SO.shape(plan, t0, W);
        const gapW = plan.solar.wallGap != null ? plan.solar.wallGap : S.wallGap;
        const usable = G.inset(surf.inner, gapW);
        if (!usable) continue;
        // the spots the middle of the table may take, on a grid along the table's own axes
        const loc = usable.map((q) => g0.local(q));
        const bb = G.bbox(loc);
        const hu = g0.Wu / 2, hv = g0.Dv / 2;
        if (bb[2] - bb[0] < g0.Wu - 1 || bb[3] - bb[1] < g0.Dv - 1) continue;
        const span = Math.max(bb[2] - bb[0], bb[3] - bb[1]);
        const step = span > 20000 ? 250 : span > 10000 ? 150 : 100;
        // the sun on this roof, once per roof and direction
        let map = null;
        if (!ctx.any) {
          const key = surf.id + ':' + Math.round(az) + ':' + placed.length;
          map = maps.get(key);
          if (!map) {
            const tilt = g0.tilt, a = g0.a;
            const normal = [Math.sin(tilt) * Math.sin(a), -Math.sin(tilt) * Math.cos(a), Math.cos(tilt)];
            const area = surf.area;
            map = await SH.roofMap(W, ctx.theirs.concat(placed), surf, { S, normal, zLo: g0.base + (t0.front || 0), zHi: g0.base + (t0.back || 0), step: Math.max(250, Math.round(Math.sqrt(area / 1600))), pause: ctx.pause, cancelled: ctx.cancelled });
            if (!map) return null;
            maps.set(key, map);
          }
        }
        const centre = g0.local(surf.c);
        let tick = Date.now();
        for (let sv = bb[1] + hv; sv <= bb[3] - hv + 0.5; sv += step) {
          for (let su = bb[0] + hu; su <= bb[2] - hu + 0.5; su += step) {
            const xy = g0.at(su, sv);
            const t = Object.assign({}, t0, { cx: Math.round(xy[0]), cy: Math.round(xy[1]) });
            const g = SO.shape(plan, t, W);
            let inside = true;
            for (const q of g.foot) if (!G.inPoly(usable, q[0], q[1])) { inside = false; break; }
            if (!inside) continue;
            const fit = SO.check(plan, g, W, S, placed);
            if (!fit.ok) continue;
            if (ctx.any) return { t, g, count, score: 0 };
            // how good: the sun on the panels, no shade on the check day, not lifted, near the middle
            const ps = SO.panels(g, fit.dz);
            const vals = ps.map((p) => map.look(p.mid[0], p.mid[1], p.mid[2] - fit.dz));
            let score = 0;
            for (const v of vals) score += v.sun - (v.dec ? 0.6 : 0);
            score -= (fit.dz / 1000) * 0.03 * vals.length;
            score -= Math.hypot(su - centre[0], sv - centre[1]) / 1e6;
            if (!best || score > best.score) {
              g.fit = fit; g.dz = fit.dz;
              best = { t, g, count, score, vals };
            }
          }
          if (ctx.pause && Date.now() - tick > 40) { await ctx.pause(); tick = Date.now(); if (ctx.cancelled()) return null; }
        }
      }
    }
    if (best && !ctx.any) {
      // a table with more spots than panels: the spare ones at the end with less sun stay empty
      const extra = R * C - count;
      if (extra > 0) {
        const col = (c) => { const ids = []; for (let r = 0; r < R; r++) ids.push(r * C + c); return ids; };
        const sunOf = (i) => (best.vals[i] ? best.vals[i].sun - (best.vals[i].dec ? 1 : 0) : 0);
        const pickFrom = (ids) => ids.slice().sort((a, b) => sunOf(a) - sunOf(b) || b - a).slice(0, extra);
        const left = pickFrom(col(0)), right = pickFrom(col(C - 1));
        const sum = (ids) => ids.reduce((a, i) => a + sunOf(i), 0);
        best.t.skip = sum(left) < sum(right) ? left : right;
      }
      best.g = SO.shape(plan, best.t, W);
      best.g.fit = SO.check(plan, best.g, W, S, placed);
      best.count = R * C - (best.t.skip || []).length;
    }
    if (best) { best.g.dz = (best.g.fit && best.g.fit.dz) || 0; best.g.panels = SO.panels(best.g, best.g.dz); }
    return best;
  }

  RP.layout = { place, directions, roofs };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.layout;
})(typeof globalThis !== 'undefined' ? globalThis : this);
