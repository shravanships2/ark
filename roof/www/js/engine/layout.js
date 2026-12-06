/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Placing the panels by themselves. For the size asked (kW, a number of panels, or all that fit)
   the app tries every spot of every roof of our house where panels may go, along the walls or
   square to the south, and keeps the one with the most sun and no shade on 21 December 9 to 3.
   A size that does not fit as one table is split over two or more. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, PL = RP.plan, SO = RP.solar, SH = RP.shade, K = RP.kit;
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

  /* The panel columns of each set of a table, left to right: a table of joined sets ('2x3+2x3') is
     split where the purlins of two sets lap (or at the frame they share); any other table is one set. */
  function setsOf(g) {
    const all = [];
    for (let c = 0; c < g.cols; c++) all.push(c);
    const kg = g.kg;
    if (!kg || !kg.joined) return [all];
    const z = K.sizeOf(kg.kit, kg.key);
    const bays = z ? K.baysOf(z) : [];
    const cuts = [];
    bays.forEach((b, i) => {
      if (b.joint) cuts.push((kg.us[i] + kg.us[i + 1]) / 2);
      else if (i > 0 && b.at === 0 && !bays[i - 1].joint) cuts.push(kg.us[i]);
    });
    if (!cuts.length) return [all];
    const uOf = (c) => -g.Wu / 2 + c * (g.pw + g.gapU) + g.pw / 2;
    // a panel over a joint (5 wide panels on two 3 kW sets): the sets do not split the columns
    if (all.some((c) => cuts.some((x) => Math.abs(uOf(c) - x) < g.pw / 2))) return [all];
    const sets = cuts.map(() => []).concat([[]]);
    for (const c of all) {
      let k = 0;
      while (k < cuts.length && uOf(c) >= cuts[k]) k++;
      sets[k].push(c);
    }
    return sets.filter((x) => x.length);
  }

  /* The empty places of a table that has more places than panels. how (Settings):
     'front' (default) the middle of each set, front (low) row first (Bharat, 6 Dec);
     'back'  the middle of each set, back (high) row first;
     'end'   whole columns from the end with less sun, so the panels that stay are together.
     With 'front' and 'back' a place in shade on the check day (21 December) stays empty first,
     since a panel there loses units, and the sets of a joined table take turns. Returns the slot
     numbers, i = row * cols + column, row 0 the front row. */
  function emptyPlaces(g, extra, sunOf, shadeOf, how) {
    const R = g.rows, C = g.cols;
    if (how === 'end') {
      const col = (c) => { const ids = []; for (let r = 0; r < R; r++) ids.push(r * C + c); return ids; };
      const pickFrom = (ids, n) => ids.slice().sort((a, b) => sunOf(a) - sunOf(b) || b - a).slice(0, n);
      const sum = (ids) => ids.reduce((a, i) => a + sunOf(i), 0);
      let lo = 0, hi = C - 1, todo = extra, skip = [];
      while (todo > 0 && lo <= hi) {
        const n = Math.min(R, todo), left = pickFrom(col(lo), n), right = pickFrom(col(hi), n);
        const takeLeft = lo === hi || sum(left) < sum(right);
        skip = skip.concat(takeLeft ? left : right);
        if (n === R) { if (takeLeft) lo++; else hi--; }
        todo -= n;
      }
      return skip.sort((a, b) => a - b);
    }
    const sets = setsOf(g);
    const order = sets.map((cols) => {
      const mid = (cols[0] + cols[cols.length - 1]) / 2, ids = [];
      for (const c of cols) for (let r = 0; r < R; r++) ids.push({ i: r * C + c, d: Math.abs(c - mid), row: how === 'back' ? R - 1 - r : r });
      ids.sort((a, b) => shadeOf(b.i) - shadeOf(a.i) || a.d - b.d || a.row - b.row || sunOf(a.i) - sunOf(b.i) || a.i - b.i);
      return ids.map((x) => x.i);
    });
    const took = sets.map(() => 0), skip = [];
    for (let n = 0; n < extra; n++) {
      // a place in shade first, then the set with the fewest empty places, then the one with less sun
      let k = -1;
      for (let s = 0; s < sets.length; s++) {
        if (took[s] >= order[s].length) continue;
        if (k < 0) { k = s; continue; }
        const a = order[s][took[s]], b = order[k][took[k]];
        const better = shadeOf(a) !== shadeOf(b) ? shadeOf(a) > shadeOf(b) : took[s] !== took[k] ? took[s] < took[k] : sunOf(a) < sunOf(b);
        if (better) k = s;
      }
      if (k < 0) break;
      skip.push(order[k][took[k]++]);
    }
    return skip.sort((a, b) => a - b);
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
    if (st.kind === 'prefab') return placeKit(plan, S, W, surfs, want, maps, { pause, cancelled, st, theirs });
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

  /* The prefabricated kit: its tables come in fixed sizes. For a number of panels every mix of
     sizes is tried, fewest spare places first, then fewest tables, each table at its sunniest
     place; the first mix that fits whole is kept. "All that fit": the biggest table that fits, again
     and again. Glass is never put past the outside of the house by the app itself. */
  async function placeKit(plan, S, W, surfs, want, maps, ctx) {
    const so = plan.solar, kit = so.kit || K.KIT, sizes = SO.sizesOf(plan).slice().reverse();   // biggest first
    if (!sizes.length) return { placed: 0, want, why: 'This panel does not fit the kit. Choose another panel or structure.' };
    const cap = (k) => K.slots(kit, k, so.W);
    const memo = new Map();
    const one = async (size, count, placed, pull) => {
      const key = size + ':' + count + ':' + (pull || '') + '|' + sig(placed);
      if (!memo.has(key)) memo.set(key, await search(plan, S, W, surfs, { size }, count, placed, maps, Object.assign({}, ctx, { pull })));
      return memo.get(key);
    };
    // a table alone goes to the middle of the best place; several are packed towards one side or
    // corner so that the next one finds room: each way is tried until all of them fit
    const PULLS = [null, [0, 0.5], [1, 0.5], [0.5, 0], [0.5, 1], [0, 0], [1, 0], [0, 1], [1, 1]];
    const keep = (list) => { for (const b of list) plan.tables.push(b.t); return list.reduce((a, b) => a + b.count, 0); };
    if (want === Infinity) {
      const placed = [], got = [];
      for (let round = 0; round < 8; round++) {
        let b = null;
        for (const k of sizes) { b = await one(k, cap(k), placed); if (ctx.cancelled()) return null; if (b) break; }
        if (!b) break;
        got.push(b); placed.push(b.g);
      }
      const n = keep(got);
      return { placed: n, want, why: n ? '' : 'No kit table fits on this roof.' };
    }
    let best = null;
    // the sets picked by hand (Solar, Sets) are tried first; the app's own choice follows if they do not fit
    // the app's own choice: the sets that add up to the system joined into one table, then as separate tables, then the rest
    const auto = K.options(kit, so.structure.set, so.W, want, so.target && so.target.kw, 6).slice(0, 8);
    const pick = Array.isArray(so.sets) && so.sets.length && so.sets.every((k) => K.sizeOf(kit, k) && K.partsOf(k).every((x) => sizes.includes(x))) ? so.sets.slice().sort((a, b) => cap(b) - cap(a)) : null;
    const picked = pick && pick.reduce((a, k) => a + cap(k), 0) >= want ? { sizes: pick, slots: pick.reduce((a, k) => a + cap(k), 0), spare: pick.reduce((a, k) => a + cap(k), 0) - want, picked: true } : null;
    for (const mix of (picked ? [picked] : []).concat(auto)) {
      for (const pull of mix.sizes.length > 1 ? PULLS : PULLS.slice(0, 1)) {
        const placed = [], got = [];
        for (let i = 0; i < mix.sizes.length; i++) {
          const k = mix.sizes[i], last = i === mix.sizes.length - 1;
          const b = await one(k, cap(k) - (last ? mix.spare : 0), placed, pull);
          if (ctx.cancelled()) return null;
          if (!b) break;
          got.push(b); placed.push(b.g);
        }
        const n = got.reduce((a, b) => a + b.count, 0);
        if (got.length === mix.sizes.length) { best = { got, n, whole: true, note: picked && !mix.picked ? 'The chosen sets do not fit on this roof. Another combination was used.' : '' }; break; }
        if (n && (!best || n > best.n)) best = { got, n };
        if (!got.length) break;          // not even the first table: no other way of packing helps
      }
      if (best && best.whole) break;
    }
    if (!best) {
      // not even one table of a mix fits: the biggest single table that does
      for (const k of sizes) { const b = await one(k, Math.min(cap(k), want), []); if (ctx.cancelled()) return null; if (b) { best = { got: [b], n: b.count }; break; } }
    }
    if (!best) return { placed: 0, want, why: 'No kit table fits on this roof. See Fit check.' };
    const n = keep(best.got);
    return { placed: n, want, why: n < want ? 'Only ' + n + ' of ' + want + ' panels fit with the kit tables.' : best.note || '' };
  }

  const sig = (placed) => placed.map((g) => (g.size || g.rows + 'x' + g.cols) + '@' + g.t.on + ',' + g.t.cx + ',' + g.t.cy + ',' + g.t.az).join(';');

  async function bestTable(plan, S, W, surfs, n, placed, maps, ctx) {
    const st = ctx.st;
    const rowsFirst = Math.max(1, Math.min(3, st.rows || 2));
    const rowsList = [];
    for (let r = rowsFirst; r >= 1; r--) rowsList.push(r);
    // 1. the whole size as one table, with the rows asked or fewer
    if (n !== Infinity) {
      for (const R of rowsList) {
        const C = Math.ceil(n / R);
        const b = await search(plan, S, W, surfs, { rows: R, cols: C }, n, placed, maps, ctx);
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
        const b = await search(plan, S, W, surfs, { rows: R, cols: mid }, Math.min(n, R * mid), placed, maps, Object.assign({ any: true }, ctx));
        if (ctx.cancelled()) return null;
        if (b) { found = mid; lo = mid + 1; } else hi = mid - 1;
      }
      if (found) {
        const b = await search(plan, S, W, surfs, { rows: R, cols: found }, Math.min(n, R * found), placed, maps, ctx);
        if (b && (!best || b.count > best.count)) best = b;
        if (best && best.count >= R * 2) break;
      }
    }
    return best;
  }

  /* the best place for one table (spec: { rows, cols }, or { size } of the kit) holding `count`
     panels, on any roof */
  async function search(plan, S, W, surfs, spec, count, placed, maps, ctx) {
    let best = null, R = spec.rows, C = spec.cols;
    for (const surf of surfs) {
      for (const az of directions(plan, surf, W)) {
        const t0 = SO.makeTable(plan, surf.id, surf.c, az, spec.rows, spec.cols, spec.size);
        const g0 = SO.shape(plan, t0, W), kg = g0.kg;
        R = g0.rows; C = g0.cols;
        if (kg && kg.bad) continue;
        const gapW = plan.solar.wallGap != null ? plan.solar.wallGap : S.wallGap;
        // a cut table keeps the wall gap all round; a kit table may come near a low wall, so its
        // blocks only have to stand inside the walls and the check decides the rest
        const usable = kg ? surf.inner : G.inset(surf.inner, gapW);
        if (!usable) continue;
        // the spots the middle of the table may take, on a grid along the table's own axes
        const loc = usable.map((q) => g0.local(q));
        const bb = G.bbox(loc);
        const hu = kg ? kg.blocksU / 2 : g0.Wu / 2, hv = kg ? kg.blocksV / 2 : g0.Dv / 2;
        if (kg) { const mid = (kg.vF + kg.vB) / 2; bb[1] -= mid; bb[3] -= mid; }
        if (bb[2] - bb[0] < 2 * hu - 1 || bb[3] - bb[1] < 2 * hv - 1) continue;
        const span = Math.max(bb[2] - bb[0], bb[3] - bb[1]);
        // a kit table often has one small pocket to stand in: a finer grid finds it
        const step = kg ? (span > 20000 ? 100 : 50) : span > 20000 ? 250 : span > 10000 ? 150 : 100;
        // the sun on this roof, once per roof and direction
        let map = null;
        if (!ctx.any) {
          const key = surf.id + ':' + Math.round(az) + ':' + sig(placed);
          map = maps.get(key);
          if (!map) {
            const tilt = g0.tilt, a = g0.a;
            const normal = [Math.sin(tilt) * Math.sin(a), -Math.sin(tilt) * Math.cos(a), Math.cos(tilt)];
            const area = surf.area;
            map = await SH.roofMap(W, ctx.theirs.concat(placed), surf, { S, normal, zLo: g0.base + g0.front0, zHi: g0.base + g0.back0, step: Math.max(250, Math.round(Math.sqrt(area / 1600))), pause: ctx.pause, cancelled: ctx.cancelled });
            if (!map) return null;
            maps.set(key, map);
          }
        }
        // where a table is drawn to when places are equally sunny: the middle of the roof, or a side of it
        const centre = ctx.pull ? [bb[0] + hu + (bb[2] - bb[0] - 2 * hu) * ctx.pull[0], bb[1] + hv + (bb[3] - bb[1] - 2 * hv) * ctx.pull[1]] : g0.local(surf.c);
        let tick = Date.now();
        for (let sv = bb[1] + hv; sv <= bb[3] - hv + 0.5; sv += step) {
          for (let su = bb[0] + hu; su <= bb[2] - hu + 0.5; su += step) {
            const xy = g0.at(su, sv);
            const t = Object.assign({}, t0, { cx: Math.round(xy[0]), cy: Math.round(xy[1]) });
            const g = SO.shape(plan, t, W);
            let inside = true;
            if (kg) { for (const sx of [kg.us[0], kg.us[kg.us.length - 1]]) for (const vx of [kg.vF, kg.vB]) { const q = g.at(sx, vx); if (!G.inPoly(usable, q[0], q[1])) inside = false; } }
            else for (const q of g.foot) if (!G.inPoly(usable, q[0], q[1])) { inside = false; break; }
            if (!inside) continue;
            const fit = SO.fits(plan, g, W, S, placed);
            if (!fit.ok || (fit.out && fit.out.length)) continue;
            if (ctx.any) return { t, g, count, score: 0 };
            // how good: the sun on the panels, no shade on the check day, not lifted, near the middle
            const ps = SO.panels(g, fit.dz);
            const vals = ps.map((p) => map.look(p.mid[0], p.mid[1], p.mid[2] - fit.dz));
            let score = 0;
            for (const v of vals) score += v.sun - (v.dec ? 0.6 : 0);
            score -= (fit.dz / 1000) * 0.03 * vals.length;
            if (fit.walls) score -= 0.05 * fit.walls.length;      // glass over a wall only when the roof leaves no other place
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
      // a table with more places than panels: which places stay empty, as Settings say
      const extra = R * C - count;
      if (extra > 0) {
        const sunOf = (i) => (best.vals[i] ? best.vals[i].sun - (best.vals[i].dec ? 1 : 0) : 0);
        const shadeOf = (i) => (best.vals[i] && best.vals[i].dec ? 1 : 0);
        best.t.skip = emptyPlaces(best.g, extra, sunOf, shadeOf, S.emptyAt);
      }
      best.g = SO.shape(plan, best.t, W);
      best.g.fit = SO.fits(plan, best.g, W, S, placed);
      best.count = R * C - (best.t.skip || []).length;
    }
    if (best) { best.g.dz = (best.g.fit && best.g.fit.dz) || 0; best.g.panels = SO.panels(best.g, best.g.dz); }
    return best;
  }

  /* What fits here: one table size of the kit on one roof, facing one way, beside the tables already
     there. Every place of its middle on a 50 mm grid is checked on the steel. Returns { ok, at (the
     middle of the biggest pocket), playU, playV (how far it can still move, along the rows and
     front to back), out (mm of glass outside the house when it fits no other way) } or
     { ok: false, why } with the one reason and its mm. */
  function fitsHere(plan, S, W, surf, size, az, others) {
    const mm = (v) => Math.round(v).toLocaleString('en-IN');
    const t0 = Object.assign(SO.makeTable(plan, surf.id, surf.c, az, null, null, size), { id: '_probe' });
    const g0 = SO.shape(plan, t0, W), kg = g0.kg;
    if (!kg) return { ok: false, why: 'not a table of the kit' };
    if (kg.bad) return { ok: false, why: kg.bad };
    const bb = G.bbox(surf.inner.map((q) => g0.local(q)));
    const hu = kg.blocksU / 2, hv = kg.blocksV / 2, mid = (kg.vF + kg.vB) / 2;
    if (bb[2] - bb[0] < 2 * hu) return { ok: false, why: 'civil blocks need ' + mm(2 * hu) + ' across, roof has ' + mm(bb[2] - bb[0]) };
    if (bb[3] - bb[1] < 2 * hv) return { ok: false, why: 'civil blocks need ' + mm(2 * hv) + ' front to back, roof has ' + mm(bb[3] - bb[1]) };
    const step = 50, u0 = bb[0] + hu, v0 = bb[1] - mid + hv;
    const nu = Math.floor((bb[2] - hu - u0) / step) + 1, nv = Math.floor((bb[3] - mid - hv - v0) / step) + 1;
    const cell = new Int8Array(nu * nv), outMm = new Float32Array(nu * nv);
    let near = null, any = 0;
    for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) {
      const xy = g0.at(u0 + i * step, v0 + j * step);
      const g = SO.shape(plan, Object.assign({}, t0, { cx: Math.round(xy[0]), cy: Math.round(xy[1]) }), W);
      const fit = SO.fits(plan, g, W, S, others);
      if (fit.ok) { const o = fit.out && fit.out.length ? fit.out[0].mm : 0; cell[j * nu + i] = o ? 2 : 1; outMm[j * nu + i] = o; any |= o ? 2 : 1; }
      else if (!near || (fit.mm > 0 && (near.mm <= 0 || fit.mm < near.mm))) near = { why: fit.why, mm: fit.mm };
    }
    if (!any) return { ok: false, why: near ? near.why.charAt(0).toLowerCase() + near.why.slice(1) : 'no space for the civil blocks' };
    const want = any & 1 ? 1 : 2;       // places with all the glass inside the house first
    const seen = new Uint8Array(nu * nv);
    let best = null;
    for (let s0 = 0; s0 < nu * nv; s0++) {
      if (cell[s0] !== want || seen[s0]) continue;
      const q = [s0], c = { n: 0, i0: nu, i1: -1, j0: nv, j1: -1, si: 0, sj: 0, cells: [] };
      seen[s0] = 1;
      while (q.length) {
        const k = q.pop(), i = k % nu, j = (k - i) / nu;
        c.n++; c.si += i; c.sj += j; c.cells.push(k);
        c.i0 = Math.min(c.i0, i); c.i1 = Math.max(c.i1, i); c.j0 = Math.min(c.j0, j); c.j1 = Math.max(c.j1, j);
        for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= nu || b >= nv) continue; const m = b * nu + a; if (cell[m] === want && !seen[m]) { seen[m] = 1; q.push(m); } }
      }
      if (!best || c.n > best.n) best = c;
    }
    // the place nearest the middle of the pocket
    const ci = best.si / best.n, cj = best.sj / best.n;
    let at = null, d = Infinity, out = 0;
    for (const k of best.cells) { const i = k % nu, j = (k - i) / nu, dd = (i - ci) ** 2 + (j - cj) ** 2; if (dd < d) { d = dd; at = g0.at(u0 + i * step, v0 + j * step); out = outMm[k]; } }
    return { ok: true, at: [Math.round(at[0]), Math.round(at[1])], playU: (best.i1 - best.i0) * step, playV: (best.j1 - best.j0) * step, out: Math.round(out), pockets: best.n };
  }

  RP.layout = { place, directions, roofs, fitsHere, setsOf, emptyPlaces };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.layout;
})(typeof globalThis !== 'undefined' ? globalThis : this);
