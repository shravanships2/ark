/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Puts it together: scene -> spot scores -> chosen panels -> results and checks. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const M = RP.model, SH = RP.shade, SUN = RP.sun;

  /* Spots clear on 21 Dec first, then least yearly shade, then front rows, bigger structures,
     and the middle of each row, so the chosen panels sit together in neat tables. */
  function autoSelect(scene, scores, need, S, winter) {
    const key = (s) => s.surf + '|' + s.row + '.' + s.seg;
    const segSize = {};
    for (const s of scene.slots) segSize[key(s)] = (segSize[key(s)] || 0) + 1;
    const surfOrder = {};
    scene.surfaces.forEach((s, i) => (surfOrder[s.id] = i));
    const idx = scene.slots.map((s, i) => i);
    if (!need) return new Set(idx.filter((i) => scores[i] <= S.maxSpotShade).map((i) => scene.slots[i].id));
    const sl = scene.slots;
    const w = (i) => (winter && winter[i] ? 1 : 0);
    // spots over a room the structure continues over (the mumty) need a raised structure:
    // use them only when the open roof cannot take the panels
    const joinedBy = {};
    for (const s of scene.surfaces) if (s.joined && s.joined.length) joinedBy[s.id] = s.joined;
    const over = sl.map((s) => ((joinedBy[s.surf] || []).some((R) => overlaps(s.foot, R.reach || R.poly)) ? 1 : 0));
    idx.sort(
      (i, j) =>
        w(i) - w(j) ||
        Math.floor(scores[i] * 100) - Math.floor(scores[j] * 100) ||
        over[i] - over[j] ||
        surfOrder[sl[i].surf] - surfOrder[sl[j].surf] ||
        sl[i].row - sl[j].row ||
        segSize[key(sl[j])] - segSize[key(sl[i])] ||
        sl[i].seg - sl[j].seg ||
        sl[i].centerRank - sl[j].centerRank ||
        sl[i].col - sl[j].col ||
        sl[i].k - sl[j].k
    );
    const pick = idx.slice(0, need);
    // a system of a given size goes up as one neat block when one structure can take it, as long
    // as that costs no shade on 21 Dec and hardly any over the year (1% a panel at most)
    const blk = bestBlock(scene, scores, need, w, over, surfOrder);
    if (blk) {
      const bi = sl.map((s, i) => i).filter((i) => blk.has(sl[i].id));
      const wc = (list) => list.reduce((n, i) => n + w(i), 0), loss = (list) => list.reduce((n, i) => n + scores[i], 0) / Math.max(1, list.length);
      if (wc(bi) <= wc(pick) && loss(bi) <= loss(pick) + 0.01) return blk;
    }
    return new Set(pick.map((i) => scene.slots[i].id));
  }

  /* A system of a given size is one neat block where it can be: the fewest columns of one
     structure that hold the panels, side by side (a column = the panels stacked on it, two on a
     two-row structure). Chosen by shade (none on 21 Dec first, then the least over the year),
     then spots that need no raised structure, then the roof, the front row and the middle of the
     row. When the columns are not all full, the gap is at one end column, the upper spot first.
     Null when no single structure can take all the panels (the spot-by-spot pick is used then). */
  function bestBlock(scene, scores, need, w, over, surfOrder) {
    const sl = scene.slots;
    const tables = new Map(), segs = new Map();
    sl.forEach((s, i) => {
      let t = tables.get(s.table);
      if (!t) tables.set(s.table, (t = { surf: s.surf, row: s.row, seg: s.surf + '|' + s.row + '.' + s.seg, cols: new Map() }));
      if (!t.cols.has(s.col)) t.cols.set(s.col, []);
      t.cols.get(s.col).push(i);
      const g = segs.get(t.seg) || [Infinity, -Infinity];
      segs.set(t.seg, [Math.min(g[0], s.col), Math.max(g[1], s.col)]);
    });
    const less = (a, b) => { for (let k = 0; k < a.length; k++) if (a[k] !== b[k]) return a[k] < b[k]; return false; };
    let best = null;
    for (const t of tables.values()) {
      const cols = [...t.cols.keys()].sort((a, b) => a - b);
      const high = Math.max(...[...t.cols.values()].map((c) => c.length));
      const m = Math.ceil(need / high);
      if (cols.length < m) continue;
      const g = segs.get(t.seg), mid = (g[0] + g[1]) / 2;
      for (let a = 0; a + m <= cols.length; a++) {
        const win = cols.slice(a, a + m);
        const ids = win.flatMap((c) => t.cols.get(c));
        const drop = ids.length - need;
        if (drop < 0) continue; // a column short of spots: this window cannot take the system
        for (const end of drop > 0 ? [win[0], win[m - 1]] : [null]) {
          let chosen = ids;
          if (drop > 0) {
            const worst = t.cols.get(end).slice().sort((i, j) => w(j) - w(i) || scores[j] - scores[i] || sl[j].k - sl[i].k);
            const gone = new Set(worst.slice(0, drop));
            chosen = ids.filter((i) => !gone.has(i));
          }
          const cost = [
            chosen.reduce((n, i) => n + w(i), 0),
            Math.round(chosen.reduce((n, i) => n + scores[i], 0) * 100),
            chosen.reduce((n, i) => n + over[i], 0),
            surfOrder[t.surf],
            t.row,
            Math.abs((win[0] + win[m - 1]) / 2 - mid),
            a,
          ];
          if (!best || less(cost, best.cost)) best = { cost, chosen };
        }
      }
    }
    return best ? new Set(best.chosen.map((i) => sl[i].id)) : null;
  }

  /* Do two convex outlines (a panel's footprint and a room) overlap by more than a sliver? */
  function overlaps(a, b) {
    const G = RP.geom;
    let c = a.slice();
    const pb = G.ccw(b);
    for (let i = 0; i < pb.length && c.length; i++) {
      const P = pb[i], n = G.edgeNormal(P, pb[(i + 1) % pb.length]);
      c = G.clipHalf(c, n[0], n[1], n[0] * P[0] + n[1] * P[1]);
    }
    return c.length >= 3 && Math.abs(G.area(c)) > 0.05;
  }
  /* Copy of a panel spot moved down by dz (a structure that does not need raising after all). */
  function lowered(s, dz) {
    const corners = s.corners.map((c) => [c[0], c[1], c[2] - dz]);
    return Object.assign({}, s, { corners, o: corners[0] });
  }

  const fmtH = (h) => {
    const total = Math.round(h * 60); // whole minutes, so 10.9999 is 11 am and never "10:60"
    const hh = Math.floor(total / 60), mm = total - hh * 60;
    const ap = hh >= 12 ? 'pm' : 'am';
    const h12 = ((hh + 11) % 12) + 1;
    return h12 + (mm ? ':' + String(mm).padStart(2, '0') : '') + ' ' + ap;
  };

  /* The day the PDF pictures and the video show, from Settings: 21 December unless changed
     ('today' = the day the file is made). The shade-free check itself always uses 21 December. */
  function sunDay(settings) {
    const key = (settings && settings.sunDay) || '12-21';
    let m = 12, d = 21;
    if (key === 'today') { const t = new Date(); m = t.getMonth() + 1; d = t.getDate(); }
    else {
      const p = String(key).split('-').map(Number);
      if (p.length === 2 && p[0] >= 1 && p[0] <= 12 && p[1] >= 1 && p[1] <= 31) { m = p[0]; d = p[1]; }
    }
    const dt = new Date(2026, m - 1, d);
    return {
      month: m, day: d, key: key === 'today' ? 'today' : m + '-' + d, winter: m === 12 && d === 21,
      short: dt.toLocaleDateString('en-IN', { day: 'numeric', month: 'short' }),
      long: dt.toLocaleDateString('en-IN', { day: 'numeric', month: 'long' }),
    };
  }

  /* The system size: a number of panels typed in step 5, or the kW worked out to whole panels. */
  function needOf(P, watt) {
    if (P.targetPanels > 0) return Math.round(P.targetPanels);
    return P.targetKw > 0 ? Math.ceil((P.targetKw * 1000) / (watt || P.watt || 580) - 1e-9) : null;
  }
  const targetText = (P) => (P.targetPanels > 0 ? Math.round(P.targetPanels) + ' panels' : P.targetKw > 0 ? P.targetKw + ' kW' : '');

  function geometryKey(plan, S) {
    const P = Object.assign({}, plan.panels, { targetKw: null, targetPanels: null });
    const obs = plan.obstacles.map((o) => Object.assign({}, o, { typical: undefined }));
    const shift = plan.layout && plan.layout.shift && Object.keys(plan.layout.shift).length ? plan.layout.shift : null;
    return JSON.stringify([plan.roof, obs, plan.around, P, plan.site.lat, plan.site.lon, S.floorHeight, S.neighbourParapet, S.checkFrom, S.checkTo, S.tz, S.walkGap, shift]);
  }

  function evaluate(plan, S, cache) {
    cache = cache || {};
    const scene = M.build(plan, S);
    const res = { scene, issues: scene.issues.slice(), selected: [], perPanel: {}, need: null, bySurface: {} };
    const P = plan.panels;
    const watt = P.watt || 580;
    res.watt = watt;
    res.need = needOf(P, watt);
    res.targetText = targetText(P);
    // two or three rows on one structure need a deep free strip: when they fit nothing or too few,
    // say how many panels single rows would fit (a geometry pass only, no shade work)
    res.singleFits = null;
    if (scene.ok && !scene.noBearing && (scene.high || 1) > 1 && (!scene.slots.length || (res.need && res.need > scene.slots.length))) {
      const one = M.build(Object.assign({}, plan, { panels: Object.assign({}, P, { high: 1 }) }), S);
      if (one.ok && one.slots.length > scene.slots.length) res.singleFits = one.slots.length;
    }
    const singleTip = () => (res.singleFits ? ' With single rows ' + res.singleFits + ' panels fit: step 5 › Rows on one structure › Single.' : '');
    if (!scene.slots.length && res.singleFits) for (const i of res.issues) if (/^No panel fits/.test(i.text)) i.text = 'No panel fits with ' + (scene.high === 2 ? 'two' : scene.high) + ' rows on one structure.' + singleTip();
    if (!scene.ok || scene.noBearing || !scene.slots.length) return res;

    const key = geometryKey(plan, S);
    if (cache.key !== key) {
      cache.key = key;
      cache.scores = SH.yearlyLoss(scene, scene.slots, { nu: 3, ns: 2 });
      cache.winter = SH.winterCheck(scene, scene.slots, [], S);
    }
    const scores = cache.scores;
    res.scores = scores;

    let ids;
    if (plan.layout.mode === 'manual') {
      if (plan.layout.sig === scene.sig) ids = new Set(plan.layout.selected);
      else {
        res.layoutReset = true;
        res.issues.push({ level: 'info', text: 'Measurements changed, so the panel layout was redone automatically.' });
      }
    }
    if (!ids) ids = autoSelect(scene, scores, res.need, S, cache.winter);
    let sel = scene.slots.filter((s) => ids.has(s.id));
    // A structure that crosses a room (the mumty) is raised only when its chosen panels really go
    // over that room. Otherwise its panels come back down to the normal legs.
    res.tableAdj = {};
    for (const r of scene.raised || []) {
      const dz = r.front - scene.front;
      if (dz <= 1e-6) continue;
      const mine = sel.filter((s) => s.table === r.table);
      if (mine.length && !mine.some((s) => r.rooms.some((x) => overlaps(s.foot, x.poly)))) res.tableAdj[r.table] = dz;
    }
    if (Object.keys(res.tableAdj).length) sel = sel.map((s) => (res.tableAdj[s.table] ? lowered(s, res.tableAdj[s.table]) : s));
    res.selected = sel;
    res.selectedIds = ids;
    res.fitGood = scores.filter((x) => x <= S.maxSpotShade).length;
    res.fitAll = scene.slots.length;
    for (const s of sel) res.bySurface[s.surf] = (res.bySurface[s.surf] || 0) + 1;
    // Structures that continue over a room (the mumty) and carry panels: their real leg heights.
    const selTables = new Set(sel.map((s) => s.table));
    const raisedSel = (scene.raised || []).filter((r) => selTables.has(r.table) && !res.tableAdj[r.table]);
    res.raised = null;
    res.overRooms = [];
    if (raisedSel.length) {
      const rooms = {};
      for (const r of raisedSel)
        for (const x of r.rooms) {
          const cur = rooms[x.id];
          if (!cur || x.minLeg < cur.minLeg) rooms[x.id] = { id: x.id, short: x.short, label: x.label, poly: x.poly, minLeg: x.minLeg, height: x.height };
        }
      const allRaised = sel.every((s) => raisedSel.some((r) => r.table === s.table));
      res.raised = {
        front: Math.max(...raisedSel.map((r) => r.front)), back: Math.max(...raisedSel.map((r) => r.back)),
        rooms: Object.values(rooms), all: allRaised, tables: raisedSel.length,
      };
      for (const x of res.raised.rooms) {
        const n = sel.filter((s) => overlaps(s.foot, x.poly)).length;
        if (n) res.overRooms.push({ id: x.id, short: x.short, surf: 'main', count: n });
      }
    }
    const joinedRooms = scene.obstacles.filter((o) => o.join);
    for (const R of joinedRooms)
      if (!res.raised || !res.raised.rooms.some((x) => x.id === R.id))
        res.issues.push({ level: 'info', text: 'No panel is over the ' + R.T.short.toLowerCase() + ' now, so no structure is raised for it. To use it, click the dashed spots over it.' });

    const cacheKey2 = key + '#' + sel.map((s) => s.id).join(',');
    if (cache.key2 !== cacheKey2) {
      cache.key2 = cacheKey2;
      cache.losses = sel.length ? SH.yearlyLoss(scene, sel, { nu: 4, ns: 3, withPanels: sel }) : [];
      cache.flags = sel.length ? SH.winterCheck(scene, sel, sel, S) : [];
    }
    const losses = cache.losses, flags = cache.flags;
    const slotIndex = new Map(scene.slots.map((s, i) => [s.id, i]));
    sel.forEach((s, i) => (res.perPanel[s.id] = { loss: losses[i], flag: flags[i], spot: scores[slotIndex.get(s.id)] }));

    res.count = sel.length;
    res.kwp = (sel.length * watt) / 1000;
    res.loss = sel.length ? losses.reduce((a, b) => a + b, 0) / sel.length : 0;
    res.dirFactor = SH.directionFactor(Math.round(scene.tiltDeg * 10) / 10, scene.phi, scene.loc);
    res.units = res.kwp * S.unitsPerKwp * res.dirFactor * (1 - res.loss);
    const flagged = flags.filter(Boolean);
    res.flagged = flagged.length;
    const panelArea = (sel.length * scene.cross * scene.depth) / scene.high;
    res.roofUse = panelArea / (scene.roofArea || scene.a * scene.b);

    if (res.need && res.need > scene.slots.length)
      res.issues.push({
        level: 'warn',
        text: 'Roof fits only ' + scene.slots.length + ' panels (' + ((scene.slots.length * watt) / 1000).toFixed(2) + ' kWp). ' +
          res.need + ' needed for ' + res.targetText + '.' + singleTip(),
      });
    else if (res.need && sel.some((s) => res.perPanel[s.id].spot > S.maxSpotShade))
      res.issues.push({ level: 'warn', text: 'Some panels had to go in shaded spots to reach ' + res.targetText + '.' });
    if (flagged.length) {
      const from = Math.min(...flagged.map((f) => f.from)), to = Math.max(...flagged.map((f) => f.to));
      res.issues.push({
        level: 'warn',
        text: flagged.length + (flagged.length === 1 ? ' panel gets' : ' panels get') + ' shade on 21 Dec between ' + fmtH(from) + ' and ' + fmtH(to + 0.25) + ' (red outline). Move or remove ' + (flagged.length === 1 ? 'it' : 'them') + ' if you can.',
      });
    }
    // A structure over the mumty: its legs are said in step 5 and in the structures table (not
    // above the drawing, which keeps its room); so is a low tilt
    if (res.raised) res.raisedStructures = structuresOf(res).filter((st) => st.raised);
    res.lowTilt = scene.tiltDeg < 10 && sel.length > 0;
    if (plan.layout.mode === 'manual' && !res.layoutReset && res.need && sel.length !== res.need)
      res.issues.push({ level: 'info', text: sel.length + ' panels placed by hand; ' + res.need + ' needed for ' + res.targetText + '.' });
    return res;
  }

  /* Drawing data for one moment (date and clock time). */
  function moment(plan, res, S, month, day, hours, opts) {
    const sc = res.scene;
    if (!sc.ok || sc.noBearing) return null;
    const p = SUN.at(sc.loc, SH.YEAR, month, day, hours);
    const s = SH.sunVec(p, sc.aFaces);
    const up = p.el > 0;
    const light = opts && opts.light;
    return {
      sun: p,
      s,
      up,
      hours,
      shadows: up && !light ? SH.roofShadows(sc, res.selected, s) : [],
      cells: up && !light ? SH.panelShadeCells(sc, res.selected, s, 8, 4) : res.selected.map(() => ({ back: true, cells: [] })),
    };
  }

  /* The steel structures under the chosen panels: one entry per structure (table) with its
     panels, leg heights, where each leg stands (the roof, or a room the structure continues over,
     never under a chajja), and the steel lengths. Shared by the 3D view, step 5 and the PDF. */
  function structuresOf(res) {
    const sc = res && res.scene;
    if (!sc || !sc.ok || !res.selected || !res.selected.length) return [];
    const G = RP.geom;
    const byTable = {};
    for (const s of res.selected) (byTable[s.table] = byTable[s.table] || []).push(s);
    const tables = {};
    for (const t of sc.tables) tables[t.id] = t;
    const surfById = {};
    for (const s of sc.surfaces) surfById[s.id] = s;
    const u = sc.u, f = sc.f;
    const xy = (uu, vv) => [uu * u[0] + vv * f[0], uu * u[1] + vv * f[1]];
    // the rooms a leg may stand on: one the structure continues over (set in step 3, or a structure
    // moved over it by hand); a leg is never under a chajja
    const baseAt = (t, p) => {
      let z = t.z, on = null;
      const sf = surfById[t.surf];
      for (const R of (sf && (sf.rooms || sf.joined)) || []) if (G.inPoly(R.poly, p[0], p[1]) && R.z > z) { z = R.z; on = R.id; }
      return { z, on };
    };
    const underChajja = (t, p) => {
      const sf = surfById[t.surf];
      for (const R of (sf && (sf.rooms || sf.joined)) || []) if (R.reach && G.inPoly(R.reach, p[0], p[1]) && !G.inPoly(R.poly, p[0], p[1])) return true;
      return false;
    };
    // a leg (with its 1 ft civil block) never stands on an item: a tank, an AC or a low shed the
    // structure passes over, or a cut-out
    const onItem = (t, p) => {
      const surf = baseAt(t, p).on || t.surf;
      return sc.obstacles.some((o) => !o.block && o.host === surf && [[0, 0], [0.6, 0], [-0.6, 0], [0, 0.6], [0, -0.6]].some((d) => G.inPoly(o.poly, p[0] + d[0], p[1] + d[1])));
    };
    // a leg and its foot stand wholly on the roof or wholly on a room, never on a room's edge: a leg
    // of 3 ft or more on an elevated structure has a 1 ft civil block, a short one its base plate only
    const straddles = (t, p, top) => {
      const b = baseAt(t, p);
      const r = sc.front >= 3 && top - b.z >= 3 ? 0.55 : 0.25;
      return [[r, 0], [-r, 0], [0, r], [0, -r]].some((d) => baseAt(t, [p[0] + d[0], p[1] + d[1]]).on !== b.on);
    };
    const legBad = (t, p, top) => underChajja(t, p) || onItem(t, p) || straddles(t, p, top);
    // where along the row a pair of legs (and the middle one) can stand: the planned place, or the
    // nearest one within 8 ft where none of them is under a chajja, on an item or on a room's edge
    const clearU = (t, uu, vs, u0, u1, zAt) => {
      const ok = (cu) => vs.every((vv) => !legBad(t, xy(cu, vv), zAt(vv)));
      if (ok(uu)) return uu;
      for (let k = 1; k <= 16; k++)
        for (const sgn of [1, -1]) {
          const cu = uu + sgn * k * 0.5;
          if (cu < u0 + 0.2 || cu > u1 - 0.2) continue;
          if (ok(cu)) return cu;
        }
      return uu;
    };
    const out = [];
    for (const id of Object.keys(byTable)) {
      const t = tables[id];
      if (!t) continue;
      const list = byTable[id];
      const u0 = Math.min(...list.map((s) => s.u0)), u1 = Math.max(...list.map((s) => s.u1));
      const vLow = t.vLow, vHigh = t.vLow - sc.depth;
      const down = (res.tableAdj && res.tableAdj[id]) || 0;
      const zF = t.z + (t.front != null ? t.front : sc.front) - down, zB = t.z + (t.back != null ? t.back : sc.back) - down;
      const zAt = (vv) => zF + ((vLow - vv) / sc.depth) * (zB - zF) - 0.12;
      // a pair of legs (front and back) at each end and one more wherever the bay would pass 16 ft:
      // a 3 or 4 kW structure on two rows of panels stands on 4 legs, with purlins and supports
      const MAX_BAY = 16;
      const civilOf = (len) => (sc.front >= 3 && len >= 3 ? 1 : 0);
      const nPairs = Math.max(2, Math.ceil((u1 - u0 - 0.6) / MAX_BAY - 1e-9) + 1);
      const inset = Math.min(0.35, sc.depth / 6);
      const legs = [], pairs = [];
      for (let i = 0; i < nPairs; i++) {
        const ui = u0 + 0.3 + (i * (u1 - u0 - 0.6)) / (nPairs - 1);
        const vf = vLow - inset, vb = vHigh + inset;
        const uu = clearU(t, ui, sc.depth > 16 ? [vf, vb, (vLow + vHigh) / 2] : [vf, vb], u0, u1, zAt);
        // on an elevated structure each leg of 3 ft or more stands on a civil block 1 ft square and
        // 1 ft high; a low frame on the slab and a short leg on a room have none
        const mk = (vv, kind) => { const p = xy(uu, vv); const b = baseAt(t, p); const top = zAt(vv); const len = Math.max(0, top - b.z); return { x: p[0], y: p[1], base: b.z, on: b.on, top, kind, len, civil: civilOf(len) }; };
        const F = mk(vf, 'front'), B = mk(vb, 'back');
        legs.push(F, B);
        const pair = { F, B, u: uu, same: Math.abs(F.base - B.base) < 1e-6 };
        // a middle leg only under very deep structures (three rows); two rows are held by supports
        if (sc.depth > 16) { const vm = (vLow + vHigh) / 2; pair.M = mk(vm, 'middle'); legs.push(pair.M); }
        pairs.push(pair);
      }
      const rafter = Math.hypot(sc.depth, zB - zF);
      const legSteel = legs.reduce((a, l) => a + l.len, 0);
      const onRoom = legs.filter((l) => l.on).length;
      const raised = !!(t.over && t.over.length && !down);
      // design heights: the panel's lower and upper edge above the surface the structure belongs to,
      // and above each room its legs stand on
      const front = zF - t.z, back = zB - t.z;
      // per room: the design heights above it, how far above its nearest edge the frame passes (the
      // lowest leg the rule asks for), and which legs really stand on it
      const roomLegs = raised ? t.over.map((r) => {
        const on = legs.filter((l) => l.on === r.id);
        return {
          id: r.id, short: r.short, height: r.height, minLeg: r.minLeg, front: front - r.height, back: back - r.height,
          n: on.length, nFront: on.filter((l) => l.kind === 'front').length, nBack: on.filter((l) => l.kind === 'back').length,
        };
      }) : [];
      out.push({
        id, surf: t.surf, row: t.row, panels: list.length, u0, u1, span: u1 - u0, front, back, tilt: sc.tiltDeg,
        legs, pairs, nLegs: legs.length, legSteel, rafterSteel: nPairs * rafter, purlinSteel: 2 * (sc.high || 1) * (u1 - u0),
        raised, rooms: roomLegs, onRoof: legs.length - onRoom, onRoom, vLow, vHigh, zF, zB,
      });
    }
    out.sort((a, b) => (a.surf === b.surf ? a.row - b.row || a.u0 - b.u0 : a.surf === 'main' ? -1 : 1));
    return out;
  }

  /* Where the legs of one structure stand, for the words: the roof and each room, with the design
     heights (at the panels' lower and upper edge, above that surface) of only the legs that really
     stand there. A room the structure only passes over (legs on either side of it) is listed apart,
     with how far above it the frame goes. The place with the front legs comes first. */
  function legPlaces(st) {
    const has = (on, kind) => st.legs.some((l) => (l.on || null) === on && l.kind === kind);
    const places = [];
    const rf = has(null, 'front'), rb = has(null, 'back');
    if (rf || rb) places.push({ id: null, name: 'roof', front: rf ? st.front : null, back: rb ? st.back : null });
    const passes = [];
    for (const r of st.rooms || []) {
      const f = has(r.id, 'front'), b = has(r.id, 'back');
      if (f || b) places.push({ id: r.id, name: r.short.toLowerCase(), front: f ? r.front : null, back: b ? r.back : null });
      else passes.push({ id: r.id, name: r.short.toLowerCase(), clear: r.minLeg });
    }
    places.sort((a, b) => (a.front != null ? 0 : 1) - (b.front != null ? 0 : 1));
    return { places, passes };
  }

  /* The same in one line: "legs 8' 1" × 10' 1" on the roof, back 2' 1" on the stair room". */
  function legsSentence(st, fl) {
    const { places, passes } = legPlaces(st);
    const one = (p) => (p.front != null && p.back != null ? fl(p.front) + ' × ' + fl(p.back) : p.front != null ? 'front ' + fl(p.front) : 'back ' + fl(p.back)) + ' on the ' + p.name;
    let s = places.length ? 'legs ' + places.map(one).join(', ') : '';
    if (passes.length) s += (s ? '; it passes ' : 'it passes ') + passes.map((x) => fl(x.clear) + ' above the ' + x.name).join(' and ') + ' with no legs on it';
    return s;
  }

  /* Month by month: the yearly estimate split the way an average year in Agra runs. Pattern:
     Global Solar Atlas sun data for Agra recalculated for a south-facing structure at about 15.5
     degrees (6x8 legs, single row), the same pattern as the quotation: units per kW a day. */
  const MONTH_PATTERN = [3.1, 4.5, 5.2, 5.3, 4.9, 4.3, 3.7, 3.8, 4.2, 4.3, 3.6, 3.3];
  const MONTH_DAYS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const MONTH_NAMES = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  function monthly(unitsPerYear) {
    const w = MONTH_PATTERN.map((v, i) => v * MONTH_DAYS[i]);
    const tot = w.reduce((a, b) => a + b, 0);
    return w.map((v, i) => ({ name: MONTH_NAMES[i], share: v / tot, units: (unitsPerYear || 0) * (v / tot), perDay: ((unitsPerYear || 0) * (v / tot)) / MONTH_DAYS[i] }));
  }

  /* Is the plan fit to send to a customer? Problems that should stop a share, and warnings. */
  function readiness(plan, res) {
    const out = [];
    const sc = res && res.scene;
    const push = (level, text) => out.push({ level, text });
    if (!sc || !sc.ok) { push('stop', 'The roof is not complete: ' + ((res && res.issues.find((i) => i.level === 'need')) || {}).text); return out; }
    if (sc.shape && sc.shape.gap > 0.5) push('stop', 'The walls do not close (off by ' + (RP.units ? RP.units.fmtLen(sc.shape.gap) : sc.shape.gap.toFixed(1) + ' ft') + '). Check the lengths in step 2.');
    for (const i of res.issues) if (i.level === 'need') push('stop', i.text);
    if (sc.noBearing && !out.some((i) => /House faces/.test(i.text))) push('stop', '"House faces" is empty in step 2, so the sun is not placed.');
    for (const ob of sc.obstacles || []) if (ob.typical) push('stop', 'Item ' + ob.label + ' still has a typical size. Type the measured numbers.');
    for (const i of res.issues) if (/goes outside/.test(i.text)) push('stop', i.text);
    if (!res.count) push('stop', 'No panels are placed yet.');
    if (res.flagged) push('warn', res.flagged + (res.flagged === 1 ? ' panel gets' : ' panels get') + ' shade on 21 Dec between 9 am and 3 pm. Move or remove them, or share with the red outline showing.');
    if (plan.roof.floors == null) push('warn', 'Floors are empty in step 2: neighbour and tree heights cannot be worked out.');
    if (plan.roof.parapet == null) push('warn', 'Parapet height is empty in step 2.');
    if (sc.shape && sc.shape.inline && sc.shape.inline.length)
      push('warn', 'Corner ' + sc.shape.inline.map((i) => i + 1).join(', ') + ' of the roof is in a straight line: the two walls there are one wall. Right-click that corner on the drawing to merge them, unless the wall really has a joint there.');
    const noName = !String(plan.site.customer || '').trim(), noMobile = String(plan.site.mobile || '').replace(/\D/g, '').length < 10;
    if (noName || noMobile) out.push({ level: 'stop', lock: true, text: (noName && noMobile ? 'Customer name and mobile are empty' : noName ? 'Customer name is empty' : 'Customer mobile is empty or too short') + ' in step 1. Nothing is shared without both.' });
    if (res.need && res.count < res.need) push('warn', 'Only ' + res.count + ' of the ' + res.need + ' panels for ' + targetText(plan.panels) + ' are on the roof.');
    return out;
  }

  RP.planner = { evaluate, autoSelect, moment, fmtH, sunDay, geometryKey, overlaps, structuresOf, legPlaces, legsSentence, readiness, monthly, needOf, targetText, MONTH_PATTERN };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.planner;
})(typeof globalThis !== 'undefined' ? globalThis : this);
