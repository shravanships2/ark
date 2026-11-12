/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The tray under the 3D view, one for each tab, and the sheets they open.
   Roof: size, height, parapet, direction, the map picture, the shape.
   Things: blocks to put on the roof (rooms, tanks, sheds, pots...) and the numbers of the picked one.
   Around: neighbour houses and trees. Solar: size, panel, structure, steel, and how to place.
   Show: the sun over the day, the result, the check list, sharing. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, M = RP.model, G = RP.geom, PL = RP.plan, PN = RP.planner, U = RP.units, E = RP.edit, ST = RP.store, TL = RP.tools;
  const { h, ic, icon, sheet, toast, confirm, pick, keypad } = RP.ui;
  const state = A.state, fmt = U.fmtLen, R = A.round, num = A.num;
  const TB = (RP.tabs = {});
  const typeOf = (o) => PL.OBSTACLE_TYPES[o.type] || PL.OBSTACLE_TYPES.other;
  const cd = (label, value, onclick, cls) => h('button', { class: 'cd ' + (cls || ''), onclick }, h('small', { text: label }), h('b', { text: value }));
  const tile = (icn, label, onclick) => h('button', { class: 'tile', onclick }, ic(icn, 24), label);
  const row = (...kids) => h('div', { class: 'row' }, kids);
  const hint = (html) => h('div', { class: 'hint', html });
  const onOff = (v) => (v ? 'On' : 'Off');
  const ICON = { stair: 'stairs', floor: 'floors', tank: 'tank', tanksq: 'box3', ac: 'ac', heater: 'heater', tinshed: 'shed', tattar: 'shed', pots: 'pot', lift: 'box3', keep: 'keep', cutout: 'keep', other: 'cube' };

  TB.render = function () {
    const tray = A.$('tray');
    tray.innerHTML = '';
    if (!state.plan || !state.res) return;
    if (state.trace) { tray.appendChild(hint('Drawing the roof. <b>One finger</b> taps a corner, <b>two fingers</b> zoom and slide the picture.')); return; }
    ({ roof, things, around, solar, show })[state.tab](tray);
  };

  /* ================= Roof ================= */
  function roof(tray) {
    const p = state.plan, r = p.roof, sc = state.res.scene, walls = sc.shape && sc.shape.walls;
    const rect = r.mode === 'rect', fh = A.S.floorHeight || 10;
    const hh = num(r.floors) ? r.floors * fh : null;
    tray.append(row(
      cd('Size', walls ? (rect ? fmt(walls[0].len) + ' × ' + fmt(walls[1].len) : walls.length + ' walls') : 'Set it', () => (rect ? sizePads() : toast('Tap a wall number on the roof to type its length.')), walls ? '' : 'ask'),
      cd('Height', hh != null ? fmt(hh) + (Number.isInteger(r.floors) ? ' · ' + r.floors + (r.floors === 1 ? ' floor' : ' floors') : '') : 'Set it', heightPad, hh != null ? '' : 'ask'),
      cd('Parapet', r.parapet > 0 ? fmt(r.parapet) : 'None', parapetPad),
      cd('Faces', num(r.aFaces) ? Math.round(r.aFaces) + '° ' + RP.sun.compass(r.aFaces) : 'Set it', facesSheet, num(r.aFaces) ? '' : 'ask'),
      cd('Picture', p.picture && p.picture.key ? 'Added' : 'Add one', pictureSheet),
      cd('Shape', rect ? 'Rectangle' : 'Drawn', shapeSheet)));
    const m = r.walls.filter((w) => w.m).length;
    tray.append(hint('Tap a <b>wall number</b> on the roof to type what the tape says. ' + (m === r.walls.length ? 'All walls measured.' : m + ' of ' + r.walls.length + ' walls measured.')));
  }
  function sizePads() {
    const sc = state.res.scene, w = sc.shape.walls;
    keypad({
      kind: 'len', title: 'Front wall', sub: 'Wall 1, the gate side. Inside the parapet.', value: w ? w[0].len : null, min: 2, max: 400,
      onDone: (a) => keypad({
        kind: 'len', title: 'Side wall', sub: 'Wall 2, from front to back.', value: w ? w[1].len : null, min: 2, max: 400,
        onDone: (b) => A.change((p) => { p.roof.mode = 'rect'; p.roof.walls = PL.wallsFrom([R(a), R(b), R(a), R(b)]); }),
      }),
    });
  }
  function heightPad() {
    const fh = A.S.floorHeight || 10, r = state.plan.roof;
    keypad({
      kind: 'len', title: 'Height of the roof', sub: 'From the ground up to the roof floor.', value: num(r.floors) ? r.floors * fh : null, min: 3, max: 200,
      presets: [1, 2, 3, 4].map((n) => ({ label: n + (n === 1 ? ' floor' : ' floors') + ' · ' + fmt(n * fh), value: n * fh })),
      onDone: (v) => A.change((p) => { p.roof.floors = Math.round((v / fh) * 100) / 100; }),
    });
  }
  function parapetPad() {
    keypad({
      kind: 'len', title: 'Parapet height', sub: 'The low wall round the roof, from the roof floor to its top.', value: state.plan.roof.parapet || 0, min: 0, max: 12,
      presets: [0, 1, 2, 3, 3.5, 4].map((v) => ({ label: v ? fmt(v) : 'None', value: v })),
      extra: { label: 'Measure with the phone', icon: 'camera', run: () => TL.height({ kind: 'on', title: 'Parapet height', onDone: (v) => A.change((p) => { p.roof.parapet = R(v); }) }) },
      onDone: (v) => A.change((p) => { p.roof.parapet = R(v); }),
    });
  }
  function facesSheet() {
    const r = state.plan.roof;
    const set = (d, from) => A.change((p) => { p.roof.aFaces = ((Math.round(d) % 360) + 360) % 360; p.roof.facesFrom = from; });
    sheet({
      title: 'Which way does the house face?', sub: 'Stand on the roof and look out over the gate side. That direction.',
      content: (api) => {
        const dirs = h('div', { class: 'dirs' });
        ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'].forEach((name, i) => {
          const on = num(r.aFaces) && Math.abs(((r.aFaces - i * 45 + 540) % 360) - 180) < 22.5;
          dirs.appendChild(h('button', { class: 'chip' + (on ? ' on' : ''), text: name, onclick: () => { api.close(); set(i * 45, 'hand'); } }));
        });
        return [
          h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', onclick: () => { api.close(); TL.compass({ onDone: (d) => set(d, 'compass') }); } }, ic('compass', 20), 'Use the phone compass')),
          h('div', { class: 'lbl' }, 'Or pick it'), dirs,
          h('div', { class: 'acts pad', style: { marginTop: '12px' } }, h('button', { class: 'bt gy bl', text: num(r.aFaces) ? 'Exact: ' + Math.round(r.aFaces) + '°. Type another' : 'Type the degrees', onclick: () => { api.close(); keypad({ kind: 'int', title: 'Direction in degrees', sub: 'North is 0, east 90, south 180, west 270.', unit: '°', value: r.aFaces, min: 0, max: 359, onDone: (v) => set(v, 'hand') }); } })),
          r.facesFrom === 'picture' ? h('div', { class: 'nt gold' }, ic('info', 18), h('span', { text: 'Taken from the picture, north at the top. Check it with the compass at the visit.' })) : null,
        ];
      },
    });
  }

  /* The map picture: a screenshot of the house from above. */
  function pictureSheet() {
    const p = state.plan, has = !!(p.picture && p.picture.key);
    const input = h('input', { type: 'file', accept: 'image/*', style: { display: 'none' } });
    sheet({
      title: 'Picture of the roof', sub: has ? 'It lies under the model. In Top it shows through, so things can be set against it.' : 'A screenshot of the house from above. Draw the roof on it and set things against it.',
      content: (api) => {
        input.onchange = async () => { const f = input.files && input.files[0]; if (!f) return; api.close(); await TB.addPicture(f); };
        const pickIt = () => input.click();
        if (!has) return [
          input,
          h('div', { class: 'g' },
            h('div', { class: 'c' }, h('span', { class: 'it soft', text: '1' }), h('div', { class: 'm' }, h('div', { class: 't', text: 'Open Google Maps, satellite view' }), h('div', { class: 's', text: 'Find the house. Keep north at the top.' }))),
            h('div', { class: 'c' }, h('span', { class: 'it soft', text: '2' }), h('div', { class: 'm' }, h('div', { class: 't', text: 'Zoom in and take a screenshot' }), h('div', { class: 's', text: 'The whole roof and the houses next to it.' }))),
            h('div', { class: 'c' }, h('span', { class: 'it soft', text: '3' }), h('div', { class: 'm' }, h('div', { class: 't', text: 'Choose it here' }), h('div', { class: 's', text: 'Or share the screenshot to Roof Planner.' })))),
          h('div', { class: 'acts pad', style: { marginTop: '14px' } }, h('button', { class: 'bt f bl', onclick: pickIt }, ic('image', 20), 'Choose the picture')),
          h('p', { class: 'cap', text: 'The picture stays on this phone. A preview made from it is checked with the tape at the visit.' }),
        ];
        return [
          input,
          h('div', { class: 'acts pad' },
            h('button', { class: 'bt f bl', onclick: () => { api.close(); E.startTrace(); } }, ic('pencil', 20), 'Draw the roof on it'),
            h('button', { class: 'bt tn bl', text: p.picture.show === false ? 'Show the picture' : 'Hide the picture', onclick: () => { api.close(); p.picture.show = p.picture.show === false; SC.movePicture({ show: p.picture.show }); A.save(); A.render(); } }),
            h('button', { class: 'bt gy bl', text: 'Choose another picture', onclick: pickIt }),
            h('button', { class: 'bt rf bl', text: 'Remove the picture', onclick: async () => { api.close(); const key = p.picture.key; A.change((q) => { delete q.picture; }); SC.setPicture(null); await ST.deletePic(key); A.render(); } })),
        ];
      },
    });
  }
  /* Takes a picture file (chosen, or shared from another app), keeps it on the phone and lays it
     under the model, about as wide as a house plot until the roof is drawn on it. */
  TB.addPicture = async function (blob) {
    let img;
    try { img = await A.imageFrom(blob); } catch (e) { toast('That file is not a picture.'); return; }
    // phones take big screenshots; 2000 pixels on the long side is plenty and keeps 3D quick
    const k = Math.min(1, 2000 / Math.max(img.naturalWidth, img.naturalHeight));
    const w = Math.round(img.naturalWidth * k), hh = Math.round(img.naturalHeight * k);
    const c = document.createElement('canvas');
    c.width = w; c.height = hh;
    c.getContext('2d').drawImage(img, 0, 0, w, hh);
    const small = await new Promise((res) => c.toBlob(res, 'image/jpeg', 0.88));
    const p = state.plan, old = p.picture && p.picture.key;
    const key = 'pic-' + p.id + '-' + Math.random().toString(36).slice(2, 7);
    await ST.putPic(key, small || blob);
    const bb = G.bbox(state.res.scene.outerPoly || [[0, 0], [30, 0], [30, 25], [0, 25]]);
    const ppf = w / 110, mx = (bb[0] + bb[2]) / 2, my = (bb[1] + bb[3]) / 2;
    A.change((q) => { q.picture = { key, w, h: hh, ppf, ox: R(mx - 55), oy: R(my - hh / ppf / 2), rot: 0, show: true, set: false }; });
    if (old) ST.deletePic(old);
    await A.loadPicture();
    E.startTrace();
  };
  function shapeSheet() {
    const rect = state.plan.roof.mode === 'rect';
    pick({
      title: 'Shape of the roof', sub: 'The outline of the lowest roof level. A higher part goes on as an Upper floor block (Things).',
      options: [
        { label: 'Rectangle', sub: 'Two numbers: front wall and side wall', icon: 'top', value: 'rect', on: rect },
        { label: 'Draw the corners', sub: 'L, U or any shape. On the picture, or on a grid', icon: 'pencil', value: 'draw', on: !rect },
      ],
      onPick: async (v) => {
        if (v === 'draw') { E.startTrace(); return; }
        if (rect) { sizePads(); return; }
        const sh = state.res.scene.shape;
        if (!(await confirm({ title: 'Back to a rectangle?', text: 'The drawn outline is replaced by a rectangle of the same length and width.', yes: 'Make it a rectangle' }))) return;
        A.change((p) => { p.roof.mode = 'rect'; p.roof.walls = PL.wallsFrom([R(sh.W || 30), R(sh.H || 25), R(sh.W || 30), R(sh.H || 25)]); for (const w of p.roof.walls) w.m = false; });
      },
    });
  }

  /* ================= Things on the roof ================= */
  function things(tray) {
    const o = state.sel && state.sel.kind === 'ob' ? A.selected() : null;
    if (!o) {
      tray.append(row(PL.TYPE_ORDER.map((k) => tile(ICON[k] || 'cube', PL.OBSTACLE_TYPES[k].short, () => addThing(k)))));
      tray.append(hint('Tap a block to put it on the roof. Then <b>drag</b> it, pull a <b>dot</b> to stretch it, pull the <b>arrow</b> to raise it. Drag it onto a room and it sits on that room.'));
      return;
    }
    const t = typeOf(o), sc = state.res.scene, ob = sc.obstacles.find((x) => x.id === o.id);
    const set = (fn) => A.change((p) => { const q = p.obstacles.find((x) => x.id === o.id); if (q) { fn(q); } });
    const lenCard = (label, key, title, opts) => cd(label, num(o[key]) ? fmt(o[key]) : 'Set it', () => keypad(Object.assign({ kind: 'len', title, value: o[key], min: 0.25, max: 300, onDone: (v) => set((q) => { q[key] = R(v); q.typical = false; }) }, opts || {})), num(o[key]) ? '' : 'ask');
    const measure = (key, title) => ({ extra: { label: 'Measure with the phone', icon: 'camera', run: () => TL.height({ kind: 'on', title, onDone: (v) => set((q) => { q[key] = R(v); q.typical = false; }) }) } });
    const where = ob ? (ob.host === 'main' ? 'On the roof' : 'On the ' + ob.hostLabel.replace(/^\d+\. /, '')) : '';
    tray.append(h('div', { class: 'selhead' },
      h('div', { class: 'm' }, h('b', { text: t.label }), h('span', { text: where + (o.typical ? ' · size not measured yet' : '') })),
      t.round || t.cut ? null : h('button', { class: 'cb gray', 'aria-label': 'Turn', html: icon('rotate', 19), onclick: () => turnThing(o) }),
      h('button', { class: 'cb gray', 'aria-label': 'Copy', html: icon('copy', 19), onclick: () => copyThing(o) }),
      h('button', { class: 'cb gray', 'aria-label': 'Delete', html: icon('trash', 19), onclick: () => deleteThing(o) })));
    const cards = [];
    if (t.pots) {
      cards.push(cd('How many', String(o.count || t.count), () => keypad({ kind: 'int', title: 'How many pots', value: o.count || t.count, min: 1, max: 60, onDone: (v) => set((q) => { q.count = Math.round(v); q.typical = false; }) })));
      cards.push(cd('Rows', String(o.rows || 1), () => set((q) => { q.rows = (q.rows || 1) === 1 ? 2 : 1; })));
      cards.push(lenCard('Pot size', 'dia', 'Width of one pot', { min: 0.4, max: 5 }));
      cards.push(lenCard('Height', 'h', 'Height with the plant', Object.assign({ max: 12 }, measure('h', 'Pot with its plant'))));
    } else if (t.round) {
      const lit = PL.TANK_SIZES.find((s) => Math.abs(s.dia - o.l) < 0.05 && Math.abs(s.h - o.h) < 0.05);
      cards.push(cd('Tank', lit ? lit.litres + ' L' : 'Own size', () => pick({ title: 'Tank size', sub: 'Typical plastic tanks. Measure it when you can.', options: PL.TANK_SIZES.map((s) => ({ label: s.litres + ' litres', sub: fmt(s.dia) + ' across, ' + fmt(s.h) + ' high', value: s, on: s === lit })), onPick: (s) => set((q) => { q.l = q.w = s.dia; q.h = s.h; }) })));
      cards.push(lenCard('Across', 'l', 'Width of the tank'));
      cards.push(lenCard('Height', 'h', 'Height of the tank', measure('h', 'Tank height')));
    } else {
      cards.push(lenCard('Length', 'l', 'Length, along the front wall'));
      cards.push(lenCard('Width', 'w', 'Width, front to back'));
      if (!t.cut) cards.push(lenCard('Height', 'h', 'Height above the floor it stands on', measure('h', t.short + ' height')));
    }
    if (ob) {
      const words = ob.hbox.words;
      const move = (axis) => keypad({
        kind: 'len', title: (axis ? words.y : words.x).replace(/^f/, 'F'), sub: 'From that wall to the near side of it.', value: Math.max(0, axis ? ob.ly : ob.lx), min: 0, max: 400,
        onDone: (v) => set((q) => { if (axis) q.y = R(v); else q.x = R(v); }),
      });
      cards.push(cd(words.x.replace(/^f/, 'F'), fmt(Math.max(0, ob.lx)), () => move(0)));
      cards.push(cd(words.y.replace(/^f/, 'F'), fmt(Math.max(0, ob.ly)), () => move(1)));
    }
    if (t.block) {
      cards.push(cd('Panels on its roof', onOff(o.panels && !o.join), () => set((q) => { q.panels = !(q.panels && !q.join); if (q.panels) q.join = false; })));
      cards.push(cd('Solar runs over it', onOff(o.join), () => set((q) => { q.join = !q.join; if (q.join) q.panels = false; })));
      cards.push(lenCard('Its parapet', 'parapet', 'Parapet on this room', { min: 0, max: 8, presets: [0, 1, 2, 3].map((v) => ({ label: v ? fmt(v) : 'None', value: v })) }));
      cards.push(lenCard('Chajja', 'chajja', 'How far its slab sticks out past the walls', { min: 0, max: 6, presets: [0, 1, 1.5, 2].map((v) => ({ label: v ? fmt(v) : 'None', value: v })) }));
    }
    if (t.shed) {
      cards.push(cd('Sides', o.closed ? 'Closed' : 'Open', () => set((q) => { q.closed = !q.closed; })));
      if (t.shed === 'mat') cards.push(cd('Tin on top', o.tin ? 'Yes' : 'No', () => set((q) => { q.tin = !q.tin; })));
    }
    tray.append(row(cards));
  }
  function addThing(type) {
    const t = PL.OBSTACLE_TYPES[type], sc = state.res.scene;
    if (!sc.shape || !sc.shape.walls) { toast('Set the roof size first (Roof tab).'); return; }
    const o = { id: PL.uid('o'), type, on: 'main', x: 0, y: 0, l: t.l, w: t.w, h: t.h, typical: true };
    if (t.block) { o.parapet = t.parapet || 0; o.panels = false; o.chajja = 0; }
    if (t.pots) { o.count = t.count; o.rows = t.rows; o.dia = t.dia; }
    const size = t.pots ? PL.potsLayout(o) : { l: o.l, w: t.round ? o.l : o.w };
    // the first clear place, starting from the middle of the roof and going outwards
    const bb = G.bbox(sc.shape.poly), mx = (bb[0] + bb[2]) / 2, my = (bb[1] + bb[3]) / 2;
    // clear of the other things and of the panels already placed
    const taken = sc.obstacles.map((b) => [b.x, b.y, b.x + b.l, b.y + b.w]).concat((state.res.selected || []).map((s) => G.bbox(s.foot)));
    const clear = (x, y) => [[x, y], [x + size.l, y], [x + size.l, y + size.w], [x, y + size.w]].every((q) => G.inPoly(sc.shape.poly, q[0], q[1]) || (q[0] >= bb[0] && q[0] <= bb[2] && q[1] >= bb[1] && q[1] <= bb[3] && sc.shape.kind === 'rect'))
      && !taken.some((b) => x < b[2] + 0.5 && x + size.l > b[0] - 0.5 && y < b[3] + 0.5 && y + size.w > b[1] - 0.5);
    let gx = mx - size.l / 2, gy = my - size.w / 2, found = false;
    for (let ring = 0; ring < 14 && !found; ring++)
      for (let a = 0; a < (ring ? 12 : 1) && !found; a++) {
        const x = Math.round((mx - size.l / 2 + Math.cos((a * Math.PI) / 6) * ring * 3) * 4) / 4, y = Math.round((my - size.w / 2 + Math.sin((a * Math.PI) / 6) * ring * 3) * 4) / 4;
        if (clear(x, y)) { gx = x; gy = y; found = true; }
      }
    const at = M.localOn({ walls: sc.shape.walls, rx: sc.refs.rx, ry: sc.refs.ry }, o, gx, gy, size.l, size.w);
    o.x = R(at[0]); o.y = R(at[1]);
    A.change((p) => { p.obstacles.push(o); });
    A.select({ kind: 'ob', id: o.id });
  }
  function turnThing(o) {
    const sc = state.res.scene, ob = sc.obstacles.find((x) => x.id === o.id);
    if (!ob) return;
    const mx = ob.x + ob.l / 2, my = ob.y + ob.w / 2, hb = E.hostBox(sc, ob.host);
    A.change((p) => {
      const q = p.obstacles.find((x) => x.id === o.id);
      if (typeOf(q).pots) q.turned = !q.turned; else { const l = q.l; q.l = q.w; q.w = l; }
      // turned about its middle, and kept on the roof it stands on
      const g = E.keepIn(E.hostRect(sc, ob.host), mx - ob.w / 2, my - ob.l / 2, ob.w, ob.l);
      const at = M.localOn(hb, q, g[0], g[1], ob.w, ob.l);
      q.x = R(at[0]); q.y = R(at[1]);
    });
  }
  function copyThing(o) {
    const sc = state.res.scene, ob = sc.obstacles.find((x) => x.id === o.id);
    if (!ob) return;
    const c = PL.clone(o);
    c.id = PL.uid('o');
    const hb = E.hostBox(sc, ob.host), bb = G.bbox(sc.shape.poly);
    const right = ob.x + 2 * ob.l + 1 <= bb[2];
    const g = E.keepIn(E.hostRect(sc, ob.host), right ? ob.x + ob.l + 1 : ob.x, right ? ob.y : ob.y + ob.w + 1, ob.l, ob.w);
    const at = M.localOn(hb, c, g[0], g[1], ob.l, ob.w);
    c.x = R(at[0]); c.y = R(at[1]);
    A.change((p) => { p.obstacles.push(c); });
    A.select({ kind: 'ob', id: c.id });
  }
  function deleteThing(o) {
    const sc = state.res.scene;
    A.change((p) => {
      // what stood on it comes down to the roof, at the same place
      for (const q of p.obstacles) {
        if (q.on !== o.id) continue;
        const b = sc.obstacles.find((x) => x.id === q.id);
        q.on = 'main';
        if (b) { const at = M.localOn(E.hostBox(sc, 'main'), q, b.x, b.y, b.l, b.w); q.x = R(at[0]); q.y = R(at[1]); }
      }
      p.obstacles = p.obstacles.filter((x) => x.id !== o.id);
    });
    A.select(null);
  }

  /* ================= Around: neighbours and trees ================= */
  function around(tray) {
    const n = state.sel && state.sel.kind === 'ar' ? A.selected() : null;
    const sc = state.res.scene;
    if (!n) {
      tray.append(row(tile('house', 'Neighbour house', () => addAround('building')), tile('tree', 'Tree', () => addAround('tree'))));
      tray.append(hint('Put what can throw shade on the roof: <b>taller houses</b> and <b>trees</b>. Drag them to their place, stretch them, and set how high they are.'));
      return;
    }
    const b = SC.boxOf('ar:' + n.id), ob = G.bbox(sc.outerPoly);
    const set = (fn) => A.change((p) => { const q = p.around.find((x) => x.id === n.id); if (q) { if (!q.free) E.freeAround(q, null, sc); fn(q); } });
    let gap = '';
    if (b) {
      const gx = b.x > ob[2] ? b.x - ob[2] : b.x + b.l < ob[0] ? ob[0] - b.x - b.l : 0, gy = b.y > ob[3] ? b.y - ob[3] : b.y + b.w < ob[1] ? ob[1] - b.y - b.w : 0;
      gap = gx || gy ? fmt(Math.hypot(gx, gy)) + ' from our house' : 'Touching our house';
    }
    const it = sc.around.find((x) => x.id === n.id), top = it ? it.top : null;
    tray.append(h('div', { class: 'selhead' },
      h('div', { class: 'm' }, h('b', { text: n.kind === 'tree' ? 'Tree' : 'Neighbour house' }), h('span', { text: gap + (top != null ? ' · top ' + (top >= 0 ? fmt(top) + ' above our roof' : fmt(-top) + ' below our roof') : '') })),
      h('button', { class: 'cb gray', 'aria-label': 'Delete', html: icon('trash', 19), onclick: () => { A.change((p) => { p.around = p.around.filter((x) => x.id !== n.id); }); A.select(null); } })));
    const lenCard = (label, value, title, apply, o2) => cd(label, num(value) ? fmt(value) : 'Set it', () => keypad(Object.assign({ kind: 'len', title, value, min: 1, max: 400, onDone: (v) => set((q) => apply(q, R(v))) }, o2 || {})));
    const heightCard = cd('Height', num(n.topAbove) ? fmt(n.topAbove) + ' above us' : n.kind === 'tree' ? (num(n.height) ? fmt(n.height) : 'Set it') : num(n.floors) ? n.floors + (n.floors === 1 ? ' floor' : ' floors') : 'Set it', () => aroundHeight(n, set, gap), num(top) ? '' : 'ask');
    if (n.kind === 'tree') tray.append(row(lenCard('Across', b ? b.l : n.dia, 'Width of the tree top', (q, v) => { q.dia = v; }), heightCard));
    else tray.append(row(lenCard('Length', b ? b.l : n.l, 'Length, along our front wall', (q, v) => { q.l = v; }), lenCard('Width', b ? b.w : n.w, 'Width, front to back', (q, v) => { q.w = v; }), heightCard));
  }
  function aroundHeight(n, set, gapText) {
    const tree = n.kind === 'tree', sc = state.res.scene, b = SC.boxOf('ar:' + n.id), ob = G.bbox(sc.outerPoly);
    // how far it stands from the edge of our roof: the first guess for the distance when measuring
    let d = null;
    if (b) { const gx = Math.max(0, b.x - ob[2], ob[0] - b.x - b.l), gy = Math.max(0, b.y - ob[3], ob[1] - b.y - b.w); d = Math.hypot(gx, gy) + (tree ? b.l / 2 : 0); }
    const measured = (v) => set((q) => { q.topAbove = R(v); });
    pick({
      title: tree ? 'How tall is the tree?' : 'How tall is that house?', sub: gapText,
      options: [
        tree ? { label: 'Type its height', sub: 'From the ground to its top', icon: 'height', value: 'ground' } : { label: 'Count its floors', sub: 'Quick. ' + fmt(A.S.floorHeight || 10) + ' a floor, plus its parapet', icon: 'floors', value: 'floors' },
        { label: 'Measure with the phone', sub: 'Aim at its top from our roof', icon: 'camera', value: 'phone' },
        { label: 'Type how far its top is above our roof', sub: 'From a tape or a measured drawing', icon: 'ruler', value: 'above' },
      ],
      onPick: (v) => {
        if (v === 'floors') keypad({ kind: 'int', title: 'Floors of that house', value: n.floors, min: 1, max: 30, presets: [1, 2, 3, 4, 5].map((k) => ({ label: String(k), value: k })), onDone: (k) => set((q) => { q.floors = Math.round(k); delete q.topAbove; }) });
        else if (v === 'ground') keypad({ kind: 'len', title: 'Height of the tree', sub: 'From the ground to its top.', value: n.height, min: 3, max: 200, onDone: (k) => set((q) => { q.height = R(k); delete q.topAbove; }) });
        else if (v === 'above') keypad({ kind: 'len', title: 'Its top above our roof floor', value: n.topAbove, min: 0, max: 200, onDone: measured });
        else TL.height({ kind: 'far', title: tree ? 'Height of the tree' : 'Height of that house', distance: d && d > 0.5 ? d : null, onDone: measured });
      },
    });
  }
  function addAround(kind) {
    const sc = state.res.scene, fh = A.S.floorHeight || 10, floors = state.plan.roof.floors || 1;
    if (!sc.outerPoly) { toast('Set the roof size first (Roof tab).'); return; }
    const ob = G.bbox(sc.outerPoly), taken = sc.around.map((x) => (x.poly ? G.bbox(x.poly) : null)).filter(Boolean);
    const free = (x, y, l, w) => !taken.some((b) => x < b[2] - 0.5 && x + l > b[0] + 0.5 && y < b[3] - 0.5 && y + w > b[1] + 0.5);
    let n;
    if (kind === 'tree') {
      const dia = 12, spots = [[ob[2] + 14, (ob[1] + ob[3]) / 2], [ob[0] - 14, (ob[1] + ob[3]) / 2], [(ob[0] + ob[2]) / 2, ob[3] + 14], [(ob[0] + ob[2]) / 2, ob[1] - 14]];
      const s = spots.find((q) => free(q[0] - dia / 2, q[1] - dia / 2, dia, dia)) || spots[0];
      n = { id: PL.uid('t'), kind: 'tree', free: true, x: R(s[0]), y: R(s[1]), dia, height: floors * fh + 12 };
    } else {
      const l = 30, w = Math.max(20, Math.round(ob[3] - ob[1])), spots = [[ob[2], ob[1]], [ob[0] - l, ob[1]], [ob[0], ob[3]], [ob[0], ob[1] - w]];
      const s = spots.find((q) => free(q[0], q[1], l, w)) || spots[0];
      n = { id: PL.uid('n'), kind: 'building', free: true, x: R(s[0]), y: R(s[1]), l, w, floors: Math.ceil(floors) + 1 };
    }
    A.change((p) => { p.around.push(n); });
    A.select({ kind: 'ar', id: n.id });
    if (!SC.inView('ar:' + n.id)) SC.resetView(true);
  }

  /* ================= Solar ================= */
  function solar(tray) {
    const p = state.plan, P = p.panels, res = state.res, sc = res.scene;
    const chips = h('div', { class: 'row' });
    const setSize = (kw, panels) => A.change((q) => { q.panels.targetKw = kw; q.panels.targetPanels = panels; if (q.layout.mode === 'manual' && state.solarMode === 'easy') q.layout = { mode: 'auto', selected: [], sig: '', shift: {} }; });
    for (const kw of [2, 3, 4, 5, 6, 8, 10]) chips.appendChild(h('button', { class: 'chip' + (P.targetKw === kw && !P.targetPanels ? ' on' : ''), text: kw + ' kW', onclick: () => setSize(kw, null) }));
    const other = P.targetPanels ? P.targetPanels + ' panels' : P.targetKw && ![2, 3, 4, 5, 6, 8, 10].includes(P.targetKw) ? P.targetKw + ' kW' : !P.targetKw ? 'All that fit' : 'Other';
    chips.appendChild(h('button', { class: 'chip' + (other !== 'Other' ? ' on' : ''), text: other, onclick: () => pick({
      title: 'Size of the system', options: [
        { label: 'Type the kW', icon: 'pencil', value: 'kw' }, { label: 'Type the number of panels', icon: 'panel', value: 'n' }, { label: 'As many panels as fit', sub: 'To see what the roof can hold', icon: 'top', value: 'all' }],
      onPick: (v) => {
        if (v === 'kw') keypad({ kind: 'num', unit: 'kW', title: 'System size', value: P.targetKw, min: 0.5, max: 500, onDone: (k) => setSize(k, null) });
        else if (v === 'n') keypad({ kind: 'int', unit: 'panels', title: 'Number of panels', value: P.targetPanels || res.count, min: 1, max: 900, onDone: (k) => setSize(null, Math.round(k)) });
        else setSize(null, null);
      } }) }));
    tray.append(chips);
    const setP = (fn) => A.change((q) => fn(q.panels));
    const legs = P.mount === 'low' ? 'Low ' : 'Raised ';
    tray.append(row(
      cd('Panel', (P.watt || 580) + ' W', () => pick({ title: 'Panel', tall: true, options: PL.WATTS.map((w) => ({ label: w + ' W', sub: PL.panelDims(w).join(' × ') + ' mm', value: w, on: w === P.watt })), onPick: (w) => setP((q) => { const d = PL.panelDims(w); q.watt = w; q.lenMm = d[0]; q.widMm = d[1]; }) })),
      cd('Structure', legs + fmt(sc.front != null ? sc.front : P.front) + ' × ' + fmt(sc.back != null ? sc.back : P.back || 0), structureSheet),
      cd('Rows', (P.high || 1) + ' high', () => pick({ title: 'Rows of panels on one structure', options: [1, 2, 3].map((k) => ({ label: k === 1 ? 'Single row' : k === 2 ? 'Two rows' : 'Three rows', sub: k === 1 ? 'Short legs difference, fits narrow roofs' : k === 2 ? 'The usual 3 to 10 kW structure' : 'A deep structure for big roofs', value: k, on: (P.high || 1) === k })), onPick: (k) => setP((q) => { q.high = k; }) })),
      cd('Steel', P.material === 'hdg' ? 'Hot dip' : 'GI', () => pick({ title: 'Steel of the structure', options: [
        { label: 'GI (pre-galvanised)', sub: 'The usual pipe and channel', value: 'gi', on: P.material !== 'hdg' },
        { label: 'Hot dip galvanised', sub: 'Thicker zinc, for a longer life', value: 'hdg', on: P.material === 'hdg' }], onPick: (v) => setP((q) => { q.material = v; }) })),
      cd('Facing', P.facing === 'south' ? 'Exact south' : 'With the walls', () => pick({ title: 'Which way the panels face', options: [
        { label: 'With the walls', sub: 'Square to the roof, towards the side nearest south', value: 'walls', on: P.facing !== 'south' },
        { label: 'Exact south', sub: 'Turned on the roof to face true south', value: 'south', on: P.facing === 'south' }], onPick: (v) => setP((q) => { q.facing = v; }) })),
      cd('Panels lie', P.orient === 'landscape' ? 'Landscape' : 'Portrait', () => setP((q) => { q.orient = q.orient === 'landscape' ? 'portrait' : 'landscape'; }))));
    const seg = h('div', { class: 'seg' });
    const modes = [['easy', 'wand', 'Easy'], ['move', 'move', 'Move'], ['panels', 'tap', 'Panels']];
    for (const [id, icn, label] of modes) seg.appendChild(h('button', { class: state.solarMode === id ? 'on' : '', onclick: () => solarMode(id) }, ic(icn, 17), label));
    tray.append(seg);
    const tilt = sc.tiltDeg != null && sc.phi != null ? ' Tilt ' + Math.round(sc.tiltDeg) + '°, facing ' + Math.round(sc.phi) + '° ' + RP.sun.compass(sc.phi) + '.' : '';
    tray.append(hint(sc.noBearing ? 'Set which way the house faces first (<b>Roof</b>, Faces). The panels need the sun.' : state.solarMode === 'easy' ? 'The app puts the panels in the <b>sunniest place</b>.' + tilt : state.solarMode === 'move' ? '<b>Drag the panels</b> to where you want the system. Over a room it is raised by itself.' : '<b>Tap a light spot</b> to add a panel, tap a panel to take it off.'));
  }
  function solarMode(id) {
    const was = state.solarMode;
    state.solarMode = id;
    if (id === 'easy' && state.plan.layout.mode === 'manual') { A.change((p) => { p.layout = { mode: 'auto', selected: [], sig: '', shift: {} }; }); return; }
    if (was !== id) A.redraw();
  }
  function structureSheet() {
    const P = state.plan.panels;
    const opts = [];
    for (const [f, b] of PL.LEGS.elevated) opts.push({ label: 'Raised, legs ' + fmt(f) + ' and ' + fmt(b), sub: 'Front leg and back leg. Room to walk under', value: ['elevated', f, b], on: P.mount !== 'low' && P.front === f && P.back === b });
    for (const [f, b] of PL.LEGS.low) opts.push({ label: 'Low, legs ' + fmt(f) + ' and ' + fmt(b), sub: 'Close to the roof', value: ['low', f, b], on: P.mount === 'low' && P.front === f && P.back === b });
    opts.push({ label: 'Type the legs', sub: 'Any front and back leg', icon: 'pencil', value: 'own' });
    pick({
      title: 'Structure', sub: 'The front leg is the low side, the back leg the high side.', options: opts,
      onPick: (v) => {
        const apply = (m, f, b) => A.change((p) => Object.assign(p.panels, { mount: m, front: f, back: b, tiltMode: 'legs' }));
        if (v !== 'own') { apply(v[0], v[1], v[2]); return; }
        keypad({ kind: 'len', title: 'Front leg', sub: 'The low side.', value: P.front, min: 0.25, max: 20, onDone: (f) => keypad({ kind: 'len', title: 'Back leg', sub: 'The high side.', value: P.back, min: f, max: 30, onDone: (b) => apply(f >= 3 ? 'elevated' : 'low', R(f), R(b)) }) });
      },
    });
  }

  /* ================= Show: the sun, the result, the check list, sharing ================= */
  const DAYS = [[12, 21, '21 Dec'], [3, 21, '21 Mar'], [6, 21, '21 Jun']];
  let slider = null, whenEl = null, playBtn = null;
  const dayText = (v) => new Date(2026, v.month - 1, v.day).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
  function show(tray) {
    const p = state.plan, v = p.view, res = state.res;
    slider = h('input', { type: 'range', min: 6, max: 18.5, step: 0.25, value: v.time });
    slider.oninput = () => { if (state.play) A.play(false); v.time = Number(slider.value); SC.setMotion('slide', true); A.applyTime(); TB.tick(); };
    slider.onchange = () => { SC.setMotion('slide', false); A.save(); };
    whenEl = h('div', { class: 'when num' });
    playBtn = h('button', { class: 'cb', 'aria-label': 'Play the day', onclick: () => A.play(!state.play) });
    tray.append(h('div', { class: 'slider' }, playBtn, slider, whenEl));
    const chips = h('div', { class: 'row', style: { marginTop: '6px' } });
    const now = new Date();
    for (const [m, d, label] of DAYS.concat([[now.getMonth() + 1, now.getDate(), 'Today']]))
      chips.appendChild(h('button', { class: 'chip' + (v.month === m && v.day === d ? ' on' : ''), text: label, onclick: () => { v.month = m; v.day = d; A.applyTime(); A.save(); A.render(); } }));
    chips.appendChild(h('button', { class: 'chip' + (v.score ? ' sel' : ''), text: 'Sun score', onclick: () => { v.score = !v.score; A.applyTime(); A.save(); A.render(); } }));
    tray.append(chips);
    const n = (res.issues || []).filter((i) => i.level !== 'info' && !/typical size/.test(i.text)).length;
    tray.append(h('div', { class: 'wg' },
      h('div', { class: 'w' }, h('b', { text: res.count ? String(res.count) : '0' }), h('span', { text: 'panels' })),
      h('div', { class: 'w' }, h('b', { text: res.count ? res.kwp.toFixed(2) : '0' }), h('span', { text: 'kW' })),
      h('div', { class: 'w' }, h('b', { text: res.count ? U.fmtNum(Math.round(res.units / 10) * 10) : '0' }), h('span', { text: 'units a year' })),
      h('div', { class: 'w' + (res.count && res.loss > 0.05 ? ' red' : res.count ? ' green' : '') }, h('b', { text: res.count ? (res.loss * 100).toFixed(res.loss < 0.1 ? 1 : 0) + '%' : '0' }), h('span', { text: 'lost to shade' }))));
    tray.append(h('div', { class: 'btns' },
      h('button', { class: 'bt ' + (n ? 'gd' : 'tn'), onclick: () => TB.issues() }, ic('list', 19), n ? 'Check list · ' + n : 'Check list'),
      h('button', { class: 'bt f', onclick: shareSheet }, ic('share', 19), 'Share')));
    TB.tick();
  }
  /* The clock and the play button, kept in step while the sun moves. */
  TB.tick = function () {
    if (!slider || !state.plan || state.tab !== 'show') return;
    const v = state.plan.view;
    if (document.activeElement !== slider || state.play) slider.value = v.time;
    whenEl.innerHTML = '';
    whenEl.append(PN.fmtH(v.time), h('small', { text: dayText(v) }));
    playBtn.innerHTML = icon(state.play ? 'pause' : 'play', 20, 2.4);
  };

  /* What still needs doing, and the check at the visit. */
  TB.issues = function () {
    const p = state.plan, res = state.res, list = res.issues || [];
    const walls = p.roof.walls.filter((w) => !w.m).length, typical = list.filter((i) => /typical size/.test(i.text));
    const groups = [
      ['Needs doing', 'need', list.filter((i) => i.level === 'need'), 'yl', 'info'],
      ['Check', 'warn', list.filter((i) => i.level === 'warn' && !/typical size/.test(i.text)), 'rd', 'alert'],
      ['Good to know', 'info', list.filter((i) => i.level === 'info'), 'gr', 'info'],
    ];
    const v = p.verify || {};
    sheet({
      title: 'Check list', sub: v.done ? 'Verified at the visit' + (v.by ? ' by ' + v.by : '') + '.' : 'A plan made before the visit is a preview. It becomes final when it is checked on the roof.', tall: true,
      content: (api) => {
        const out = [];
        for (const [title, , items, color, icn] of groups) {
          if (!items.length) continue;
          out.push(h('div', { class: 'lbl' }, title));
          out.push(h('div', { class: 'g' }, items.map((i) => h('div', { class: 'issue' }, h('span', { class: 'it ' + color, html: icon(icn, 15, 2.4) }), h('p', { text: A.words(i.text) })))));
        }
        if (!groups.some((g) => g[2].length)) out.push(h('div', { class: 'nt mint' }, ic('check', 18, 2.6), h('span', { text: 'Nothing to fix in the plan itself.' })));
        // the visit: what the tape and the phone confirm on the roof
        const checks = [
          ['walls', 'Walls measured with the tape', walls ? walls + ' of ' + p.roof.walls.length + ' still from the picture or a guess' : 'All typed from the tape'],
          ['things', 'Things on the roof measured', typical.length ? typical.length + ' still at a typical size' : 'All measured'],
          ['heights', 'Heights checked', 'Parapet, rooms, tanks: tape or the phone'],
          ['around', 'Neighbours and trees checked', 'What stands taller than the roof, and how tall'],
          ['faces', 'Direction read on the roof', num(p.roof.aFaces) ? Math.round(p.roof.aFaces) + '° ' + RP.sun.compass(p.roof.aFaces) + (p.roof.facesFrom === 'compass' ? ', from the compass' : p.roof.facesFrom === 'picture' ? ', from the picture so far' : '') : 'Not set yet'],
        ];
        const auto = { walls: !walls, things: !typical.length };
        const g = h('div', { class: 'g' });
        for (const [key, title, sub] of checks) {
          const on = key in auto ? auto[key] : !!v[key];
          const tick = h('span', { class: 'ck' + (on ? ' on' : ''), html: on ? icon('check', 14, 3.2) : '' });
          g.appendChild(h('button', { class: 'c', onclick: () => {
            if (key in auto) { toast(key === 'walls' ? 'Tap each wall number on the roof and type the tape.' : 'Pick each thing and type its measured size.'); return; }
            const now = !(p.verify && p.verify[key]);
            A.change((q) => { q.verify = Object.assign({}, q.verify, { [key]: now, done: false }); }, { light: true });
            api.close(); TB.issues();
          } }, tick, h('div', { class: 'm' }, h('div', { class: 't', text: title }), h('div', { class: 's', text: sub }))));
        }
        out.push(h('div', { class: 'lbl' }, 'At the visit'), g);
        const all = auto.walls && auto.things && v.heights && v.around && v.faces;
        out.push(h('div', { class: 'acts pad', style: { marginTop: '14px' } }, v.done
          ? h('button', { class: 'bt gy bl', text: 'Back to preview', onclick: () => { A.change((q) => { q.verify = Object.assign({}, q.verify, { done: false }); }, { light: true }); api.close(); } })
          : h('button', { class: 'bt bl ' + (all ? 'f' : 'dis'), text: 'Mark as verified at the visit', onclick: () => {
            if (!all) { toast('Finish the five checks first.'); return; }
            A.change((q) => { q.verify = Object.assign({}, q.verify, { done: true, at: new Date().toISOString(), by: A.S.executive || '' }); }, { light: true });
            api.close(); toast('Verified. The plan is final.');
          } })));
        return out;
      },
    });
  };

  function caption() {
    const p = state.plan, res = state.res, co = A.S.company || {};
    const name = RP.link.firstName(p.site.customer);
    return 'Namaste' + (name ? ' ' + name + ' ji' : '') + '. Your rooftop solar plan' + (res.count ? ': ' + res.count + ' panels, ' + res.kwp.toFixed(2) + ' kWp, about ' + U.fmtNum(Math.round(res.units / 10) * 10) + ' units a year (estimate).' : '.') +
      (p.verify && p.verify.done ? '' : ' This is a preview. It is final after our visit to your roof.') + '\n' + (co.name || 'ST Green Energy') + (co.phones ? ' · ' + co.phones : '');
  }
  /* For the Windows app and the 3D page, which know a neighbour or a tree only along a wall: each
     one placed by hand also gets its nearest description of that kind (the wall, the gap, the
     place along it, floors or height). The phone itself keeps the exact place. */
  TB.portable = function (plan) {
    const p = PL.clone(plan), sc = state.res.scene, fh = A.S.floorHeight || 10, pt = sc.pt || 0;
    delete p.picture; // the picture stays on this phone
    const walls = (sc.shape && sc.shape.walls) || [], rf = num(p.roof.floors) ? p.roof.floors : 1;
    const np = A.S.neighbourParapet == null ? 3 : A.S.neighbourParapet;
    for (const n of p.around) {
      if (!n.free) continue;
      const tree = n.kind === 'tree';
      const bx = tree ? [n.x - n.dia / 2, n.y - n.dia / 2, n.x + n.dia / 2, n.y + n.dia / 2] : [n.x, n.y, n.x + n.l, n.y + n.w];
      const mid = [(bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2];
      let best = null;
      for (const w of walls) {
        // the box as this wall sees it: how far out it starts, and where along the wall it runs
        const outs = [], alongs = [];
        for (const c of [[bx[0], bx[1]], [bx[2], bx[1]], [bx[2], bx[3]], [bx[0], bx[3]]]) {
          outs.push((c[0] - w.p0[0]) * w.n[0] + (c[1] - w.p0[1]) * w.n[1]);
          alongs.push((c[0] - w.p0[0]) * w.t[0] + (c[1] - w.p0[1]) * w.t[1]);
        }
        const out = Math.min(...outs) - pt, a0 = Math.min(...alongs), a1 = Math.max(...alongs);
        if (out < -1) continue; // not on this wall's side
        const score = out + 2 * Math.max(0, a0 - w.len, -a1); // near, and not past the ends of the wall
        if (!best || score < best.score) best = { score, w, out: Math.max(0, out), a0, a1, mo: (mid[0] - w.p0[0]) * w.n[0] + (mid[1] - w.p0[1]) * w.n[1] - pt, ma: (mid[0] - w.p0[0]) * w.t[0] + (mid[1] - w.p0[1]) * w.t[1] };
      }
      if (!best) continue;
      n.wall = best.w.i;
      if (tree) { n.gap = R(Math.max(0, best.mo)); n.along = R(best.ma); }
      else { n.gap = R(best.out); n.along = R(best.a0); n.len = R(best.a1 - best.a0); }
      if (num(n.topAbove)) { if (tree) n.height = R(n.topAbove + rf * fh); else n.floors = Math.round((rf + (n.topAbove - np) / fh) * 100) / 100; }
    }
    return p;
  };
  const fileName = (ext) => 'Roof plan' + (state.plan.site.customer ? ' - ' + state.plan.site.customer.replace(/[^\w ]+/g, '').trim() : '') + ext;
  function shareSheet() {
    const p = state.plan, res = state.res;
    pick({
      title: 'Share', sub: res.count ? res.count + ' panels · ' + res.kwp.toFixed(2) + ' kW' + (p.verify && p.verify.done ? '' : ' · preview') : 'No panels placed yet',
      options: [
        { label: 'Picture of the roof', sub: 'The view as it is now, with the numbers', icon: 'image', value: 'pic' },
        { label: '3D link for the customer', sub: A.S.linkBase ? 'Opens their roof on their phone' : 'Needs the 3D page address (Settings)', icon: 'link', value: 'link' },
        { label: 'Plan file', sub: 'For the Windows app, or to keep a copy', icon: 'file', value: 'file' },
        { label: 'The numbers as a message', icon: 'wa', value: 'text' },
      ],
      onPick: async (v) => {
        if (v === 'pic') { const url = SC.snapshot(1440, 1440); if (url) A.shareFile(fileName('.png'), 'image/png', url, caption()); }
        else if (v === 'text') A.shareText(caption());
        else if (v === 'file') A.shareFile(fileName('.json'), 'application/json', JSON.stringify({ app: 'ST Green Roof Planner', made: new Date().toISOString(), plans: [TB.portable(p)] }), '');
        else {
          if (!A.S.linkBase) { toast('Type the address of the 3D page in Settings first.'); TB.settings(); return; }
          const packed = await RP.link.encode(RP.link.payload(TB.portable(p), res, A.S));
          A.shareText(caption() + '\nYour roof in 3D: ' + RP.link.build(A.S.linkBase, packed));
        }
      },
    });
  }

  /* ================= sheets from the top bar and the first screen ================= */
  TB.customer = function () {
    const p = state.plan;
    let city = A.S.locations.find((c) => c.name === p.site.city) || { name: p.site.city, lat: p.site.lat, lon: p.site.lon };
    const f = (ph, val, extra) => h('input', Object.assign({ class: 'inp', placeholder: ph, value: val || '', autocomplete: 'off' }, extra || {}));
    const name = f('Customer name', p.site.customer, { autocapitalize: 'words' }), mobile = f('Mobile number', p.site.mobile, { inputmode: 'tel' }), addr = f('Address or area', p.site.address, { autocapitalize: 'words' }), notes = f('Notes', p.site.notes);
    const chips = h('div', { class: 'chips', style: { paddingBottom: '14px' } });
    const drawCities = () => { chips.innerHTML = ''; for (const c of A.S.locations) chips.appendChild(h('button', { class: 'chip' + (c.name === city.name ? ' on' : ''), text: c.name, onclick: () => { city = c; drawCities(); } })); };
    drawCities();
    sheet({
      title: 'Customer',
      content: (api) => [
        h('div', { class: 'field' }, name), h('div', { class: 'field' }, mobile), h('div', { class: 'field' }, addr), h('div', { class: 'field' }, notes),
        h('div', { class: 'lbl', style: { paddingTop: '6px' } }, 'City (for the sun)'), chips,
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', text: 'Save', onclick: () => { api.close(); A.change((q) => Object.assign(q.site, { customer: name.value.trim(), mobile: mobile.value.trim(), address: addr.value.trim(), notes: notes.value.trim(), city: city.name, lat: city.lat, lon: city.lon })); } })),
      ],
    });
  };
  TB.planMenu = function () {
    pick({
      title: state.plan.site.customer || 'This plan',
      options: [
        { label: 'Customer details', icon: 'user', value: 'cust' },
        { label: 'Check list', sub: 'What needs doing, and the check at the visit', icon: 'list', value: 'check' },
        { label: 'Make a copy of this plan', icon: 'copy', value: 'copy' },
        { label: 'Settings', icon: 'gear', value: 'settings' },
        { label: 'Delete this plan', icon: 'trash', value: 'del', danger: true },
      ],
      onPick: async (v) => {
        if (v === 'cust') TB.customer();
        else if (v === 'check') TB.issues();
        else if (v === 'settings') TB.settings();
        else if (v === 'copy') {
          const c = PL.clone(state.plan);
          c.id = 'plan-' + new Date().toISOString().slice(0, 10).replace(/-/g, '') + '-' + Math.random().toString(36).slice(2, 7);
          c.site.customer = (c.site.customer || 'Plan') + ' (copy)';
          c.created = c.updated = new Date().toISOString();
          delete c.picture; delete c.verify;
          await ST.savePlan(c);
          toast('Copy made. It is in the list of plans.');
        } else if (v === 'del') {
          if (!(await confirm({ title: 'Delete this plan?', text: 'It is removed from this phone. This cannot be undone.', yes: 'Delete', danger: true }))) return;
          const id = state.plan.id;
          state.plan = null;
          await ST.deletePlan(id);
          A.showHome();
        }
      },
    });
  };
  TB.settings = function () {
    const f = (ph, val, extra) => h('input', Object.assign({ class: 'inp', placeholder: ph, value: val || '', autocomplete: 'off' }, extra || {}));
    const name = f('Your name', A.S.executive, { autocapitalize: 'words' }), link = f('roof.yourcompany.in', A.S.linkBase, { inputmode: 'url', autocapitalize: 'none' });
    const eye = h('button', { class: 'kv' }, h('span', { class: 'k' }, 'Height of your eyes', h('small', { text: 'For measuring heights with the phone' })), h('span', { class: 'vv', text: fmt(A.S.eyeHeight) }));
    eye.onclick = () => keypad({ kind: 'len', title: 'Height of your eyes', sub: 'From the floor you stand on to the phone held at eye level.', value: A.S.eyeHeight, min: 2, max: 8, onDone: (v) => { A.S.eyeHeight = v; eye.querySelector('.vv').textContent = fmt(v); A.saveSettings(); } });
    sheet({
      title: 'Settings',
      content: (api) => [
        h('div', { class: 'field' }, h('label', { text: 'Your name (goes on verified plans)' }), name),
        h('div', { class: 'g', style: { marginBottom: '12px' } }, eye),
        h('div', { class: 'field' }, h('label', { text: 'Address of the 3D page (for the customer link)' }), link),
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', text: 'Save', onclick: () => { A.S.executive = name.value.trim(); A.S.linkBase = link.value.trim(); A.saveSettings(); api.close(); toast('Saved'); } })),
        h('p', { class: 'cap', text: 'Roof Planner for the phone' + (state.version ? ', version ' + state.version.version + (state.version.build ? ' build ' + state.version.build : '') : '') + '. Developed by Shravan Chaudhary for ST Green Energy.' }),
      ],
    });
  };
  /* A plan file shared from this app or saved by the Windows app. */
  TB.importPlan = function () {
    const input = h('input', { type: 'file', accept: 'application/json,.json', style: { display: 'none' } });
    document.body.appendChild(input);
    input.onchange = async () => {
      const f = input.files && input.files[0];
      input.remove();
      if (!f) return;
      try {
        const data = JSON.parse(await f.text());
        const plans = Array.isArray(data.plans) ? data.plans : data.roof && data.site ? [data] : [];
        if (!plans.length) throw new Error('no plans');
        const have = new Set((await ST.listPlans()).map((x) => x.id));
        for (const raw of plans) {
          const p = PL.upgrade(raw, A.S);
          for (const k of ['verify', 'phone']) if (raw[k] != null) p[k] = raw[k];
          delete p.picture; // a picture is kept on the phone it was added on
          if (have.has(p.id)) p.id = p.id + '-' + Math.random().toString(36).slice(2, 5);
          await ST.savePlan(p);
        }
        toast(plans.length === 1 ? 'Plan brought in.' : plans.length + ' plans brought in.');
        A.showHome();
      } catch (e) { toast('That file is not a roof plan.'); }
    };
    input.click();
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
