/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Fingers on the 3D view. A tap picks a block or a table; a drag that starts on the picked one
   moves it; a finger held still on any block for a moment lifts it and moves it without picking
   first; every other finger moves the camera. While a thing moves only the picture moves, so it
   stays under the finger; the numbers are worked out when it is let go. It clicks to walls, to the
   edges of other blocks and to the wall gap, on a grid that follows the zoom. Dots stretch a
   block, the arrow raises it, the round knob turns it. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, CAM = RP.cam, PL = RP.plan, G = RP.geo, SO = RP.solar, U = RP.units;
  const { h, icon, toast } = RP.ui;
  const E = (RP.edit = {});
  let view, layer;
  const fingers = new Map();
  let drag = null, lpTimer = 0, lastTap = null, corner = null;
  const SLOP = 9, LONG = 360;
  const rel = (e) => { const r = view.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top]; };
  const buzz = (ms) => { try { if (root.RoofNative && RoofNative.vibrate) RoofNative.vibrate(ms || 12); else if (navigator.vibrate) navigator.vibrate(ms || 12); } catch (e) { /* no motor */ } };
  E.buzz = buzz;
  E.dragging = () => !!drag;
  E._drag = () => drag && { type: drag.type, dx: drag.dx, dy: drag.dy, parent: drag.parent, on: drag.on, tag: drag.tag, gz: drag.gz, ok: drag.fit && drag.fit.ok };
  E.corner = () => corner;

  E.init = function (el) {
    view = el;
    layer = document.getElementById('overlay');
    el.addEventListener('pointerdown', down, { passive: false });
    el.addEventListener('pointermove', move, { passive: false });
    el.addEventListener('pointerup', up);
    el.addEventListener('pointercancel', cancel);
    el.addEventListener('wheel', (e) => { e.preventDefault(); const p = rel(e); CAM.wheel(p[0], p[1], e.deltaY); }, { passive: false });
    el.addEventListener('contextmenu', (e) => e.preventDefault());
    SC.onDraw(place);
  };

  /* ---------- fingers on the view ---------- */
  function down(e) {
    if (e.target.closest && e.target.closest('button, .hd, .wl')) return;
    e.preventDefault();
    try { view.setPointerCapture(e.pointerId); } catch (x) { /* old WebView */ }
    const p = rel(e);
    const f = { id: e.pointerId, x0: p[0], y0: p[1], x: p[0], y: p[1], t0: performance.now(), role: 'pending', mouse: e.pointerType === 'mouse' };
    fingers.set(e.pointerId, f);
    if (f.mouse && (e.button === 2 || e.button === 1)) { f.role = 'orbit'; CAM.mouseOrbit(p[0], p[1], 0, 0, true); return; }
    if (fingers.size > 1) {
      if (drag) abortDrag();
      clearTimeout(lpTimer);
      for (const g of fingers.values()) if (g.role !== 'cam') { g.role = 'cam'; CAM.down(g.id, g.x, g.y); }
      return;
    }
    if (A.state.mode === 'trace') { f.role = 'trace'; return; }
    const hit = SC.pick(p[0], p[1]);
    f.hit = hit;
    const sel = A.state.sel;
    f.onSel = !!(hit && sel && hit.kind === sel.kind && hit.id === sel.id);
    if (hit && (hit.kind === 'block' || hit.kind === 'table') && !f.onSel && A.state.mode !== 'panels' && A.state.mode !== 'shape') {
      lpTimer = setTimeout(() => {
        if (f.role !== 'pending' || fingers.size !== 1) return;
        buzz(22);
        A.select({ kind: hit.kind, id: hit.id });
        startMove(f, hit);
      }, LONG);
    }
  }
  function move(e) {
    const f = fingers.get(e.pointerId);
    if (!f) return;
    e.preventDefault();
    const p = rel(e);
    const mx = e.movementX, my = e.movementY;
    f.x = p[0]; f.y = p[1];
    if (f.role === 'orbit') { CAM.mouseOrbit(p[0], p[1], mx, my); return; }
    if (f.role === 'cam') { CAM.move(f.id, p[0], p[1]); return; }
    if (f.role === 'drag') { dragMove(f); return; }
    if ((f.role === 'pending' || f.role === 'trace') && Math.hypot(p[0] - f.x0, p[1] - f.y0) > SLOP) {
      clearTimeout(lpTimer);
      if (f.role === 'pending' && f.onSel && f.hit && (f.hit.kind === 'block' || f.hit.kind === 'table') && A.state.mode !== 'panels') { startMove(f, f.hit); dragMove(f); }
      else { f.role = 'cam'; CAM.down(f.id, f.x0, f.y0); CAM.move(f.id, p[0], p[1]); }
    }
  }
  function up(e) {
    const f = fingers.get(e.pointerId);
    if (!f) return;
    fingers.delete(e.pointerId);
    clearTimeout(lpTimer);
    if (f.role === 'cam') { CAM.up(f.id); return; }
    if (f.role === 'orbit') { CAM.cancel(); return; }
    if (f.role === 'drag') { endDrag(); return; }
    if (f.role === 'trace') { RP.picture.traceTap(f.x, f.y); return; }
    if (f.role === 'pending') tap(f);
  }
  function cancel(e) {
    const f = fingers.get(e.pointerId);
    fingers.delete(e.pointerId);
    clearTimeout(lpTimer);
    if (!f) return;
    if (f.role === 'cam') CAM.up(f.id);
    if (f.role === 'drag') abortDrag();
  }
  function tap(f) {
    const now = performance.now();
    if (lastTap && now - lastTap.t < 330 && Math.hypot(f.x - lastTap.x, f.y - lastTap.y) < 32) { lastTap = null; CAM.closer(f.x, f.y); return; }
    lastTap = { t: now, x: f.x, y: f.y };
    const hit = f.hit, st = A.state;
    if (st.mode === 'panels' && st.sel && st.sel.kind === 'table') {
      if (hit && hit.kind === 'table' && hit.id === st.sel.id && hit.panel != null) { togglePanel(hit.id, hit.panel); return; }
      return;
    }
    if (st.mode === 'draw') { RP.draw.tap(f); return; }
    if (st.mode === 'shape') return;
    if (!hit || hit.kind === 'ground' || hit.kind === 'picture') { A.select(null); return; }
    A.select({ kind: hit.kind, id: hit.id });
  }
  function togglePanel(tid, i) {
    A.change((p) => {
      const t = p.tables.find((x) => x.id === tid);
      if (!t) return;
      const s = new Set(t.skip || []);
      if (s.has(i)) s.delete(i); else s.add(i);
      const tg = A.state.res.tables.find((x) => x.id === tid);
      if (s.size >= (tg ? tg.rows * tg.cols : t.rows * t.cols)) return;
      t.skip = [...s].sort((a, b) => a - b);
      if (t.ours !== false) p.solar.mode = 'hand';
    }, { keepPanels: true });
    buzz(10);
  }

  /* ---------- snapping ---------- */
  const edgesOf = (poly) => poly.map((_, i) => G.edge(poly, i));
  /* how far to shift an outline so its edges meet the target edges that are close and parallel:
     up to two directions (into a corner). Returns [dx, dy, snapped] */
  function snap(poly, targets, thr) {
    const cands = [];
    for (const e of edgesOf(poly)) for (const t of targets) {
      if (Math.abs(e.d[0] * t.d[1] - e.d[1] * t.d[0]) > 0.04) continue;
      const dist = (t.a[0] - e.a[0]) * e.n[0] + (t.a[1] - e.a[1]) * e.n[1];
      if (Math.abs(dist) > thr) continue;
      const s0 = (t.a[0] - e.a[0]) * e.d[0] + (t.a[1] - e.a[1]) * e.d[1], s1 = (t.b[0] - e.a[0]) * e.d[0] + (t.b[1] - e.a[1]) * e.d[1];
      if (Math.max(s0, s1) < -1500 || Math.min(s0, s1) > e.len + 1500) continue;
      cands.push({ n: e.n, d: dist });
    }
    if (!cands.length) return [0, 0, 0];
    cands.sort((a, b) => Math.abs(a.d) - Math.abs(b.d));
    const a = cands[0];
    let x = a.n[0] * a.d, y = a.n[1] * a.d;
    const b = cands.find((c) => Math.abs(c.n[0] * a.n[0] + c.n[1] * a.n[1]) < 0.3);
    if (b) {
      // along the first edge, so the first snap stays
      const m = [-a.n[1], a.n[0]], k = m[0] * b.n[0] + m[1] * b.n[1];
      const left = b.d - (x * b.n[0] + y * b.n[1]);
      if (Math.abs(k) > 0.2) { x += (m[0] * left) / k; y += (m[1] * left) / k; return [x, y, 2]; }
    }
    return [x, y, 1];
  }
  // a finer grid when zoomed in; never coarser than 100 mm, so a thing goes where the finger takes it
  const gridStep = (k) => [5, 10, 25, 50, 100].find((s) => s * k >= 4) || 100;
  function gridShift(ref, axis, step) {
    const n = [-axis[1], axis[0]];
    const s = ref[0] * axis[0] + ref[1] * axis[1], t = ref[0] * n[0] + ref[1] * n[1];
    const ds = Math.round(s / step) * step - s, dt = Math.round(t / step) * step - t;
    return [axis[0] * ds + n[0] * dt, axis[1] * ds + n[1] * dt];
  }
  /* the edges a block may snap to: the inside face of what it stands on, the blocks beside it;
     a building on the ground: our house and the other buildings */
  function targetsFor(W, P, w, skip) {
    const out = [];
    if (P) { for (const e of edgesOf(P.inner)) out.push(e); if (P.par) for (const e of edgesOf(P.poly)) out.push(e); }
    for (const b of W.list) {
      if (skip.includes(b.id) || b.parent !== (P ? P.id : null) || b.round) continue;
      for (const e of edgesOf(b.poly)) out.push(e);
    }
    return out;
  }
  /* what a block lands on when its middle is at c: the highest bigger block under it */
  function landOn(W, w, c, skip) {
    const k = w.k;
    if (!w.parent && (k.group === 'around' || w.kind === 'house' || w.kind === 'neighbour')) return null;
    let best = null;
    for (const b of W.list) {
      if (skip.includes(b.id) || (b.shape !== 'prism' && b.shape !== 'sheet') || b.k.item && b.kind !== 'heater' && b.shape !== 'sheet') continue;
      if (b.id !== w.parent && b.area < w.area * 1.05) continue;
      if (!G.inPoly(b.poly, c[0], c[1])) continue;
      if (!best || b.top > best.top) best = b;
    }
    return best ? best.id : null;
  }

  /* ---------- moving a block or a table ---------- */
  function startMove(f, hit) {
    f.role = 'drag';
    const st = A.state, plan = st.plan, res = st.res;
    if (hit.kind === 'block') {
      const w = res.W.by.get(hit.id);
      if (!w) { f.role = 'cam'; return; }
      const ids = [w.id].concat(PL.descendants(plan, w.id));
      const keys = ids.map((id) => 'b:' + id).concat(plan.tables.filter((t) => ids.includes(t.on)).map((t) => 't:' + t.id));
      const at = hit.p ? hit.p : [w.c[0], w.c[1], w.top];
      drag = { type: 'block', w, ids, keys, z: w.base, gz: at[2], grab: [at[0], at[1]], off: [at[0] - w.c[0], at[1] - w.c[1]], dx: 0, dy: 0, parent: w.parent, rooted: !w.parent && (w.k.group === 'around' || w.kind === 'house' || w.kind === 'neighbour') };
    } else {
      const g = res.tables.find((x) => x.id === hit.id);
      if (!g) { f.role = 'cam'; return; }
      const list = st.moveAll && g.ours ? res.tables.filter((x) => x.ours) : [g];
      const z = hit.p ? hit.p[2] : g.base;
      drag = { type: 'table', g, list, keys: list.map((x) => 't:' + x.id), z, grab: SC.planeAt(f.x0, f.y0, z), dx: 0, dy: 0, on: g.on, fit: g.fit };
    }
    if (!drag.grab) { drag = null; f.role = 'cam'; CAM.down(f.id, f.x0, f.y0); return; }
    buzz(8);
    place();
  }
  function dragMove(f) {
    if (!drag) return;
    const st = A.state, W = st.res.W;
    if (drag.type === 'block' || drag.type === 'table') {
      let q = null, on = drag.parent;
      if (drag.type === 'block') {
        // what it stands on: the top the finger points at (an opening or a keep free area stays
        // in its roof; a building stays on the ground)
        const w = drag.w;
        if (!drag.rooted && w.shape !== 'hole' && w.shape !== 'zone') {
          const holds = (B) => B && (B.shape === 'prism' || B.shape === 'sheet') && !(B.k.item && B.shape !== 'sheet' && B.kind !== 'heater') && (B.id === w.parent || B.area >= w.area * 1.05) && !drag.ids.includes(B.id);
          const cur = on ? W.by.get(on).top : 0;
          // up onto something taller: by pointing at its top
          const hit = SC.pick(f.x, f.y, { skip: (u) => u.kind === 'table' || drag.ids.includes(u.id) });
          let up = null;
          if (hit && hit.kind === 'block' && hit.up && hit.p[2] > cur + 100) { let B = W.by.get(hit.id); while (B && !holds(B)) B = B.parent ? W.by.get(B.parent) : null; if (B && B.top > cur + 100) up = B; }
          if (up) on = up.id;
          else {
            // along or down: what is under the block where the finger has taken it at this height
            const q0 = SC.planeAt(f.x, f.y, cur + (drag.gz - w.base));
            if (q0) {
              const c0 = [q0[0] - drag.off[0], q0[1] - drag.off[1]];
              let best = null;
              for (const B of W.list) if (holds(B) && B.top <= cur + 300 && G.inPoly(B.poly, c0[0], c0[1]) && (!best || B.top > best.top)) best = B;
              on = best ? best.id : null;
            }
          }
        }
        // the finger keeps hold of the same point of the block, at the height it would have there
        const base = on ? W.by.get(on).top : 0;
        q = SC.planeAt(f.x, f.y, base + (drag.gz - w.base));
        if (!q) return;
      } else { q = SC.planeAt(f.x, f.y, drag.z); if (!q) return; }
      let dx = drag.type === 'block' ? q[0] - drag.off[0] - drag.w.c[0] : q[0] - drag.grab[0], dy = drag.type === 'block' ? q[1] - drag.off[1] - drag.w.c[1] : q[1] - drag.grab[1];
      const k = SC.pxPerMm(q[0], q[1], drag.type === 'block' ? (on ? W.by.get(on).top : 0) : drag.z), thr = Math.min(600, 10 / Math.max(1e-4, k));
      if (drag.type === 'block') {
        const w = drag.w;
        const c = [w.c[0] + dx, w.c[1] + dy];
        const P = on ? W.by.get(on) : null;
        const moved = w.poly.map((v) => [v[0] + dx, v[1] + dy]);
        let s = snap(moved, targetsFor(W, P, w, drag.ids).concat(!P && W.house && W.house.id !== w.id ? edgesOf(W.house.poly) : []), thr);
        dx += s[0]; dy += s[1];
        if (!s[2]) {
          const axis = P ? G.edge(P.inner, 0).d : [1, 0];
          const gsh = gridShift([w.poly[0][0] + dx, w.poly[0][1] + dy], axis, gridStep(k));
          dx += gsh[0]; dy += gsh[1];
        }
        if (on !== drag.parent) buzz(15);
        else if (s[2] && !drag.snapped) buzz(6);
        drag.snapped = !!s[2];
        drag.dx = dx; drag.dy = dy; drag.parent = on;
        const base = P ? P.top : 0;
        SC.shift(drag.keys, dx, dy, base + (w.b.lift || 0) - w.z0);
        const pts = w.poly.map((v) => [v[0] + dx, v[1] + dy]);
        const ref = P ? P.inner : W.house && W.house.id !== w.id ? W.house.poly : null;
        const ds = ref ? PL.distsFrom(pts, ref, !!P) : [];
        drag.tag = [(P ? 'On the ' + P.label.toLowerCase() : 'On the ground')].concat(ds.map((d) => U.mm(Math.max(0, d.d)) + (P ? ' from wall ' : ' gap to wall ') + (d.i + 1)));
        drag.at = [c[0] + s[0], c[1] + s[1], base + w.h];
      } else {
        const g = drag.g;
        // over another of our roofs the table goes onto it
        let on = drag.on;
        const hit = SC.pick(f.x, f.y, { skip: (u) => u.kind === 'table' || (u.kind === 'block' && !(W.by.get(u.id) || {}).own) });
        if (g.ours && hit && hit.kind === 'block' && hit.up) {
          const b = W.by.get(hit.id);
          if (b && b.shape === 'prism' && !b.k.item && b.id !== on && G.inPoly(b.inner, hit.p[0], hit.p[1])) { on = b.id; buzz(15); }
        }
        const surf = W.by.get(on);
        const gapW = st.plan.solar.wallGap != null ? st.plan.solar.wallGap : A.S.wallGap;
        const usable = surf ? G.inset(surf.inner, gapW) : null;
        const others = st.res.tables.filter((x) => x.ours && !drag.list.includes(x) && x.on === on);
        const tg = (usable ? edgesOf(usable) : []).concat(...others.map((o) => edgesOf(G.inset(o.foot, -100) || o.foot)));
        const moved = g.foot.map((v) => [v[0] + dx, v[1] + dy]);
        // a kit table: its civil blocks catch the inside of the walls first, then its glass the wall
        // gap line and the outside of the house
        let s = g.blockFoot && surf ? snap(g.blockFoot.map((v) => [v[0] + dx, v[1] + dy]), edgesOf(surf.inner), thr) : [0, 0, false];
        if (!s[2]) s = snap(moved, g.kg && surf ? tg.concat(edgesOf(surf.poly)) : tg, thr);
        dx += s[0]; dy += s[1];
        if (!s[2]) { const gsh = gridShift([g.t.cx + dx, g.t.cy + dy], g.u, gridStep(k)); dx += gsh[0]; dy += gsh[1]; }
        if (s[2] && !drag.snapped) buzz(6);
        drag.snapped = !!s[2];
        drag.dx = dx; drag.dy = dy; drag.on = on;
        // is it fit where it is now
        const marks = [];
        let fit = null, first = null;
        for (const x of drag.list) {
          const t2 = Object.assign({}, x.t, { cx: x.t.cx + dx, cy: x.t.cy + dy, on: x === g ? on : x.t.on });
          const g2 = SO.shape(st.plan, t2, W);
          const f2 = x.ours ? SO.fits(st.plan, g2, W, A.S, st.res.tables.filter((o) => o.ours && !drag.list.includes(o))) : { ok: true, dz: 0 };
          g2.fit = f2;
          if (!fit || (fit.ok && !f2.ok)) fit = f2;
          if (x === g) first = { g2, f2 };
          marks.push({ poly: g2.foot, z: g2.base, color: !f2.ok ? 'bad' : f2.out && f2.out.length ? 'warn' : 'ok', fill: true });
        }
        drag.fit = fit;
        SC.mark(marks);
        const g2 = first.g2;
        SC.shift(drag.keys, dx, dy, g2.base - g.base + ((first.f2.dz || 0) - (g.dz || 0)));
        const ds = g2.surf ? PL.distsFrom(g2.blockFoot || g2.foot, g2.surf.inner, true) : [];
        drag.tag = fit.ok ? [g2.kg ? SO.fitText(g2) : 'Fits'].concat(ds.map((d) => (g2.kg ? 'Blocks ' : '') + U.mm(d.d) + ' from wall ' + (d.i + 1))) : [fit.why];
        drag.bad = !fit.ok;
        drag.at = [g.t.cx + dx, g.t.cy + dy, g2.base + g2.back0 + (first.f2.dz || 0)];
      }
      place();
      return;
    }
  }
  function endDrag() {
    const d = drag;
    drag = null;
    if (!d) return;
    SC.unshift();
    const st = A.state;
    if (d.type === 'block') {
      if (Math.abs(d.dx) < 1 && Math.abs(d.dy) < 1 && d.parent === d.w.parent) { A.redraw(); return; }
      A.change((p) => {
        PL.moveBy(p, d.ids, d.dx, d.dy);
        const b = p.blocks.find((x) => x.id === d.w.id);
        if (d.parent !== d.w.parent) b.on = d.parent;
        if (b.m) delete b.m.pos;
      });
      return;
    }
    if (d.type === 'table') {
      if (Math.abs(d.dx) < 1 && Math.abs(d.dy) < 1 && d.on === d.g.on) { A.rebuild(); A.redraw(); return; }
      // a table that fitted stays where it was when dropped where it does not fit
      if (!d.fit.ok && d.g.fit.ok) { toast(d.fit.why + '. It stays where it was.'); A.rebuild(); A.redraw(); return; }
      A.change((p) => {
        for (const x of d.list) {
          const t = p.tables.find((y) => y.id === x.id);
          t.cx = Math.round(t.cx + d.dx); t.cy = Math.round(t.cy + d.dy);
          if (x === d.g) t.on = d.on;
        }
        if (d.g.ours) p.solar.mode = 'hand';
      }, { keepPanels: true });
      return;
    }
    if (d.type === 'stretch' || d.type === 'corner' || d.type === 'raise' || d.type === 'turn' || d.type === 'tturn') d.commit();
  }
  function abortDrag() {
    drag = null;
    SC.unshift();
    A.rebuild();
    A.redraw();
  }

  /* ---------- the handles on the picked block or table ---------- */
  let nodes = [];
  function clear() { for (const n of nodes) n.remove(); nodes = []; }
  const scr = (x, y, z) => SC.toScreen(x, y, z);
  function handle(cls, xy, html, onDown) {
    const n = h('div', { class: 'hd ' + cls, html: html || '<i></i>', style: { left: xy[0] + 'px', top: xy[1] + 'px' } });
    n.addEventListener('pointerdown', (e) => {
      e.preventDefault(); e.stopPropagation();
      try { n.setPointerCapture(e.pointerId); } catch (x) { /* old WebView */ }
      const r = view.getBoundingClientRect();
      const start = [e.clientX - r.left, e.clientY - r.top];
      let moved = false;
      const ctl = onDown(start) || {};
      const mv = (ev) => {
        const p = [ev.clientX - r.left, ev.clientY - r.top];
        if (!moved && Math.hypot(p[0] - start[0], p[1] - start[1]) < 4) return;
        moved = true;
        if (ctl.move) ctl.move(p);
      };
      const end = () => {
        n.removeEventListener('pointermove', mv); n.removeEventListener('pointerup', end); n.removeEventListener('pointercancel', end);
        if (!moved) { drag = null; SC.unshift(); if (ctl.tap) ctl.tap(); else A.redraw(); return; }
        endDrag();
      };
      n.addEventListener('pointermove', mv); n.addEventListener('pointerup', end); n.addEventListener('pointercancel', end);
    });
    layer.appendChild(n);
    nodes.push(n);
    return n;
  }
  function label(xy, text, cls, onTap) {
    const n = h('div', { class: 'wl ' + (cls || ''), style: { left: xy[0] + 'px', top: xy[1] + 'px' } });
    n.innerHTML = text;
    if (onTap) n.addEventListener('click', (e) => { e.stopPropagation(); onTap(); });
    else n.style.pointerEvents = 'none';
    layer.appendChild(n);
    nodes.push(n);
    return n;
  }
  function tagAt(xy, lines, bad) {
    const n = h('div', { class: 'tagf' + (bad ? ' bad' : ''), style: { left: xy[0] + 'px', top: xy[1] - 18 + 'px' } });
    for (const l of lines) n.appendChild(h('div', { text: l }));
    layer.appendChild(n);
    nodes.push(n);
  }
  /* the top outline of a block: where things on it stand, or its kerb */
  const topZ = (w) => (w.shape === 'zone' ? w.base : w.shape === 'hole' ? w.base + w.h : w.z1);

  let tagNode = null;
  function showTag() {
    if (!tagNode) { tagNode = h('div', { class: 'tagf' }); layer.appendChild(tagNode); }
    const s = drag && drag.at && drag.tag ? scr(drag.at[0], drag.at[1], drag.at[2]) : null;
    tagNode.hidden = !s;
    if (!s) return;
    tagNode.className = 'tagf' + (drag.bad ? ' bad' : '');
    tagNode.style.left = s[0] + 'px'; tagNode.style.top = s[1] - 18 + 'px';
    tagNode.innerHTML = '';
    for (const l of drag.tag) tagNode.appendChild(h('div', { text: l }));
  }
  function place() {
    const st = A.state;
    if (layer) showTag();
    // the handle under a finger stays where it is until the finger lifts
    if (drag && drag.handle) return;
    clear();
    if (!view || st.screen !== 'edit' || !st.res) return;
    if (drag) return;
    if (st.mode === 'trace') { RP.picture.placeMarks(layer, nodes); return; }
    if (st.mode === 'draw') { RP.draw.labels(label, scr); return; }
    const sel = st.sel;
    if (!sel) return;
    if (sel.kind === 'block') blockHandles(A.block(sel.id));
    else tableHandles(A.table(sel.id));
  }
  E.refresh = function () {
    const st = A.state;
    const marks = [];
    if (st.mode === 'draw' && RP.draw.on()) { if (!drag) SC.mark(RP.draw.marks()); place(); return; }
    if (st.res && st.sel) {
      if (st.sel.kind === 'block') { const w = A.block(st.sel.id); if (w) marks.push({ poly: w.round ? G.circle(w.c[0], w.c[1], (w.b.d || 1000) / 2, 28) : w.poly, z: topZ(w), w: 80 }); }
      else { const g = A.table(st.sel.id); if (g) marks.push({ poly: g.foot, z: g.base, color: !g.fit.ok ? 'bad' : g.fit.out && g.fit.out.length ? 'warn' : 'ok', fill: true }); }
    }
    if (!drag) SC.mark(marks);
    place();
  };

  function blockHandles(w) {
    if (!w) return;
    const st = A.state, z = topZ(w);
    const shapeMode = st.mode === 'shape' && w.b.pts;
    const poly = w.round ? null : w.poly;
    const cs = scr(w.c[0], w.c[1], z);
    if (!cs) return;
    // how big the block is on the screen: handles go outside it, so a finger on it moves it
    let R = 0;
    for (const v of (poly || G.circle(w.c[0], w.c[1], (w.b.d || 1000) / 2, 8))) { const s2 = scr(v[0], v[1], z); if (s2) R = Math.max(R, Math.hypot(s2[0] - cs[0], s2[1] - cs[1])); }
    const out = (xy, d) => { const v = [xy[0] - cs[0], xy[1] - cs[1]], l = Math.hypot(v[0], v[1]) || 1; const k = Math.max(l + d, R + 26); return [cs[0] + (v[0] / l) * k, cs[1] + (v[1] / l) * k]; };
    if (shapeMode) {
      // corners to drag, a + on each wall to add a corner, each wall's length to type
      poly.forEach((v, i) => {
        const s = scr(v[0], v[1], z);
        if (!s) return;
        const n = handle('corner' + (corner === i ? ' on' : ''), s, '<i></i>', (start) => cornerDrag(w, i, start));
        n.dataset.i = i;
      });
      poly.forEach((v, i) => {
        const e = G.edge(poly, i), m = [(e.a[0] + e.b[0]) / 2, (e.a[1] + e.b[1]) / 2];
        const s = scr(m[0], m[1], z);
        if (!s) return;
        handle('plus', s, icon('plus', 16, 3), () => ({ tap: () => addCorner(w, i) }));
        const lab = out(s, 30);
        const measured = w.b.m && w.b.m['e' + i];
        label(lab, '<small>' + (i + 1) + '</small>' + U.mm(e.len), measured ? 'm' : '', () => typeEdge(w, i));
      });
      return;
    }
    // stretch dots on the walls (round: one dot for the size)
    if (w.round) {
      const r = (w.b.d || 1000) / 2, s = scr(w.c[0] + r, w.c[1], z);
      if (s) handle('', out(s, 16), null, (start) => stretchDrag(w, -1, start));
    } else if (w.shape !== 'tree') {
      poly.forEach((v, i) => {
        const e = G.edge(poly, i);
        if (e.len < 50) return;
        const m = [(e.a[0] + e.b[0]) / 2, (e.a[1] + e.b[1]) / 2];
        const s = scr(m[0], m[1], z);
        if (s) handle('', out(s, 22), null, (start) => stretchDrag(w, i, start));
      });
    }
    // raise
    if (w.shape !== 'zone' && w.shape !== 'hole') {
      handle('up', [cs[0], cs[1] - Math.max(64, R + 40)], icon('height', 18, 2.6), (start) => raiseDrag(w, start));
    }
    // turn: off the corner that is furthest up and right on the screen
    if (!w.round || w.shape === 'tree') {
      let best = null;
      for (const v of w.poly) { const s = scr(v[0], v[1], z); if (s && (!best || s[0] - s[1] > best[0] - best[1])) best = s; }
      if (best && !w.round) handle('turn', out(best, 38), icon('rotate', 18, 2.4), (start) => turnDrag(w, start));
    }
  }

  function tableHandles(g) {
    if (!g) return;
    const top = g.base + (g.back0 || 0) + (g.dz || 0);
    let best = null;
    for (const v of g.foot) { const s = scr(v[0], v[1], top); if (s && (!best || s[0] - s[1] > best[0] - best[1])) best = s; }
    const cs = scr(g.t.cx, g.t.cy, top);
    if (best && cs) {
      const v = [best[0] - cs[0], best[1] - cs[1]], l = Math.hypot(v[0], v[1]) || 1;
      handle('turn', [best[0] + (v[0] / l) * 34, best[1] + (v[1] / l) * 34], icon('rotate', 18, 2.4), (start) => tableTurn(g, start));
    }
    if (!g.fit.ok && cs) tagAt([cs[0], cs[1] - 30], [g.fit.why], true);
  }

  /* ---------- handle drags ---------- */
  function siblingsTargets(w) {
    const W = A.state.res.W, P = w.parent ? W.by.get(w.parent) : null;
    return targetsFor(W, P, w, [w.id].concat(PL.descendants(A.state.plan, w.id)));
  }
  /* a temporary block for drawing while a finger changes it */
  function liveBlock(w, change) {
    const p = PL.clone(A.state.plan);
    const b = p.blocks.find((x) => x.id === w.id);
    change(b, p);
    const W = PL.world(p, A.S);
    return { W, w2: W.by.get(w.id), b };
  }
  function stretchDrag(w, i, start) {
    const z = topZ(w);
    const g0 = SC.planeAt(start[0], start[1], z);
    if (!g0) return {};
    const e = i >= 0 ? G.edge(w.poly, i) : null;
    const tg = siblingsTargets(w);
    let last = null;
    drag = { type: 'stretch', handle: true, at: null, tag: null, commit: () => {
      if (!last) { A.rebuild(); A.redraw(); return; }
      A.change((p) => {
        const b = p.blocks.find((x) => x.id === w.id);
        if (i < 0) { b.d = last.d; if (b.m) delete b.m.d; }
        else {
          b.pts = last.pts;
          if (b.m) { const n = b.pts.length; delete b.m['e' + ((i + n - 1) % n)]; delete b.m['e' + ((i + 1) % n)]; }
        }
      });
    } };
    return { move: (p) => {
      const q = SC.planeAt(p[0], p[1], z);
      if (!q) return;
      const k = SC.pxPerMm(q[0], q[1], z), thr = Math.min(600, 10 / Math.max(1e-4, k)), step = gridStep(k);
      if (i < 0) {
        const r = Math.hypot(q[0] - w.c[0], q[1] - w.c[1]);
        const d = Math.max(100, Math.round((2 * r) / step) * step);
        const L = liveBlock(w, (b) => { b.d = d; });
        SC.rebuildBlock(L.w2);
        last = { d };
        drag.at = [w.c[0], w.c[1], z]; drag.tag = ['Size ' + U.mm(d)];
        place();
        return;
      }
      let d = (q[0] - g0[0]) * e.n[0] + (q[1] - g0[1]) * e.n[1];
      // the moved wall clicks onto a parallel wall near it
      const mv = [[e.a[0] + e.n[0] * d, e.a[1] + e.n[1] * d], [e.b[0] + e.n[0] * d, e.b[1] + e.n[1] * d]];
      let snapped = false;
      for (const t of tg) {
        if (Math.abs(e.d[0] * t.d[1] - e.d[1] * t.d[0]) > 0.04) continue;
        const dist = (t.a[0] - mv[0][0]) * e.n[0] + (t.a[1] - mv[0][1]) * e.n[1];
        if (Math.abs(dist) < thr) { d += dist; snapped = true; break; }
      }
      if (!snapped) d = Math.round(d / step) * step;
      const pts = PL.stretchPts(w.b.pts, i, d);
      // never thinner than 100 mm or turned inside out
      if (Math.abs(G.area(pts)) < 1e4 || G.selfCrosses(pts) || G.area(G.ccw(w.b.pts)) * G.area(PL.stretchPts(w.b.pts, i, d)) < 0) return;
      const ne = G.edge(G.ccw(pts), (i + 1) % pts.length);
      const L = liveBlock(w, (b) => { b.pts = pts; });
      SC.rebuildBlock(L.w2);
      last = { pts };
      const m = [(e.a[0] + e.b[0]) / 2 + e.n[0] * d, (e.a[1] + e.b[1]) / 2 + e.n[1] * d];
      drag.at = [m[0], m[1], z];
      drag.tag = [(d >= 0 ? '+' : '') + U.mm(d) + ' · ' + U.mm(ne.len) + ' across'];
      if (snapped) buzz(5);
      place();
    } };
  }
  function raiseDrag(w, start) {
    const z = topZ(w);
    const a = scr(w.c[0], w.c[1], z), b = scr(w.c[0], w.c[1], z + 1000);
    if (!a || !b) return {};
    const up = [b[0] - a[0], b[1] - a[1]], per = Math.hypot(up[0], up[1]) / 1000;
    if (per < 1e-4) return {};
    const u = [up[0] / (per * 1000), up[1] / (per * 1000)];
    const ids = PL.descendants(A.state.plan, w.id);
    const keys = ids.map((id) => 'b:' + id).concat(A.state.plan.tables.filter((t) => ids.includes(t.on) || t.on === w.id).map((t) => 't:' + t.id));
    const fh = PL.floorHOf(w.b, A.S);
    let last = null;
    drag = { type: 'raise', handle: true, commit: () => {
      if (!last) { A.rebuild(); A.redraw(); return; }
      A.change((p) => {
        const bb = p.blocks.find((x) => x.id === w.id);
        if (last.floors) { bb.floors = last.floors; delete bb.h; } else { delete bb.floors; bb.h = last.h; }
        if (bb.m) delete bb.m.h;
        if (!w.own) bb.how = 'finger';
      });
    } };
    return { move: (p) => {
      const dpx = (p[0] - start[0]) * u[0] + (p[1] - start[1]) * u[1];
      let hh = w.h + dpx / per;
      const step = gridStep(per);
      hh = Math.max(50, Math.round(hh / step) * step);
      let floors = null;
      if (w.k.floors) { const n = Math.round(hh / fh); if (n >= 1 && Math.abs(hh - n * fh) < Math.max(150, 18 / per)) { hh = n * fh; floors = n; } }
      const L = liveBlock(w, (bb) => { if (floors) { bb.floors = floors; delete bb.h; } else { delete bb.floors; bb.h = hh; } });
      SC.rebuildBlock(L.w2);
      SC.shift(keys, 0, 0, hh - w.h);
      if (!last || last.floors !== floors) buzz(floors ? 12 : 0);
      last = { h: hh, floors };
      drag.at = [w.c[0], w.c[1], w.z0 + hh];
      drag.tag = [U.mm(hh) + ' high' + (floors ? ' · ' + (floors === 1 ? 'G' : 'G+' + (floors - 1)) : '')];
      place();
    } };
  }
  /* angles a block or a table may click to: the walls of what it stands on, square to them, south */
  function angleSnaps(P, extra) {
    const out = [0, 90, 180, 270];
    if (P) for (const e of edgesOf(P.inner || P.poly)) { const a = G.angDeg(e.d); for (let k = 0; k < 4; k++) out.push(a + 90 * k); }
    return out.concat(extra || []);
  }
  function turnDrag(w, start) {
    const z = topZ(w), c = w.c;
    const g0 = SC.planeAt(start[0], start[1], z);
    if (!g0) return {};
    const ids = [w.id].concat(PL.descendants(A.state.plan, w.id));
    const keys = ids.map((id) => 'b:' + id).concat(A.state.plan.tables.filter((t) => ids.includes(t.on)).map((t) => 't:' + t.id));
    const a0 = Math.atan2(g0[1] - c[1], g0[0] - c[0]);
    const P = w.parent ? A.block(w.parent) : A.state.res.W.house && A.state.res.W.house.id !== w.id ? A.state.res.W.house : null;
    const base = G.angDeg(G.edge(w.poly, 0).d);
    const snaps = angleSnaps(P);
    let last = 0;
    drag = { type: 'turn', handle: true, commit: () => {
      if (!last) { A.rebuild(); A.redraw(); return; }
      A.change((p) => PL.turnBy(p, ids, c, (last * Math.PI) / 180));
    } };
    return { move: (p) => {
      const q = SC.planeAt(p[0], p[1], z);
      if (!q) return;
      let d = ((Math.atan2(q[1] - c[1], q[0] - c[0]) - a0) * 180) / Math.PI;
      d = G.norm180(d);
      let snapped = false;
      for (const s of snaps) { const want = G.norm180(s - base); if (Math.abs(G.norm180(d - want)) < 4) { d = want; snapped = true; break; } }
      if (!snapped) d = Math.round(d);
      if (snapped && d !== last) buzz(6);
      last = d;
      SC.shift(keys, 0, 0, 0, (d * Math.PI) / 180, c);
      drag.at = [c[0], c[1], z]; drag.tag = ['Turned ' + (d > 0 ? '+' : '') + Math.round(d) + '°' + (snapped ? ', square to a wall' : '')];
      place();
    } };
  }
  function tableTurn(g, start) {
    const z = g.base + (g.back0 || 0), c = [g.t.cx, g.t.cy];
    const g0 = SC.planeAt(start[0], start[1], z);
    if (!g0) return {};
    const st = A.state, W = st.res.W;
    const a0 = Math.atan2(g0[1] - c[1], g0[0] - c[0]);
    const snaps = angleSnaps(g.surf, [W.faces - 180, W.faces - 90, W.faces, W.faces + 90]);
    let last = 0, fit = g.fit;
    drag = { type: 'tturn', handle: true, commit: () => {
      if (!last) { A.rebuild(); A.redraw(); return; }
      if (!fit.ok && g.fit.ok) { toast(fit.why + '. It stays as it was.'); A.rebuild(); A.redraw(); return; }
      A.change((p) => { const t = p.tables.find((x) => x.id === g.id); t.az = Math.round(G.norm360((t.az || 0) + last) * 10) / 10; if (t.ours !== false) p.solar.mode = 'hand'; }, { keepPanels: true });
    } };
    return { move: (p) => {
      const q = SC.planeAt(p[0], p[1], z);
      if (!q) return;
      let d = G.norm180(((Math.atan2(q[1] - c[1], q[0] - c[0]) - a0) * 180) / Math.PI);
      let snapped = false;
      for (const s of snaps) { const want = G.norm180(s - (g.t.az || 0)); if (Math.abs(G.norm180(d - want)) < 4) { d = want; snapped = true; break; } }
      if (!snapped) d = Math.round(d);
      if (snapped && d !== last) buzz(6);
      last = d;
      const t2 = Object.assign({}, g.t, { az: G.norm360((g.t.az || 0) + d) });
      const g2 = SO.shape(st.plan, t2, W);
      fit = g.ours ? SO.fits(st.plan, g2, W, A.S, st.res.tables.filter((o) => o.ours && o !== g)) : { ok: true };
      SC.mark([{ poly: g2.foot, z: g2.base, color: fit.ok ? 'ok' : 'bad', fill: true }]);
      SC.shift(['t:' + g.id], 0, 0, (fit.dz || 0) - (g.dz || 0), (d * Math.PI) / 180, c);
      drag.at = [c[0], c[1], z]; drag.bad = !fit.ok;
      drag.tag = fit.ok ? ['Faces ' + Math.round(g2.facing) + '° ' + RP.sun.compass(g2.facing)] : [fit.why];
      place();
    } };
  }
  function cornerDrag(w, i, start) {
    const z = topZ(w);
    const P = w.parent ? A.block(w.parent) : null;
    const axis = P ? G.edge(P.inner, 0).d : [1, 0];
    let last = null;
    corner = i;
    drag = { type: 'corner', handle: true, commit: () => {
      if (!last) { A.redraw(); return; }
      A.change((p) => {
        const b = p.blocks.find((x) => x.id === w.id);
        const n = b.pts.length;
        b.pts = last;
        if (b.m) { delete b.m['e' + i]; delete b.m['e' + ((i + n - 1) % n)]; }
      });
    } };
    return {
      tap: () => { corner = corner === i ? i : i; A.redraw(); },
      move: (p) => {
        const q = SC.planeAt(p[0], p[1], z);
        if (!q) return;
        const k = SC.pxPerMm(q[0], q[1], z), step = gridStep(k);
        const pts = G.ccw(w.b.pts).map((v) => v.slice());
        const n = pts.length, prev = pts[(i + n - 1) % n], next = pts[(i + 1) % n];
        let x = q[0], y = q[1];
        // square to the walls: the corner lines up with its neighbours along the axes of the roof
        const nx = [-axis[1], axis[0]];
        const loc = (v) => [v[0] * axis[0] + v[1] * axis[1], v[0] * nx[0] + v[1] * nx[1]];
        const L = loc([x, y]), done = [false, false];
        const tol = Math.min(600, 14 / Math.max(1e-4, k));
        for (const o of [prev, next]) { const lo = loc(o); for (const j of [0, 1]) if (!done[j] && Math.abs(L[j] - lo[j]) < tol) { L[j] = lo[j]; done[j] = true; } }
        for (const j of [0, 1]) if (!done[j]) L[j] = Math.round(L[j] / step) * step;
        x = axis[0] * L[0] + nx[0] * L[1]; y = axis[1] * L[0] + nx[1] * L[1];
        pts[i] = [Math.round(x), Math.round(y)];
        if (G.selfCrosses(pts) || Math.abs(G.area(pts)) < 1e4) return;
        const Lb = liveBlock(w, (b) => { b.pts = pts; });
        SC.rebuildBlock(Lb.w2);
        last = pts;
        drag.at = [x, y, z];
        drag.tag = [U.mm(Math.hypot(x - prev[0], y - prev[1])) + ' · ' + U.mm(Math.hypot(x - next[0], y - next[1]))];
        place();
      },
    };
  }
  function addCorner(w, i) {
    A.change((p) => {
      const b = p.blocks.find((x) => x.id === w.id);
      const pts = G.ccw(b.pts), n = pts.length, a = pts[i], c = pts[(i + 1) % n];
      pts.splice(i + 1, 0, [Math.round((a[0] + c[0]) / 2), Math.round((a[1] + c[1]) / 2)]);
      b.pts = pts;
      if (b.m) { const m = {}; for (const k of Object.keys(b.m)) { const mm = /^e(\d+)$/.exec(k); if (!mm) m[k] = b.m[k]; else { const j = +mm[1]; if (j < i) m[k] = 1; else if (j > i) m['e' + (j + 1)] = 1; } } b.m = m; }
      // the two halves of the wall keep its parapet and its chajja
      for (const arr of [b.par && b.par.hs, b.par && b.par.ts, b.ch && b.ch.es]) if (Array.isArray(arr) && arr.length === n) arr.splice(i + 1, 0, arr[i]);
    });
    corner = i + 1;
    buzz(10);
  }
  E.removeCorner = function (w, i) {
    if (!w.b.pts || w.b.pts.length <= 3) { toast('A shape needs three corners at least.'); return; }
    A.change((p) => {
      const b = p.blocks.find((x) => x.id === w.id);
      const pts = G.ccw(b.pts), n0 = pts.length;
      pts.splice(i, 1);
      b.pts = pts;
      for (const arr of [b.par && b.par.hs, b.par && b.par.ts, b.ch && b.ch.es]) if (Array.isArray(arr) && arr.length === n0) arr.splice(i, 1);
      if (b.m) b.m = Object.fromEntries(Object.entries(b.m).filter(([k]) => !/^e\d+$/.test(k)));
    });
    corner = null;
  };
  function typeEdge(w, i) {
    const e = G.edge(G.ccw(w.b.pts), i);
    RP.ui.pad({ title: 'Wall ' + (i + 1) + ' of the ' + w.label.toLowerCase(), sub: 'From the tape. The wall at its end moves to match.', value: Math.round(e.len), min: 50, max: 300000, onDone: (v, how) => {
      A.change((p) => {
        const b = p.blocks.find((x) => x.id === w.id);
        b.pts = PL.edgeLenPts(b.pts, i, v);
        b.m = Object.assign({}, b.m || {}, { ['e' + i]: 1 });
      });
    } });
  }
  E.typeEdge = typeEdge;
  E.setCorner = (i) => { corner = i; };
})(typeof globalThis !== 'undefined' ? globalThis : this);
