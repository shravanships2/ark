/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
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
      else { A.pendingPic = blob; RP.ui.toast('Picture received. Open or make a plan and it goes under the roof.', 6000); }
    } catch (e) { RP.ui.toast('Could not open the shared picture.'); }
  }
  A.offerPicture = async function (blob) {
    A.pendingPic = null;
    if (await RP.ui.confirm({ title: 'Use the shared picture for this roof?', text: 'It is laid under the model, and you draw the roof on it.', yes: 'Use it' })) RP.tabs.addPicture(blob);
  };

  root.RoofApp = {
    back: () => A.back(),
    pause: () => { if (A.state.play) A.play(false); A.save(true); },
    resume: () => { RP.scene.request && RP.scene.ok && RP.scene.request(); },
    sharedImage: () => { takeShared(); },
  };
  root.addEventListener('visibilitychange', () => { if (document.hidden) root.RoofApp.pause(); });

  async function boot() {
    await RP.store.ready();
    await A.loadSettings();
    A.init();
    try { A.state.version = await (await fetch('version.json')).json(); } catch (e) { /* opened as a plain file */ }
    // for checks and pictures of the screens: index.html?demo=1&tab=solar&view=top&sel=ob:o2&solar=panels&time=15
    const q = new URLSearchParams(location.search);
    if (q.get('demo')) {
      const p = RP.plan.samplePlan(A.S);
      p.id = 'demo';
      if (q.get('demo') === 'new') { p.obstacles = []; p.around = []; p.roof.aFaces = null; p.site.customer = 'New customer'; }
      await RP.store.savePlan(p);
      await A.openPlan('demo');
      if (q.get('solar')) A.state.solarMode = q.get('solar');
      if (q.get('time')) A.state.plan.view.time = Number(q.get('time'));
      if (q.get('tab')) A.setTab(q.get('tab'));
      if (q.get('view') === 'top') RP.scene.setMode('top');
      if (q.get('sel')) { const [kind, id] = q.get('sel').split(':'); A.select({ kind, id }); }
      A.redraw();
      if (q.get('tool') === 'height') RP.tools.height({ kind: 'on', title: 'Tank height', onDone: () => {} });
      if (q.get('tool') === 'far') RP.tools.height({ kind: 'far', title: 'Height of that house', distance: 12, onDone: () => {} });
      if (q.get('tool') === 'compass') RP.tools.compass({ onDone: () => {} });
      if (q.get('trace')) RP.edit.startTrace();
      if (q.get('sheet') === 'issues') RP.tabs.issues();
    } else await A.showHome();
    takeShared();
    console.log('ROOFAPP ready ' + JSON.stringify(A.state.version || {}));
    // "drawn": the screen is up (for a plan, the 3D view has drawn a few times); the emulator check waits for it
    let tries = 0;
    const drawn = () => {
      if (A.state.screen !== 'edit' || !RP.scene.ok || RP.scene.frames() >= 2 || ++tries > 200) { console.log('ROOFAPP drawn'); return; }
      RP.scene.request();
      setTimeout(drawn, 150);
    };
    setTimeout(drawn, 300);
  }
  boot().catch((e) => console.log('ROOFAPP failed ' + (e && e.stack || e)));
  root.addEventListener('error', (e) => console.log('ROOFAPP error ' + e.message + ' ' + (e.filename || '') + ':' + (e.lineno || '')));
  root.addEventListener('unhandledrejection', (e) => console.log('ROOFAPP rejection ' + (e.reason && e.reason.stack || e.reason)));
})(typeof globalThis !== 'undefined' ? globalThis : this);
