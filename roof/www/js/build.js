/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The Build tab: the blocks of the site, the Add tray, and the card of the picked block with
   every size as a number to tap and type (mm, with the feet beside it). */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, PL = RP.plan, G = RP.geo, U = RP.units;
  const { h, icon, ic, sheet, toast, pick, pad, confirm } = RP.ui;
  const B = (RP.build = {});
  const K = PL.KINDS;
  const floorsWord = (n) => (n === 1 ? 'G' : 'G+' + (n - 1));

  /* ---------- the tray with nothing picked ---------- */
  B.tray = function (t) {
    const st = A.state, res = st.res, p = st.plan;
    if (!res) return;
    const W = res.W;
    const faces = p.site.faces;
    t.appendChild(h('div', { class: 'row' },
      h('button', { class: 'cd' + (faces == null ? ' ask' : ''), onclick: B.direction }, h('small', { text: 'House faces' }), h('b', { text: faces == null ? 'Set it' : Math.round(faces) + '° ' + RP.sun.compass(faces) })),
      h('button', { class: 'cd', onclick: () => RP.picture.menu() }, h('small', { text: 'Map picture' }), h('b', { text: p.picture ? (p.picture.show === false ? 'Hidden' : 'On') : 'Add' })),
      h('button', { class: 'cd', onclick: () => RP.picture.startTrace() }, h('small', { text: 'Trace' }), h('b', { text: 'Buildings' })),
      h('button', { class: 'cd', onclick: () => B.floorHeight() }, h('small', { text: 'One floor' }), h('b', { text: U.mm(A.S.floorH) }))));
    const tile = (w) => h('button', { class: 'tile', onclick: () => A.select({ kind: 'block', id: w.id }) }, ic(w.k.icon || 'cube', 22), h('span', { text: w.label }), h('small', { class: 'num', text: w.shape === 'zone' || w.shape === 'hole' ? U.mm(Math.round(Math.sqrt(w.area))) : U.mm(w.h) }));
    const ours = W.list.filter((w) => w.own), around = W.list.filter((w) => !w.own);
    t.appendChild(h('div', { class: 'tlbl', text: 'Our house' }));
    t.appendChild(h('div', { class: 'row' }, ours.map(tile)));
    t.appendChild(h('div', { class: 'tlbl', text: around.length ? 'Around' : 'Around: nothing yet' }));
    if (around.length) t.appendChild(h('div', { class: 'row' }, around.map(tile)));
    t.appendChild(h('p', { class: 'hint', html: '<b>Tap</b> a block to pick it. <b>Hold</b> a block to move it. <b>Add</b> puts a new block where you look.' }));
  };

  /* ---------- adding ---------- */
  const GROUPS = [
    ['House', ['floor', 'part', 'room', 'mumty', 'wall', 'chajja', 'balcony']],
    ['On the roof', ['duct', 'tank', 'stand', 'ac', 'heater', 'dish', 'shed', 'pots', 'free', 'box']],
    ['Around', ['neighbour', 'nmumty', 'tree', 'pole', 'hoarding']],
    ['Solar', ['table', 'theirs']],
  ];
  const LABEL = { nmumty: 'Neighbour with mumty', table: 'Our panels', theirs: 'Panels already there' };
  B.addSheet = function () {
    sheet({ title: 'Add a block', sub: 'It lands where you are looking. Then drag it anywhere, onto any block.', content: (api) => GROUPS.map(([name, kinds]) => [
      h('div', { class: 'lbl', text: name }),
      h('div', { class: 'chips' }, kinds.map((k) => h('button', { class: 'chip', onclick: () => { api.close(); B.add(k); } }, ic((K[k] && K[k].icon) || (k === 'nmumty' ? 'house' : 'panel'), 16), LABEL[k] || K[k].label))),
    ]) });
  };
  /* where to put a new block: on the top under the middle of the screen */
  function target(kind) {
    const s = SC.size(), W = A.state.res.W;
    const hit = SC.pick(s[0] / 2, s[1] / 2, { skip: (u) => u.kind === 'table' });
    let on = null, at = null;
    if (hit && hit.kind === 'block') {
      const w = W.by.get(hit.id);
      // standing on a surface that can hold things; a thing on the roof goes onto the roof under it
      let x = w;
      while (x && (x.round || x.shape === 'zone' || x.shape === 'hole' || x.shape === 'tree' || (x.k.item && x.shape !== 'sheet'))) x = x.parent ? W.by.get(x.parent) : null;
      if (x) { on = x.id; at = hit.p.slice(0, 2); }
    }
    if (!at) { const g = SC.planeAt(s[0] / 2, s[1] / 2, 0); at = g || (W.house ? W.house.c : [0, 0]); }
    const k = K[kind] || K.room;
    if (k.group === 'around' || kind === 'nmumty' || kind === 'house') on = null;
    else if (!on && W.house) { on = W.house.id; at = W.house.c.slice(); }
    return { on, at };
  }
  /* the default size, shrunk to fit what it stands on, turned square to it, kept inside */
  function fitIn(plan, b, P) {
    if (!P || !b.pts) return;
    const e = G.edge(P.inner, 0), a = Math.atan2(e.d[1], e.d[0]);
    const c = G.centroid(b.pts);
    const l = G.edge(b.pts, 0).len, w = G.edge(b.pts, 1).len;
    const bb = P.inner.map((v) => [(v[0] - c[0]) * e.d[0] + (v[1] - c[1]) * e.d[1], -(v[0] - c[0]) * e.d[1] + (v[1] - c[1]) * e.d[0]]);
    const box = G.bbox(bb);
    const k = Math.min(1, ((box[2] - box[0]) * 0.8) / l, ((box[3] - box[1]) * 0.8) / w);
    b.pts = G.round(G.rect(c[0], c[1], Math.round((l * k) / 10) * 10, Math.round((w * k) / 10) * 10, a));
    // in from the edges, toward the middle of the roof, until it is inside
    for (let i = 0; i < 20 && !G.inside(b.pts, P.inner, 5); i++) {
      const cc = G.centroid(b.pts), d = [(P.c[0] - cc[0]) * 0.15, (P.c[1] - cc[1]) * 0.15];
      b.pts = b.pts.map((v) => [Math.round(v[0] + d[0]), Math.round(v[1] + d[1])]);
    }
  }
  /* a building on the ground: where the screen looks, moved clear of the buildings already there */
  function clearSpot(W, b) {
    for (let i = 0; i < 12; i++) {
      const hitB = W.roots.find((r) => r.id !== b.id && r.shape === 'prism' && G.overlap(r.poly, b.pts || G.circle(b.cx, b.cy, b.d / 2, 12)));
      if (!hitB) return;
      const dx = hitB.bb[2] - Math.min(...(b.pts || [[b.cx - b.d / 2, 0]]).map((v) => v[0])) + 10;
      if (b.pts) b.pts = b.pts.map((v) => [v[0] + dx, v[1]]); else b.cx += dx;
    }
  }
  B.add = function (kind) {
    if (kind === 'table') return RP.solarui.addTable();
    if (kind === 'theirs') return RP.solarui.addTable(true);
    const W = A.state.res.W;
    const { on, at } = target(kind === 'nmumty' ? 'neighbour' : kind);
    let id = null;
    A.change((p) => {
      const P = on ? W.by.get(on) : null;
      const a = P ? Math.atan2(G.edge(P.inner, 0).d[1], G.edge(P.inner, 0).d[0]) : 0;
      const real = kind === 'nmumty' ? 'neighbour' : kind;
      const b = PL.makeBlock(p, real, at, { on, a });
      if (kind === 'floor' && P && P.b.pts) { b.pts = G.round(P.inner.map((v) => v.slice())); }
      else if (P) fitIn(p, b, P);
      if (!P && b.pts) clearSpot(W, b);
      if (real === 'neighbour') { b.how = 'floors'; if (kind === 'nmumty') b.par = { h: A.S.parapetH, t: A.S.parapetT }; }
      p.blocks.push(b);
      if (kind === 'nmumty') {
        const c = G.centroid(b.pts), e = G.edge(b.pts, 0), f = G.edge(b.pts, 1);
        const m = PL.makeBlock(p, 'mumty', [c[0] - e.d[0] * e.len * 0.25 + f.d[0] * f.len * 0.25, c[1] - e.d[1] * e.len * 0.25 + f.d[1] * f.len * 0.25], { on: b.id });
        p.blocks.push(m);
        const tk = PL.makeBlock(p, 'tank', G.centroid(m.pts), { on: m.id });
        p.blocks.push(tk);
      }
      id = b.id;
    }, { keepPanels: true });
    if (id) { A.state.tab = 'build'; A.select({ kind: 'block', id }); RP.edit.buzz(10); }
  };

  /* ---------- the card of the picked block ---------- */
  function cell(label, value, onclick, cls) {
    return h('button', { class: 'cd' + (cls ? ' ' + cls : ''), onclick }, h('small', { text: label }), typeof value === 'string' ? h('b', { text: value }) : value);
  }
  const lenCell = (label, mm, measured, onclick) => cell(label, A.len(mm), onclick, measured === false ? 'ask' : '');
  function setBlock(id, fn, o) { A.change((p) => { const b = p.blocks.find((x) => x.id === id); if (b) fn(b, p); }, o); }

  B.card = function (t, w) {
    const st = A.state, b = w.b, k = w.k, W = st.res.W;
    const head = h('div', { class: 'selhead' },
      h('span', { class: 'it soft', html: icon(k.icon || 'cube', 18) }),
      h('div', { class: 'm' }, h('b', { text: w.label }), h('span', { text: 'on ' + w.where + (w.own ? '' : ' · theirs') })),
      h('button', { class: 'cb gray', 'aria-label': 'Done', html: icon('x', 18, 2.4), onclick: () => A.select(null) }));
    t.appendChild(head);
    if (st.mode === 'shape') { shapeTray(t, w); return; }
    const cells = [];
    const m = b.m || {};
    const rect = b.pts && PL.isRect(b.pts);
    if (b.pts) {
      const pts = G.ccw(b.pts);
      if (rect) {
        cells.push(lenCell(w.shape === 'hole' ? 'Opening' : 'Length', G.edge(pts, 0).len, !!m.e0, () => typeSide(w, 0)));
        cells.push(lenCell('Width', G.edge(pts, 1).len, !!m.e1, () => typeSide(w, 1)));
      } else {
        cells.push(cell('Shape', pts.length + ' walls', () => A.setMode('shape')));
        cells.push(cell('Area', h('b', { class: 'num', text: (w.area / 1e6).toFixed(1) + ' m²' }), () => A.setMode('shape')));
      }
    } else cells.push(lenCell(w.shape === 'tree' ? 'Crown' : 'Size', b.d, !!m.d, () => pad({ title: (w.shape === 'tree' ? 'Crown of the ' : 'Size of the ') + w.label.toLowerCase(), sub: 'Across, outside to outside.', value: b.d, min: 20, max: 60000, onDone: (v) => setBlock(b.id, (x) => { x.d = v; x.m = Object.assign({}, x.m, { d: 1 }); }) })));
    if (w.shape !== 'zone' && w.shape !== 'hole') {
      const fl = b.floors ? floorsWord(b.floors) + ' · ' : '';
      cells.push(cell('Height', h('span', { class: 'ln' }, h('b', { class: 'num', text: fl + U.mm(w.h) }), A.S.feet !== 'pad' ? h('small', { class: 'num', text: U.ft(w.h) }) : null), () => typeHeight(w), m.h || b.how === 'tape' || b.how === 'laser' || b.how === 'typed' ? '' : 'ask'));
    }
    if (w.shape === 'hole') {
      cells.push(cell('Cover', ({ tattar: 'Tattar', tin: 'Tin sheet', open: 'Open' })[b.cover || 'tattar'] || 'Tattar', () => pick({ title: 'Cover of the duct', sub: 'On a tattar or a tin sheet the legs of the structure may stand. An open duct keeps them off.', options: [['tattar', 'Tattar (grill on top)'], ['tin', 'Tin sheet'], ['open', 'Open, nothing on it']].map(([v, l]) => ({ label: l, value: v, on: (b.cover || 'tattar') === v })), onPick: (v) => setBlock(b.id, (x) => { x.cover = v; }) })));
      cells.push(lenCell('Kerb', b.kerb || 0, true, () => pad({ title: 'Kerb round the duct', sub: 'A low wall round the opening, if there is one. 0 when it is flush with the roof.', value: b.kerb || 0, min: 0, max: 2000, onDone: (v) => setBlock(b.id, (x) => { x.kerb = v; }) })));
    }
    if (w.kind === 'tank' || w.kind === 'stand') cells.push(cell('Litres', String(b.litres || 1000), () => pick({ title: 'Tank size', options: Object.keys(PL.LITRES).map((l) => ({ label: l + ' litres', sub: U.mm(PL.LITRES[l][0]) + ' across, ' + U.mm(PL.LITRES[l][1]) + ' high', value: +l, on: +l === (b.litres || 1000) })), onPick: (v) => setBlock(b.id, (x) => { x.litres = v; x.d = PL.LITRES[v][0]; x.h = PL.LITRES[v][1]; }) })));
    if (w.shape === 'tree') cells.push(lenCell('Trunk', b.trunk || 2500, true, () => pad({ title: 'Trunk to the first branches', value: b.trunk || 2500, min: 0, max: 30000, onDone: (v) => setBlock(b.id, (x) => { x.trunk = v; }) })));
    // where it is: from the walls of what it stands on, or the gap to our house
    for (const d of PL.wallDists(W, w)) cells.push(lenCell(d.inside ? 'From wall ' + (d.i + 1) : 'Gap to wall ' + (d.i + 1), Math.max(0, d.d), !!m.pos, () => typeDist(w, d)));
    if (k.lift || b.lift) cells.push(lenCell('Lift', b.lift || 0, true, () => pad({ title: 'Lift above what it stands on', sub: 'A chajja over a door, a tank on a stand.', value: b.lift || 0, min: 0, max: 30000, onDone: (v) => setBlock(b.id, (x) => { x.lift = v; }) })));
    if (w.shape === 'prism' && (k.room || w.kind === 'balcony' || w.kind === 'wall')) cells.push(cell('Parapet', b.par && b.par.h ? A.len(b.par.h) : 'Off', () => parapet(w)));
    if (w.own && w.shape === 'prism' && k.room) cells.push(cell('Panels on it', (b.solar != null ? b.solar : k.solar) ? 'Yes' : 'No', () => setBlock(b.id, (x) => { x.solar = !(x.solar != null ? x.solar : k.solar); })));
    t.appendChild(h('div', { class: 'cards' }, cells));
    const acts = [];
    if (b.pts) acts.push(h('button', { class: 'chip', onclick: () => A.setMode('shape') }, ic('pencil', 16), 'Shape'));
    if (b.pts) acts.push(h('button', { class: 'chip', onclick: () => turnPad(w) }, ic('rotate', 16), 'Turn'));
    acts.push(h('button', { class: 'chip', onclick: () => copy(w) }, ic('copy', 16), 'Copy'));
    acts.push(h('button', { class: 'chip', onclick: () => del(w) }, ic('trash', 16), 'Delete'));
    t.appendChild(h('div', { class: 'row acts2' }, acts));
  };

  function shapeTray(t, w) {
    const c = RP.edit.corner();
    t.appendChild(h('p', { class: 'hint', html: '<b>Drag</b> a corner. <b>Tap +</b> on a wall to add a corner. <b>Tap a wall\'s number</b> to type its length from the tape. Corners click square to the walls.' }));
    t.appendChild(h('div', { class: 'btns' },
      c != null && w.b.pts && w.b.pts.length > 3 ? h('button', { class: 'bt rf', onclick: () => RP.edit.removeCorner(w, c) }, ic('trash', 18), 'Remove corner ' + (c + 1)) : null,
      h('button', { class: 'bt f', onclick: () => { RP.edit.setCorner(null); A.setMode(null); } }, ic('check', 18), 'Done')));
  }

  /* length (edge 1) or width (edge 2) of a rectangle; both walls that way get the number */
  function typeSide(w, i) {
    const pts = G.ccw(w.b.pts), e = G.edge(pts, i);
    pad({ title: (i === 0 ? 'Length' : 'Width') + ' of the ' + w.label.toLowerCase(), sub: i === 0 ? 'Along wall 1 (and wall 3).' : 'Along wall 2 (and wall 4).', value: Math.round(e.len), min: 50, max: 300000, onDone: (v) => setBlock(w.id, (x) => {
      x.pts = PL.edgeLenPts(x.pts, i, v);
      x.m = Object.assign({}, x.m, { ['e' + i]: 1, ['e' + (i + 2)]: 1 });
    }) });
  }
  function typeHeight(w) {
    const b = w.b, k = w.k;
    const fh = PL.floorHOf(b, A.S);
    let presets = null;
    if (k.floors) {
      presets = [1, 2, 3, 4, 5].map((n) => ({ label: floorsWord(n) + ' · ' + U.mm(n * fh), value: -n, on: b.floors === n }));
      presets.push({ label: 'One floor here: ' + U.mm(fh), value: 'fh' });
    } else if (k.h) presets = [{ label: 'Usual ' + U.mm(k.h), value: k.h }];
    // measured with the phone: a thing on our roof from two aims, a building around from its distance
    const near = w.own;
    const measure = () => RP.tools.height({ kind: near ? 'on' : 'far', title: 'Height of the ' + w.label.toLowerCase(), distance: near ? null : distanceTo(w), onDone: (v) => setBlock(w.id, (x) => {
      const H = A.state.res.W.house;
      delete x.floors;
      // far: the tool gives how far its top is above the roof the person stands on
      x.h = Math.max(100, Math.round(near ? v : (H ? H.top : 0) + v - w.base - (w.par ? w.par.h : 0)));
      x.how = near ? 'tape' : 'phone';
      x.m = Object.assign({}, x.m, { h: 1 });
    }) });
    pad({ title: 'Height of the ' + w.label.toLowerCase(), sub: k.floors ? 'Floors of ' + U.mm(fh) + ' each, or the height typed by hand.' : 'From what it stands on to its top' + (w.shape === 'prism' && k.room ? ', without the parapet.' : '.'), value: w.h, min: 50, max: 200000, presets,
      extra: { label: 'Measure with the phone', icon: 'camera', run: measure },
      onDone: (v) => {
        if (v === 'fh') return pad({ title: 'One floor of the ' + w.label.toLowerCase(), sub: 'Only this building. The usual one is in Build, One floor.', value: fh, min: 2000, max: 6000, onDone: (x) => setBlock(w.id, (y) => { y.floorH = x; if (!y.floors) y.floors = Math.max(1, Math.round((y.h || x) / x)); delete y.h; }) });
        setBlock(w.id, (x) => {
          if (v < 0) { x.floors = -v; delete x.h; x.how = 'floors'; x.m = Object.assign({}, x.m); delete x.m.h; return; }
          delete x.floors; x.h = v; x.m = Object.assign({}, x.m, { h: 1 }); if (!w.own) x.how = 'typed';
        });
      } });
  }
  /* from where the person stands on our roof to a building around: the gap plus half our roof */
  function distanceTo(w) {
    const H = A.state.res.W.house;
    if (!H) return 10000;
    return Math.round(G.polyDist(w.poly, H.poly) + Math.sqrt(H.area) / 2);
  }
  function typeDist(w, d) {
    pad({ title: (d.inside ? 'From wall ' : 'Gap to our wall ') + (d.i + 1), sub: d.inside ? 'From the inside face of the wall to the nearest side of the ' + w.label.toLowerCase() + '.' : 'From our wall to the nearest side of the ' + w.label.toLowerCase() + '.', value: Math.max(0, d.d), min: 0, max: 100000, onDone: (v) => {
      const move = v - d.d;
      const n = d.inside ? [-d.e.n[0], -d.e.n[1]] : d.e.n;
      A.change((p) => {
        const ids = [w.id].concat(PL.descendants(p, w.id));
        PL.moveBy(p, ids, n[0] * move, n[1] * move);
        const b = p.blocks.find((x) => x.id === w.id);
        b.m = Object.assign({}, b.m, { pos: 1 });
      });
    } });
  }
  function parapet(w) {
    const b = w.b;
    pick({ title: 'Parapet on the ' + w.label.toLowerCase(), sub: b.par && b.par.h ? U.mm(b.par.h) + ' high, ' + U.mm(b.par.t) + ' thick' : 'None now', options: [
      { label: b.par && b.par.h ? 'Height ' + A.lenText(b.par.h) : 'Add a parapet', icon: 'height', value: 'h' },
      { label: 'Thickness ' + A.lenText((b.par && b.par.t) || A.S.parapetT), icon: 'width', value: 't' },
      { label: 'No parapet', icon: 'x', value: 'off', danger: true },
    ], onPick: (v) => {
      if (v === 'off') setBlock(w.id, (x) => { x.par = null; });
      if (v === 'h') pad({ title: 'Parapet height', sub: 'From the roof to the top of the wall.', value: (b.par && b.par.h) || A.S.parapetH, min: 50, max: 3000, presets: [600, 900, 1050].map((x) => ({ label: U.mm(x) + ' · ' + U.ft(x), value: x })), onDone: (x) => setBlock(w.id, (y) => { y.par = { h: x, t: (y.par && y.par.t) || A.S.parapetT }; }) });
      if (v === 't') pad({ title: 'Parapet thickness', sub: 'Brick with plaster: about 150 (a half brick) or 250 (a full brick).', value: (b.par && b.par.t) || A.S.parapetT, min: 50, max: 600, presets: [115, 150, 230, 250].map((x) => ({ label: U.mm(x), value: x })), onDone: (x) => setBlock(w.id, (y) => { y.par = { h: (y.par && y.par.h) || A.S.parapetH, t: x }; }) });
    } });
  }
  function turnPad(w) {
    const base = G.angDeg(G.edge(w.poly, 0).d);
    const P = w.parent ? A.block(w.parent) : null;
    const wall = P ? G.angDeg(G.edge(P.inner, 0).d) : 0;
    const turn = (deg) => A.change((p) => PL.turnBy(p, [w.id].concat(PL.descendants(p, w.id)), w.c, (deg * Math.PI) / 180));
    pad({ kind: 'num', unit: '°', title: 'Turn the ' + w.label.toLowerCase(), sub: 'Degrees, turning left. Or drag the round knob on the view.', value: 0, min: -360, max: 360, presets: [
      { label: '+90°', value: 90 }, { label: '−90°', value: -90 }, { label: 'Square to the walls', value: 'sq' },
    ], onDone: (v) => { if (v === 'sq') { let d = G.norm180(wall - base); while (d > 45) d -= 90; while (d < -45) d += 90; turn(d); } else if (v) turn(v); } });
  }
  function copy(w) {
    let id = null;
    A.change((p) => {
      const ids = [w.id].concat(PL.descendants(p, w.id));
      const map = new Map();
      const src = p.blocks.filter((b) => ids.includes(b.id));
      // beside the original: across its width, or on the ground right next to it
      const e = w.b.pts ? G.edge(G.ccw(w.b.pts), 0) : { d: [1, 0], len: w.b.d || 1000 };
      const shift = [e.d[0] * (e.len + (w.parent ? 300 : 0)), e.d[1] * (e.len + (w.parent ? 300 : 0))];
      for (const b of src) { const c = PL.clone(b); c.id = PL.newId(p, 'b'); map.set(b.id, c.id); p.blocks.push(c); }
      for (const b of p.blocks) if (map.has(b.id) === false && [...map.values()].includes(b.id)) { /* new */ }
      for (const [oldId, newId] of map) {
        const c = p.blocks.find((x) => x.id === newId);
        if (c.on && map.has(c.on)) c.on = map.get(c.on);
        if (c.pts) c.pts = c.pts.map((v) => [Math.round(v[0] + shift[0]), Math.round(v[1] + shift[1])]);
        else { c.cx = Math.round(c.cx + shift[0]); c.cy = Math.round(c.cy + shift[1]); }
        if (oldId === w.id) id = newId;
      }
      for (const t of p.tables.filter((x) => ids.includes(x.on) && x.ours === false)) {
        const c = PL.clone(t); c.id = PL.newId(p, 't'); c.on = map.get(t.on); c.cx = Math.round(c.cx + shift[0]); c.cy = Math.round(c.cy + shift[1]); p.tables.push(c);
      }
    }, { keepPanels: true });
    if (id) A.select({ kind: 'block', id });
  }
  async function del(w) {
    const kids = PL.descendants(A.state.plan, w.id);
    if (w.id === (A.state.res.W.house || {}).id && !(await confirm({ title: 'Delete the house?', text: 'Everything on it goes too: ' + (kids.length ? kids.length + ' blocks and ' : '') + 'the panels.', yes: 'Delete', danger: true }))) return;
    A.change((p) => {
      const ids = [w.id].concat(kids);
      p.blocks = p.blocks.filter((b) => !ids.includes(b.id));
      p.tables = p.tables.filter((t) => !ids.includes(t.on));
    });
    A.select(null);
    toast(w.label + ' deleted. Undo brings it back.');
  }

  /* ---------- the direction, the floor height ---------- */
  B.direction = function () {
    const p = A.state.plan;
    const pts = [['N', 0], ['NE', 45], ['E', 90], ['SE', 135], ['S', 180], ['SW', 225], ['W', 270], ['NW', 315]];
    sheet({ title: 'Which way the house faces', sub: 'Where the front of the house (wall 1, the gate side) looks out to.', content: (api) => [
      h('div', { class: 'dirs' }, pts.map(([n, b]) => h('button', { class: 'chip' + (p.site.faces === b ? ' on' : ''), text: n, onclick: () => { api.close(); setFaces(b); } }))),
      h('div', { class: 'acts pad', style: { marginTop: '14px' } },
        h('button', { class: 'bt f bl', onclick: () => { api.close(); RP.tools.compass({ onDone: setFaces }); } }, ic('compass', 20), 'Use the phone\'s compass'),
        h('button', { class: 'bt tn bl', onclick: () => { api.close(); pad({ kind: 'num', unit: '°', title: 'Faces, degrees from north', sub: 'East is 90, south 180, west 270.', value: p.site.faces == null ? 180 : p.site.faces, min: 0, max: 359.9, onDone: setFaces }); } }, ic('pencil', 20), 'Type the degrees')),
      h('div', { class: 'nt gold' }, h('span', { html: icon('info', 18) }), h('span', { text: 'A phone compass near steel or a car can be 10° off. A map picture with north at the top is more exact: Map picture, then North is up.' })),
    ] });
  };
  function setFaces(b) { A.change((p) => { p.site.faces = Math.round(G.norm360(b) * 10) / 10; }, { placeAgain: A.state.plan.solar.mode === 'auto' }); }
  B.setFaces = setFaces;
  B.floorHeight = function () {
    pad({ title: 'Height of one floor', sub: 'Used for G, G+1, G+2 on every house, ours and the neighbours. A house can have its own in its card.', value: A.S.floorH, min: 2000, max: 6000, presets: [3048, 3200, 3353].map((v) => ({ label: U.ft(v) + ' · ' + U.mm(v), value: v })), onDone: (v) => { A.S.floorH = v; A.saveSettings(); A.evaluate(); } });
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
