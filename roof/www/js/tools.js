/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Measuring with the phone itself.
   Height: the camera shows a ring, the tilt sensor knows how far up or down the phone points.
     A thing on our roof: aim at its bottom, then at its top. From the eye height the first angle
     gives the distance, the second the height. No tape needed.
     A neighbour's house or a tree: its bottom is out of sight, so the distance to it is typed
     (from the plan or a tape) and one aim at its top gives how far that top is above our roof.
   Lengths are in mm.
   Compass: the phone held flat, its top edge pointing the way the house faces. */
(function (root) {
  const RP = root.RP, A = RP.app;
  const { h, icon, pad } = RP.ui;
  const fmt = (mm) => RP.units.mm(mm) + ' mm';
  const TL = (RP.tools = {});
  let open = null;
  const rad = (d) => (d * Math.PI) / 180, deg = (r) => (r * 180) / Math.PI;
  const awake = (on) => { try { if (root.RoofNative && RoofNative.keepAwake) RoofNative.keepAwake(on); } catch (e) { /* browser */ } };

  TL.back = function () {
    if (!open) return false;
    open.close();
    return true;
  };

  function shell(title, sub, dark) {
    const top = h('div', { class: 'top' }, h('div', { class: 'm' }, h('h2', { text: title }), sub ? h('p', { text: sub }) : null), h('button', { class: 'x', html: icon('x', 20, 2.4), onclick: () => api.close() }));
    const mid = h('div', { class: 'mid' }), bot = h('div', { class: 'bot' });
    const el = h('div', { class: 'tool' }, top, mid, bot);
    const stops = [];
    const api = {
      el, mid, bot, onStop: (fn) => stops.push(fn),
      close() {
        if (open !== api) return;
        open = null;
        for (const fn of stops) { try { fn(); } catch (e) { /* already stopped */ } }
        awake(false);
        el.remove();
        if (RP.scene.ok) RP.scene.setPaused(false);
      },
    };
    if (open) open.close();
    open = api;
    document.body.appendChild(el);
    awake(true);
    if (RP.scene.ok) RP.scene.setPaused(true);
    return api;
  }

  /* opts: kind 'on' (a thing standing on the floor the person stands on: its height) or 'far'
     (something beside the roof: how far its top is above the floor the person stands on),
     title, distance (a first guess for 'far', feet), onDone(feet). */
  TL.height = function (opts) {
    const far = opts.kind === 'far';
    const T = shell(opts.title || 'Measure a height', far ? 'How far its top is above the floor you stand on.' : 'With the camera and the tilt of the phone.');
    const st = { aim: null, base: null, top: null, dist: far && isFinite(opts.distance) && opts.distance > 0 ? opts.distance : null, typed: false, cam: false, sensor: false, buf: [] };
    const video = h('video', { playsinline: true, autoplay: true });
    video.muted = true;
    video.hidden = true; // shown once the camera gives a picture; without a camera the screen stays plain dark
    const ang = h('div', { class: 'ang num', text: '' });
    T.el.insertBefore(h('div', { class: 'shade' }), T.el.firstChild);
    T.el.insertBefore(video, T.el.firstChild);
    T.mid.append(h('div', { class: 'cross' }), ang);

    // the camera, when the phone gives it; without it the phone's long edge is the sight
    let stream = null;
    if (navigator.mediaDevices && navigator.mediaDevices.getUserMedia)
      navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' } }, audio: false }).then((s) => {
        if (open !== T) { s.getTracks().forEach((t) => t.stop()); return; }
        stream = s; video.srcObject = s; video.hidden = false; st.cam = true;
        video.play().catch(() => {});
        draw();
      }).catch(() => { st.cam = false; draw(); });
    T.onStop(() => { if (stream) stream.getTracks().forEach((t) => t.stop()); });

    // how far above the level the phone points: through the back camera, or along its top edge
    const onTilt = (e) => {
      if (e.beta == null) return;
      const b = rad(e.beta), g = rad(e.gamma || 0);
      const v = st.cam ? deg(Math.asin(Math.max(-1, Math.min(1, -Math.cos(b) * Math.cos(g))))) : deg(Math.asin(Math.max(-1, Math.min(1, Math.sin(b)))));
      st.buf.push(v);
      if (st.buf.length > 14) st.buf.shift();
      st.aim = st.buf.reduce((a, c) => a + c, 0) / st.buf.length;
      if (!st.sensor) { st.sensor = true; draw(); }
      ang.textContent = (st.aim >= 0 ? '+' : '') + st.aim.toFixed(1) + '°';
    };
    root.addEventListener('deviceorientation', onTilt);
    T.onStop(() => root.removeEventListener('deviceorientation', onTilt));
    const noSensor = setTimeout(() => { if (!st.sensor && open === T) draw(); }, 1800);
    T.onStop(() => clearTimeout(noSensor));

    const eye = () => A.S.eyeH || 1520;
    /* A thing's own height from two aims, its bottom and its top: distance times the difference
       of the two slopes. The distance is typed, or worked out from the eye height when the bottom
       is on the floor the person stands on. A neighbour's top above our floor: one aim and the
       typed distance, plus the eye height. */
    function result() {
      if (st.top == null) return null;
      const tt = Math.tan(rad(st.top));
      if (far) return st.dist != null ? { value: eye() + st.dist * tt, dist: st.dist } : null;
      if (st.base == null) return null;
      const tb = Math.tan(rad(st.base));
      const d = st.typed ? st.dist : eye() / -tb;
      return { value: d * (tt - tb), dist: d };
    }
    const btn = (cls, text, fn) => h('button', { class: 'bt ' + cls, text, onclick: fn });
    const chip = (text, fn) => h('button', { class: 'chip', text, onclick: fn });
    const typeDist = () => pad({ title: 'How far is it from you?', sub: 'On the level, from where you stand to it.', value: st.dist, min: 300, max: 300000, onDone: (v) => { st.dist = v; st.typed = true; st.base = st.top = null; draw(); } });
    const typeEye = () => pad({ title: 'Height of your eyes', sub: 'From the floor you stand on to the phone held at eye level.', value: eye(), min: 900, max: 2200, onDone: (v) => { A.S.eyeH = v; A.saveSettings(); draw(); } });

    function draw() {
      const b = T.bot;
      b.innerHTML = '';
      const sight = st.cam ? 'the ring' : 'the top edge of the phone';
      if (!st.sensor) {
        b.append(h('div', { class: 'step', text: 'Waiting for the tilt sensor' }), h('div', { class: 'sub', text: 'If nothing happens this phone has no tilt sensor. Type the height from a tape instead.' }), h('div', { class: 'acts' }, btn('gh one', 'Close', () => T.close())));
        return;
      }
      const line = h('div', { class: 'line' }, chip('Eyes ' + fmt(eye()) + ' up', typeEye), chip(st.dist != null && (far || st.typed) ? 'Distance ' + fmt(st.dist) : far ? 'Type the distance' : 'I know the distance', typeDist));
      const r = result();
      if (r && r.value > 15) {
        const v = Math.round(r.value / 10) * 10;
        b.append(h('div', { class: 'big', text: fmt(v) }), h('div', { class: 'sub', text: (far ? 'Its top above the floor you stand on. ' : 'Its height. ') + 'You are ' + fmt(r.dist) + ' from it. Good to about 1 part in 20; a tape is better when you can reach.' }), line,
          h('div', { class: 'acts' }, btn('gh', 'Again', () => { st.base = st.top = null; draw(); }), btn('f', 'Use ' + fmt(v), () => { T.close(); opts.onDone(v); })));
        return;
      }
      if (r) { b.append(h('div', { class: 'step', text: 'That does not work out' }), h('div', { class: 'sub', text: far ? 'The top came out below the floor. Aim again.' : 'The top came out below the bottom. Aim again.' }), line, h('div', { class: 'acts' }, btn('f one', 'Again', () => { st.base = st.top = null; draw(); }))); return; }
      if (far && st.dist == null) {
        b.append(h('div', { class: 'step', text: 'First, how far is it?' }), h('div', { class: 'sub', text: 'Stand at the edge of the roof nearest to it. The distance on the level from you to it, from a tape or by eye.' }), line, h('div', { class: 'acts' }, btn('f one', 'Type the distance', typeDist)));
        return;
      }
      const needBase = !far && st.base == null;
      const set = () => {
        if (st.aim == null) return;
        if (needBase) {
          if (!st.typed && st.aim > -2) { b.querySelector('.sub').textContent = 'Point lower: the bottom must be below your eyes. Stand a little back and hold the phone upright.'; return; }
          st.base = st.aim;
        } else st.top = st.aim;
        draw();
      };
      b.append(
        h('div', { class: 'step', text: needBase ? 'Aim ' + sight + ' at its BOTTOM' : 'Aim ' + sight + ' at its TOP' }),
        h('div', { class: 'sub', text: needBase ? (st.typed ? 'The lowest point of the thing itself, also when it stands up on a room. Hold steady, then press.' : 'Where it meets the floor you stand on. Hold the phone at eye level, then press. For a thing up on a room, type the distance first.') : st.cam ? 'Keep standing in the same place. Hold steady, then press.' : 'Look along the long edge of the phone like a sight, then press.' }),
        line, h('div', { class: 'acts' }, btn('f one', needBase ? 'Set the bottom' : 'Set the top', set)));
    }
    draw();
    return T;
  };

  /* Which way the house faces: onDone(degrees from north, 0 to 359). */
  TL.compass = function (opts) {
    const T = shell('Which way the house faces', 'Hold the phone flat. Point its top edge at the gate side of the house. Stay away from steel and cars.');
    const read = h('b', { class: 'num', text: '' }), word = h('span', { text: 'Waiting for the compass' });
    const rose = h('div', { class: 'rose' });
    for (const [name, a] of [['N', 0], ['E', 90], ['S', 180], ['W', 270]])
      rose.appendChild(h('b', { class: name === 'N' ? 'n' : '', text: name, style: { transform: 'rotate(' + a + 'deg) translateY(-104px) rotate(' + -a + 'deg)' } }));
    T.mid.appendChild(h('div', { class: 'dial' }, rose, h('div', { class: 'ptr' }), h('div', { class: 'read' }, read, word)));
    let head = null;
    const use = h('button', { class: 'bt f one', text: 'Use this direction', disabled: true, onclick: () => { if (head == null) return; T.close(); opts.onDone(Math.round(head) % 360); } });
    T.bot.append(h('div', { class: 'acts' }, use));
    const buf = [];
    const onTurn = (e) => {
      let hd = null;
      if (typeof e.webkitCompassHeading === 'number') hd = e.webkitCompassHeading;
      else if (e.alpha != null && (e.absolute || e.type === 'deviceorientationabsolute')) hd = (360 - e.alpha) % 360;
      if (hd == null) return;
      // the mean of the last readings, on the circle (359 and 1 average to 0, not 180)
      buf.push(hd);
      if (buf.length > 12) buf.shift();
      const sx = buf.reduce((a, c) => a + Math.sin(rad(c)), 0), sy = buf.reduce((a, c) => a + Math.cos(rad(c)), 0);
      head = (deg(Math.atan2(sx, sy)) + 360) % 360;
      read.textContent = Math.round(head) % 360 + '°';
      word.textContent = RP.sun.compass(head);
      rose.style.transform = 'rotate(' + -head + 'deg)';
      const late = T.bot.querySelector('.sub');
      if (late) late.remove();
      use.disabled = false;
      use.textContent = 'Use ' + (Math.round(head) % 360) + '° ' + RP.sun.compass(head);
    };
    root.addEventListener('deviceorientationabsolute', onTurn);
    root.addEventListener('deviceorientation', onTurn);
    T.onStop(() => { root.removeEventListener('deviceorientationabsolute', onTurn); root.removeEventListener('deviceorientation', onTurn); });
    const none = setTimeout(() => { if (head == null && open === T) { word.textContent = 'No compass'; T.bot.insertBefore(h('div', { class: 'sub', text: 'This phone gives no compass reading. Close this and pick the direction by hand.' }), T.bot.firstChild); } }, 2500);
    T.onStop(() => clearTimeout(none));
    return T;
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
