/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The Share tab and the sheets around a plan: the customer, the check list for the visit, the
   picture of the view, the numbers as a message, the plan file, the settings, a problem report. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, PL = RP.plan, U = RP.units, R = RP.report, K = RP.kit;
  const { h, icon, ic, sheet, toast, pick, pad, confirm } = RP.ui;
  const H = (RP.share = {});
  const native = () => root.RoofNative;
  const logs = [];
  const orig = console.log.bind(console);
  console.log = function () { try { logs.push(new Date().toISOString().slice(11, 19) + ' ' + Array.from(arguments).join(' ').slice(0, 300)); if (logs.length > 80) logs.shift(); } catch (e) { /* a log that cannot be text */ } orig.apply(null, arguments); };

  /* hand a file to WhatsApp or any app; in a browser it is downloaded */
  function shareFile(name, mime, data, text) {
    const b64 = typeof data === 'string' && data.startsWith('data:') ? data.split(',')[1] : btoa(unescape(encodeURIComponent(data)));
    const N = native();
    if (N && N.shareFile) { try { if (N.shareFile(name, mime, b64, text || '')) return; } catch (e) { /* the browser way below */ } }
    const a = document.createElement('a');
    a.href = 'data:' + mime + ';base64,' + b64; a.download = name;
    document.body.appendChild(a); a.click(); a.remove();
    toast('Saved as ' + name);
  }
  H.file = shareFile;
  function shareText(text) {
    const N = native();
    if (N && N.shareText) { N.shareText(text); return; }
    sheet({ title: 'The message', sub: 'Copy it and paste it in WhatsApp.', content: () => [h('div', { class: 'card' }, h('pre', { class: 'msg', text: text })), h('div', { class: 'acts pad', style: { marginTop: '12px' } }, h('button', { class: 'bt f bl', text: 'Copy', onclick: () => { try { navigator.clipboard.writeText(text); toast('Copied'); } catch (e) { toast('Select the text and copy it'); } } }))] });
  }
  const fileName = (p, ext) => ((p.site.customer || 'plan').replace(/[^A-Za-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'plan') + '-roof' + ext;

  H.picture = function () {
    const p = A.state.plan;
    const url = SC.snapshot();
    shareFile(fileName(p, '.png'), 'image/png', url, R.message(p, A.S, A.state.res));
  };
  H.message = function () {
    const st = A.state;
    if (!st.res.shade) R.shadeOf(st.plan, A.S, st.res);
    shareText(R.message(st.plan, A.S, st.res));
  };
  H.planFile = function (p) {
    const plan = p || A.state.plan;
    shareFile(fileName(plan, '.json'), 'application/json', JSON.stringify(plan), 'Roof plan of ' + (plan.site.customer || 'a customer') + '. Open it in SuryaX.');
  };

  H.tray = function (t) {
    const st = A.state, p = st.plan;
    const tile = (ico, label, sub, fn) => h('button', { class: 'tile wide', onclick: fn }, ic(ico, 24), h('span', { text: label }), h('small', { text: sub }));
    t.appendChild(h('div', { class: 'row' },
      tile('file', 'Design PDF', 'all views', () => RP.doc.open()),
      tile('image', 'Picture', 'of this view', H.picture),
      tile('wa', 'Message', 'with the numbers', H.message),
      tile('file', 'Plan file', 'to keep or send', () => H.planFile()),
      tile('list', 'Check list', countChecks() + ' of 5 done', H.checks)));
    t.appendChild(h('div', { class: 'g', style: { marginTop: '10px' } },
      h('button', { class: 'kv', onclick: () => RP.doc.details() }, h('span', { class: 'k' }, 'Project details', h('small', { text: 'This customer: ST Green ID, inverter, payment, charges, cable lengths, notes' })), h('span', { class: 'vv', html: icon('chev', 18) })),
      h('button', { class: 'kv', onclick: H.customer }, h('span', { class: 'k' }, 'Customer', h('small', { text: [p.site.mobile, p.site.address].filter(Boolean).join(' · ') || 'Name, mobile, address' })), h('span', { class: 'vv', text: p.site.customer || 'Add' })),
      h('button', { class: 'kv', onclick: H.report }, h('span', { class: 'k' }, 'Report a problem', h('small', { text: 'Sends the plan and what the app did to the office' })), h('span', { class: 'vv', html: icon('chev', 18) }))));
  };
  const countChecks = () => R.checks(A.state.plan, A.S, A.state.res).filter((c) => c.ok).length;

  H.customer = function () {
    const p = A.state.plan, f = Object.assign({}, p.site);
    sheet({ title: 'Customer', tall: true, content: (api) => {
      const inp = (key, label, type) => h('div', { class: 'field' }, h('label', { text: label }), h('input', { class: 'inp', type: type || 'text', value: f[key] || '', oninput: (e) => { f[key] = e.target.value; } }));
      return [inp('customer', 'Name'), inp('mobile', 'Mobile', 'tel'), inp('address', 'Address or area'), inp('executive', 'Measured by'), inp('notes', 'Notes'),
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', text: 'Save', onclick: () => { api.close(); A.change((pp) => { for (const k of ['customer', 'mobile', 'address', 'executive', 'notes']) pp.site[k] = (f[k] || '').trim(); }, { keepPanels: true }); if (f.executive && !A.S.executive) { A.S.executive = f.executive.trim(); A.saveSettings(); } } }))];
    } });
  };

  H.checks = function () {
    const st = A.state, p = st.plan;
    if (!st.res.shade) R.shadeOf(p, A.S, st.res);
    const list = R.checks(p, A.S, st.res), all = list.every((c) => c.ok);
    sheet({ title: 'Check list', sub: all ? 'Everything for the visit is done.' : 'Before the plan goes to the customer.', tall: true, content: (api) => [
      h('div', { class: 'g' }, list.map((c) => h('div', { class: 'c' }, h('span', { class: 'ck' + (c.ok ? ' on' : ''), html: c.ok ? icon('check', 14, 3.2) : '' }), h('div', { class: 'm' }, h('div', { class: 't', text: c.text }))))),
      st.res.issues.length ? h('div', { class: 'lbl', text: 'To look at' }) : null,
      st.res.issues.length ? h('div', { class: 'g' }, st.res.issues.map((i) => h('div', { class: 'issue', onclick: () => { if (i.ref) { api.close(); A.select(i.ref.table ? { kind: 'table', id: i.ref.table } : { kind: 'block', id: i.ref.block }); } } }, h('span', { class: 'it ' + (i.level === 'stop' ? 'rd' : i.level === 'warn' ? 'yl' : 'gr'), html: icon(i.level === 'note' ? 'info' : 'alert', 16) }), h('p', { text: i.text })))) : null,
      h('div', { class: 'acts pad', style: { marginTop: '14px' } },
        p.verify && p.verify.done ? h('div', { class: 'nt mint' }, 'Verified by ' + (p.verify.by || 'the executive') + ' on ' + new Date(p.verify.at).toLocaleDateString('en-IN')) :
          h('button', { class: 'bt ' + (all ? 'f' : 'gy') + ' bl', text: all ? 'Mark as verified' : 'Mark as verified anyway', onclick: () => { api.close(); A.change((pp) => { pp.verify = { done: true, at: new Date().toISOString(), by: pp.site.executive || A.S.executive || '' }; }, { keepPanels: true }); toast('Marked as verified'); } })),
    ] });
  };

  const EMPTY = { front: 'Middle of the front row', back: 'Middle of the back row', end: 'End with less sun' };
  /* App settings, on Home only: one set for every plan on this phone, never part of a customer's
     plan (Bharat, 7 Dec 2026: "keep the app settings separate from the plan settings"). A plan's own
     details are its Project details. Your name, then the settings in parts, in the order of the work.
     Each part opens on a sheet of its own over the list, so no part is mixed with another. */
  const PARTS = [
    ['company', 'Company', 'Logo, name, phone numbers, website'],
    ['pdf', 'Design PDF', 'Additional notes, the approval page'],
    ['equip', 'Panels and structure', 'Panel models, the structure kit, the defaults for new plans'],
    ['place', 'Placing the panels', 'Empty places on a set, the wall gap, clearances'],
    ['build', 'Buildings', 'Floor height and parapet for new blocks'],
    ['sun', 'Sun and generation', 'Units per kW per year, the shade check hours'],
    ['phone', 'This phone', 'Feet with mm, eye height, 3D quality'],
  ];
  const aboutText = () => { const v = A.state.version; return 'Version ' + ((v && v.version) || '') + (v && v.build ? ', build ' + v.build : '') + '. Developed by Shravan Chaudhary.'; };
  H.settings = function (part) {
    if (typeof part === 'string' && part) return settingsPart(part);
    const S = A.S;
    sheet({ title: 'App settings', sub: 'For every plan on this phone. A customer\'s own details are in the plan, under Project details.', tall: true, content: () => [
      h('div', { class: 'g' }, h('div', { class: 'field', style: { margin: '10px 12px' } },
        h('label', { text: 'Your name' }),
        h('input', { class: 'inp', value: S.executive || '', placeholder: 'Name', oninput: (e) => { S.executive = e.target.value; A.saveSettings(); } }),
        h('p', { class: 'hint', text: 'Printed as Prepared by on the design PDF of your new plans.' }))),
      h('div', { class: 'g', style: { marginTop: '16px' } }, PARTS.map(([key, label, sub]) =>
        h('button', { class: 'kv', data: { part: key }, onclick: () => settingsPart(key) }, h('span', { class: 'k' }, label, h('small', { text: sub })), h('span', { class: 'vv', html: icon('chev', 18) })))),
      h('p', { class: 'cap', text: aboutText() }),
    ] });
  };
  function settingsPart(key) {
    const S = A.S, part = PARTS.find((q) => q[0] === key);
    if (!part) return;
    if (key === 'company') return RP.doc.companySheet();
    const row = (label, sub, value, fn) => h('button', { class: 'kv', onclick: fn }, h('span', { class: 'k' }, label, sub ? h('small', { text: sub }) : null), h('span', { class: 'vv', text: value }));
    const lenRow = (k, label, sub, min, max) => row(label, sub, A.lenText(S[k]), () => pad({ title: label, sub, value: S[k], min, max, onDone: (v) => { S[k] = v; A.saveSettings(); reopen(); A.evaluate(); } }));
    let api = null;
    const reopen = () => { if (api) api.close(); setTimeout(() => settingsPart(key), 220); };
    const D = RP.doc;
    const parts = {
      pdf: () => [
        h('div', { class: 'g' },
          row('Additional notes', 'Numbered points on page 2 of every PDF', D.pointsOf().length + ' points', () => D.pointsSheet(reopen)),
          row('Notes and approval page', 'The notes of the plan and the two boxes to sign', D.APPROVAL[D.approval()], () => pick({ title: 'Notes and approval page', sub: 'The notes of the plan, what the customer will arrange, and the boxes Design done by and Client signature.', options: [
            ['last', 'In the PDF, as its last page'], ['separate', 'Its own PDF, to print and sign'], ['none', 'Not in the PDF. The notes go on page 2.']].map(([v, sub]) => ({ label: D.APPROVAL[v], sub, value: v, on: D.approval() === v })), onPick: (v) => { S.approval = v; A.saveSettings(); reopen(); } }))),
      ],
      equip: () => [
        h('div', { class: 'g' },
          row('Panel models', 'Makes, wattages and sizes. The default panel for new plans', (K.panelById(S.panels, S.panel.id) ? K.panelById(S.panels, S.panel.id).make + ' ' : '') + S.panel.watt + ' W', () => RP.kitui.panels()),
          row('Structure kit', 'Columns, rafters, purlins and sets, from the supplier\'s drawing', (S.kit.label || 'Prefab'), () => RP.kitui.kit()),
          row('Default structure', 'For new plans', S.structure.kind === 'prefab' ? 'Prefab kit, ' + ((S.kit.sets[S.structure.set] || {}).label || 'Hot dip') : 'Site-cut', () => pick({ title: 'Default structure', options: [['prefab', 'hdg', 'Prefab kit, hot dip'], ['prefab', 'zam', 'Prefab kit, ZAM'], ['raised', 'hdg', 'Site-cut, raised 6 × 8']].map(([k, set, l]) => ({ label: l, value: [k, set], on: S.structure.kind === k && (k !== 'prefab' || S.structure.set === set) })), onPick: (v) => { S.structure.kind = v[0]; S.structure.set = v[1]; if (v[0] === 'raised') { S.structure.front = 1829; S.structure.back = 2438; } A.saveSettings(); reopen(); } })),
          row('Civil block', 'Default size under each column', U.mm(S.structure.civil.l) + ' × ' + U.mm(S.structure.civil.w) + ' × ' + U.mm(S.structure.civil.h), () => pick({ title: 'Civil block, default size', options: [['l', 'Length'], ['w', 'Width'], ['h', 'Height']].map(([k, l]) => ({ label: l + ' ' + U.mm(S.structure.civil[k]) + ' mm', value: k })), onPick: (k) => pad({ title: 'Civil block: ' + ({ l: 'length', w: 'width', h: 'height' })[k], value: S.structure.civil[k], min: k === 'h' ? 0 : 200, max: 1200, onDone: (v) => { S.structure.civil[k] = v; A.saveSettings(); reopen(); } }) }))),
      ],
      place: () => [
        h('div', { class: 'g' },
          row('Empty places on a set', 'When a set has more places than panels. A place in winter shade stays empty first.', EMPTY[S.emptyAt] || EMPTY.front, () => pick({ title: 'Empty places on a set', options: Object.keys(EMPTY).map((v) => ({ label: EMPTY[v], value: v, on: (S.emptyAt || 'front') === v })), onPick: (v) => { S.emptyAt = v; A.saveSettings(); reopen(); if (A.state.plan && A.state.plan.solar.mode === 'auto') A.placePanels({ quiet: true }); } })),
          lenRow('wallGap', 'Wall gap', 'Inside face of the wall to the panels', 0, 3000),
          lenRow('itemGap', 'Clearance around objects, low structure', null, 0, 3000),
          lenRow('clearance', 'Clearance above objects and walls', 'Minimum gap between the steel and anything below it', 0, 2000),
          lenRow('steelClear', 'Side clearance of the steel', 'Minimum gap beside columns and bracing', 0, 1000)),
      ],
      build: () => [
        h('div', { class: 'g' },
          lenRow('floorH', 'Floor height', 'Used for G to G+5 on every building', 2000, 6000),
          lenRow('parapetH', 'Parapet height', 'Default when a parapet is added', 100, 3000),
          lenRow('parapetT', 'Parapet thickness', null, 50, 600)),
      ],
      sun: () => [
        h('div', { class: 'g' },
          row('Units per kW per year', 'Used for the yearly estimate', U.num(S.unitsPerKwp), () => pad({ kind: 'int', unit: 'units', title: 'Units per kW per year', value: S.unitsPerKwp, min: 600, max: 2500, onDone: (v) => { S.unitsPerKwp = v; A.saveSettings(); reopen(); A.evaluate(); } })),
          row('Shade check, 21 December', 'Time window', R.hourText(S.checkFrom) + ' to ' + R.hourText(S.checkTo), () => pick({ title: 'Shade check hours', options: [[9, 15], [9.5, 15], [10, 15], [9, 16], [8.5, 15.5]].map(([a, b]) => ({ label: R.hourText(a) + ' to ' + R.hourText(b), value: [a, b], on: S.checkFrom === a && S.checkTo === b })), onPick: (v) => { S.checkFrom = v[0]; S.checkTo = v[1]; A.saveSettings(); reopen(); A.evaluate(); } }))),
      ],
      phone: () => [
        h('div', { class: 'g' },
          row('Show feet with mm', 'On cards and the number pad, or the pad only', S.feet === 'pad' ? 'Pad only' : 'Cards and pad', () => { S.feet = S.feet === 'pad' ? 'cards' : 'pad'; A.saveSettings(); reopen(); A.redraw(); }),
          lenRow('eyeH', 'Eye height', 'Used when measuring with the phone', 1000, 2200),
          row('3D quality', 'Fast suits older phones', ({ auto: 'Normal', sharp: 'Sharp', fast: 'Fast' })[S.quality] || 'Normal', () => pick({ title: '3D quality', options: [['auto', 'Normal'], ['sharp', 'Sharp'], ['fast', 'Fast']].map(([v, l]) => ({ label: l, value: v, on: S.quality === v })), onPick: (v) => { S.quality = v; A.saveSettings(); SC.quality(v); reopen(); } }))),
      ],
    };
    api = sheet({ title: part[1], sub: part[2], tall: true, content: parts[key] });
  }
  H.settingsPart = settingsPart;

  H.report = function () {
    const st = A.state;
    const data = { app: st.version || null, ua: navigator.userAgent, screen: [innerWidth, innerHeight, devicePixelRatio], when: new Date().toISOString(), camera: RP.cam.state(), log: logs.slice(-60), plan: st.plan };
    shareFile('suryax-problem-' + Date.now() + '.json', 'application/json', JSON.stringify(data), 'SuryaX problem report. Say in a line what went wrong.');
  };

  H.planMenu = function () {
    pick({ title: A.state.plan.site.customer || 'This plan', options: [
      { label: 'Customer', icon: 'user', value: 'c' }, { label: 'Check list', icon: 'list', value: 'k' },
      { label: 'Design document (PDF)', icon: 'file', value: 'o' }, { label: 'How to use', icon: 'info', value: 'g' },
      { label: 'Picture of the view', icon: 'image', value: 'p' }, { label: 'Plan file', icon: 'file', value: 'f' },
      { label: 'Project details', icon: 'pencil', value: 'j' }, { label: 'Delete this plan', icon: 'trash', value: 'd', danger: true },
    ], onPick: async (v) => {
      if (v === 'c') H.customer(); if (v === 'k') H.checks(); if (v === 'p') H.picture(); if (v === 'f') H.planFile(); if (v === 'j') RP.doc.details(); if (v === 'o') RP.doc.open(); if (v === 'g') RP.guide.open();
      if (v === 'd' && (await confirm({ title: 'Delete this plan?', text: 'It will be removed from this phone.', yes: 'Delete', danger: true }))) { const id = A.state.plan.id; A.state.plan = null; await RP.store.deletePlan(id); A.showHome(); }
    } });
  };
  H.homeMenu = function () {
    pick({ title: 'Menu', options: [
      { label: 'How to use', icon: 'info', value: 'g' }, { label: 'Import a plan file', icon: 'download', value: 'i' }, { label: 'App settings', icon: 'gear', value: 's' },
      { label: 'Open the sample site', icon: 'house', value: 'd' }, { label: 'Check this phone', icon: 'phone', value: 't' },
    ], onPick: (v) => {
      if (v === 'i') H.importPlan(); if (v === 's') H.settings(); if (v === 't') location.href = 'selftest.html'; if (v === 'g') RP.guide.open();
      if (v === 'd') { const p = PL.samplePlan(A.S); RP.store.savePlan(p).then(() => A.openPlan(p.id)); }
    } });
  };
  H.importPlan = function () {
    const inp = h('input', { type: 'file', accept: '.json,application/json' });
    inp.onchange = async () => {
      const f = inp.files && inp.files[0];
      if (!f) return;
      try {
        let p = JSON.parse(await f.text());
        if (p && p.plan && p.ua) p = p.plan; // a problem report holds a plan
        if (!p || (p.v !== 5 && !p.roof)) throw new Error('Not a plan file');
        if (p.v !== 5) { if (!RP.v4) throw new Error('old'); p = await RP.v4.convert(p, A.S); }
        PL.normalise(p, A.S);
        const have = await RP.store.loadPlan(p.id);
        if (have) p.id = PL.newPlan(A.S).id;
        p.updated = new Date().toISOString();
        await RP.store.savePlan(p);
        await A.openPlan(p.id);
        toast('Plan imported');
      } catch (e) { toast(e.message === 'old' ? 'That is a plan from the old app. It cannot be opened here yet.' : 'That file is not a plan the app can open.'); }
    };
    inp.click();
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
