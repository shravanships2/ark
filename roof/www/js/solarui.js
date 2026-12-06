/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The Solar tab: the size of the system, the panel, the structure, the sets of the kit, the panels
   placed by the app or by hand; and the card of a picked table: columns, rows, legs, facing,
   distances from the walls, panels removed, move all, copy, delete. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, PL = RP.plan, SO = RP.solar, G = RP.geo, U = RP.units, R = RP.report, K = RP.kit;
  const { h, icon, ic, sheet, toast, pick, pad } = RP.ui;
  const P = (RP.solarui = {});
  const WATTS = [540, 545, 550, 580, 590, 600, 610, 620];
  const cell = (label, value, onclick, cls) => h('button', { class: 'cd' + (cls ? ' ' + cls : ''), onclick }, h('small', { text: label }), typeof value === 'string' ? h('b', { text: value }) : value);
  const kitOf = (p) => p.solar.kit || K.KIT;
  const isJoined = (key) => String(key).includes('+');
  /* sets counted by name: "2 × 3 kW", "4 kW + 3 kW" */
  const partsText = (p, keys) => { const kit = kitOf(p), n = {}; for (const k of keys) n[k] = (n[k] || 0) + 1; return Object.keys(n).sort((a, b) => K.slots(kit, b, p.solar.W) - K.slots(kit, a, p.solar.W)).map((k) => (n[k] > 1 ? n[k] + ' × ' : '') + ((kit.sizes[k] || {}).label || k)).join(' + '); };
  /* a table by its sets: "3 kW", or "2 × 3 kW joined" for sets joined by their purlins */
  const sizeName = (p, key) => (isJoined(key) ? partsText(p, K.partsOf(key)) + ' joined' : (kitOf(p).sizes[key] || {}).label || key);
  const tableName = (p, key) => sizeName(p, key) + (isJoined(key) ? '' : ' set');
  const setName = (p) => { const x = kitOf(p).sets[p.solar.structure.set]; return x ? x.label : 'Hot dip'; };
  const panelName = (s) => { const x = K.panelById(A.S.panels, s.panel); return (x ? x.make + ' ' : '') + s.watt + ' W'; };
  /* the tables of a system by their sets: "5 kW", "2 × 3 kW joined", "4 kW + 3 kW" (separate tables) */
  const setsText = (p, tables) => { const j = tables.filter(isJoined), s = tables.filter((k) => !isJoined(k)); return j.map((k) => sizeName(p, k)).concat(s.length ? [partsText(p, s)] : []).join(' + '); };
  const structName = (st) => { const k = SO.STRUCTURES.find((x) => x.kind === st.kind && Math.abs(x.front - st.front) < 30 && Math.abs(x.back - st.back) < 30); return k ? k.label : (st.kind === 'low' ? 'Low ' : 'Raised ') + U.ft(st.front) + ' × ' + U.ft(st.back); };

  P.tray = function (t) {
    const st = A.state, p = st.plan, res = st.res, s = p.solar;
    const tg = s.target;
    const chips = h('div', { class: 'row' });
    for (const kw of [2, 3, 4, 5, 6, 8, 10]) chips.appendChild(h('button', { class: 'chip' + (tg && tg.kw === kw ? ' on' : ''), text: kw + ' kW', onclick: () => setTarget({ kw }) }));
    const other = tg && tg.panels ? tg.panels + ' panels' : tg && tg.kw && ![2, 3, 4, 5, 6, 8, 10].includes(tg.kw) ? tg.kw + ' kW' : 'Other';
    chips.appendChild(h('button', { class: 'chip' + (other !== 'Other' ? ' on' : ''), text: other, onclick: otherSize }));
    chips.appendChild(h('button', { class: 'chip' + (!tg ? ' on' : ''), text: 'Maximum', onclick: () => setTarget(null) }));
    t.appendChild(chips);
    // the numbers
    const sh = res.shade;
    const wg = h('div', { class: 'wg four' },
      h('div', { class: 'w' }, h('b', { class: 'num', text: String(res.count) }), h('span', { text: res.want !== Infinity && res.count !== res.want ? 'panels of ' + res.want : 'panels' })),
      h('div', { class: 'w' }, h('b', { class: 'num', text: (Math.round(res.kwp * 100) / 100).toString() }), h('span', { text: 'kW' })),
      h('div', { class: 'w' }, h('b', { class: 'num', text: res.units != null ? U.num(Math.round(res.units / 10) * 10) : '…' }), h('span', { text: 'units / year*' })),
      h('div', { class: 'w' + (sh && sh.decPanels ? ' gold' : '') }, h('b', { class: 'num', text: sh ? Math.round(sh.score * 100) + '%' : '…' }), h('span', { text: 'sun score' })));
    t.appendChild(wg);
    // panel, structure, facing, steel, wall gap
    const S = s.structure;
    t.appendChild(h('div', { class: 'row', style: { marginTop: '8px' } },
      cell('Panel', h('span', { class: 'ln' }, h('b', { text: panelName(s) }), h('small', { class: 'num', text: U.mm(s.L) + ' × ' + U.mm(s.W) })), panelSheet),
      S.kind === 'prefab' ? cell('Structure', 'Prefab kit', structureSheet) : cell('Structure', structName(S) + ', ' + S.rows + (S.rows === 1 ? ' row' : ' rows'), structureSheet),
      S.kind === 'prefab' ? cell('Sets', (() => { const k = p.tables.filter((x) => x.ours !== false && x.size).map((x) => x.size); return k.length ? setsText(p, k) : 'Automatic'; })(), setsSheet) : null,
      cell('Facing', s.facing === 'south' ? 'Exact south' : 'Along walls', () => setSolar((x) => { x.facing = x.facing === 'south' ? 'walls' : 'south'; }, true)),
      S.kind === 'prefab' ? cell('Material', setName(p), structureSheet) : cell('Steel', S.steel === 'hdg' ? 'Hot dip' : 'GI', () => setSolar((x) => { x.structure.steel = x.structure.steel === 'hdg' ? 'gi' : 'hdg'; })),
      cell('Wall gap', A.len(s.wallGap != null ? s.wallGap : A.S.wallGap), wallGap)));
    t.appendChild(h('div', { class: 'btns' },
      h('button', { class: 'bt f', onclick: () => A.placePanels() }, ic('wand', 18), st.busy ? 'Placing…' : 'Auto layout'),
      h('button', { class: 'bt tn', onclick: () => P.addTable() }, ic('plus', 18), 'Add table'),
      S.kind === 'prefab' ? h('button', { class: 'bt tn', onclick: () => P.fitsHere() }, ic('target', 18), 'Fit check') : null));
    const ours = res.tables.filter((g) => g.ours);
    if (ours.length) {
      t.appendChild(h('div', { class: 'tlbl', text: 'Tables · ' + (s.mode === 'hand' ? 'manual layout' : 'auto layout') }));
      t.appendChild(h('div', { class: 'row' }, ours.map((g) => h('button', { class: 'tile' + (g.fit.ok ? '' : ' bad'), onclick: () => A.select({ kind: 'table', id: g.id }) }, ic('panel', 22), h('span', { text: g.name }), h('small', { text: g.count + ' · ' + (g.size ? sizeName(p, g.size) : g.rows + '×' + g.cols) })))));
    }
    t.appendChild(h('p', { class: 'hint', html: '*Estimate. <b>Hold</b> a table to move it. Changing the system size runs the layout again.' }));
  };

  function setTarget(tg) {
    A.change((p) => { p.solar.target = tg; delete p.solar.sets; }, { placeAgain: true });
  }
  function otherSize() {
    pick({ title: 'System size', options: [{ label: 'In kW', icon: 'sun', value: 'kw' }, { label: 'Number of panels', icon: 'panel', value: 'n' }], onPick: (v) => {
      const s = A.state.plan.solar;
      if (v === 'kw') pad({ kind: 'num', unit: 'kW', title: 'System size', value: s.target && s.target.kw, min: 0.5, max: 500, onDone: (x) => setTarget({ kw: Math.round(x * 100) / 100 }) });
      else pad({ kind: 'int', unit: 'panels', title: 'Number of panels', value: s.target && s.target.panels, min: 1, max: 2000, onDone: (x) => setTarget({ panels: x }) });
    } });
  }
  /* a change to the solar settings: on automatic the panels are placed again; by hand every table
     takes the change where it stands */
  function setSolar(fn, again) {
    const hand = A.state.plan.solar.mode === 'hand', was = A.state.plan.solar.structure.kind;
    let swap = false;
    A.change((p) => {
      fn(p.solar);
      const S = p.solar.structure;
      // from a cut structure to the kit or back: the tables are of another make, so they are placed again
      swap = (was === 'prefab') !== (S.kind === 'prefab');
      if (swap) { p.tables = p.tables.filter((t) => t.ours === false); p.solar.mode = 'auto'; return; }
      const sizes = S.kind === 'prefab' ? SO.sizesOf(p) : [];
      for (const t of p.tables) if (t.ours !== false) {
        if (t.size) { if (sizes.length && !K.partsOf(t.size).every((x) => sizes.includes(x))) t.size = sizes.find((k) => K.slots(kitOf(p), k, p.solar.W) >= K.slots(kitOf(p), t.size, p.solar.W)) || sizes[sizes.length - 1]; continue; }
        t.front = S.front; t.back = S.back; t.kind = S.kind; t.portrait = S.portrait; if (again === 'rows') t.rows = S.rows;
      }
    }, { placeAgain: !hand || again === true || swap, keepPanels: hand && !swap });
  }
  /* The sets of the kit for this system: the app's own choice, or a combination picked by hand.
     Sets can be joined by their purlins into one table (6 kW as two 3 kW sets) or stand as separate
     tables. A set is named as the dealer names it; its places depend on the width of the panel. */
  function setsSheet() {
    const p = A.state.plan, s = p.solar, kit = kitOf(p), want = SO.panelsWanted(p);
    const sizes = SO.sizesOf(p), cur = Array.isArray(s.sets) && s.sets.length ? setsText(p, s.sets) : null;
    const mixes = want === Infinity ? [] : K.options(kit, s.structure.set, s.W, want, s.target && s.target.kw, 6).slice(0, 9);
    const how = (m) => (m.joined ? 'One table, purlins joined' : m.tables.length > 1 ? m.tables.length + ' separate tables' : 'One table');
    sheet({ title: 'Sets', sub: want === Infinity ? 'Set a system size in kW or panels to choose the sets.' : want + ' panels of ' + s.watt + ' W. Places per set: ' + sizes.map((k) => sizeName(p, k) + ' ' + K.slots(kit, k, s.W)).join(', ') + '.', content: (api) => [
      h('div', { class: 'g' },
        h('button', { class: 'kv' + (cur ? '' : ' ok'), onclick: () => { api.close(); setSolar((x) => { delete x.sets; }, true); } }, h('span', { class: 'k' }, 'Automatic' + (cur ? '' : ' ✓'), h('small', { text: 'Sets that add up to the system, joined if the roof allows' })), h('span', { class: 'vv', text: mixes.length ? setsText(p, mixes[0].tables) : '' })),
        mixes.map((m) => { const name = setsText(p, m.tables); return h('button', { class: 'kv' + (cur === name ? ' ok' : ''), onclick: () => { api.close(); setSolar((x) => { x.sets = m.tables.slice(); }, true); } }, h('span', { class: 'k' }, name + (cur === name ? ' ✓' : ''), h('small', { text: how(m) })), h('span', { class: 'vv', text: m.slots + ' places' + (m.spare ? ', ' + m.spare + ' empty' : '') })); })),
      h('p', { class: 'hint', text: 'Joined: the purlins of the sets are lapped ' + U.mm(kit.lap) + ' mm and bolted, so the sets stand as one table. If the chosen sets do not fit on the roof, the app uses another combination and says so.' }),
    ] });
  }
  /* the panel models, grouped by size: models of one size stand on the kit the same way */
  function panelSheet() {
    const p = A.state.plan, s = p.solar, lib = A.S.panels || K.PANELS, kit = kitOf(p);
    const pickPanel = (x, w, api) => { api.close(); setSolar((so) => { so.panel = x.id; so.watt = w; so.L = x.L; so.W = x.W; so.T = x.T || 35; delete so.sets; }, true); };
    sheet({ title: 'Panel', sub: 'Grouped by size. Models of the same size use the same table layout.', content: (api) => {
      const out = [];
      for (const g of K.groups(lib)) {
        const n = ['2x3', '2x4', '2x5'].filter((k) => kit.sizes[k]).map((k) => K.slots(kit, k, g.W));
        out.push(h('div', { class: 'lbl', text: U.mm(g.L) + ' × ' + U.mm(g.W) + ' mm' + (s.structure.kind === 'prefab' ? ' · ' + n.join(', ') + ' panels per set' : '') }));
        for (const x of g.panels) out.push(h('div', { class: 'chips' }, [h('span', { class: 'chipl', text: x.make + ' ' + x.name })].concat((x.watts || [x.watt]).map((w) => h('button', { class: 'chip' + (s.panel === x.id && s.watt === w ? ' on' : ''), text: String(w), onclick: () => pickPanel(x, w, api) })))));
      }
      out.push(h('div', { class: 'lbl', text: 'Custom size' }));
      out.push(h('div', { class: 'g' },
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ kind: 'int', unit: 'W', title: 'Panel wattage', value: s.watt, min: 50, max: 1000, onDone: (v) => setSolar((x) => { x.watt = v; }) }); } }, h('span', { class: 'k', text: 'Wattage' }), h('span', { class: 'vv', text: s.watt + ' W' })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Panel length', value: s.L, min: 500, max: 3000, onDone: (v) => setSolar((x) => { x.L = v; x.panel = null; }, true) }); } }, h('span', { class: 'k', text: 'Length' }), h('span', { class: 'vv', text: U.mm(s.L) + ' mm' })),
        h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Panel width', value: s.W, min: 300, max: 2000, onDone: (v) => setSolar((x) => { x.W = v; x.panel = null; delete x.sets; }, true) }); } }, h('span', { class: 'k', text: 'Width' }), h('span', { class: 'vv', text: U.mm(s.W) + ' mm' })),
        s.structure.kind === 'prefab' ? null : h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Gap between panels', value: s.gap, min: 0, max: 200, onDone: (v) => setSolar((x) => { x.gap = v; }) }); } }, h('span', { class: 'k', text: 'Gap between panels' }), h('span', { class: 'vv', text: U.mm(s.gap) + ' mm' }))));
      out.push(h('p', { class: 'hint', text: 'Add or edit models in App settings (on Home), Panels and structure, Panel models.' }));
      return out;
    } });
  }
  function structureSheet() {
    const p = A.state.plan, S = p.solar.structure, kit = kitOf(p);
    const prefab = S.kind === 'prefab';
    sheet({ title: 'Structure', sub: prefab ? 'Prefabricated kit with fixed table sizes.' : 'Site-cut structure. Set the height of the low and high edge of the panels above the roof.', content: (api) => {
      const out = [h('div', { class: 'chips' },
        [h('button', { class: 'chip' + (prefab ? ' on' : ''), text: 'Prefab kit', onclick: () => { api.close(); setSolar((x) => { x.structure.kind = 'prefab'; if (!x.kit) x.kit = PL.clone(A.S.kit); }); } })].concat(
          SO.STRUCTURES.map((k) => h('button', { class: 'chip' + (k.kind === S.kind && Math.abs(k.front - S.front) < 30 && Math.abs(k.back - S.back) < 30 ? ' on' : ''), text: k.label, onclick: () => { api.close(); setSolar((x) => { x.structure.kind = k.kind; x.structure.front = k.front; x.structure.back = k.back; }); } }))))];
      if (prefab) {
        const P0 = { L: p.solar.L, W: p.solar.W, T: p.solar.T || 35 }, sizes = SO.sizesOf(p), g0 = K.geom(kit, sizes[0] || '2x3', P0, S.civil);
        out.push(h('div', { class: 'lbl', text: 'Material' }));
        out.push(h('div', { class: 'chips' }, Object.entries(kit.sets).map(([k, v]) => h('button', { class: 'chip' + (S.set === k ? ' on' : ''), text: v.label, onclick: () => { api.close(); setSolar((x) => { x.structure.set = k; delete x.sets; }); } }))));
        const set = kit.sets[S.set] || kit.sets.hdg;
        out.push(h('p', { class: 'hint', text: 'Columns ' + set.column + '. Rafters ' + set.rafter + '. Rear bracing ' + set.rear + '. Purlins ' + set.purlin + '.' }));
        out.push(h('div', { class: 'lbl', text: 'Civil block under each column' }));
        const cv = (key, title) => h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Civil block: ' + title.toLowerCase(), value: S.civil[key], min: key === 'h' ? 0 : 200, max: key === 'h' ? 1200 : 1000, presets: (key === 'h' ? [150, 300, 450, 600] : [300, 400, 450]).map((v) => ({ label: U.mm(v), value: v })), onDone: (v) => setSolar((x) => { x.structure.civil[key] = v; for (const t of A.state.plan.tables) if (t.civil) delete t.civil[key]; }) }); } }, h('span', { class: 'k', text: title }), h('span', { class: 'vv', text: U.mm(S.civil[key]) + ' mm' }));
        out.push(h('div', { class: 'g' }, cv('l', 'Length'), cv('w', 'Width'), cv('h', 'Height')));
        out.push(h('div', { class: 'lbl', text: 'With the selected panel' }));
        out.push(h('div', { class: 'g' },
          h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Panels per set' }), h('span', { class: 'vv', text: sizes.length ? sizes.map((k) => K.slots(kit, k, P0.W)).join(', ') : 'None' })),
          h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Tilt' }), h('span', { class: 'vv', text: g0.tiltDeg.toFixed(1) + '°' })),
          h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Panel height above the roof' }), h('span', { class: 'vv', text: U.mm(Math.round(g0.lowEdge)) + ' to ' + U.mm(Math.round(g0.topEdge)) + ' mm' })),
          h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Panel overhang past the columns' }), h('span', { class: 'vv', text: U.mm(Math.round(g0.pastFront)) + ' front, ' + U.mm(Math.round(g0.pastBack)) + ' back' }))));
        if (g0.bad) out.push(h('p', { class: 'hint red', text: g0.bad + '.' }));
        out.push(h('p', { class: 'hint', text: 'Kit dimensions: App settings (on Home), Panels and structure, Structure kit.' }));
        return out;
      }
      return out.concat([
        h('div', { class: 'lbl', text: 'Rows per table' }),
        h('div', { class: 'chips' }, [1, 2, 3].map((n) => h('button', { class: 'chip' + (S.rows === n ? ' on' : ''), text: n + (n === 1 ? ' row' : ' rows'), onclick: () => { api.close(); setSolar((x) => { x.structure.rows = n; }, 'rows'); } }))),
        h('div', { class: 'lbl', text: 'Orientation' }),
        h('div', { class: 'chips' }, [['Portrait', true], ['Landscape', false]].map(([l, v]) => h('button', { class: 'chip' + (S.portrait === v ? ' on' : ''), text: l, onclick: () => { api.close(); setSolar((x) => { x.structure.portrait = v; }); } }))),
        h('div', { class: 'g', style: { marginTop: '12px' } },
          h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'Low edge above the roof', sub: 'The front legs.', value: S.front, min: 100, max: 6000, onDone: (v) => setSolar((x) => { x.structure.front = v; x.structure.kind = v < 900 ? 'low' : 'raised'; }) }); } }, h('span', { class: 'k', text: 'Low edge (front legs)' }), h('span', { class: 'vv', text: A.lenText(S.front) })),
          h('button', { class: 'kv', onclick: () => { api.close(); pad({ title: 'High edge above the roof', sub: 'The back legs.', value: S.back, min: 100, max: 8000, onDone: (v) => setSolar((x) => { x.structure.back = v; }) }); } }, h('span', { class: 'k', text: 'High edge (back legs)' }), h('span', { class: 'vv', text: A.lenText(S.back) }))),
      ]);
    } });
  }
  function wallGap() {
    const s = A.state.plan.solar;
    pad({ title: 'Wall gap', sub: 'Inside face of the parapet to the panel edge. Applies to this plan. Default: App settings, Placing the panels.', value: s.wallGap != null ? s.wallGap : A.S.wallGap, min: 0, max: 3000, presets: [200, 300, 450, 600].map((v) => ({ label: U.mm(v), value: v })), onDone: (v) => setSolar((x) => { x.wallGap = v; }) });
  }

  /* a new table where the person is looking, on our roof under the middle of the screen */
  P.addTable = function (theirs) {
    const st = A.state, W = st.res.W, s = SC.size();
    const hit = SC.pick(s[0] / 2, s[1] / 2, { skip: (u) => u.kind === 'table' });
    let surf = hit && hit.kind === 'block' ? W.by.get(hit.id) : null;
    while (surf && (surf.shape !== 'prism' || surf.k.item)) surf = surf.parent ? W.by.get(surf.parent) : null;
    if (!theirs && (!surf || !surf.own)) surf = W.house;
    if (!surf) { toast('Point the view at a roof, then add the table.'); return; }
    let at = hit && hit.p && G.inPoly(surf.inner, hit.p[0], hit.p[1]) ? hit.p.slice(0, 2) : surf.c.slice();
    let id = null;
    A.change((p) => {
      const az = RP.layout.directions(p, surf, W)[0] || 0;
      // existing panels (a neighbour's): a plain raised table, whatever our own structure is
      const t = theirs ? { id: PL.newId(p, 't'), ours: false, on: surf.id, cx: Math.round(at[0]), cy: Math.round(at[1]), az: Math.round(az * 10) / 10, rows: 2, cols: 3, portrait: true, skip: [], front: 900, back: 1500, kind: 'raised' }
        : SO.makeTable(p, surf.id, at, az, p.solar.structure.rows, 2);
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
    const status = !g.ours ? 'Counted for shade only' : g.kg ? SO.fitText(g) : g.fit.ok ? (g.dz ? 'Lifted ' + U.mm(g.dz) + ' to pass over the ' + g.fit.over.map((w) => w.label.toLowerCase()).join(' and ') : 'Fits') : g.fit.why;
    const warn = g.fit.ok && g.fit.out && g.fit.out.length;
    t.appendChild(h('div', { class: 'selhead' },
      h('span', { class: 'it ' + (g.fit.ok ? (warn ? 'yl' : 'soft') : 'rd'), html: icon(g.fit.ok && !warn ? 'panel' : 'alert', 18) }),
      h('div', { class: 'm' }, h('b', { text: g.name + (g.size ? ' · ' + tableName(p, g.size) : '') + ' · ' + g.count + ' panels' + (g.ours ? ', ' + R.kwText(g.kw) : '') }), h('span', { class: g.fit.ok ? (warn ? 'amb' : '') : 'red', text: status })),
      h('button', { class: 'cb gray', 'aria-label': 'Done', html: icon('x', 18, 2.4), onclick: () => A.select(null) })));
    if (st.mode === 'panels') {
      t.appendChild(h('p', { class: 'hint', html: '<b>Tap a panel</b> to remove it. Tap an empty place to add it back.' }));
      t.appendChild(h('div', { class: 'btns' }, h('button', { class: 'bt f', onclick: () => A.setMode(null) }, ic('check', 18), 'Done')));
      return;
    }
    if (!g.ours) { theirCard(t, g); return; }
    if (g.kg) { kitCard(t, g); return; }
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
      h('button', { class: 'chip', onclick: () => A.setMode('panels') }, ic('tap', 16), 'Remove panels'),
      st.res.ours.length > 1 ? h('button', { class: 'chip' + (st.moveAll ? ' sel' : ''), onclick: () => { st.moveAll = !st.moveAll; A.redraw(); } }, ic('move', 16), st.moveAll ? 'Moving all' : 'Move all') : null,
      h('button', { class: 'chip', onclick: () => copy(g) }, ic('copy', 16), 'Copy'),
      h('button', { class: 'chip', onclick: () => remove(g) }, ic('trash', 16), 'Delete'),
      h('button', { class: 'chip', onclick: () => { A.select(null); A.placePanels(); } }, ic('wand', 16), 'Auto layout'),
    ];
    t.appendChild(h('div', { class: 'row acts2' }, acts));
  };
  function remove(g) {
    A.change((pp) => { pp.tables = pp.tables.filter((x) => x.id !== g.id); if (g.ours) pp.solar.mode = 'hand'; }, { keepPanels: true });
    A.select(null);
    toast(g.name + ' deleted. Use Undo to restore.');
  }
  /* Existing panels on site (a neighbour's system): a plain table that only casts shade. Columns,
     rows, the two heights and the facing; no structure details. Held and moved like any table. */
  function theirCard(t, g) {
    const resize = (x, cols, rows) => { const old = x.cols; x.skip = (x.skip || []).filter((i) => i % old < cols && Math.floor(i / old) < rows).map((i) => Math.floor(i / old) * cols + (i % old)); x.cols = cols; x.rows = rows; };
    const step = (label, n, max, set) => h('div', { class: 'cd stepper' }, h('small', { text: label }), h('div', { class: 'stp' },
      h('button', { 'aria-label': label + ': one less', text: '−', onclick: () => { if (n > 1) setTable(g.id, (x) => set(x, n - 1)); } }),
      h('b', { class: 'num', text: String(n) }),
      h('button', { 'aria-label': label + ': one more', text: '+', onclick: () => { if (n < max) setTable(g.id, (x) => set(x, n + 1)); } })));
    const edge = (label, key, min, max) => cell(label, A.len(g.t[key]), () => pad({ title: label + ' above the roof', sub: 'Approximate is fine. It is used for shade only.', value: g.t[key], min, max, onDone: (v) => setTable(g.id, (x) => { x[key] = v; if (x.back < x.front) x.back = x.front; x.kind = x.front < 900 ? 'low' : 'raised'; }) }));
    t.appendChild(h('div', { class: 'cards' }, [
      step('Columns', g.cols, 40, (x, n) => resize(x, n, x.rows)),
      step('Rows', g.rows, 12, (x, n) => resize(x, x.cols, n)),
      edge('Low edge', 'front', 100, 6000), edge('High edge', 'back', 100, 8000),
      cell('Faces', h('span', { class: 'ln' }, h('b', { class: 'num', text: Math.round(g.facing) + '° ' + RP.sun.compass(g.facing) }), h('small', { class: 'num', text: 'tilt ' + g.tiltDeg.toFixed(1) + '°' })), () => facingPad(g))]));
    t.appendChild(h('div', { class: 'row acts2' },
      h('button', { class: 'chip', onclick: () => A.setMode('panels') }, ic('tap', 16), 'Remove panels'),
      h('button', { class: 'chip', onclick: () => copy(g) }, ic('copy', 16), 'Copy'),
      h('button', { class: 'chip', onclick: () => remove(g) }, ic('trash', 16), 'Delete')));
    t.appendChild(h('p', { class: 'hint', html: '<b>Hold</b> the table to move it.' }));
  }
  /* the card of a table of the kit: its set, where its civil blocks stand, how high its panels are */
  function kitCard(t, g) {
    const st = A.state, p = st.plan, kit = kitOf(p), sizes = SO.sizesOf(p);
    const sizeCell = h('div', { class: 'cd stepper' }, h('small', { text: 'Set (places)' }), h('div', { class: 'stp' }, sizes.map((k) => h('button', { class: g.size === k ? 'on' : '', text: String(K.slots(kit, k, p.solar.W)), 'aria-label': sizeName(p, k) + ', ' + K.slots(kit, k, p.solar.W) + ' panels', onclick: () => setTable(g.id, (x) => { x.size = k; x.skip = []; }) }))));
    const blocks = [].concat(...g.legs.map((l) => l.sq));
    const cells = [isJoined(g.size) ? cell('Sets', sizeName(p, g.size), setsSheet) : sizeCell,
      cell('Height, low · high', h('span', { class: 'ln' }, h('b', { class: 'num sm', text: U.mm(Math.round(g.front)) + ' · ' + U.mm(Math.round(g.back)) }), A.S.feet !== 'pad' ? h('small', { class: 'num', text: U.ft(g.front) + ' · ' + U.ft(g.back) }) : null), () => columnsSheet(g)),
      cell('Faces', h('span', { class: 'ln' }, h('b', { class: 'num', text: Math.round(g.facing) + '° ' + RP.sun.compass(g.facing) }), h('small', { class: 'num', text: 'tilt ' + g.tiltDeg.toFixed(1) + '°' })), () => facingPad(g))];
    if (g.surf) for (const d of PL.distsFrom(blocks, g.surf.inner, true)) cells.push(cell('Blocks to wall ' + (d.i + 1), A.len(d.d), () => typeDist(g, d, true)));
    cells.push(cell('Civil block', U.mm(g.kg.civil.h) + ' high', () => pad({ title: 'Civil block height, ' + g.name.toLowerCase(), sub: 'This table only. Default: Solar, Structure.', value: g.kg.civil.h, min: 0, max: 1200, presets: [150, 300, 450, 600].map((v) => ({ label: U.mm(v), value: v })), onDone: (v) => setTable(g.id, (x) => { x.civil = { h: v }; }) })));
    cells.push(cell('Column positions', g.legs.length + ' columns', () => columnsSheet(g)));
    t.appendChild(h('div', { class: 'cards' }, cells));
    const acts = [
      h('button', { class: 'chip', onclick: () => A.setMode('panels') }, ic('tap', 16), 'Remove panels'),
      st.res.ours.length > 1 ? h('button', { class: 'chip' + (st.moveAll ? ' sel' : ''), onclick: () => { st.moveAll = !st.moveAll; A.redraw(); } }, ic('move', 16), st.moveAll ? 'Moving all' : 'Move all') : null,
      h('button', { class: 'chip', onclick: () => setTable(g.id, (x) => { x.az = G.norm360((x.az || 0) + 180); }) }, ic('rotate', 16), 'Rotate 180°'),
      h('button', { class: 'chip', onclick: () => copy(g) }, ic('copy', 16), 'Copy'),
      h('button', { class: 'chip', onclick: () => remove(g) }, ic('trash', 16), 'Delete'),
      h('button', { class: 'chip', onclick: () => { A.select(null); A.placePanels(); } }, ic('wand', 16), 'Auto layout'),
    ];
    t.appendChild(h('div', { class: 'row acts2' }, acts));
  }
  /* the columns of a kit table for the mason: every civil block by its name, its middle from two
     walls, and the diagonal that proves the marking square */
  function columnsSheet(g) {
    const kg = g.kg, S = g.surf, f = kg.kit.frame;
    // every block from the same two walls: the ones nearest the table
    const refs = S ? PL.distsFrom(g.blockFoot, S.inner, true) : [];
    const from = (l, d) => Math.round(-((l.x - d.e.a[0]) * d.e.n[0] + (l.y - d.e.a[1]) * d.e.n[1]));
    const rows = g.legs.slice().sort((a, b) => (a.front === b.front ? a.su - b.su : a.front ? -1 : 1)).map((l) =>
      h('div', { class: 'kv' }, h('span', { class: 'k', text: l.name + ' · ' + U.mm(l.len) }), h('span', { class: 'vv num', text: refs.map((d) => U.mm(from(l, d))).join(' · ') || 'On the roof' })));
    sheet({ title: 'Column positions, ' + g.name.toLowerCase(), sub: 'F: front (low) columns. B: back columns. Numbered left to right, seen from the front.', content: () => [
      h('div', { class: 'lbl', text: refs.length ? 'Block centres from ' + refs.map((d) => 'wall ' + (d.i + 1)).join(' · ') + ' (inside face)' : 'Blocks' }),
      h('div', { class: 'g' }, rows),
      h('div', { class: 'lbl', text: 'Marking checks' }),
      h('div', { class: 'g' },
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Column spacing, front to back' }), h('span', { class: 'vv num', text: U.mm(f.A) + ' mm' })),
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Column spacing along the table' }), h('span', { class: 'vv num', text: kg.Js.map((j) => U.mm(Math.round(j))).join(' + ') + ' mm' })),
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Diagonal F1 to B2' }), h('span', { class: 'vv num', text: U.mm(Math.round(kg.diagBay)) + ' mm' })),
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Civil block' }), h('span', { class: 'vv num', text: U.mm(kg.civil.l) + ' × ' + U.mm(kg.civil.w) + ' × ' + U.mm(kg.civil.h) + ' mm' })),
        h('div', { class: 'kv' }, h('span', { class: 'k', text: 'Panel overhang past the columns' }), h('span', { class: 'vv num', text: U.mm(Math.round(kg.pastFront)) + ' front, ' + U.mm(Math.round(kg.pastBack)) + ' back' }))),
    ] });
  }

  /* Fit check: every set of the kit on the roof the person is looking at, the way the tables face
     now: fits or not, the margin in mm, and the one reason when it does not */
  P.fitsHere = function (azPick) {
    const st = A.state, p = st.plan, W = st.res.W, kit = kitOf(p);
    const sz = SC.size(), hit = SC.pick(sz[0] / 2, sz[1] / 2, { skip: (u) => u.kind === 'table' });
    let surf = hit && hit.kind === 'block' ? W.by.get(hit.id) : null;
    while (surf && (surf.shape !== 'prism' || surf.k.item)) surf = surf.parent ? W.by.get(surf.parent) : null;
    if (!surf || !surf.own) surf = W.house;
    if (!surf) { toast('Add the house first.'); return; }
    const dirs = RP.layout.directions(p, surf, W), south = G.norm360(W.faces - 180);
    // the ways the walls allow, exact south, and a quarter turn each way (east and west)
    const azs = [...new Set(dirs.concat([south, G.norm360(dirs[0] + 90), G.norm360(dirs[0] - 90)]).map((a) => Math.round(a * 10) / 10))];
    const az = azPick != null ? azPick : azs[0];
    const others = st.res.ours;
    // every set, and two of each joined into one table
    const keys = SO.sizesOf(p), pairs = keys.map((k) => K.joinKey(kit, [k, k])).filter(Boolean);
    const list = keys.concat(pairs).map((k) => ({ k, r: RP.layout.fitsHere(p, A.S, W, surf, k, az, others) }));
    sheet({ title: 'Fit check', sub: 'Roof: ' + surf.label + '. Margin: how far the table can still move, along × across, in mm.', content: (api) => [
      h('div', { class: 'chips' }, azs.map((a) => { const f = G.norm360(W.faces - a); return h('button', { class: 'chip' + (Math.abs(a - az) < 0.06 ? ' on' : ''), text: 'Facing ' + Math.round(f) + '° ' + RP.sun.compass(f), onclick: () => { api.close(); P.fitsHere(a); } }); })),
      h('div', { class: 'g', style: { marginTop: '10px' } }, list.map(({ k, r }) => h('button', { class: 'kv' + (r.ok ? ' ok' : ' no'), disabled: r.ok ? null : true, onclick: () => {
        api.close();
        let id = null;
        A.change((pp) => { const t = SO.makeTable(pp, surf.id, r.at, az, null, null, k); pp.tables.push(t); pp.solar.mode = 'hand'; id = t.id; }, { keepPanels: true });
        if (id) { A.state.tab = 'solar'; A.select({ kind: 'table', id }); toast(tableName(p, k) + ' placed. Margin ' + U.mm(r.playU) + ' × ' + U.mm(r.playV) + ' mm.'); }
      } }, h('span', { class: 'k', text: tableName(p, k) + ' · ' + K.slots(kit, k, p.solar.W) + ' panels' }), h('span', { class: 'vv', text: r.ok ? (r.out ? 'Fits with ' + U.mm(r.out) + ' mm overhang past the house' : 'Fits, margin ' + U.mm(r.playU) + ' × ' + U.mm(r.playV)) : 'Does not fit: ' + r.why })))),
      h('p', { class: 'hint', text: 'Tap a set that fits to place it.' }),
    ] });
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
        h('button', { class: 'bt gy bl', onclick: () => { api.close(); setTable(g.id, (x) => { x.raise = x.raise === false; }); } }, g.t.raise === false ? 'Auto lift over rooms: off' : 'Auto lift over rooms: on')),
    ] });
  }
  function facingPad(g) {
    const W = A.state.res.W;
    const south = G.norm360(W.faces - 180);
    pad({ kind: 'num', unit: '°', title: 'Panel facing', sub: 'Compass bearing in degrees. 180 is south. The round handle on the view does the same.', value: Math.round(g.facing), min: 0, max: 359.9, presets: [
      { label: 'South', value: 's' }, { label: 'Rotate 90°', value: 't' },
      ...RP.layout.directions(A.state.plan, g.surf || W.house, W).map((az) => ({ label: 'Along the walls ' + Math.round(G.norm360(W.faces - az)) + '°', value: 'a' + az })),
    ], onDone: (v) => setTable(g.id, (x) => {
      if (v === 's') x.az = south;
      else if (v === 't') x.az = G.norm360((x.az || 0) + 90);
      else if (typeof v === 'string' && v[0] === 'a') x.az = Math.round(+v.slice(1) * 10) / 10;
      else x.az = G.norm360(W.faces - v);
    }) });
  }
  function typeDist(g, d, block) {
    pad({ title: (block ? 'Civil block from wall ' : 'From wall ') + (d.i + 1), sub: block ? 'Inside face of the wall to the nearest edge of the civil blocks.' : 'Inside face of the wall to the panel edge.', value: d.d, min: 0, max: 100000, onDone: (v) => setTable(g.id, (x) => { const m = v - d.d; x.cx = Math.round(x.cx - d.e.n[0] * m); x.cy = Math.round(x.cy - d.e.n[1] * m); }) });
  }
  function copy(g) {
    let id = null;
    A.change((p) => {
      const t = p.tables.find((x) => x.id === g.id);
      const c = PL.clone(t);
      c.id = PL.newId(p, 't');
      const shift = (g.kg ? Math.max(g.Wu, g.kg.line) : g.Wu) + 600;
      c.cx = Math.round(t.cx + g.u[0] * shift); c.cy = Math.round(t.cy + g.u[1] * shift);
      p.tables.push(c);
      if (c.ours !== false) p.solar.mode = 'hand';
      id = c.id;
    }, { keepPanels: true });
    if (id) A.select({ kind: 'table', id });
  }
})(typeof globalThis !== 'undefined' ? globalThis : this);
