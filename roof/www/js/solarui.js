/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The Solar tab: the size of the system, the panel, the structure, the panels placed by
   themselves or by hand; and the card of a picked table: columns, rows, legs, facing, distances
   from the walls, panels left out, move all, copy, delete. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, PL = RP.plan, SO = RP.solar, G = RP.geo, U = RP.units, R = RP.report;
  const { h, icon, ic, sheet, toast, pick, pad } = RP.ui;
  const P = (RP.solarui = {});
  const WATTS = [540, 545, 550, 580, 590, 600, 610, 620];
  const cell = (label, value, onclick, cls) => h('button', { class: 'cd' + (cls ? ' ' + cls : ''), onclick }, h('small', { text: label }), typeof value === 'string' ? h('b', { text: value }) : value);
  const structName = (st) => { const k = SO.STRUCTURES.find((x) => x.kind === st.kind && Math.abs(x.front - st.front) < 30 && Math.abs(x.back - st.back) < 30); return k ? k.label : (st.kind === 'low' ? 'Low ' : 'Raised ') + U.ft(st.front) + ' × ' + U.ft(st.back); };

  P.tray = function (t) {
    const st = A.state, p = st.plan, res = st.res, s = p.solar;
    const tg = s.target;
    const chips = h('div', { class: 'row' });
    for (const kw of [2, 3, 4, 5, 6, 8, 10]) chips.appendChild(h('button', { class: 'chip' + (tg && tg.kw === kw ? ' on' : ''), text: kw + ' kW', onclick: () => setTarget({ kw }) }));
    const other = tg && tg.panels ? tg.panels + ' panels' : tg && tg.kw && ![2, 3, 4, 5, 6, 8, 10].includes(tg.kw) ? tg.kw + ' kW' : 'Other';
    chips.appendChild(h('button', { class: 'chip' + (other !== 'Other' ? ' on' : ''), text: other, onclick: otherSize }));
    chips.appendChild(h('button', { class: 'chip' + (!tg ? ' on' : ''), text: 'All that fit', onclick: () => setTarget(null) }));
    t.appendChild(chips);
    // the numbers
    const sh = res.shade;
    const wg = h('div', { class: 'wg four' },
      h('div', { class: 'w' }, h('b', { class: 'num', text: String(res.count) }), h('span', { text: res.want !== Infinity && res.count !== res.want ? 'panels of ' + res.want : 'panels' })),
      h('div', { class: 'w' }, h('b', { class: 'num', text: (Math.round(res.kwp * 100) / 100).toString() }), h('span', { text: 'kW' })),
      h('div', { class: 'w' }, h('b', { class: 'num', text: res.units != null ? U.num(Math.round(res.units / 10) * 10) : '…' }), h('span', { text: 'units a year*' })),
      h('div', { class: 'w' + (sh && sh.decPanels ? ' gold' : '') }, h('b', { class: 'num', text: sh ? Math.round(sh.score * 100) + '%' : '…' }), h('span', { text: 'sun score' })));
    t.appendChild(wg);
    // panel, structure, facing, steel, wall gap
    const S = s.structure;
    t.appendChild(h('div', { class: 'row', style: { marginTop: '8px' } },
      cell('Panel', s.watt + ' W', panelSheet),
      cell('Structure', structName(S) + ', ' + S.rows + (S.rows === 1 ? ' row' : ' rows'), structureSheet),
      cell('Facing', s.facing === 'south' ? 'Exact south' : 'Along walls', () => setSolar((x) => { x.facing = x.facing === 'south' ? 'walls' : 'south'; }, true)),
      cell('Steel', S.steel === 'hdg' ? 'Hot dip' : 'GI', () => setSolar((x) => { x.structure.steel = x.structure.steel === 'hdg' ? 'gi' : 'hdg'; })),
      cell('Wall gap', A.len(s.wallGap != null ? s.wallGap : A.S.wallGap), wallGap)));
    t.appendChild(h('div', { class: 'btns' },
      h('button', { class: 'bt f', onclick: () => A.placePanels() }, ic('wand', 18), st.busy ? 'Placing…' : 'Place again'),
      h('button', { class: 'bt tn', onclick: () => P.addTable() }, ic('plus', 18), 'Add a table')));
    const ours = res.tables.filter((g) => g.ours);
    if (ours.length) {
      t.appendChild(h('div', { class: 'tlbl', text: (s.mode === 'hand' ? 'Placed by hand' : 'Placed by the app') + ' · tap one to move it' }));
      t.appendChild(h('div', { class: 'row' }, ours.map((g) => h('button', { class: 'tile' + (g.fit.ok ? '' : ' bad'), onclick: () => A.select({ kind: 'table', id: g.id }) }, ic('panel', 22), h('span', { text: g.name }), h('small', { text: g.count + ' · ' + g.rows + '×' + g.cols })))));
    }
    t.appendChild(h('p', { class: 'hint', html: '*Estimate. <b>Hold</b> a table to move it. Changing the size places the panels again.' }));
  };

  function setTarget(tg) {
    A.change((p) => { p.solar.target = tg; }, { placeAgain: true });
  }
  function otherSize() {
    pick({ title: 'Size of the system', options: [{ label: 'In kW', icon: 'sun', value: 'kw' }, { label: 'A number of panels', icon: 'panel', value: 'n' }], onPick: (v) => {
      const s = A.state.plan.solar;
      if (v === 'kw') pad({ kind: 'num', unit: 'kW', title: 'System size', value: s.target && s.target.kw, min: 0.5, max: 500, onDone: (x) => setTarget({ kw: Math.round(x * 100) / 100 }) });
      else pad({ kind: 'int', unit: 'panels', title: 'How many panels', value: s.target && s.target.panels, min: 1, max: 2000, onDone: (x) => setTarget({ panels: x }) });
    } });
  }
  /* a change to the solar settings: on automatic the panels are placed again; by hand every table
     takes the change where it stands */
  function setSolar(fn, again) {
    const hand = A.state.plan.solar.mode === 'hand';
    A.change((p) => {
      fn(p.solar);
      const S = p.solar.structure;
      for (const t of p.tables) if (t.ours !== false) { t.front = S.front; t.back = S.back; t.kind = S.kind; t.portrait = S.portrait; if (again === 'rows') t.rows = S.rows; }
    }, { placeAgain: !hand || again === true, keepPanels: hand });
  }
  function panelSheet() {
    const s = A.state.plan.solar;
    sheet({ title: 'Panel', sub: 'Size from the datasheet, in mm.', content: (api) => [
      h('div', { class: 'chips' }, WATTS.map((w) => h('button', { class: 'chip' + (s.watt === w ? ' on' : ''), text: w + ' W', onclick: () => { api.close(); const d = PL.panelSize(w); setSolar((x) => { x.watt = w; x.L = d[0]; x.W = d[1]; }); } }))),
      h('div', { class: 'g', style: { marginTop: '12px' } },
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ kind: 'int', unit: 'W', title: 'Panel watt', value: s.watt, min: 50, max: 1000, onDone: (v) => setSolar((x) => { x.watt = v; }) }); } }, h('span', { class: 'k', text: 'Watt' }), h('span', { class: 'vv', text: s.watt + ' W' })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Panel length', value: s.L, min: 500, max: 3000, onDone: (v) => setSolar((x) => { x.L = v; }) }); } }, h('span', { class: 'k', text: 'Length' }), h('span', { class: 'vv', text: U.mm(s.L) + ' mm' })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Panel width', value: s.W, min: 300, max: 2000, onDone: (v) => setSolar((x) => { x.W = v; }) }); } }, h('span', { class: 'k', text: 'Width' }), h('span', { class: 'vv', text: U.mm(s.W) + ' mm' })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Gap between panels', value: s.gap, min: 0, max: 200, onDone: (v) => setSolar((x) => { x.gap = v; }) }); } }, h('span', { class: 'k', text: 'Gap between panels' }), h('span', { class: 'vv', text: U.mm(s.gap) + ' mm' }))),
    ] });
  }
  function structureSheet() {
    const S = A.state.plan.solar.structure;
    sheet({ title: 'Structure', sub: 'Legs: the height of the low and the high edge of the panels above the roof.', content: (api) => [
      h('div', { class: 'chips' }, SO.STRUCTURES.map((k) => h('button', { class: 'chip' + (k.kind === S.kind && Math.abs(k.front - S.front) < 30 && Math.abs(k.back - S.back) < 30 ? ' on' : ''), text: k.label, onclick: () => { api.close(); setSolar((x) => { x.structure.kind = k.kind; x.structure.front = k.front; x.structure.back = k.back; }); } }))),
      h('div', { class: 'lbl', text: 'Rows on one structure' }),
      h('div', { class: 'chips' }, [1, 2, 3].map((n) => h('button', { class: 'chip' + (S.rows === n ? ' on' : ''), text: n + (n === 1 ? ' row' : ' rows'), onclick: () => { api.close(); setSolar((x) => { x.structure.rows = n; }, 'rows'); } }))),
      h('div', { class: 'lbl', text: 'Panels' }),
      h('div', { class: 'chips' }, [['Portrait', true], ['Landscape', false]].map(([l, v]) => h('button', { class: 'chip' + (S.portrait === v ? ' on' : ''), text: l, onclick: () => { api.close(); setSolar((x) => { x.structure.portrait = v; }); } }))),
      h('div', { class: 'g', style: { marginTop: '12px' } },
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Low edge above the roof', sub: 'The front legs.', value: S.front, min: 100, max: 6000, onDone: (v) => setSolar((x) => { x.structure.front = v; x.structure.kind = v < 900 ? 'low' : 'raised'; }) }); } }, h('span', { class: 'k', text: 'Low edge (front legs)' }), h('span', { class: 'vv', text: A.lenText(S.front) })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'High edge above the roof', sub: 'The back legs.', value: S.back, min: 100, max: 8000, onDone: (v) => setSolar((x) => { x.structure.back = v; }) }); } }, h('span', { class: 'k', text: 'High edge (back legs)' }), h('span', { class: 'vv', text: A.lenText(S.back) }))),
    ] });
  }
  function wallGap() {
    const s = A.state.plan.solar;
    pad({ title: 'Gap from the wall', sub: 'From the inside face of the wall (parapet) to the edge of the panels. For this plan; the usual one is in Settings.', value: s.wallGap != null ? s.wallGap : A.S.wallGap, min: 0, max: 3000, presets: [200, 300, 450, 600].map((v) => ({ label: U.mm(v), value: v })), onDone: (v) => setSolar((x) => { x.wallGap = v; }) });
  }

  /* a new table where the person is looking, on our roof under the middle of the screen */
  P.addTable = function (theirs) {
    const st = A.state, W = st.res.W, s = SC.size();
    const hit = SC.pick(s[0] / 2, s[1] / 2, { skip: (u) => u.kind === 'table' });
    let surf = hit && hit.kind === 'block' ? W.by.get(hit.id) : null;
    while (surf && (surf.shape !== 'prism' || surf.k.item)) surf = surf.parent ? W.by.get(surf.parent) : null;
    if (!theirs && (!surf || !surf.own)) surf = W.house;
    if (!surf) { toast('Look at a roof first, then add the table.'); return; }
    let at = hit && hit.p && G.inPoly(surf.inner, hit.p[0], hit.p[1]) ? hit.p.slice(0, 2) : surf.c.slice();
    let id = null;
    A.change((p) => {
      const az = RP.layout.directions(p, surf, W)[0] || 0;
      const t = SO.makeTable(p, surf.id, at, az, theirs ? 2 : p.solar.structure.rows, theirs ? 3 : 2);
      if (theirs) { t.ours = false; t.front = 900; t.back = 1500; t.kind = 'raised'; }
      p.tables.push(t);
      if (!theirs) p.solar.mode = 'hand';
      id = t.id;
    }, { keepPanels: true });
    if (id) { A.state.tab = 'solar'; A.select({ kind: 'table', id }); }
  };

  /* ---------- the card of a picked table ---------- */
  function setTable(id, fn) {
    A.change((p) => { const t = p.tables.find((x) => x.id === id); if (!t) return; fn(t, p); if (t.ours !== false) p.solar.mode = 'hand'; }, { keepPanels: true });
  }
  P.card = function (t, g) {
    const st = A.state, p = st.plan;
    const status = g.fit.ok ? (g.dz ? 'Lifted ' + U.mm(g.dz) + ' to pass over the ' + g.fit.over.map((w) => w.label.toLowerCase()).join(' and ') : 'Fits') : g.fit.why;
    t.appendChild(h('div', { class: 'selhead' },
      h('span', { class: 'it ' + (g.fit.ok ? 'soft' : 'rd'), html: icon(g.fit.ok ? 'panel' : 'alert', 18) }),
      h('div', { class: 'm' }, h('b', { text: g.name + ' · ' + g.count + ' panels' + (g.ours ? ', ' + R.kwText(g.kw) : '') }), h('span', { class: g.fit.ok ? '' : 'red', text: status })),
      h('button', { class: 'cb gray', 'aria-label': 'Done', html: icon('x', 18, 2.4), onclick: () => A.select(null) })));
    if (st.mode === 'panels') {
      t.appendChild(h('p', { class: 'hint', html: '<b>Tap a panel</b> to leave it out. Tap an empty spot to put a panel back.' }));
      t.appendChild(h('div', { class: 'btns' }, h('button', { class: 'bt f', onclick: () => A.setMode(null) }, ic('check', 18), 'Done')));
      return;
    }
    const cols = h('div', { class: 'cd stepper' },
      h('small', { text: 'Columns' }),
      h('div', { class: 'stp' },
        h('button', { 'aria-label': 'One column less', text: '−', onclick: () => { if (g.cols > 1) setTable(g.id, (x) => { x.cols--; x.skip = (x.skip || []).filter((i) => i < x.rows * x.cols); }); } }),
        h('b', { class: 'num', text: String(g.cols) }),
        h('button', { 'aria-label': 'One column more', text: '+', onclick: () => setTable(g.id, (x) => { x.cols++; const old = x.cols - 1; x.skip = (x.skip || []).map((i) => Math.floor(i / old) * x.cols + (i % old)); }) })));
    const rowsCell = h('div', { class: 'cd stepper' }, h('small', { text: 'Rows' }), h('div', { class: 'stp' }, [1, 2, 3].map((n) => h('button', { class: g.rows === n ? 'on' : '', text: String(n), onclick: () => setTable(g.id, (x) => { x.rows = n; x.skip = (x.skip || []).filter((i) => i < x.rows * x.cols); }) }))));
    const cells = [cols, rowsCell,
      cell('Legs', h('span', { class: 'ln' }, h('b', { class: 'num sm', text: U.mm(g.front) + '×' + U.mm(g.back) }), A.S.feet !== 'pad' ? h('small', { class: 'num', text: U.ft(g.front) + ' × ' + U.ft(g.back) }) : null), () => legsSheet(g)),
      cell('Faces', h('span', { class: 'ln' }, h('b', { class: 'num', text: Math.round(g.facing) + '° ' + RP.sun.compass(g.facing) }), h('small', { class: 'num', text: 'tilt ' + g.tiltDeg.toFixed(1) + '°' })), () => facingPad(g))];
    if (g.surf) for (const d of PL.distsFrom(g.foot, g.surf.inner, true)) cells.push(cell('From wall ' + (d.i + 1), A.len(d.d), () => typeDist(g, d)));
    cells.push(cell('Portrait', g.t.portrait === false ? 'No, landscape' : 'Yes', () => setTable(g.id, (x) => { x.portrait = x.portrait === false; })));
    if (g.legs.length) {
      const onRoom = g.legs.filter((l) => l.on).length;
      cells.push(cell('Leg count', g.legs.length + (onRoom ? ', ' + onRoom + ' on the ' + (g.legs.find((l) => l.on).onLabel || 'room').toLowerCase() : ''), () => legsSheet(g)));
    }
    t.appendChild(h('div', { class: 'cards' }, cells));
    const acts = [
      h('button', { class: 'chip', onclick: () => A.setMode('panels') }, ic('tap', 16), 'Leave out panels'),
      g.ours && st.res.ours.length > 1 ? h('button', { class: 'chip' + (st.moveAll ? ' sel' : ''), onclick: () => { st.moveAll = !st.moveAll; A.redraw(); } }, ic('move', 16), st.moveAll ? 'Moving all' : 'Move all') : null,
      h('button', { class: 'chip', onclick: () => copy(g) }, ic('copy', 16), 'Copy'),
      h('button', { class: 'chip', onclick: () => { A.change((pp) => { pp.tables = pp.tables.filter((x) => x.id !== g.id); if (g.ours) pp.solar.mode = 'hand'; }, { keepPanels: true }); A.select(null); toast(g.name + ' deleted. Undo brings it back.'); } }, ic('trash', 16), 'Delete'),
      g.ours ? h('button', { class: 'chip', onclick: () => { A.select(null); A.placePanels(); } }, ic('wand', 16), 'Place all again') : null,
    ];
    t.appendChild(h('div', { class: 'row acts2' }, acts));
  };
  function legsSheet(g) {
    const lines = [];
    const front = g.legs.filter((l) => l.front), back = g.legs.filter((l) => !l.front);
    const desc = (l) => U.mm(l.len) + (l.on ? ' on the ' + l.onLabel.toLowerCase() : l.civil ? ' on a civil block' : '');
    sheet({ title: 'Legs of ' + g.name.toLowerCase(), sub: g.legs.length + ' legs in ' + front.length + ' pairs, at most ' + U.mm(SO.MAX_SPAN) + ' apart.', content: (api) => [
      h('div', { class: 'g' },
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Front legs' }), h('span', { class: 'vv', text: [...new Set(front.map(desc))].join(', ') })),
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Back legs' }), h('span', { class: 'vv', text: [...new Set(back.map(desc))].join(', ') }))),
      h('div', { class: 'acts pad', style: { marginTop: '12px' } },
        h('button', { class: 'bt tn bl', onclick: () => { api.close(); pad({ title: 'Low edge above the roof', value: g.t.front, min: 100, max: 6000, onDone: (v) => setTable(g.id, (x) => { x.front = v; x.kind = v < 900 ? 'low' : 'raised'; }) }); } }, 'Low edge ' + A.lenText(g.t.front)),
        h('button', { class: 'bt tn bl', onclick: () => { api.close(); pad({ title: 'High edge above the roof', value: g.t.back, min: 100, max: 8000, onDone: (v) => setTable(g.id, (x) => { x.back = v; }) }); } }, 'High edge ' + A.lenText(g.t.back)),
        h('button', { class: 'bt gy bl', onclick: () => { api.close(); setTable(g.id, (x) => { x.raise = x.raise === false; }); } }, g.t.raise === false ? 'Lift over rooms by itself: off' : 'Lift over rooms by itself: on')),
    ] });
  }
  function facingPad(g) {
    const W = A.state.res.W;
    const south = G.norm360(W.faces - 180);
    pad({ kind: 'num', unit: '°', title: 'Which way the panels face', sub: 'Compass degrees: 180 is south. Or drag the round knob on the view.', value: Math.round(g.facing), min: 0, max: 359.9, presets: [
      { label: 'South', value: 's' }, { label: 'Turn 90°', value: 't' },
      ...RP.layout.directions(A.state.plan, g.surf || W.house, W).map((az) => ({ label: 'Along the walls ' + Math.round(G.norm360(W.faces - az)) + '°', value: 'a' + az })),
    ], onDone: (v) => setTable(g.id, (x) => {
      if (v === 's') x.az = south;
      else if (v === 't') x.az = G.norm360((x.az || 0) + 90);
      else if (typeof v === 'string' && v[0] === 'a') x.az = Math.round(+v.slice(1) * 10) / 10;
      else x.az = G.norm360(W.faces - v);
    }) });
  }
  function typeDist(g, d) {
    pad({ title: 'From wall ' + (d.i + 1), sub: 'From the inside face of the wall to the edge of the panels.', value: d.d, min: 0, max: 100000, onDone: (v) => setTable(g.id, (x) => { const m = v - d.d; x.cx = Math.round(x.cx - d.e.n[0] * m); x.cy = Math.round(x.cy - d.e.n[1] * m); }) });
  }
  function copy(g) {
    let id = null;
    A.change((p) => {
      const t = p.tables.find((x) => x.id === g.id);
      const c = PL.clone(t);
      c.id = PL.newId(p, 't');
      const shift = g.Wu + 600;
      c.cx = Math.round(t.cx + g.u[0] * shift); c.cy = Math.round(t.cy + g.u[1] * shift);
      p.tables.push(c);
      if (c.ours !== false) p.solar.mode = 'hand';
      id = c.id;
    }, { keepPanels: true });
    if (id) A.select({ kind: 'table', id });
  }
})(typeof globalThis !== 'undefined' ? globalThis : this);
