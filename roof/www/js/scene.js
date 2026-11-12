/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The 3D scene of the phone app: the house, the things on it, the neighbours and the solar, built
   from the same numbers as the Windows app, with real sun shadows. Every thing is its own group,
   so a finger can pick it, drag it, stretch it and raise it. Two cameras look at the one scene:
   3D (turn it with a finger) and Top (straight down, like a drawing).
   Units are feet. Roof frame (x along wall 1, y towards the back, z up from the main roof floor)
   maps to the 3D world as X = x - cx, Y = z + house height, Z = y - cz. */
(function (root) {
  const RP = root.RP;
  const M = RP.model, SUN = RP.sun, SH = RP.shade, PN = RP.planner, G = RP.geom;
  const V = { ok: false, failed: false };
  let T, renderer, scene, world, sunLight, hemi, sunMesh, pathGroup, picGroup, el;
  let camP, camO, ctlP, ctlO, camera, controls, mode = '3d';
  let H0 = 20, cx = 0, cz = 0, maxDim = 40, sc = null, res = null, buildKey = '', planId = '';
  let rafId = 0, dirty = true, frameCb = null, cur = null, frames = 0;
  let baseG, solarG, panelMesh = null, freeMesh = null, freeIds = [], scoreMesh = null, showScore = false, showFree = false;
  const groups = new Map(); // 'ob:<id>' or 'ar:<id>' -> { group, box, deps, kind }
  const texCache = {};
  let selKey = null, selBox = null;

  const COL = {
    ground: 0xd2c8ab, wall: 0xeee7d7, roof: 0xd9d1c1, parapet: 0xe2dacb, floorWall: 0xf3eee3, stairWall: 0xe6e0d3,
    tank: 0x25292c, ac: 0xdadddf, heater: 0x7d97b5, other: 0xb8b5ad, gate: 0x5e4a36, civil: 0xb9b4a8,
    // neighbours in cool grey with drawn edges, so they never read as part of our warm-cream house
    house: 0xc3cad3, houseRoof: 0xaeb6c0, houseEdge: 0x7d8794,
    canopy: 0x4f8f3f, trunk: 0x6b4f2e, steel: 0xa4acb3, hdg: 0x8f979d, keep: 0x8bc34a, open: 0x4e473c, sun: 0xffc233, path: 0xe39a0b,
    ring: 0x8a8270, frame: 0xc9ced3, back: 0xd9dcdf, pick: 0x2e7d32,
  };
  const mat = (color, opts) => new T.MeshStandardMaterial(Object.assign({ color, roughness: 0.92, metalness: 0 }, opts || {}));
  const motion = new Set();
  const wantedRatio = () => (motion.has('play') ? Math.min(1.5, root.devicePixelRatio || 1) : Math.min(2, root.devicePixelRatio || 1));
  function setMotion(key, on) {
    if (!V.ok) return;
    if (on) motion.add(key); else motion.delete(key);
    const size = motion.size ? 1024 : 2048;
    if (sunLight.shadow.mapSize.x !== size) {
      sunLight.shadow.mapSize.set(size, size);
      if (sunLight.shadow.map) { sunLight.shadow.map.dispose(); sunLight.shadow.map = null; }
    }
    if (renderer.getPixelRatio() !== wantedRatio()) { renderer.setPixelRatio(wantedRatio()); resize(); }
    request();
  }

  function init(container) {
    if (V.ok) return true;
    if (V.failed) return false;
    el = container;
    T = root.THREE;
    if (!T || !root.OrbitControls) { V.failed = true; return false; }
    try { renderer = new T.WebGLRenderer({ antialias: true }); } catch (e) { V.failed = true; return false; }
    renderer.setPixelRatio(wantedRatio());
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFSoftShadowMap;
    el.appendChild(renderer.domElement);
    scene = new T.Scene();
    scene.background = new T.Color(0xcfe5fb);
    camP = new T.PerspectiveCamera(38, 1, 0.25, 4000);
    camO = new T.OrthographicCamera(-50, 50, 50, -50, 1, 3000);
    ctlP = new root.OrbitControls(camP, renderer.domElement);
    ctlP.enableDamping = true;
    ctlP.dampingFactor = 0.14;
    ctlP.zoomToCursor = true;
    ctlP.maxPolarAngle = Math.PI * 0.72;
    ctlP.minDistance = 2;
    ctlP.maxDistance = 900;
    ctlP.touches = { ONE: T.TOUCH.ROTATE, TWO: T.TOUCH.DOLLY_PAN };
    ctlO = new root.OrbitControls(camO, renderer.domElement);
    ctlO.enableRotate = false;
    ctlO.enableDamping = false;
    ctlO.zoomToCursor = true;
    ctlO.minPolarAngle = ctlO.maxPolarAngle = 0;
    ctlO.minAzimuthAngle = ctlO.maxAzimuthAngle = 0;
    ctlO.minZoom = 0.3;
    ctlO.maxZoom = 30;
    ctlO.touches = { ONE: T.TOUCH.PAN, TWO: T.TOUCH.DOLLY_PAN };
    ctlO.mouseButtons = { LEFT: T.MOUSE.PAN, MIDDLE: T.MOUSE.DOLLY, RIGHT: T.MOUSE.PAN };
    for (const c of [ctlP, ctlO]) { c.addEventListener('change', request); c.addEventListener('start', () => { anim = null; clampRun = 0; }); }
    camera = camP; controls = ctlP; ctlO.enabled = false;
    cameraInput(el);
    hemi = new T.HemisphereLight(0xe4eeff, 0xb9a98a, 1.25);
    sunLight = new T.DirectionalLight(0xfff4e0, 2.6);
    sunLight.castShadow = true;
    sunLight.shadow.mapSize.set(2048, 2048);
    sunLight.shadow.bias = -0.0004;
    sunLight.shadow.normalBias = 0.04;
    scene.add(hemi, sunLight, sunLight.target);
    world = new T.Group();
    pathGroup = new T.Group();
    picGroup = new T.Group();
    scene.add(world, pathGroup, picGroup);
    sunMesh = new T.Mesh(new T.SphereGeometry(3.2, 24, 16), new T.MeshBasicMaterial({ color: COL.sun }));
    scene.add(sunMesh);
    new ResizeObserver(resize).observe(el);
    V.ok = true;
    resize();
    return true;
  }

  function resize() {
    if (!V.ok) return;
    const w = Math.max(10, el.clientWidth), h = Math.max(10, el.clientHeight);
    renderer.setSize(w, h);
    camP.aspect = w / h;
    camP.updateProjectionMatrix();
    fitOrtho();
    request();
  }
  let orthoHalf = 40;
  function fitOrtho() {
    const w = Math.max(10, el.clientWidth), h = Math.max(10, el.clientHeight), a = w / h;
    // the half-height that shows orthoHalf feet across the narrow side of the screen
    const hh = a >= 1 ? orthoHalf : orthoHalf / a;
    camO.left = -hh * a; camO.right = hh * a; camO.top = hh; camO.bottom = -hh;
    camO.updateProjectionMatrix();
  }

  function request() {
    dirty = true;
    if (!rafId && !paused) rafId = requestAnimationFrame(loop);
  }
  /* While a full screen tool with the camera is open the 3D view rests: nothing is drawn and the
     picture is put away, so the camera has the phone's graphics to itself. */
  let paused = false;
  function setPaused(on) {
    paused = !!on;
    renderer.domElement.style.visibility = paused ? 'hidden' : '';
    if (!paused) request();
  }
  function loop() {
    rafId = 0;
    if (paused) return;
    const gliding = step();
    let moved = controls.update();
    if (mode === '3d') { if (clearView()) moved = true; if (keepAbove()) moved = true; }
    if (dirty || moved || gliding) {
      renderer.render(scene, camera);
      dirty = false;
      frames++;
      if (frameCb) frameCb();
    }
    if (moved || gliding) request();
  }

  /* ---------- the camera ----------
     Pinch zooms towards what is under the fingers; a double tap glides to the spot tapped. The
     camera never goes into the roof, the ground, a room or a neighbour's house, and when a wall
     comes between it and the spot it looks at, it comes in front of that wall. */
  let anim = null, clampRun = 0, floors = [], blockers = [], wantR = null, zoomed = false, raycaster = null;
  function ray(x, y) {
    const r = renderer.domElement.getBoundingClientRect();
    raycaster = raycaster || new T.Raycaster();
    raycaster.near = 0; raycaster.far = Infinity;
    raycaster.setFromCamera(new T.Vector2(((x - r.left) / r.width) * 2 - 1, -((y - r.top) / r.height) * 2 + 1), camera);
    return raycaster;
  }
  function hitAt(x, y, skip) {
    if (!V.ok) return null;
    for (const h of ray(x, y).intersectObjects(world.children, true)) {
      let o = h.object, hidden = false;
      for (; o; o = o.parent) if (!o.visible || (skip && skip.has(o))) hidden = true;
      if (hidden || h.object.isSprite || h.object.isLine || h.object.isLineSegments || h.object.userData.noHit) continue;
      return h;
    }
    return null;
  }
  function seatAt(x, y) {
    if (mode !== '3d') return;
    const h = hitAt(x, y);
    if (!h) return;
    const fwd = camera.getWorldDirection(new T.Vector3());
    const depth = h.point.clone().sub(camera.position).dot(fwd);
    if (!(depth > 0.3)) return;
    controls.target.copy(camera.position).addScaledVector(fwd, Math.max(controls.minDistance * 1.02, depth));
  }
  function glideTo(x, y) {
    if (mode !== '3d') return false;
    const h = hitAt(x, y);
    if (!h) return false;
    const to = h.point.clone();
    const off = new T.Vector3().subVectors(camera.position, controls.target);
    const dist = Math.min(off.length(), Math.max(10, Math.min(30, maxDim * 0.45)));
    anim = { t0: performance.now(), dur: 520, tFrom: controls.target.clone(), tTo: to, pFrom: camera.position.clone(), pTo: to.clone().addScaledVector(off.normalize(), dist) };
    clampRun = 0;
    request();
    return true;
  }
  function step() {
    if (!anim) return false;
    const t = Math.min(1, (performance.now() - anim.t0) / anim.dur);
    const e = t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
    controls.target.lerpVectors(anim.tFrom, anim.tTo, e);
    camera.position.lerpVectors(anim.pFrom, anim.pTo, e);
    if (t >= 1) anim = null;
    return true;
  }
  function floorAt(X, Z) {
    const x = X + cx, y = Z + cz;
    let f = 0;
    for (const q of floors) if (q.y > f && G.inPoly(q.poly, x, y)) f = q.y;
    return f;
  }
  function clearView() {
    if (!blockers.length) return false;
    const t = controls.target, p = camera.position;
    const dir = new T.Vector3().subVectors(p, t);
    const r = dir.length();
    if (r < 1e-3) return false;
    dir.multiplyScalar(1 / r);
    if (anim || zoomed || wantR == null) { wantR = r; zoomed = false; return false; }
    if (t.y < floorAt(t.x, t.z) - 0.05) return false;
    const want = Math.max(r, wantR);
    raycaster = raycaster || new T.Raycaster();
    raycaster.set(t.clone().addScaledVector(dir, 0.05), dir);
    raycaster.near = 0;
    raycaster.far = want;
    const hit = raycaster.intersectObjects(blockers, false)[0];
    raycaster.far = Infinity;
    const free = hit ? Math.max(controls.minDistance + 0.01, hit.distance + 0.05 - 0.5) : want;
    const d = free < r ? free : r + (free - r) * 0.25;
    if (Math.abs(d - r) < 0.01) return false;
    if (d > r) {
      const q = t.clone().addScaledVector(dir, d);
      if (q.y < floorAt(q.x, q.z) + 1.2) return false;
    }
    p.copy(t).addScaledVector(dir, d);
    camera.lookAt(t);
    return true;
  }
  function keepAbove() {
    if (!floors.length) return false;
    const p = camera.position, low = floorAt(p.x, p.z) + 1.2;
    if (p.y >= low - 1e-3) { clampRun = 0; return false; }
    p.y = low;
    camera.lookAt(controls.target);
    return ++clampRun < 90;
  }
  function cameraInput(box) {
    box.addEventListener('wheel', (e) => { seatAt(e.clientX, e.clientY); zoomed = true; }, { capture: true, passive: true });
    const touches = new Map();
    let lastTap = null;
    box.addEventListener('pointerdown', (e) => {
      anim = null;
      if (e.pointerType !== 'touch') return;
      touches.set(e.pointerId, { x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY, t: performance.now(), multi: touches.size > 0 });
      if (touches.size === 2) {
        const [a, b] = [...touches.values()];
        a.multi = b.multi = true;
        seatAt((a.x + b.x) / 2, (a.y + b.y) / 2);
      }
    }, true);
    box.addEventListener('pointermove', (e) => { const t = touches.get(e.pointerId); if (t) { t.x = e.clientX; t.y = e.clientY; if (touches.size > 1) zoomed = true; } }, true);
    const lift = (e) => {
      const t = touches.get(e.pointerId);
      touches.delete(e.pointerId);
      if (!t || e.type !== 'pointerup' || !V.doubleTap) return;
      const now = performance.now();
      const tap = !t.multi && !touches.size && now - t.t < 300 && Math.hypot(e.clientX - t.x0, e.clientY - t.y0) < 12;
      if (!tap) { lastTap = null; return; }
      if (lastTap && now - lastTap.t < 340 && Math.hypot(e.clientX - lastTap.x, e.clientY - lastTap.y) < 36) { lastTap = null; glideTo(e.clientX, e.clientY); return; }
      lastTap = { t: now, x: e.clientX, y: e.clientY };
    };
    box.addEventListener('pointerup', lift, true);
    box.addEventListener('pointercancel', lift, true);
  }

  /* roof frame point -> 3D point */
  const P = (x, y, z) => new T.Vector3(x - cx, z + H0, y - cz);

  function clear(g) {
    for (const c of g.children.slice()) {
      g.remove(c);
      c.traverse((o) => {
        if (o.isInstancedMesh) o.dispose();
        if (o.geometry) o.geometry.dispose();
        const ms = o.material ? (Array.isArray(o.material) ? o.material : [o.material]) : [];
        for (const m of ms) {
          if (m.map && !m.map.userData.keep) m.map.dispose();
          m.dispose();
        }
      });
    }
  }
  const shade = (m) => { m.castShadow = true; m.receiveShadow = true; return m; };
  function box(x0, y0, x1, y1, z0, z1, material) {
    const g = new T.BoxGeometry(Math.max(0.02, x1 - x0), Math.max(0.02, z1 - z0), Math.max(0.02, y1 - y0));
    const m = shade(new T.Mesh(g, material));
    m.position.copy(P((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2));
    cur.add(m);
    return m;
  }
  const roomMats = (wall, top) => [mat(wall), mat(wall), mat(top), mat(wall), mat(wall), mat(wall)];

  /* Upright block with any outline from z0 to z1: walls in one material, the top in another. */
  function prism(poly, z0, z1, wallMat, topMat) {
    const pts = G.ccw(poly), n = pts.length, pos = [], groupsOf = [];
    const add = (a, b, c, want) => {
      const ab = new T.Vector3().subVectors(b, a), ac = new T.Vector3().subVectors(c, a);
      const q = new T.Vector3().crossVectors(ab, ac).dot(want) < 0 ? [a, c, b] : [a, b, c];
      for (const v of q) pos.push(v.x, v.y, v.z);
    };
    const start = () => pos.length / 3;
    let s0 = start();
    for (let i = 0; i < n; i++) {
      const p = pts[i], q = pts[(i + 1) % n], nn = G.edgeNormal(p, q), want = new T.Vector3(nn[0], 0, nn[1]);
      const a0 = P(p[0], p[1], z0), b0 = P(q[0], q[1], z0), a1 = P(p[0], p[1], z1), b1 = P(q[0], q[1], z1);
      add(a0, b0, b1, want);
      add(a0, b1, a1, want);
    }
    const tris = T.ShapeUtils.triangulateShape(pts.map((p) => new T.Vector2(p[0], p[1])), []);
    const at = (k, z) => P(pts[k][0], pts[k][1], z);
    for (const [i, j, k] of tris) add(at(i, z0), at(j, z0), at(k, z0), new T.Vector3(0, -1, 0));
    groupsOf.push([s0, start() - s0, 0]);
    s0 = start();
    for (const [i, j, k] of tris) add(at(i, z1), at(j, z1), at(k, z1), new T.Vector3(0, 1, 0));
    groupsOf.push([s0, start() - s0, 1]);
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3));
    for (const [st, cnt, mi] of groupsOf) g.addGroup(st, cnt, mi);
    g.computeVertexNormals();
    const m = shade(new T.Mesh(g, [wallMat, topMat || wallMat]));
    cur.add(m);
    return m;
  }

  /* Steel members are collected and drawn together as one instanced mesh. */
  let beams = [];
  function beam(a, b, t) {
    const d = new T.Vector3().subVectors(b, a), len = d.length();
    if (len < 1e-3) return;
    const q = new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), d.clone().normalize());
    beams.push(new T.Matrix4().compose(a.clone().addScaledVector(d, 0.5), q, new T.Vector3(t, len, t)));
  }
  function instanced(matrices, material, geometry, colors) {
    if (!matrices.length) return null;
    const im = new T.InstancedMesh(geometry || new T.BoxGeometry(1, 1, 1), material, matrices.length);
    matrices.forEach((m, i) => im.setMatrixAt(i, m));
    if (colors) { colors.forEach((c, i) => im.setColorAt(i, new T.Color(c))); if (im.instanceColor) im.instanceColor.needsUpdate = true; }
    im.instanceMatrix.needsUpdate = true;
    im.computeBoundingSphere();
    shade(im);
    cur.add(im);
    return im;
  }

  function canvasTex(key, w, h, draw, repeat) {
    if (texCache[key]) return texCache[key];
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    draw(c.getContext('2d'), w, h);
    const tex = new T.CanvasTexture(c);
    if (repeat) tex.wrapS = tex.wrapT = T.RepeatWrapping;
    tex.colorSpace = T.SRGBColorSpace;
    tex.anisotropy = 4;
    tex.userData.keep = true;
    return (texCache[key] = tex);
  }
  function panelTexture(landscape) {
    const cols = landscape ? 12 : 6, rows = landscape ? 6 : 12;
    return canvasTex(landscape ? 'pl' : 'pp', landscape ? 512 : 256, landscape ? 256 : 512, (g, W, H) => {
      const grad = g.createLinearGradient(0, 0, W, H);
      grad.addColorStop(0, '#24497f');
      grad.addColorStop(1, '#16345f');
      g.fillStyle = grad;
      g.fillRect(0, 0, W, H);
      g.strokeStyle = 'rgba(255,255,255,0.28)';
      g.lineWidth = 2;
      for (let i = 1; i < cols; i++) { g.beginPath(); g.moveTo((i * W) / cols, 0); g.lineTo((i * W) / cols, H); g.stroke(); }
      for (let j = 1; j < rows; j++) { g.beginPath(); g.moveTo(0, (j * H) / rows); g.lineTo(W, (j * H) / rows); g.stroke(); }
      g.strokeStyle = '#cfd5da';
      g.lineWidth = 10;
      g.strokeRect(5, 5, W - 10, H - 10);
    });
  }
  /* Roof sheets for sheds: corrugated tin or a woven bamboo mat. */
  function shedMat(kind, rx, ry) {
    const base = canvasTex('shed-' + kind, 128, 128, (g) => {
      if (kind === 'tin') {
        for (let i = 0; i < 8; i++) {
          const x = i * 16, gr = g.createLinearGradient(x, 0, x + 16, 0);
          gr.addColorStop(0, '#8E99A2'); gr.addColorStop(0.5, '#DCE2E6'); gr.addColorStop(1, '#8E99A2');
          g.fillStyle = gr;
          g.fillRect(x, 0, 16, 128);
        }
      } else {
        g.fillStyle = '#C8A764';
        g.fillRect(0, 0, 128, 128);
        for (let j = 0; j < 8; j++)
          for (let i = 0; i < 8; i++) {
            g.fillStyle = (i + j) % 2 ? 'rgba(255,240,200,0.35)' : 'rgba(110,78,30,0.28)';
            if ((i + j) % 2) g.fillRect(i * 16 + 2, j * 16 + 6, 12, 4); else g.fillRect(i * 16 + 6, j * 16 + 2, 4, 12);
          }
      }
    }, true);
    const t = base.clone();
    t.userData = { keep: false };
    t.repeat.set(Math.max(0.5, rx), Math.max(0.5, ry));
    t.needsUpdate = true;
    return new T.MeshStandardMaterial({ map: t, roughness: kind === 'tin' ? 0.5 : 0.95, metalness: kind === 'tin' ? 0.35 : 0 });
  }
  function shed3d(ob) {
    const s = ob.shed, th = s.thick;
    const x0 = ob.x, y0 = ob.y, x1 = ob.x + ob.l, y1 = ob.y + ob.w, zr = ob.z1 - th;
    const top = shedMat(s.tin ? 'tin' : 'mat', ob.l / 2, ob.w / 2);
    const under = s.kind === 'mat' ? shedMat('mat', ob.l / 2, ob.w / 2) : top;
    const edge = mat(s.kind === 'mat' ? 0x9c7a43 : 0x8e99a2);
    box(x0, y0, x1, y1, zr, ob.z1, [edge, edge, top, under, edge, edge]);
    if (s.closed) { box(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, ob.z0, zr, shedMat(s.kind === 'mat' ? 'mat' : 'tin', Math.max(ob.l, ob.w) / 2, Math.max(1, zr - ob.z0) / 2)); return; }
    const q = 0.4, t = s.kind === 'mat' ? 0.3 : 0.22;
    const spread = (a, b) => { const n = Math.max(1, Math.ceil((b - a) / 10)); return Array.from({ length: n + 1 }, (_, i) => a + ((b - a) * i) / n); };
    const xs = spread(x0 + q, x1 - q), ys = spread(y0 + q, y1 - q), pts = [];
    for (const x of xs) pts.push([x, y0 + q], [x, y1 - q]);
    for (const y of ys.slice(1, -1)) pts.push([x0 + q, y], [x1 - q, y]);
    const postM = s.kind === 'mat' ? mat(0x9c7a43) : mat(COL.steel, { metalness: 0.45, roughness: 0.55 });
    for (const p of pts) box(p[0] - t / 2, p[1] - t / 2, p[0] + t / 2, p[1] + t / 2, ob.z0, zr, postM);
  }
  /* Pots: a tapered terracotta pot with a rim and soil, and a plant of a few leafy balls. */
  function pots3d(ob) {
    const L = ob.pots, r = L.d / 2;
    const potH = Math.min(Math.max(0.6, L.d * 0.8), ob.h * 0.55), plantH = Math.max(0.35, ob.h - potH);
    const greens = [0x3f8a34, 0x4e9a3a, 0x5aa845, 0x467f2f], blooms = [0xf4a340, 0xe8607e, 0xf6d04a, 0xffffff];
    const q0 = new T.Quaternion();
    const flat = new T.Quaternion().setFromAxisAngle(new T.Vector3(1, 0, 0), Math.PI / 2);
    const up = new T.Quaternion().setFromAxisAngle(new T.Vector3(1, 0, 0), -Math.PI / 2);
    const parts = { body: [], rim: [], soil: [], leaf: [], leafColor: [], flower: [], flowerColor: [] };
    M.potSpots(ob).forEach((c, i) => {
      const top = ob.z0 + potH;
      parts.body.push(new T.Matrix4().compose(P(c[0], c[1], ob.z0 + potH / 2), q0, new T.Vector3(r, potH, r)));
      parts.rim.push(new T.Matrix4().compose(P(c[0], c[1], top - 0.03), flat, new T.Vector3(r, r, r)));
      parts.soil.push(new T.Matrix4().compose(P(c[0], c[1], top - 0.06), up, new T.Vector3(r * 0.9, r * 0.9, 1)));
      const balls = [[0, 0, plantH * 0.55, r * 0.72]];
      for (let k = 0; k < 4; k++) { const a = k * Math.PI / 2 + i * 0.7; balls.push([Math.cos(a) * r * 0.42, Math.sin(a) * r * 0.42, plantH * 0.32, r * 0.5]); }
      for (const [dx, dy, dz, rr] of balls) {
        const sy = Math.max(0.8, Math.min(1.6, plantH / (2 * rr)));
        parts.leaf.push(new T.Matrix4().compose(P(c[0] + dx, c[1] + dy, top + dz), q0, new T.Vector3(rr, rr * sy, rr)));
        parts.leafColor.push(greens[i % greens.length]);
      }
      if (i % 2 === 0) {
        parts.flower.push(new T.Matrix4().compose(P(c[0] + r * 0.2, c[1] - r * 0.15, top + plantH * 0.55 + r * 0.62), q0, new T.Vector3(r * 0.17, r * 0.17, r * 0.17)));
        parts.flowerColor.push(blooms[(i / 2) % blooms.length]);
      }
    });
    instanced(parts.body, mat(0xb8653a, { roughness: 0.85 }), new T.CylinderGeometry(0.98, 0.72, 1, 18));
    instanced(parts.rim, mat(0xa1552e, { roughness: 0.85 }), new T.TorusGeometry(0.95, 0.08, 6, 18));
    instanced(parts.soil, mat(0x4a3526, { roughness: 1 }), new T.CircleGeometry(1, 18));
    instanced(parts.leaf, mat(0xffffff, { roughness: 0.9 }), new T.IcosahedronGeometry(1, 1), parts.leafColor);
    instanced(parts.flower, mat(0xffffff, { roughness: 0.7 }), new T.IcosahedronGeometry(1, 1), parts.flowerColor);
  }
  function textSprite(text, color, size) {
    const c = document.createElement('canvas');
    c.width = 256; c.height = 128;
    const g = c.getContext('2d');
    g.font = '700 64px Inter, system-ui, sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.lineWidth = 10;
    g.strokeStyle = 'rgba(255,255,255,0.9)';
    g.strokeText(text, 128, 66);
    g.fillStyle = color;
    g.fillText(text, 128, 66);
    const tex = new T.CanvasTexture(c);
    tex.colorSpace = T.SRGBColorSpace;
    const s = new T.Sprite(new T.SpriteMaterial({ map: tex, depthWrite: false }));
    s.scale.set(size * 2, size, 1);
    return s;
  }

  function newGroup(key, ref, bx, kind) {
    const g = new T.Group();
    g.userData.ref = ref;
    g.matrixAutoUpdate = false;
    world.add(g);
    if (key) groups.set(key, { group: g, box: bx, kind, deps: [] });
    return g;
  }
  const slotMatrix = (s, thick, lift) => {
    const c = s.corners.map((p) => P(p[0], p[1], p[2]));
    const ctr = new T.Vector3().add(c[0]).add(c[1]).add(c[2]).add(c[3]).multiplyScalar(0.25);
    const x = new T.Vector3().subVectors(c[1], c[0]), y = new T.Vector3().subVectors(c[3], c[0]);
    const lx = x.length(), ly = y.length();
    x.normalize(); y.normalize();
    let z = new T.Vector3().crossVectors(x, y);
    if (z.y < 0) { x.negate(); z = new T.Vector3().crossVectors(x, y); }
    return new T.Matrix4().makeBasis(x.multiplyScalar(lx), y.multiplyScalar(ly), z.clone().multiplyScalar(thick)).setPosition(ctr.addScaledVector(z, lift));
  };

  /* Build the scene from an evaluated plan. opts.free: also show the spots a panel can go (Panels mode). */
  function update(r, plan, settings, opts) {
    if (!V.ok) return;
    const S3 = settings || {};
    showFree = !!(opts && opts.free);
    const key = PN.geometryKey(plan, settings) + '#' + (r.selected || []).map((s) => s.id).join(',') + '#' + (S3.supports3d === false ? 'nosup' : '') + (plan.panels.material || '') + (showFree ? 'F' : '');
    if (key === buildKey && sc === r.scene) return;
    buildKey = key;
    res = r;
    sc = r.scene;
    clear(world);
    groups.clear();
    blockers = [];
    floors = [];
    panelMesh = freeMesh = scoreMesh = null;
    freeIds = [];
    if (!sc || !(sc.a > 0 && sc.b > 0)) { request(); return; }
    const outer = sc.outerPoly;
    const ob = G.bbox(outer);
    H0 = sc.houseH || 10;
    cx = (ob[0] + ob[2]) / 2;
    cz = (ob[1] + ob[3]) / 2;
    let ext = ob.slice();
    for (const it of sc.around) {
      const bb = it.poly ? G.bbox(it.poly) : null;
      if (bb) ext = [Math.min(ext[0], Math.max(bb[0], ob[0] - 30)), Math.min(ext[1], Math.max(bb[1], ob[1] - 30)), Math.max(ext[2], Math.min(bb[2], ob[2] + 30)), Math.max(ext[3], Math.min(bb[3], ob[3] + 30))];
    }
    maxDim = Math.max(ob[2] - ob[0], ob[3] - ob[1], ext[2] - ext[0], ext[3] - ext[1]);
    floors = [{ poly: outer, y: H0 }];
    for (const pr of sc.prisms) if (pr.z1 > 0.05) floors.push({ poly: pr.poly, y: H0 + pr.z1 });
    for (const it of sc.around) if (it.kind === 'building' && it.poly && it.top != null) floors.push({ poly: it.poly, y: Math.max(0, H0 + it.top) });

    // the ground, the house, its parapet, the gate, the compass ring
    baseG = cur = newGroup(null, { kind: 'base' });
    const ground = new T.Mesh(new T.PlaneGeometry(1600, 1600), mat(COL.ground, { roughness: 1 }));
    ground.rotation.x = -Math.PI / 2;
    ground.receiveShadow = true;
    ground.userData.part = 'ground';
    cur.add(ground);
    const body = prism(outer, -H0, 0, mat(COL.wall), mat(COL.roof));
    body.userData.part = 'house';
    blockers.push(body);
    if (sc.gate && sc.gate.p) {
      const g = sc.gate, pt = sc.pt || 0;
      const gw = Math.min(g.width, 4), gh = Math.min(7, Math.max(3, H0 * 0.7));
      const door = shade(new T.Mesh(new T.BoxGeometry(gw, gh, 0.3), mat(COL.gate, { roughness: 0.7 })));
      door.position.copy(P(g.p[0] + g.n[0] * (pt + 0.12), g.p[1] + g.n[1] * (pt + 0.12), -H0 + gh / 2));
      door.rotation.y = -Math.atan2(g.t[1], g.t[0]);
      cur.add(door);
      const stp = new T.Mesh(new T.BoxGeometry(gw + 1.5, 0.25, 2.2), mat(COL.parapet));
      stp.position.copy(P(g.p[0] + g.n[0] * (pt + 1.3), g.p[1] + g.n[1] * (pt + 1.3), -H0 + 0.12));
      stp.rotation.y = -Math.atan2(g.t[1], g.t[0]);
      stp.receiveShadow = true;
      cur.add(stp);
    }
    for (const pr of sc.prisms) if (pr.kind === 'parapet' && !pr.ref) { const m = prism(pr.poly, pr.z0, pr.z1, mat(COL.parapet), mat(COL.parapet)); m.userData.part = 'parapet'; blockers.push(m); }
    const R = maxDim / 2 + 18;
    const ring = new T.Mesh(new T.RingGeometry(R - 0.35, R + 0.35, 96), new T.MeshBasicMaterial({ color: COL.ring, transparent: true, opacity: 0.55, side: T.DoubleSide }));
    ring.rotation.x = -Math.PI / 2;
    ring.position.set(0, 0.05, 0);
    ring.userData.noHit = true;
    cur.add(ring);
    if (sc.aFaces != null)
      for (const [name, bear] of [['N', 0], ['E', 90], ['S', 180], ['W', 270]]) {
        const d = M.bearingVec(bear, sc.aFaces);
        const s = textSprite(name, name === 'N' ? '#1B5E20' : '#44544A', 5);
        s.position.set(d[0] * (R + 5), 2.6, d[1] * (R + 5));
        cur.add(s);
      }

    // rooms and things: one group each
    for (const o of sc.obstacles) {
      cur = newGroup('ob:' + o.id, { kind: 'ob', id: o.id }, { x: o.x, y: o.y, l: o.l, w: o.w, z0: o.z0, h: Math.max(0, o.z1 - o.z0) }, 'ob');
      if (o.block) {
        const wc = o.type === 'floor' ? COL.floorWall : COL.stairWall;
        blockers.push(o.shaped ? prism(o.poly, o.z0, o.z1, mat(wc), mat(COL.roof)) : box(o.x, o.y, o.x + o.l, o.y + o.w, o.z0, o.z1, roomMats(wc, COL.roof)));
        if (o.reach) blockers.push(prism(o.reach, o.z1 - 0.35, o.z1, mat(COL.parapet), mat(COL.roof)));
        for (const pr of sc.prisms) if (pr.kind === 'parapet' && pr.ref === o.id) blockers.push(prism(pr.poly, pr.z0, pr.z1, mat(COL.parapet), mat(COL.parapet)));
      } else if (o.T.cut) {
        const cm = o.T.keep ? mat(COL.keep, { transparent: true, opacity: 0.45 }) : mat(COL.open);
        const m = o.shaped ? prism(o.poly, o.z0 + 0.01, o.z0 + 0.06, cm, cm) : box(o.x, o.y, o.x + o.l, o.y + o.w, o.z0 + 0.01, o.z0 + 0.06, cm);
        m.castShadow = false;
      } else if (o.shed) shed3d(o);
      else if (o.pots) pots3d(o);
      else if (o.round) {
        const rr = o.l / 2;
        const m = shade(new T.Mesh(new T.CylinderGeometry(rr, rr, o.h, 28), mat(COL.tank, { roughness: 0.6 })));
        m.position.copy(P(o.x + rr, o.y + rr, o.z0 + o.h / 2));
        cur.add(m);
        const lid = shade(new T.Mesh(new T.CylinderGeometry(rr * 0.32, rr * 0.36, 0.25, 20), mat(0x3a4045, { roughness: 0.6 })));
        lid.position.copy(P(o.x + rr, o.y + rr, o.z1 + 0.12));
        cur.add(lid);
      } else {
        const color = o.type === 'tanksq' ? COL.tank : o.type === 'ac' ? COL.ac : o.type === 'heater' ? COL.heater : COL.other;
        box(o.x, o.y, o.x + o.l, o.y + o.w, o.z0, o.z1, mat(color));
      }
    }
    // what stands on a room moves with it
    for (const o of sc.obstacles) {
      let hst = o.host, guard = 0;
      while (hst && hst !== 'main' && guard++ < 9) {
        const g = groups.get('ob:' + hst);
        if (g) g.deps.push('ob:' + o.id);
        const up = sc.obstacles.find((x) => x.id === hst);
        hst = up ? up.host : null;
      }
    }

    // neighbours and trees
    for (const it of sc.around) {
      if (it.top == null || !it.poly) continue;
      const bb = G.bbox(it.poly);
      cur = newGroup('ar:' + it.id, { kind: 'ar', id: it.id }, { x: bb[0], y: bb[1], l: bb[2] - bb[0], w: bb[3] - bb[1], z0: -H0, h: Math.max(0.5, it.top + H0) }, 'ar');
      if (it.kind === 'building') {
        const nb = prism(it.poly, -H0, Math.max(-H0 + 0.5, it.top), mat(COL.house), mat(COL.houseRoof));
        blockers.push(nb);
        cur.add(new T.LineSegments(new T.EdgesGeometry(nb.geometry, 25), new T.LineBasicMaterial({ color: COL.houseEdge })));
      } else {
        const rr = it.r, top = it.top, trunkTop = top - rr * 1.2;
        const trunk = shade(new T.Mesh(new T.CylinderGeometry(Math.max(0.35, rr * 0.06), Math.max(0.45, rr * 0.08), Math.max(1, trunkTop + H0), 12), mat(COL.trunk)));
        trunk.position.copy(P(it.center[0], it.center[1], (trunkTop - H0) / 2));
        cur.add(trunk);
        const crown = shade(new T.Mesh(new T.SphereGeometry(rr, 24, 16), mat(COL.canopy)));
        crown.scale.set(1, 0.85, 1);
        crown.position.copy(P(it.center[0], it.center[1], top - rr * 0.85));
        cur.add(crown);
      }
    }

    // the solar: panels, then the structures under them
    solarG = cur = newGroup(null, { kind: 'solar' });
    const sel = r.selected || [];
    if (sel.length || (showFree && sc.slots && sc.slots.length)) {
      const landscape = sc.cross > sc.slope;
      const face = new T.MeshStandardMaterial({ map: panelTexture(landscape), roughness: 0.32, metalness: 0.2 });
      const side = mat(COL.frame, { metalness: 0.5, roughness: 0.5 });
      const backM = mat(COL.back, { emissive: 0x4a4d50 });
      const mats = sel.map((s) => slotMatrix(s, 0.13, 0.07));
      panelMesh = instanced(mats, [side, side, side, side, face, backM]);
      if (panelMesh) panelMesh.userData.part = 'panels';
      if (r.perPanel && mats.length) {
        const over = mats.map((m) => { const q = m.clone(), e = q.elements; e[12] += e[8] * 0.6; e[13] += e[9] * 0.6; e[14] += e[10] * 0.6; return q; });
        const sm = new T.InstancedMesh(new T.BoxGeometry(1, 1, 0.3), new T.MeshBasicMaterial({ transparent: true, opacity: 0.62, depthWrite: false }), over.length);
        over.forEach((m, i) => sm.setMatrixAt(i, m));
        sel.forEach((sl, i) => { const pp = r.perPanel[sl.id]; sm.setColorAt(i, new T.Color(scoreColor(pp ? 1 - pp.loss : 1))); });
        sm.instanceMatrix.needsUpdate = true;
        if (sm.instanceColor) sm.instanceColor.needsUpdate = true;
        sm.visible = showScore;
        sm.castShadow = false;
        sm.userData.noHit = true;
        cur.add(sm);
        scoreMesh = sm;
      }
      // the spots a panel can still go: light sheets at the panel's place, to tap
      if (showFree) {
        const ids = r.selectedIds || new Set();
        const free = sc.slots.filter((s) => !ids.has(s.id));
        freeIds = free.map((s) => s.id);
        if (free.length) {
          const fm = new T.InstancedMesh(new T.BoxGeometry(0.94, 0.94, 1), new T.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.42, depthWrite: false }), free.length);
          free.forEach((s, i) => fm.setMatrixAt(i, slotMatrix(s, 0.05, 0.05)));
          fm.instanceMatrix.needsUpdate = true;
          fm.computeBoundingSphere();
          fm.userData.part = 'free';
          cur.add(fm);
          freeMesh = fm;
        }
      }
      if (sel.length) {
        // hot dip galvanised steel is a duller grey than plain GI
        const hdg = plan.panels.material === 'hdg';
        const steel = mat(hdg ? COL.hdg : COL.steel, { metalness: hdg ? 0.3 : 0.45, roughness: hdg ? 0.75 : 0.55 });
        beams = [];
        const civil = [];
        const u = sc.u, f = sc.f;
        const xy = (uu, vv) => [uu * u[0] + vv * f[0], uu * u[1] + vv * f[1]];
        const PG = M.PANEL_GAP || 0.066;
        for (const st of PN.structuresOf(r)) {
          const rz = (vv) => st.zF + ((st.vLow - vv) / sc.depth) * (st.zB - st.zF) - 0.12;
          const foot = (leg) => leg.base + leg.civil;
          for (const pr of st.pairs) {
            for (const leg of [pr.F, pr.B, pr.M]) {
              if (!leg) continue;
              if (leg.civil > 0.05) civil.push(new T.Matrix4().compose(P(leg.x, leg.y, leg.base + leg.civil / 2), new T.Quaternion(), new T.Vector3(1, leg.civil, 1)));
              beam(P(leg.x, leg.y, foot(leg)), P(leg.x, leg.y, leg.top), 0.22);
            }
            const ra = xy(pr.u, st.vLow), rb = xy(pr.u, st.vHigh);
            beam(P(ra[0], ra[1], rz(st.vLow)), P(rb[0], rb[1], rz(st.vHigh)), 0.18);
            if (pr.same && !pr.M && S3.supports3d !== false) {
              if (sc.depth > 9) {
                const vm = (st.vLow + st.vHigh) / 2, mp = xy(pr.u, vm), top = P(mp[0], mp[1], rz(vm) - 0.08);
                beam(P(pr.F.x, pr.F.y, foot(pr.F) + 0.15), top, 0.14);
                beam(P(pr.B.x, pr.B.y, foot(pr.B) + 0.15), top, 0.14);
              } else beam(P(pr.B.x, pr.B.y, foot(pr.B) + 0.15), P(pr.F.x, pr.F.y, pr.F.top - 0.1), 0.12);
            }
          }
          for (let i = 0; S3.supports3d !== false && i + 1 < st.pairs.length; i++) {
            const a = st.pairs[i].B, b = st.pairs[i + 1].B;
            if (Math.abs(a.base - b.base) > 1e-6) continue;
            const lo = i % 2 ? b : a, hi = i % 2 ? a : b;
            beam(P(lo.x, lo.y, foot(lo) + 0.15), P(hi.x, hi.y, hi.base + (hi.top - hi.base) * 0.85), 0.12);
          }
          const high = sc.high || 1, cosT = Math.cos(sc.tilt || 0);
          for (let k = 0; k < high; k++)
            for (const fr of [0.22, 0.78]) {
              const vv = st.vLow - (k * (sc.slope + PG) + fr * sc.slope) * cosT;
              const pa = xy(st.u0 - 0.1, vv), pb = xy(st.u1 + 0.1, vv), zz = rz(vv) + 0.06;
              beam(P(pa[0], pa[1], zz), P(pb[0], pb[1], zz), 0.14);
            }
        }
        const cv = instanced(civil, mat(COL.civil, { roughness: 1 }));
        if (cv) cv.userData.part = 'structure';
        const bm = instanced(beams, steel);
        if (bm) bm.userData.part = 'structure';
        beams = [];
      }
    }
    cur = null;
    placePicture();
    if (selKey) { const k = selKey; selKey = null; select(k); }
    if (plan.id !== planId) { planId = plan.id; resetView(); }
    request();
  }
  function scoreColor(v) {
    const t = Math.max(0, Math.min(1, (v - 0.7) / 0.28));
    return 'hsl(' + (2 + t * 118).toFixed(0) + ', 72%, 46%)';
  }
  function setScore(on) { showScore = !!on; if (scoreMesh) scoreMesh.visible = showScore; request(); }

  /* ---------- the cameras ---------- */
  /* wide: far enough to see the neighbours and trees too (the Around tab). */
  function resetView(wide) {
    if (!V.ok || !sc || !(sc.a > 0)) return;
    anim = null;
    wantR = null;
    const f = sc.f || [0, -1];
    const cands = [32, -32].map((d) => {
      const ang = (d * Math.PI) / 180;
      const dx = f[0] * Math.cos(ang) - f[1] * Math.sin(ang), dz = f[0] * Math.sin(ang) + f[1] * Math.cos(ang);
      let block = 0;
      for (const it of sc.around) {
        if (it.kind !== 'building' || it.top == null || it.top <= 0) continue;
        const bb = G.bbox(it.poly);
        const ex = (bb[0] + bb[2]) / 2 - cx, ez = (bb[1] + bb[3]) / 2 - cz, len = Math.hypot(ex, ez) || 1;
        if ((ex * dx + ez * dz) / len > Math.cos(Math.PI / 3)) block += it.top;
      }
      return { dx, dz, block };
    });
    const pick = cands[1].block < cands[0].block ? cands[1] : cands[0];
    // far enough to see the whole house on a tall phone screen
    // the shape of the view as it is laid out now (the tray under it may just have changed)
    const aspect = Math.max(0.2, el.clientWidth / Math.max(10, el.clientHeight));
    const vf = (camP.fov * Math.PI) / 180, hf = 2 * Math.atan(Math.tan(vf / 2) * aspect);
    // our own house fills the width; the neighbours are a pinch away
    const own = wide ? Math.max(maxDim * 1.15, Math.hypot(sc.a, sc.b)) : Math.hypot(sc.a + 2 * (sc.pt || 0), sc.b + 2 * (sc.pt || 0));
    const dist = Math.max((own * 0.56 + 3) / Math.tan(hf / 2), (own * 0.4 + H0 * 0.5 + 6) / Math.tan(vf / 2));
    const elv = (30 * Math.PI) / 180;
    ctlP.target.set(0, H0 * 0.8, 0);
    camP.position.set(pick.dx * Math.cos(elv) * dist, H0 * 0.8 + Math.sin(elv) * dist, pick.dz * Math.cos(elv) * dist);
    ctlP.update();
    orthoHalf = wide ? maxDim / 2 + 8 : Math.max(sc.a, sc.b) / 2 + (sc.pt || 0) + 9;
    fitOrtho();
    camO.zoom = 1;
    ctlO.target.set(0, 0, 0);
    camO.position.set(0, 1200, 0.001);
    camO.updateProjectionMatrix();
    ctlO.update();
    request();
  }
  function setMode(m) {
    mode = m === 'top' ? 'top' : '3d';
    ctlP.enabled = mode === '3d';
    ctlO.enabled = mode === 'top';
    camera = mode === 'top' ? camO : camP;
    controls = mode === 'top' ? ctlO : ctlP;
    anim = null;
    // the sun and its path belong to the 3D view; from straight above they would sit on the roof
    pathGroup.visible = mode === '3d';
    sunMesh.visible = sunUp && mode === '3d';
    placePicture();
    request();
  }
  const setControls = (on) => { if (controls) controls.enabled = !!on; };

  /* ---------- the sun ---------- */
  let pathKey = '', sunUp = false;
  function setTime(plan, settings, month, day, hours, showShadows) {
    if (!V.ok || !sc) return;
    if (!sc.loc || sc.aFaces == null) {
      // no direction yet: plain daylight from above, no sun to show
      sunLight.visible = true;
      sunLight.castShadow = showShadows !== false;
      sunLight.intensity = 2.2;
      hemi.intensity = 1.2;
      sunLight.target.position.set(0, H0, 0);
      sunLight.position.set(120, H0 + 380, -90);
      shadowBox();
      sunUp = false;
      sunMesh.visible = false;
      clear(pathGroup);
      pathKey = '';
      scene.background = new T.Color(0xcfe5fb);
      request();
      return;
    }
    const p = SUN.at(sc.loc, SH.YEAR, month, day, hours);
    const s = SH.sunVec(p, sc.aFaces);
    const dir = new T.Vector3(s[0], s[2], s[1]).normalize();
    const R = maxDim * 1.25 + 80;
    const up = p.el > 0;
    sunLight.visible = up;
    sunLight.castShadow = up && showShadows !== false;
    const k = Math.max(0, Math.min(1, Math.sin((p.el * Math.PI) / 180) * 2.2));
    sunLight.intensity = 2.8 * k;
    hemi.intensity = up ? 0.75 + 0.55 * k : 0.35;
    const target = new T.Vector3(0, H0, 0);
    sunLight.target.position.copy(target);
    sunLight.position.copy(target).addScaledVector(dir, 400);
    shadowBox();
    sunUp = up;
    sunMesh.visible = up && mode === '3d';
    sunMesh.position.copy(dir.clone().multiplyScalar(R));
    const warm = new T.Color(0xf6d6ad), blue = new T.Color(0xcfe5fb), night = new T.Color(0x1d2a45);
    scene.background = up ? warm.clone().lerp(blue, Math.min(1, Math.max(0, (p.el - 3) / 22))) : night;
    const pk = [month, day, sc.aFaces, sc.loc.lat, sc.loc.lon, R.toFixed(1)].join(',');
    if (pk !== pathKey) {
      pathKey = pk;
      clear(pathGroup);
      const pts = [];
      for (let h = 4; h <= 21; h += 1 / 6) {
        const q = SUN.at(sc.loc, SH.YEAR, month, day, h);
        if (q.el <= 0) continue;
        const v = SH.sunVec(q, sc.aFaces);
        pts.push(new T.Vector3(v[0], v[2], v[1]).normalize().multiplyScalar(R));
      }
      if (pts.length > 1) {
        const line = new T.Line(new T.BufferGeometry().setFromPoints(pts), new T.LineDashedMaterial({ color: COL.path, dashSize: 4, gapSize: 3 }));
        line.computeLineDistances();
        pathGroup.add(line);
      }
      for (const h of [9, 12, 15]) {
        const q = SUN.at(sc.loc, SH.YEAR, month, day, h);
        if (q.el <= 0) continue;
        const v = SH.sunVec(q, sc.aFaces);
        const pos = new T.Vector3(v[0], v[2], v[1]).normalize().multiplyScalar(R);
        const dot = new T.Mesh(new T.SphereGeometry(1.3, 12, 8), new T.MeshBasicMaterial({ color: COL.path }));
        dot.position.copy(pos);
        pathGroup.add(dot);
        const lab = textSprite(h === 12 ? '12 pm' : h < 12 ? h + ' am' : h - 12 + ' pm', '#9A6400', 4.5);
        lab.position.copy(pos).add(new T.Vector3(0, 5, 0));
        pathGroup.add(lab);
      }
    }
    request();
  }
  function shadowBox() {
    const half = maxDim / 2 + 60, cam = sunLight.shadow.camera;
    cam.left = -half; cam.right = half; cam.top = half; cam.bottom = -half;
    cam.near = 50; cam.far = 900;
    cam.updateProjectionMatrix();
  }

  /* ---------- the roof picture (a map screenshot) under the model ----------
     pic: { w, h, ppf, ox, oy, rot }: a picture pixel (px, py) is at roof point
     (ox, oy) + turn(rot) of (px, py) / ppf. In 3D it lies on the ground; in Top it is drawn over
     the model, see-through, so the outline and the things can be set against it. */
  let picMesh = null, picInfo = null, picOver = true;
  function setPicture(source, pic) {
    if (!V.ok) return;
    clear(picGroup);
    picMesh = null;
    picInfo = pic && source ? Object.assign({}, pic) : null;
    if (picInfo) {
      const tex = new T.Texture(source);
      tex.colorSpace = T.SRGBColorSpace;
      tex.anisotropy = 4;
      tex.needsUpdate = true;
      picMesh = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: tex, transparent: true }));
      picMesh.rotation.order = 'YXZ';
      picMesh.userData.noHit = true;
      picGroup.add(picMesh);
    }
    placePicture();
    request();
  }
  function movePicture(pic) { if (picInfo) { Object.assign(picInfo, pic); placePicture(); request(); } }
  function placePicture() {
    if (!picMesh || !picInfo) return;
    const p = picInfo, a = ((p.rot || 0) * Math.PI) / 180;
    const wf = p.w / p.ppf, hf = p.h / p.ppf;
    const mx = wf / 2, my = hf / 2;
    const c = [p.ox + mx * Math.cos(a) - my * Math.sin(a), p.oy + mx * Math.sin(a) + my * Math.cos(a)];
    const top = mode === 'top' && picOver;
    picMesh.visible = p.show !== false || blank;
    picMesh.scale.set(wf, hf, 1);
    picMesh.rotation.set(-Math.PI / 2, -a, 0);
    picMesh.position.set(c[0] - cx, top ? 900 : 0.06, c[1] - cz);
    picMesh.material.opacity = top && !blank ? (p.alpha != null ? p.alpha : 0.55) : 1;
    picMesh.material.depthTest = !top;
    picMesh.material.depthWrite = !top;
    picMesh.renderOrder = top ? 50 : 0;
  }
  const setPictureOver = (on) => { picOver = !!on; placePicture(); request(); };
  /* A clean sheet to draw the roof outline on: the model is put away, the picture is shown in
     full (or a grid of 5 ft squares when there is none) and the Top view is fitted to it. */
  let blank = false, grid = null;
  function setBlank(on) {
    blank = !!on;
    world.visible = !blank;
    const pic = picMesh && picInfo;
    if (blank && !grid) {
      grid = new T.GridHelper(600, 120, 0x8e98a3, 0xc3cad3);
      grid.position.y = 0.03;
      scene.add(grid);
    }
    if (grid) grid.visible = blank && !pic;
    placePicture();
    if (blank) {
      if (pic) {
        const wf = picInfo.w / picInfo.ppf, hf = picInfo.h / picInfo.ppf;
        orthoHalf = Math.min(wf, hf) / 2 + 2;
        ctlO.target.set(picMesh.position.x, 0, picMesh.position.z);
        camO.position.set(picMesh.position.x, 1200, picMesh.position.z + 0.001);
      } else {
        orthoHalf = Math.max(34, maxDim / 2 + 14);
        ctlO.target.set(0, 0, 0);
        camO.position.set(0, 1200, 0.001);
      }
      camO.zoom = 1;
      fitOrtho();
      ctlO.update();
    }
    request();
  }

  /* ---------- picking, dragging, measuring on the screen ---------- */
  /* What is under a point of the screen: { kind, id, point (roof frame [x, y, z]) }.
     kind: 'ob', 'ar', 'panel', 'slot', 'structure', 'roof', 'parapet', 'house', 'ground'. */
  function pick(x, y, skipKey) {
    // skipKey: a thing being dragged (and what stands on it) is looked through
    // 'solar': the panels and their structure are looked through (to pick a thing under them)
    let skip = null;
    const se = skipKey && skipKey !== 'solar' ? groups.get(skipKey) : null;
    if (skipKey === 'solar' && solarG) skip = new Set([solarG]);
    if (se) { skip = new Set([se.group]); for (const k of se.deps) { const d = groups.get(k); if (d) skip.add(d.group); } }
    const h = hitAt(x, y, skip);
    if (!h) return null;
    const pt = [h.point.x + cx, h.point.z + cz, h.point.y - H0];
    let g = h.object;
    while (g && !(g.userData && g.userData.ref)) g = g.parent;
    const ref = g ? g.userData.ref : { kind: 'base' };
    const part = h.object.userData.part;
    if (ref.kind === 'solar') {
      if (part === 'panels' && h.instanceId != null && res.selected[h.instanceId]) return { kind: 'panel', id: res.selected[h.instanceId].id, point: pt };
      if (part === 'free' && h.instanceId != null) return { kind: 'slot', id: freeIds[h.instanceId], point: pt };
      return { kind: 'structure', point: pt };
    }
    if (ref.kind === 'base') return { kind: part === 'house' ? (Math.abs(pt[2]) < 0.05 ? 'roof' : 'house') : part || 'ground', point: pt };
    return { kind: ref.kind, id: ref.id, point: pt };
  }
  /* Where the line from the eye through a screen point meets the level z of the roof frame. */
  function rayToLevel(x, y, z) {
    const r = ray(x, y).ray, Y = z + H0;
    if (Math.abs(r.direction.y) < 1e-6) return null;
    const t = (Y - r.origin.y) / r.direction.y;
    if (t <= 0) return null;
    return [r.origin.x + r.direction.x * t + cx, r.origin.z + r.direction.z * t + cz];
  }
  /* A roof frame point on the screen: [x, y, in front of the camera] in CSS pixels of the view. */
  function toScreen(x, y, z) {
    const v = P(x, y, z).project(camera), r = renderer.domElement.getBoundingClientRect();
    return [((v.x + 1) / 2) * r.width, ((1 - v.y) / 2) * r.height, v.z > -1 && v.z < 1];
  }
  /* Screen pixels one foot straight up covers at a roof point (0 in the Top view). */
  function upScale(x, y, z) {
    const a = toScreen(x, y, z), b = toScreen(x, y, z + 1);
    return a[1] - b[1];
  }

  /* A thing shown at another place or size while a finger moves it: box { x, y, l, w, z0, h } in
     the roof frame. What stands on it moves with it. Nothing changes in the plan until the drop. */
  function morph(key, bx) {
    const e = groups.get(key);
    if (!e) return;
    const o = e.box;
    const sx = o.l > 0.01 ? bx.l / o.l : 1, sz = o.w > 0.01 ? bx.w / o.w : 1, sy = o.h > 0.05 && bx.h > 0.05 ? bx.h / o.h : 1;
    const m = new T.Matrix4().makeTranslation(bx.x - cx, bx.z0 + H0, bx.y - cz)
      .multiply(new T.Matrix4().makeScale(sx, sy, sz))
      .multiply(new T.Matrix4().makeTranslation(-(o.x - cx), -(o.z0 + H0), -(o.y - cz)));
    e.group.matrix.copy(m);
    e.group.matrixWorldNeedsUpdate = true;
    // things on it: carried along, and lifted when it gets taller
    const dx = bx.x - o.x, dy = bx.y - o.y, dz = bx.z0 + bx.h - (o.z0 + o.h);
    for (const dk of e.deps) {
      const d = groups.get(dk);
      if (!d) continue;
      d.group.matrix.makeTranslation(dx, dz, dy);
      d.group.matrixWorldNeedsUpdate = true;
    }
    if (selBox && selKey === key) placeSelBox(bx);
    request();
  }
  /* The whole solar shown moved by (dx, dy) feet of the roof frame; ok false tints it red. */
  function moveSolar(dx, dy, ok) {
    if (!solarG) return;
    solarG.matrix.makeTranslation(dx, 0, dy);
    solarG.matrixWorldNeedsUpdate = true;
    tint(solarG, ok === false ? 0x8e1f18 : 0, ok === false ? 0.55 : 0);
    request();
  }
  function tint(g, color, k) {
    g.traverse((o) => {
      const ms = o.material ? (Array.isArray(o.material) ? o.material : [o.material]) : [];
      for (const m of ms) {
        if (!m.emissive) continue;
        if (m.userData.em0 == null) m.userData.em0 = m.emissive.getHex();
        m.emissive.setHex(k ? color : m.userData.em0);
        m.emissiveIntensity = k ? k : 1;
      }
    });
  }
  /* The picked thing: a green tint and a thin green box round it. */
  function select(key) {
    if (selKey && groups.get(selKey)) tint(groups.get(selKey).group, 0, 0);
    if (selBox) { selBox.parent && selBox.parent.remove(selBox); selBox.geometry.dispose(); selBox.material.dispose(); selBox = null; }
    selKey = key || null;
    const e = selKey ? groups.get(selKey) : null;
    if (e) {
      tint(e.group, 0x1f6f2a, 0.38);
      selBox = new T.LineSegments(new T.EdgesGeometry(new T.BoxGeometry(1, 1, 1)), new T.LineBasicMaterial({ color: COL.pick, depthTest: false, transparent: true }));
      selBox.renderOrder = 60;
      scene.add(selBox);
      placeSelBox(e.box);
    }
    request();
  }
  function placeSelBox(b) {
    const hh = Math.max(0.15, b.h);
    selBox.scale.set(b.l + 0.12, hh + 0.12, b.w + 0.12);
    selBox.position.set(b.x + b.l / 2 - cx, b.z0 + H0 + hh / 2, b.y + b.w / 2 - cz);
  }
  const boxOf = (key) => { const e = groups.get(key); return e ? Object.assign({}, e.box) : null; };
  /* Is the whole of a thing on the screen now? */
  function inView(key) {
    const e = groups.get(key);
    if (!e) return true;
    const b = e.box, w = el.clientWidth, h = el.clientHeight;
    for (const [x, y] of [[b.x, b.y], [b.x + b.l, b.y], [b.x + b.l, b.y + b.w], [b.x, b.y + b.w]]) {
      const s = toScreen(x, y, b.z0 + b.h);
      if (!s[2] || s[0] < 8 || s[0] > w - 8 || s[1] < 8 || s[1] > h - 8) return false;
    }
    return true;
  }

  /* One picture of the view as it is, for sharing (PNG data address). */
  function snapshot(w, h) {
    if (!V.ok) return null;
    const pr = renderer.getPixelRatio(), cw = el.clientWidth, ch = el.clientHeight;
    const hide = [selBox, freeMesh].filter(Boolean);
    hide.forEach((o) => (o.visible = false));
    renderer.setPixelRatio(1);
    renderer.setSize(w, h, false);
    camP.aspect = w / h; camP.updateProjectionMatrix();
    const keep = orthoHalf; fitOrthoFor(w, h);
    renderer.render(scene, camera);
    const url = renderer.domElement.toDataURL('image/png');
    hide.forEach((o) => (o.visible = true));
    renderer.setPixelRatio(pr);
    renderer.setSize(cw, ch);
    camP.aspect = cw / ch; camP.updateProjectionMatrix();
    orthoHalf = keep; fitOrtho();
    request();
    return url;
  }
  function fitOrthoFor(w, h) {
    const a = w / h, hh = a >= 1 ? orthoHalf : orthoHalf / a;
    camO.left = -hh * a; camO.right = hh * a; camO.top = hh; camO.bottom = -hh;
    camO.updateProjectionMatrix();
  }

  const info = () => ({ mode, H0, cx, cz, maxDim, groups: Array.from(groups.keys()), calls: renderer ? renderer.info.render.calls : 0, pos: camera.position.toArray(), target: controls.target.toArray() });
  Object.assign(V, {
    init, update, setTime, setMode, getMode: () => mode, resetView, request, setScore, setMotion, setControls, setPicture, movePicture, setPictureOver,
    pick, rayToLevel, toScreen, upScale, morph, moveSolar, select, boxOf, inView, snapshot, setPaused, scoreColor, info, glideTo, setBlank,
    centre: () => [cx, cz], hasPicture: () => !!picMesh, frames: () => frames,
    onFrame: (cb) => { frameCb = cb; }, doubleTap: true,
    rebuild: () => { buildKey = ''; },
  });
  RP.scene = V;
})(typeof globalThis !== 'undefined' ? globalThis : this);
