/* ST Green Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The 3D site. Every block and every table is its own group, built from the plan in metres
   (world X = x, Y = height, Z = -y). The sun lights it and throws real shadows; the view is drawn
   only when something changes. */
(function (root) {
  const RP = root.RP;
  const T = root.THREE;
  const SC = (RP.scene = { ok: false });
  if (!T) return;
  const G = RP.geo;

  let renderer, scene, el, sun, hemi, ground, world, overlay, picGroup = null, zoneGroup = null;
  let camera = null;
  const groups = new Map(); // 'b:id' / 't:id' -> group
  let pickables = [];
  let frames = 0, queued = false, paused = false, lastW = null;
  const listeners = [];
  const V = (x, y, z) => new T.Vector3(x / 1000, (z || 0) / 1000, -y / 1000);
  SC.V = V;

  /* ---------- materials ---------- */
  const mats = {};
  function mat(key, make) { if (!mats[key]) mats[key] = make(); return mats[key]; }
  const std = (color, o) => new T.MeshStandardMaterial(Object.assign({ color, roughness: 0.92, metalness: 0 }, o || {}));
  function canvasTex(w, h, draw, repeat) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    draw(c.getContext('2d'), w, h);
    const t = new T.CanvasTexture(c);
    t.colorSpace = T.SRGBColorSpace;
    if (repeat) { t.wrapS = t.wrapT = T.RepeatWrapping; }
    t.anisotropy = 4;
    return t;
  }
  function noiseTex(base, amp) {
    return canvasTex(128, 128, (g, w, h) => {
      g.fillStyle = base; g.fillRect(0, 0, w, h);
      const im = g.getImageData(0, 0, w, h);
      for (let i = 0; i < im.data.length; i += 4) { const n = (Math.random() - 0.5) * amp; im.data[i] += n; im.data[i + 1] += n; im.data[i + 2] += n; }
      g.putImageData(im, 0, 0);
    }, true);
  }
  function panelTex() {
    return canvasTex(256, 512, (g, w, h) => {
      g.fillStyle = '#C9CED4'; g.fillRect(0, 0, w, h);                 // the frame
      const f = 10;
      g.fillStyle = '#1B3460'; g.fillRect(f, f, w - 2 * f, h - 2 * f);  // the cells
      g.strokeStyle = 'rgba(160,185,220,.32)'; g.lineWidth = 1.4;
      for (let i = 1; i < 6; i++) { const x = f + ((w - 2 * f) * i) / 6; g.beginPath(); g.moveTo(x, f); g.lineTo(x, h - f); g.stroke(); }
      for (let j = 1; j < 12; j++) { const y = f + ((h - 2 * f) * j) / 12; g.beginPath(); g.moveTo(f, y); g.lineTo(w - f, y); g.stroke(); }
      g.strokeStyle = 'rgba(200,215,235,.18)'; g.lineWidth = 1;
      for (let i = 0; i < 6; i++) for (const k of [0.33, 0.66]) { const x = f + ((w - 2 * f) * (i + k)) / 6; g.beginPath(); g.moveTo(x, f); g.lineTo(x, h - f); g.stroke(); }
      g.fillStyle = 'rgba(255,255,255,.06)'; g.fillRect(f, f, (w - 2 * f) / 2, h - 2 * f);
    });
  }
  /* the same cells on white, for colouring a panel by its sun */
  function panelTexLight() {
    return canvasTex(128, 256, (g, w, h) => {
      g.fillStyle = '#E6E8EB'; g.fillRect(0, 0, w, h);
      const f = 5;
      g.fillStyle = '#FFFFFF'; g.fillRect(f, f, w - 2 * f, h - 2 * f);
      g.strokeStyle = 'rgba(0,0,0,.16)'; g.lineWidth = 1;
      for (let i = 1; i < 6; i++) { const x = f + ((w - 2 * f) * i) / 6; g.beginPath(); g.moveTo(x, f); g.lineTo(x, h - f); g.stroke(); }
      for (let j = 1; j < 12; j++) { const y = f + ((h - 2 * f) * j) / 12; g.beginPath(); g.moveTo(f, y); g.lineTo(w - f, y); g.stroke(); }
    });
  }
  function stripes(bg, fg, n, vertical) {
    return canvasTex(128, 128, (g, w, h) => {
      g.fillStyle = bg; g.fillRect(0, 0, w, h); g.fillStyle = fg;
      for (let i = 0; i < n; i++) { if (vertical) g.fillRect((i * w) / n, 0, w / n / 2, h); else g.fillRect(0, (i * h) / n, w, h / n / 2); }
    }, true);
  }
  function hatch(color) {
    return canvasTex(64, 64, (g, w, h) => {
      g.clearRect(0, 0, w, h); g.strokeStyle = color; g.lineWidth = 6;
      for (let i = -1; i < 3; i++) { g.beginPath(); g.moveTo(i * 32 - 4, h + 4); g.lineTo(i * 32 + h + 4, -4); g.stroke(); }
    }, true);
  }
  /* the tattar: an iron grill over the duct */
  function grill() {
    return canvasTex(64, 64, (g, w, h) => {
      g.clearRect(0, 0, w, h); g.strokeStyle = '#33383E'; g.lineWidth = 4;
      for (const k of [0, 0.5]) { g.beginPath(); g.moveTo(w * k + 2, 0); g.lineTo(w * k + 2, h); g.moveTo(0, h * k + 2); g.lineTo(w, h * k + 2); g.stroke(); }
    }, true);
  }
  function weave() {
    return canvasTex(64, 64, (g, w, h) => {
      g.fillStyle = '#C8A566'; g.fillRect(0, 0, w, h);
      g.fillStyle = 'rgba(120,85,40,.35)';
      for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) if ((i + j) % 2) g.fillRect(i * 8, j * 8, 8, 8);
    }, true);
  }
  function M() {
    return {
      wall: mat('wall', () => std('#EBDDC2', { map: noiseTex('#FFFFFF', 14) })),
      slab: mat('slab', () => std('#D8D1C1', { map: noiseTex('#FFFFFF', 18) })),
      coping: mat('coping', () => std('#CFC3AE')),
      nWall: mat('nWall', () => std('#C3C9CF', { map: noiseTex('#FFFFFF', 10) })),
      nSlab: mat('nSlab', () => std('#AEB6BE')),
      nCoping: mat('nCoping', () => std('#B5BCC3')),
      tank: mat('tank', () => std('#2B2F33', { roughness: 0.6 })),
      lid: mat('lid', () => std('#4A5058', { roughness: 0.6 })),
      steel: mat('steel', () => std('#9AA3AB', { roughness: 0.45, metalness: 0.55 })),
      hdg: mat('hdg', () => std('#7E878F', { roughness: 0.5, metalness: 0.6 })),
      zam: mat('zam', () => std('#A9B2B9', { roughness: 0.38, metalness: 0.6 })),
      gal: mat('gal', () => std('#C9D1D6', { roughness: 0.28, metalness: 0.7 })),
      glassSee: mat('glassSee', () => std('#FFFFFF', { map: panelTex(), roughness: 0.32, metalness: 0.15, transparent: true, opacity: 0.28, depthWrite: false })),
      civil: mat('civil', () => std('#BDB5A6')),
      ac: mat('ac', () => std('#E2E5E8', { roughness: 0.6 })),
      white: mat('white', () => std('#F2F2F0', { roughness: 0.7 })),
      tin: mat('tin', () => std('#B5BEC7', { map: stripes('#FFFFFF', '#D2D8DE', 16, true), roughness: 0.5, metalness: 0.3, side: T.DoubleSide })),
      mat: mat('mat', () => std('#FFFFFF', { map: weave(), side: T.DoubleSide })),
      pot: mat('pot', () => std('#B4653C')),
      leaf: mat('leaf', () => std('#5F8E48')),
      trunk: mat('trunk', () => std('#6B4A2F')),
      crown: mat('crown', () => std('#5E8C4A', { roughness: 1 })),
      crownThin: mat('crownThin', () => std('#7FA668', { roughness: 1, transparent: true, opacity: 0.72 })),
      glass: mat('glass', () => std('#FFFFFF', { map: panelTex(), roughness: 0.32, metalness: 0.15 })),
      back: mat('back', () => std('#EDEDEA', { roughness: 0.8 })),
      zone: mat('zone', () => new T.MeshBasicMaterial({ map: hatch('rgba(46,125,50,.8)'), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 })),
      grill: mat('grill', () => std('#FFFFFF', { map: grill(), transparent: true, alphaTest: 0.4, side: T.DoubleSide })),
      dark: mat('dark', () => std('#2A2A2A')),
      edge: mat('edge', () => new T.LineBasicMaterial({ color: 0x1c1c1e, transparent: true, opacity: 0.28 })),
      nEdge: mat('nEdge', () => new T.LineBasicMaterial({ color: 0x1c1c1e, transparent: true, opacity: 0.2 })),
      gold: mat('gold', () => new T.MeshBasicMaterial({ color: 0xf9b233, depthTest: false, transparent: true })),
      ok: mat('ok', () => new T.MeshBasicMaterial({ color: 0x2e7d32, transparent: true, opacity: 0.9, depthTest: false })),
      bad: mat('bad', () => new T.MeshBasicMaterial({ color: 0xc4261d, transparent: true, opacity: 0.9, depthTest: false })),
      okFill: mat('okFill', () => new T.MeshBasicMaterial({ color: 0x2e7d32, transparent: true, opacity: 0.16, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3 })),
      badFill: mat('badFill', () => new T.MeshBasicMaterial({ color: 0xc4261d, transparent: true, opacity: 0.22, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3 })),
      zoneLine: mat('zoneLine', () => new T.MeshBasicMaterial({ color: 0xf9b233, transparent: true, opacity: 0.35, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 })),
    };
  }

  /* ---------- geometry helpers ---------- */
  function shapeOf(poly, holes) {
    const s = new T.Shape(poly.map((p) => new T.Vector2(p[0] / 1000, p[1] / 1000)));
    for (const h of holes || []) s.holes.push(new T.Path(h.map((p) => new T.Vector2(p[0] / 1000, p[1] / 1000))));
    return s;
  }
  /* an upright extrusion of an outline from z0 to z1 (mm); groups: 0 the top and bottom, 1 the sides */
  function extrude(poly, z0, z1, holes) {
    const g = new T.ExtrudeGeometry(shapeOf(poly, holes), { depth: Math.max(0.002, (z1 - z0) / 1000), bevelEnabled: false, curveSegments: 4 });
    g.rotateX(-Math.PI / 2);
    g.translate(0, z0 / 1000, 0);
    return g;
  }
  function ring(outer, inner, z0, z1) { return extrude(outer, z0, z1, [inner]); }
  function flat(poly, z, holes) {
    const g = new T.ShapeGeometry(shapeOf(poly, holes));
    g.rotateX(-Math.PI / 2);
    g.translate(0, z / 1000, 0);
    // texture space in metres so a hatch keeps its size
    const uv = g.attributes.uv, pos = g.attributes.position;
    for (let i = 0; i < uv.count; i++) uv.setXY(i, pos.getX(i) * 2, -pos.getZ(i) * 2);
    return g;
  }
  /* a box from point a to point b (mm, 3D), w wide and t thick */
  function beam(a, b, w, t) {
    const A = V(a[0], a[1], a[2]), B = V(b[0], b[1], b[2]);
    const d = new T.Vector3().subVectors(B, A), len = d.length();
    const g = new T.BoxGeometry(len, t / 1000, w / 1000).toNonIndexed();
    const q = new T.Quaternion().setFromUnitVectors(new T.Vector3(1, 0, 0), d.normalize());
    g.applyMatrix4(new T.Matrix4().compose(A.clone().add(B).multiplyScalar(0.5), q, new T.Vector3(1, 1, 1)));
    g.deleteAttribute('uv');
    return g;
  }
  /* a stick from a to b (mm, 3D) that is not upright: w wide (level) and t deep (in the upright
     plane of the stick), the way a rafter or a purlin lies */
  function stick(a, b, w, t) {
    const A = V(a[0], a[1], a[2]), B = V(b[0], b[1], b[2]);
    const ex = new T.Vector3().subVectors(B, A), len = ex.length();
    ex.normalize();
    const ez = new T.Vector3().crossVectors(ex, new T.Vector3(0, 1, 0));
    if (ez.lengthSq() < 1e-8) return beam(a, b, w, t);
    ez.normalize();
    const ey = new T.Vector3().crossVectors(ez, ex);
    const g = new T.BoxGeometry(len, t / 1000, w / 1000).toNonIndexed();
    const mx = new T.Matrix4().makeBasis(ex, ey, ez);
    mx.setPosition(A.clone().add(B).multiplyScalar(0.5));
    g.applyMatrix4(mx);
    g.deleteAttribute('uv');
    return g;
  }
  function boxAt(x, y, z0, sx, sy, sz, a) {
    const g = new T.BoxGeometry(sx / 1000, sz / 1000, sy / 1000).toNonIndexed();
    g.rotateY(a || 0);
    g.translate(x / 1000, (z0 + sz / 2) / 1000, -y / 1000);
    g.deleteAttribute('uv');
    return g;
  }
  function merge(list) {
    let n = 0;
    for (const g of list) n += g.attributes.position.count;
    const pos = new Float32Array(n * 3), nor = new Float32Array(n * 3);
    let o = 0;
    for (const g of list) { pos.set(g.attributes.position.array, o * 3); nor.set(g.attributes.normal.array, o * 3); o += g.attributes.position.count; g.dispose(); }
    const out = new T.BufferGeometry();
    out.setAttribute('position', new T.BufferAttribute(pos, 3));
    out.setAttribute('normal', new T.BufferAttribute(nor, 3));
    return out;
  }
  function mesh(geo, m, cast) {
    const x = new T.Mesh(geo, m);
    x.castShadow = cast !== false; x.receiveShadow = true;
    return x;
  }
  function edges(geo, m) { const e = new T.LineSegments(new T.EdgesGeometry(geo, 25), m); e.raycast = () => {}; return e; }

  /* ---------- blocks ---------- */
  function blockGroup(w, W) {
    const m = M(), grp = new T.Group();
    grp.userData = { kind: 'block', id: w.id };
    const ours = w.own;
    const wallM = ours ? m.wall : m.nWall, slabM = ours ? m.slab : m.nSlab, copeM = ours ? m.coping : m.nCoping, edgeM = ours ? m.edge : m.nEdge;
    const add = (o) => { o.userData = { kind: 'block', id: w.id }; grp.add(o); return o; };
    const holes = (w.holes || []).map((h) => G.ccw(h.poly));
    if (w.shape === 'prism') {
      const k = w.kind;
      if (k === 'ac') {
        const g = extrude(w.poly, w.z0, w.z1); add(mesh(g, m.ac)); add(edges(g, edgeM));
      } else if (k === 'heater') heater(w, add, m);
      else if (k === 'pots') pots(w, add, m);
      else if (k === 'hoarding') {
        const g = extrude(w.poly, w.z0, w.z1); add(mesh(g, [m.white, m.white])); add(edges(g, edgeM));
        const c = w.c;
        for (const s of [-0.3, 0.3]) { const e = G.edge(w.poly, 0); const q = [c[0] + e.d[0] * s * e.len, c[1] + e.d[1] * s * e.len]; add(mesh(beam([q[0], q[1], w.base], [q[0], q[1], w.z0], 100, 100), m.steel)); }
      } else {
        const g = extrude(w.poly, w.z0, w.z1, holes);
        add(mesh(g, [slabM, wallM])); add(edges(g, edgeM));
        if (w.par && w.inner) {
          if (w.par.same !== false || w.inner.length !== w.poly.length) { const p = ring(w.poly, w.inner, w.z1, w.z1 + w.par.h); add(mesh(p, [copeM, wallM])); add(edges(p, edgeM)); }
          else {
            // each wall its own height; a wall runs on through the corner where its neighbour is lower or absent
            const n = w.poly.length, E = w.par.edges;
            for (let i = 0; i < n; i++) {
              if (!(E[i].h > 0)) continue;
              const e = G.edge(w.poly, i), t = E[i].t, pv = E[(i + n - 1) % n], nx = E[(i + 1) % n];
              const a = pv.h >= E[i].h ? w.inner[i] : [e.a[0] - e.n[0] * t, e.a[1] - e.n[1] * t];
              const b = nx.h > E[i].h ? w.inner[(i + 1) % n] : [e.b[0] - e.n[0] * t, e.b[1] - e.n[1] * t];
              const p = extrude(G.ccw([e.a, e.b, b, a]), w.z1, w.z1 + E[i].h);
              add(mesh(p, [copeM, wallM])); add(edges(p, edgeM));
            }
          }
        }
        // its chajjas: thin slabs out from the walls
        for (const c of (W && W.extra) || []) if (c.of === w.id) { const p = extrude(c.poly, c.z0, c.z1); add(mesh(p, [slabM, wallM])); add(edges(p, edgeM)); }
      }
    } else if (w.shape === 'round') {
      const r = (w.b.d || 1000) / 2000, h = w.h / 1000;
      if (w.kind === 'tank' || w.kind === 'stand' || w.kind === 'ohtank') {
        const c = new T.CylinderGeometry(r, r, h, 28);
        c.translate(w.c[0] / 1000, (w.z0 + w.h / 2) / 1000, -w.c[1] / 1000);
        add(mesh(c, m.tank));
        const lid = new T.CylinderGeometry(r * 0.42, r * 0.46, 0.08, 20);
        lid.translate(w.c[0] / 1000, w.z1 / 1000 + 0.04, -w.c[1] / 1000);
        add(mesh(lid, m.lid));
        for (const y of [0.25, 0.5, 0.75]) { const band = new T.TorusGeometry(r * 1.005, 0.012, 4, 28); band.rotateX(Math.PI / 2); band.translate(w.c[0] / 1000, (w.z0 + w.h * y) / 1000, -w.c[1] / 1000); add(mesh(band, m.lid, false)); }
        if (w.kind === 'stand' || (w.b.lift || 0) > 150) {
          const l = [];
          for (const a of [45, 135, 225, 315]) { const x = w.c[0] + Math.cos((a * Math.PI) / 180) * r * 900, y = w.c[1] + Math.sin((a * Math.PI) / 180) * r * 900; l.push(beam([x, y, w.base], [x, y, w.z0], Math.max(60, r * 140), Math.max(60, r * 140))); }
          l.push(boxAt(w.c[0], w.c[1], w.z0 - 60, r * 2200, r * 2200, 60));
          add(mesh(merge(l), m.steel));
        }
      } else if (w.kind === 'dish') {
        const pole = beam([w.c[0], w.c[1], w.z0], [w.c[0], w.c[1], w.z1 - 200], 50, 50);
        add(mesh(pole, m.steel));
        const d = new T.SphereGeometry(r, 20, 8, 0, Math.PI * 2, 0, 0.9);
        d.rotateX(Math.PI / 2.4);
        d.translate(w.c[0] / 1000, (w.z1 - r * 600) / 1000, -w.c[1] / 1000);
        add(mesh(d, m.white));
      } else {
        const c = new T.CylinderGeometry(r, r, h, 16);
        c.translate(w.c[0] / 1000, (w.z0 + w.h / 2) / 1000, -w.c[1] / 1000);
        add(mesh(c, m.steel));
      }
    } else if (w.shape === 'sheet') {
      const posts = [];
      const p = w.poly, n = p.length;
      for (let i = 0; i < n; i++) posts.push(beam([p[i][0], p[i][1], w.z0], [p[i][0], p[i][1], w.z1], 70, 70));
      add(mesh(merge(posts), m.steel));
      const roofM = w.kind === 'tattar' ? m.mat : m.tin;
      const top = flat(w.poly, w.z1);
      const tm = add(mesh(top, roofM));
      tm.material = roofM;
      const under = flat(w.poly, w.z1 - 15); under.scale(1, 1, 1);
      const um = add(mesh(under, roofM));
      um.castShadow = true;
    } else if (w.shape === 'tree') {
      // the trunk, and the crown turned from the outline of its form
      const tr = RP.plan.treeOf(w.b, w.h), r = tr.R / 1000, trunkH = tr.trunk / 1000, crownH = tr.crownH / 1000, tw = tr.trunkR / 1000;
      const t = new T.CylinderGeometry(tw * 0.8, tw * 1.25, trunkH + crownH * 0.35, 10);
      t.translate(w.c[0] / 1000, w.z0 / 1000 + (trunkH + crownH * 0.35) / 2, -w.c[1] / 1000);
      add(mesh(t, m.trunk));
      const pts = [];
      for (let i = 0; i <= 14; i++) { const q = i / 14; pts.push(new T.Vector2(Math.max(0.001, r * tr.F.r(q)), q * crownH)); }
      pts[0].x = 0.001; pts[14].x = 0.001;
      const c = new T.LatheGeometry(pts, 14);
      c.translate(w.c[0] / 1000, w.z0 / 1000 + trunkH, -w.c[1] / 1000);
      add(mesh(c, tr.op < 0.6 ? m.crownThin : m.crown));
    } else if (w.shape === 'tower') {
      const tw = RP.plan.towerOf(w.b, w.h), cx = w.c[0], cy = w.c[1], z0 = w.z0, H = w.h, parts = [];
      const wid = (q) => tw.base + (tw.top - tw.base) * q;
      if (tw.form === 'mono') {
        const g = new T.CylinderGeometry(tw.top / 2000, tw.base / 2000, H / 1000, 14);
        g.translate(cx / 1000, (z0 + H / 2) / 1000, -cy / 1000);
        add(mesh(g, m.steel));
      } else {
        // four legs, a ring and a cross on each face of every stage
        const n = Math.max(4, Math.min(14, Math.round(H / 3000))), leg = Math.max(70, tw.base * 0.035), br = leg * 0.55;
        const corner = (q, k) => { const s = wid(q) / 2; return [cx + (k === 0 || k === 3 ? -s : s), cy + (k < 2 ? -s : s), z0 + H * q]; };
        for (let k = 0; k < 4; k++) parts.push(beam(corner(0, k), corner(1, k), leg, leg));
        for (let i = 0; i < n; i++) for (let k = 0; k < 4; k++) {
          const a = corner(i / n, k), b = corner(i / n, (k + 1) % 4), c2 = corner((i + 1) / n, k), d = corner((i + 1) / n, (k + 1) % 4);
          parts.push(beam(c2, d, br, br), beam(a, d, br, br), beam(b, c2, br, br));
        }
        add(mesh(merge(parts), m.steel));
      }
      // the antennas: three panels round the top and a dish below them
      const ant = [];
      for (const a of [30, 150, 270]) { const s = tw.top / 2 + 260, x = cx + Math.cos((a * Math.PI) / 180) * s, y = cy + Math.sin((a * Math.PI) / 180) * s; ant.push(boxAt(x, y, z0 + H - Math.min(tw.head, 2600), 300, 300, Math.min(tw.head * 0.6, 2200), (a * Math.PI) / 180)); }
      add(mesh(merge(ant), m.white));
      const dish = new T.CylinderGeometry(0.45, 0.45, 0.12, 16);
      dish.rotateZ(Math.PI / 2);
      dish.translate((cx + tw.top / 2 + 200) / 1000, (z0 + H - tw.head) / 1000, -cy / 1000);
      add(mesh(dish, m.white));
    } else if (w.shape === 'zone') {
      const z = add(mesh(flat(w.poly, w.base + 8), m.zone, false));
      z.receiveShadow = false;
      const P = G.inset(w.poly, 40);
      if (P) add(mesh(flat(w.poly, w.base + 9, [P]), m.okFill, false));
    } else if (w.shape === 'hole') {
      const inner = w.poly, outer = G.inset(w.poly, -115) || w.poly;
      if (w.h > 0) { const k = ring(outer, inner, w.base, w.base + w.h); add(mesh(k, [ours ? m.coping : m.nCoping, ours ? m.wall : m.nWall])); add(edges(k, edgeM)); }
      const cv = w.b.cover || 'tattar';
      if (cv !== 'open') {
        const top = flat(inner, w.base + w.h + 10);
        add(mesh(top, cv === 'tin' ? m.tin : m.grill));
      }
    }
    return grp;
  }
  function heater(w, add, m) {
    // a solar water heater: tubes or a flat collector sloping up to a tank on a stand
    const e = G.edge(w.poly, 0), f = G.edge(w.poly, 1);
    const p0 = w.poly[0], L = e.len, D = f.len;
    const at = (s, t, z) => [p0[0] + e.d[0] * s + f.d[0] * t, p0[1] + e.d[1] * s + f.d[1] * t, z];
    const z0 = w.z0, z1 = w.z1;
    const A = at(0, 0, z0 + 200), B = at(L, 0, z0 + 200), C = at(L, D * 0.7, z1 - 400), Dd = at(0, D * 0.7, z1 - 400);
    const g = new T.BufferGeometry();
    const pts = [A, B, C, A, C, Dd].map((q) => V(q[0], q[1], q[2]));
    g.setFromPoints(pts); g.computeVertexNormals();
    const glass = std('#25313B', { roughness: 0.25, metalness: 0.4, side: T.DoubleSide });
    add(mesh(g, glass));
    const tank = beam(at(0, D * 0.82, z1 - 220), at(L, D * 0.82, z1 - 220), 380, 380);
    add(mesh(tank, m.white));
    const legs = [beam(at(80, D * 0.7, z0), at(80, D * 0.7, z1 - 400), 40, 40), beam(at(L - 80, D * 0.7, z0), at(L - 80, D * 0.7, z1 - 400), 40, 40)];
    add(mesh(merge(legs), m.steel));
  }
  function pots(w, add, m) {
    const e = G.edge(w.poly, 0), f = G.edge(w.poly, 1);
    const n = Math.max(1, Math.round(e.len / 400)), d = Math.min(e.len / n, f.len) * 0.85;
    const list = [], leaves = [];
    for (let i = 0; i < n; i++) {
      const s = (e.len * (i + 0.5)) / n, t = f.len / 2;
      const x = w.poly[0][0] + e.d[0] * s + f.d[0] * t, y = w.poly[0][1] + e.d[1] * s + f.d[1] * t;
      const ph = Math.min(450, w.h * 0.6);
      const c = new T.CylinderGeometry(d / 2000, d / 2600, ph / 1000, 14).toNonIndexed();
      c.translate(x / 1000, (w.z0 + ph / 2) / 1000, -y / 1000); c.deleteAttribute('uv'); list.push(c);
      const l = new T.IcosahedronGeometry(d / 1800, 1).toNonIndexed();
      l.scale(1, Math.max(0.6, (w.h - ph) / d), 1);
      l.translate(x / 1000, (w.z0 + ph + (w.h - ph) / 2) / 1000, -y / 1000); l.deleteAttribute('uv'); leaves.push(l);
    }
    add(mesh(merge(list), m.pot));
    add(mesh(merge(leaves), m.leaf));
  }

  /* ---------- tables of panels ---------- */
  function tableGroup(g, opts) {
    const m = M(), grp = new T.Group();
    grp.userData = { kind: 'table', id: g.id };
    const add = (o, part) => { o.userData = { kind: 'table', id: g.id, part }; grp.add(o); return o; };
    const steelM = opts.steel === 'hdg' ? m.hdg : m.steel;
    // the glass, one mesh a panel so each can be coloured by its sun or picked
    for (const p of g.panels) {
      if (opts.noGlass) break;
      if (p.skip) {
        if (opts.showEmpty) {
          const geo = new T.BufferGeometry().setFromPoints([p.corners[0], p.corners[1], p.corners[2], p.corners[0], p.corners[2], p.corners[3]].map((c) => V(c[0], c[1], c[2] + 5)));
          const e = new T.LineSegments(new T.EdgesGeometry(geo), m.edge);
          add(e, 'slot').userData.panel = p.i;
          const hit = mesh(geo, new T.MeshBasicMaterial({ visible: false }), false);
          add(hit, 'slot').userData.panel = p.i;
        }
        continue;
      }
      const c = p.corners.map((q) => V(q[0], q[1], q[2]));
      const geo = new T.BufferGeometry();
      geo.setAttribute('position', new T.Float32BufferAttribute([...c[0].toArray(), ...c[1].toArray(), ...c[2].toArray(), ...c[0].toArray(), ...c[2].toArray(), ...c[3].toArray()], 3));
      geo.setAttribute('uv', new T.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 1], 2));
      geo.computeVertexNormals();
      let gm = opts.see ? m.glassSee : m.glass;
      const tint = !opts.see && opts.tint && opts.tint(g, p);
      if (tint) gm = mat('glass:' + tint, () => std(tint, { map: mat('lightCells', panelTexLight), roughness: 0.5 }));
      const pm = add(mesh(geo, gm), 'panel');
      pm.userData.panel = p.i;
      const off = p.n.map((x) => -x * 35);
      const b = new T.BufferGeometry();
      const cb = p.corners.map((q) => V(q[0] + off[0], q[1] + off[1], q[2] + off[2]));
      b.setAttribute('position', new T.Float32BufferAttribute([...cb[0].toArray(), ...cb[2].toArray(), ...cb[1].toArray(), ...cb[0].toArray(), ...cb[3].toArray(), ...cb[2].toArray()], 3));
      b.computeVertexNormals();
      if (!opts.see) add(mesh(b, m.back), 'panel').userData.panel = p.i;
    }
    if (g.steel) { kitSteel(g, opts, m, add); return grp; }
    // the steel: legs, a rafter over each pair, purlins under each row, braces; civil blocks
    const steel = [], civil = [];
    const legs = g.legs || [];
    const UNDER = RP.solar.UNDER;
    for (const L of legs) {
      steel.push(beam([L.x, L.y, L.z0], [L.x, L.y, L.z1], 60, 60));
      if (L.civil) civil.push(boxAt(L.x, L.y, L.z0 - RP.solar.CIVIL, RP.solar.CIVIL, RP.solar.CIVIL, RP.solar.CIVIL, g.a));
    }
    const pairs = new Map();
    for (const L of legs) { const k = Math.round(L.su); if (!pairs.has(k)) pairs.set(k, []); pairs.get(k).push(L); }
    const zAt = (sv) => g.base + g.front + (sv + g.Dv / 2) * Math.tan(g.tilt) - UNDER / 2;
    for (const [su, two] of pairs) {
      const a = g.at(su, -g.Dv / 2), b = g.at(su, g.Dv / 2);
      steel.push(beam([a[0], a[1], zAt(-g.Dv / 2) - 60], [b[0], b[1], zAt(g.Dv / 2) - 60], 70, 50));
      if (two.length === 2 && opts.braces !== false) {
        const f = two.find((x) => x.front) || two[0], k = two.find((x) => !x.front) || two[1];
        const mid = g.at(su, 0);
        steel.push(beam([f.x, f.y, f.z0 + 150], [mid[0], mid[1], zAt(0) - 80], 40, 40));
        steel.push(beam([k.x, k.y, k.z0 + 150], [mid[0], mid[1], zAt(0) - 80], 40, 40));
      }
    }
    const ct = Math.cos(g.tilt);
    for (let r = 0; r < g.rows; r++) for (const k of [0.2, 0.8]) {
      const s = r * (g.pl + g.gap) + g.pl * k, sv = -g.Dv / 2 + s * ct;
      const a = g.at(-g.Wu / 2, sv), b = g.at(g.Wu / 2, sv);
      steel.push(beam([a[0], a[1], zAt(sv) - 20], [b[0], b[1], zAt(sv) - 20], 45, 45));
    }
    if (steel.length) add(mesh(merge(steel), steelM), 'steel');
    if (civil.length) add(mesh(merge(civil), m.civil), 'steel');
    return grp;
  }

  /* the steel of a kit table, every member at its true size and place: columns on their plates and
     civil blocks, rafters beside the column tops, hat purlins, side and rear bracing */
  const P0 = (g, q) => { const xy = g.at(q[0], q[1]); return [xy[0], xy[1], g.base + q[2]]; };
  const CODE = { column: '#1F5FBF', rafter: '#2E7D32', purlin: '#C4261D', side: '#F29A1F', rear: '#7B4BB7', block: '#B9B9B2', plate: '#4A4A50' };
  const codeMats = {};
  const codeMat = (k) => codeMats[k] || (codeMats[k] = new T.MeshStandardMaterial({ color: CODE[k] || '#888888', roughness: 0.7, metalness: 0.1 }));
  SC.CODE = CODE;
  function kitSteel(g, opts, m, add) {
    const set = opts.set === 'zam' ? 'zam' : 'hdg';
    if (opts.code) {
      // the design document: every kind of member in a colour of its own
      const kinds = {};
      for (const s of g.steel) { const a = P0(g, s.a), b = P0(g, s.b); (kinds[s.type] || (kinds[s.type] = [])).push(s.type === 'block' || s.type === 'plate' || s.type === 'column' ? boxAt(a[0], a[1], a[2], s.w, s.h, b[2] - a[2], g.a) : stick(a, b, s.w, s.h)); }
      for (const k of Object.keys(kinds)) add(mesh(merge(kinds[k]), codeMat(k)), 'steel');
      return;
    }
    const by = { main: [], side: [], rear: [], purlin: [], concrete: [], plate: [] };
    const P = (q) => { const xy = g.at(q[0], q[1]); return [xy[0], xy[1], g.base + q[2]]; };
    for (const s of g.steel) {
      const a = P(s.a), b = P(s.b);
      if (s.type === 'block' || s.type === 'plate' || s.type === 'column') {
        const geo = boxAt(a[0], a[1], a[2], s.w, s.h, b[2] - a[2], g.a);
        by[s.type === 'block' ? 'concrete' : s.type === 'plate' ? 'plate' : 'main'].push(geo);
      } else by[s.fin === 'main' ? 'main' : s.fin].push(stick(a, b, s.w, s.h));
    }
    const mats = { main: set === 'zam' ? m.zam : m.hdg, side: m.hdg, rear: m.zam, purlin: m.gal, concrete: m.civil, plate: m.steel };
    for (const k of Object.keys(by)) if (by[k].length) add(mesh(merge(by[k]), mats[k]), 'steel');
  }

  /* ---------- the build ---------- */
  function clearGroup(grp) {
    grp.traverse((o) => { if (o.geometry) o.geometry.dispose(); });
    if (grp.parent) grp.parent.remove(grp);
  }
  SC.build = function (res, plan, opts) {
    if (!SC.ok) return;
    const o = opts || {};
    for (const grp of groups.values()) clearGroup(grp);
    groups.clear();
    for (const w of res.W.list) {
      const grp = blockGroup(w, res.W);
      groups.set('b:' + w.id, grp);
      world.add(grp);
    }
    for (const g of res.tables) {
      const grp = tableGroup(g, { steel: plan.solar.structure.steel, set: plan.solar.structure.set, see: o.see, code: o.code, noGlass: o.noGlass, tint: o.tint, showEmpty: o.showEmpty && o.showEmpty === g.id });
      groups.set('t:' + g.id, grp);
      world.add(grp);
    }
    pickables = [];
    world.traverse((x) => { if (x.isMesh && x.userData && x.userData.kind) pickables.push(x); });
    lastW = res.W;
    fitShadow(res.W);
    if (o.zone) drawZone(res.W, o.zone); else if (zoneGroup) { clearGroup(zoneGroup); zoneGroup = null; }
    SC.request();
  };
  /* one block again (while it is stretched or raised by a finger) */
  SC.rebuildBlock = function (w) {
    const key = 'b:' + w.id, old = groups.get(key);
    if (old) clearGroup(old);
    const grp = blockGroup(w, lastW);
    groups.set(key, grp);
    world.add(grp);
    pickables = pickables.filter((x) => !(x.userData.kind === 'block' && x.userData.id === w.id));
    grp.traverse((x) => { if (x.isMesh) pickables.push(x); });
    SC.request();
  };
  SC.rebuildTable = function (g, plan, opts) {
    const key = 't:' + g.id, old = groups.get(key);
    if (old) clearGroup(old);
    const grp = tableGroup(g, Object.assign({ steel: plan.solar.structure.steel, set: plan.solar.structure.set }, opts || {}));
    groups.set(key, grp);
    world.add(grp);
    pickables = pickables.filter((x) => !(x.userData.kind === 'table' && x.userData.id === g.id));
    grp.traverse((x) => { if (x.isMesh) pickables.push(x); });
    SC.request();
  };
  /* while a finger drags: groups moved (dx, dy mm), turned (a radians about c), lifted (dz mm) */
  SC.shift = function (keys, dx, dy, dz, a, c) {
    for (const k of keys) {
      const grp = groups.get(k);
      if (!grp) continue;
      grp.rotation.set(0, a || 0, 0);
      const C = c ? V(c[0], c[1], 0) : new T.Vector3();
      const rc = C.clone().applyAxisAngle(new T.Vector3(0, 1, 0), a || 0);
      grp.position.set(C.x - rc.x + dx / 1000, (dz || 0) / 1000, C.z - rc.z - dy / 1000);
    }
    SC.request();
  };
  SC.unshift = function () { for (const g of groups.values()) { g.position.set(0, 0, 0); g.rotation.set(0, 0, 0); } SC.request(); };

  /* ---------- marks drawn on the site: the picked block's outline, a table's footprint ---------- */
  let marks = null;
  function strip(poly, z, wd) {
    const out = G.inset(poly, -wd / 2), inn = G.inset(poly, wd / 2);
    if (!out || !inn) return null;
    return flat(out, z, [inn]);
  }
  SC.mark = function (list) {
    if (marks) { clearGroup(marks); marks = null; }
    if (!SC.ok || !list || !list.length) { SC.request(); return; }
    marks = new T.Group();
    const m = M();
    for (const k of list) {
      const z = k.z + 12;
      const g = strip(k.poly, z, k.w || 90);
      if (g) { const x = new T.Mesh(g, k.color === 'bad' ? m.bad : k.color === 'ok' ? m.ok : m.gold); x.renderOrder = 5; marks.add(x); }
      if (k.fill) { const f = new T.Mesh(flat(k.poly, z - 4), k.color === 'bad' ? m.badFill : m.okFill); marks.add(f); }
    }
    world.add(marks);
    SC.request();
  };

  /* the zone where a building taller than our roof can throw shade on it */
  function drawZone(W, z) {
    if (zoneGroup) { clearGroup(zoneGroup); zoneGroup = null; }
    const house = W.house;
    if (!house) return;
    const reach = RP.shade.reach(W.S.location, W.S.checkFrom, W.S.checkTo);
    const c = house.c, rr = Math.sqrt(house.area) * 0.6;
    const pts = [[c[0], c[1]]];
    for (const [b, k] of reach) {
      const th = ((b - W.faces - 180) * Math.PI) / 180;
      const d = rr + k * z.extra;
      pts.push([c[0] + Math.sin(th) * d, c[1] + Math.cos(th) * d]);
    }
    zoneGroup = new T.Group();
    zoneGroup.add(new T.Mesh(flat(G.ccw(pts), 30), M().zoneLine));
    world.add(zoneGroup);
  }

  /* ---------- sun, sky, shadows ---------- */
  const SKY = new T.Color('#CFE2F2'), DUSK = new T.Color('#E8D6BC'), NIGHT = new T.Color('#8C97A8');
  let sunInfo = null;
  SC.setSun = function (info) {
    sunInfo = info;
    if (!SC.ok) return;
    const el = info.el;
    const s = info.s;
    const dir = new T.Vector3(s[0], s[2], -s[1]).normalize();
    const C = lastW ? V((lastW.bb[0] + lastW.bb[2]) / 2, (lastW.bb[1] + lastW.bb[3]) / 2, 0) : new T.Vector3();
    sun.target.position.copy(C);
    sun.position.copy(C).addScaledVector(dir, 150);
    const k = Math.max(0, Math.min(1, el / 18));
    sun.intensity = el > 0 ? 0.5 + 2.4 * k : 0;
    hemi.intensity = 0.55 + 0.65 * Math.max(0, Math.min(1, (el + 6) / 30));
    const sky = el > 18 ? SKY.clone() : el > 0 ? DUSK.clone().lerp(SKY, el / 18) : NIGHT.clone().lerp(DUSK, Math.max(0, (el + 8) / 8));
    scene.background = sky;
    scene.fog.color = sky;
    sun.color.set(el > 12 ? 0xfff6e8 : 0xffd9a8);
    if (lastW) fitShadow(lastW);
    SC.request();
  };
  function fitShadow(W) {
    if (!sun) return;
    const bb = W.bb, pad = 4000;
    const cam = sun.shadow.camera;
    // the shadow box in the sun's own frame, around the site and its tallest blocks
    const pts = [];
    for (const x of [bb[0] - pad, bb[2] + pad]) for (const y of [bb[1] - pad, bb[3] + pad]) for (const z of [0, W.zmax + 3000]) pts.push(V(x, y, z));
    sun.updateMatrixWorld();
    sun.target.updateMatrixWorld();
    const look = new T.Matrix4().lookAt(sun.position, sun.target.position, new T.Vector3(0, 1, 0));
    const inv = look.clone().invert();
    let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
    for (const p of pts) { const q = p.clone().sub(sun.position).applyMatrix4(inv); x0 = Math.min(x0, q.x); x1 = Math.max(x1, q.x); y0 = Math.min(y0, q.y); y1 = Math.max(y1, q.y); }
    cam.left = x0; cam.right = x1; cam.bottom = y0; cam.top = y1;
    cam.near = 1; cam.far = 400;
    cam.updateProjectionMatrix();
  }

  /* ---------- the map picture under the site ---------- */
  SC.setPicture = function (tex, p) {
    if (picGroup) { clearGroup(picGroup); picGroup = null; }
    if (!SC.ok || !tex || !p || p.show === false) { SC.request(); return; }
    const w = (p.w * p.mpp) / 1000, h = (p.h * p.mpp) / 1000;
    const g = new T.PlaneGeometry(w, h);
    g.rotateX(-Math.PI / 2);
    g.rotateY(((p.rot || 0) * Math.PI) / 180);
    g.translate(p.ox / 1000, 0.012, -p.oy / 1000);
    const m = new T.MeshBasicMaterial({ map: tex, transparent: true, opacity: p.opacity == null ? 0.92 : p.opacity, depthWrite: false });
    picGroup = new T.Group();
    const x = new T.Mesh(g, m);
    x.renderOrder = -1;
    x.userData = { kind: 'picture' };
    picGroup.add(x);
    world.add(picGroup);
    SC.request();
  };

  /* ---------- looking and picking ---------- */
  const ray = new T.Raycaster();
  function ndc(x, y) { const r = el.getBoundingClientRect(); return new T.Vector2((x / r.width) * 2 - 1, -(y / r.height) * 2 + 1); }
  /* what is under the screen point (view pixels): { kind, id, part, panel, p: [x, y, z] mm, up } */
  SC.pick = function (x, y, opts) {
    if (!SC.ok) return null;
    const o = opts || {};
    ray.setFromCamera(ndc(x, y), camera);
    const hits = ray.intersectObjects(pickables, false);
    for (const h of hits) {
      const u = h.object.userData;
      if (!u || !u.kind) continue;
      if (o.skip && o.skip(u)) continue;
      const n = h.face ? h.face.normal.clone().transformDirection(h.object.matrixWorld) : new T.Vector3(0, 1, 0);
      return { kind: u.kind, id: u.id, part: u.part, panel: u.panel, p: [h.point.x * 1000, -h.point.z * 1000, h.point.y * 1000], up: n.y > 0.7, dist: h.distance };
    }
    const g = SC.planeAt(x, y, 0);
    return g ? { kind: 'ground', p: [g[0], g[1], 0], up: true } : null;
  };
  /* the point on the level plane at height z (mm) under the screen point, or null */
  SC.planeAt = function (x, y, z) {
    ray.setFromCamera(ndc(x, y), camera);
    const pl = new T.Plane(new T.Vector3(0, 1, 0), -(z || 0) / 1000);
    const q = new T.Vector3();
    if (!ray.ray.intersectPlane(pl, q)) return null;
    if (q.distanceTo(camera.position) > 2500) return null;
    return [q.x * 1000, -q.z * 1000];
  };
  SC.toScreen = function (x, y, z) {
    const r = el.getBoundingClientRect();
    const v = V(x, y, z).project(camera);
    if (v.z > 1) return null;
    return [(v.x + 1) * 0.5 * r.width, (1 - v.y) * 0.5 * r.height];
  };
  SC.size = () => { if (shotSize) return shotSize; const r = el.getBoundingClientRect(); return [r.width, r.height]; };
  /* metres on the screen at a point: pixels per mm, for snapping by screen distance */
  SC.pxPerMm = function (x, y, z) {
    const a = SC.toScreen(x, y, z), b = SC.toScreen(x + 1000, y, z), c = SC.toScreen(x, y + 1000, z);
    if (!a || !b || !c) return 0.05;
    return Math.max(Math.hypot(b[0] - a[0], b[1] - a[1]), Math.hypot(c[0] - a[0], c[1] - a[1])) / 1000;
  };

  /* ---------- drawing ---------- */
  SC.request = function () {
    if (!SC.ok || queued || paused) return;
    queued = true;
    requestAnimationFrame(draw);
  };
  function draw() {
    queued = false;
    if (!SC.ok || paused || SC.lost) return;
    for (const f of listeners) f();
    renderer.render(scene, camera);
    frames++;
  }
  SC.onDraw = (f) => listeners.push(f);
  SC.frames = () => frames;
  SC.setPaused = (p) => { paused = !!p; if (!paused) SC.request(); };
  SC.snapshot = function () {
    for (const f of listeners) f();
    renderer.render(scene, camera);
    return renderer.domElement.toDataURL('image/png');
  };
  /* A picture of the scene at a size of its own, for the design document: the view is drawn once at
     w by h pixels and copied to a canvas, then the screen view is put back as it was. setup() places
     the camera and the sun once that size is in force. */
  let shotSize = null;
  SC.shot = function (w, h, setup) {
    if (!SC.ok || SC.lost) return null;
    const pr = renderer.getPixelRatio(), aspect = camera.aspect;
    let out = null;
    shotSize = [w, h];
    try {
      renderer.setPixelRatio(1);
      renderer.setSize(w, h, false);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      if (setup) setup();
      renderer.render(scene, camera);
      out = document.createElement('canvas');
      out.width = w; out.height = h;
      out.getContext('2d').drawImage(renderer.domElement, 0, 0, w, h);
    } finally {
      shotSize = null;
      renderer.setPixelRatio(pr);
      camera.aspect = aspect;
      resize();
    }
    return out;
  };
  SC.quality = function (q) {
    if (!SC.ok) return;
    const dpr = root.devicePixelRatio || 1;
    const pr = q === 'fast' ? 1 : q === 'sharp' ? Math.min(dpr, 2.5) : Math.min(dpr, 2);
    renderer.setPixelRatio(pr);
    const ms = q === 'fast' ? 1024 : 2048;
    if (sun.shadow.mapSize.x !== ms) { sun.shadow.mapSize.set(ms, ms); if (sun.shadow.map) { sun.shadow.map.dispose(); sun.shadow.map = null; } }
    resize();
  };
  SC.resize = () => resize();
  function resize() {
    const r = el.getBoundingClientRect();
    if (!r.width || !r.height) return;
    renderer.setSize(r.width, r.height, false);
    camera.aspect = r.width / r.height;
    camera.updateProjectionMatrix();
    if (SC.onSize) SC.onSize();
    SC.request();
  }

  SC.init = function (viewEl) {
    el = viewEl;
    try {
      renderer = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: false, powerPreference: 'high-performance' });
    } catch (e) { SC.ok = false; return false; }
    renderer.setPixelRatio(Math.min(root.devicePixelRatio || 1, 2));
    renderer.outputColorSpace = T.SRGBColorSpace;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFSoftShadowMap;
    el.insertBefore(renderer.domElement, el.firstChild);
    // a phone may take the 3D drawing away when the app goes to the back; it is built again on return
    renderer.domElement.addEventListener('webglcontextlost', (e) => { e.preventDefault(); SC.lost = true; }, false);
    renderer.domElement.addEventListener('webglcontextrestored', () => { SC.lost = false; if (SC.onRestore) SC.onRestore(); SC.request(); }, false);
    scene = new T.Scene();
    scene.background = SKY.clone();
    scene.fog = new T.Fog(SKY.clone(), 260, 900);
    camera = new T.PerspectiveCamera(45, 1, 0.05, 3000);
    camera.rotation.order = 'YXZ';
    hemi = new T.HemisphereLight(0xeef4ff, 0x9a8f7c, 1.1);
    scene.add(hemi);
    sun = new T.DirectionalLight(0xfff6e8, 2.6);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    sun.shadow.bias = -0.0004;
    sun.shadow.normalBias = 0.03;
    sun.shadow.radius = 2.5;
    scene.add(sun, sun.target);
    const gg = new T.PlaneGeometry(1200, 1200);
    gg.rotateX(-Math.PI / 2);
    ground = new T.Mesh(gg, std('#D9D2C1', { map: (() => { const t = noiseTex('#FFFFFF', 10); t.repeat.set(300, 300); return t; })() }));
    ground.receiveShadow = true;
    scene.add(ground);
    world = new T.Group();
    scene.add(world);
    SC.camera = camera;
    SC.three = { renderer, scene };
    SC.ok = true;
    try { new ResizeObserver(resize).observe(el); } catch (e) { root.addEventListener('resize', resize); }
    resize();
    return true;
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
