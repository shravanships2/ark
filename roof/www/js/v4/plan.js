/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Plan data: defaults, the sample plan, item types, panel and structure sizes, upgrade of old plans. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const num = (v) => typeof v === 'number' && isFinite(v);

  /* block: a room or floor with its own roof (things can stand on it, panels can go on it).
     cut: no roof there (open area) or roof kept free; nothing is built there. */
  const OBSTACLE_TYPES = {
    stair: { label: 'Stair room (mumty)', short: 'Stair room', block: true, l: 10, w: 8, h: 8, parapet: 0 },
    floor: { label: 'Upper floor / room', short: 'Upper floor', block: true, l: 20, w: 15, h: 10, parapet: 3 },
    tank: { label: 'Water tank, round', short: 'Tank', round: true, l: 3.75, w: 3.75, h: 4.5 },
    tanksq: { label: 'Water tank, square', short: 'Tank', l: 4, w: 4, h: 4 },
    ac: { label: 'AC outdoor unit', short: 'AC', l: 3, w: 1.5, h: 2.5 },
    heater: { label: 'Solar water heater', short: 'Water heater', l: 6, w: 5, h: 5 },
    lift: { label: 'Lift room', short: 'Lift room', block: true, l: 8, w: 8, h: 10, parapet: 0 },
    // sheds: a roof on posts. The tin shed has a tin sheet on a pipe frame; the tattar a bamboo or
    // reed mat, sometimes with a tin sheet on top (item.tin). item.closed: the sides are walled in.
    tinshed: { label: 'Tin shed (on posts)', short: 'Tin shed', shed: 'tin', l: 12, w: 10, h: 8 },
    tattar: { label: 'Tattar (bamboo shade)', short: 'Tattar', shed: 'mat', l: 10, w: 8, h: 7 },
    // pots: a number of flower pots (gamle) side by side in one or two rows; l and w follow from
    // the count, the rows and the pot size (dia); h is the pot with its plant
    pots: { label: 'Pots (gamle)', short: 'Pots', pots: true, l: 5, w: 1.5, h: 3, count: 3, rows: 1, dia: 1.5 },
    keep: { label: 'Keep free (family use)', short: 'Keep free', l: 10, w: 8, h: 0, cut: true, keep: true },
    cutout: { label: 'Open area (no roof)', short: 'Open area', l: 10, w: 10, h: 0, cut: true },
    other: { label: 'Other', short: 'Other', l: 3, w: 3, h: 3 },
  };
  const TYPE_ORDER = ['stair', 'floor', 'tank', 'tanksq', 'ac', 'heater', 'tinshed', 'tattar', 'pots', 'lift', 'keep', 'cutout', 'other'];
  const POT_GAP = 0.25; // 3 inches between pots
  /* Pots side by side: how many in a row, and the area they take (l along the rows, w across;
     a turned item runs its rows top to bottom). */
  function potsLayout(o) {
    const t = OBSTACLE_TYPES.pots;
    const n = Math.max(1, Math.min(60, Math.round(num(o.count) ? o.count : t.count)));
    const rows = Math.max(1, Math.min(2, Math.round(num(o.rows) ? o.rows : t.rows), n));
    const d = num(o.dia) && o.dia > 0.3 ? o.dia : t.dia;
    const per = Math.ceil(n / rows);
    const a = per * d + (per - 1) * POT_GAP, b = rows * d + (rows - 1) * POT_GAP;
    return { n, rows, per, d, gap: POT_GAP, l: o.turned ? b : a, w: o.turned ? a : b };
  }

  // Typical round plastic tanks (diameter, height in feet). Staff should still measure.
  const TANK_SIZES = [
    { litres: 500, dia: 3, h: 3.5 },
    { litres: 1000, dia: 3.75, h: 4.5 },
    { litres: 1500, dia: 4.25, h: 4.75 },
    { litres: 2000, dia: 4.75, h: 5 },
  ];

  // Structure legs: front (lower edge side) x back (higher edge side), feet.
  const LEGS = { elevated: [[4, 6], [6, 8], [8, 10]], low: [[1, 3]] };

  const WATTS = [540, 550, 555, 575, 580, 590, 600, 605, 610, 615, 620, 625, 700, 705, 710, 720];
  function panelDims(watt) {
    if (watt < 595) return [2278, 1134];
    if (watt < 640) return [2382, 1134];
    return [2384, 1303];
  }

  const DEFAULT_SETTINGS = {
    company: {
      name: 'ST Green Energy',
      tagline: 'Solar Done Right',
      address: 'HIG/B-175, Shastripuram, Agra',
      phones: '97626 69501 · 97600 18973',
    },
    locations: [
      { name: 'Agra', lat: 27.18, lon: 78.01 },
      { name: 'Mathura', lat: 27.49, lon: 77.67 },
    ],
    tz: 5.5,
    unitsPerKwp: 1500,
    developedBy: 'Shravan Chaudhary',
    developedBySize: 'm',
    developedByColor: '#9AA096',
    theme: 'premium',
    defaultTime: 10,
    sunDay: '12-21',
    snapTimes: null,
    executives: [],
    linkBase: '',
    pdfPages: { generation: true, score: true, legs: false },
    // the 3D model: 'plain' (as it always was) or 'textured' (subtle plaster, concrete and ground
    // grain); the supports under the structures shown or not
    look3d: 'plain',
    supports3d: true,
    // a system dragged by hand may come this close to the parapet (the automatic layout keeps the
    // Gap from walls of step 5)
    moveWallGap: 0.5,
    settingsRev: 1,
    guideLang: 'both',
    whatsapp: {
      countryCode: '91',
      allCaption: '*Namaste {name} ji* 🌞\n\nYour rooftop solar plan is ready 🙌🏻\n\n📄 PDF: your roof layout, sun and shade, generation month by month\n🎥 Video: the sun moving over your own roof on {date}\n🏠 3D roof, open on your phone: {link}\n\n{panels} panels · {kwp} kWp · about {units} units a year (estimate)\n{expert} will walk you through it. Questions? Call {phone}.',
      pdfCaption: '*Namaste {name} ji* 🌞\n\nYour rooftop solar layout is ready 🙌🏻\n\n📐 {panels} panels · {kwp} kWp · about {units} units a year (estimate)\n☀️ Checked for shade on 21 Dec, 9 am to 3 pm\n\nThe PDF shows your own roof with the panels and the sun. {expert} will walk you through it. Questions? Call {phone}.',
      videoCaption: '*Namaste {name} ji* 🌞\n\nWatch the sun move over your own roof, sunrise to sunset on {date} 🎥\n\n{panels} panels · {kwp} kWp · in 3D, on your roof\n\n{expert} will walk you through it. Questions? Call {phone}.',
      linkCaption: '*Namaste {name} ji* 🌞\n\nYour roof in 3D, on your phone 🏠\n{link}\n\nTurn it with a finger, press play and watch the sun move over your own roof. {panels} panels · {kwp} kWp.\n\n{expert} will walk you through it. Questions? Call {phone}.',
    },
    floorHeight: 10,
    neighbourParapet: 3,
    walkGap: 2,
    backup: { clientId: '', clientSecret: '', folder: '', afterShare: true, driveFolder: 'ST Green Roof Plans' },
    checkFrom: 9,
    checkTo: 15,
    maxSpotShade: 0.1,
    panels: {
      watt: 580, mount: 'elevated', front: 6, back: 8, tiltMode: 'legs', tilt: 15,
      orient: 'portrait', high: 2, facing: 'walls', facingDeg: 180,
      edgeGap: 1, obsGap: 1.5, rowGap: null, tableMax: null, tableGap: 2, onMain: true,
      push: null, rowsFrom: 'front', joinLegs: 1,
    },
  };

  /* Settings saved by an older version: a new default reaches the PC once, then the owner's own
     choice stands. Rev 1 (3.6): the credit carries the full name; new plans start with two rows
     of panels on one structure. */
  const SETTINGS_REV = 1;
  function migrateSettings(saved) {
    const s = saved && typeof saved === 'object' ? JSON.parse(JSON.stringify(saved)) : {};
    const rev = num(s.settingsRev) ? s.settingsRev : 0;
    if (rev >= SETTINGS_REV) return { settings: s, changed: false };
    if (s.developedBy === 'Shravan') s.developedBy = 'Shravan Chaudhary';
    s.panels = Object.assign({}, s.panels || {}, { high: 2 });
    s.settingsRev = SETTINGS_REV;
    return { settings: s, changed: true };
  }

  const uid = (p) => p + Math.random().toString(36).slice(2, 8);
  /* Walls from a list of lengths (all right turns, none slanted), e.g. a rectangle [38, 28, 38, 28]. */
  const wallsFrom = (lens, turns, slanted) => lens.map((len, i) => ({ len: num(len) && len > 0 ? len : null, turn: turns && turns[i] === 'L' ? 'L' : 'R', slanted: !!(slanted && slanted[i]), angle: null, m: num(len) && len > 0 }));
  const clone = (x) => JSON.parse(JSON.stringify(x));

  function merge(base, over) {
    if (over == null || typeof over !== 'object' || Array.isArray(over)) return over === undefined ? base : over;
    const out = Array.isArray(base) ? base.slice() : Object.assign({}, base);
    for (const k of Object.keys(over))
      out[k] = base && base[k] && typeof base[k] === 'object' && !Array.isArray(base[k]) ? merge(base[k], over[k]) : over[k];
    return out;
  }

  /* The day a new plan opens on (Settings › Sun and shade; 21 December unless changed). */
  function sunDayOf(S) {
    const key = (S && S.sunDay) || '12-21';
    if (key === 'today') { const t = new Date(); return { month: t.getMonth() + 1, day: t.getDate() }; }
    const p = String(key).split('-').map(Number);
    return p.length === 2 && p[0] >= 1 && p[0] <= 12 && p[1] >= 1 && p[1] <= 31 ? { month: p[0], day: p[1] } : { month: 12, day: 21 };
  }

  function newPlan(settings) {
    const S = settings || DEFAULT_SETTINGS;
    const loc = S.locations[0];
    const P = merge(DEFAULT_SETTINGS.panels, S.panels || {});
    const d = panelDims(P.watt);
    const now = new Date().toISOString();
    const SD = sunDayOf(S);
    return {
      version: 7,
      id: 'plan-' + now.slice(0, 10).replace(/-/g, '') + '-' + Math.random().toString(36).slice(2, 7),
      created: now,
      updated: now,
      site: { customer: '', mobile: '', address: '', city: loc.name, lat: loc.lat, lon: loc.lon, notes: '', executive: '' },
      // walls: the walk round the roof, clockwise from the front-left corner. Each wall: its length
      // (null = worked out), the turn at its end ('R' outer corner, 'L' inner corner) and whether it
      // is slanted (then its direction is worked out). aFaces: compass reading facing the front (wall 1).
      // mode: 'rect' (two lengths) or 'any' (the walk, typed or drawn). A drawn wall also keeps its angle.
      roof: { mode: 'rect', walls: [{ len: null, turn: 'R', slanted: false }, { len: null, turn: 'R', slanted: false }, { len: null, turn: 'R', slanted: false }, { len: null, turn: 'R', slanted: false }], floors: null, parapet: null, parapetThick: 0.75, aFaces: null, gateWall: 0, gateAt: null },
      obstacles: [],
      around: [],
      // the system size: in kW, or as a number of panels (whichever was typed last; the other is null)
      panels: Object.assign({ targetKw: null, targetPanels: null, lenMm: d[0], widMm: d[1] }, clone(P)),
      layout: { mode: 'auto', selected: [], sig: '', shift: {} },
      rev: 0,
      view: { month: SD.month, day: SD.day, time: num(S.defaultTime) && S.defaultTime >= 6 && S.defaultTime <= 19 ? S.defaultTime : 10, shadows: true, score: false },
    };
  }

  function samplePlan(settings) {
    const p = newPlan(settings);
    p.id = 'sample';
    p.site.customer = 'Sample house (example)';
    p.site.address = 'Example: 2-floor house, Shastripuram';
    p.site.notes = 'Example plan to show how the planner works. Make a new plan for a real customer.';
    p.roof = { mode: 'rect', walls: wallsFrom([38, 28, 38, 28]), floors: 2, parapet: 3, parapetThick: 0.75, aFaces: 350 };
    p.obstacles = [
      { id: 'o1', type: 'stair', on: 'main', x: 0, y: 0, l: 11, w: 9, h: 8, parapet: 0, panels: false, chajja: 1.5 },
      { id: 'o2', type: 'tank', on: 'o1', x: 2, y: 2, l: 3.75, w: 3.75, h: 4.5 },
      { id: 'o3', type: 'ac', on: 'main', x: 33, y: 0.5, l: 3, w: 1.5, h: 2.5 },
    ];
    p.around = [
      { id: 'n1', kind: 'building', wall: 1, gap: 0, along: 0, len: 28, floors: 3 },
      { id: 't1', kind: 'tree', wall: 2, gap: 12, along: 30, dia: 14, height: 32 },
    ];
    p.panels.targetKw = 5;
    return p;
  }

  /* Opens plans made by older versions: v1 stored the lowest edge height and the tilt. */
  function upgrade(p, settings) {
    const out = merge(newPlan(settings), p || {});
    out.obstacles = Array.isArray(p && p.obstacles) ? p.obstacles.map((o) => Object.assign({ on: 'main' }, o)) : [];
    out.around = Array.isArray(p && p.around) ? p.around : [];
    if (!out.layout || !Array.isArray(out.layout.selected)) out.layout = { mode: 'auto', selected: [], sig: '' };
    if (!out.layout.shift || typeof out.layout.shift !== 'object') out.layout.shift = {};
    if (!num(out.rev)) out.rev = 0;
    if (!p || !p.version || p.version < 2) {
      const old = (p && p.panels) || {};
      const P = out.panels;
      P.mount = old.mount === 'low' ? 'low' : 'elevated';
      P.front = P.mount === 'elevated' ? (num(old.height) ? old.height : 6) : num(old.lowHeight) ? old.lowHeight : 1;
      P.tiltMode = 'degrees';
      P.tilt = num(old.tilt) ? old.tilt : 15;
      P.back = null;
      P.facing = old.facing === 'south' ? 'south' : 'walls';
      P.high = Math.max(1, Math.min(4, old.high | 0 || 1));
      if (P.onMain == null) P.onMain = true;
    }
    const raw = (p && p.roof) || {};
    const r = out.roof;
    const ver = (p && num(p.version)) ? p.version : 1;
    if (ver < 6) {
      // Up to v2.3 the roof was a rectangle or a shape made from four walls A, B, C, D. Turn that into
      // the walk: wall 1 = A (front), 2 = B (right), 3 = C (back), 4 = D (left).
      const L = { a: num(raw.a) ? raw.a : null, b: num(raw.b) ? raw.b : null, c: num(raw.c) ? raw.c : null, d: num(raw.d) ? raw.d : null };
      let lens = [L.a, L.b, L.c, L.d], slanted = [false, false, false, false];
      if (raw.shape === 'slant' && ['A', 'B', 'C', 'D'].includes(raw.slant)) {
        const k = ['A', 'B', 'C', 'D'].indexOf(raw.slant);
        lens[k] = null; slanted[k] = true;
      } else if (!raw.shape || raw.shape === 'rect' || raw.shape === 'quad' || ver === 5) {
        const tol = 0.5;
        const have = lens.filter((v) => v != null).length;
        if (have === 3) { const k = lens.indexOf(null); slanted[k] = true; }
        else if (have === 4 && (Math.abs(L.a - L.c) > tol || Math.abs(L.b - L.d) > tol)) {
          // one slanted wall when three square walls explain the tape, else both sides (or front and back)
          const guess = [Math.hypot(L.c, L.b - L.d), Math.hypot(L.c - L.a, L.d), Math.hypot(L.a, L.b - L.d), Math.hypot(L.c - L.a, L.b)];
          let best = -1, err = tol;
          guess.forEach((g, k) => { const e = Math.abs(g - lens[k]); if (e <= err) { err = e; best = k; } });
          if (best >= 0) slanted[best] = true;
          else if (Math.abs(L.a - L.c) >= Math.abs(L.b - L.d)) { slanted[1] = true; slanted[3] = true; } else { slanted[0] = true; slanted[2] = true; }
        } else if (have === 4) { lens = [L.a, L.b, L.a, L.b]; }
      }
      r.walls = wallsFrom(lens, null, slanted);
      // positions of items on the main roof: from the straight walls, as the old shapes measured them
      const fx = slanted[3] && !slanted[1], fy = slanted[0] && !slanted[2];
      for (const o of out.obstacles) {
        if (!o.on || o.on === 'main') { o.rx = fx ? 1 : null; o.ry = fy ? 2 : null; }
        if (o.chajja == null) o.chajja = 0;
      }
      // neighbours and trees: along a wall, measured from the corner where that wall starts
      // (walking clockwise). Walls 3 and 4 used to be measured from the other end.
      const wallLen = (k) => lens[k] != null ? lens[k] : lens[(k + 2) % 4] != null ? lens[(k + 2) % 4] : 0;
      for (const n of out.around) {
        const k = ['A', 'B', 'C', 'D'].indexOf(n.side);
        n.wall = k >= 0 ? k : 0;
        if ((k === 2 || k === 3) && num(n.along)) n.along = Math.max(0, wallLen(k) - n.along - (n.kind === 'building' && num(n.len) ? n.len : 0));
        delete n.side;
      }
      // the compass used to be read along the Side B or D wall (v2.1: the straight one, D when B
      // slanted); v2.3 onwards it is read facing the front
      if (ver < 5 && num(r.aFaces) && raw.shape && raw.shape !== 'rect' && RP.model) {
        const wall = ['B', 'D'].includes(raw.compassWall) ? raw.compassWall : raw.shape === 'slant' && (raw.slant || 'B') === 'B' ? 'D' : 'B';
        const shp = RP.model.outline(r);
        if (shp.walls) r.aFaces = RP.model.readingToFacing(r.aFaces, shp, wall === 'D' ? 3 : 1);
      }
      // the lowest legs on a room the structure continues over: one number for the plan now
      const jl = out.obstacles.filter((o) => o.join && num(o.joinLegs) && o.joinLegs > 0).map((o) => o.joinLegs);
      if (jl.length) out.panels.joinLegs = Math.max(...jl);
    }
    if (!Array.isArray(r.walls) || r.walls.length < 3) r.walls = wallsFrom([null, null, null, null]);
    for (const w of r.walls) { if (!num(w.angle)) w.angle = null; if (w.m == null) w.m = w.len != null; }
    if (ver < 7) r.mode = r.walls.length === 4 && r.walls.every((w) => !w.slanted && w.turn !== 'L') ? 'rect' : 'any';
    if (!['rect', 'any'].includes(r.mode)) r.mode = 'any';
    if (typeof out.site.executive !== 'string') out.site.executive = '';
    if (!num(r.gateWall) || r.gateWall < 0) r.gateWall = 0;
    if (!num(r.gateAt) || r.gateAt < 0) r.gateAt = null;
    if (out.view && typeof out.view.score !== 'boolean') out.view.score = false;
    for (const k of ['shape', 'slant', 'diagFrom', 'compassWall', 'a', 'b', 'c', 'd', 'diag']) delete r[k];
    for (const o of out.obstacles) { if (o.join && o.panels) o.panels = false; delete o.joinLegs; if (o.chajja == null) o.chajja = 0; }
    out.version = 7;
    return out;
  }

  RP.plan = { OBSTACLE_TYPES, TYPE_ORDER, potsLayout, POT_GAP, TANK_SIZES, LEGS, WATTS, panelDims, DEFAULT_SETTINGS, SETTINGS_REV, migrateSettings, newPlan, samplePlan, upgrade, merge, uid, clone, wallsFrom };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.plan;
})(typeof globalThis !== 'undefined' ? globalThis : this);
