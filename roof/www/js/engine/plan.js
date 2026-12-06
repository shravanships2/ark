/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The plan: a site made of blocks. A block is an outline and a height, standing on the ground or
   on another block (a mumty on the roof, a tank on the mumty, a room on the neighbour's roof).
   Everything is in whole millimetres. Plan frame: x along the front wall of our house, y to the
   back, z up. site.faces is the compass bearing the front of our house faces. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, K = RP.kit;

  const SETTINGS = {
    version: 8,            // 6: the prefabricated kit is the structure of a new plan; 7: the empty place in the front row; 8: the points of 5.5
    executive: '', executives: [],
    floorH: 3200,          // one floor, mm (10' 6")
    parapetH: 900, parapetT: 150,
    wallGap: 300,          // panels from the inside face of the wall (parapet)
    itemGap: 300,          // low panels from things on the roof
    clearance: 150,        // raised panels above a thing under them, and above a wall they pass over
    steelClear: 50,        // steel of a table from a thing beside it
    walkway: 600,          // less than this between a civil block and a wall or thing: no way past
    emptyAt: 'front',      // places left empty on a set: 'front' or 'back' (middle of that row) or 'end'
    roomClear: 300,        // a raised structure above a room it passes over
    feet: 'cards',         // feet beside mm: 'cards' (on the cards too) or 'pad' (on the pad only)
    eyeH: 1520,
    unitsPerKwp: 1500,
    panel: { id: 'waaree-144', watt: 580, L: 2278, W: 1134, T: 35, gap: 20 },
    panels: JSON.parse(JSON.stringify(K.PANELS)),   // the panels we fit; more can be added in Settings
    // prefab: the kit below, its tables fixed. raised and low: a structure cut on site, by its edge heights
    structure: { kind: 'prefab', set: 'hdg', civil: { l: 300, w: 300, h: 300 }, front: 1829, back: 2438, rows: 2, portrait: true, steel: 'gi' },
    kit: JSON.parse(JSON.stringify(K.KIT)),
    facing: 'walls',
    checkFrom: 9, checkTo: 15,
    location: { name: 'Agra', lat: 27.18, lon: 78.01, tz: 5.5 },
    quality: 'auto',
    approval: 'last',      // the Notes and approval page: 'last' page of the PDF, 'separate' PDF, or 'none'
  };
  const panelSize = (watt) => (watt < 595 ? [2278, 1134] : watt < 640 ? [2382, 1134] : [2384, 1303]);

  /* The ready blocks. shape: prism (straight sides), round, sheet (a roof on posts), tree, zone
     (flat, no height), hole (an opening in the roof). room: legs may stand on it and a raised
     structure passes over it. item: a thing panels clear or step round. */
  const KINDS = {
    house: { label: 'House', group: 'house', shape: 'prism', l: 9000, w: 12000, floors: 1, solar: true, room: true, own: true, icon: 'house' },
    floor: { label: 'Floor', group: 'house', shape: 'prism', l: 9000, w: 12000, floors: 1, solar: true, room: true, icon: 'floors' },
    part: { label: 'Part floor', group: 'house', shape: 'prism', l: 4500, w: 4000, floors: 1, solar: true, room: true, icon: 'floors' },
    room: { label: 'Room', group: 'house', shape: 'prism', l: 3000, w: 3000, h: 2700, room: true, icon: 'cube' },
    mumty: { label: 'Mumty', group: 'house', shape: 'prism', l: 3000, w: 2500, h: 2400, room: true, icon: 'stairs' },
    wall: { label: 'Wall', group: 'house', shape: 'prism', l: 3000, w: 230, h: 900, item: true, icon: 'wall' },
    chajja: { label: 'Chajja', group: 'house', shape: 'prism', l: 2500, w: 600, h: 100, lift: 2100, item: true, icon: 'width' },
    balcony: { label: 'Balcony', group: 'house', shape: 'prism', l: 3000, w: 1200, h: 150, lift: 3050, item: true, icon: 'width' },
    tank: { label: 'Tank', group: 'roof', shape: 'round', d: 1100, h: 1250, litres: 1000, item: true, icon: 'tank' },
    stand: { label: 'Tank on a stand', group: 'roof', shape: 'round', d: 1100, h: 1250, lift: 1200, litres: 1000, item: true, icon: 'tank' },
    ac: { label: 'AC', group: 'roof', shape: 'prism', l: 850, w: 330, h: 650, item: true, icon: 'ac' },
    heater: { label: 'Water heater', group: 'roof', shape: 'prism', l: 2000, w: 1400, h: 1500, item: true, icon: 'heater' },
    dish: { label: 'Dish', group: 'roof', shape: 'round', d: 700, h: 1300, item: true, icon: 'target' },
    shed: { label: 'Tin shed', group: 'roof', shape: 'sheet', l: 4000, w: 3000, h: 2400, item: true, icon: 'shed' },
    tattar: { label: 'Bamboo shade', group: 'roof', shape: 'sheet', l: 3000, w: 2500, h: 2100, item: true, icon: 'shed' },
    pots: { label: 'Pots', group: 'roof', shape: 'prism', l: 1600, w: 400, h: 700, item: true, icon: 'pot' },
    // the duct (tattar): an opening in the roof, covered and flush with it; legs may stand on the cover
    duct: { label: 'Duct (tattar)', group: 'roof', shape: 'hole', l: 900, w: 900, kerb: 0, cover: 'tattar', item: true, icon: 'top' },
    free: { label: 'Keep free', group: 'roof', shape: 'zone', l: 2000, w: 2000, icon: 'keep' },
    box: { label: 'Other thing', group: 'roof', shape: 'prism', l: 1000, w: 1000, h: 1000, item: true, icon: 'cube' },
    neighbour: { label: 'Neighbour', group: 'around', shape: 'prism', l: 9000, w: 12000, floors: 2, room: true, own: false, icon: 'house' },
    tree: { label: 'Tree', group: 'around', shape: 'tree', d: 4000, h: 7000, trunk: 2500, own: false, item: true, icon: 'tree' },
    // a mobile tower: a lattice on four legs, or a single pole, with antennas at its top
    tower: { label: 'Mobile tower', group: 'around', shape: 'tower', d: 3000, top: 900, h: 30000, own: false, item: true, icon: 'tower' },
    ohtank: { label: 'Overhead tank', group: 'around', shape: 'round', d: 5000, h: 3500, lift: 12000, own: false, item: true, icon: 'tank' },
    pole: { label: 'Pole', group: 'around', shape: 'round', d: 250, h: 9000, own: false, item: true, icon: 'height' },
    hoarding: { label: 'Hoarding', group: 'around', shape: 'prism', l: 6000, w: 200, h: 3000, lift: 3000, own: false, item: true, icon: 'image' },
  };
  const LITRES = { 500: [820, 1050], 1000: [1100, 1250], 1500: [1250, 1450], 2000: [1400, 1550] };

  /* Trees. The crown runs from the top of the trunk to the top of the tree. r(t): its half width at t
     (0 the bottom of the crown, 1 its top) as a share of half the crown's width. trunk and d: the
     trunk and the crown of a fresh tree of that form, as shares of its height.
     Leaves: how much of the straight sunlight the crown stops. Measured under trees in full leaf:
     65 to 95%; under bare or thin crowns: 30 to 50%. */
  const TREES = {
    round: { short: 'Round', label: 'Round crown', r: (t) => Math.sqrt(Math.max(0, 1 - (2 * t - 1) ** 2)), trunk: 0.35, d: 0.55 },
    tall: { short: 'Tall', label: 'Tall and narrow (Ashoka)', r: (t) => Math.min(1, 0.55 + 6 * t) * Math.min(1, 1.9 * (1 - t)) ** 0.7, trunk: 0.06, d: 0.22 },
    wide: { short: 'Wide', label: 'Wide and spreading (Neem, Peepal)', r: (t) => Math.min(1, 0.5 + 5 * t) * Math.sqrt(Math.max(0, 1 - t * t)), trunk: 0.4, d: 1 },
    palm: { short: 'Palm', label: 'Palm', r: (t) => Math.sqrt(Math.max(0, 1 - (2 * t - 1) ** 2)), trunk: 0.82, d: 0.35 },
  };
  const LEAVES = { dense: { label: 'Dense leaves', op: 0.85 }, thin: { label: 'Thin or few leaves', op: 0.45 } };
  /* a tree block of height h: { form, trunk, crownH, R (half the crown), op, slices: [{ z0, z1, r }] } above its foot */
  function treeOf(b, h) {
    const F = TREES[b.form] || TREES.round, L = LEAVES[b.leaves] || LEAVES.dense;
    const trunk = Math.max(0, Math.min(b.trunk == null ? 2500 : b.trunk, h * 0.92)), crownH = h - trunk, R = (b.d || 4000) / 2, n = 6, slices = [];
    for (let i = 0; i < n; i++) slices.push({ z0: trunk + (crownH * i) / n, z1: trunk + (crownH * (i + 1)) / n, r: Math.max(40, R * F.r((i + 0.5) / n)) });
    return { form: TREES[b.form] ? b.form : 'round', F, trunk, crownH, R, op: L.op, trunkR: Math.max(60, Math.min(450, R * 0.08)), slices };
  }
  /* Towers. A lattice lets most of the sun through: its shadow is a thin net, taken as a quarter of the
     light (an assumption, not a measurement). The antennas at the top are taken as 60%. A single pole
     is solid. { form, base, top (widths), head (height of the antenna part), parts: [{ z0, z1, w, op }] } */
  const TOWERS = { lattice: { label: 'Lattice on four legs', op: 0.25 }, mono: { label: 'Single pole', op: 1 } };
  function towerOf(b, h) {
    const form = TOWERS[b.form] ? b.form : 'lattice', base = b.d || 3000, top = Math.min(base, b.top || (form === 'mono' ? Math.max(250, base * 0.4) : 900));
    const head = Math.min(h * 0.2, 4500), n = 4, parts = [{ z0: h - head, z1: h, w: top + 1400, op: 0.6 }];
    for (let i = 0; i < n; i++) { const a = i / n, c = (i + 1) / n, w = base + (top - base) * a; parts.push({ z0: h * a, z1: Math.min(h * c, h - head * 0.5), w, op: TOWERS[form].op }); }
    return { form, base, top, head, parts };
  }
  const kindOf = (b) => KINDS[b.kind] || KINDS.room;

  let seq = 0;
  const newId = (plan, p) => {
    const used = new Set([...(plan.blocks || []).map((b) => b.id), ...(plan.tables || []).map((t) => t.id)]);
    let id;
    do { seq++; id = p + seq; } while (used.has(id));
    return id;
  };
  const clone = (x) => JSON.parse(JSON.stringify(x));
  const mergeDeep = (a, b) => {
    const out = clone(a);
    for (const k of Object.keys(b || {})) out[k] = b[k] && typeof b[k] === 'object' && !Array.isArray(b[k]) && a[k] && typeof a[k] === 'object' ? mergeDeep(a[k], b[k]) : b[k];
    return out;
  };

  /* ---------- making blocks ---------- */
  /* kind at [x, y] (its middle), turned by a (radians), on the block `on` (or the ground) */
  function makeBlock(plan, kind, at, opts) {
    const k = KINDS[kind] || KINDS.room, o = opts || {};
    const b = { id: newId(plan, 'b'), kind, on: o.on || null, lift: o.lift != null ? o.lift : k.lift || 0, m: {} };
    if (k.shape === 'round' || k.shape === 'tree' || k.shape === 'tower') { b.cx = Math.round(at[0]); b.cy = Math.round(at[1]); b.d = o.d || k.d; }
    else b.pts = G.round(G.rect(at[0], at[1], o.l || k.l, o.w || k.w, o.a || 0));
    if (k.floors) b.floors = o.floors || k.floors;
    if (k.shape !== 'zone' && k.shape !== 'hole') b.h = o.h || k.h || 3000;
    if (k.trunk) b.trunk = k.trunk;
    if (k.top) b.top = k.top;
    if (k.litres) b.litres = k.litres;
    if (k.shape === 'hole') { b.kerb = k.kerb; b.cover = k.cover; }
    if (k.own != null) b.own = k.own;
    return b;
  }

  function newPlan(S, opts) {
    const s = mergeDeep(SETTINGS, S || {});
    const now = new Date().toISOString(), o = opts || {};
    const plan = {
      v: 5, id: 'plan-' + now.slice(0, 10).replace(/-/g, '') + '-' + Math.random().toString(36).slice(2, 7), created: now, updated: now,
      site: { customer: o.customer || '', mobile: o.mobile || '', address: o.address || '', city: s.location.name, lat: s.location.lat, lon: s.location.lon, faces: o.faces == null ? null : o.faces, executive: s.executive || '', notes: '' },
      blocks: [], tables: [],
      solar: { target: o.target || { kw: 3 }, panel: s.panel.id || null, watt: s.panel.watt, L: s.panel.L, W: s.panel.W, T: s.panel.T, gap: s.panel.gap, structure: clone(s.structure), kit: clone(s.kit), facing: s.facing, mode: 'auto', wallGap: null },
      picture: null, view: { day: '12-21', time: 10 }, verify: { done: false },
    };
    const l = o.l || 9000, w = o.w || 12000;
    const house = makeBlock(plan, 'house', [l / 2, w / 2], { l, w, floors: o.floors || 2 });
    house.pts = [[0, 0], [l, 0], [l, w], [0, w]];
    if (o.measured) house.m = { e0: 1, e1: 1, e2: 1, e3: 1 };
    plan.blocks.push(house);
    return plan;
  }

  /* A site like the one in Bharat's video: our G+1 house with a mumty, a tank and a duct, tall
     neighbours with parapets, a mumty and tank on one, panels already on another, a tree. */
  function samplePlan(S) {
    const plan = newPlan(S, { customer: 'Divesh Gupta', mobile: '98765 43210', address: 'Kamla Nagar, Agra', faces: 180, l: 8000, w: 12000, floors: 2, measured: true });
    const house = plan.blocks[0];
    house.par = { h: 900, t: 150 };
    const add = (kind, at, o) => { const b = makeBlock(plan, kind, at, o); plan.blocks.push(b); return b; };
    const mumty = add('mumty', [1650, 10400], { on: house.id, l: 3000, w: 2900 });
    mumty.m = { e0: 1, e1: 1, h: 1 };
    add('tank', [2300, 10600], { on: mumty.id });
    const duct = add('duct', [6800, 9600], { on: house.id, l: 1200, w: 1200 });
    duct.m = { e0: 1, e1: 1 };
    add('ac', [7300, 1100], { on: house.id });
    const n1 = add('neighbour', [-4500, 6000], { l: 9000, w: 12000, floors: 4 });
    n1.pts = [[-9000, 0], [0, 0], [0, 12000], [-9000, 12000]]; n1.par = { h: 900, t: 150 }; n1.how = 'floors';
    const m1 = add('mumty', [-6500, 9800], { on: n1.id, l: 3000, w: 2600 });
    add('tank', [-6000, 9700], { on: m1.id });
    const n2 = add('neighbour', [12000, 6000], { l: 8000, w: 12000, floors: 3 });
    n2.pts = [[8000, 1000], [16000, 1000], [16000, 13000], [8000, 13000]]; n2.par = { h: 900, t: 150 }; n2.how = 'floors';
    const n3 = add('neighbour', [4000, 17500], { l: 12000, w: 11000, floors: 2 });
    n3.pts = [[-2000, 12000], [8000, 12000], [8000, 23000], [-2000, 23000]]; n3.par = { h: 900, t: 115 }; n3.how = 'floors';
    add('tree', [12500, -4500], { d: 5000, h: 8000 });
    plan.tables.push({ id: newId(plan, 't'), ours: false, on: n2.id, cx: 12000, cy: 6000, az: 0, rows: 2, cols: 4, portrait: true, skip: [], front: 900, back: 1500, kind: 'raised' });
    return plan;
  }

  /* fill in what an older or partial plan lacks */
  function normalise(p, S) {
    const s = mergeDeep(SETTINGS, S || {});
    p.v = 5;
    p.site = Object.assign({ customer: '', mobile: '', address: '', city: s.location.name, lat: s.location.lat, lon: s.location.lon, faces: null, executive: '', notes: '' }, p.site || {});
    p.blocks = (p.blocks || []).filter((b) => b && b.id && (b.pts || b.cx != null));
    p.tables = (p.tables || []).filter((t) => t && t.id);
    const so = p.solar || {};
    p.solar = Object.assign({ target: { kw: 3 }, watt: s.panel.watt, L: s.panel.L, W: s.panel.W, T: s.panel.T, gap: s.panel.gap, facing: s.facing, mode: 'auto', wallGap: null }, so);
    // a plan made before the kit keeps the structure it was drawn with (its own kind, raised or low)
    p.solar.structure = Object.assign(clone(s.structure), so.structure || {});
    p.solar.structure.civil = Object.assign({}, K.CIVIL, p.solar.structure.civil || {});
    if (!p.solar.kit) p.solar.kit = clone(s.kit);
    if (p.solar.T == null) p.solar.T = 35;
    p.view = Object.assign({ day: '12-21', time: 10 }, p.view || {});
    p.verify = p.verify || { done: false };
    for (const b of p.blocks) { if (!b.m) b.m = {}; if (b.lift == null) b.lift = 0; if (b.pts) b.pts = G.ccw(b.pts); if (b.kind === 'duct' && b.cover === 'grill') b.cover = 'tattar'; }
    for (const t of p.tables) { if (!t.skip) t.skip = []; if (t.ours == null) t.ours = true; }
    return p;
  }

  /* ---------- the built site: heights stacked, outlines, labels ---------- */
  const outline = (b) => (b.pts ? G.ccw(b.pts) : G.circle(b.cx, b.cy, b.d / 2, 24));
  const floorHOf = (b, S) => b.floorH || S.floorH;
  const heightOf = (b, S) => (b.floors ? b.floors * floorHOf(b, S) : b.h || 0);

  /* the parapet of a block, wall by wall: b.par = { h, t, hs: [height of wall i, or null for h; 0: no
     parapet on that wall], ts: [thickness, or null for t] }. Returns { h (the highest), t, edges } */
  function parOf(b, n, s) {
    const p = b.par;
    if (!p) return null;
    const hs = Array.isArray(p.hs) && p.hs.length === n ? p.hs : null, ts = Array.isArray(p.ts) && p.ts.length === n ? p.ts : null;
    const edges = [];
    for (let i = 0; i < n; i++) edges.push({ h: Math.max(0, hs && hs[i] != null ? hs[i] : p.h || 0), t: (ts && ts[i]) || p.t || s.parapetT });
    const h = Math.max(...edges.map((e) => e.h));
    if (!(h > 0)) return null;
    return { h, t: Math.max(...edges.filter((e) => e.h > 0).map((e) => e.t)), edges, same: edges.every((e) => e.h === edges[0].h && e.t === edges[0].t) };
  }
  /* the chajjas of a block: b.ch = { out (how far it comes out), t (its thickness), down (its top below
     the top of the block), es: [true for a wall that has one], or none for every wall } */
  function chajjas(w) {
    const c = w.b.ch;
    if (!c || !(c.out > 0) || w.shape !== 'prism' || w.round) return [];
    const p = w.poly, n = p.length, has = (i) => !Array.isArray(c.es) || c.es.length !== n || !!c.es[(i + n) % n];
    const out = [], z1 = w.z1 - (c.down || 0), z0 = z1 - (c.t || 100);
    for (let i = 0; i < n; i++) {
      if (!has(i)) continue;
      const e = G.edge(p, i), prev = G.edge(p, (i + n - 1) % n), next = G.edge(p, (i + 1) % n);
      // at an outside corner shared with the next chajja the slab runs on to fill the corner
      const x0 = has(i - 1) && prev.d[0] * e.d[1] - prev.d[1] * e.d[0] > 0.01 ? c.out : 0;
      const a = [e.a[0] - e.d[0] * x0, e.a[1] - e.d[1] * x0], b = e.b;
      const poly = G.ccw([a, b, [b[0] + e.n[0] * c.out, b[1] + e.n[1] * c.out], [a[0] + e.n[0] * c.out, a[1] + e.n[1] * c.out]]);
      out.push({ id: w.id + '~c' + i, of: w.id, wall: i, virtual: true, b: { kind: 'chajja', m: { h: 1 } }, k: { label: 'Chajja', shape: 'prism', item: true, group: w.k.group }, kind: 'chajja', shape: 'prism',
        parent: w.parent, kids: [], poly, bb: G.bbox(poly), c: G.centroid(poly), area: Math.abs(G.area(poly)), round: false, depth: w.depth, base: w.base, z0, z1, h: z1 - z0, top: z1, par: null, inner: poly,
        root: w.root, own: w.own, label: 'Chajja of the ' + w.label.toLowerCase(), holes: [], where: w.where });
    }
    return out;
  }

  function world(plan, S) {
    const s = S || SETTINGS;
    const by = new Map();
    for (const b of plan.blocks) by.set(b.id, b);
    const W = { by: new Map(), list: [], roots: [], S: s, faces: plan.site.faces == null ? 180 : plan.site.faces, facesSet: plan.site.faces != null };
    // the parent of each block; a loop (a on b on a) is cut at the block met twice
    const parentOf = (b) => {
      const seen = new Set([b.id]);
      let p = b.on && by.get(b.on);
      while (p) { if (seen.has(p.id)) return null; seen.add(p.id); p = p.on && by.get(p.on); }
      return b.on && by.has(b.on) ? b.on : null;
    };
    for (const b of plan.blocks) {
      const k = kindOf(b), poly = outline(b);
      W.by.set(b.id, { id: b.id, b, k, kind: b.kind, shape: k.shape, parent: parentOf(b), kids: [], poly, bb: G.bbox(poly), c: b.pts ? G.centroid(poly) : [b.cx, b.cy], area: Math.abs(G.area(poly)), round: !b.pts });
    }
    const done = new Set();
    const place = (w, depth) => {
      if (done.has(w.id)) return;
      done.add(w.id);
      const P = w.parent ? W.by.get(w.parent) : null;
      if (P && !done.has(P.id)) place(P, depth);
      const b = w.b;
      w.depth = P ? P.depth + 1 : 0;
      w.base = P ? P.top : 0;
      w.z0 = w.base + (b.lift || 0);
      w.h = heightOf(b, s);
      if (w.shape === 'zone') w.z1 = w.z0;
      else if (w.shape === 'hole') { w.z0 = w.base; w.h = b.kerb || 0; w.z1 = w.z0 + w.h; }
      else w.z1 = w.z0 + w.h;
      w.top = w.shape === 'hole' || w.shape === 'zone' ? w.base : w.z1;
      w.par = w.shape === 'prism' && !w.round ? parOf(b, w.poly.length, s) : null;
      w.inner = w.par ? G.insetEdges(w.poly, w.par.edges.map((e) => (e.h > 0 ? e.t : 0))) || w.poly : w.poly;
      w.root = P ? P.root : w.id;
      w.own = P ? W.by.get(w.root).own : b.own != null ? b.own : w.k.own != null ? w.k.own : w.k.group !== 'around';
      if (P) P.kids.push(w.id);
    };
    for (const w of W.by.values()) place(w, 0);
    for (const w of W.by.values()) { W.list.push(w); if (!w.parent) W.roots.push(w); }
    W.list.sort((a, b) => a.depth - b.depth);
    // names people read: House, Mumty, Tank 1000 L, Neighbour 2
    let nn = 0;
    const counts = {};
    for (const w of W.list) { const key = (w.own ? 'o' : 'n') + w.kind; counts[key] = (counts[key] || 0) + 1; }
    const seen = {};
    for (const w of W.list) {
      const b = w.b;
      if (b.name) { w.label = b.name; continue; }
      if (w.kind === 'neighbour' && !w.parent) { w.label = 'Neighbour ' + ++nn; continue; }
      const key = (w.own ? 'o' : 'n') + w.kind;
      seen[key] = (seen[key] || 0) + 1;
      let l = w.k.label + (w.kind === 'tank' || w.kind === 'stand' ? ' ' + (b.litres || 1000) + ' L' : '');
      if (counts[key] > 1) l += ' ' + seen[key];
      w.label = l;
    }
    for (const w of W.list) {
      w.holes = w.kids.map((id) => W.by.get(id)).filter((x) => x.shape === 'hole');
      w.where = w.parent ? W.by.get(w.parent).label : 'the ground';
    }
    // a chajja on a side of a block: a thin slab out from its wall, a thing of its own for the shade and the fit
    W.extra = [];
    for (const w of W.list) for (const c of chajjas(w)) W.extra.push(c);
    W.all = W.extra.length ? W.list.concat(W.extra) : W.list;
    W.ours = W.list.filter((w) => w.own);
    W.house = W.roots.find((w) => w.own && w.k.group === 'house') || W.roots.find((w) => w.own) || null;
    // site.faces is the way the front of our house (its wall 1) looks out; the sun works with the
    // bearing of the plan's -y, which is that plus the angle wall 1 makes with the plan's x
    W.frontAngle = W.house && W.house.b.pts ? G.angDeg(G.edge(G.ccw(W.house.b.pts), 0).d) : 0;
    W.faces = G.norm360((plan.site.faces == null ? 180 : plan.site.faces) + W.frontAngle);
    let bb = null;
    for (const w of W.list) bb = bb ? [Math.min(bb[0], w.bb[0]), Math.min(bb[1], w.bb[1]), Math.max(bb[2], w.bb[2]), Math.max(bb[3], w.bb[3])] : w.bb.slice();
    W.bb = bb || [0, 0, 10000, 10000];
    for (const w of W.extra) bb = [Math.min(bb[0], w.bb[0]), Math.min(bb[1], w.bb[1]), Math.max(bb[2], w.bb[2]), Math.max(bb[3], w.bb[3])];
    W.bb = bb || W.bb;
    W.zmax = Math.max(1000, ...W.list.map((w) => w.z1 + (w.par ? w.par.h : 0)));
    return W;
  }

  /* every block standing on id, all the way up */
  function descendants(plan, id) {
    const out = [], todo = [id];
    while (todo.length) { const x = todo.pop(); for (const b of plan.blocks) if (b.on === x && !out.includes(b.id) && b.id !== id) { out.push(b.id); todo.push(b.id); } }
    return out;
  }
  const tablesOn = (plan, ids) => plan.tables.filter((t) => ids.includes(t.on));

  /* ---------- changing blocks (the app clones the plan first, for undo) ---------- */
  function moveBy(plan, ids, dx, dy) {
    for (const b of plan.blocks) if (ids.includes(b.id)) {
      if (b.pts) b.pts = b.pts.map((v) => [Math.round(v[0] + dx), Math.round(v[1] + dy)]);
      else { b.cx = Math.round(b.cx + dx); b.cy = Math.round(b.cy + dy); }
    }
    for (const t of tablesOn(plan, ids)) { t.cx = Math.round(t.cx + dx); t.cy = Math.round(t.cy + dy); }
  }
  function turnBy(plan, ids, c, a) {
    for (const b of plan.blocks) if (ids.includes(b.id)) {
      if (b.pts) b.pts = b.pts.map((v) => G.rot(v, c, a)).map((v) => [Math.round(v[0]), Math.round(v[1])]);
      else { const q = G.rot([b.cx, b.cy], c, a); b.cx = Math.round(q[0]); b.cy = Math.round(q[1]); }
    }
    for (const t of tablesOn(plan, ids)) { const q = G.rot([t.cx, t.cy], c, a); t.cx = Math.round(q[0]); t.cy = Math.round(q[1]); t.az = G.norm360((t.az || 0) + (a * 180) / Math.PI); }
  }
  /* edge i pushed out (or in) by d along its outward normal; its neighbours keep their direction */
  function stretchPts(pts, i, d) {
    const p = G.ccw(pts), n = p.length;
    const e = G.edge(p, i), prev = G.edge(p, (i + n - 1) % n), next = G.edge(p, (i + 1) % n);
    const o = [e.a[0] + e.n[0] * d, e.a[1] + e.n[1] * d];
    const a = G.lineX(o, e.d, prev.a, prev.d) || [e.a[0] + e.n[0] * d, e.a[1] + e.n[1] * d];
    const b = G.lineX(o, e.d, next.a, next.d) || [e.b[0] + e.n[0] * d, e.b[1] + e.n[1] * d];
    const out = p.map((v) => v.slice());
    out[i] = a; out[(i + 1) % n] = b;
    return G.round(out);
  }
  /* edge i given the length L: the wall at its end (edge i+1) moves, as when the tape is read */
  function edgeLenPts(pts, i, L) {
    const p = G.ccw(pts), n = p.length, e = G.edge(p, i), nx = G.edge(p, (i + 1) % n);
    const k = e.d[0] * nx.n[0] + e.d[1] * nx.n[1];
    if (Math.abs(k) > 0.15) return stretchPts(p, (i + 1) % n, (L - e.len) * k);
    const out = p.map((v) => v.slice());
    out[(i + 1) % n] = [e.a[0] + e.d[0] * L, e.a[1] + e.d[1] * L];
    return G.round(out);
  }
  const isRect = (pts) => {
    if (!pts || pts.length !== 4) return false;
    const p = G.ccw(pts);
    for (let i = 0; i < 4; i++) { const a = G.edge(p, i), b = G.edge(p, (i + 1) % 4); if (Math.abs(a.d[0] * b.d[0] + a.d[1] * b.d[1]) > 0.01) return false; }
    return true;
  };

  /* how far a block's outline is from the walls of what it stands on (the inside face of the
     parapet when there is one): the nearest wall, and the nearest one across from it */
  function wallDists(W, w) {
    const P = w.parent ? W.by.get(w.parent) : null;
    const ref = P ? P.inner : W.house && W.house.id !== w.id ? W.house.poly : null;
    if (!ref) return [];
    return distsFrom(w.poly, ref, !!P);
  }
  /* the same for any outline against any reference outline (inside it, or outside it) */
  function distsFrom(pts, ref, inside) {
    const n = ref.length, out = [];
    for (let i = 0; i < n; i++) {
      const e = G.edge(ref, i);
      // inside the parent: the distance inward from the wall; outside (a neighbour): the gap out from our wall
      let d = Infinity;
      for (const v of pts) {
        const s = (v[0] - e.a[0]) * e.n[0] + (v[1] - e.a[1]) * e.n[1];
        d = Math.min(d, inside ? -s : s);
      }
      // only walls the block actually faces count
      let near = false;
      for (const v of pts) { const t = (v[0] - e.a[0]) * e.d[0] + (v[1] - e.a[1]) * e.d[1]; if (t > -2000 && t < e.len + 2000) { near = true; break; } }
      if (near) out.push({ i, d: Math.round(d), e, inside });
    }
    if (!inside) {
      // a building outside ours: the gap to the one wall of ours it faces
      const best = out.filter((x) => x.d > -50).sort((a, b) => a.d - b.d)[0];
      return best ? [best] : [];
    }
    out.sort((a, b) => a.d - b.d);
    const first = out[0];
    if (!first) return [];
    const second = out.find((x) => Math.abs(x.e.d[0] * first.e.d[0] + x.e.d[1] * first.e.d[1]) < 0.5);
    return second ? [first, second] : [first];
  }

  const HOW_ERR = { tape: 20, laser: 10, typed: 50, floors: 500, phone: 400, traced: 300, finger: 600 };

  RP.plan = { SETTINGS, KINDS, LITRES, TREES, LEAVES, TOWERS, treeOf, towerOf, panelSize, parOf, kindOf, makeBlock, newPlan, samplePlan, normalise, world, outline, heightOf, floorHOf, descendants, moveBy, turnBy, stretchPts, edgeLenPts, isRect, wallDists, distsFrom, newId, clone, mergeDeep, HOW_ERR };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.plan;
})(typeof globalThis !== 'undefined' ? globalThis : this);
