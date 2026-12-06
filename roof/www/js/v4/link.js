/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* The 3D link: the roof plan packed into the address of the viewer page, so the customer opens
   their own roof on a phone with no server behind it. Only what the viewer needs travels: the
   roof, the items, the neighbours, the panel settings and the chosen layout, the first name, and
   the few settings the numbers depend on. Never the mobile number. Packed with deflate and
   base64url; a typical plan is 1 to 2 KB of address. */
(function (root) {
  const RP = root.RP;

  function firstName(customer) {
    const s = String(customer || '').replace(/^\s*(mr|mrs|ms|miss|dr|shri|smt|sri|er|adv|prof)\.?\s+/i, '').trim();
    return s;
  }

  /* What goes into the link. */
  function payload(plan, res, settings) {
    const S = settings || {};
    const co = S.company || {};
    return {
      v: 1,
      name: firstName(plan.site.customer),
      city: plan.site.city,
      lat: plan.site.lat,
      lon: plan.site.lon,
      exec: plan.site.executive || '',
      roof: plan.roof,
      obstacles: plan.obstacles,
      around: plan.around,
      panels: plan.panels,
      layout: plan.layout,
      S: {
        tz: S.tz, unitsPerKwp: S.unitsPerKwp, checkFrom: S.checkFrom, checkTo: S.checkTo, floorHeight: S.floorHeight, neighbourParapet: S.neighbourParapet, maxSpotShade: S.maxSpotShade,
        walkGap: S.walkGap, moveWallGap: S.moveWallGap, look3d: S.look3d, supports3d: S.supports3d,
        company: { name: co.name, tagline: co.tagline, phones: co.phones },
        developedBy: S.developedBy, developedBySize: S.developedBySize, developedByColor: S.developedByColor,
      },
      made: new Date().toISOString().slice(0, 10),
    };
  }

  const b64url = (bytes) => {
    let s = '';
    for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  };
  const unb64url = (str) => {
    const s = String(str).replace(/-/g, '+').replace(/_/g, '/');
    const bin = atob(s + '==='.slice((s.length + 3) % 4));
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  };
  async function pump(stream) {
    const reader = stream.getReader();
    const parts = [];
    let n = 0;
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      parts.push(value);
      n += value.length;
    }
    const out = new Uint8Array(n);
    let k = 0;
    for (const p of parts) { out.set(p, k); k += p.length; }
    return out;
  }

  /* Object -> the text that goes after "#p=". Deflate when the browser has it (every Chrome,
     Edge and Android browser since 2020), plain base64url with a "j" marker otherwise. */
  async function encode(obj) {
    const text = JSON.stringify(obj);
    const bytes = new TextEncoder().encode(text);
    if (typeof root.CompressionStream === 'function') {
      try {
        const cs = new root.CompressionStream('deflate-raw');
        const w = cs.writable.getWriter();
        w.write(bytes);
        w.close();
        const packed = await pump(cs.readable);
        return 'd' + b64url(packed);
      } catch (e) { /* fall through */ }
    }
    return 'j' + b64url(bytes);
  }
  async function decode(str) {
    const kind = str[0], body = str.slice(1);
    let bytes = unb64url(body);
    if (kind === 'd') {
      const ds = new root.DecompressionStream('deflate-raw');
      const w = ds.writable.getWriter();
      w.write(bytes);
      w.close();
      bytes = await pump(ds.readable);
    } else if (kind !== 'j') throw new Error('not a roof link');
    return JSON.parse(new TextDecoder().decode(bytes));
  }

  /* The address: base (the viewer page) + "#p=" + the packed plan. */
  function build(base, packed) {
    let b = String(base || '').trim();
    if (!b) return '';
    if (!/^https?:\/\//i.test(b)) b = 'https://' + b;
    if (!/\.html?$/i.test(b) && !b.endsWith('/')) b += '/';
    return b + '#p=' + packed;
  }
  function fromLocation(loc) {
    const m = /[#&]p=([^&]+)/.exec((loc && loc.hash) || '');
    return m ? m[1] : null;
  }

  /* The viewer turns a payload back into a plan the engine understands. */
  function toPlan(d) {
    return {
      version: 7, id: 'link', created: d.made, updated: d.made,
      site: { customer: d.name || '', mobile: '', address: '', city: d.city || '', lat: d.lat, lon: d.lon, notes: '', executive: d.exec || '' },
      roof: d.roof, obstacles: d.obstacles || [], around: d.around || [], panels: d.panels, layout: d.layout || { mode: 'auto', selected: [], sig: '' },
      view: { month: 12, day: 21, time: 10, shadows: true },
    };
  }

  RP.link = { payload, encode, decode, build, fromLocation, toPlan, firstName };
})(typeof globalThis !== 'undefined' ? globalThis : this);
