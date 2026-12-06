/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The map picture and tracing on it. A screenshot of the house from Google Maps (the person's own
   picture: tracing on Google's map inside an app is not allowed by its terms) lies under the site.
   Tap the corners of a building to trace it: our house (then tap its front wall and type its
   length from the tape, which sets the scale of the picture and of everything traced), or a
   neighbour, one after the other. With north at the top of the picture the direction is known. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, CAM = RP.cam, PL = RP.plan, G = RP.geo, U = RP.units;
  const { h, icon, ic, sheet, toast, pick, pad, confirm } = RP.ui;
  const T = root.THREE;
  const PIC = (RP.picture = {});
  const texCache = new Map();
  let tr = null; // the tracing going on: { pts, step, kind, front }

  PIC.choose = function () {
    const inp = h('input', { type: 'file', accept: 'image/*' });
    inp.onchange = () => { const f = inp.files && inp.files[0]; if (f) PIC.add(f); };
    inp.click();
  };
  async function imageOf(blob) {
    const url = URL.createObjectURL(blob);
    const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = url; });
    return { img, url };
  }
  PIC.add = async function (blob) {
    const p = A.state.plan;
    if (!p) return;
    let img;
    try { img = (await imageOf(blob)).img; } catch (e) { toast('That picture cannot be opened.'); return; }
    const key = 'pic-' + p.id + '-' + Date.now();
    await RP.store.putPic(key, blob);
    const W = A.state.res.W, c = W.house ? W.house.c : [0, 0];
    // a first guess at the scale: a phone screenshot of one house and its street is about 60 m across
    const mpp = Math.round(60000 / Math.max(img.naturalWidth, 1));
    const old = p.picture && p.picture.key;
    A.change((q) => { q.picture = { key, w: img.naturalWidth, h: img.naturalHeight, mpp, ox: Math.round(c[0]), oy: Math.round(c[1]), rot: 0, show: true, north: false }; }, { keepPanels: true });
    if (old) RP.store.deletePic(old);
    texCache.clear();
    await PIC.load(A.state.plan);
    CAM.top(pictureBox(A.state.plan.picture));
    toast('Picture under the site. Trace the house on it: tap Trace.', 5000);
    A.setTab('build');
  };
  function pictureBox(pc) { const w = (pc.w * pc.mpp) / 2, hh = (pc.h * pc.mpp) / 2, r = Math.hypot(w, hh); return [pc.ox - r * 0.7, pc.oy - r * 0.7, pc.ox + r * 0.7, pc.oy + r * 0.7]; }
  PIC.load = async function (p) {
    if (!SC.ok) return;
    const pc = p && p.picture;
    if (!pc || !pc.key || pc.show === false) { SC.setPicture(null); return; }
    let tex = texCache.get(pc.key);
    if (!tex) {
      const blob = await RP.store.getPic(pc.key);
      if (!blob) { SC.setPicture(null); return; }
      const { img } = await imageOf(blob);
      tex = new T.Texture(img);
      tex.colorSpace = T.SRGBColorSpace;
      tex.anisotropy = 4;
      tex.needsUpdate = true;
      texCache.set(pc.key, tex);
    }
    SC.setPicture(tex, pc);
  };

  PIC.menu = function () {
    const p = A.state.plan, pc = p.picture;
    if (!pc) {
      sheet({ title: 'Map picture', sub: 'A screenshot of the house from Google Maps, satellite view, zoomed in. With north at the top if you can.', content: (api) => [
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', onclick: () => { api.close(); PIC.choose(); } }, ic('image', 20), 'Choose the picture')),
        h('p', { class: 'cap', text: 'Or share a screenshot to this app from the gallery. Tracing on the Google map itself inside an app is not allowed by Google; a picture you took is fine.' }),
      ] });
      return;
    }
    pick({ title: 'Map picture', sub: (pc.mpp ? 'About ' + U.mm(pc.mpp) + ' mm a dot. ' : '') + (pc.north ? 'North is up.' : ''), options: [
      { label: 'Trace buildings on it', icon: 'pencil', value: 'trace' },
      { label: pc.show === false ? 'Show it' : 'Hide it', icon: 'eye', value: 'show' },
      { label: pc.north ? 'North is up: yes' : 'North is up on the picture', sub: 'Sets which way the house faces from the traced front wall', icon: 'north', value: 'north' },
      { label: 'Scale from a length I know', icon: 'ruler', value: 'scale' },
      { label: 'Turn it 90°', icon: 'rotate', value: 'rot' },
      { label: 'Another picture', icon: 'image', value: 'new' },
      { label: 'Take it away', icon: 'trash', value: 'del', danger: true },
    ], onPick: (v) => {
      if (v === 'trace') PIC.startTrace();
      if (v === 'show') { A.change((q) => { q.picture.show = q.picture.show === false; }, { keepPanels: true }); PIC.load(A.state.plan); }
      if (v === 'north') northUp();
      if (v === 'scale') startScale();
      if (v === 'rot') { A.change((q) => { q.picture.rot = ((q.picture.rot || 0) + 90) % 360; q.picture.north = false; }, { keepPanels: true }); PIC.load(A.state.plan); }
      if (v === 'new') PIC.choose();
      if (v === 'del') { const key = pc.key; A.change((q) => { q.picture = null; }, { keepPanels: true }); RP.store.deletePic(key); PIC.load(A.state.plan); }
    } });
  };
  /* north at the top of the picture: the house faces where its wall 1 looks out on the picture */
  function northUp() {
    const p = A.state.plan, W = A.state.res.W;
    if (!W.house || !W.house.b.pts) return;
    // the picture's up is the plan's +y turned by the picture's own turn
    const e = G.edge(G.ccw(W.house.b.pts), 0);
    const nAng = G.angDeg(e.n) - (p.picture.rot || 0);
    // a plan direction at angle a (from +x, turning left) has the bearing 90 - a when +y is north
    const faces = G.norm360(90 - nAng);
    A.change((q) => { q.picture.north = true; q.site.faces = Math.round(faces * 10) / 10; }, { placeAgain: p.solar.mode === 'auto' });
    toast('The house faces ' + Math.round(faces) + '° ' + RP.sun.compass(faces) + ', from the picture.');
  }

  /* ---------- tracing ---------- */
  PIC.startTrace = function (o) {
    tr = { pts: [], step: 'corners', what: (o && o.what) || null };
    A.state.sel = null;
    A.setMode('trace');
    CAM.top(A.state.plan.picture ? pictureBox(A.state.plan.picture) : A.fitBox({ around: 6000 }));
  };
  PIC.endTrace = function () { tr = null; A.setMode(null); };
  const z0 = () => 15;
  PIC.traceTap = function (x, y) {
    if (!tr) return;
    const q = SC.planeAt(x, y, z0());
    if (!q) return;
    if (tr.step === 'front') { pickFront(q); return; }
    if (tr.step === 'scale') { scaleTap(q); return; }
    const pts = tr.pts;
    if (pts.length >= 3) {
      const s0 = SC.toScreen(pts[0][0], pts[0][1], z0());
      if (s0 && Math.hypot(s0[0] - x, s0[1] - y) < 26) { closeTrace(); return; }
    }
    let p = [q[0], q[1]];
    // square: a wall within 6 degrees of square to the first wall is made square
    if (pts.length >= 2) {
      const ax = G.edge([pts[0], pts[1]], 0).d, last = pts[pts.length - 1];
      const d = [p[0] - last[0], p[1] - last[1]], L = Math.hypot(d[0], d[1]);
      const along = (d[0] * ax[0] + d[1] * ax[1]) / L, across = (d[0] * -ax[1] + d[1] * ax[0]) / L;
      if (Math.abs(across) < 0.105) p = [last[0] + ax[0] * along * L, last[1] + ax[1] * along * L];
      else if (Math.abs(along) < 0.105) p = [last[0] - ax[1] * across * L, last[1] + ax[0] * across * L];
    }
    pts.push(p);
    RP.edit.buzz(8);
    A.redraw();
  };
  function closeTrace() {
    let pts = G.ccw(G.round(tr.pts));
    pts = G.tidy(pts, 50);
    if (pts.length < 3 || Math.abs(G.area(pts)) < 1e6 || G.selfCrosses(pts)) { toast('That outline crosses itself or is too small. Tap the corners again.'); tr.pts = []; A.redraw(); return; }
    tr.pts = pts;
    tr.step = 'what';
    A.redraw();
    whatSheet();
  }
  function whatSheet() {
    const W = A.state.res.W;
    const opts = [
      { label: 'Our house', sub: W.house ? 'Its outline becomes this; then tap its front wall' : 'Then tap its front wall', icon: 'house', value: 'house' },
      { label: 'A neighbour', sub: 'Floors next', icon: 'house', value: 'neighbour' },
      { label: 'A part floor on our house', icon: 'floors', value: 'part' },
      { label: 'A mumty or room on our house', icon: 'stairs', value: 'mumty' },
    ];
    pick({ title: 'What did you trace?', options: opts, onPick: (v) => place(v) });
  }
  function place(kind) {
    const W = A.state.res.W, pts = tr.pts;
    if (kind === 'house') { tr.step = 'front'; tr.kind = 'house'; A.redraw(); toast('Tap the front wall: the gate side.', 4000); return; }
    let id = null;
    A.change((p) => {
      if (kind === 'neighbour') {
        const b = PL.makeBlock(p, 'neighbour', G.centroid(pts));
        b.pts = pts; b.how = 'traced'; b.floors = 2;
        p.blocks.push(b); id = b.id;
      } else {
        const host = W.house;
        const b = PL.makeBlock(p, kind, G.centroid(pts), { on: host ? host.id : null });
        b.pts = pts;
        p.blocks.push(b); id = b.id;
      }
    }, { keepPanels: true });
    tr.pts = [];
    tr.step = 'corners';
    A.redraw();
    if (kind === 'neighbour' && id) floorsFor(id);
    else toast('Traced. Trace the next one, or tap Done.');
  }
  function floorsFor(id) {
    pick({ title: 'How many floors?', sub: 'Count them from the road. Type the height later if you measure it.', options: [1, 2, 3, 4, 5, 6].map((n) => ({ label: n === 1 ? 'G' : 'G+' + (n - 1), sub: U.mm(n * A.S.floorH) + ' high', value: n })), onPick: (n) => { A.change((p) => { const b = p.blocks.find((x) => x.id === id); if (b) { b.floors = n; b.how = 'floors'; } }, { keepPanels: true }); toast('Next building, or Done.'); } });
  }
  /* our house: the front wall becomes wall 1; its length from the tape scales everything traced */
  function pickFront(q) {
    const pts = tr.pts;
    let best = null;
    pts.forEach((_, i) => { const e = G.edge(pts, i), d = G.distSeg(q, e.a, e.b); if (!best || d < best.d) best = { d, i }; });
    const k = best.i;
    const ordered = pts.slice(k).concat(pts.slice(0, k));
    const e = G.edge(ordered, 0);
    tr.step = 'corners';
    const traced = tr.pts;
    tr.pts = [];
    A.redraw();
    pad({ title: 'Front wall of the house', sub: 'Its length from the tape, outside to outside. The picture and everything traced take this scale. Skip to keep the picture\'s own.', value: Math.round(e.len), min: 1000, max: 300000, allowEmpty: true, onDone: (v) => {
      const kk = v ? v / e.len : 1;
      A.change((p) => {
        const H = p.blocks.find((b) => b.kind === 'house');
        let house = H;
        if (!house) { house = PL.makeBlock(p, 'house', G.centroid(ordered), { floors: 2 }); p.blocks.push(house); }
        const oldC = house.pts ? G.centroid(G.ccw(house.pts)) : null;
        house.pts = G.round(ordered);
        house.m = v ? { e0: 1 } : {};
        // the things on the house come along with it
        if (oldC) {
          const nc = G.centroid(house.pts), kids = PL.descendants(p, house.id);
          PL.moveBy(p, kids, nc[0] - oldC[0], nc[1] - oldC[1]);
        }
        if (kk !== 1) scaleSite(p, kk, ordered[0]);
      });
      toast(v ? 'House traced and the picture scaled. Trace the neighbours next.' : 'House traced. Trace the neighbours next.', 4500);
    } });
  }
  /* everything traced and the picture grow or shrink round one point */
  function scaleSite(p, k, o) {
    const sc = (v) => [Math.round(o[0] + (v[0] - o[0]) * k), Math.round(o[1] + (v[1] - o[1]) * k)];
    for (const b of p.blocks) {
      if (b.pts && (b.how === 'traced' || b.kind === 'house' || !b.on)) b.pts = b.pts.map(sc);
      else if (b.pts && b.on) { const c = G.centroid(b.pts), n = sc(c); b.pts = b.pts.map((v) => [v[0] + n[0] - c[0], v[1] + n[1] - c[1]]); }
      else if (b.cx != null) { const n = sc([b.cx, b.cy]); b.cx = n[0]; b.cy = n[1]; }
    }
    for (const t of p.tables) { const n = sc([t.cx, t.cy]); t.cx = n[0]; t.cy = n[1]; }
    if (p.picture) { p.picture.mpp = Math.round(p.picture.mpp * k * 100) / 100; const n = sc([p.picture.ox, p.picture.oy]); p.picture.ox = n[0]; p.picture.oy = n[1]; }
  }
  /* scale from any two points of a known distance */
  function startScale() {
    tr = { pts: [], step: 'scale' };
    A.state.sel = null;
    A.setMode('trace');
    CAM.top(pictureBox(A.state.plan.picture));
    toast('Tap the two ends of a length you know.', 4000);
  }
  function scaleTap(q) {
    tr.pts.push([q[0], q[1]]);
    A.redraw();
    if (tr.pts.length < 2) return;
    const [a, b] = tr.pts, d = Math.hypot(b[0] - a[0], b[1] - a[1]);
    pad({ title: 'How long is it?', sub: 'From the tape.', value: Math.round(d), min: 100, max: 500000, onDone: (v) => {
      const k = v / d;
      A.change((p) => { p.picture.mpp = Math.round(p.picture.mpp * k * 100) / 100; p.picture.ox = Math.round(a[0] + (p.picture.ox - a[0]) * k); p.picture.oy = Math.round(a[1] + (p.picture.oy - a[1]) * k); }, { keepPanels: true });
      PIC.load(A.state.plan);
      PIC.endTrace();
      toast('Picture scaled.');
    } });
  }

  /* the tray while tracing, and the marks on the view */
  PIC.traceTray = function (t) {
    const n = tr ? tr.pts.length : 0;
    const say = !tr ? '' : tr.step === 'scale' ? 'Tap the two ends of a length you know (' + n + ' of 2).' : tr.step === 'front' ? 'Tap the front wall of the house: the gate side.' : n < 3 ? 'Tap each corner of a building, going round it. ' + (n ? n + ' so far.' : '') : 'Tap the first corner again to close it (' + n + ' corners).';
    t.appendChild(h('div', { class: 'selhead' }, h('span', { class: 'it soft', html: icon('pencil', 18) }), h('div', { class: 'm' }, h('b', { text: tr && tr.step === 'scale' ? 'Scale the picture' : 'Trace buildings' }), h('span', { text: say }))));
    t.appendChild(h('div', { class: 'btns' },
      n ? h('button', { class: 'bt gy', onclick: () => { tr.pts.pop(); A.redraw(); } }, ic('undo', 18), 'Last corner') : null,
      n >= 3 && tr.step === 'corners' ? h('button', { class: 'bt tn', onclick: closeTrace }, ic('check', 18), 'Close it') : null,
      h('button', { class: 'bt f', onclick: () => PIC.endTrace() }, 'Done')));
    t.appendChild(h('p', { class: 'hint', html: 'One finger slides the picture, two fingers zoom. Walls within 6° of square are made square.' }));
  };
  PIC.placeMarks = function (layer, nodes) {
    if (!tr) return;
    const pts = tr.pts;
    const sp = pts.map((p) => SC.toScreen(p[0], p[1], z0()));
    if (sp.length > 1 && sp.every(Boolean)) {
      const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      const pl = document.createElementNS('http://www.w3.org/2000/svg', 'polyline');
      pl.setAttribute('points', sp.map((s) => s.join(',')).join(' '));
      pl.setAttribute('fill', 'none'); pl.setAttribute('stroke', '#1F5FBF'); pl.setAttribute('stroke-width', '3');
      svg.appendChild(pl);
      layer.appendChild(svg); nodes.push(svg);
    }
    sp.forEach((s, i) => { if (!s) return; const n = h('div', { class: 'tp' + (i === 0 ? ' first' : ''), style: { left: s[0] + 'px', top: s[1] + 'px' } }); layer.appendChild(n); nodes.push(n); });
    if (tr.step === 'front') {
      const all = tr.pts.length ? tr.pts : [];
      // each wall's length; a tap on it picks that wall as the front
      all.forEach((_, i) => {
        const e = G.edge(all, i), mid = [(e.a[0] + e.b[0]) / 2, (e.a[1] + e.b[1]) / 2], m = SC.toScreen(mid[0], mid[1], z0());
        if (!m) return;
        const n = h('div', { class: 'wl plain', style: { left: m[0] + 'px', top: m[1] + 'px' }, text: U.mm(e.len) });
        n.addEventListener('click', (ev) => { ev.stopPropagation(); if (tr && tr.step === 'front') pickFront(mid); });
        layer.appendChild(n); nodes.push(n);
      });
    }
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
