/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The Sun tab: the day and the time of the sun on the view, playing the day, the Sun score on the
   panels, where a taller building can throw shade, and the shade numbers. */
(function (root) {
  const RP = root.RP, A = RP.app, SH = RP.shade, U = RP.units, R = RP.report;
  const { h, icon, ic } = RP.ui;
  const N = (RP.sunui = {});
  let sliderBox = null;

  N.tray = function (t) {
    const st = A.state, p = st.plan, res = st.res;
    const days = [['12-21', '21 Dec'], ['3-21', '21 Mar'], ['6-21', '21 Jun'], ['today', 'Today']];
    t.appendChild(h('div', { class: 'row' }, days.map(([k, l]) => h('button', { class: 'chip' + (p.view.day === k ? ' on' : ''), text: l, onclick: () => A.setDay(k) }))));
    sliderBox = h('div', { class: 'slider' });
    t.appendChild(sliderBox);
    N.slider();
    const sw = (on, label, sub, fn) => h('button', { class: 'kv', onclick: fn }, h('span', { class: 'k' }, label, h('small', { text: sub })), h('span', { class: 'sw' + (on ? ' on' : '') }));
    t.appendChild(h('div', { class: 'g', style: { marginTop: '8px' } },
      sw(st.score, 'Sun score on the panels', 'Green 95% and up, amber 85, orange 75, red below', () => { st.score = !st.score; A.rebuild(); A.redraw(); }),
      sw(st.zone, 'Where a taller building shades', 'For a building 3 m taller than our roof, 9 to 3, all year', () => { st.zone = !st.zone; A.rebuild(); A.redraw(); })));
    const sh = res && res.shade;
    const rows = [];
    if (!res || !res.count) rows.push(['Panels', 'None yet']);
    else if (!sh) rows.push(['Shade', 'Counting…']);
    else {
      const all = [...sh.panels.values()].flat();
      const times = all.flatMap((x) => x.decAt);
      const from = times.length ? Math.min(...times) : null, to = times.length ? Math.max(...times) : null;
      rows.push(['21 Dec, ' + R.hourText(A.S.checkFrom) + ' to ' + R.hourText(A.S.checkTo), sh.decPanels ? sh.decPanels + ' of ' + sh.n + ' panels get shade, ' + R.hourText(from) + ' to ' + R.hourText(to) : 'No shade on any panel']);
      rows.push(['Sun score', Math.round(sh.score * 100) + '% of the sun a panel with nothing round it gets']);
      rows.push(['Shade loss in a year', (sh.loss * 100).toFixed(1) + '%']);
      if (res.units != null) rows.push(['Units a year*', U.num(Math.round(res.units / 10) * 10) + ' (' + R.kwText(res.kwp) + ')']);
      if (res.doubtPanels) rows.push(['Not sure', res.doubtPanels + ' panels may get shade if a neighbour is taller than set']);
    }
    t.appendChild(h('div', { class: 'g', style: { marginTop: '8px' } }, rows.map(([k, v]) => h('div', { class: 'kv' }, h('span', { class: 'k', text: k }), h('span', { class: 'vv dark', text: v })))));
    t.appendChild(h('p', { class: 'hint', text: '*Estimate from the sun data for Agra and the roof as built here. The shadows on the view are the same sun the numbers use.' }));
  };

  let parts = null;
  N.slider = function () {
    if (!sliderBox || !sliderBox.isConnected) return;
    const st = A.state, p = st.plan;
    const d = SH.daylight(A.S.location, p.view.day);
    const v = p.view.time;
    const sun = SH.sunAt(A.S.location, st.res.W.faces, p.view.day, v);
    // built once; after that only its numbers change, so a finger on it keeps hold of it
    if (!parts || parts.box !== sliderBox) {
      sliderBox.innerHTML = '';
      const play = h('button', { class: 'cb', 'aria-label': 'Play the day', onclick: () => A.play(!A.state.play) });
      const input = h('input', { type: 'range', step: String(1 / 12) });
      input.addEventListener('input', () => { if (A.state.play) A.play(false); A.setTime(Number(input.value)); });
      const when = h('div', { class: 'when' }), sub = h('small');
      sliderBox.append(play, input, when);
      parts = { box: sliderBox, play, input, when, sub };
    }
    parts.play.innerHTML = icon(st.play ? 'pause' : 'play', 18, 2.4);
    parts.input.min = String(Math.ceil(d.rise * 12) / 12);
    parts.input.max = String(Math.floor(d.set * 12) / 12);
    if (document.activeElement !== parts.input || st.play) parts.input.value = String(v);
    parts.when.textContent = R.hourText(Math.round(v * 12) / 12);
    parts.sub.textContent = Math.round(sun.el) + '° up, ' + RP.sun.compass(sun.az);
    parts.when.appendChild(parts.sub);
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
