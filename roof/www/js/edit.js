/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Finger work on the 3D view, like a block game: tap a thing to pick it, drag it to move it, pull a
   dot to stretch it, pull the arrow to raise it. A thing dragged onto a room sits on that room.
   One finger on empty space turns the view (or slides it in Top), two fingers zoom and slide.
   Also here: the wall numbers to tap, moving the solar, tapping panels on and off, and drawing
   the roof outline corner by corner (on a map picture or on a grid). */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, M = RP.model, G = RP.geom, PL = RP.plan, PN = RP.planner;
  const { h, toast, keypad, confirm, icon } = RP.ui;
  const state = A.state, fmt = RP.units.fmtLen, R = A.round;
  const E = (RP.edit = {});
  let view, overlay, attached = false, marks = [], live = null, tag = null, drag = null, svg = null;
  const GRID = 0.25, MIN = 0.5;
  const snap = (v, g) => Math.round(v / (g || GRID)) * (g || GRID);
  const typeOf = (o) => PL.OBSTACLE_TYPES[o.type] || PL.OBSTACLE_TYPES.other;

  E.attach = function () {
    if (attached) return;
    attached = true;
    view = A.$('view');
    overlay = A.$('overlay');
    view.addEventListener('pointerdown', onDown, true);
    view.addEventListener('pointermove', onMove, true);
    view.addEventListener('pointerup', onUp, true);
    view.addEventListener('pointercancel', onUp, true);
    // a touch on the 3D view is all pointer work here; without this the browser adds a late click
    view.addEventListener('touchend', (e) => { if (e.target.tagName === 'CANVAS' && e.cancelable) e.preventDefault(); }, { passive: false });
    SC.onFrame(place);
  };

  /* ---------- marks drawn over the view, kept on their roof points every frame ---------- */
  /* push: the mark stands px screen pixels away from its roof point, in the direction dir, or
     away from the roof point from(): the dots stay clear of a small thing and of each other. */
  function mark(el, pos, push) { overlay.appendChild(el); marks.push({ el, pos, push }); return el; }
  function place() {
    for (const m of marks) {
      const p = typeof m.pos === 'function' ? m.pos() : m.pos;
      const s = p ? SC.toScreen(p[0], p[1], p[2]) : null;
      if (!s || !s[2]) { m.el.style.display = 'none'; continue; }
      let x = s[0], y = s[1];
      if (m.push) {
        let dx = m.push.dir[0], dy = m.push.dir[1];
        if (m.push.from) {
          const c = m.push.from(), q = SC.toScreen(c[0], c[1], c[2]), len = Math.hypot(x - q[0], y - q[1]);
          if (len > 0.5) { dx = (x - q[0]) / len; dy = (y - q[1]) / len; }
        }
        x += dx * m.push.px; y += dy * m.push.px;
      }
      m.el.style.display = '';
      m.el.style.left = x.toFixed(1) + 'px';
      m.el.style.top = y.toFixed(1) + 'px';
    }
    if (state.trace && svg) drawTrace();
  }

  /* Builds the marks for what is on screen now: wall numbers (Roof tab), the stretch dots of the
     picked thing, the corners being drawn. */
  E.refresh = function () {
    if (!attached) return;
    overlay.innerHTML = '';
    marks = [];
    svg = null;
    tag = null;
    const res = state.res, sc = res && res.scene;
    if (state.trace) { traceMarks(); place(); return; }
    if (!sc || !sc.shape || !sc.shape.walls) return;
    if (state.tab === 'roof') wallMarks(sc);
    const sel = state.sel;
    if (sel && ((sel.kind === 'ob' && state.tab === 'things') || (sel.kind === 'ar' && state.tab === 'around'))) {
      live = SC.boxOf(sel.kind + ':' + sel.id);
      if (live) handleMarks(sel);
    } else live = null;
    place();
  };

  function wallMarks(sc) {
    const pt = sc.pt || 0, z = Math.max(0, sc.ph || 0);
    sc.shape.walls.forEach((w, i) => {
      const mid = [(w.p0[0] + w.p1[0]) / 2, (w.p0[1] + w.p1[1]) / 2];
      const el = h('button', { class: 'wl' + (w.measured ? ' m' : ''), onclick: () => E.wallPad(i) }, h('small', { text: String(i + 1) }), fmt(w.len));
      mark(el, [mid[0] + w.n[0] * (pt + 1.6), mid[1] + w.n[1] * (pt + 1.6), z]);
    });
  }
  /* The number pad for one wall. A rectangle keeps its opposite walls equal. */
  E.wallPad = function (i) {
    const roof = state.plan.roof, w = roof.walls[i], sc = state.res.scene;
    const cur = sc.shape.walls[i] ? sc.shape.walls[i].len : w.len;
    keypad({
      kind: 'len', title: 'Wall ' + (i + 1) + (i === 0 ? ', the front' : ''), sub: 'What the tape says, inside the parapet.', value: cur, min: 2, max: 400,
      onDone: (v) => A.change((p) => {
        const ws = p.roof.walls;
        ws[i].len = R(v); ws[i].m = true;
        if (p.roof.mode === 'rect' && ws.length === 4) { ws[(i + 2) % 4].len = R(v); ws[(i + 2) % 4].m = true; }
      }),
    });
  };

  /* ---------- the picked thing: dots to stretch it, an arrow to raise it ---------- */
  function shapeOf(sel) {
    if (sel.kind === 'ar') { const n = A.selected(); return n && n.kind === 'tree' ? 'round' : 'box'; }
    const o = A.selected(), t = o ? typeOf(o) : {};
    return t.pots ? 'fixed' : t.round ? 'round' : t.cut ? 'flat' : 'box';
  }
  function handleMarks(sel) {
    const kind = shapeOf(sel);
    const top = () => live.z0 + live.h;
    const mid = () => [live.x + live.l / 2, live.y + live.w / 2, top()];
    const dots = kind === 'fixed' ? [] : kind === 'round' ? [['r', () => [live.x + live.l, live.y + live.w / 2, top()], [1, 0]]] : [
      ['x0', () => [live.x, live.y + live.w / 2, top()], [-1, 0]], ['x1', () => [live.x + live.l, live.y + live.w / 2, top()], [1, 0]],
      ['y0', () => [live.x + live.l / 2, live.y, top()], [0, -1]], ['y1', () => [live.x + live.l / 2, live.y + live.w, top()], [0, 1]],
    ];
    for (const [code, pos, dir] of dots) mark(handle(code, sel), pos, { from: mid, dir, px: 32 });
    const tall = kind !== 'flat' && SC.getMode() === '3d';
    if (tall) mark(handle('up', sel), mid, { dir: [0, -1], px: 76 });
    tag = mark(h('div', { class: 'tagf', style: { visibility: 'hidden' } }), mid, { dir: [0, -1], px: tall ? 104 : 60 });
  }
  function handle(code, sel) {
    const el = h('div', { class: 'hd' + (code === 'up' ? ' up' : '') }, h('i', code === 'up' ? { html: icon('height', 16, 2.6) } : null));
    let d = null;
    el.addEventListener('pointerdown', (e) => {
      e.preventDefault(); e.stopPropagation();
      const b0 = Object.assign({}, live);
      d = { id: e.pointerId, b0, y0: e.clientY, scale: SC.upScale(b0.x + b0.l / 2, b0.y + b0.w / 2, b0.z0 + b0.h), moved: false };
      try { el.setPointerCapture(e.pointerId); } catch (x) { /* older phones */ }
      el.classList.add('on');
      SC.setMotion('drag', true);
    });
    el.addEventListener('pointermove', (e) => {
      if (!d || e.pointerId !== d.id) return;
      e.preventDefault();
      const b0 = d.b0, nb = Object.assign({}, b0);
      if (code === 'up') {
        if (!(d.scale > 0.5)) return;
        nb.h = Math.max(MIN, snap(b0.h - (e.clientY - d.y0) / d.scale));
        say(fmt(sel.kind === 'ar' ? nb.h + nb.z0 : nb.h) + (sel.kind === 'ar' ? ' above our roof' : ' high'));
      } else {
        const p = SC.rayToLevel(e.clientX, e.clientY, b0.z0 + b0.h);
        if (!p) return;
        if (code === 'x1') nb.l = Math.max(MIN, snap(p[0]) - b0.x);
        else if (code === 'x0') { nb.x = Math.min(snap(p[0]), b0.x + b0.l - MIN); nb.l = b0.x + b0.l - nb.x; }
        else if (code === 'y1') nb.w = Math.max(MIN, snap(p[1]) - b0.y);
        else if (code === 'y0') { nb.y = Math.min(snap(p[1]), b0.y + b0.w - MIN); nb.w = b0.y + b0.w - nb.y; }
        else if (code === 'r') {
          const cxm = b0.x + b0.l / 2, cym = b0.y + b0.w / 2, dia = Math.max(MIN, snap(2 * Math.hypot(p[0] - cxm, p[1] - cym)));
          nb.x = cxm - dia / 2; nb.y = cym - dia / 2; nb.l = nb.w = dia;
        }
        if (sel.kind === 'ob') {
          // a block stops at the walls of the roof it stands on
          const rb = roofBox(sel.id);
          if (code === 'r') { const cxm = b0.x + b0.l / 2, cym = b0.y + b0.w / 2, dia = Math.max(MIN, Math.min(nb.l, 2 * (cxm - rb[0]), 2 * (rb[2] - cxm), 2 * (cym - rb[1]), 2 * (rb[3] - cym))); nb.x = cxm - dia / 2; nb.y = cym - dia / 2; nb.l = nb.w = dia; }
          else {
            if (nb.x < rb[0]) { nb.l -= rb[0] - nb.x; nb.x = rb[0]; }
            if (nb.y < rb[1]) { nb.w -= rb[1] - nb.y; nb.y = rb[1]; }
            nb.l = Math.max(MIN, Math.min(nb.l, rb[2] - nb.x)); nb.w = Math.max(MIN, Math.min(nb.w, rb[3] - nb.y));
          }
        }
        say(code === 'r' ? fmt(nb.l) + ' across' : fmt(nb.l) + ' × ' + fmt(nb.w));
      }
      d.moved = true;
      d.box = nb;
      live = nb;
      SC.morph(sel.kind + ':' + sel.id, nb);
    });
    const end = (e) => {
      if (!d || e.pointerId !== d.id) return;
      el.classList.remove('on');
      SC.setMotion('drag', false);
      const done = d;
      d = null;
      if (done.moved && done.box && e.type === 'pointerup') commit(sel, done.box, code === 'up' ? 'height' : 'size');
      else if (done.moved) { live = done.b0; SC.morph(sel.kind + ':' + sel.id, done.b0); }
    };
    el.addEventListener('pointerup', end);
    el.addEventListener('pointercancel', end);
    return el;
  }
  /* The box of the roof a thing stands on: the main roof, or the room under it. */
  function roofBox(id) {
    const sc = state.res.scene, ob = sc.obstacles.find((x) => x.id === id);
    const host = ob && ob.host !== 'main' ? sc.obstacles.find((x) => x.id === ob.host) : null;
    return host ? [host.x, host.y, host.x + host.l, host.y + host.w] : G.bbox(sc.shape.poly);
  }
  function say(text) { if (tag) { tag.textContent = text; tag.style.visibility = text ? 'visible' : 'hidden'; } }

  /* The roof a thing stands on at a spot: the highest room under its middle, else the main roof. */
  function hostUnder(nb, id, sc) {
    const mx = nb.x + nb.l / 2, my = nb.y + nb.w / 2;
    const under = (b) => { for (let hst = b.host, n = 0; hst && hst !== 'main' && n < 9; n++) { if (hst === id) return true; const up = sc.obstacles.find((x) => x.id === hst); hst = up ? up.host : null; } return false; };
    let best = null;
    for (const b of sc.obstacles) {
      if (!b.block || b.id === id || under(b)) continue;
      if (G.inPoly(b.poly, mx, my) && (!best || b.z1 > best.z1)) best = b;
    }
    return best ? { id: best.id, z: best.z1, hbox: { ox: best.x, oy: best.y }, label: best.label, rect: [best.x, best.y, best.x + best.l, best.y + best.w] }
      : { id: 'main', z: 0, hbox: { walls: sc.shape.walls, rx: sc.refs.rx, ry: sc.refs.ry }, label: 'the roof', rect: G.bbox(sc.shape.poly) };
  }
  /* The box of the roof with that id (the main roof, or a room): what stands on it stays inside. */
  E.hostRect = function (sc, id) {
    const b = id && id !== 'main' ? sc.obstacles.find((x) => x.id === id) : null;
    return b ? [b.x, b.y, b.x + b.l, b.y + b.w] : G.bbox(sc.shape.poly);
  };
  E.keepIn = function (r, x, y, l, w) {
    return [l <= r[2] - r[0] ? Math.max(r[0], Math.min(r[2] - l, x)) : (r[0] + r[2] - l) / 2, w <= r[3] - r[1] ? Math.max(r[1], Math.min(r[3] - w, y)) : (r[1] + r[3] - w) / 2];
  };
  E.hostBox = function (sc, id) {
    const b = id && id !== 'main' ? sc.obstacles.find((x) => x.id === id) : null;
    return b ? { ox: b.x, oy: b.y } : { walls: sc.shape.walls, rx: sc.refs.rx, ry: sc.refs.ry };
  };

  /* Lines a moved thing clicks onto: the walls, the edges of other things, our house for a neighbour. */
  function snapMove(nb, sel, sc) {
    nb.x = snap(nb.x); nb.y = snap(nb.y);
    const xs = [], ys = [];
    if (sel.kind === 'ob') {
      for (const w of sc.shape.walls) { if (w.slanted) continue; if (w.dir === 1 || w.dir === 3) xs.push(w.p0[0]); else ys.push(w.p0[1]); }
      for (const b of sc.obstacles) if (b.id !== sel.id) { xs.push(b.x, b.x + b.l); ys.push(b.y, b.y + b.w); }
    } else {
      const ob = G.bbox(sc.outerPoly);
      xs.push(ob[0], ob[2]); ys.push(ob[1], ob[3]);
      for (const it of sc.around) if (it.id !== sel.id && it.poly) { const bb = G.bbox(it.poly); xs.push(bb[0], bb[2]); ys.push(bb[1], bb[3]); }
    }
    const pull = (v, size, list) => {
      let best = 0.45, out = v;
      for (const c of list) for (const e of [0, size]) { const d = Math.abs(v + e - c); if (d < best) { best = d; out = c - e; } }
      return out;
    };
    nb.x = pull(nb.x, nb.l, xs);
    nb.y = pull(nb.y, nb.w, ys);
  }

  /* Puts the moved, stretched or raised box into the plan. */
  function commit(sel, nb, what) {
    const sc = state.res.scene;
    A.change((p) => {
      if (sel.kind === 'ob') {
        const o = p.obstacles.find((x) => x.id === sel.id);
        if (!o) return;
        const t = typeOf(o);
        // stretched by eye: the size stays "not measured" until a number is typed or measured
        if (what === 'size' && !t.pots) { o.l = R(nb.l); if (!t.round) o.w = R(nb.w); }
        if (what === 'height' && !t.cut) o.h = R(nb.h);
        const host = t.cut ? { id: o.on || 'main', hbox: E.hostBox(sc, o.on) } : hostUnder(nb, o.id, sc);
        o.on = host.id;
        const at = M.localOn(host.hbox, o, nb.x, nb.y, nb.l, nb.w);
        o.x = R(at[0]); o.y = R(at[1]);
      } else {
        const n = p.around.find((x) => x.id === sel.id);
        if (!n) return;
        E.freeAround(n, nb, sc);
        if (what === 'height') { n.topAbove = R(nb.z0 + nb.h); }
      }
    });
  }
  /* A neighbour or tree from the Windows app sits along a wall; once moved by hand it stands free. */
  E.freeAround = function (n, bx, sc) {
    const b = bx || SC.boxOf('ar:' + n.id);
    if (!b) return;
    n.free = true;
    if (n.kind === 'tree') { n.x = R(b.x + b.l / 2); n.y = R(b.y + b.w / 2); n.dia = R(b.l); }
    else { n.x = R(b.x); n.y = R(b.y); n.l = R(b.l); n.w = R(b.w); }
    delete n.wall; delete n.gap; delete n.along; delete n.len;
  };

  /* ---------- fingers on the view ---------- */
  /* The thing under a finger. A tank or pots under the panels can still be picked: where the
     finger lands on the solar and a thing stands under it, the thing is meant. */
  function pickThing(x, y) {
    const hit = SC.pick(x, y);
    if (hit && (hit.kind === 'panel' || hit.kind === 'structure' || hit.kind === 'slot')) {
      const under = SC.pick(x, y, 'solar');
      if (under && (under.kind === 'ob' || under.kind === 'ar')) return under;
    }
    return hit;
  }
  const ptrs = new Map();
  let tap = null;
  function onDown(e) {
    if (e.target.closest && e.target.closest('button, .hd, .wl, .vbar')) return;
    ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (ptrs.size > 1) { tap = null; cancelDrag(); return; }
    tap = { x: e.clientX, y: e.clientY, t: performance.now(), id: e.pointerId };
    if (state.trace || !state.res) return;
    const hit = state.tab === 'solar' ? SC.pick(e.clientX, e.clientY) : pickThing(e.clientX, e.clientY);
    if (!hit) return;
    const sel = state.sel;
    if (state.tab === 'solar' && state.solarMode === 'move' && (hit.kind === 'panel' || hit.kind === 'structure') && state.res.count) startSolar(e, hit);
    else if (sel && live && (state.tab === 'things' || state.tab === 'around')) {
      let lvl = hit && hit.kind === sel.kind && hit.id === sel.id ? hit.point[2] : null;
      if (lvl == null) {
        // a finger is wider than a small thing: close to the picked thing counts as on it
        const r = view.getBoundingClientRect(), c = SC.toScreen(live.x + live.l / 2, live.y + live.w / 2, live.z0 + live.h);
        if (Math.hypot(e.clientX - r.left - c[0], e.clientY - r.top - c[1]) > 24) return;
        lvl = live.z0 + live.h;
      }
      const p0 = SC.rayToLevel(e.clientX, e.clientY, lvl);
      if (!p0) return;
      // rel: how high on the thing the finger holds it, so it stays under the finger when it
      // steps up onto a room or down off it
      drag = { type: 'move', id: e.pointerId, sel, key: sel.kind + ':' + sel.id, b0: Object.assign({}, live), z: live.z0, rel: lvl - live.z0, gx: p0[0] - live.x, gy: p0[1] - live.y, x0: e.clientX, y0: e.clientY, moved: false };
      SC.setControls(false);
    }
  }
  function onMove(e) {
    const q = ptrs.get(e.pointerId);
    if (q) { q.x = e.clientX; q.y = e.clientY; }
    if (tap && e.pointerId === tap.id && Math.hypot(e.clientX - tap.x, e.clientY - tap.y) > 9) tap = null;
    if (!drag || e.pointerId !== drag.id) return;
    if (!drag.moved) {
      if (Math.hypot(e.clientX - drag.x0, e.clientY - drag.y0) < 7) return;
      drag.moved = true;
      SC.setMotion('drag', true);
    }
    e.preventDefault();
    const sc = state.res.scene;
    if (drag.type === 'solar') { const p = SC.rayToLevel(e.clientX, e.clientY, drag.lvl); if (p) moveSolar(p, sc); return; }
    const b0 = drag.b0, ob = G.bbox(sc.outerPoly), isOb = drag.sel.kind === 'ob', o = isOb ? A.selected() : null;
    const rb = isOb ? G.bbox(sc.shape.poly) : null;
    // the box with its base at level z: the finger keeps hold of the same point of the thing
    const boxAt = (z) => {
      const p = SC.rayToLevel(e.clientX, e.clientY, z + drag.rel);
      if (!p) return null;
      const nb = Object.assign({}, b0, { x: p[0] - drag.gx, y: p[1] - drag.gy, z0: z });
      // never out of reach: a thing stays on the roof, a neighbour within a street or two
      if (isOb) { nb.x = Math.max(rb[0], Math.min(Math.max(rb[0], rb[2] - nb.l), nb.x)); nb.y = Math.max(rb[1], Math.min(Math.max(rb[1], rb[3] - nb.w), nb.y)); }
      else { nb.x = Math.max(ob[0] - 160, Math.min(ob[2] + 160 - nb.l, nb.x)); nb.y = Math.max(ob[1] - 160, Math.min(ob[3] + 160 - nb.w, nb.y)); }
      snapMove(nb, drag.sel, sc);
      return nb;
    };
    let z = drag.z;
    if (isOb && o && !typeOf(o).cut) {
      // what the finger points at, looking through the thing it holds: the top of a room, or the roof
      const seen = SC.pick(e.clientX, e.clientY, drag.key);
      if (seen && seen.kind === 'roof') z = 0;
      else if (seen && seen.kind === 'ob') { const b = sc.obstacles.find((x) => x.id === seen.id); if (b && b.block && Math.abs(seen.point[2] - b.z1) < 0.4) z = b.z1; }
    }
    let nb = boxAt(z);
    if (!nb) return;
    if (isOb && o && !typeOf(o).cut) {
      let host = hostUnder(nb, o.id, sc);
      if (Math.abs(host.z - z) > 0.01) {
        // its middle is over another level: place it again at that level, under the finger
        const nb2 = boxAt(host.z);
        if (nb2) { nb = nb2; host = hostUnder(nb, o.id, sc); }
      }
      nb.z0 = host.z;
      drag.z = host.z;
      // all of it on the roof it stands on (in the middle when it is too big for it)
      const hr = host.rect;
      nb.x = nb.l <= hr[2] - hr[0] ? Math.max(hr[0], Math.min(hr[2] - nb.l, nb.x)) : (hr[0] + hr[2] - nb.l) / 2;
      nb.y = nb.w <= hr[3] - hr[1] ? Math.max(hr[1], Math.min(hr[3] - nb.w, nb.y)) : (hr[1] + hr[3] - nb.w) / 2;
      const at = M.localOn(host.hbox, o, nb.x, nb.y, nb.l, nb.w), wd = M.posWords(host.hbox.walls ? host.hbox : null, o);
      say((host.id === 'main' ? '' : 'On the ' + host.label.replace(/^\d+\. /, '').toLowerCase() + ' · ') + fmt(Math.max(0, at[0])) + ' ' + wd.x + ' · ' + fmt(Math.max(0, at[1])) + ' ' + wd.y);
    } else if (!isOb) {
      const gx = nb.x > ob[2] ? nb.x - ob[2] : nb.x + nb.l < ob[0] ? ob[0] - nb.x - nb.l : 0, gy = nb.y > ob[3] ? nb.y - ob[3] : nb.y + nb.w < ob[1] ? ob[1] - nb.y - nb.w : 0;
      say(gx || gy ? fmt(Math.hypot(gx, gy)) + ' from our house' : 'Touching our house');
    }
    drag.box = nb;
    live = nb;
    SC.morph(drag.key, nb);
  }
  function onUp(e) {
    ptrs.delete(e.pointerId);
    const d = drag && e.pointerId === drag.id ? drag : null;
    if (d) {
      drag = null;
      SC.setControls(true);
      SC.setMotion('drag', false);
      if (d.moved) {
        tap = null;
        if (e.type !== 'pointerup') { if (d.type === 'solar') SC.moveSolar(0, 0, true); else { live = d.b0; SC.morph(d.key, d.b0); } return; }
        if (d.type === 'solar') dropSolar(d); else if (d.box) commit(d.sel, d.box, 'move');
        return;
      }
    }
    if (tap && e.pointerId === tap.id && e.type === 'pointerup' && performance.now() - tap.t < 450) { const t = tap; tap = null; onTap(t.x, t.y); }
    tap = null;
  }
  function cancelDrag() {
    if (!drag) return;
    const d = drag;
    drag = null;
    SC.setControls(true);
    SC.setMotion('drag', false);
    if (d.type === 'solar') SC.moveSolar(0, 0, true); else if (d.moved) { live = d.b0; SC.morph(d.key, d.b0); say(''); }
  }

  function onTap(x, y) {
    if (state.trace) { traceTap(x, y); return; }
    const hit = state.tab === 'solar' ? SC.pick(x, y) : pickThing(x, y);
    if (state.tab === 'solar') {
      if (state.solarMode === 'panels' && hit && (hit.kind === 'panel' || hit.kind === 'slot')) toggleSlot(hit.id);
      else if (state.solarMode === 'easy' && hit && hit.kind === 'panel') toast('Easy places the panels by itself. Choose Move or Panels to place them by hand.');
      return;
    }
    if (state.tab === 'show') return;
    if (hit && (hit.kind === 'ob' || hit.kind === 'ar')) { A.select({ kind: hit.kind, id: hit.id }); return; }
    if (state.sel) A.select(null);
  }

  /* ---------- the solar: tap panels on and off, drag the whole system ---------- */
  function toggleSlot(id) {
    const res = state.res, sel = new Set(res.selectedIds);
    if (sel.has(id)) sel.delete(id);
    else {
      if (res.need && sel.size >= res.need) { toast('All ' + res.need + ' panels for ' + res.targetText + ' are on the roof. Take one off first, or change the size.'); return; }
      sel.add(id);
    }
    A.change((p) => { p.layout = { mode: 'manual', selected: Array.from(sel), sig: res.scene.sig, shift: p.layout.shift || {} }; });
  }
  function startSolar(e, hit) {
    const res = state.res, p0 = SC.rayToLevel(e.clientX, e.clientY, hit.point[2]);
    if (!p0) return;
    const sl = hit.kind === 'panel' ? res.selected.find((s) => s.id === hit.id) : null;
    const group = Array.from(new Set(res.selected.filter((s) => !sl || s.surf === sl.surf).map((s) => s.table)));
    drag = { type: 'solar', id: e.pointerId, group, lvl: hit.point[2], p0, x0: e.clientX, y0: e.clientY, moved: false, du: 0, dv: 0, ok: true };
    SC.setControls(false);
  }
  function moveSolar(p, sc) {
    const wx = p[0] - drag.p0[0], wy = p[1] - drag.p0[1];
    drag.du = snap(wx * sc.u[0] + wy * sc.u[1]);
    drag.dv = snap(wx * sc.f[0] + wy * sc.f[1]);
    const fit = sc.fitsGroup(drag.group, drag.du, drag.dv, state.res.selectedIds);
    drag.ok = fit.ok; drag.why = fit.why;
    SC.moveSolar(drag.du * sc.u[0] + drag.dv * sc.f[0], drag.du * sc.u[1] + drag.dv * sc.f[1], fit.ok);
  }
  function dropSolar(d) {
    const sc = state.res.scene;
    if (!(d.du || d.dv)) { SC.moveSolar(0, 0, true); return; }
    if (!d.ok) { SC.moveSolar(0, 0, true); toast((d.why || 'It does not fit there.') + ' The system stays where it was.'); return; }
    const ids = Array.from(state.res.selectedIds);
    A.change((p) => {
      const L = p.layout;
      if (L.mode !== 'manual') { L.mode = 'manual'; L.selected = ids; L.sig = sc.sig; }
      L.shift = L.shift || {};
      for (const tid of d.group) {
        const cur = L.shift[tid] || [0, 0];
        const nu = Math.round((cur[0] + d.du) * 100) / 100, nv = Math.round((cur[1] + d.dv) * 100) / 100;
        if (nu || nv) L.shift[tid] = [nu, nv]; else delete L.shift[tid];
      }
    });
    const up = PN.structuresOf(state.res).filter((x) => x.raised && d.group.includes(x.id));
    if (up.length) toast('It now runs over the ' + [...new Set(up.flatMap((x) => x.rooms.map((r) => r.short.toLowerCase())))].join(' and ') + ': ' + PN.legsSentence(up[0], fmt) + '.', 7000);
  }

  /* ---------- drawing the roof outline, corner by corner ----------
     In the Top view, on the map picture when there is one, else on a grid of 5 ft squares. Then the
     front wall is tapped and its length typed: that sets the scale and turns the roof so its front
     wall is wall 1. */
  E.startTrace = function () {
    const pic = state.plan.picture;
    state.trace = { pts: [], stage: 'corners', pic: !!(pic && pic.key) };
    state.sel = null;
    SC.select(null);
    SC.setMode('top');
    SC.setBlank(true);
    A.render();
  };
  E.endTrace = function () {
    state.trace = null;
    SC.setBlank(false);
    A.$('vbar').hidden = true;
    A.render();
  };
  function traceMarks() {
    const t = state.trace, bar = A.$('vbar');
    svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    overlay.appendChild(svg);
    t.pts.forEach((p, i) => mark(h('div', { class: 'tp' + (i === 0 ? ' first' : '') }), [p[0], p[1], 0]));
    bar.hidden = false;
    bar.innerHTML = '';
    const n = t.pts.length;
    if (t.stage === 'corners') {
      bar.appendChild(h('div', { class: 'm' }, h('b', { text: n ? n + (n === 1 ? ' corner' : ' corners') : 'Tap each corner of the roof' }), n >= 3 ? 'Tap the first corner again, or Done.' : n ? 'Go round the roof, corner by corner.' : t.pic ? 'On the picture. Two fingers zoom.' : 'Each square is 5 ft. Go round the roof.'));
      if (n) bar.appendChild(h('button', { class: 'bt sm gh', text: 'Undo', onclick: () => { t.pts.pop(); A.render(); } }));
      if (n >= 3) bar.appendChild(h('button', { class: 'bt sm wh', text: 'Done', onclick: () => { t.stage = 'front'; A.render(); } }));
      else bar.appendChild(h('button', { class: 'bt sm gh', text: 'Cancel', onclick: () => E.endTrace() }));
    } else {
      bar.appendChild(h('div', { class: 'm' }, h('b', { text: 'Tap the front wall' }), 'The side of the gate. It becomes wall 1.'));
      bar.appendChild(h('button', { class: 'bt sm gh', text: 'Back', onclick: () => { t.stage = 'corners'; A.render(); } }));
    }
  }
  function drawTrace() {
    const t = state.trace, pts = t.pts.map((p) => SC.toScreen(p[0], p[1], 0));
    const d = pts.map((p, i) => (i ? 'L' : 'M') + p[0].toFixed(1) + ' ' + p[1].toFixed(1)).join(' ') + (t.stage === 'front' ? ' Z' : '');
    svg.innerHTML = pts.length > 1 ? '<path d="' + d + '" fill="' + (t.stage === 'front' ? 'rgba(46,125,50,.22)' : 'none') + '" stroke="#FFFFFF" stroke-width="5" stroke-linejoin="round"/><path d="' + d + '" fill="none" stroke="#1F5FBF" stroke-width="2.5" stroke-linejoin="round"/>' : '';
  }
  function traceTap(x, y) {
    const t = state.trace, r = view.getBoundingClientRect();
    const p = SC.rayToLevel(x, y, 0);
    if (!p) return;
    if (t.stage === 'corners') {
      if (t.pts.length >= 3) {
        const f = SC.toScreen(t.pts[0][0], t.pts[0][1], 0);
        if (Math.hypot(f[0] - (x - r.left), f[1] - (y - r.top)) < 30) { t.stage = 'front'; A.render(); return; }
      }
      if (!t.pic) {
        // on the grid: whole feet, and square to the corner before when nearly so
        p[0] = snap(p[0], 1); p[1] = snap(p[1], 1);
        const q = t.pts[t.pts.length - 1];
        if (q) { const dx = Math.abs(p[0] - q[0]), dy = Math.abs(p[1] - q[1]); if (dx < dy * 0.2) p[0] = q[0]; else if (dy < dx * 0.2) p[1] = q[1]; }
      }
      t.pts.push(p);
      A.render();
      return;
    }
    // the wall nearest the tap
    let best = -1, bd = 44;
    const n = t.pts.length, sx = x - r.left, sy = y - r.top;
    for (let i = 0; i < n; i++) {
      const a = SC.toScreen(t.pts[i][0], t.pts[i][1], 0), b = SC.toScreen(t.pts[(i + 1) % n][0], t.pts[(i + 1) % n][1], 0);
      const L2 = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 || 1, k = Math.max(0, Math.min(1, ((sx - a[0]) * (b[0] - a[0]) + (sy - a[1]) * (b[1] - a[1])) / L2));
      const dd = Math.hypot(sx - a[0] - k * (b[0] - a[0]), sy - a[1] - k * (b[1] - a[1]));
      if (dd < bd) { bd = dd; best = i; }
    }
    if (best < 0) { toast('Tap on one of the walls.'); return; }
    const a = t.pts[best], b = t.pts[(best + 1) % n], drawn = Math.hypot(b[0] - a[0], b[1] - a[1]);
    keypad({
      kind: 'len', title: 'Length of the front wall', value: t.pic ? null : drawn, min: 3, max: 400,
      sub: t.pic ? 'From the tape. Before the visit: in Google Maps, press and hold on a corner and choose Measure distance.' : 'What the tape says. The drawing is scaled to it.',
      onDone: async (len) => {
        let north = false;
        if (t.pic) north = await confirm({ title: 'Is north at the top of the picture?', text: 'A Google Maps screenshot has north at the top unless the map was turned. Then the picture also tells which way the house faces.', yes: 'Yes, north is at the top', no: 'No, or not sure' });
        buildFromTrace(best, len, north);
      },
    });
  }
  function buildFromTrace(front, len, north) {
    const t = state.trace;
    let pts = t.pts.map((p) => [p[0], p[1]]), fi = front;
    const n = pts.length;
    if (G.area(pts) < 0) { pts.reverse(); fi = (((n - 2 - fi) % n) + n) % n; }
    pts = pts.slice(fi).concat(pts.slice(0, fi));
    const th = Math.atan2(pts[1][1] - pts[0][1], pts[1][0] - pts[0][0]);
    const s = len / (Math.hypot(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]) || 1);
    const c = Math.cos(-th), sn = Math.sin(-th);
    const turn = (p) => [(p[0] * c - p[1] * sn) * s, (p[0] * sn + p[1] * c) * s];
    const q = pts.map(turn);
    // walls nearly square to the front wall are made square (a tap on a picture is never exact)
    const near = (dx, dy) => (Math.abs(dy) < Math.abs(dx) * 0.16 ? 'h' : Math.abs(dx) < Math.abs(dy) * 0.16 ? 'v' : '');
    for (let i = 1; i < n; i++) { const k = near(q[i][0] - q[i - 1][0], q[i][1] - q[i - 1][1]); if (k === 'h') q[i][1] = q[i - 1][1]; else if (k === 'v') q[i][0] = q[i - 1][0]; }
    const kc = near(q[0][0] - q[n - 1][0], q[0][1] - q[n - 1][1]);
    if (kc === 'h') q[n - 1][1] = q[0][1]; else if (kc === 'v') q[n - 1][0] = q[0][0];
    const bb = G.bbox(q);
    const walls = M.wallsFromPoints(q, 0.25);
    if (walls[0]) { walls[0].len = R(len); walls[0].m = false; }
    const pic0 = state.plan.picture ? Object.assign({}, state.plan.picture) : null;
    state.trace = null;
    SC.setBlank(false);
    A.$('vbar').hidden = true;
    A.change((p) => {
      p.roof.mode = 'any';
      p.roof.walls = walls;
      p.roof.gateWall = 0; p.roof.gateAt = null;
      if (pic0 && p.picture) {
        const o = turn([pic0.ox, pic0.oy]);
        Object.assign(p.picture, { ppf: pic0.ppf / s, rot: ((pic0.rot || 0) - (th * 180) / Math.PI), ox: R(o[0] - bb[0]), oy: R(o[1] - bb[1]), set: true, north: !!north });
        // north at the top of the picture: the way the front wall looks out is the house's direction
        if (north) { p.roof.aFaces = Math.round(((((th * 180) / Math.PI - (pic0.rot || 0)) % 360) + 360) % 360); p.roof.facesFrom = 'picture'; }
      }
      p.layout = { mode: 'auto', selected: [], sig: '', shift: {} };
    });
    if (state.plan.picture) SC.movePicture(state.plan.picture);
    SC.resetView();
    const err = state.res && state.res.scene.shape && state.res.scene.shape.error;
    toast(err ? 'That outline does not close. Undo and draw it again.' : 'Roof drawn. Tap a wall number to type what the tape says.', 5000);
  }
})(typeof globalThis !== 'undefined' ? globalThis : this);
