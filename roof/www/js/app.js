/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* State and flow: the plans on the phone, opening and saving, every change with undo, the site
   worked out again after each change, the panels placed in the background, the shade counted once
   the screen is still. */
(function (root) {
  const RP = root.RP;
  const { h, icon, ic, sheet, toast, confirm, pick } = RP.ui;
  const U = RP.units, PL = RP.plan, R = RP.report, SC = RP.scene, CAM = RP.cam, SH = RP.shade;
  const A = (RP.app = {});
  const state = (A.state = { screen: 'home', plan: null, res: null, sel: null, tab: 'build', undo: [], redo: [], mode: null, moveAll: false, score: false, zone: false, play: false, busy: false, job: 0, shadeBusy: false });
  A.S = PL.mergeDeep(PL.SETTINGS, {});
  const $ = (id) => document.getElementById(id);

  /* ---------- settings ---------- */
  // the additional notes drafted for 5.4, as saved by its Additional notes sheet
  const OLD_POINTS = [
    'Additional charges are added to the project cost and are paid with the design approval payment.',
    'The inverter is planned on the ground floor. An inverter on the terrace is charged \u20b9 ____ extra.',
    'For each floor above G+2, ____ m of cable and conduit is added to the budget.',
    'A convenience fee of \u20b9 ____ is charged for EMI through a bank.',
    'The shortest cable route is assumed. Extra cable for a route the customer asks for is charged separately.',
  ].join('\n');
  A.loadSettings = async function () {
    const s = await RP.store.get('settings5');
    // settings kept from before the kit: the structure of a new plan becomes the kit, the rest stays
    if (s && (s.version | 0) < 6) { delete s.structure; s.version = 6; }
    // 5.4: an empty place goes in the middle of the front row (Bharat, 6 Dec); the line beside the
    // company's name is no longer printed; the standard notes become the numbered points of page 2
    if (s && (s.version | 0) < 7) {
      if (!s.emptyAt || s.emptyAt === 'back') s.emptyAt = 'front';
      if (s.company) { delete s.company.tag; if (s.company.notes && String(s.company.notes).trim() && s.company.points == null) s.company.points = s.company.notes; delete s.company.notes; }
      s.version = 7;
    }
    // 5.5: the five points drafted for 5.4 give way to SolarSquare's points 1, 3 and 5 (Bharat, 7 Dec):
    // a list still exactly as drafted is dropped so the new default shows; a list he changed stays
    if (s && (s.version | 0) < 8) {
      if (s.company && s.company.points === OLD_POINTS) delete s.company.points;
      s.version = 8;
    }
    A.S = PL.mergeDeep(PL.SETTINGS, s || {});
    RP.ui.lastUnit = A.S.unit || 'mm';
  };
  A.saveSettings = function () { A.S.unit = RP.ui.lastUnit; RP.store.set('settings5', JSON.parse(JSON.stringify(A.S))); };
  // the logo on Home: the company's own from App settings, else the ST Green logo
  A.homeLogo = () => { const im = $('homeLogo'); if (im && RP.doc) im.src = RP.doc.logoSrc(); };

  /* a length for a card: mm, with the feet under it when there is room for them */
  A.len = function (mm, o) {
    if (mm == null || !isFinite(mm)) return h('span', { class: 'ln' }, h('b', { text: '?' }));
    const ft = A.S.feet !== 'pad' && !(o && o.noFeet);
    return h('span', { class: 'ln' }, h('b', { class: 'num', text: U.mm(mm) }), ft ? h('small', { class: 'num', text: U.ft(mm) }) : null);
  };
  A.lenText = (mm) => U.mm(mm) + ' mm' + (A.S.feet !== 'pad' ? ' (' + U.ft(mm) + ')' : '');

  /* ---------- the list of plans ---------- */
  A.showHome = async function () {
    stopPlay();
    if (state.plan) await A.save(true);
    state.screen = 'home';
    state.plan = null; state.res = null; state.sel = null;
    $('home').hidden = false; $('edit').hidden = true;
    A.homeLogo();
    const list = await RP.store.listPlans();
    const body = $('homeBody');
    body.innerHTML = '';
    if (!list.length) body.appendChild(h('div', { class: 'empty' }, h('b', { text: 'No plans on this phone yet' }), 'Make a plan at the site: the house as blocks, the neighbours around it, the panels on top. Everything stays on this phone until you share it.'));
    else {
      body.appendChild(h('div', { class: 'lbl', text: 'Plans on this phone' }));
      const g = h('div', { class: 'g ii' });
      for (const r of list) {
        const when = new Date(r.updated);
        const sub = [r.address || r.city, r.summary && r.summary.panels ? r.summary.panels + ' panels, ' + R.kwText(r.summary.kw) : null].filter(Boolean).join(' · ');
        g.appendChild(h('div', { class: 'c plan', onclick: () => A.openPlan(r.id) },
          h('span', { class: 'th', html: icon('house', 22) }),
          h('div', { class: 'm' }, h('div', { class: 't', text: r.customer || 'No name yet' }), h('div', { class: 's', text: sub || 'Not finished' })),
          h('div', { class: 'r' }, h('span', { class: 'small', text: when.toLocaleDateString('en-IN', { day: 'numeric', month: 'short' }) }), r.verified ? h('span', { class: 'tg ok', text: 'Verified' }) : null),
          h('button', { class: 'ib', 'aria-label': 'More', html: icon('more', 20), onclick: (e) => { e.stopPropagation(); planRowMenu(r); } })));
      }
      body.appendChild(g);
    }
  };
  function planRowMenu(r) {
    pick({ title: r.customer || 'This plan', options: [
      { label: 'Open', icon: 'chev', value: 'open' },
      { label: 'Make a copy', icon: 'copy', value: 'copy' },
      { label: 'Share the plan file', icon: 'file', value: 'file' },
      { label: 'Delete', icon: 'trash', value: 'del', danger: true },
    ], onPick: async (v) => {
      if (v === 'open') A.openPlan(r.id);
      if (v === 'copy') { const p = await RP.store.loadPlan(r.id); p.id = PL.newPlan(A.S).id; p.site.customer = (p.site.customer || 'Plan') + ' (copy)'; p.updated = new Date().toISOString(); await RP.store.savePlan(p); A.showHome(); }
      if (v === 'file') { const p = await RP.store.loadPlan(r.id); RP.share.planFile(p); }
      if (v === 'del' && (await confirm({ title: 'Delete this plan?', text: (r.customer || 'This plan') + ' goes from this phone. Share its file first if it is needed.', yes: 'Delete', danger: true }))) { await RP.store.deletePlan(r.id); A.showHome(); }
    } });
  }

  /* ---------- a new plan ---------- */
  A.newPlanSheet = function () {
    const f = { customer: '', mobile: '', address: '', l: 9000, w: 12000, floors: 2, faces: null };
    const s = sheet({ title: 'New plan', sub: 'The house starts as one block. Shape it and add the rest on the site.', tall: true, content: (api) => {
      const inp = (key, label, type, ph) => h('div', { class: 'field' }, h('label', { text: label }), h('input', { class: 'inp', type: type || 'text', placeholder: ph || '', value: f[key], oninput: (e) => { f[key] = e.target.value; } }));
      const size = h('div', { class: 'wg two' });
      const drawSize = () => {
        size.innerHTML = '';
        for (const [key, label] of [['l', 'Front'], ['w', 'Side']]) size.appendChild(h('button', { class: 'w', onclick: () => RP.ui.pad({ title: label + ' of the house', sub: 'Outside to outside. Type it from the tape, or leave it and stretch the block on the site.', value: f[key], min: 1500, max: 200000, onDone: (v) => { f[key] = v; f.m = true; drawSize(); } }) }, A.len(f[key]), h('span', { text: label })));
      };
      drawSize();
      const fl = h('div', { class: 'chips' });
      const drawFl = () => { fl.innerHTML = ''; [1, 2, 3, 4, 5, 6].forEach((n) => fl.appendChild(h('button', { class: 'chip' + (f.floors === n ? ' on' : ''), text: n === 1 ? 'G' : 'G+' + (n - 1), onclick: () => { f.floors = n; drawFl(); } }))); };
      drawFl();
      // which way the front looks out: asked here so the sun is right from the first minute; may be left for later
      const fc = h('div', { class: 'chips' });
      const drawFc = () => { fc.innerHTML = ''; [['N', 0], ['NE', 45], ['E', 90], ['SE', 135], ['S', 180], ['SW', 225], ['W', 270], ['NW', 315]].forEach(([l, d]) => fc.appendChild(h('button', { class: 'chip' + (f.faces === d ? ' on' : ''), text: l, onclick: () => { f.faces = f.faces === d ? null : d; drawFc(); } }))); };
      drawFc();
      return [
        inp('customer', 'Customer name', 'text', 'Name'),
        inp('mobile', 'Mobile', 'tel', '10 digits'),
        inp('address', 'Address or area', 'text', 'Area, city'),
        h('div', { class: 'lbl', text: 'House size' }), size,
        h('div', { class: 'lbl', text: 'Floors' }), fl,
        h('div', { class: 'lbl', text: 'House facing (front)' }), fc,
        h('p', { class: 'hint', text: 'Approximate is fine. Set exact degrees later on the house card.' }),
        h('div', { class: 'acts pad', style: { marginTop: '16px' } },
          h('button', { class: 'bt f bl', text: 'Start', onclick: () => { api.close(); A.newPlan(f); } }),
          h('button', { class: 'bt tn bl', onclick: () => { api.close(); A.newPlan(f, { draw: true }); } }, ic('ruler', 20), 'Start with a custom outline'),
          h('button', { class: 'bt tn bl', onclick: () => { api.close(); A.newPlan(f, { picture: true }); } }, ic('image', 20), 'Start from a map picture')),
      ];
    } });
    return s;
  };
  A.newPlan = async function (f, o) {
    const p = PL.newPlan(A.S, { customer: f.customer, mobile: f.mobile, address: f.address, l: f.l, w: f.w, floors: f.floors, measured: !!f.m, faces: f.faces });
    p.site.executive = A.S.executive || '';
    await RP.store.savePlan(p);
    await A.openPlan(p.id);
    if (o && o.picture) RP.picture.choose();
    // a house that is not a rectangle: straight into Draw on its outline
    if (o && o.draw && state.res && state.res.W.house) { state.tab = 'build'; A.select({ kind: 'block', id: state.res.W.house.id }); RP.draw.start(state.res.W.house); }
  };

  /* ---------- one plan ---------- */
  A.openPlan = async function (id, o) {
    let p = await RP.store.loadPlan(id);
    if (!p) { toast('That plan is not on this phone.'); return A.showHome(); }
    // a plan from the app before the blocks (version 4): read into blocks, the old one kept
    if (p.v !== 5) {
      if (!RP.v4 || !p.roof) { toast('This plan was made with the old app and cannot be opened here.'); return A.showHome(); }
      try { const q = await RP.v4.convert(p, A.S); q.id = p.id; p = q; } catch (e) { toast('This old plan could not be read.'); return A.showHome(); }
    }
    PL.normalise(p, A.S);
    state.plan = p; state.undo = []; state.redo = []; state.sel = null; state.mode = null; state.tab = 'build'; state.score = false; state.zone = false;
    state.screen = 'edit';
    $('home').hidden = true; $('edit').hidden = false;
    if (!SC.ok) {
      SC.init($('view'));
      SC.quality(A.S.quality);
      CAM.init();
      RP.edit.init($('view'));
    }
    A.evaluate({ fit: true });
    // a phone that is slow to lay out the screen the first time: draw again once it has
    setTimeout(() => { if (state.screen === 'edit') { SC.resize(); SC.request(); } }, 400);
    RP.picture.load(p);
    if (p.solar.mode === 'auto' && !p.tables.some((t) => t.ours) && p.solar.target !== undefined) A.placePanels({ quiet: true, noUndo: true });
    if (A.pendingPic) A.offerPicture(A.pendingPic);
  };

  /* every change goes through here: a copy for undo, the site worked out again, saved */
  A.change = function (fn, o) {
    o = o || {};
    if (!state.plan) return;
    const before = JSON.stringify(state.plan);
    fn(state.plan);
    const after = JSON.stringify(state.plan);
    if (before === after) { A.redraw(); return; }
    state.undo.push(before);
    if (state.undo.length > 60) state.undo.shift();
    state.redo = [];
    state.plan.updated = new Date().toISOString();
    if (o.placeAgain) { state.plan.solar.mode = 'auto'; A.evaluate(); A.placePanels({ noUndo: true }); }
    else {
      A.evaluate();
      // panels on automatic that no longer fit are placed again
      if (state.plan.solar.mode === 'auto' && !o.keepPanels && state.res.ours.some((g) => !g.fit.ok)) A.placePanels({ quiet: true, noUndo: true });
    }
    A.save();
  };
  A.undo = function () {
    if (!state.undo.length) return;
    state.redo.push(JSON.stringify(state.plan));
    state.plan = JSON.parse(state.undo.pop());
    state.job++; state.busy = false;
    A.evaluate(); A.save();
  };
  A.redo = function () {
    if (!state.redo.length) return;
    state.undo.push(JSON.stringify(state.plan));
    state.plan = JSON.parse(state.redo.pop());
    A.evaluate(); A.save();
  };
  A.save = function (now) {
    clearTimeout(state.saveTimer);
    const p = state.plan;
    if (!p) return Promise.resolve();
    // the summary for the list of plans goes with the saved copy, not into the plan being worked on
    const go = () => {
      const r = state.res;
      return RP.store.savePlan(r ? Object.assign({}, p, { summary: { kw: Math.round(r.kwp * 100) / 100, panels: r.count } }) : p);
    };
    if (now) return go();
    state.saveTimer = setTimeout(go, 700);
    return Promise.resolve();
  };

  /* ---------- the panels placed by themselves ---------- */
  /* what the placing depends on: the blocks, the direction, the solar settings, existing panels */
  const layoutKey = (p) => JSON.stringify([p.blocks, p.site.faces, p.solar.target, p.solar.watt, p.solar.L, p.solar.W, p.solar.gap, p.solar.structure, p.solar.sets || null, p.solar.kit || null, p.solar.facing, p.solar.wallGap, p.tables.filter((t) => t.ours === false)]);
  A.placePanels = async function (o) {
    o = o || {};
    const job = ++state.job;
    state.busy = true;
    A.redraw();
    await new Promise((r) => setTimeout(r, 30));
    if (job !== state.job) return;
    const before = JSON.stringify(state.plan), key = layoutKey(state.plan);
    const p = JSON.parse(before);
    let r;
    try { r = await RP.layout.place(p, A.S, { pause: () => new Promise((res) => setTimeout(res, 0)), cancelled: () => job !== state.job }); } catch (e) { console.log('ROOFAPP error layout ' + (e && e.stack)); r = null; }
    if (job !== state.job) return;
    state.busy = false;
    if (!r) { A.redraw(); return; }
    // the site changed while the panels were being placed: place them again for the site as it is now
    if (layoutKey(state.plan) !== key) { A.placePanels(o); return; }
    if (!o.noUndo) { state.undo.push(before); state.redo = []; }
    state.plan.tables = state.plan.tables.filter((t) => t.ours === false).concat(p.tables.filter((t) => t.ours !== false));
    state.plan.solar.mode = 'auto';
    if (state.sel && state.sel.kind === 'table' && !state.plan.tables.some((t) => t.id === state.sel.id)) state.sel = null;
    A.evaluate(); A.save();
    if (r.why && !o.quiet) toast(r.why);
  };

  /* ---------- working out and drawing ---------- */
  const SCORE = (s) => (s >= 0.95 ? '#43A047' : s >= 0.85 ? '#F2B530' : s >= 0.75 ? '#EF8D2F' : '#E5484D');
  A.scoreColor = SCORE;
  function tint(g, p) {
    if (!g.ours) return null;
    if (!g.fit.ok) return '#E5484D';
    if (!state.score || !state.res || !state.res.shade) return null;
    const list = state.res.shade.panels.get(g.id) || [];
    const x = list.find((q) => q.i === p.i);
    return x ? SCORE(x.score) : null;
  }
  /* how the 3D view is drawn now: see-through panels, colours by sun, empty places, the shade zone;
     in the Steel view a worker stands under the panels for scale */
  function sceneOpts(res) {
    return { see: state.steel, tint, showEmpty: state.mode === 'panels' && state.sel && state.sel.kind === 'table' ? state.sel.id : null, zone: state.zone ? { extra: 3000 } : null, person: state.steel && res ? RP.views.personSpot(res, 'under') : null };
  }
  A.evaluate = function (o) {
    o = o || {};
    if (!state.plan) return;
    let res;
    try { res = R.evaluate(state.plan, A.S); } catch (e) { console.log('ROOFAPP error evaluate ' + (e && e.stack)); return; }
    // the shade from before stays on show until it is counted again, if nothing moved
    state.res = res;
    if (state.sel && ((state.sel.kind === 'block' && !res.W.by.has(state.sel.id)) || (state.sel.kind === 'table' && !res.tables.some((g) => g.id === state.sel.id)))) { state.sel = null; state.mode = null; }
    CAM.setWorld(res.W);
    SC.build(res, state.plan, sceneOpts(res));
    A.sunNow();
    if (o.fit) RP.views.go({ now: true });
    A.redraw();
    A.scheduleShade();
  };
  /* our house and what is close to it. o.around: that much ground all round the house, whatever stands
     there. The flat plan (Top, Trace) needs it: a 3D view shows the ground past the box by itself, a
     plan straight down shows only the box. */
  function fitBox(W, o) {
    const H = W.house;
    if (!H) return W.bb;
    const b = H.bb.slice(), ring = o && o.around;
    if (ring) return [b[0] - ring, b[1] - ring, b[2] + ring, b[3] + ring];
    const pad = 3500;
    return [Math.max(W.bb[0], b[0] - pad), Math.max(W.bb[1], b[1] - pad), Math.min(W.bb[2], b[2] + pad), Math.min(W.bb[3], b[3] + pad)];
  }
  A.fitBox = (o) => (state.res ? fitBox(state.res.W, o) : null);
  // the flat plan of the Top button and of a link with view=top
  A.topBox = () => A.fitBox({ around: 3500 });
  A.scheduleShade = function () {
    clearTimeout(state.shadeTimer);
    state.shadeDue = true;
    state.shadeTimer = setTimeout(A.shadeNow, 260);
  };
  A.shadeNow = function () {
    const res = state.res;
    if (!res || !state.plan || RP.edit.dragging()) { if (res) A.scheduleShade(); else state.shadeDue = false; return; }
    clearTimeout(state.shadeTimer);
    state.shadeDue = false;
    try { R.shadeOf(state.plan, A.S, res); } catch (e) { console.log('ROOFAPP error shade ' + (e && e.stack)); return; }
    if (state.score) SC.build(res, state.plan, sceneOpts(res));
    A.redraw();
  };
  A.rebuild = function () { if (state.res) SC.build(state.res, state.plan, sceneOpts(state.res)); RP.edit.refresh(); };

  /* the sun at the plan's day and time */
  A.sunNow = function () {
    if (!state.plan || !state.res) return;
    const v = state.plan.view;
    SC.setSun(SH.sunAt(A.S.location, state.res.W.faces, v.day, v.time));
  };
  A.setTime = function (hours) { state.plan.view.time = hours; A.sunNow(); A.redraw('sun'); A.save(); };
  A.setDay = function (key) { state.plan.view.day = key; const d = SH.daylight(A.S.location, key); state.plan.view.time = Math.max(d.rise + 0.25, Math.min(d.set - 0.25, state.plan.view.time)); A.sunNow(); A.redraw(); A.save(); };
  function stopPlay() { if (state.play) { state.play = false; cancelAnimationFrame(state.playRaf); } }
  A.play = function (on) {
    stopPlay();
    if (!on || !state.plan) { A.redraw('sun'); return; }
    state.play = true;
    // the day is watched from the best angle, a little higher, whatever the screen showed before
    RP.views.go({ play: true });
    const d = SH.daylight(A.S.location, state.plan.view.day);
    if (state.plan.view.time >= d.set - 0.3) state.plan.view.time = d.rise + 0.1;
    let last = performance.now();
    const tick = (now) => {
      if (!state.play) return;
      const dt = (now - last) / 1000; last = now;
      let t = state.plan.view.time + dt * 1.1;
      if (t >= d.set - 0.1) { t = d.set - 0.1; state.plan.view.time = t; A.sunNow(); stopPlay(); A.redraw('sun'); return; }
      state.plan.view.time = t;
      A.sunNow(); A.redraw('sun');
      state.playRaf = requestAnimationFrame(tick);
    };
    state.playRaf = requestAnimationFrame(tick);
    A.redraw('sun');
  };

  /* ---------- picking ---------- */
  A.select = function (sel) {
    if (state.mode === 'trace') return;
    const same = (a, b) => a && b && a.kind === b.kind && a.id === b.id;
    if (!same(sel, state.sel) && state.mode && state.mode !== 'trace') { const was = state.mode; state.mode = null; if (was === 'panels') A.rebuild(); }
    state.sel = sel || null;
    A.redraw();
  };
  A.block = (id) => state.res && state.res.W.by.get(id);
  A.table = (id) => state.res && state.res.tables.find((g) => g.id === id);
  A.setTab = function (t) { state.tab = t; if (state.sel && t !== 'build' && state.sel.kind === 'block') state.sel = null; if (state.sel && t === 'build' && state.sel.kind === 'table') state.sel = null; state.mode = state.mode === 'trace' ? 'trace' : null; A.redraw(); };
  A.setMode = function (m) { const was = state.mode; state.mode = m; if (was === 'panels' || m === 'panels') A.rebuild(); A.redraw(); };

  /* ---------- the screen ---------- */
  A.redraw = function (part) {
    if (state.screen !== 'edit' || !state.plan) return;
    const p = state.plan, res = state.res;
    $('ttName').textContent = p.site.customer || 'New plan';
    $('ttSub').textContent = res ? (res.count ? R.kwText(res.kwp) + ' · ' + res.count + ' panels' : 'No panels yet') + (p.site.address ? ' · ' + p.site.address : '') : '';
    $('btnUndo').disabled = !state.undo.length;
    $('btnRedo').disabled = !state.redo.length;
    // the sun's time on the view
    const v = p.view, D = SH.dayOf(v.day);
    $('sunChip').textContent = R.hourText(Math.round(v.time * 12) / 12) + ' · ' + (D.key === 'today' ? 'today' : D.d + ' ' + ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][D.m - 1]);
    northArrow();
    if (part === 'sun') { if (state.tab === 'sun' && !state.sel) RP.sunui.slider(); return; }
    // the pill at the bottom of the view: what matters now
    const pill = $('statePill');
    pill.innerHTML = '';
    pill.className = 'pill';
    if (state.busy) { pill.className = 'pill sum'; pill.append(h('span', { class: 'spin' }), h('span', { text: 'Placing the panels' })); }
    else if (res) {
      const stop = res.issues.find((i) => i.level === 'stop' && i.ref && i.ref.table);
      if (stop) { pill.className = 'pill warn'; pill.append(ic('alert', 16), h('span', { text: stop.text })); pill.onclick = () => A.select({ kind: 'table', id: stop.ref.table }); }
      else if (res.shade && res.count) {
        const d = res.shade.decPanels;
        pill.className = 'pill ' + (d ? 'need' : 'ok');
        pill.append(ic(d ? 'alert' : 'sun', 16), h('span', { text: d ? d + ' in shade on 21 Dec' : 'No shade 9 to 3, 21 Dec' }));
        pill.onclick = () => A.setTab('sun');
      } else pill.hidden = !res.count;
      pill.hidden = false;
    }
    $('btnAdd').hidden = state.tab !== 'build' || !!state.sel || state.mode === 'trace';
    $('btnSteel').hidden = !(res && res.tables.some((g) => g.kg));
    $('btnSteel').classList.toggle('on', !!state.steel);
    for (const b of $('tabs').querySelectorAll('button')) b.classList.toggle('on', b.dataset.tab === state.tab);
    renderTray();
    RP.edit.refresh();
  };
  function northArrow() {
    const n = $('north');
    if (!n || !state.res) return;
    n.style.transform = 'rotate(' + CAM.northAngle(state.res.W.faces) + 'deg)';
    n.classList.toggle('unset', state.plan.site.faces == null);
  }
  A.northArrow = northArrow;
  function renderTray() {
    const t = $('tray');
    const keep = t.scrollTop;
    t.innerHTML = '';
    const sel = state.sel;
    if (state.mode === 'trace') RP.picture.traceTray(t);
    else if (sel && sel.kind === 'block' && A.block(sel.id)) RP.build.card(t, A.block(sel.id));
    else if (sel && sel.kind === 'table' && A.table(sel.id)) RP.solarui.card(t, A.table(sel.id));
    else if (state.tab === 'build') RP.build.tray(t);
    else if (state.tab === 'solar') RP.solarui.tray(t);
    else if (state.tab === 'sun') RP.sunui.tray(t);
    else RP.share.tray(t);
    t.scrollTop = keep;
  }

  /* the phone's Back button: a sheet, a tool, a mode, the picked thing, then the plan */
  A.back = function () {
    if (RP.ui.back()) return true;
    if (RP.tools && RP.tools.back()) return true;
    if (state.screen === 'edit') {
      if (state.mode) { if (state.mode === 'trace') RP.picture.endTrace(); else if (state.mode === 'draw') RP.draw.stop(); else A.setMode(null); return true; }
      if (state.sel) { A.select(null); return true; }
      A.showHome();
      return true;
    }
    return false;
  };

  A.init = function () {
    $('newPlan').append(ic('plus', 22), 'New plan');
    $('newPlan').onclick = A.newPlanSheet;
    $('homeMenu').innerHTML = icon('more', 22);
    $('homeMenu').onclick = () => RP.share.homeMenu();
    $('btnBack').innerHTML = icon('back', 24);
    $('btnBack').onclick = () => A.showHome();
    $('btnUndo').innerHTML = icon('undo', 22);
    $('btnUndo').onclick = A.undo;
    $('btnRedo').innerHTML = icon('redo', 22);
    $('btnRedo').onclick = A.redo;
    $('btnMore').innerHTML = icon('more', 22);
    $('btnMore').onclick = () => RP.share.planMenu();
    $('btnTitle').onclick = () => RP.share.customer();
    $('btnFit').innerHTML = icon('box3', 20);
    $('btnFit').onclick = () => RP.views.go();
    $('btnTop').innerHTML = icon('top', 20);
    $('btnTop').onclick = () => CAM.top(A.topBox());
    // Steel view: the glass see-through, so the columns, rafters and civil blocks show
    $('btnSteel').innerHTML = icon('floors', 20);
    $('btnSteel').onclick = () => { state.steel = !state.steel; A.rebuild(); A.redraw(); };
    $('north').onclick = () => RP.build.direction();
    $('turnPad').innerHTML = icon('rotate', 22);
    CAM.bindPad($('turnPad'));
    $('btnAdd').append(ic('plus', 20), 'Add');
    $('btnAdd').onclick = () => RP.build.addSheet();
    $('sunChip').onclick = () => A.setTab('sun');
    CAM.onMove = () => { northArrow(); };
    SC.onRestore = () => { if (state.res) A.rebuild(); };
    const tabs = $('tabs');
    for (const [key, label, ico] of [['build', 'Build', 'cube'], ['solar', 'Solar', 'panel'], ['sun', 'Sun', 'sun'], ['share', 'Share', 'share']]) {
      tabs.appendChild(h('button', { data: { tab: key }, onclick: () => A.setTab(key) }, ic(ico, 24), label));
    }
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
