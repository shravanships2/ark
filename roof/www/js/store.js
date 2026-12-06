/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Storage on the phone: the plans, the roof pictures and the settings, in the app's own database
   (IndexedDB). Nothing leaves the phone unless the person shares it. When the database cannot be
   opened (a private browser tab), everything is kept in memory for the session. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const mem = { plans: new Map(), pics: new Map(), kv: new Map() };
  let db = null, opening = null;

  function open() {
    if (opening) return opening;
    opening = new Promise((resolve) => {
      let rq;
      try { rq = root.indexedDB.open('roofplanner', 1); } catch (e) { resolve(null); return; }
      rq.onupgradeneeded = () => {
        const d = rq.result;
        if (!d.objectStoreNames.contains('plans')) d.createObjectStore('plans', { keyPath: 'id' });
        if (!d.objectStoreNames.contains('pics')) d.createObjectStore('pics');
        if (!d.objectStoreNames.contains('kv')) d.createObjectStore('kv');
      };
      rq.onsuccess = () => { db = rq.result; resolve(db); };
      rq.onerror = () => resolve(null);
      rq.onblocked = () => resolve(null);
    });
    // ask the phone not to clear the plans when it runs low on space
    try { if (root.navigator && navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {}); } catch (e) { /* older phones */ }
    return opening;
  }

  function tx(store, mode, fn) {
    return open().then((d) => {
      if (!d) return fn(null);
      return new Promise((resolve, reject) => {
        let out;
        const t = d.transaction(store, mode);
        const rq = fn(t.objectStore(store));
        if (rq && 'onsuccess' in rq) rq.onsuccess = () => { out = rq.result; };
        t.oncomplete = () => resolve(out);
        t.onerror = () => reject(t.error);
        t.onabort = () => reject(t.error);
      });
    });
  }
  const clone = (x) => JSON.parse(JSON.stringify(x));

  const row = (p) => ({
    id: p.id, customer: p.site.customer || '', address: p.site.address || '', mobile: p.site.mobile || '', city: p.site.city || '',
    summary: p.summary || null, updated: p.updated, verified: !!(p.verify && p.verify.done),
  });

  RP.store = {
    ready: open,
    async listPlans() {
      const all = await tx('plans', 'readonly', (s) => (s ? s.getAll() : null));
      const list = (all || Array.from(mem.plans.values())).map(row);
      return list.sort((a, b) => (a.updated < b.updated ? 1 : -1));
    },
    async loadPlan(id) {
      const p = await tx('plans', 'readonly', (s) => (s ? s.get(id) : null));
      return p || (mem.plans.has(id) ? clone(mem.plans.get(id)) : null);
    },
    async savePlan(p) {
      const copy = clone(p);
      mem.plans.set(copy.id, copy);
      await tx('plans', 'readwrite', (s) => (s ? s.put(copy) : null));
      return true;
    },
    async deletePlan(id) {
      const p = mem.plans.get(id) || (await this.loadPlan(id));
      mem.plans.delete(id);
      await tx('plans', 'readwrite', (s) => (s ? s.delete(id) : null));
      if (p && p.picture && p.picture.key) await this.deletePic(p.picture.key);
      return true;
    },
    async putPic(key, blob) {
      mem.pics.set(key, blob);
      await tx('pics', 'readwrite', (s) => (s ? s.put(blob, key) : null));
      return key;
    },
    async getPic(key) {
      if (mem.pics.has(key)) return mem.pics.get(key);
      const b = await tx('pics', 'readonly', (s) => (s ? s.get(key) : null));
      if (b) mem.pics.set(key, b);
      return b || null;
    },
    async deletePic(key) {
      mem.pics.delete(key);
      await tx('pics', 'readwrite', (s) => (s ? s.delete(key) : null));
    },
    async get(key) {
      const v = await tx('kv', 'readonly', (s) => (s ? s.get(key) : null));
      return v !== undefined && v !== null ? v : mem.kv.has(key) ? mem.kv.get(key) : null;
    },
    async set(key, value) {
      mem.kv.set(key, value);
      await tx('kv', 'readwrite', (s) => (s ? s.put(value, key) : null));
    },
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
