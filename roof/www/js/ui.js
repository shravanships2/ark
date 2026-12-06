/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Small building parts of the screens: elements, icons, bottom sheets, the number pad (mm, feet
   and inches, metres), short messages. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const U = RP.units;

  /* h('div', { class: 'x', onclick: fn, text: 'Hello' }, child, child...) */
  function h(tag, attrs) {
    const el = document.createElement(tag);
    if (attrs)
      for (const k of Object.keys(attrs)) {
        const v = attrs[k];
        if (v == null || v === false) continue;
        if (k === 'class') el.className = v;
        else if (k === 'text') el.textContent = v;
        else if (k === 'html') el.innerHTML = v;
        else if (k === 'style' && typeof v === 'object') Object.assign(el.style, v);
        else if (k.slice(0, 2) === 'on' && typeof v === 'function') el.addEventListener(k.slice(2), v);
        else if (k === 'data') for (const d of Object.keys(v)) el.dataset[d] = v[d];
        else el.setAttribute(k, v === true ? '' : v);
      }
    for (let i = 2; i < arguments.length; i++) add(el, arguments[i]);
    return el;
  }
  function add(el, kid) {
    if (kid == null || kid === false) return;
    if (Array.isArray(kid)) { for (const k of kid) add(el, k); return; }
    el.appendChild(typeof kid === 'string' || typeof kid === 'number' ? document.createTextNode(String(kid)) : kid);
  }

  const ICONS = {
    back: 'M15 5l-7 7 7 7', chev: 'M9 5l7 7-7 7', plus: 'M12 5v14M5 12h14', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12.5l4.5 4.5L19 7.5',
    undo: 'M9 14L4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3', redo: 'M15 14l5-5-5-5M20 9H10a6 6 0 0 0 0 12h3',
    more: 'M5 12h.01M12 12h.01M19 12h.01', trash: 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6',
    copy: 'M9 9h11v11H9zM5 15H4V4h11v1', rotate: 'M20 12a8 8 0 1 1-2.6-5.9M20 4v5h-5',
    ruler: 'M3 16L16 3l5 5L8 21zM7 12l2 2M10 9l2 2M13 6l2 2',
    compass: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM15.5 8.5l-2 5-5 2 2-5z',
    camera: 'M4 8h3l2-3h6l2 3h3v11H4zM12 17a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z',
    image: 'M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4M15.5 9.5h.01',
    sun: 'M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M5 19l1.5-1.5M17.5 6.5L19 5',
    play: 'M7 5l12 7-12 7z', pause: 'M8 5v14M16 5v14', share: 'M12 3v13M7 8l5-5 5 5M5 14v6h14v-6',
    roof: 'M3 11l9-7 9 7M5 10v10h14V10M10 20v-6h4v6', cube: 'M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9',
    tree: 'M12 22v-7M12 15a6 6 0 0 0 6-6c0-3-2.5-6-6-6S6 6 6 9a6 6 0 0 0 6 6z', tower: 'M12 2v3M8 22l4-17 4 17M6 22h12M9.3 16.5h5.4M10.3 12h3.4M10.2 8.5l3.9 3.5M13.8 8.5l-3.9 3.5', panel: 'M6 4h12l3 16H3zM12 4v16M4.5 12h15',
    eye: 'M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
    top: 'M4 4h16v16H4zM4 12h16M12 4v16', move: 'M12 3v18M3 12h18M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3',
    target: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 8v8M8 12h8', alert: 'M12 4l9 16H3zM12 10v4M12 17h.01',
    info: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v6M12 7.5h.01', user: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21a8 8 0 0 1 16 0',
    gear: 'M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM19 12a7 7 0 0 0-.1-1.3l2-1.5-2-3.4-2.3 1a7 7 0 0 0-2.3-1.3L14 3h-4l-.3 2.5a7 7 0 0 0-2.3 1.3l-2.3-1-2 3.4 2 1.5a7 7 0 0 0 0 2.6l-2 1.5 2 3.4 2.3-1a7 7 0 0 0 2.3 1.3L10 21h4l.3-2.5a7 7 0 0 0 2.3-1.3l2.3 1 2-3.4-2-1.5c.07-.4.1-.85.1-1.3z',
    height: 'M12 3v18M8 7l4-4 4 4M8 17l4 4 4-4', width: 'M3 12h18M7 8l-4 4 4 4M17 8l4 4-4 4',
    floors: 'M4 20h16M6 20V9l6-5 6 5v11M6 14h12', wall: 'M3 20h18M5 20v-8h14v8M9 12v8M15 12v8',
    phone: 'M8 3h8v18H8zM11 18h2', file: 'M6 3h8l4 4v14H6zM14 3v4h4',
    link: 'M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1',
    wand: 'M5 19L16 8M14 4v3M12.5 5.5h3M19 9v3M17.5 10.5h3M17 3h.01',
    tap: 'M12 13V5.5a1.5 1.5 0 0 1 3 0V12l3.6.9a2 2 0 0 1 1.4 2.4L19 20H11l-3.8-5a1.5 1.5 0 0 1 2.3-1.9L12 15',
    list: 'M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01', shield: 'M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6zM9 12l2 2 4-4',
    tank: 'M6 6c0-1.7 2.7-3 6-3s6 1.3 6 3v12c0 1.7-2.7 3-6 3s-6-1.3-6-3zM6 6c0 1.7 2.7 3 6 3s6-1.3 6-3', ac: 'M3 7h18v8H3zM7 15v3M17 15v3M7 11h10',
    shed: 'M3 9l9-4 9 4M5 9v10M19 9v10M3 9h18', pot: 'M7 11h10l-1.5 9h-7zM6 11h12M12 11c0-3 1-5 3-6M12 11c0-3-1-4-3-5',
    keep: 'M4 4h16v16H4zM4 20L20 4', stairs: 'M4 20h4v-4h4v-4h4V8h4', heater: 'M4 14l10-8 6 4-10 8zM6 19h12',
    house: 'M4 20V9h9v11M13 13h7v7M3 20h18M7 12h3M7 16h3M16 16h1', download: 'M12 3v12M7 10l5 5 5-5M5 21h14',
    box3: 'M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8', wa: 'M4 20l1.3-4A8 8 0 1 1 8 18.7zM9 9.5c0 3 2.5 5.5 5.5 5.5',
    north: 'M12 3l5 16-5-4-5 4z', bksp: 'M9 6h11v12H9l-6-6zM13 10l4 4M17 10l-4 4', calendar: 'M4 6h16v14H4zM4 10h16M8 3v4M16 3v4', pencil: 'M4 20l1-4L16 5l3 3L8 19zM14 7l3 3',
  };
  function icon(name, size, sw) {
    const s = size || 22;
    return '<svg class="ic" width="' + s + '" height="' + s + '" viewBox="0 0 24 24"' + (sw ? ' stroke-width="' + sw + '"' : '') + '><path d="' + (ICONS[name] || ICONS.info) + '"/></svg>';
  }
  const ic = (name, size, sw) => { const t = document.createElement('span'); t.className = 'i'; t.innerHTML = icon(name, size, sw); return t; };

  /* ---------- bottom sheets ---------- */
  const stack = [];
  function sheet(opts) {
    opts = opts || {};
    const scrim = h('div', { class: 'scrim' });
    const body = h('div', { class: 'sheet-body' });
    const el = h('div', { class: 'sheet' + (opts.tall ? ' tall' : '') + (opts.dark ? ' dark' : '') },
      h('div', { class: 'grab' }),
      opts.title ? h('div', { class: 'sheet-head' },
        h('div', { class: 'm' }, h('h2', { text: opts.title }), opts.sub ? h('div', { class: 'small', text: opts.sub }) : null),
        h('button', { class: 'cb gray', 'aria-label': 'Close', html: icon('x', 18, 2.4), onclick: () => api.close() })) : null,
      body);
    let closed = false;
    const api = {
      el, body,
      close(result) {
        if (closed) return;
        closed = true;
        const i = stack.indexOf(api);
        if (i >= 0) stack.splice(i, 1);
        el.classList.remove('in'); scrim.classList.remove('in');
        setTimeout(() => { el.remove(); scrim.remove(); }, 180);
        if (opts.onClose) opts.onClose(result);
      },
    };
    // a sheet opened by a tap on the 3D view gets that tap's own click a moment later: not a close
    const born = performance.now();
    if (!opts.modal) scrim.addEventListener('click', () => { if (performance.now() - born > 400) api.close(); });
    document.body.appendChild(scrim);
    document.body.appendChild(el);
    stack.push(api);
    // two frames, so the slide-in runs from the starting place
    requestAnimationFrame(() => requestAnimationFrame(() => { el.classList.add('in'); scrim.classList.add('in'); }));
    if (opts.content) add(body, typeof opts.content === 'function' ? opts.content(api) : opts.content);
    return api;
  }
  /* The phone's Back button: closes the sheet on top; says whether there was one. */
  function back() {
    const top = stack[stack.length - 1];
    if (!top) return false;
    top.close();
    return true;
  }
  const sheetOpen = () => stack.length > 0;

  let toastEl = null, toastTimer = 0;
  function toast(text, ms) {
    if (!toastEl) { toastEl = h('div', { class: 'toast' }); document.body.appendChild(toastEl); }
    toastEl.textContent = text;
    toastEl.classList.add('in');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('in'), ms || Math.max(2600, text.length * 55));
  }

  function confirm(o) {
    return new Promise((resolve) => {
      let said = false;
      const s = sheet({
        title: o.title, sub: o.text,
        onClose: () => { if (!said) resolve(false); },
        content: (api) => h('div', { class: 'acts pad' },
          h('button', { class: 'bt bl ' + (o.danger ? 'rf' : 'f'), text: o.yes || 'Yes', onclick: () => { said = true; resolve(true); api.close(); } }),
          h('button', { class: 'bt bl gy', text: o.no || 'Cancel', onclick: () => api.close() })),
      });
      return s;
    });
  }

  /* A list to pick one thing from. options: [{ label, sub, value, icon, on, danger }] */
  function pick(o) {
    return sheet({
      title: o.title, sub: o.sub, tall: o.tall,
      content: (api) => {
        const g = h('div', { class: 'g' });
        for (const op of o.options) {
          g.appendChild(h('button', { class: 'c', onclick: () => { api.close(); o.onPick(op.value, op); } },
            op.icon ? h('span', { class: 'it soft', html: icon(op.icon, 18) }) : null,
            h('div', { class: 'm' }, h('div', { class: 't' + (op.danger ? ' red' : ''), text: op.label }), op.sub ? h('div', { class: 's', text: op.sub }) : null),
            op.on ? h('span', { class: 'ck on', html: icon('check', 14, 3.2) }) : null));
        }
        return [g, o.foot ? h('p', { class: 'cap', text: o.foot }) : null];
      },
    });
  }

  /* ---------- the number pad ----------
     kind 'len': a length, typed in mm, in feet and inches as on the tape (12'6 is 12 ft 6 in, ½
       for half an inch) or in metres; always given back in mm. The unit last used is kept.
     kind 'num' / 'int': a plain number (kW, panels, floors, degrees) with o.unit after it. */
  let lastUnit = 'mm';
  const UNITS = [['mm', 'mm'], ['ft', 'ft in'], ['m', 'm']];
  function pad(o) {
    const len = o.kind === 'len' || !o.kind;
    let unit = len ? o.unit || RP.ui.lastUnit || lastUnit : null;
    let raw = '';
    let fresh = true; // the first key replaces the number shown
    const disp = h('div', { class: 'kp-num num' });
    const conv = h('div', { class: 'kp-conv num' });
    const note = h('div', { class: 'kp-note' });
    const parse = () => {
      if (!raw) return null;
      if (len) return U.parse(raw, unit);
      const v = Number(raw);
      return isFinite(v) ? v : null;
    };
    const startText = () => (o.value == null || !isFinite(o.value) ? '' : len ? U.inUnit(o.value, unit) : String(Math.round(o.value * 1000) / 1000));
    const showText = (t) => {
      if (!len) return t + (o.unit ? ' ' + o.unit : '');
      if (unit === 'ft') return t.indexOf("'") < 0 ? t + "'" : t.replace("'", "' ") + (/'\d/.test(t) ? '"' : '');
      return t + (unit === 'm' ? ' m' : ' mm');
    };
    const segEl = len ? h('div', { class: 'seg kp-seg' }) : null;
    const drawSeg = () => {
      if (!segEl) return;
      segEl.innerHTML = '';
      for (const [k, label] of UNITS) segEl.appendChild(h('button', { class: k === unit ? 'on' : '', text: label, onclick: () => {
        // the number typed so far stays, shown in the new unit
        const v = fresh ? o.value : parse();
        if (!fresh && raw) o._typed = true;
        unit = k; lastUnit = k; RP.ui.lastUnit = k; if (o.onUnit) o.onUnit(k);
        if (v != null) o.value = v;
        raw = ''; fresh = true;
        drawSeg(); drawKeys(); show();
      } }));
    };
    const show = () => {
      const t = raw ? raw : fresh ? startText() : '';
      disp.textContent = t ? showText(t) : len ? showText('0') : '0';
      disp.classList.toggle('dim', !raw);
      const v = fresh ? o.value : parse();
      conv.textContent = len && v != null && isFinite(v) ? (unit === 'mm' ? '= ' + U.ft(v) + (v >= 1000 ? '  ·  ' + U.m(v) : '') : '= ' + U.mm(v) + ' mm') : '';
      let msg = o.hint || (len && unit === 'ft' ? "Feet, then ' and inches: 12'6 is 12 ft 6 in" : '');
      const bad = raw && (v == null || (o.min != null && v < o.min) || (o.max != null && v > o.max));
      if (raw && v == null) msg = len && unit === 'ft' ? 'Not a length yet. Inches go up to 11.' : 'Not a number yet.';
      else if (raw && o.min != null && v < o.min) msg = 'At least ' + (len ? U.mm(o.min) + ' mm' : o.min + (o.unit ? ' ' + o.unit : ''));
      else if (raw && o.max != null && v > o.max) msg = 'At most ' + (len ? U.mm(o.max) + ' mm' : o.max + (o.unit ? ' ' + o.unit : ''));
      note.textContent = msg;
      note.classList.toggle('bad', !!bad);
    };
    const press = (k) => {
      if (fresh) { raw = ''; fresh = false; }
      if (k === 'del') raw = raw.slice(0, -1);
      else if (k === "'") { if (raw && raw.indexOf("'") < 0 && raw.indexOf('.') < 0) raw += "'"; }
      else if (k === '½') { if (raw.indexOf("'") >= 0 && !/[.½]/.test(raw.slice(raw.indexOf("'")))) raw += '½'; }
      else if (k === '.') { const seg = raw.slice(raw.indexOf("'") + 1); if (seg.indexOf('.') < 0) raw += seg ? '.' : '0.'; }
      else if (raw.length < 9) { if (/½$/.test(raw)) return; raw += k; }
      show();
    };
    let api;
    const done = () => {
      let v = fresh ? (o.value != null ? o.value : null) : parse();
      if (!fresh && !raw && o.allowEmpty) v = null;
      else if (v == null || (o.min != null && v < o.min) || (o.max != null && v > o.max)) { disp.classList.remove('shake'); void disp.offsetWidth; disp.classList.add('shake'); return; }
      if (o.kind === 'int' && v != null) v = Math.round(v);
      api.close();
      o.onDone(v, { unit, typed: !fresh || !!o._typed });
    };
    const keysEl = h('div', { class: 'kp' });
    const key = (label, k, cls) => h('button', { class: 'kp-k ' + (cls || ''), onclick: () => { if (k === 'done') done(); else if (k === 'clr') { api.close(); o.onDone(null, { unit }); } else if (k) press(k); } }, label);
    function drawKeys() {
      keysEl.innerHTML = '';
      const ft = len && unit === 'ft', dec = (len && unit !== 'mm') || o.kind === 'num';
      for (const k of [
        key('7', '7'), key('8', '8'), key('9', '9'), key(ic('bksp', 24), 'del', 'fn'),
        key('4', '4'), key('5', '5'), key('6', '6'), ft ? key("ft '", "'", 'fn') : key('', '', 'off'),
        key('1', '1'), key('2', '2'), key('3', '3'), dec ? key('.', '.', 'fn') : key('', '', 'off'),
        ft ? key('½', '½', 'fn') : o.allowEmpty ? key('Clear', 'clr', 'fn sm') : key('', '', 'off'), key('0', '0'), key('Done', 'done', 'go'),
      ]) keysEl.appendChild(k);
    }
    const presets = (o.presets || []).length ? h('div', { class: 'kp-pre' }, o.presets.map((p) => h('button', { class: 'chip gy' + (p.on ? ' sel' : ''), text: p.label, onclick: () => { api.close(); o.onDone(p.value, { unit, preset: true }); } }))) : null;
    api = sheet({
      title: o.title, sub: o.sub,
      content: () => [
        segEl,
        h('div', { class: 'kp-top' }, disp, conv, note),
        presets,
        o.extra ? h('div', { class: 'pad' }, h('button', { class: 'bt bl tn', onclick: () => { api.close(); o.extra.run(); } }, ic(o.extra.icon || 'camera', 20), o.extra.label)) : null,
        keysEl,
      ],
    });
    drawSeg(); drawKeys(); show();
    return api;
  }
  const keypad = pad;

  RP.ui = { h, add, icon, ic, sheet, back, sheetOpen, toast, confirm, pick, pad, keypad, lastUnit: 'mm' };
})(typeof globalThis !== 'undefined' ? globalThis : this);
