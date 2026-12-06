/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* A plan from the app before the blocks (the Windows app 3.x, the phone app 4.0) read into blocks.
   The old engine works out the roof outline from the walked walls and where every item and
   neighbour is; that is then turned into blocks in mm. The old engine is loaded by itself, apart
   from the new one, only when an old plan is opened. The panels are placed again by the app. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const MM = 304.8;
  const FILES = ['js/v4/geom.js', 'js/engine/sun.js', 'js/v4/units.js', 'js/v4/plan.js', 'js/v4/model.js'];
  let old = null;

  /* the old engine, in its own RP, so it never touches the new one */
  async function load() {
    if (old) return old;
    if (typeof document === 'undefined') throw new Error('no page');
    const keep = root.RP;
    root.RP = {};
    try {
      for (const f of FILES) await new Promise((res, rej) => { const s = document.createElement('script'); s.src = f; s.onload = res; s.onerror = () => rej(new Error(f)); document.head.appendChild(s); });
      old = root.RP;
    } finally { root.RP = keep; }
    return old;
  }

  // the old tattar is the duct with its tattar on top (Bharat, 2 Dec 2026); an open area is an open duct
  const KIND = { stair: 'mumty', floor: 'part', tank: 'tank', tanksq: 'box', ac: 'ac', heater: 'heater', lift: 'room', tinshed: 'shed', tattar: 'duct', pots: 'pots', keep: 'free', cutout: 'duct', other: 'box' };

  /* oldPlan: the old file; O: the old engine (RP of v4); S: the new settings */
  function fromOld(op, O, S) {
    const NP = RP.plan, G = RP.geo;
    const OS = O.plan.DEFAULT_SETTINGS;
    const sc = O.model.build(op, OS);
    if (!sc.roofPoly) throw new Error('The old plan has no roof outline');
    const p = NP.newPlan(S, { customer: op.site.customer, mobile: op.site.mobile, address: op.site.address, faces: op.roof.aFaces == null ? null : op.roof.aFaces });
    p.blocks = []; p.tables = [];
    Object.assign(p.site, { city: op.site.city || p.site.city, lat: op.site.lat || p.site.lat, lon: op.site.lon || p.site.lon, executive: op.site.executive || '', notes: op.site.notes || '' });
    // the old frame is a mirror of the new one: x the other way
    const outer = sc.outerPoly || sc.roofPoly;
    const n = outer.length;
    const mir = (q) => [-q[0] * MM, q[1] * MM];
    const ring = [outer[1]].concat([outer[0]]).concat(outer.slice(2).reverse());
    const housePts = ring.map(mir);
    const o = housePts[0].slice();
    const at = (q) => { const m = mir(q); return [Math.round(m[0] - o[0]), Math.round(m[1] - o[1])]; };
    const house = NP.makeBlock(p, 'house', [0, 0]);
    house.pts = ring.map(at);
    const houseFt = sc.houseH != null ? sc.houseH : 2 * (OS.floorHeight || 10);
    if (op.roof.floors) house.floors = op.roof.floors; else house.h = Math.round(houseFt * MM);
    if (house.floors) { house.floorH = Math.round((OS.floorHeight || 10) * MM); }
    house.par = sc.ph > 0 ? { h: Math.round(sc.ph * MM), t: Math.round((sc.pt || 0.75) * MM) } : null;
    house.m = {};
    (op.roof.walls || []).forEach((w, i) => { if (w && w.len != null && w.m !== false) { const k = i === 0 ? 0 : n - i; house.m['e' + k] = 1; } });
    p.blocks.push(house);
    // things on the roof
    const ids = new Map([['main', house.id]]);
    for (const ob of sc.obstacles) {
      const kind = KIND[ob.type] || 'box';
      const b = NP.makeBlock(p, kind, [0, 0]);
      if (kind === 'tank' && ob.round) {
        const c = at([ob.x + ob.l / 2, ob.y + ob.w / 2]);
        b.cx = c[0]; b.cy = c[1]; b.d = Math.round(ob.l * MM); delete b.pts;
      } else {
        if (b.cx != null) { delete b.cx; delete b.cy; delete b.d; }
        b.pts = G.ccw(ob.poly.map(at));
      }
      if (kind !== 'free' && kind !== 'duct') { delete b.floors; b.h = Math.max(50, Math.round(ob.h * MM)); }
      if (kind === 'duct') { b.kerb = 0; b.cover = ob.type === 'tattar' ? 'tattar' : 'open'; }
      if (ob.type === 'lift') b.name = 'Lift room';
      if (ob.type === 'tanksq') b.name = 'Square tank';
      if (ob.block && ob.parapet > 0) b.par = { h: Math.round(ob.parapet * MM), t: 150 };
      if (ob.typical) b.m = {}; else b.m = { h: 1, e0: 1, e1: 1 };
      b.oldHost = ob.host;
      ids.set(ob.id, b.id);
      p.blocks.push(b);
    }
    for (const b of p.blocks) if (b.oldHost != null) { b.on = ids.get(b.oldHost) || house.id; delete b.oldHost; }
    // the neighbours and the trees, standing on the ground
    for (const a of sc.around) {
      const top = a.top == null ? 3 * MM : a.top;
      if (a.kind === 'tree') {
        const b = NP.makeBlock(p, 'tree', at(a.center || [0, 0]));
        b.d = Math.round((a.r || 5) * 2 * MM);
        b.h = Math.max(1000, Math.round((top + houseFt) * MM));
        b.how = a.src && a.src.topAbove != null ? 'phone' : 'typed';
        p.blocks.push(b);
      } else {
        const b = NP.makeBlock(p, 'neighbour', [0, 0]);
        b.pts = G.ccw(a.poly.map(at));
        delete b.floors;
        b.h = Math.max(2000, Math.round((top + houseFt) * MM));
        if (a.src && a.src.floors && a.src.topAbove == null) { b.floors = a.src.floors; b.how = 'floors'; delete b.h; }
        else b.how = a.src && a.src.topAbove != null ? 'phone' : 'typed';
        p.blocks.push(b);
      }
    }
    // the panels: the same size and structure, placed again by the app
    const P = op.panels || {};
    p.solar.watt = P.watt || p.solar.watt;
    if (P.lenMm) p.solar.L = P.lenMm;
    if (P.widMm) p.solar.W = P.widMm;
    p.solar.target = P.targetPanels ? { panels: P.targetPanels } : P.targetKw ? { kw: P.targetKw } : null;
    const st = p.solar.structure;
    st.kind = P.mount === 'low' ? 'low' : 'raised';
    if (P.front != null) st.front = Math.round(P.front * MM);
    if (P.back != null) st.back = Math.round(P.back * MM);
    if (P.high) st.rows = P.high;
    st.portrait = P.orient !== 'landscape';
    if (P.material) st.steel = P.material;
    p.solar.mode = 'auto';
    p.fromOld = { version: op.version || null, at: new Date().toISOString() };
    return p;
  }

  RP.v4 = {
    load,
    fromOld,
    async convert(op, S) { const O = await load(); return fromOld(op, O, S); },
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.v4;
})(typeof globalThis !== 'undefined' ? globalThis : this);
