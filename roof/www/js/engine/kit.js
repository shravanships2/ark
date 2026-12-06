/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The panels we fit and the prefabricated kit they stand on.
   Panels: sizes from the makers' sheets (looked up 5 Dec 2026). Panels of one size form a size group.
   Kit: the numbers of ASK Solar Structures' drawings (side view 5 Dec 2026, top views of the 2x4 and
   the 2x5) with the two purchase invoices. Every number can be changed in Settings; a plan keeps
   the kit it was drawn with. Lengths in mm.
   One frame is a front column, a back column and a rafter. In the frame's own plane `a` runs along
   the rafter from its low end and `m` is the height above the rafter top, square to it. */
(function (root) {
  const RP = root.RP || (root.RP = {});

  const PANELS = [
    { id: 'waaree-144', make: 'Waaree', name: '144 cell', watts: [580, 585], L: 2278, W: 1134, T: 35 },
    { id: 'waaree-g12r', make: 'Waaree', name: 'G12R', watts: [605, 615, 620, 630], L: 2382, W: 1134, T: 35 },
    { id: 'adani-g12r', make: 'Adani', name: 'G12R', watts: [615, 620, 625, 630], L: 2382, W: 1134, T: 30 },
    { id: 'premier-g12r', make: 'Premier', name: 'G12R', watts: [600, 620], L: 2382, W: 1134, T: 35 },
    { id: 'avaada-g12', make: 'Avaada', name: 'G12', watts: [720], L: 2384, W: 1303, T: 35 },
    { id: 'reliance-hjt', make: 'Reliance', name: 'HJT', watts: [710], L: 2384, W: 1303, T: 35, check: true },
    { id: 'waaree-hjt', make: 'Waaree', name: 'HJT', watts: [705], L: 2384, W: 1303, T: 35 },
    { id: 'waaree-g12-dcr', make: 'Waaree', name: 'G12 DCR', watts: [710, 720], L: 2384, W: 1303, T: 35 },
  ];

  /* panels of the same size, within a few mm, together: [{ L, W, panels: [...] }], most used first */
  function groups(list) {
    const out = [];
    for (const p of list || PANELS) {
      let g = out.find((x) => Math.abs(x.L - p.L) <= 8 && Math.abs(x.W - p.W) <= 8);
      if (!g) { g = { L: p.L, W: p.W, panels: [] }; out.push(g); }
      g.panels.push(p);
    }
    const used = (g) => g.panels.reduce((n, p) => n + (p.watts ? p.watts.length : 1), 0);   // how many of our panels have this size
    out.sort((a, b) => used(b) - used(a) || a.L * a.W - b.L * b.W);
    out.forEach((g, i) => { g.key = String.fromCharCode(65 + i); g.label = g.L + ' × ' + g.W; });
    return out;
  }
  const panelById = (list, id) => (list || PANELS).find((p) => p.id === id) || null;

  const KIT = {
    id: 'prefab-1800-2400', label: 'Prefab 6 × 8', source: 'ASK Solar Structures, 5 Dec 2026',
    frame: {
      colFront: 1800, colBack: 2400, colW: 150, colD: 60,
      rafter: 4000, rafterDeep: 75, rafterW: 40,
      A: 2732,                      // front column to back column on the floor
      D: 600,                       // rafter low end to the front column, along the rafter
      seat: 15,                     // rafter top above the column top
      E: [100, 1500, 2500, 3900],   // purlin centres from the rafter low end
      hat: { h: 70, top: 40, flange: 20, lip: 6, t: 0.9 },
      side: { sec: 'L 32×32×3', colDown: 700, rafterBack: 700 },
      plate: [200, 200, 5],
    },
    panelGapX: 25,                  // between panels, side by side
    lap: 150,                       // two purlins on the middle rafter, and at the joint of two sets
    rearTop: 200,                   // rear bracing: its top bolt below the column top (worked out, look only)
    rearHole: 25,                   // its bolt holes from its ends
    anchors: 4,                     // chemical anchors through each base plate
    sizes: {
      '2x3': { label: '3 kW', kw: 3, J: [2180], K: 725, purlin: [3630], rear: 2440, derived: true },
      '2x4': { label: '4 kW', kw: 4, J: [2320, 2320], K: 75, purlin: [2470, 2470], rear: 2575 },
      '2x5': { label: '5 kW', kw: 5, J: [2250, 2250], K: 725, purlin: [3050, 3050], rear: 2500 },
    },
    sets: {
      hdg: { label: 'Hot dip', sizes: ['2x3', '2x4', '2x5'], column: 'C 150×60×15×2 hot dip', rafter: 'C 75×40×15×2 hot dip', side: 'hot dip', rear: 'C 75×40×15×1.6 ZAM', purlin: 'hat 70, galvalume 0.9' },
      zam: { label: 'ZAM', sizes: ['2x3', '2x5'], column: 'C 160×60×2 ZAM', rafter: 'C 75×40×15×1.6 ZAM', side: 'hot dip', rear: 'C 75×40×15×1.6 ZAM', purlin: 'hat 70, galvalume 0.9' },
    },
    bolts: { m10: { colTop: 2, braceEnd: 1, purlinOnRafter: 2 }, m8: { panel: 4, purlinJoint: 4 } },
  };
  const CIVIL = { l: 300, w: 300, h: 300 };
  const sum = (a) => a.reduce((x, y) => x + y, 0);

  /* A set by its key, or sets joined by their purlins into one table: '2x3+2x3' (6 kW as two 3 kW
     sets). The purlins of two sets lap by kit.lap at the joint (the three holes at each purlin end), so
     the columns on the two sides of a joint stand lead + lead - lap apart, where lead is the purlin past
     the end column of a set. Where that comes to nothing (the 4 kW set, lead 75) the two sets share a
     frame. Only sets whose two ends match are joined, so the table stays even about its middle. */
  const partsOf = (key) => String(key || '').split('+');
  const kwOf = (z) => (z && (z.kw || parseFloat(z.label))) || 0;
  const lineOfSet = (kit, z) => sum(z.purlin) - (z.purlin.length - 1) * kit.lap;
  const leadOf = (kit, z) => (lineOfSet(kit, z) - sum(z.J)) / 2;
  function sizeOf(kit, key) {
    const one = kit.sizes[key];
    if (one) return one;
    const keys = partsOf(key);
    if (keys.length < 2 || keys.length > 4 || !keys.every((k) => kit.sizes[k])) return null;
    const zs = keys.map((k) => kit.sizes[k]);
    if (Math.abs(leadOf(kit, zs[0]) - leadOf(kit, zs[zs.length - 1])) > 1) return null;
    const J = [], purlin = [], bays = [];
    zs.forEach((z, i) => {
      if (i) { const gap = leadOf(kit, zs[i - 1]) + leadOf(kit, z) - kit.lap; if (gap > 1) { J.push(gap); bays.push({ rear: 0, joint: true }); } }
      z.J.forEach((j, b) => { J.push(j); bays.push({ rear: z.rear, at: b, of: z.J.length }); });
      purlin.push(...z.purlin);
    });
    return { label: zs.map((z) => z.label || '').join(' + '), kw: zs.reduce((a, z) => a + kwOf(z), 0), J, purlin, rear: zs[0].rear, bays, joined: keys };
  }
  /* the bays of a set, one between each two frames: { rear (length of its rear bracing, 0: none), at, of } */
  const baysOf = (z) => z.bays || z.J.map((j, b) => ({ rear: z.rear, at: b, of: z.J.length }));
  const joinKey = (kit, keys) => { const k = keys.join('+'); return keys.length > 1 && sizeOf(kit, k) ? k : null; };

  const lineOf = (kit, key) => { const z = sizeOf(kit, key); return z ? lineOfSet(kit, z) : 0; };
  /* panels side by side on a table size: as many as the purlin line carries */
  const across = (kit, key, pw) => Math.max(0, Math.floor((lineOf(kit, key) + kit.panelGapX) / (pw + kit.panelGapX)));
  const slots = (kit, key, pw) => 2 * across(kit, key, pw);

  /* One table of the kit for a panel and a civil block: every size the engine and the screens need.
     v runs on the roof from the middle of the glass towards the high edge, u along the rows,
     z up from the roof the table stands on. */
  function geom(kit, key, P, civil) {
    const f = kit.frame, z = sizeOf(kit, key);
    if (!z) return null;
    const cv = Object.assign({}, CIVIL, civil || {});
    const th = Math.atan((f.colBack - f.colFront) / f.A), c = Math.cos(th), s = Math.sin(th);
    const base = (cv.h || 0) + f.plate[2];
    const R0 = base + f.colFront + f.seat;
    const hat = f.hat.h, T = P.T || 35;
    const c0 = (f.E[0] + f.E[1]) / 2, c1 = (f.E[2] + f.E[3]) / 2;
    const lo = c0 - P.L / 2, hi = c1 + P.L / 2, rowGap = c1 - c0 - P.L;
    const X = (a, m) => (a - f.D) * c - m * s, Z = (a, m) => R0 + (a - f.D) * s + m * c;
    const xl = X(lo, hat + T), xh = X(hi, hat + T), xm = (xl + xh) / 2;
    const cols = across(kit, key, P.W), gx = kit.panelGapX;
    const glassW = cols * P.W + Math.max(0, cols - 1) * gx;
    const line = lineOf(kit, key), span = sum(z.J), frames = z.J.length + 1;
    const us = [-span / 2];
    for (const j of z.J) us.push(us[us.length - 1] + j);
    // the rear bracing of a bay falls from one column to the next: the biggest fall of the table
    const rise = Math.max(0, ...baysOf(z).map((b, i) => (b.rear ? Math.sqrt(Math.max(0, (b.rear - 2 * (kit.rearHole || 0)) ** 2 - z.J[i] * z.J[i])) : 0)));
    const g = {
      key, label: z.label, joined: z.joined || null, Js: z.J.slice(), kit, civil: cv, panel: P, th, tilt: th, tiltDeg: (th * 180) / Math.PI, cos: c, sin: s,
      rows: 2, cols, count: 2 * cols, glassW, line, span, frames, us,
      Ls: hi - lo, Dv: xh - xl, rowGap, lo, hi,
      vF: -xm, vB: f.A - xm,
      at: (a, m) => [X(a, m) - xm, Z(a, m)],       // [v, z] of a point of the frame
      base, colTopF: base + f.colFront, colTopB: base + f.colBack,
      front0: Z(lo, hat + T), back0: Z(hi, hat + T),          // the glass top at its low and high edge
      lowEdge: Z(lo, hat), topEdge: Z(hi, hat + T),            // the lowest and the highest point of the glass
      pastFront: -xl, pastBack: X(hi, hat) - f.A,              // the furthest points of the glass past the column centres
      underDrop: (hat + T + f.rafterDeep) / c,                 // from the glass top down to the rafter underside
      rearRise: rise, purlinPast: (line - glassW) / 2,
      blocksU: span + cv.l, blocksV: f.A + cv.w, diagBay: Math.hypot(z.J[0], f.A),
      bad: rowGap < 5 ? 'Panel too long for this kit: the two rows would overlap by ' + Math.round(5 - rowGap) + ' mm' : cols < 1 ? 'Panel too wide for this table' : '',
    };
    return g;
  }

  /* the steel, plates and blocks of one table, as sticks from a to b in (u, v, z):
     { type, a, b, w (across the stick, level), h (its depth), fin, len } */
  function members(g) {
    const kit = g.kit, f = kit.frame, out = [];
    const add = (type, a, b, w, h, fin, extra) => out.push(Object.assign({ type, a, b, w, h, fin, len: Math.round(Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2])) }, extra || {}));
    const cv = g.civil, pl = f.plate;
    g.us.forEach((u, i) => {
      for (const [v, top, len, front] of [[g.vF, g.colTopF, f.colFront, true], [g.vB, g.colTopB, f.colBack, false]]) {
        if (cv.h > 0) add('block', [u, v, 0], [u, v, cv.h], cv.l, cv.w, 'concrete', { front, frame: i });
        add('plate', [u, v, cv.h], [u, v, cv.h + pl[2]], pl[0], pl[1], 'steel', { front, frame: i });
        add('column', [u, v, g.base], [u, v, top], f.colD, f.colW, 'main', { front, frame: i, nominal: len });
      }
      // the rafter is bolted to the side of the column tops
      const ru = u + (f.colD + f.rafterW) / 2;
      const p0 = g.at(0, -f.rafterDeep / 2), p1 = g.at(f.rafter, -f.rafterDeep / 2);
      add('rafter', [ru, p0[0], p0[1]], [ru, p1[0], p1[1]], f.rafterW, f.rafterDeep, 'main', { frame: i, nominal: f.rafter });
      // side bracing: the back column, below its top, to the rafter before that column
      const along = f.D + f.A / g.cos - f.side.rafterBack, q = g.at(along, -f.rafterDeep / 2);
      add('side', [u, g.vB, g.colTopB - f.side.colDown], [u, q[0], q[1]], 32, 32, 'side', { frame: i });
    });
    // hat purlins: four lines, one or more pieces each, lapped
    const z = sizeOf(kit, g.key);
    for (let k = 0; k < f.E.length; k++) {
      const p = g.at(f.E[k], f.hat.h / 2);
      let u0 = -g.line / 2;
      z.purlin.forEach((len, j) => {
        const lift = j % 2 ? 6 : 0;   // the second piece laps over the first
        add('purlin', [u0, p[0], p[1] + lift], [u0 + len, p[0], p[1] + lift], f.hat.top + 2 * f.hat.flange, f.hat.h, 'purlin', { line: k, nominal: len });
        u0 += len - kit.lap;
      });
    }
    // rear bracing: between the back columns, high at one and low at the next; with three frames the
    // two meet high on the middle column
    // (a set of three frames); the bay at the joint of two sets has none
    const zt = g.colTopB - (kit.rearTop || 200), bays = baysOf(z);
    for (let i = 0; i + 1 < g.us.length; i++) {
      const bay = bays[i];
      if (!bay || !bay.rear) continue;
      const hole = bay.rear - 2 * (kit.rearHole || 0), zb = zt - Math.sqrt(Math.max(0, hole * hole - z.J[i] * z.J[i]));
      const hiLeft = bay.of === 2 ? bay.at === 1 : true;
      const a = [g.us[i], g.vB + 40, hiLeft ? zt : zb], b = [g.us[i + 1], g.vB + 40, hiLeft ? zb : zt];
      add('rear', a, b, 40, 75, 'rear', { bay: i, nominal: bay.rear });
    }
    return out;
  }

  /* what one table needs from the store: { columns: {1800: n, 2400: n}, rafters, purlins: {len: n},
     side, rear: {len: n}, plates, blocks, anchors, m10, m8, panels, concrete (cubic metres) } */
  function bom(kit, key, opts) {
    const o = opts || {}, f = kit.frame, z = sizeOf(kit, key);
    if (z.joined) {
      // sets joined into one table: what the sets hold, and the bolts of the purlin joints between them
      const all = bomSum(z.joined.map((k) => bom(kit, k, { civil: o.civil })));
      all.panels = o.panels || 0;
      all.m8 += all.panels * kit.bolts.m8.panel + (z.joined.length - 1) * f.E.length * kit.bolts.m8.purlinJoint;
      return all;
    }
    const frames = z.J.length + 1, bays = z.J.length, lines = f.E.length;
    const cv = Object.assign({}, CIVIL, o.civil || {});
    const panels = o.panels != null ? o.panels : 0;
    const B = kit.bolts;
    const out = {
      columns: { [f.colFront]: frames, [f.colBack]: frames }, rafters: frames,
      purlins: {}, side: frames, rear: { [z.rear]: bays },
      plates: 2 * frames, blocks: cv.h > 0 ? 2 * frames : 0, anchors: 2 * frames * (kit.anchors || 0),
      panels,
      m10: frames * 2 * B.m10.colTop + frames * 2 * B.m10.braceEnd + bays * 2 * B.m10.braceEnd + lines * frames * B.m10.purlinOnRafter,
      m8: panels * B.m8.panel + (z.purlin.length - 1) * lines * B.m8.purlinJoint,
      concrete: cv.h > 0 ? (2 * frames * cv.l * cv.w * cv.h) / 1e9 : 0,
    };
    for (const len of z.purlin) out.purlins[len] = (out.purlins[len] || 0) + lines;
    return out;
  }
  function bomSum(list) {
    const out = { columns: {}, rafters: 0, purlins: {}, side: 0, rear: {}, plates: 0, blocks: 0, anchors: 0, panels: 0, m10: 0, m8: 0, concrete: 0 };
    for (const b of list) for (const k of Object.keys(out)) {
      if (typeof out[k] === 'number') out[k] += b[k] || 0;
      else for (const [len, n] of Object.entries(b[k] || {})) out[k][len] = (out[k][len] || 0) + n;
    }
    return out;
  }

  /* the tables for n panels: every mix of the sizes a steel set has, fewest spare places first,
     then fewest tables; each mix biggest table first: [{ sizes: ['2x5', '2x3'], slots, spare }] */
  function mixes(kit, setKey, pw, n, maxTables) {
    const set = kit.sets[setKey] || kit.sets.hdg;
    const sizes = set.sizes.map((k) => ({ k, n: slots(kit, k, pw) })).filter((x) => x.n > 0).sort((a, b) => b.n - a.n);
    if (!sizes.length) return [];
    const small = sizes[sizes.length - 1].n, out = [], cap = maxTables || 6;
    const walk = (i, list, total) => {
      if (total >= n) { if (total - n < small) out.push({ sizes: list.slice(), slots: total, spare: total - n }); return; }
      if (list.length >= cap) return;
      for (let j = i; j < sizes.length; j++) { list.push(sizes[j].k); walk(j, list, total + sizes[j].n); list.pop(); }
    };
    walk(0, [], 0);
    out.sort((a, b) => a.spare - b.spare || a.sizes.length - b.sizes.length);
    return out;
  }

  /* The ways to carry n panels, the one to try first at the top:
     [{ tables: [keys of the tables], sets: [the sets they are made of], joined, slots, spare, nominal }].
     Sets whose names add up to the system come first (6 kW: 3 kW + 3 kW, as the dealer sells them and
     the team fits them), joined into one table before separate tables; after them the fewest empty
     places, then the fewest sets. kw: the size asked in kW, when it was asked in kW. */
  function options(kit, setKey, pw, n, kw, maxTables) {
    const set = kit.sets[setKey] || kit.sets.hdg;
    const keys = set.sizes.filter((k) => kit.sizes[k] && slots(kit, k, pw) > 0).sort((a, b) => slots(kit, b, pw) - slots(kit, a, pw));
    if (!keys.length) return [];
    const small = slots(kit, keys[keys.length - 1], pw), out = [], seen = new Set();
    const nominal = (sets) => !!kw && Math.abs(sets.reduce((a, k) => a + kwOf(kit.sizes[k]), 0) - kw) < 0.01;
    const push = (tables, sets, joined) => {
      const total = tables.reduce((a, k) => a + slots(kit, k, pw), 0), id = tables.join(',');
      if (total < n || seen.has(id)) return;
      seen.add(id);
      out.push({ tables, sizes: tables, sets, joined, slots: total, spare: total - n, nominal: nominal(sets) });
    };
    for (const m of mixes(kit, setKey, pw, n, maxTables)) push(m.sizes, m.sizes, false);
    const walk = (i, list) => {
      if (list.length >= 2) { const k = joinKey(kit, list); if (k && slots(kit, k, pw) - n < small) push([k], list.slice(), true); }
      if (list.length >= 3) return;
      for (let j = i; j < keys.length; j++) { list.push(keys[j]); walk(j, list); list.pop(); }
    };
    walk(0, []);
    const mixed = (o) => (new Set(o.sets).size === 1 ? 0 : 1);
    // one set with exactly the places needed comes first: 6 kW of 600 W panels is 10 panels, and they go
    // on one 5 kW set rather than on two 3 kW sets with two places empty (Bharat, 6 Dec)
    for (const o of out) o.exact = !!kw && o.sets.length === 1 && o.spare === 0;
    out.sort((a, b) => (b.exact - a.exact) || (b.nominal - a.nominal) || (a.nominal ? a.sets.length - b.sets.length || mixed(a) - mixed(b) || b.joined - a.joined : a.spare - b.spare || a.sets.length - b.sets.length || b.joined - a.joined));
    return out;
  }

  RP.kit = { PANELS, KIT, CIVIL, groups, panelById, lineOf, across, slots, geom, members, bom, bomSum, mixes, options, sizeOf, partsOf, baysOf, joinKey, kwOf };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.kit;
})(typeof globalThis !== 'undefined' ? globalThis : this);
