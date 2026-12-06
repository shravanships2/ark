/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The camera, like a map or a photo: no fixed middle. One finger slides the view (the spot under
   the finger stays under it); a pinch zooms on the spot between the fingers; a twist turns the
   view round that spot; two fingers moved up or down together tilt it; a double tap comes closer.
   The Turn pad turns and tilts round the middle of the screen with one thumb. The camera never
   moves by itself, and never goes inside a block or under the ground.
   Looking straight down (the Top button, or tilted right up) the view is a flat plan: no
   perspective, so a high thing is drawn where it stands and the plan matches the drawings. The
   first tilt away from straight down brings the 3D view back. */
(function (root) {
  const RP = root.RP, T = root.THREE, SC = RP.scene;
  const CAM = (RP.cam = {});
  if (!T) return;
  const G = RP.geo;
  let cam = null, W = null, anim = null;
  const st = { yaw: 0.55, pitch: 0.62, pos: new T.Vector3(10, 18, 22) };
  const ptr = new Map();
  let g = null; // the gesture going on
  const PMIN = 0.09, PMAX = Math.PI / 2 - 0.0015;
  const finite = (s) => Number.isFinite(s.yaw) && Number.isFinite(s.pitch) && Number.isFinite(s.pos.x) && Number.isFinite(s.pos.y) && Number.isFinite(s.pos.z);

  function apply() {
    if (!cam) return;
    // never a camera nowhere (a number gone wrong somewhere): back to the whole site
    if (!finite(st)) { const to = (lastFit.make && lastFit.make()) || fitPose(lastFit.bb, lastFit.o || {}); st.yaw = to.yaw; st.pitch = to.pitch; st.pos.copy(to.pos); }
    cam.position.copy(st.pos);
    cam.rotation.set(-st.pitch, st.yaw, 0, 'YXZ');
    // near plane from how far the camera is from what it looks at: close up stays sharp, far away keeps depth
    const d = st.pos.y;
    cam.near = Math.max(0.03, Math.min(1.2, d * 0.01));
    cam.far = 3000;
    cam.updateProjectionMatrix();
    cam.updateMatrixWorld();
    // straight down: the flat plan, as big at the roof as the 3D view would show it there
    const isFlat = st.pitch >= PMAX - 1e-6;
    SC.setFlat(isFlat, isFlat ? Math.max(0.4, st.pos.y - refY()) * Math.tan((cam.fov * Math.PI) / 360) : 0, W ? W.zmax / 1000 + 3 : 50);
    SC.request();
    if (CAM.onMove) CAM.onMove();
  }
  CAM.state = () => ({ yaw: st.yaw, pitch: st.pitch, pos: st.pos.toArray() });
  CAM.setState = (s) => { if (!s) return; st.yaw = s.yaw; st.pitch = s.pitch; st.pos.fromArray(s.pos); apply(); };
  CAM.setWorld = (w) => { W = w; };

  /* keep out of the blocks and above the ground */
  function keepOut() {
    const p = st.pos;
    if (p.y < 0.25) p.y = 0.25;
    if (!W) return;
    for (let k = 0; k < 3; k++) {
      let moved = false;
      for (const w of W.list) {
        if (w.shape === 'zone' || w.shape === 'hole') continue;
        const x = p.x * 1000, y = -p.z * 1000, z = p.y * 1000;
        const top = w.z1 + (w.par ? w.par.h : 0);
        if (z < w.z0 - 150 || z > top + 250) continue;
        if (!G.bbOverlap(w.bb, [x, y, x, y], 250)) continue;
        const inside = G.inPoly(w.poly, x, y);
        const dEdge = G.distToPoly(w.poly, [x, y]);
        if (!inside && dEdge > 250) continue;
        if (inside && w.par && z > w.z1 && G.inPoly(w.inner, x, y) && G.distToPoly(w.inner, [x, y]) > 250) continue; // on the roof inside the parapet
        // out the shorter way: up over it, or out through the nearest wall
        const up = top + 300 - z;
        if (!inside || dEdge + 300 < up) {
          let best = null;
          for (let i = 0; i < w.poly.length; i++) { const e = G.edge(w.poly, i), d = G.distSeg([x, y], e.a, e.b); if (!best || d < best.d) best = { d, e }; }
          const s = (x - best.e.a[0]) * best.e.n[0] + (y - best.e.a[1]) * best.e.n[1];
          const push = 300 - s;
          if (push > 0) { p.x += (best.e.n[0] * push) / 1000; p.z -= (best.e.n[1] * push) / 1000; moved = true; }
        } else { p.y = (top + 300) / 1000; moved = true; }
      }
      if (!moved) break;
    }
  }

  /* the level of our roof, metres: the flat plan is sized there */
  const refY = () => (W && W.house ? W.house.top : 0) / 1000;
  const fwd = () => new T.Vector3(-Math.sin(st.yaw) * Math.cos(st.pitch), -Math.sin(st.pitch), -Math.cos(st.yaw) * Math.cos(st.pitch));
  const rightV = () => new T.Vector3(Math.cos(st.yaw), 0, -Math.sin(st.yaw));
  /* the 3D point under a screen point (view pixels): what is there, else the ground, else a point
     straight ahead */
  function pivotAt(x, y) {
    apply();
    const h = SC.pick(x, y);
    if (h && h.p) return SC.V(h.p[0], h.p[1], h.p[2]);
    return st.pos.clone().addScaledVector(fwd(), 30);
  }
  function rayHitY(x, y, yPlane) {
    const r = SC.size();
    const v = new T.Vector2((x / r[0]) * 2 - 1, -(y / r[1]) * 2 + 1);
    const rc = new T.Raycaster(), vc = SC.view ? SC.view() : cam;
    vc.updateMatrixWorld();
    rc.setFromCamera(v, vc);
    const t = (yPlane - rc.ray.origin.y) / rc.ray.direction.y;
    if (!isFinite(t) || t <= 0 || t > 2500) return null;
    return rc.ray.origin.clone().addScaledVector(rc.ray.direction, t);
  }

  /* ---------- gestures: the editor hands camera fingers over here ---------- */
  CAM.down = function (id, x, y) {
    stopAnim();
    ptr.set(id, { x, y });
    begin();
  };
  CAM.move = function (id, x, y) {
    const p = ptr.get(id);
    if (!p) return;
    p.x = x; p.y = y;
    step();
  };
  CAM.up = function (id) {
    if (!ptr.has(id)) return;
    ptr.delete(id);
    begin();
  };
  CAM.cancel = () => { ptr.clear(); g = null; };
  CAM.busy = () => ptr.size > 0;

  function cen() { let x = 0, y = 0; for (const p of ptr.values()) { x += p.x; y += p.y; } return [x / ptr.size, y / ptr.size]; }
  function begin() {
    if (!ptr.size) { g = null; return; }
    const [a, b] = [...ptr.values()];
    if (ptr.size === 1) {
      const P = pivotAt(a.x, a.y);
      g = { n: 1, grab: P, last: [a.x, a.y] };
    } else {
      const c = cen();
      g = { n: 2, pivot: pivotAt(c[0], c[1]), c, c0: c.slice(), d: Math.hypot(b.x - a.x, b.y - a.y), d0: Math.hypot(b.x - a.x, b.y - a.y), a: Math.atan2(b.y - a.y, b.x - a.x), moved: 0, mode: null, s0: [a.y, b.y] };
    }
  }
  function step() {
    if (!g) return;
    if (g.n === 1) {
      const p = [...ptr.values()][0];
      if (g.orbit) { orbitBy(p.x - g.last[0], p.y - g.last[1], g.grab); g.last = [p.x, p.y]; return; }
      const hit = rayHitY(p.x, p.y, g.grab.y);
      if (!hit) return;
      const d = new T.Vector3().subVectors(g.grab, hit);
      d.y = 0;
      if (d.length() > 60) d.setLength(60);
      st.pos.add(d);
      keepOut(); apply();
      return;
    }
    const [a, b] = [...ptr.values()];
    const c = cen(), d = Math.hypot(b.x - a.x, b.y - a.y), an = Math.atan2(b.y - a.y, b.x - a.x);
    const dy = c[1] - g.c[1];
    g.moved += Math.abs(c[0] - g.c[0]) + Math.abs(dy) + Math.abs(d - g.d);
    if (!g.mode && g.moved > 14) {
      // both fingers up or down together, their spread the same: a tilt
      const ay = a.y - g.s0[0], by = b.y - g.s0[1], ty = c[1] - g.c0[1], tx = c[0] - g.c0[0];
      g.mode = Math.sign(ay) === Math.sign(by) && Math.abs(ay) > 8 && Math.abs(by) > 8 && Math.abs(tx) < Math.abs(ty) * 0.7 && Math.abs(d - g.d0) < Math.max(24, Math.abs(ty) * 0.5) ? 'tilt' : 'move';
    }
    if (g.mode === 'tilt') {
      const dp = dy * 0.006;
      const np = Math.max(PMIN, Math.min(PMAX, st.pitch + dp));
      const real = np - st.pitch;
      const off = new T.Vector3().subVectors(st.pos, g.pivot).applyAxisAngle(rightV(), -real);
      st.pitch = np;
      st.pos.copy(g.pivot).add(off);
    } else if (g.mode === 'move' || !g.mode) {
      // zoom on the pivot
      const k = g.d / Math.max(10, d);
      const off = new T.Vector3().subVectors(st.pos, g.pivot);
      let dist = off.length() * k;
      dist = Math.max(0.35, Math.min(1500, dist));
      off.setLength(dist);
      // twist: the view turns with the fingers round the pivot
      let da = an - g.a;
      if (da > Math.PI) da -= 2 * Math.PI;
      if (da < -Math.PI) da += 2 * Math.PI;
      off.applyAxisAngle(new T.Vector3(0, 1, 0), da);
      st.yaw += da;
      st.pos.copy(g.pivot).add(off);
      apply();
      // slide: the pivot back under the middle of the fingers
      const hit = rayHitY(c[0], c[1], g.pivot.y);
      if (hit) { const m = new T.Vector3().subVectors(g.pivot, hit); m.y = 0; if (m.length() < 60) st.pos.add(m); }
    }
    g.c = c; g.d = d; g.a = an;
    keepOut(); apply();
  }
  function orbitBy(dx, dy, pivot) {
    const da = -dx * 0.008;
    const off = new T.Vector3().subVectors(st.pos, pivot).applyAxisAngle(new T.Vector3(0, 1, 0), da);
    st.yaw += da;
    st.pos.copy(pivot).add(off);
    const np = Math.max(PMIN, Math.min(PMAX, st.pitch + dy * 0.006)), real = np - st.pitch;
    const off2 = new T.Vector3().subVectors(st.pos, pivot).applyAxisAngle(rightV(), -real);
    st.pitch = np;
    st.pos.copy(pivot).add(off2);
    keepOut(); apply();
  }

  /* the Turn pad: a thumb held on it turns the view round the middle of the screen */
  CAM.bindPad = function (pad) {
    let id = null, last = null, pivot = null;
    pad.addEventListener('pointerdown', (e) => {
      e.preventDefault(); e.stopPropagation();
      stopAnim();
      id = e.pointerId; last = [e.clientX, e.clientY];
      const s = SC.size();
      pivot = pivotAt(s[0] / 2, s[1] / 2);
      try { pad.setPointerCapture(id); } catch (x) { /* old WebView */ }
      pad.classList.add('on');
    });
    pad.addEventListener('pointermove', (e) => {
      if (e.pointerId !== id) return;
      e.preventDefault();
      orbitBy(e.clientX - last[0], e.clientY - last[1], pivot);
      last = [e.clientX, e.clientY];
    });
    const end = (e) => { if (e.pointerId !== id) return; id = null; pad.classList.remove('on'); };
    pad.addEventListener('pointerup', end);
    pad.addEventListener('pointercancel', end);
  };

  /* mouse on a computer: the wheel zooms where the pointer is, the right button turns */
  CAM.wheel = function (x, y, dy) {
    stopAnim();
    const P = pivotAt(x, y);
    const off = new T.Vector3().subVectors(st.pos, P);
    off.setLength(Math.max(0.35, Math.min(1500, off.length() * Math.exp(dy * 0.0015))));
    st.pos.copy(P).add(off);
    keepOut(); apply();
  };
  CAM.mouseOrbit = function (x, y, dx, dy, start) {
    if (start) g = { n: 1, orbit: true, grab: pivotAt(x, y), last: [x, y] };
    else if (g && g.orbit) orbitBy(dx, dy, g.grab);
  };

  /* ---------- moves the person asks for ---------- */
  function stopAnim() { if (anim) { cancelAnimationFrame(anim.raf); anim = null; } }
  function animate(to, ms) {
    stopAnim();
    // from a broken place there is nothing to glide from: go straight there
    if (!finite(st)) { st.yaw = to.yaw; st.pitch = to.pitch; st.pos.copy(to.pos); keepOut(); apply(); return; }
    const from = { yaw: st.yaw, pitch: st.pitch, pos: st.pos.clone() };
    let dy = to.yaw - from.yaw;
    while (dy > Math.PI) dy -= 2 * Math.PI;
    while (dy < -Math.PI) dy += 2 * Math.PI;
    const t0 = performance.now(), dur = ms || 380;
    const tick = () => {
      const t = Math.min(1, (performance.now() - t0) / dur), e = t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
      st.yaw = from.yaw + dy * e;
      st.pitch = from.pitch + (to.pitch - from.pitch) * e;
      st.pos.lerpVectors(from.pos, to.pos, e);
      apply();
      if (t < 1) anim.raf = requestAnimationFrame(tick); else { anim = null; keepOut(); apply(); }
    };
    anim = { raf: requestAnimationFrame(tick) };
  }
  /* the whole site (or a box, mm) at an easy three-quarter view */
  let lastFit = { bb: null, o: {} };
  function fitPose(bb, o) {
    const b = bb || (W ? W.bb : [0, 0, 10000, 10000]);
    // o.z: a close look at one thing at that height (Draw), not at the whole site with its tall neighbours
    const near = o.z != null, zTop = near ? o.z : W ? Math.min(W.zmax, 30000) : 6000;
    const c = SC.V((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, near ? o.z : zTop * 0.4);
    const R = Math.max(near ? 1.2 : 4, Math.hypot(b[2] - b[0], b[3] - b[1], near ? 0 : zTop) / 2000);
    // a view with no size yet (the phone has not laid out the screen): a square view for now, and the
    // fit done again as soon as the view has its size
    const s = SC.size(), sized = s[0] > 1 && s[1] > 1, aspect = sized ? s[0] / s[1] : 1;
    CAM.blind = !sized;
    const vf = ((cam ? cam.fov : 45) * Math.PI) / 180, hf = 2 * Math.atan(Math.tan(vf / 2) * aspect);
    if (o.top) {
      // the flat plan: the box fills the screen at the level of our roof, the front of the house at the foot
      const half = (Math.max((b[3] - b[1]) / 2, (b[2] - b[0]) / 2 / aspect) / 1000) * 1.06;
      return { yaw: 0, pitch: PMAX, pos: SC.V((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, (refY() + half / Math.tan(vf / 2)) * 1000) };
    }
    const dist = (R / Math.sin(Math.min(vf, hf) / 2)) * 0.8;
    const yaw = o.top ? 0 : o.yaw != null ? o.yaw : 0.55, pitch = o.top ? PMAX : o.pitch != null ? o.pitch : 0.62;
    const f = new T.Vector3(-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch));
    return { yaw, pitch, pos: c.clone().addScaledVector(f, -dist) };
  }
  CAM.fit = function (bb, opts) {
    const o = opts || {};
    lastFit = { bb, o };
    const to = fitPose(bb, o);
    if (o.now) { st.yaw = to.yaw; st.pitch = to.pitch; st.pos.copy(to.pos); keepOut(); apply(); }
    else animate(to);
  };
  /* The camera that shows a box (mm: [x0, y0, z0, x1, y1, z1]) as big as the screen allows, looking
     the way yaw and pitch say. Every corner of the box (or every one of o.points) is inside the view
     with margin (a share of the half width) to spare, and it sits in the middle of the room left. */
  CAM.frame = function (box, o) {
    o = o || {};
    const yaw = o.yaw != null ? o.yaw : 0.55, pitch = Math.max(PMIN, Math.min(PMAX, o.pitch != null ? o.pitch : 0.62));
    const s = SC.size(), aspect = o.aspect || (s[0] > 1 && s[1] > 1 ? s[0] / s[1] : 1);
    const vf = ((cam ? cam.fov : 45) * Math.PI) / 180, k = 1 - (o.margin != null ? o.margin : 0.08);
    const ty = Math.tan(vf / 2) * k, tx = Math.tan(vf / 2) * aspect * k;
    const f = new T.Vector3(-Math.sin(yaw) * Math.cos(pitch), -Math.sin(pitch), -Math.cos(yaw) * Math.cos(pitch));
    const r = new T.Vector3(Math.cos(yaw), 0, -Math.sin(yaw)), u = new T.Vector3().crossVectors(r, f);
    // o.points: the points (mm, [x, y, z]) to show, in place of the corners of the box
    const corners = o.points || [];
    if (!o.points) for (const x of [box[0], box[3]]) for (const y of [box[1], box[4]]) for (const z of [box[2], box[5]]) corners.push([x, y, z]);
    const lo = [0, 1, 2].map((k) => Math.min(...corners.map((q) => q[k]))), hi = [0, 1, 2].map((k) => Math.max(...corners.map((q) => q[k])));
    const c = SC.V((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2);
    const pts = corners.map((p) => { const q = SC.V(p[0], p[1], p[2]).sub(c); return [q.dot(r), q.dot(u), q.dot(f)]; });
    // the distance back from the middle that lets every pair of corners fit across and up
    let D = 0.5;
    for (const a of pts) for (const b of pts) {
      D = Math.max(D, (a[0] - b[0] - tx * (a[2] + b[2])) / (2 * tx), (a[1] - b[1] - ty * (a[2] + b[2])) / (2 * ty));
    }
    // then the camera slides across and up to the middle of what it may
    const mid = (j, t) => { let lo = -Infinity, hi = Infinity; for (const q of pts) { lo = Math.max(lo, q[j] - t * (q[2] + D)); hi = Math.min(hi, q[j] + t * (q[2] + D)); } return (lo + hi) / 2; };
    const a = mid(0, tx), b = mid(1, ty);
    return { yaw, pitch, pos: c.clone().addScaledVector(f, -D).addScaledVector(r, a).addScaledVector(u, b), dist: D };
  };
  /* go to a pose (from CAM.frame), gliding unless o.now. make: the function that gives the pose,
     kept to give it again when the view gets its size */
  CAM.go = function (to, o) {
    o = o || {};
    if (!to) return;
    if (o.make) lastFit = { make: o.make };
    const s = SC.size();
    CAM.blind = !(s[0] > 1 && s[1] > 1);
    if (o.now) { stopAnim(); st.yaw = to.yaw; st.pitch = to.pitch; st.pos.copy(to.pos); if (o.keepOut !== false) keepOut(); apply(); }
    else animate(to, o.ms || 520);
  };
  /* the view got its size after a fit was made without one: that fit again, now right */
  SC.onSize = () => {
    if (!CAM.blind) return;
    const to = lastFit.make ? lastFit.make() : fitPose(lastFit.bb, lastFit.o);
    const s = SC.size();
    CAM.blind = !(s[0] > 1 && s[1] > 1);
    if (CAM.blind || !to) return;
    stopAnim();
    st.yaw = to.yaw; st.pitch = to.pitch; st.pos.copy(to.pos); keepOut(); apply();
  };
  CAM.top = function (bb) { CAM.fit(bb, { top: true }); };
  /* a double tap: halfway closer to that spot, the view kept */
  CAM.closer = function (x, y) {
    const P = pivotAt(x, y);
    const off = new T.Vector3().subVectors(st.pos, P);
    const pos = P.clone().add(off.multiplyScalar(0.45));
    if (pos.distanceTo(P) < 0.6) return;
    animate({ yaw: st.yaw, pitch: st.pitch, pos }, 320);
  };
  /* which way is north on the screen: degrees to turn an arrow drawn pointing up */
  CAM.northAngle = function (faces) {
    // the screen's up is the plan direction 90 + yaw degrees; north is the plan direction faces + 270
    return (st.yaw * 180) / Math.PI - faces - 180;
  };

  CAM.PMAX = PMAX;
  CAM.init = function () { cam = SC.camera; apply(); };
})(typeof globalThis !== 'undefined' ? globalThis : this);
