/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* How to use, inside the app: the work in five steps, and worked examples. Each example starts from
   the sketch made on paper at the site (walls, what stands on the roof, what stands around it), lists
   the taps that turn it into the model, and opens the finished plan to try. An example is a plan built
   by code, so the sketch, the steps and the plan always agree. */
(function (root) {
  const RP = root.RP, A = RP.app, PL = RP.plan;
  const { h, ic, sheet, toast } = RP.ui;
  const GD = (RP.guide = {});
  const bold = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');

  function base(o) {
    const p = PL.newPlan(A.S, Object.assign({ floors: 2, faces: 180, measured: true }, o));
    p.site.customer = 'Example: ' + o.name;
    p.site.address = 'Agra';
    const H = p.blocks[0];
    const add = (kind, at, q) => { const b = PL.makeBlock(p, kind, at, q); p.blocks.push(b); return b; };
    const box = (kind, x0, x1, y0, y1, hh, on) => add(kind, [(x0 + x1) / 2, (y0 + y1) / 2], { on: on || H.id, l: x1 - x0, w: y1 - y0, h: hh });
    return { p, H, add, box };
  }

  const EXAMPLES = [
    {
      id: 'simple', title: 'A simple roof, 3 kW', about: 'A rectangle with a mumty and a tank. The usual house.',
      steps: [
        'On the roof, measure the four walls, the parapet height, and the mumty: its length, width, height and how far it is from two walls.',
        '**New plan**: enter the house size 7,600 × 12,200, the floors, and the side the front faces. Tap **Start**.',
        '**Build**, tap the house, **Parapet**: 900.',
        '**Add**, **Mumty**: enter 3,000 × 2,700 × 2,400. Hold it and drag it to its corner, then enter **From wall 3** and **From wall 4**.',
        'Look at the mumty, **Add**, **Tank**: it is placed on the mumty.',
        '**Solar**, **3 kW**. The app places the set where the sun is best. **Fit check** lists every set that fits.',
        'Tap the table. **Blocks to wall** sets exact distances. **Column positions** gives every civil block from two walls.',
        '**Share**, **Design PDF**: check the pages, then **Share PDF**.',
      ],
      build() {
        const { p, H, box, add } = base({ name: 'simple roof', l: 7600, w: 12200 });
        H.par = { h: 900, t: 150 };
        const m = box('mumty', 0, 3000, 9500, 12200, 2400);
        add('tank', [1500, 10850], { on: m.id });
        p.solar.target = { kw: 3 };
        return p;
      },
    },
    {
      id: 'tight', title: 'A tight roof: what fits', about: 'A narrow roof with two mumties, a duct and AC units. Fit check gives the answer before a size is promised.',
      steps: [
        'Sketch the roof as the team does today: every wall, each mumty with its height, the duct, the AC units, and the parapet.',
        '**New plan**: 4,380 × 12,810. Here the front faces north, so the panels will face the far end.',
        '**Build**: **Parapet** 700, thickness 130. Add both mumties, the duct and the AC units with their sizes. Drag each to its place and enter its distance from two walls.',
        '**Solar**, **Fit check**. Facing south, the 3 kW set fits with a small margin. The 4 kW and 5 kW sets do not: the reason and the missing mm are shown.',
        'Tap the 3 kW row to place it. A small margin means the marking on the roof must be exact.',
        'If nothing fits facing south, try the other **Facing** chips. An overhang past the house is always shown in mm, never hidden.',
      ],
      build() {
        const { p, H, box } = base({ name: 'tight roof', l: 4380, w: 12810, faces: 0, floors: 1 });
        H.par = { h: 700, t: 130 };
        box('mumty', 2670, 4380, 6320, 12810, 2300); box('mumty', 3130, 4380, 4950, 6320, 2280);
        const d = box('duct', 0, 1200, 2320, 4040, 0); d.kerb = 550;
        box('ac', 0, 900, 1920, 2320, 550); box('ac', 0, 1100, 12310, 12810, 600);
        p.solar.target = { kw: 3 };
        return p;
      },
    },
    {
      id: 'shape', title: 'A roof that is not a rectangle', about: 'An L shape, drawn wall by wall. No angle is ever asked.',
      steps: [
        'Walk round the roof from the front left corner and note each wall in order: its direction and its length.',
        '**New plan**, **Start with a custom outline**.',
        'Pick the direction of wall 1, enter its length, then the next wall, and so on: right 9,000, up 6,000, left 4,000, up 5,000, left 5,000.',
        '**Close**: the app calculates the last wall (11,000). Check that number with the tape.',
        'For a slanted wall tap **Slanted**, tap roughly where it ends and enter its length. The app then asks for one diagonal to fix the corners.',
        '**Use this shape**. Any room, mumty or neighbour can be drawn the same way from its card, **Draw**.',
      ],
      build() {
        const { p, H, box } = base({ name: 'L shaped roof', l: 9000, w: 11000 });
        H.pts = [[0, 0], [9000, 0], [9000, 6000], [5000, 6000], [5000, 11000], [0, 11000]];
        H.m = {};
        H.par = { h: 900, t: 150 };
        box('mumty', 0, 2600, 8400, 11000, 2400);
        p.solar.target = { kw: 4 };
        return p;
      },
    },
    {
      id: 'around', title: 'Neighbours, a tree and a mobile tower', about: 'What stands around the roof decides the shade. Heights matter more than anything else.',
      steps: [
        'For every taller thing around the roof note three numbers: its height (or its floors), its gap to our wall, and which side it is on.',
        '**Add**, **Around**, **Neighbour**: drag it to its side, enter its size and floors. A typed height is better than counted floors.',
        '**Tree**: enter its height and crown width. **Shape**: round, tall and narrow, wide, or palm. **Trunk**: where the leaves begin. **Leaves**: dense or thin.',
        '**Mobile tower**: height, base width, and the type. A lattice casts a thin net of shadow. A single pole casts a full narrow one.',
        '**Sun**: move the time on 21 December and watch the shadows cross the roof. The **sun score** counts the whole year.',
        '**Solar**: the app keeps the panels out of the winter shade where the roof allows.',
        'The design PDF lists every object with its height above our roof and its gap.',
      ],
      build() {
        const { p, H, add } = base({ name: 'shade around the roof', l: 9000, w: 12000 });
        H.par = { h: 900, t: 150 };
        const n = add('neighbour', [13500, 6000], { l: 8000, w: 12000, floors: 3 });
        n.pts = [[9500, 0], [17500, 0], [17500, 12000], [9500, 12000]]; n.par = { h: 900, t: 150 }; n.how = 'floors';
        const t1 = add('tree', [2500, -3500], { d: 2400, h: 10000 }); t1.form = 'tall'; t1.trunk = 600;
        const t2 = add('tree', [-4500, 3000], { d: 8000, h: 9000 }); t2.form = 'wide'; t2.trunk = 3500;
        add('tower', [6500, -9000], { h: 30000 });
        p.solar.target = { kw: 5 };
        return p;
      },
    },
    {
      id: 'joined', title: '6 kW: two 3 kW sets joined', about: 'Bigger systems are made from sets. Two sets are joined by their purlins into one table.',
      steps: [
        '**Solar**, **6 kW** with the **580 W** panel: 11 panels. The app joins two 3 kW sets into one table: the purlins lap 150 mm and are bolted.',
        'The table has 12 places for the 11 panels. The empty place is in the middle of the front row. App settings (on Home), Placing the panels, **Empty places on a set**, changes this.',
        'With a 600 W or bigger panel, 6 kW is 10 panels: the app puts them on one 5 kW set, with no place empty.',
        '**Sets** lists the other ways, such as two separate 3 kW tables where the roof has room in two places.',
        'Tap the table, **Remove panels**: tap a panel to remove it, tap the empty place to add it back.',
        '**Column positions** shows all eight columns. The two sets stand 1,300 apart at the joint.',
        'Hold the table to move it. If the joined table does not fit, the app uses separate tables and says so.',
      ],
      build() {
        const { p, H, box } = base({ name: '6 kW joined sets', l: 9000, w: 14000 });
        H.par = { h: 900, t: 150 };
        box('mumty', 0, 3000, 11300, 14000, 2400);
        const x = RP.kit.panelById(A.S.panels, 'waaree-144');
        if (x) Object.assign(p.solar, { panel: x.id, watt: 580, L: x.L, W: x.W, T: x.T });
        p.solar.target = { kw: 6 };
        return p;
      },
    },
  ];
  GD.EXAMPLES = EXAMPLES;
  GD.plan = (id) => { const e = EXAMPLES.find((x) => x.id === id); if (!e) return null; const p = e.build(); p.id = 'example-' + e.id; return p; };

  const FLOW = [
    '**Measure and sketch** on paper as now: walls, parapet, everything on the roof, everything taller around it.',
    '**New plan**: the house size or its outline, the floors, the side the front faces.',
    '**Build**: add what stands on the roof and around it. Every size is entered in mm. Hold a thing to move it.',
    '**Solar**: pick the system size and the panel. The app places the sets. **Fit check** shows what fits.',
    '**Share**: the design PDF with every view, the picture, the message and the plan file.',
  ];

  GD.open = function () {
    sheet({ title: 'How to use', sub: 'The work in five steps, then worked examples you can open.', tall: true, content: (api) => [
      h('ol', { class: 'gd-steps' }, FLOW.map((s) => h('li', { html: bold(s) }))),
      h('div', { class: 'lbl', text: 'Worked examples' }),
      h('div', { class: 'g' }, EXAMPLES.map((e) => h('button', { class: 'kv', onclick: () => { api.close(); GD.example(e.id); } }, h('span', { class: 'k' }, e.title, h('small', { text: e.about })), h('span', { class: 'vv', html: RP.ui.icon('chev', 18) })))),
      h('p', { class: 'hint', text: 'Opening an example adds it to the plans on this phone. Change anything in it: it is only an example.' }),
    ] });
  };
  GD.example = function (id) {
    const e = EXAMPLES.find((x) => x.id === id);
    if (!e) return;
    const p = GD.plan(id);
    let fig = null;
    // the paper is as tall as the roof asks: a long narrow roof gets a tall sheet
    const H = p.blocks[0], bb = RP.geo.bbox(H.pts), tall = Math.max(0.62, Math.min(1.35, (bb[3] - bb[1] + 4000) / (bb[2] - bb[0] + 4000)));
    try { fig = RP.doc.sketch(p, 760, Math.round(760 * tall)).toDataURL('image/png'); } catch (err) { console.log('ROOFAPP error guide sketch ' + (err && err.stack)); }
    sheet({ title: e.title, sub: e.about, tall: true, content: (api) => [
      h('div', { class: 'lbl', text: 'The sketch from the site' }),
      fig ? h('img', { class: 'gd-fig', src: fig, alt: 'Sketch of the roof with its measurements' }) : null,
      h('div', { class: 'lbl', text: 'In the app' }),
      h('ol', { class: 'gd-steps' }, e.steps.map((s) => h('li', { html: bold(s) }))),
      h('div', { class: 'acts pad' },
        h('button', { class: 'bt f bl', onclick: async () => { api.close(); await RP.store.savePlan(p); await A.openPlan(p.id); toast('Example opened. Try the steps on it.'); } }, ic('house', 18), 'Open this example'),
        h('button', { class: 'bt tn bl', onclick: () => { api.close(); GD.open(); } }, 'All examples')),
    ] });
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
