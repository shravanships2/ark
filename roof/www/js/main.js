/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Start of the app, and what the phone itself calls: the Back button, leaving the app, a picture
   shared to it from another app. */
(function (root) {
  const RP = root.RP, A = RP.app;

  async function takeShared() {
    if (!(root.RoofNative && RoofNative.takeSharedImage)) return;
    const url = RoofNative.takeSharedImage();
    if (!url) return;
    try {
      const blob = await (await fetch(url)).blob();
      if (A.state.screen === 'edit' && A.state.plan) A.offerPicture(blob);
      else { A.pendingPic = blob; RP.ui.toast('Picture received. Open or make a plan and it goes under the site.', 6000); }
    } catch (e) { RP.ui.toast('Could not open the shared picture.'); }
  }
  A.offerPicture = async function (blob) {
    A.pendingPic = null;
    if (await RP.ui.confirm({ title: 'Use the shared picture for this site?', text: 'It is laid under the site, and you trace the buildings on it.', yes: 'Use it' })) RP.picture.add(blob);
  };

  root.RoofApp = {
    back: () => A.back(),
    pause: () => { if (A.state.play) A.play(false); A.save(true); },
    resume: () => { if (RP.scene.ok) RP.scene.request(); },
    sharedImage: () => { takeShared(); },
  };
  root.addEventListener('visibilitychange', () => { if (document.hidden) root.RoofApp.pause(); });

  /* for checks and pictures of the screens:
     index.html?demo=1&tab=solar&sel=t:1&view=top&time=15&sheet=add&shape=1&panels=1&score=1&zone=1 */
  async function demo(q) {
    // example=tight: a worked example of the guide in place of the sample site; kw=6: its system size
    const p = (q.get('example') && RP.guide.plan(q.get('example'))) || RP.plan.samplePlan(A.S);
    p.id = 'demo';
    if (q.get('kw')) p.solar.target = { kw: Number(q.get('kw')) };
    await RP.store.savePlan(p);
    await A.openPlan('demo');
    for (let i = 0; i < 400 && (A.state.busy || !A.state.plan.tables.some((t) => t.ours)); i++) await new Promise((r) => setTimeout(r, 50));
    A.shadeNow();
    if (q.get('time')) A.setTime(Number(q.get('time')));
    if (q.get('day')) A.setDay(q.get('day'));
    if (q.get('tab')) A.setTab(q.get('tab'));
    if (q.get('score')) { A.state.score = true; A.rebuild(); }
    if (q.get('zone')) { A.state.zone = true; A.rebuild(); }
    if (q.get('steel')) { A.state.steel = true; A.rebuild(); }
    const sel = q.get('sel');
    if (sel) {
      const [k, v] = sel.split(':');
      const W = A.state.res.W;
      if (k === 'b') { const w = W.list.find((x) => x.kind === v || x.id === v); if (w) A.select({ kind: 'block', id: w.id }); }
      if (k === 't') { const g = A.state.res.tables.filter((x) => x.ours)[Number(v) - 1 || 0]; if (g) A.select({ kind: 'table', id: g.id }); }
    }
    if (q.get('shape')) A.setMode('shape');
    if (q.get('panels')) A.setMode('panels');
    if (q.get('view') === 'top') RP.cam.top(A.topBox());
    if (q.get('view') === 'near') { const s = RP.scene.size(); RP.cam.closer(s[0] / 2, s[1] / 2); }
    A.redraw();
    const sh = q.get('sheet');
    if (sh === 'add') RP.build.addSheet();
    if (sh === 'checks') RP.share.checks();
    if (sh && sh.startsWith('settings')) RP.share.settings(sh.split('-')[1]);
    if (sh === 'direction') RP.build.direction();
    if (sh === 'fits') RP.solarui.fitsHere();
    if (sh === 'doc') RP.doc.open();
    if (sh === 'details') RP.doc.details();
    if (sh === 'guide') RP.guide.open();
    if (sh && sh.indexOf('guide-') === 0) RP.guide.example(sh.slice(6));
    if (sh === 'kit') RP.kitui.kit();
    if (sh === 'panels') RP.kitui.panels();
    if (sh === 'structure' || sh === 'panel' || sh === 'sets') { const c = [...document.querySelectorAll('.tray .cd')].find((x) => x.querySelector('small') && x.querySelector('small').textContent === ({ panel: 'Panel', structure: 'Structure', sets: 'Sets' })[sh]); if (c) c.click(); }
    if (q.get('draw') && A.state.sel && A.state.sel.kind === 'block') RP.draw.start(A.block(A.state.sel.id));
    if (sh === 'height') document.querySelector('.cards .cd:nth-child(3)').click();
    if (q.get('tool') === 'height') RP.tools.height({ kind: 'on', title: 'Height of the tank', onDone: () => {} });
    if (q.get('tool') === 'compass') RP.tools.compass({ onDone: () => {} });
    if (q.get('trace')) RP.picture.startTrace();
  }

  async function boot() {
    await RP.store.ready();
    await A.loadSettings();
    A.init();
    try { A.state.version = await (await fetch('version.json')).json(); } catch (e) { /* opened as a plain file */ }
    const q = new URLSearchParams(location.search);
    if (q.get('demo')) await demo(q);
    else { await A.showHome(); if (q.get('newplan')) A.newPlanSheet(); }
    takeShared();
    console.log('ROOFAPP ready ' + JSON.stringify(A.state.version || {}));
    // "drawn": the screen is up (for a plan, the 3D view has drawn a few times and nothing is being worked
    // out any more, for half a second); the emulator check waits for it before it takes a picture
    let tries = 0, calm = 0;
    const said = () => requestAnimationFrame(() => requestAnimationFrame(() => console.log('ROOFAPP drawn')));
    const drawn = () => {
      const st = A.state;
      if (st.screen !== 'edit' || !RP.scene.ok || ++tries > 200) { said(); return; }
      calm = RP.scene.frames() >= 3 && !st.busy && !st.shadeDue ? calm + 1 : 0;
      if (calm >= 4) { said(); return; }
      RP.scene.request();
      setTimeout(drawn, 150);
    };
    setTimeout(drawn, 300);
    // on a check run, what the app is doing, once a second, so a picture can be matched to it
    if (q.get('demo')) {
      let n = 0;
      const tell = () => {
        const st = A.state, p = st.plan;
        console.log('ROOFAPP state ' + JSON.stringify({ t: n, busy: st.busy, shade: st.shadeDue, tab: st.tab, sel: st.sel ? st.sel.kind : null, ours: p ? p.tables.filter((t) => t.ours).length : null, frames: RP.scene.frames ? RP.scene.frames() : null, hidden: document.hidden }));
        if (++n < 40) setTimeout(tell, 1000);
      };
      tell();
    }
  }
  boot().catch((e) => console.log('ROOFAPP failed ' + (e && e.stack || e)));
  root.addEventListener('error', (e) => console.log('ROOFAPP error ' + e.message + ' ' + (e.filename || '') + ':' + (e.lineno || '')));
  root.addEventListener('unhandledrejection', (e) => console.log('ROOFAPP rejection ' + (e.reason && e.reason.stack || e.reason)));
})(typeof globalThis !== 'undefined' ? globalThis : this);
