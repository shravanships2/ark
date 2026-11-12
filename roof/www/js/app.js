/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The app's state and flow: the list of plans, opening and saving a plan, every change to it
   (with undo), working it out with the roof engine and showing it. The tabs (tabs.js), the
   finger work on the 3D view (edit.js) and the measuring tools (tools.js) all go through here. */
(function (root) {
  const RP = root.RP;
  const { h, ic, icon, sheet, toast, confirm, pick } = RP.ui;
  const PL = RP.plan, PN = RP.planner, U = RP.units, SC = RP.scene, ST = RP.store;
  const $ = (id) => document.getElementById(id);
  const num = (v) => typeof v === 'number' && isFinite(v);

  const state = {
    screen: 'home', plan: null, res: null, cache: {}, tab: 'roof', sel: null, solarMode: 'easy',
    undo: [], redo: [], trace: null, play: false, version: null,
  };
  const A = (RP.app = { state, S: null, $ });
  const TABS = [['roof', 'roof', 'Roof'], ['things', 'cube', 'Things'], ['around', 'house', 'Around'], ['solar', 'panel', 'Solar'], ['show', 'sun', 'Show']];

  /* ---------- settings ---------- */
  A.loadSettings = async function () {
    const saved = (await ST.get('settings')) || {};
    A.S = PL.merge(PL.DEFAULT_SETTINGS, saved);
    if (!num(A.S.eyeHeight)) A.S.eyeHeight = 5; // the phone held at eye level, above the floor the person stands on
    if (typeof A.S.executive !== 'string') A.S.executive = '';
  };
  A.saveSettings = () => ST.set('settings', { eyeHeight: A.S.eyeHeight, executive: A.S.executive, linkBase: A.S.linkBase, locations: A.S.locations, supports3d: A.S.supports3d, company: A.S.company });

  /* The engine's messages name the steps of the Windows app; here the same places are tabs. */
  A.words = function (text) {
    return String(text)
      .replace(/^Type or draw the walls of the main roof in step 2.*$/, 'Set the size of the roof (Roof tab).')
      .replace(/^Enter "House faces" in step 2 \(.*?\)\./, 'Set which way the house faces (Roof tab, Faces).')
      .replace('Enter the number of floors of this house.', 'Set the height of this house (Roof tab, Height).')
      .replace(' against the sketch in step 2', ' in the Roof tab').replace(' in step 2 against the sketch', ' in the Roof tab')
      .replace('Type the measured numbers in step 3.', 'Type the measured numbers (Things tab).')
      .replace('step 5 › Rows on one structure › Single', 'Solar tab, Rows, Single')
      .replace('Try "Exact south" in step 5 to compare.', 'Try Facing, Exact south (Solar tab) to compare.')
      .replace(/ \(Settings › Calculations › Walking gap\)\. A typed row gap in step 5 › More options overrides it\./, '.')
      .replace(' (red outline)', '').replace('click the dashed spots over it', 'tap the free spots over it (Solar tab, Panels)')
      .replace('Tick "Panels can go on this roof" in step 2, or set panels on a room.', 'Turn on Panels on its roof for a room (Things tab).')
      .replace(/\bstep 2\b/g, 'the Roof tab').replace(/\bstep 3\b/g, 'the Things tab').replace(/\bstep 4\b/g, 'the Around tab').replace(/\bstep 5\b/g, 'the Solar tab');
  };

  /* ---------- the plans screen ---------- */
  A.showHome = async function () {
    state.screen = 'home';
    $('edit').hidden = true;
    $('home').hidden = false;
    const body = $('homeBody');
    const list = await ST.listPlans();
    body.innerHTML = '';
    if (!list.length) {
      body.appendChild(h('div', { class: 'empty' }, h('b', { text: 'No plans yet' }), 'Make a plan for a customer, or open the sample house to see how it works.'));
      body.appendChild(h('div', { class: 'acts pad', style: { marginTop: '18px' } }, h('button', { class: 'bt tn bl', text: 'Open the sample house', onclick: () => A.openSample() })));
      return;
    }
    body.appendChild(h('div', { class: 'lbl' }, 'Plans on this phone', h('span', { class: 'a', text: String(list.length) })));
    const g = h('div', { class: 'g' });
    for (const p of list) {
      const s = p.summary;
      const when = new Date(p.updated).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
      g.appendChild(h('button', { class: 'c plan', onclick: () => A.openPlan(p.id) },
        h('span', { class: 'th', html: icon('roof', 24) }),
        h('div', { class: 'm' },
          h('div', { class: 't b', text: p.customer || 'No name yet' }),
          h('div', { class: 's', text: [s && s.count ? s.count + ' panels, ' + s.kwp.toFixed(2) + ' kW' : 'No panels placed yet', p.address || p.city].filter(Boolean).join(' · ') })),
        h('div', { class: 'r' }, h('span', { class: 'tg ' + (p.verified ? 'ok' : 'gold'), text: p.verified ? 'Verified' : 'Preview' }), h('span', { class: 'tiny', text: when }))));
    }
    body.appendChild(g);
    body.appendChild(h('p', { class: 'cap', text: 'Plans are saved on this phone only. Share the plan file to keep a copy.' }));
  };

  A.newPlanSheet = function () {
    let city = A.S.locations[0];
    const name = h('input', { class: 'inp', placeholder: 'Customer name', autocomplete: 'off', autocapitalize: 'words', enterkeyhint: 'done' });
    const mobile = h('input', { class: 'inp', placeholder: 'Mobile number', inputmode: 'tel', autocomplete: 'off' });
    const addr = h('input', { class: 'inp', placeholder: 'Address or area', autocomplete: 'off', autocapitalize: 'words' });
    const chips = h('div', { class: 'chips', style: { paddingBottom: '14px' } });
    const drawCities = () => {
      chips.innerHTML = '';
      for (const c of A.S.locations) chips.appendChild(h('button', { class: 'chip' + (c === city ? ' on' : ''), text: c.name, onclick: () => { city = c; drawCities(); } }));
    };
    drawCities();
    sheet({
      title: 'New plan', sub: 'Only the name is needed now. The rest can wait.',
      content: (api) => [
        h('div', { class: 'field' }, name), h('div', { class: 'field' }, mobile), h('div', { class: 'field' }, addr),
        h('div', { class: 'lbl', style: { paddingTop: '6px' } }, 'City (for the sun)'), chips,
        h('div', { class: 'acts pad' }, h('button', {
          class: 'bt f bl', text: 'Start',
          onclick: async () => {
            const p = PL.newPlan(A.S);
            p.site.customer = name.value.trim();
            p.site.mobile = mobile.value.trim();
            p.site.address = addr.value.trim();
            p.site.city = city.name; p.site.lat = city.lat; p.site.lon = city.lon;
            p.site.executive = A.S.executive || '';
            // a starting roof to shape: 30 by 25 ft, one floor, not measured yet
            p.roof.walls = PL.wallsFrom([30, 25, 30, 25]);
            for (const w of p.roof.walls) w.m = false;
            p.roof.floors = 1;
            p.roof.parapet = 3;
            p.phone = true;
            await ST.savePlan(p);
            api.close();
            A.openPlan(p.id, { fresh: true });
          },
        })),
      ],
    });
    setTimeout(() => name.focus(), 350);
  };

  A.openSample = async function () {
    const p = PL.samplePlan(A.S);
    p.id = 'sample-' + Math.random().toString(36).slice(2, 7);
    await ST.savePlan(p);
    A.openPlan(p.id);
  };

  /* ---------- one plan ---------- */
  A.openPlan = async function (id, opts) {
    const raw = await ST.loadPlan(id);
    if (!raw) { toast('That plan is not on this phone any more.'); A.showHome(); return; }
    state.plan = PL.upgrade(raw, A.S);
    for (const k of ['picture', 'verify', 'phone', 'summary']) if (raw[k] != null) state.plan[k] = raw[k];
    state.cache = {};
    state.undo = []; state.redo = [];
    state.sel = null; state.trace = null; state.play = false;
    state.tab = 'roof'; state.solarMode = state.plan.layout.mode === 'manual' ? 'move' : 'easy';
    state.screen = 'edit';
    $('home').hidden = true;
    $('edit').hidden = false;
    if (!SC.init($('view'))) { toast('This phone cannot draw 3D. Open Check this phone from the first screen.'); }
    RP.edit.attach();
    SC.select(null);
    SC.setMode('3d');
    await A.loadPicture();
    A.evaluate();
    A.render();
    SC.resetView();
    if (opts && opts.fresh) toast('Start with the roof: its size, its height and which way the house faces.', 5000);
    if (A.pendingPic) A.offerPicture(A.pendingPic);
  };

  A.loadPicture = async function () {
    const pic = state.plan && state.plan.picture;
    if (!pic || !pic.key) { SC.setPicture(null); return; }
    const blob = await ST.getPic(pic.key);
    if (!blob) { SC.setPicture(null); return; }
    try {
      const img = await A.imageFrom(blob);
      SC.setPicture(img, pic);
    } catch (e) { SC.setPicture(null); }
  };
  A.imageFrom = (blob) => new Promise((resolve, reject) => {
    const url = URL.createObjectURL(blob), img = new Image();
    img.onload = () => { URL.revokeObjectURL(url); resolve(img); };
    img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('not a picture')); };
    img.src = url;
  });

  /* Works the plan out and draws it. */
  A.evaluate = function () {
    const p = state.plan;
    let res;
    try { res = PN.evaluate(p, A.S, state.cache); } catch (e) { console.log('evaluate failed ' + (e && e.stack || e)); toast('Something in this plan could not be worked out. Undo the last change.'); return; }
    state.res = res;
    p.summary = res.count ? { count: res.count, kwp: res.kwp, units: Math.round(res.units || 0) } : null;
    SC.update(res, p, A.S, { free: state.tab === 'solar' && state.solarMode === 'panels' });
    A.applyTime();
  };
  A.applyTime = function () {
    const v = state.plan.view;
    SC.setTime(state.plan, A.S, v.month, v.day, v.time, v.shadows !== false);
    SC.setScore(!!v.score && state.tab === 'show');
  };

  let saveTimer = 0;
  A.save = function (now) {
    clearTimeout(saveTimer);
    const run = () => { if (state.plan) ST.savePlan(state.plan).catch((e) => console.log('save failed ' + e)); };
    if (now) run(); else saveTimer = setTimeout(run, 450);
  };

  /* Every change to the plan goes through here: remembered for Undo, worked out, drawn, saved. */
  A.change = function (fn, opts) {
    const before = JSON.stringify(state.plan);
    fn(state.plan);
    if (JSON.stringify(state.plan) === before) { A.render(); return; }
    state.undo.push(before);
    if (state.undo.length > 60) state.undo.shift();
    state.redo = [];
    A.changed(opts);
  };
  A.changed = function (opts) {
    state.plan.updated = new Date().toISOString();
    if (!(opts && opts.light)) A.evaluate();
    A.render();
    A.save();
  };
  function restore(json) {
    const keep = state.plan.view;
    state.plan = JSON.parse(json);
    state.plan.view = keep;
    if (state.sel && !A.selected()) { state.sel = null; SC.select(null); }
    A.loadPicture().then(() => { A.evaluate(); A.render(); A.save(); });
  }
  A.undo = function () {
    if (!state.undo.length) return;
    state.redo.push(JSON.stringify(state.plan));
    restore(state.undo.pop());
  };
  A.redo = function () {
    if (!state.redo.length) return;
    state.undo.push(JSON.stringify(state.plan));
    restore(state.redo.pop());
  };

  /* The picked thing in the plan: an item on the roof or a neighbour or tree. */
  A.selected = function () {
    const s = state.sel, p = state.plan;
    if (!s || !p) return null;
    return s.kind === 'ob' ? p.obstacles.find((o) => o.id === s.id) || null : p.around.find((n) => n.id === s.id) || null;
  };
  A.select = function (sel) {
    state.sel = sel;
    SC.select(sel ? sel.kind + ':' + sel.id : null);
    if (sel) {
      const tab = sel.kind === 'ob' ? 'things' : 'around';
      if (state.tab !== tab) { A.setTab(tab); return; }
    }
    A.render();
  };
  A.setTab = function (tab) {
    const was = state.tab;
    state.tab = tab;
    if (state.sel && state.sel.kind === 'ob' && tab !== 'things') { state.sel = null; SC.select(null); }
    if (state.sel && state.sel.kind === 'ar' && tab !== 'around') { state.sel = null; SC.select(null); }
    if (state.play && tab !== 'show') A.play(false);
    if (was !== tab && (was === 'solar' || tab === 'solar' || was === 'show' || tab === 'show')) A.redraw(); else A.render();
    // the Around tab looks wider when a neighbour or a tree is out of sight
    if (tab === 'around' && was !== tab && state.plan.around.some((n) => !SC.inView('ar:' + n.id))) SC.resetView(true);
  };
  /* Draws the scene again without working the plan out again (a view choice changed). */
  A.redraw = function () {
    if (state.res) SC.update(state.res, state.plan, A.S, { free: state.tab === 'solar' && state.solarMode === 'panels' });
    A.applyTime();
    A.render();
  };

  /* ---------- drawing the screen round the 3D view ---------- */
  A.render = function () {
    if (state.screen !== 'edit' || !state.plan) return;
    const p = state.plan, res = state.res;
    $('ttName').textContent = p.site.customer || 'No name yet';
    $('ttSub').textContent = (p.verify && p.verify.done ? 'Verified at the visit' : 'Preview, not verified') + (p.site.city ? ' · ' + p.site.city : '');
    $('btnUndo').disabled = !state.undo.length;
    $('btnRedo').disabled = !state.redo.length;
    const tabs = $('tabs');
    if (!tabs.children.length)
      for (const [id, icn, label] of TABS) tabs.appendChild(h('button', { data: { tab: id }, onclick: () => { if (!state.trace) A.setTab(id); } }, ic(icn, 23), label));
    for (const b of tabs.children) b.classList.toggle('on', b.dataset.tab === state.tab);
    $('mode3d').classList.toggle('on', SC.getMode() === '3d');
    $('modeTop').classList.toggle('on', SC.getMode() === 'top');
    $('btnPic').hidden = !(p.picture && p.picture.key);
    $('btnPic').classList.toggle('soft', !!(p.picture && p.picture.show !== false));
    $('viewTl').hidden = $('viewTr').hidden = !!state.trace;
    // the message that matters most now, and the size of the system
    const bl = $('viewBl');
    bl.innerHTML = '';
    if (!state.trace && res) {
      // things still at a typical size wait in the check list; they are not an alarm on a preview
      const list = (res.issues || []).filter((i) => !/typical size/.test(i.text));
      const top = list.find((i) => i.level === 'need') || list.find((i) => i.level === 'warn');
      const n = list.filter((i) => i.level !== 'info').length;
      bl.appendChild(top
        ? h('button', { class: 'pill ' + top.level, onclick: () => RP.tabs.issues() }, ic(top.level === 'need' ? 'info' : 'alert', 17), h('span', { text: A.words(top.text) + (n > 1 ? ' (+' + (n - 1) + ')' : '') }))
        : h('span'));
      if (res.count) bl.appendChild(h('div', { class: 'pill sum', text: res.count + ' panels · ' + res.kwp.toFixed(2) + ' kW' }));
    }
    RP.tabs.render();
    RP.edit.refresh();
  };

  A.closePlan = async function () {
    if (state.trace) { RP.edit.endTrace(); }
    A.play(false);
    A.save(true);
    state.plan = null; state.res = null; state.sel = null;
    SC.select(null);
    await A.showHome();
  };

  /* The sun moving over the day (Show tab). */
  let playRaf = 0, playLast = 0;
  A.play = function (on) {
    state.play = !!on;
    cancelAnimationFrame(playRaf);
    SC.setMotion('play', state.play);
    if (!state.play) { if (state.plan) { A.applyTime(); RP.tabs.render(); } return; }
    playLast = performance.now();
    const v = state.plan.view;
    if (v.time >= 18) v.time = 6;
    const tick = (now) => {
      if (!state.play || !state.plan) return;
      v.time += ((now - playLast) / 1000) * 1.5; // an hour and a half of the day every second
      playLast = now;
      if (v.time >= 18.5) { v.time = 18.5; A.play(false); return; }
      SC.setTime(state.plan, A.S, v.month, v.day, v.time, v.shadows !== false);
      RP.tabs.tick();
      playRaf = requestAnimationFrame(tick);
    };
    playRaf = requestAnimationFrame(tick);
    RP.tabs.render();
  };

  /* The phone's Back button. Says whether the app used it. */
  A.back = function () {
    if (RP.tools.back()) return true;
    if (RP.ui.back()) return true;
    if (state.screen === 'edit') {
      if (state.trace) { RP.edit.endTrace(); return true; }
      if (state.sel) { A.select(null); return true; }
      A.closePlan();
      return true;
    }
    return false;
  };

  /* Hands a file to another app (WhatsApp and the rest); in a browser it is downloaded. */
  A.shareFile = function (name, mime, dataUrlOrText, caption) {
    const isUrl = /^data:/.test(dataUrlOrText);
    const b64 = isUrl ? dataUrlOrText.slice(dataUrlOrText.indexOf(',') + 1) : btoa(unescape(encodeURIComponent(dataUrlOrText)));
    if (root.RoofNative && RoofNative.shareFile) {
      if (!RoofNative.shareFile(name, mime, b64, caption || '')) toast('Could not share the file.');
      return;
    }
    const a = h('a', { href: 'data:' + mime + ';base64,' + b64, download: name });
    document.body.appendChild(a); a.click(); a.remove();
    toast('Saved ' + name);
  };
  A.shareText = function (text) {
    if (root.RoofNative && RoofNative.shareText) { RoofNative.shareText(text); return; }
    if (navigator.share) { navigator.share({ text }).catch(() => {}); return; }
    if (navigator.clipboard) navigator.clipboard.writeText(text).then(() => toast('Copied'), () => {});
  };

  A.fmt = U.fmtLen;
  A.num = num;
  A.round = (v) => Math.round(v * 10000) / 10000;

  /* ---------- wiring of the fixed buttons ---------- */
  A.init = function () {
    $('newPlan').append(ic('plus', 20, 2.4), 'New plan');
    $('newPlan').onclick = A.newPlanSheet;
    $('homeMenu').innerHTML = icon('more', 24, 3);
    $('homeMenu').onclick = () => pick({
      title: 'Roof Planner', sub: state.version ? 'Version ' + state.version.version + (state.version.build ? ', build ' + state.version.build : '') : '',
      options: [
        { label: 'Settings', sub: 'Your name, eye height, the 3D page address', icon: 'gear', value: 'settings' },
        { label: 'Open the sample house', sub: 'A finished example to try things on', icon: 'roof', value: 'sample' },
        { label: 'Bring in a plan file', sub: 'A plan shared from this app or the Windows app', icon: 'download', value: 'import' },
        { label: 'Check this phone', sub: 'Camera, tilt sensor, compass, 3D', icon: 'phone', value: 'check' },
      ],
      onPick: (v) => { if (v === 'settings') RP.tabs.settings(); else if (v === 'sample') A.openSample(); else if (v === 'import') RP.tabs.importPlan(); else location.href = 'selftest.html'; },
      foot: 'Developed by Shravan Chaudhary for ST Green Energy.',
    });
    $('btnBack').innerHTML = icon('back', 24, 2.4);
    $('btnBack').onclick = () => A.closePlan();
    $('btnUndo').innerHTML = icon('undo', 22);
    $('btnUndo').onclick = A.undo;
    $('btnRedo').innerHTML = icon('redo', 22);
    $('btnRedo').onclick = A.redo;
    $('btnMore').innerHTML = icon('more', 24, 3);
    $('btnMore').onclick = () => RP.tabs.planMenu();
    $('btnTitle').onclick = () => RP.tabs.customer();
    $('btnFit').innerHTML = icon('target', 20);
    $('btnFit').onclick = () => SC.resetView();
    $('btnPic').innerHTML = icon('image', 20);
    $('btnPic').onclick = () => { const pic = state.plan.picture; pic.show = pic.show === false; SC.movePicture({ show: pic.show }); A.save(); A.render(); };
    $('mode3d').onclick = () => { SC.setMode('3d'); A.render(); };
    $('modeTop').onclick = () => { SC.setMode('top'); A.render(); };
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
