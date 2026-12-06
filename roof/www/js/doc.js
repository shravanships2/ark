/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* The design document: the plan as A4 pages the customer reads and signs and the team builds from.
   Project details, the top view, 3D views, the roof with its sizes, what stands around the roof,
   the structure plan with the column positions, the side view, the steel by colour, sun and shade,
   notes and approval. Every page is drawn on a canvas (3D pictures from the scene, drawings and
   text in 2D), shown in a preview, and the pages are joined into a PDF by a small writer of our own:
   one JPEG a page. No library, no network. */
(function (root) {
  const RP = root.RP, A = RP.app, SC = RP.scene, CAM = RP.cam, PL = RP.plan, U = RP.units, R = RP.report, K = RP.kit, G = RP.geo, SH = RP.shade;
  const { h, ic, sheet, toast } = RP.ui;
  const hourText = (t) => { const hh = Math.floor(t), m = Math.round((t - hh) * 60); return (hh % 12 || 12) + (m ? ':' + String(m).padStart(2, '0') : '') + (hh < 12 ? ' am' : ' pm'); };
  const D = (RP.doc = {});
  const PW = 1240, PH = 1754, MX = 70, TOP = 150, BOT = PH - 120;   // A4 at 150 dots an inch
  const C = { ink: '#1C1C1E', ink2: '#5A5A60', ink3: '#8E8E93', line: '#D6D6DB', soft: '#F5F6F3', green: '#2E7D32', greenD: '#1B5E20', mint: '#E7F3E8', gold: '#F9B233', red: '#C4261D', blue: '#1F5FBF', purple: '#7B4BB7', wall: '#3A3A40' };
  const font = (w, px) => w + ' ' + px + 'px Inter, system-ui, sans-serif';
  const mm = (v) => U.mm(Math.round(v));
  const kwText = (v) => String(Math.round(v * 100) / 100);
  const rad = (d) => (d * Math.PI) / 180;

  /* ---------- what the pages say ---------- */
  const FIELDS = { id: '', inverter: '', payment: '', excess: '', offering: '', chCable: 0, chInverter: 0, chFee: 0, dc: 0, ac: 0, la: 0, earth: 0, conduit: 0, notes: '', must: '' };
  const docOf = (p) => Object.assign({}, FIELDS, p.doc || {});
  /* The company's standing points, printed numbered under Additional Note on page 2 of every
     document (App settings, Design PDF). For now, at Bharat's word (7 Dec 2026): points 1, 3 and 5
     of SolarSquare's page, word for word. */
  const POINTS = [
    'Additional charges to be included in the project cost and to be paid along with Design Approval Payment',
    '16-20 meters will be added in the Budgets for each floor beyond G+2 including all cables and conduits',
    'We have assumed the shortest possible cable routing. Any extra cable consumed due to extra cable routing as per customer\u2019s request will be charged separately and must be settled with payment milestone following Design Approval',
  ].join('\n');
  // logo: a picture chosen in App settings, Company (a PNG data URL); empty means the ST Green logo
  const COMPANY = { name: 'ST Green Energy', phone: '97626 69501 · 97626 69702', web: 'stgreenenergy.in', points: POINTS, logo: '' };
  const company = () => Object.assign({}, COMPANY, A.S.company || {});
  const pointsOf = (co) => String(co.points || '').split('\n').map((t) => t.trim()).filter(Boolean);
  /* the Notes and approval page: the last page of the PDF, a separate PDF to print and sign, or none */
  const APPROVAL = { last: 'Last page of the PDF', separate: 'Separate PDF', none: 'Not included' };
  const approval = () => (APPROVAL[A.S.approval] ? A.S.approval : 'last');
  const APP = { name: 'SuryaX', line: 'Solar Roof Planner', by: 'Shravan Chaudhary' };
  /* the pictures the pages carry: the company's logo and the icon of the app */
  const ART = { logo: 'img/stg-logo.svg', icon: 'img/app-icon.png' }, art = {}, artSrc = {};
  const logoSrc = () => company().logo || ART.logo;
  const srcOf = (k) => (k === 'logo' ? logoSrc() : ART[k]);
  const loadArt = () => Promise.all(Object.keys(ART).map((k) => (art[k] && artSrc[k] === srcOf(k) ? null : new Promise((ok) => {
    const im = new Image(), src = srcOf(k);
    im.onload = () => { art[k] = im; artSrc[k] = src; ok(); };
    im.onerror = () => { art[k] = null; ok(); };
    im.src = src;
  }))));
  // the ST Green ID (the lead code in Arka) as typed in Project details; no number is made up in its place
  const projectId = (p) => String(docOf(p).id || '').trim();
  const setLabel = (kit, key) => { const z = K.sizeOf(kit, key); return z ? z.label + (z.joined ? ' joined' : ' set') : key; };
  function structureText(p, res) {
    const st = p.solar.structure, kit = p.solar.kit || K.KIT;
    if (st.kind !== 'prefab') return 'Site-cut structure, ' + (st.steel === 'hdg' ? 'hot dip galvanised' : 'GI');
    const set = kit.sets[st.set] || kit.sets.hdg, t = res.ours.filter((g) => g.size).map((g) => setLabel(kit, g.size));
    return 'Prefab kit, ' + set.label.toLowerCase() + (t.length ? ' · ' + t.join(', ') : '');
  }
  function overhangText(res, none) {
    const out = [];
    for (const g of res.ours) for (const o of (g.fit && g.fit.out) || []) out.push(mm(o.mm) + ' mm past wall ' + (o.i + 1) + (res.ours.length > 1 ? ' (' + g.name + ')' : ''));
    return out.length ? (none ? 'Overhang, ' : '') + out.join(', ') : none || 'None';
  }
  const panelText = (p) => { const x = K.panelById(A.S.panels, p.solar.panel); return (x ? x.make + ' ' + x.name + ', ' : '') + p.solar.watt + ' W'; };
  const northVec = (W) => { const t = rad(-W.faces - 180); return [Math.sin(t), Math.cos(t)]; };
  const bearing = (W, v) => G.norm360((Math.atan2(v[0], v[1]) * 180) / Math.PI + W.faces + 180);
  const dateText = () => new Date().toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' });

  /* ---------- drawing ---------- */
  function text(ctx, s, x, y, o) {
    o = o || {};
    ctx.font = font(o.w || 400, o.px || 22); ctx.fillStyle = o.c || C.ink; ctx.textAlign = o.al || 'left'; ctx.textBaseline = o.bl || 'alphabetic';
    ctx.fillText(String(s), x, y);
    return ctx.measureText(String(s)).width;
  }
  /* text broken into lines of at most maxW; returns the y under the last line */
  function wrap(ctx, s, x, y, maxW, lh, o) {
    o = o || {};
    ctx.font = font(o.w || 400, o.px || 22);
    for (const para of String(s || '').split('\n')) {
      let line = '';
      for (const word of para.split(/\s+/)) {
        const t = line ? line + ' ' + word : word;
        if (line && ctx.measureText(t).width > maxW) { text(ctx, line, x, y, o); y += lh; line = word; } else line = t;
      }
      if (line) { text(ctx, line, x, y, o); y += lh; }
    }
    return y;
  }
  const seg = (ctx, a, b) => { ctx.beginPath(); ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.stroke(); };
  function path(ctx, pts, close) { ctx.beginPath(); pts.forEach((p, i) => (i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1]))); if (close !== false) ctx.closePath(); }
  function shape(ctx, pts, o) { path(ctx, pts); if (o.fill) { ctx.fillStyle = o.fill; ctx.fill(); } if (o.stroke) { ctx.strokeStyle = o.stroke; ctx.lineWidth = o.lw || 2; ctx.setLineDash(o.dash || []); ctx.stroke(); ctx.setLineDash([]); } }
  /* a dimension between two page points, its line `off` pixels along the unit normal n */
  function dim(ctx, a, b, n, off, label, o) {
    o = o || {};
    const a2 = [a[0] + n[0] * off, a[1] + n[1] * off], b2 = [b[0] + n[0] * off, b[1] + n[1] * off], px = o.px || 19;
    ctx.strokeStyle = o.c || C.ink2; ctx.lineWidth = 1.5; ctx.setLineDash([]);
    const e = off >= 0 ? 7 : -7;
    seg(ctx, a, [a2[0] + n[0] * e, a2[1] + n[1] * e]); seg(ctx, b, [b2[0] + n[0] * e, b2[1] + n[1] * e]); seg(ctx, a2, b2);
    const dx = b2[0] - a2[0], dy = b2[1] - a2[1], L = Math.hypot(dx, dy) || 1, ux = dx / L, uy = dy / L;
    for (const q of [a2, b2]) seg(ctx, [q[0] - (ux + n[0]) * 6, q[1] - (uy + n[1]) * 6], [q[0] + (ux + n[0]) * 6, q[1] + (uy + n[1]) * 6]);
    // the number reads from the bottom or from the right of the page, never upside down
    let ang = Math.atan2(dy, dx);
    if (ang > Math.PI / 2 - 0.01) ang -= Math.PI; else if (ang < -Math.PI / 2 - 0.01) ang += Math.PI;
    ctx.save();
    ctx.translate((a2[0] + b2[0]) / 2, (a2[1] + b2[1]) / 2); ctx.rotate(ang);
    ctx.font = font(600, px);
    const w = ctx.measureText(label).width;
    ctx.fillStyle = '#FFFFFF'; ctx.fillRect(-w / 2 - 5, -px * 0.72, w + 10, px * 1.36);
    ctx.fillStyle = o.tc || C.ink; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(label, 0, 1);
    ctx.restore();
  }
  /* a round mark with a letter or number */
  function tag(ctx, p, s, o) {
    o = o || {};
    const r = o.r || 17;
    ctx.beginPath(); ctx.arc(p[0], p[1], r, 0, 7); ctx.fillStyle = o.fill || C.green; ctx.fill();
    text(ctx, s, p[0], p[1] + 1, { w: 700, px: r * 1.05, c: '#FFFFFF', al: 'center', bl: 'middle' });
  }
  /* plan mm to page pixels, the front of the house at the bottom of the box */
  function fit2d(bb, box, padPx) {
    const s = Math.min((box.w - 2 * padPx) / Math.max(1, bb[2] - bb[0]), (box.h - 2 * padPx) / Math.max(1, bb[3] - bb[1]));
    const ox = box.x + box.w / 2 - (s * (bb[0] + bb[2])) / 2, oy = box.y + box.h / 2 + (s * (bb[1] + bb[3])) / 2;
    return { s, P: (p) => [ox + s * p[0], oy - s * p[1]], N: (n) => [n[0], -n[1]] };
  }
  function northArrow(ctx, W, x, y) {
    const n = northVec(W), a = Math.atan2(n[0], n[1]);
    ctx.save(); ctx.translate(x, y); ctx.rotate(a);
    path(ctx, [[0, -34], [13, 6], [0, -2], [-13, 6]]); ctx.fillStyle = C.red; ctx.fill();
    ctx.restore();
    text(ctx, 'N', x + Math.sin(a) * 50, y - Math.cos(a) * 50 + 1, { w: 700, px: 22, al: 'center', bl: 'middle' });
    ctx.beginPath(); ctx.arc(x, y, 5, 0, 7); ctx.fillStyle = C.ink; ctx.fill();
  }
  function scaleBar(ctx, T, x, y) {
    const steps = [500, 1000, 2000, 5000, 10000, 20000], len = steps.find((v) => v * T.s > 110) || 20000;
    ctx.strokeStyle = C.ink; ctx.lineWidth = 3; seg(ctx, [x, y], [x + len * T.s, y]);
    ctx.lineWidth = 2; seg(ctx, [x, y - 7], [x, y + 7]); seg(ctx, [x + len * T.s, y - 7], [x + len * T.s, y + 7]);
    text(ctx, len / 1000 + ' m', x + (len * T.s) / 2, y - 12, { px: 18, w: 600, al: 'center' });
  }
  /* a picture set into a box, kept whole, with a hairline round it */
  function picture(ctx, img, box) {
    ctx.fillStyle = C.soft; ctx.fillRect(box.x, box.y, box.w, box.h);
    if (img) {
      const s = Math.min(box.w / img.width, box.h / img.height), w = img.width * s, hh = img.height * s;
      ctx.drawImage(img, box.x + (box.w - w) / 2, box.y + (box.h - hh) / 2, w, hh);
    } else text(ctx, 'The 3D view is not available on this phone', box.x + box.w / 2, box.y + box.h / 2, { al: 'center', c: C.ink3 });
    ctx.strokeStyle = C.line; ctx.lineWidth = 1.5; ctx.strokeRect(box.x, box.y, box.w, box.h);
  }
  /* rows of name and value; returns the y under the table */
  function kvTable(ctx, x, y, w, title, rows, o) {
    o = o || {};
    const rh = o.rh || 50, split = o.split || 0.42;
    if (title) { text(ctx, title, x, y + 26, { w: 700, px: 24, c: C.greenD }); y += 42; }
    ctx.strokeStyle = C.ink; ctx.lineWidth = 2; seg(ctx, [x, y], [x + w, y]);
    for (const [k, v] of rows) {
      text(ctx, k, x + 14, y + rh / 2 + 1, { px: 21, c: C.ink2, bl: 'middle' });
      ctx.font = font(600, 21);
      let val = String(v == null || v === '' ? 'To be confirmed' : v);
      const maxW = w * (1 - split) - 20;
      while (ctx.measureText(val).width > maxW && val.length > 8) val = val.slice(0, -2);
      if (val !== String(v == null || v === '' ? 'To be confirmed' : v)) val += '…';
      text(ctx, val, x + w * split, y + rh / 2 + 1, { px: 21, w: 600, bl: 'middle', c: v == null || v === '' ? C.ink3 : C.ink });
      y += rh;
      ctx.strokeStyle = C.line; ctx.lineWidth = 1.5; seg(ctx, [x, y], [x + w, y]);
    }
    return y;
  }
  /* A table as on SolarSquare's project details page: every cell boxed in black, the names (first
     column) in bold; o.head: the first row is a heading, bold on both sides; o.boldLast: the last row
     bold (a total). Returns the y under it. */
  function boxTable(ctx, x, y, w, rows, o) {
    o = o || {};
    const rh = o.rh || 52, xs = x + w * (o.split || 0.38), px = o.px || 22;
    rows.forEach(([k, v], i) => {
      const bold = (o.head && i === 0) || (o.boldLast && i === rows.length - 1), none = v == null || v === '';
      ctx.strokeStyle = C.ink; ctx.lineWidth = 2; ctx.strokeRect(x, y, w, rh); seg(ctx, [xs, y], [xs, y + rh]);
      text(ctx, k, x + 14, y + rh / 2 + 1, { px, w: 700, bl: 'middle' });
      const full = String(none ? 'To be confirmed' : v);
      let val = full;
      ctx.font = font(bold ? 700 : 400, px);
      while (ctx.measureText(val).width > x + w - xs - 28 && val.length > 8) val = val.slice(0, -2);
      if (val !== full) val += '…';
      text(ctx, val, xs + 14, y + rh / 2 + 1, { px, w: bold ? 700 : 400, bl: 'middle', c: none ? C.ink3 : C.ink });
      y += rh;
    });
    return y;
  }
  /* the same look with columns: the names in a bold row, one row of values under them */
  function boxGrid(ctx, x, y, w, head, vals, o) {
    o = o || {};
    const rh = o.rh || 52, px = o.px || 22, cw = w / head.length;
    [head, vals].forEach((row, r) => row.forEach((t, i) => {
      const cx = x + i * cw;
      ctx.strokeStyle = C.ink; ctx.lineWidth = 2; ctx.strokeRect(cx, y + r * rh, cw, rh);
      text(ctx, String(t), cx + 14, y + r * rh + rh / 2 + 1, { px, w: r ? 400 : 700, bl: 'middle' });
    }));
    return y + 2 * rh;
  }
  /* a table with columns: cols [{ t, w (share), al }], rows of cells; returns the y under it */
  function grid(ctx, x, y, w, cols, rows, o) {
    o = o || {};
    const rh = o.rh || 44, px = o.px || 20, xs = [];
    let cx = x;
    for (const c of cols) { xs.push(cx); cx += w * c.w; }
    ctx.fillStyle = C.soft; ctx.fillRect(x, y, w, rh);
    cols.forEach((c, i) => text(ctx, c.t, c.al === 'right' ? xs[i] + w * c.w - 12 : xs[i] + 12, y + rh / 2 + 1, { px: px - 1, w: 700, c: C.ink2, bl: 'middle', al: c.al || 'left' }));
    ctx.strokeStyle = C.ink; ctx.lineWidth = 2; seg(ctx, [x, y], [x + w, y]);
    y += rh;
    for (const r of rows) {
      r.forEach((v, i) => { if (v && v.tag) tag(ctx, [xs[i] + 28, y + rh / 2], v.tag, { r: 15, fill: v.fill }); else text(ctx, v == null ? '' : v, cols[i].al === 'right' ? xs[i] + w * cols[i].w - 12 : xs[i] + 12, y + rh / 2 + 1, { px, w: i === 1 && o.bold !== false ? 600 : 400, bl: 'middle', al: cols[i].al || 'left' }); });
      y += rh;
      ctx.strokeStyle = C.line; ctx.lineWidth = 1.5; seg(ctx, [x, y], [x + w, y]);
    }
    return y;
  }
  /* The frame of every page: the company's logo and the name of the page, a rule, and at the foot
     the page number. A detail is printed once: the website and the phones on page 1, the customer's
     name on the other pages. No line beside the logo, no credit here (it is on page 1). */
  function frame(ctx, title, p, n, N, sheet) {
    const co = company();
    ctx.fillStyle = '#FFFFFF'; ctx.fillRect(0, 0, PW, PH);
    if (art.logo && art.logo.width && art.logo.height) {
      const r = art.logo.width / art.logo.height, hh = Math.min(84, 520 / r);
      ctx.drawImage(art.logo, MX - 2, 104 - hh, hh * r, hh); marks.logo = true;
    }
    else { ctx.beginPath(); ctx.arc(MX + 17, 77, 17, 0, 7); ctx.fillStyle = C.gold; ctx.fill(); text(ctx, co.name.toUpperCase(), MX + 48, 90, { w: 700, px: 34, c: C.greenD }); }
    text(ctx, title, PW - MX, 90, { w: 600, px: 32, al: 'right' });
    ctx.strokeStyle = C.green; ctx.lineWidth = 3; seg(ctx, [MX, 118], [PW - MX, 118]);
    ctx.strokeStyle = C.line; ctx.lineWidth = 1.5; seg(ctx, [MX, PH - 92], [PW - MX, PH - 92]);
    if (sheet) {
      text(ctx, [p.site.customer, projectId(p)].filter(Boolean).join('   ·   '), MX, PH - 58, { px: 18, c: C.ink2 });
      text(ctx, dateText(), PW - MX, PH - 58, { px: 18, c: C.ink2, al: 'right' });
      return;
    }
    text(ctx, n === 1 ? [co.web, co.phone].filter(Boolean).join('   ·   ') : p.site.customer || '', MX, PH - 58, { px: 18, c: C.ink2 });
    text(ctx, 'Page ' + n + ' of ' + N, PW - MX, PH - 58, { px: 18, c: C.ink2, al: 'right' });
  }
  /* what was drawn on the page being made, for the tests: the logo, the credit */
  let marks = {};
  const caption = (ctx, s, y) => wrap(ctx, s, MX, y, PW - 2 * MX, 30, { px: 21, c: C.ink2 });

  /* ---------- 3D pictures ---------- */
  // Every 3D picture is lit by the sun of 21 December at noon and seen from an angle the app works out
  // for itself (views.js): never the camera, the day or the time left on the screen.
  const PIC_HOUR = 12;
  const VW = RP.views, yawTo = VW.yawTo;
  const around = (bb, padMm) => [bb[0] - padMm, bb[1] - padMm, bb[2] + padMm, bb[3] + padMm];
  /* a picture w by hh px: pose(aspect) gives the camera for that shape of picture; hour: the sun on
     21 December */
  function snap(w, hh, pose, hour) {
    return SC.shot(w, hh, () => {
      SC.setSun(SH.sunAt(A.S.location, A.state.res.W.faces, '12-21', hour == null ? PIC_HOUR : hour));
      const to = pose(w / hh);
      if (to) CAM.go(to, { now: true, keepOut: false });
    });
  }
  /* a true plan of the box (mm, [x0, y0, z0, x1, y1, z1]): straight down at every point, so a high
     thing is not drawn further out than it stands */
  const snapPlan = (w, hh, box, hour) => SC.shot(w, hh, () => SC.setSun(SH.sunAt(A.S.location, A.state.res.W.faces, '12-21', hour == null ? PIC_HOUR : hour)), [box[0], box[1], box[3], box[4], box[5]]);
  const bestPose = (res, o) => (aspect) => VW.best(res, Object.assign({ aspect, margin: 0.05 }, o));
  /* our house, what stands on it and what is close round it, from the ground up */
  const siteBox = (res) => VW.box(res, { pad: 2500 });
  const firstTable = (res) => res.ours.find((k) => k.kg) || res.ours[0];

  /* ---------- the pages ---------- */
  function cover(ctx, x) {
    const { p, res, S } = x, sh = res.shade;
    picture(ctx, snap(1100, 700, bestPose(res)), { x: MX, y: TOP, w: PW - 2 * MX, h: 700 });
    let y = TOP + 700 + 70;
    text(ctx, 'Rooftop solar design', MX, y, { w: 700, px: 52, c: C.greenD });
    y += 56;
    text(ctx, p.site.customer || 'Customer', MX, y, { w: 600, px: 34 });
    y += 38;
    if (p.site.address) y = wrap(ctx, p.site.address, MX, y, PW - 2 * MX, 30, { px: 23, c: C.ink2 }) + 4;
    text(ctx, [projectId(p), dateText(), p.site.executive ? 'Prepared by ' + p.site.executive : ''].filter(Boolean).join('   ·   '), MX, y + 8, { px: 21, c: C.ink3 });
    y += 54;
    const g0 = res.ours[0];
    const facts = [
      [kwText(res.kwp) + ' kWp', 'System size'],
      [res.count + ' × ' + p.solar.watt + ' W', 'Panels'],
      [g0 ? Math.round(g0.tiltDeg * 10) / 10 + '° · ' + Math.round(g0.facing) + '° ' + RP.sun.compass(g0.facing) : 'Not placed', 'Tilt and facing'],
      [sh ? Math.round(sh.score * 100) + '%' : 'Not counted', 'Sun score'],
      [res.units != null ? U.num(Math.round(res.units / 10) * 10) + '*' : 'Not counted', 'Units a year*'],
      [g0 ? mm(g0.front) + ' to ' + mm(g0.back) + ' mm' : 'Not placed', 'Panel height above roof'],
    ];
    const cw = (PW - 2 * MX - 2 * 22) / 3;
    facts.forEach(([v, k], i) => {
      const bx = MX + (i % 3) * (cw + 22), by = y + Math.floor(i / 3) * 142;
      ctx.fillStyle = C.soft; ctx.fillRect(bx, by, cw, 120);
      ctx.fillStyle = C.green; ctx.fillRect(bx, by, 6, 120);
      text(ctx, v, bx + 26, by + 58, { w: 700, px: 32 });
      text(ctx, k, bx + 26, by + 94, { px: 20, c: C.ink2 });
    });
    y += 2 * 142 + 30;
    text(ctx, 'Structure: ' + structureText(p, res), MX, y, { px: 23, w: 600 });
    wrap(ctx, '*Estimate, from the sun data for ' + (S.location.name || 'Agra') + ' and the roof as measured. Actual generation depends on weather, cleaning and grid availability.', MX, y + 42, PW - 2 * MX, 28, { px: 19, c: C.ink2 });
    // the app and its developer: here and on no other page
    const yb = PH - 92 - 32;
    let cx = MX;
    if (art.icon) { ctx.drawImage(art.icon, cx, yb - 27, 36, 36); cx += 46; }
    cx += text(ctx, APP.name, cx, yb, { w: 700, px: 21, c: C.greenD }) + 10;
    text(ctx, APP.line, cx, yb, { px: 20, c: C.ink2 });
    ctx.font = font(600, 20);
    const nw = ctx.measureText(APP.by).width;
    text(ctx, APP.by, PW - MX, yb, { px: 20, w: 600, al: 'right' });
    text(ctx, 'Developed by', PW - MX - nw - 8, yb, { px: 20, c: C.ink2, al: 'right' });
    marks.credit = true;
  }
  /* Page 2 as SolarSquare's project details page (Bharat, 7 Dec 2026: "the table like them exactly"):
     the same rows with the same names in the same order, each table boxed in black with the names in
     bold, the additional charges in rupees as plain numbers under "In Rupees/-", the company's standing
     points numbered under Additional Note, then the cable lengths. Every row is printed, also a charge
     or a length of nothing; a detail nobody typed says so. */
  function details(ctx, x) {
    const { p, res } = x, d = docOf(p), co = company(), w = PW - 2 * MX, n = (v) => (v ? U.num(v) : '0');
    let y = boxTable(ctx, MX, TOP + 24, w, [
      ['Client Name', p.site.customer], ['ST Green Id', projectId(p)], ['Project Capacity', kwText(res.kwp) + ' kWp'],
      ['Structure Type', structureText(p, res)], ['Inverter Location', d.inverter], ['Payment Type', d.payment],
      ['Excess Cable Consumption', d.excess], ['Overhang Possibility', overhangText(res, 'Not Overhang')], ['Offering Type', d.offering],
    ]);
    y = boxTable(ctx, MX, y + 46, w, [
      ['Additional Charges', 'In Rupees/-'], ['Extra Cable Cost', n(d.chCable)], ['Inverter Location Charge', n(d.chInverter)],
      ['Convenience fees', n(d.chFee)], ['Total Additional Charges', n((+d.chCable || 0) + (+d.chInverter || 0) + (+d.chFee || 0))],
    ], { head: true, boldLast: true });
    const points = pointsOf(co);
    if (points.length) {
      text(ctx, 'Additional Note', MX - 8, y + 72, { w: 700, px: 27 });
      y += 120;
      points.forEach((t, i) => { text(ctx, i + 1 + '.', MX + 24, y, { px: 22 }); y = wrap(ctx, t, MX + 58, y, w - 64, 32, { px: 22 }) + 8; });
      y -= 40;
    }
    y = boxGrid(ctx, MX + 20, y + 96, w - 40, ['DC', 'AC', 'LA', 'Earthing', 'Conduit'], [d.dc, d.ac, d.la, d.earth, d.conduit].map(n));
    // the Notes and approval page not in this PDF: the project's notes are printed here, never lost
    if (approval() === 'last') return;
    for (const [title, s] of [['Notes', [p.site.notes, d.notes].filter((t) => t && t.trim()).join('\n')], ['Before installation, the customer will arrange', d.must]]) {
      if (!s || !s.trim() || y > BOT - 110) continue;
      text(ctx, title, MX, y + 66, { w: 700, px: 24, c: C.greenD });
      y = wrap(ctx, s, MX, y + 104, w, 30, { px: 21 }) - 26;
    }
  }
  /* The roof from straight above, to scale. The list of tables is printed only when there is more
     than one: with one table it would repeat page 1. */
  function topView(ctx, x) {
    const { p, res } = x, many = res.ours.length > 1, box = { x: MX, y: TOP, w: PW - 2 * MX, h: many ? 1180 : 1400 }, site = siteBox(res);
    picture(ctx, snapPlan(1100, box.h, site), box);
    northArrow(ctx, res.W, box.x + box.w - 80, box.y + 96);
    const s = Math.min(box.w / (site[3] - site[0]), box.h / (site[4] - site[1]));
    ctx.fillStyle = 'rgba(255,255,255,0.88)'; ctx.fillRect(box.x + 16, box.y + box.h - 74, 230, 58);
    scaleBar(ctx, { s }, box.x + 36, box.y + box.h - 34);
    let y = box.y + box.h + 44;
    if (many) y = grid(ctx, MX, y, PW - 2 * MX, [{ t: 'Table', w: 0.16 }, { t: 'Set', w: 0.3 }, { t: 'Panels', w: 0.14 }, { t: 'Tilt', w: 0.12 }, { t: 'Facing', w: 0.12 }, { t: 'Height (mm)', w: 0.16 }],
      res.ours.slice(0, 5).map((g) => [g.name, g.size ? setLabel(p.solar.kit || K.KIT, g.size) : g.rows + ' × ' + g.cols, String(g.count), Math.round(g.tiltDeg * 10) / 10 + '°', Math.round(g.facing) + '° ' + RP.sun.compass(g.facing), mm(g.front) + ' to ' + mm(g.back)]), { px: 19 });
    if (!res.ours.length) caption(ctx, 'No panels are placed yet.', y + 40);
  }
  /* two more sides of the roof: the picture of page 1 is not shown again */
  function isoViews(ctx, x) {
    const hh = 690, w = PW - 2 * MX, res = x.res, asp = 1100 / hh;
    const one = VW.best(res, { aspect: asp, margin: 0.05 });
    const two = VW.best(res, { aspect: asp, margin: 0.05, side: -1, avoid: [one.yaw], pitch: 1.0 });
    const three = VW.best(res, { aspect: asp, margin: 0.05, pitch: 0.72, avoid: [one.yaw, two.yaw], yaws: [one.yaw + Math.PI, two.yaw + Math.PI, one.yaw + 2.3, one.yaw - 2.3, two.yaw + 2.3, two.yaw - 2.3] });
    picture(ctx, snap(1100, hh, () => two), { x: MX, y: TOP, w, h: hh });
    picture(ctx, snap(1100, hh, () => three), { x: MX, y: TOP + hh + 30, w, h: hh });
    caption(ctx, 'The roof from two more sides, with the shadows of 21 December at noon.', TOP + 2 * hh + 76);
  }

  /* the roof and what stands on it: outlines, wall lengths, a mark on every item */
  function roofPlan(ctx, W, box, o) {
    o = o || {};
    const H = W.house, T = fit2d(H.bb, box, o.pad || 120);
    shape(ctx, H.poly.map(T.P), { fill: '#FAFAF7', stroke: C.wall, lw: 4 });
    if (H.par) shape(ctx, H.inner.map(T.P), { stroke: C.ink3, lw: 1.5 });
    const n = H.poly.length;
    for (let i = 0; i < n; i++) {
      const e = G.edge(H.poly, i);
      if (o.walls !== false) dim(ctx, T.P(e.a), T.P(e.b), T.N(e.n), 46, mm(e.len), { px: 20 });
      const mid = T.P([(e.a[0] + e.b[0]) / 2 - e.n[0] * 0, (e.a[1] + e.b[1]) / 2]);
      text(ctx, 'Wall ' + (i + 1) + (i === 0 ? ' (front)' : ''), mid[0] + T.N(e.n)[0] * (o.walls === false ? 34 : 88), mid[1] + T.N(e.n)[1] * (o.walls === false ? 34 : 88) + 1, { px: 17, c: C.ink3, al: 'center', bl: 'middle' });
    }
    return T;
  }
  function drawBlock(ctx, T, w, o) {
    const pts = w.poly.map(T.P);
    shape(ctx, pts, { fill: o.fill || '#E9EBE6', stroke: o.stroke || C.ink2, lw: o.lw || 2, dash: w.shape === 'zone' || w.shape === 'hole' ? [7, 5] : [] });
  }
  const sizeText = (w) => (w.round ? '⌀ ' + mm(w.b.d || 0) : mm(G.edge(w.poly, 0).len) + ' × ' + mm(G.edge(w.poly, 1).len)) + (w.shape === 'zone' ? '' : ' × ' + mm(w.h) + ' h');
  function roofDims(ctx, x) {
    const { res } = x, W = res.W, H = W.house, box = { x: MX, y: TOP, w: PW - 2 * MX, h: 900 };
    const T = roofPlan(ctx, W, box), items = W.list.filter((w) => w.own && w.id !== H.id && w.shape !== 'zone').slice(0, 14);
    items.forEach((w, i) => { drawBlock(ctx, T, w, {}); tag(ctx, T.P(w.c), String(i + 1), { r: 15 }); });
    northArrow(ctx, W, box.x + box.w - 70, box.y + 80);
    scaleBar(ctx, T, box.x + 20, box.y + box.h - 24);
    let y = box.y + box.h + 30;
    const par = H.par ? (H.par.same ? 'Parapet ' + mm(H.par.h) + ' high, ' + mm(H.par.t) + ' thick on all walls.' : 'Parapet by wall: ' + H.par.edges.map((e, i) => (i + 1) + ': ' + (e.h > 0 ? mm(e.h) : 'none')).join(', ') + ' (mm high).') : 'No parapet entered.';
    y = caption(ctx, 'Roof area ' + (H.area / 1e6).toFixed(1) + ' m². ' + par + ' Lengths in mm, outside to outside.', y + 8) + 12;
    if (items.length) grid(ctx, MX, y, PW - 2 * MX, [{ t: 'No.', w: 0.08 }, { t: 'On the roof', w: 0.27 }, { t: 'Size (mm)', w: 0.33 }, { t: 'From the walls (mm)', w: 0.32 }],
      items.map((w, i) => [{ tag: String(i + 1) }, w.label, sizeText(w), w.parent && w.parent !== H.id ? 'On the ' + W.by.get(w.parent).label.toLowerCase() : PL.wallDists(W, w).slice(0, 2).map((d) => 'wall ' + (d.i + 1) + ': ' + mm(Math.max(0, d.d))).join(', ')]), { rh: Math.min(44, Math.floor((BOT - y - 50) / (items.length + 1))), px: 19 });
  }
  function shadowObjects(ctx, x) {
    const { res } = x, W = res.W, H = W.house, w0 = PW - 2 * MX;
    const things = W.list.filter((w) => !w.own && !w.parent).slice(0, 12);
    const pts = VW.sitePoints(W, (H ? H.top : 0) + 15000), all = [W.bb[0], W.bb[1], 0, W.bb[2], W.bb[3], Math.max(...pts.map((q) => q[2]))];
    picture(ctx, snap(1100, 560, bestPose(res, { box: all, points: pts, pitch: 0.62 })), { x: MX, y: TOP, w: w0, h: 560 });
    const box = { x: MX, y: TOP + 590, w: w0, h: 500 };
    ctx.strokeStyle = C.line; ctx.lineWidth = 1.5; ctx.strokeRect(box.x, box.y, box.w, box.h);
    const T = fit2d(things.length ? W.bb : H.bb, box, 50);
    shape(ctx, H.poly.map(T.P), { fill: C.mint, stroke: C.green, lw: 3 });
    const hc = T.P(H.c); text(ctx, 'Our roof', hc[0], hc[1], { px: 18, w: 600, c: C.greenD, al: 'center', bl: 'middle' });
    things.forEach((w, i) => { drawBlock(ctx, T, w, { fill: '#E3E4E8' }); tag(ctx, T.P(w.c), String.fromCharCode(65 + i), { r: 15, fill: C.ink2 }); });
    northArrow(ctx, W, box.x + box.w - 60, box.y + 70);
    scaleBar(ctx, T, box.x + 20, box.y + box.h - 22);
    let y = box.y + box.h + 34;
    if (!things.length) { caption(ctx, 'Nothing taller than the roof is entered around it.', y + 10); return; }
    const roof = H.top;
    grid(ctx, MX, y, w0, [{ t: '', w: 0.08 }, { t: 'Around the roof', w: 0.3 }, { t: 'Height above our roof (mm)', w: 0.26 }, { t: 'Gap to our house (mm)', w: 0.2 }, { t: 'Side', w: 0.16 }],
      things.map((w, i) => {
        const top = Math.max(...W.list.filter((k) => k.root === w.id).map((k) => k.z1 + (k.par ? k.par.h : 0)));
        // the gap: the nearest the two outlines come to each other
        let gap = Infinity;
        for (const v of w.poly) gap = Math.min(gap, G.inPoly(H.poly, v[0], v[1]) ? 0 : G.distToPoly(H.poly, v));
        for (const v of H.poly) gap = Math.min(gap, G.inPoly(w.poly, v[0], v[1]) ? 0 : G.distToPoly(w.poly, v));
        return [{ tag: String.fromCharCode(65 + i), fill: C.ink2 }, w.label, top > roof + 50 ? mm(top - roof) : 'Not higher than our roof', gap < 30 ? 'Touching' : mm(gap), RP.sun.compass(bearing(W, [w.c[0] - H.c[0], w.c[1] - H.c[1]]))];
      }), { rh: Math.min(44, Math.floor((BOT - y - 30) / (things.length + 1))), px: 19 });
  }
  /* the columns of every table on the roof, with what the mason needs to mark them */
  function structurePlan(ctx, x) {
    const { p, res } = x, W = res.W, box = { x: MX, y: TOP, w: PW - 2 * MX, h: 930 };
    const T = roofPlan(ctx, W, box, { walls: false, pad: 110 });
    for (const w of W.list) if (w.own && w.id !== W.house.id && w.shape !== 'zone') drawBlock(ctx, T, w, { fill: '#EFEFEA', stroke: C.ink3, lw: 1.5 });
    const rows = [];
    for (const g of res.ours) {
      shape(ctx, (g.foot || []).map(T.P), { stroke: C.ink3, lw: 1.5, dash: [8, 6] });
      const at = (q) => T.P(g.at(q[0], q[1]));
      for (const s of g.steel || []) {
        if (s.type === 'rafter' || s.type === 'purlin' || s.type === 'rear') { ctx.strokeStyle = SC.CODE[s.type]; ctx.lineWidth = s.type === 'rear' ? 2 : 4; ctx.setLineDash(s.type === 'rear' ? [6, 5] : []); seg(ctx, at(s.a), at(s.b)); ctx.setLineDash([]); }
      }
      const refs = g.blockFoot && g.surf ? PL.distsFrom(g.blockFoot, g.surf.inner, true).slice(0, 2) : [];
      const from = (l, d) => Math.round(-((l.x - d.e.a[0]) * d.e.n[0] + (l.y - d.e.a[1]) * d.e.n[1]));
      const legs = g.legs.slice().sort((a, b) => (a.front === b.front ? (a.su || 0) - (b.su || 0) : a.front ? -1 : 1));
      for (const l of legs) {
        const sq = l.sq ? l.sq.map(T.P) : G.rect(l.x, l.y, 200, 200, 0).map(T.P);
        shape(ctx, sq, { fill: '#C9C9C2', stroke: C.ink, lw: 1.5 });
        const c = T.P([l.x, l.y]);
        ctx.beginPath(); ctx.arc(c[0], c[1], 5, 0, 7); ctx.fillStyle = SC.CODE.column; ctx.fill();
        if (l.name) text(ctx, l.name, c[0] + 12, c[1] - 12, { px: 17, w: 700 });
        if (rows.length < 16 && l.name) rows.push([g.name, l.name, mm(l.len), refs.map((d) => 'wall ' + (d.i + 1) + ': ' + mm(from(l, d))).join(', ') || 'On the roof']);
      }
      // the nearest block to each of the two walls, drawn as a dimension
      for (const d of refs) {
        const l = legs.slice().sort((a, b) => from(a, d) - from(b, d))[0];
        if (!l) continue;
        const dist = from(l, d), a = T.P([l.x, l.y]), b = T.P([l.x + d.e.n[0] * dist, l.y + d.e.n[1] * dist]), n = T.N(d.e.d);
        dim(ctx, a, b, n, 26, mm(dist), { px: 18, tc: C.blue, c: C.blue });
      }
      if (g.kg && legs.length >= 4) {
        const F = legs.filter((l) => l.front), Bk = legs.filter((l) => !l.front), n = T.N([-g.v[0], -g.v[1]]);
        for (let i = 0; i + 1 < F.length; i++) dim(ctx, T.P([F[i].x, F[i].y]), T.P([F[i + 1].x, F[i + 1].y]), n, 54, mm(Math.hypot(F[i + 1].x - F[i].x, F[i + 1].y - F[i].y)), { px: 18 });
        dim(ctx, T.P([F[F.length - 1].x, F[F.length - 1].y]), T.P([Bk[Bk.length - 1].x, Bk[Bk.length - 1].y]), T.N(g.u), 54, mm(g.kg.kit.frame.A), { px: 18 });
        ctx.strokeStyle = C.ink3; ctx.lineWidth = 1.5; ctx.setLineDash([4, 5]); seg(ctx, T.P([F[0].x, F[0].y]), T.P([Bk[1].x, Bk[1].y])); ctx.setLineDash([]);
      }
    }
    northArrow(ctx, W, box.x + box.w - 70, box.y + 80);
    scaleBar(ctx, T, box.x + 20, box.y + box.h - 24);
    let y = box.y + box.h + 26;
    const g0 = res.ours.find((g) => g.kg);
    const key = [['column', 'Columns on civil blocks'], ['rafter', 'Rafters'], ['purlin', 'Purlins'], ['rear', 'Rear bracing']];
    let kx = MX;
    for (const [k, t] of key) { ctx.fillStyle = SC.CODE[k]; ctx.fillRect(kx, y, 26, 12); kx += 36; kx += text(ctx, t, kx, y + 12, { px: 18, c: C.ink2 }) + 28; }
    y += 40;
    if (g0) y = caption(ctx, 'F: front (low) columns. B: back columns. Numbered left to right, seen from the front. Block centres are measured from the inside face of the walls. Check diagonal F1 to B2: ' + mm(g0.kg.diagBay) + ' mm. Civil block ' + mm(g0.kg.civil.l) + ' × ' + mm(g0.kg.civil.w) + ' × ' + mm(g0.kg.civil.h) + ' mm.', y + 6) + 6;
    if (rows.length) grid(ctx, MX, y, PW - 2 * MX, [{ t: 'Table', w: 0.16 }, { t: 'Column', w: 0.12 }, { t: 'Length (mm)', w: 0.18 }, { t: 'Block centre from the walls (mm)', w: 0.54 }], rows, { rh: Math.min(40, Math.floor((BOT - y - 10) / (rows.length + 1))), px: 18 });
    else if (!res.ours.length) caption(ctx, 'No panels are placed yet.', y + 10);
  }
  /* a site worker drawn to scale, facing us: 1,700 mm to the top of the helmet. v: where the
     person stands (mm along the drawing), s: pixels per mm, Q(v, z): mm to page pixels */
  function worker(ctx, Q, v, s) {
    const P = (x, z) => Q(v + x, z), ink = '#1F2328';
    const poly = (pts, fill) => shape(ctx, pts.map(([x, z]) => P(x, z)), { fill, stroke: ink, lw: 1 });
    const oval = (x, z, rx, rz, fill, a0, a1) => { const c = P(x, z); ctx.beginPath(); ctx.ellipse(c[0], c[1], rx * s, rz * s, 0, a0 || 0, a1 || Math.PI * 2); if (a1) ctx.closePath(); ctx.fillStyle = fill; ctx.fill(); ctx.strokeStyle = ink; ctx.lineWidth = 1; ctx.stroke(); };
    const skin = '#B47C58', blue = '#2D5DAE', band = '#E4E9EC';
    for (const k of [-1, 1]) {
      poly([[k * 238, 1372], [k * 262, 1300], [k * 268, 820], [k * 206, 820], [k * 190, 1290]], blue);          // arm
      oval(k * 236, 778, 40, 52, skin);                                                                              // hand
      poly([[k * 52, 92], [k * 140, 92], [k * 168, 905], [k * 6, 905]], '#2C333D');                             // leg
      poly([[k * 36, 0], [k * 172, 0], [k * 168, 52], [k * 146, 96], [k * 48, 96], [k * 36, 52]], '#3A2A1F');    // boot
    }
    poly([[-178, 900], [178, 900], [178, 940], [-178, 940]], '#1E2227');                                          // belt
    poly([[-176, 935], [176, 935], [196, 1300], [218, 1384], [182, 1442], [62, 1466], [-62, 1466], [-182, 1442], [-218, 1384], [-196, 1300]], blue);
    const half = (z) => 176 + ((z - 935) / (1300 - 935)) * 20;
    for (const z of [1060, 1145]) poly([[-half(z), z], [half(z), z], [half(z + 32), z + 32], [-half(z + 32), z + 32]], band);
    ctx.strokeStyle = '#1C3E78'; ctx.lineWidth = 1.2; seg(ctx, P(0, 940), P(0, 1462));
    poly([[-40, 1440], [40, 1440], [40, 1496], [-40, 1496]], skin);                                               // neck
    for (const k of [-1, 1]) oval(k * 92, 1562, 15, 27, skin);                                                    // ears
    oval(0, 1566, 92, 112, skin);                                                                                  // head
    ctx.fillStyle = ink; for (const k of [-1, 1]) { const e = P(k * 33, 1578); ctx.beginPath(); ctx.arc(e[0], e[1], Math.max(1.2, 9 * s), 0, 7); ctx.fill(); }
    oval(0, 1602, 120, 98, '#F4C21B', Math.PI, Math.PI * 2);                                                       // helmet
    poly([[-12, 1606], [12, 1606], [12, 1698], [-12, 1698]], '#E2AE10');
    poly([[-146, 1590], [146, 1590], [146, 1610], [-146, 1610]], '#E2AE10');                                      // its brim
  }
  /* one frame of the kit from its side, to scale, with the heights */
  function sideDrawing(ctx, g, box) {
    const kg = g.kg, f = kg.kit.frame, cv = kg.civil, P = kg.panel, hat = f.hat.h, Tk = P.T || 35;
    const v0 = kg.at(kg.lo, hat)[0], v1 = kg.at(kg.hi, hat)[0], vMin = v0 - 900, vMax = v1 + 600, zMax = kg.topEdge + 350;
    const s = Math.min(box.w / (vMax - vMin), box.h / (zMax + 260)), ox = box.x + (box.w - s * (vMax - vMin)) / 2 - s * vMin, oy = box.y + box.h - 150;
    const Q = (v, z) => [ox + s * v, oy - s * z], at = (a, m) => { const q = kg.at(a, m); return Q(q[0], q[1]); };
    // the roof
    ctx.fillStyle = '#ECECE6'; ctx.fillRect(Q(vMin, 0)[0], oy, s * (vMax - vMin), 26);
    ctx.strokeStyle = C.wall; ctx.lineWidth = 3; seg(ctx, Q(vMin, 0), Q(vMax, 0));
    // a worker under the panels, behind the frame: the room below them, to scale
    const pv = kg.vF + (kg.vB - kg.vF) * 0.45;
    worker(ctx, Q, pv, s);
    dim(ctx, Q(pv - 290, 0), Q(pv - 290, 1700), [-1, 0], 22, mm(1700), { px: 17, c: C.ink3, tc: C.ink2 });
    for (const [v, top] of [[kg.vF, kg.colTopF], [kg.vB, kg.colTopB]]) {
      if (cv.h > 0) shape(ctx, [Q(v - cv.w / 2, 0), Q(v + cv.w / 2, 0), Q(v + cv.w / 2, cv.h), Q(v - cv.w / 2, cv.h)], { fill: '#C9C9C2', stroke: C.ink2, lw: 1.5 });
      shape(ctx, [Q(v - f.colW / 2, kg.base), Q(v + f.colW / 2, kg.base), Q(v + f.colW / 2, top), Q(v - f.colW / 2, top)], { fill: SC.CODE.column, stroke: C.ink, lw: 1 });
    }
    shape(ctx, [at(0, 0), at(f.rafter, 0), at(f.rafter, -f.rafterDeep), at(0, -f.rafterDeep)], { fill: SC.CODE.rafter, stroke: C.ink, lw: 1 });
    const along = f.D + f.A / kg.cos - f.side.rafterBack;
    ctx.strokeStyle = SC.CODE.side; ctx.lineWidth = 4; seg(ctx, Q(kg.vB, kg.colTopB - f.side.colDown), at(along, -f.rafterDeep / 2));
    for (const e of f.E) shape(ctx, [at(e - 35, 0), at(e + 35, 0), at(e + 35, hat), at(e - 35, hat)], { fill: SC.CODE.purlin, stroke: C.ink, lw: 1 });
    for (const [a0, a1] of [[kg.lo, kg.lo + P.L], [kg.hi - P.L, kg.hi]]) shape(ctx, [at(a0, hat), at(a1, hat), at(a1, hat + Tk), at(a0, hat + Tk)], { fill: '#22303C', stroke: C.ink, lw: 1 });
    // the heights and the lengths
    const lowP = at(kg.lo, hat), hiP = at(kg.hi, hat + Tk);
    dim(ctx, [lowP[0], oy], lowP, [-1, 0], 34, mm(kg.lowEdge), { px: 19 });
    dim(ctx, [hiP[0], oy], hiP, [1, 0], 34, mm(kg.topEdge), { px: 19 });
    dim(ctx, Q(kg.vF, 0), Q(kg.vB, 0), [0, 1], 62, mm(f.A), { px: 19 });
    dim(ctx, [lowP[0], oy], Q(kg.vF, 0), [0, 1], 62, mm(kg.pastFront), { px: 18 });
    dim(ctx, Q(kg.vB, 0), [hiP[0], oy], [0, 1], 62, mm(kg.pastBack), { px: 18 });
    dim(ctx, [lowP[0], oy], [hiP[0], oy], [0, 1], 112, mm(hiP[0] / s - lowP[0] / s) + ' on plan', { px: 19 });
    text(ctx, mm(f.colFront), Q(kg.vF, 0)[0] + 16, Q(0, kg.base + f.colFront / 2)[1], { px: 18, w: 600, c: C.blue });
    text(ctx, mm(f.colBack), Q(kg.vB, 0)[0] + 16, Q(0, kg.base + f.colBack / 2)[1], { px: 18, w: 600, c: C.blue });
    const tp = at(f.rafter * 0.5, hat + Tk + 240);
    text(ctx, 'Tilt ' + Math.round(kg.tiltDeg * 10) / 10 + '°', tp[0], tp[1], { px: 21, w: 700, al: 'center' });
  }
  function sideViews(ctx, x) {
    const { res } = x, g = firstTable(res), w = PW - 2 * MX;
    if (!g) { caption(ctx, 'No panels are placed yet.', TOP + 60); return; }
    const hw = (w - 24) / 2, near = VW.box(res, { table: g, pad: 600 });
    const y0 = yawTo(g.v), ys = yawTo(g.u), yb = yawTo([-g.u[0], -g.u[1]]);
    // the worker stands under the panels here: the room below them shows
    SC.setPerson(VW.personSpot(res, 'under') || x.person);
    const name = (yaw) => { const d = Math.abs(Math.atan2(Math.sin(yaw - y0), Math.cos(yaw - y0))); return d < 0.45 ? 'From the front' : d < 1.15 ? 'From the front, at an angle' : d < 2.0 ? 'From the side' : 'From the back'; };
    const views = [{ yaws: [y0, y0 + 0.4, y0 - 0.4, y0 + 0.8, y0 - 0.8] }, { yaws: [ys, yb, ys - 0.4, yb + 0.4, ys + 0.4, yb - 0.4, y0 + 0.9, y0 - 0.9] }];
    try {
      views.forEach((v, i) => {
        const pose = VW.best(res, { aspect: 538 / 520, box: near, table: g, yaws: v.yaws, pitch: 0.22, margin: 0.06, avoid: i ? [views[0].pose.yaw] : null });
        v.pose = pose;
        picture(ctx, snap(538, 520, () => pose), { x: MX + i * (hw + 24), y: TOP, w: hw, h: 520 });
        text(ctx, name(pose.yaw), MX + i * (hw + 24), TOP + 554, { px: 20, c: C.ink2 });
      });
    } finally { SC.setPerson(x.person); }
    const box = { x: MX, y: TOP + 600, w, h: 760 };
    if (g.kg) {
      sideDrawing(ctx, g, box);
      caption(ctx, g.name + ', one frame from the side, to scale. Heights are above the roof the table stands on, with a civil block of ' + mm(g.kg.civil.h) + ' mm. Lengths in mm.', box.y + box.h + 40);
    } else caption(ctx, g.name + ': low edge ' + mm(g.front) + ' mm and high edge ' + mm(g.back) + ' mm above the roof, tilt ' + Math.round(g.tiltDeg * 10) / 10 + '°.', box.y + 60);
  }
  function colourCoding(ctx, x) {
    const { p, res } = x, kit = p.solar.kit || K.KIT, set = kit.sets[p.solar.structure.set] || kit.sets.hdg, w = PW - 2 * MX;
    const g0 = firstTable(res);
    SC.build(res, p, { code: true, noGlass: true, person: VW.personSpot(res, 'under') });
    let img = null;
    try { img = snap(1100, 760, bestPose(res, { box: VW.box(res, { tables: true, pad: 700 }), table: g0, pitch: 0.5 })); } finally { SC.build(res, p, { person: x.person }); }
    picture(ctx, img, { x: MX, y: TOP, w, h: 760 });
    const g = res.ours.find((k) => k.kg), f = kit.frame;
    if (!g) { caption(ctx, 'This plan uses a site-cut structure. Member colours apply to the prefab kit.', TOP + 810); return; }
    const z = K.sizeOf(kit, g.size), cv = g.kg.civil;
    const rows = [
      ['column', 'Columns', set.column, mm(f.colFront) + ' front, ' + mm(f.colBack) + ' back'],
      ['rafter', 'Rafters', set.rafter, mm(f.rafter)],
      ['purlin', 'Purlins', set.purlin, [...new Set(z.purlin)].map(mm).join(', ') + ', lapped ' + mm(kit.lap)],
      ['side', 'Side bracing', f.side.sec + ', ' + set.side, 'One per frame'],
      ['rear', 'Rear bracing', set.rear, [...new Set(K.baysOf(z).filter((b) => b.rear).map((b) => b.rear))].map(mm).join(', ')],
      ['plate', 'Base plates', mm(f.plate[0]) + ' × ' + mm(f.plate[1]) + ' × ' + f.plate[2], 'Chemical anchors'],
      ['block', 'Civil blocks', 'Concrete', mm(cv.l) + ' × ' + mm(cv.w) + ' × ' + mm(cv.h)],
    ];
    const y = grid(ctx, MX, TOP + 800, w, [{ t: '', w: 0.08 }, { t: 'Member', w: 0.2 }, { t: 'Section and finish', w: 0.42 }, { t: 'Length (mm)', w: 0.3 }], rows.map(([k, n, s, l]) => [{ tag: ' ', fill: SC.CODE[k] }, n, s, l]), { px: 19, rh: 48 });
    caption(ctx, 'Fasteners: SS 304 nuts and bolts. Structure for ' + g.name + ': ' + setLabel(kit, g.size) + '.', y + 44);
  }
  function sunShade(ctx, x) {
    const { p, res, S } = x, sh = res.shade, w = PW - 2 * MX, cw = (w - 2 * 20) / 3;
    [9, 12, 15].forEach((hr, i) => {
      const bx = MX + i * (cw + 20);
      picture(ctx, snapPlan(353, 420, siteBox(res), hr), { x: bx, y: TOP, w: cw, h: 420 });
      text(ctx, '21 December, ' + hourText(hr), bx, TOP + 452, { px: 20, w: 600 });
    });
    let y = TOP + 500;
    y = caption(ctx, '21 December is the day of the longest shadows. If the panels are clear on this day they are clear all year.', y + 8) + 10;
    const dec = sh ? (sh.decPanels ? sh.decPanels + ' of ' + res.count : 'None') : 'Not counted';
    y = kvTable(ctx, MX, y, w, 'Sun and shade', [
      ['Sun score, whole year', sh ? Math.round(sh.score * 100) + '%' : 'Not counted'],
      ['Panels with shade on 21 December, ' + hourText(S.checkFrom) + ' to ' + hourText(S.checkTo), dec],
      ['Estimated generation*', res.units != null ? U.num(Math.round(res.units / 10) * 10) + ' units a year*' : 'Not counted'],
    ], { split: 0.6 });
    y = wrap(ctx, '*Estimate, from the sun data for ' + (S.location.name || 'Agra') + ' and the roof as measured. Actual generation depends on weather, cleaning and grid availability. Sun score: the share of the year\'s direct sun that reaches the panels, 100% with no shade at all.', MX, y + 44, w, 29, { px: 20, c: C.ink2 });
    const warn = res.issues.filter((q) => q.level === 'warn' || q.level === 'bad').slice(0, 6);
    if (warn.length) { text(ctx, 'Design checks', MX, y + 46, { w: 700, px: 24, c: C.greenD }); y += 84; for (const q of warn) y = wrap(ctx, '•  ' + q.text, MX, y, w, 30, { px: 21 }) + 4; }
  }
  function notesPage(ctx, x) {
    const { p } = x, d = docOf(p), w = PW - 2 * MX;
    let y = TOP + 40;
    const block = (title, s, empty) => {
      text(ctx, title, MX, y, { w: 700, px: 24, c: C.greenD });
      y = wrap(ctx, s && s.trim() ? s : empty, MX, y + 42, w, 32, { px: 22, c: s && s.trim() ? C.ink : C.ink3 }) + 36;
    };
    block('Notes', [p.site.notes, d.notes].filter((s) => s && s.trim()).join('\n'), 'No notes.');
    block('Before installation, the customer will arrange', d.must, 'Nothing listed.');
    y = Math.max(y + 40, BOT - 430);
    text(ctx, 'Approval', MX, y, { w: 700, px: 24, c: C.greenD });
    y = wrap(ctx, 'I have seen this design: the place of the panels, their height and the structure. Work will be done as shown here.', MX, y + 42, w, 32, { px: 22 }) + 22;
    // two plain boxes to sign with the name under each, as on SolarSquare's site form
    const bw = 400, bh = 104;
    y += 26;
    ['Design done by', 'Client signature'].forEach((t, i) => {
      const bx = i ? PW - MX - bw - 40 : MX + 40;
      ctx.strokeStyle = C.ink; ctx.lineWidth = 1.5; ctx.strokeRect(bx, y, bw, bh);
      text(ctx, t, bx + bw / 2, y + bh + 44, { px: 21, w: 700, al: 'center' });
    });
  }

  const PAGES = [
    ['Design summary', cover], ['Project details', details], ['Top view', topView], ['3D views', isoViews], ['Roof dimensions', roofDims],
    ['Shadow objects', shadowObjects], ['Structure layout plan', structurePlan], ['Side view', sideViews],
    ['Structure colour coding', colourCoding], ['Sun and shade', sunShade], ['Notes and approval', notesPage],
  ];
  const pagesFor = () => (approval() === 'last' ? PAGES : PAGES.filter((q) => q[1] !== notesPage));
  D.pageNames = () => pagesFor().map((q) => q[0]);

  /* Draws every page; onPage({ n, N, title, blob, url }) as each is ready. Resolves to the list. */
  /* Draws every page; onPage({ n, N, title, blob, url, marks }) as each is ready. Resolves to the
     list. o.sheet: the Notes and approval page alone, as its own sheet to print and sign. */
  D.build = async function (onPage, o) {
    o = o || {};
    const st = A.state, p = st.plan;
    if (!p || !st.res) return [];
    const list = o.sheet ? PAGES.filter((q) => q[1] === notesPage) : pagesFor(), with3d = !o.sheet;
    if (with3d) { A.select(null); A.setMode(null); }
    if (with3d && !st.res.shade) { try { R.shadeOf(p, A.S, st.res); } catch (e) { /* the pages say "not counted" */ } }
    try { if (document.fonts && document.fonts.ready) await document.fonts.ready; } catch (e) { /* the system font then */ }
    await loadArt();
    const cam = CAM.state(), x = { p, res: st.res, S: A.S, person: VW.personSpot(st.res) }, out = [];
    // the pictures show the site as built: no colours by sun, no see-through panels, no marks
    if (with3d) { SC.shotMode(true); SC.build(st.res, p, { person: x.person }); }
    const cv = document.createElement('canvas');
    cv.width = PW; cv.height = PH;
    const ctx = cv.getContext('2d');
    try {
      for (let i = 0; i < list.length; i++) {
        const [title, draw] = list[i];
        marks = { logo: false, credit: false };
        frame(ctx, title, p, i + 1, list.length, o.sheet);
        try { draw(ctx, x); } catch (e) { console.log('ROOFAPP error doc page ' + title + ' ' + (e && e.stack)); text(ctx, 'This page could not be drawn.', MX, TOP + 60, { c: C.red }); }
        const blob = await new Promise((ok) => cv.toBlob(ok, 'image/jpeg', 0.86));
        const page = { n: i + 1, N: list.length, title, blob, url: URL.createObjectURL(blob), marks };
        out.push(page);
        if (onPage) onPage(page);
        await new Promise((ok) => setTimeout(ok, 0));
      }
    } finally {
      if (with3d) { SC.shotMode(false); CAM.setState(cam); A.sunNow(); A.rebuild(); SC.request(); }
    }
    return out;
  };


  /* ---------- the PDF: one JPEG a page ---------- */
  D.pdf = async function (pages, title) {
    const W = 595.28, H = 841.89, parts = [], offs = [];
    let pos = 0;
    const enc = (s) => { const b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i) & 255; return b; };
    const put = (x) => { const b = typeof x === 'string' ? enc(x) : x; parts.push(b); pos += b.length; };
    const obj = (n, body, stream) => { offs[n] = pos; put(n + ' 0 obj\n' + body + '\n'); if (stream) { put('stream\n'); put(stream); put('\nendstream\n'); } put('endobj\n'); };
    put('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
    const n = pages.length, kids = pages.map((_, i) => 3 + i * 3 + ' 0 R').join(' ');
    obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
    obj(2, '<< /Type /Pages /Count ' + n + ' /Kids [' + kids + '] >>');
    for (let i = 0; i < n; i++) {
      const j = new Uint8Array(await pages[i].blob.arrayBuffer()), q = 3 + i * 3, content = 'q ' + W + ' 0 0 ' + H + ' 0 0 cm /Im0 Do Q';
      obj(q, '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + W + ' ' + H + '] /Resources << /XObject << /Im0 ' + (q + 1) + ' 0 R >> >> /Contents ' + (q + 2) + ' 0 R >>');
      obj(q + 1, '<< /Type /XObject /Subtype /Image /Width ' + PW + ' /Height ' + PH + ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + j.length + ' >>', j);
      obj(q + 2, '<< /Length ' + content.length + ' >>', content);
    }
    const info = 3 + n * 3, safe = String(title || 'Design').replace(/[^A-Za-z0-9 .,-]/g, ' ');
    obj(info, '<< /Title (' + safe + ') /Producer (SuryaX Solar Roof Planner) >>');
    const xref = pos, count = info + 1;
    put('xref\n0 ' + count + '\n0000000000 65535 f \n');
    for (let i = 1; i < count; i++) put(String(offs[i]).padStart(10, '0') + ' 00000 n \n');
    put('trailer\n<< /Size ' + count + ' /Root 1 0 R /Info ' + info + ' 0 R >>\nstartxref\n' + xref + '\n%%EOF\n');
    const all = new Uint8Array(pos);
    let o = 0;
    for (const b of parts) { all.set(b, o); o += b.length; }
    return all;
  };
  const base64 = (bytes) => { let s = ''; for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000)); return btoa(s); };

  /* ---------- the preview: every page before it is sent ---------- */
  let view = null;
  D.close = function () { if (!view) return; for (const q of view.pages.concat(view.sheet ? [view.sheet] : [])) URL.revokeObjectURL(q.url); view.el.remove(); view = null; };
  D.open = function () {
    D.close();
    const p = A.state.plan;
    if (!p) return;
    const sep = approval() === 'separate';
    const list = h('div', { class: 'docv-pages' }), note = h('span', { class: 'docv-note', text: 'Preparing the pages…' });
    const send = h('button', { class: 'bt f', disabled: true, onclick: () => D.share() }, ic('file', 18), 'Share PDF');
    const el = h('div', { class: 'docv' },
      h('div', { class: 'docv-bar' }, h('button', { class: 'ib', 'aria-label': 'Close the document', onclick: D.close }, ic('x', 22)), h('div', { class: 'docv-tt' }, h('b', { text: 'Design document' }), note)),
      list,
      h('div', { class: 'docv-foot' }, h('button', { class: 'bt tn', onclick: () => D.details(() => D.open()) }, ic('pencil', 18), 'Project details'), send));
    document.body.appendChild(el);
    view = { el, pages: [], sheet: null, done: false };
    const mine = view;
    D.build((q) => {
      if (view !== mine) { URL.revokeObjectURL(q.url); return; }
      mine.pages.push(q);
      list.appendChild(h('div', { class: 'docv-page' }, h('img', { src: q.url, alt: q.title }), h('small', { text: q.n + '. ' + q.title })));
      note.textContent = 'Page ' + q.n + ' of ' + q.N;
    }).then(async () => {
      if (view !== mine) return;
      // App settings, Design PDF, Notes and approval page: Separate PDF. It comes after the pages, with its own button
      if (sep) {
        const [q] = await D.build(null, { sheet: true });
        if (view !== mine) { if (q) URL.revokeObjectURL(q.url); return; }
        mine.sheet = q;
        list.appendChild(h('div', { class: 'docv-sep' }, h('b', { text: 'Separate sheet' }), h('span', { text: 'Notes and approval, its own PDF to print and sign.' })));
        list.appendChild(h('div', { class: 'docv-page' }, h('img', { src: q.url, alt: q.title }), h('small', { text: 'Notes and approval' })));
        list.appendChild(h('div', { class: 'docv-sheet' }, h('button', { class: 'bt tn bl', onclick: () => D.shareSheet() }, ic('file', 18), 'Share the approval sheet')));
      }
      mine.done = true; send.disabled = false;
      note.textContent = mine.pages.length + ' pages' + (sep ? ' and the approval sheet' : '') + '. Check them, then share.';
    });
  };
  const safeName = (p, end) => ((p.site.customer || 'design').replace(/[^A-Za-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'design') + end;
  D.share = async function () {
    if (!view || !view.done) return;
    const p = A.state.plan;
    const bytes = await D.pdf(view.pages, 'Solar design ' + (p.site.customer || ''));
    RP.share.file(safeName(p, '-solar-design.pdf'), 'application/pdf', 'data:application/pdf;base64,' + base64(bytes), 'Solar design for ' + (p.site.customer || 'your roof') + ' from ' + company().name + '.');
  };
  D.shareSheet = async function () {
    if (!view || !view.sheet) return;
    const p = A.state.plan;
    const bytes = await D.pdf([view.sheet], 'Notes and approval ' + (p.site.customer || ''));
    RP.share.file(safeName(p, '-approval-sheet.pdf'), 'application/pdf', 'data:application/pdf;base64,' + base64(bytes), 'Notes and approval sheet for ' + (p.site.customer || 'your roof') + ', to sign.');
  };

  /* ---------- the roof as it is sketched on paper at the site (the examples of the guide) ---------- */
  D.sketch = function (plan, w, hh) {
    const W = PL.world(plan, A.S), H = W.house, cv = document.createElement('canvas'), INK = '#1D3E8A', BG = '#FFFDF4';
    cv.width = w; cv.height = hh;
    const ctx = cv.getContext('2d');
    ctx.fillStyle = BG; ctx.fillRect(0, 0, w, hh);
    if (!H) return cv;
    const out = W.list.filter((k) => !k.own && !k.parent);
    let bb = H.bb.slice();
    if (out.length) { const lim = around(H.bb, 8000); bb = [Math.max(lim[0], W.bb[0]), Math.max(lim[1], W.bb[1]), Math.min(lim[2], W.bb[2]), Math.min(lim[3], W.bb[3])]; }
    const k = w / 520, T = fit2d(bb, { x: 0, y: 0, w, h: hh }, (out.length ? 46 : 80) * k);
    const note = (s, q, o) => { o = Object.assign({ px: 16, w: 600, c: INK, al: 'center', bl: 'middle' }, o || {}); o.px = Math.round(o.px * k); ctx.font = font(o.w, o.px); const tw = ctx.measureText(s).width; const x = Math.max(tw / 2 + 6, Math.min(w - tw / 2 - 6, q[0])), y = Math.max(14, Math.min(hh - 14, q[1])); ctx.fillStyle = BG; ctx.globalAlpha = 0.85; ctx.fillRect(x - tw / 2 - 4, y - o.px * 0.7, tw + 8, o.px * 1.4); ctx.globalAlpha = 1; text(ctx, s, x, y + 1, o); };
    for (const k of out) {
      shape(ctx, k.poly.map(T.P), { fill: 'rgba(29,62,138,0.07)', stroke: INK, lw: 1.5, dash: [7, 5] });
      note(k.label + (k.b.floors ? ', G+' + (k.b.floors - 1) : ', ' + mm(k.h) + ' high'), T.P(k.c), { px: 15, w: 500 });
    }
    shape(ctx, H.poly.map(T.P), { fill: '#FFFFFF', stroke: INK, lw: 3.5 });
    if (H.par) shape(ctx, H.inner.map(T.P), { stroke: INK, lw: 1 });
    for (let i = 0; i < H.poly.length; i++) { const e = G.edge(H.poly, i); dim(ctx, T.P(e.a), T.P(e.b), T.N(e.n), (out.length ? -24 : 30) * k, mm(e.len), { px: Math.round(17 * k), c: INK, tc: INK }); }
    const items = W.list.filter((k) => k.own && k.id !== H.id);
    for (const k of items) shape(ctx, k.poly.map(T.P), { fill: 'rgba(29,62,138,0.10)', stroke: INK, lw: 2, dash: k.shape === 'hole' || k.shape === 'zone' ? [6, 4] : [] });
    for (const k of items) { if (k.parent !== H.id && k.area < 4e6) continue; const big = k.area > 2.5e6 && Math.min(k.bb[2] - k.bb[0], k.bb[3] - k.bb[1]) * T.s > 100 * (w / 520); note(big ? k.label : k.label.split(' ')[0], T.P(k.c), { px: 15 }); if (big) note(sizeText(k), [T.P(k.c)[0], T.P(k.c)[1] + 20 * (w / 520)], { px: 13, w: 500 }); }
    const e0 = G.edge(H.poly, 0), f = T.P([(e0.a[0] + e0.b[0]) / 2, (e0.a[1] + e0.b[1]) / 2]), n0 = T.N(e0.n);
    note('FRONT', [f[0] + n0[0] * (out.length ? 16 : 58) * k, f[1] + n0[1] * (out.length ? 16 : 58) * k], { px: 14, w: 700 });
    if (H.par) note('Parapet ' + (H.par.same ? mm(H.par.h) : 'by wall'), [T.P(H.c)[0], T.P([0, H.bb[1]])[1] - (out.length ? 50 : 22) * k], { px: 14, w: 500 });
    northArrow(ctx, W, w - 56, 70);
    return cv;
  };

  /* ---------- project details: what the first pages say and the app cannot work out ---------- */
  D.details = function (after) {
    const p = A.state.plan, f = docOf(p);
    sheet({ title: 'Project details', sub: 'This customer only, printed on page 2 of the design PDF. Capacity, structure and overhang come from the design.', tall: true, content: (api) => {
      const inp = (key, label, o) => {
        o = o || {};
        const input = h(o.area ? 'textarea' : 'input', { class: 'inp' + (o.area ? ' area' : ''), type: o.num ? 'number' : 'text', inputmode: o.num ? 'decimal' : null, placeholder: o.ph || '', value: f[key] || (o.num ? '' : ''), oninput: (e) => { f[key] = o.num ? +e.target.value || 0 : e.target.value; } });
        if (o.area) input.value = f[key] || '';
        return h('div', { class: 'field' }, h('label', { text: label }), input,
          o.chips ? h('div', { class: 'chips', style: { marginTop: '6px' } }, o.chips.map((c) => h('button', { class: 'chip', text: c, onclick: () => { f[key] = c; input.value = c; } }))) : null);
      };
      const two = (a, b) => h('div', { class: 'two' }, a, b);
      return [
        inp('id', 'ST Green ID', { ph: 'The lead code in Arka, for example AG1042' }),
        inp('inverter', 'Inverter location', { chips: ['Ground floor', 'First floor', 'Terrace'] }),
        inp('payment', 'Payment type', { chips: ['Cash', 'Bank transfer', 'EMI', 'Loan'] }),
        inp('excess', 'Excess cable consumption', { chips: ['No', 'Yes'] }),
        inp('offering', 'Offering type'),
        h('div', { class: 'lbl', text: 'Additional charges (₹)' }),
        two(inp('chCable', 'Extra cable cost', { num: true }), inp('chInverter', 'Inverter location charge', { num: true })),
        inp('chFee', 'Convenience fees', { num: true }),
        h('div', { class: 'lbl', text: 'Cable and conduit lengths (m)' }),
        two(inp('dc', 'DC', { num: true }), inp('ac', 'AC', { num: true })),
        two(inp('la', 'LA', { num: true }), inp('earth', 'Earthing', { num: true })),
        inp('conduit', 'Conduit', { num: true }),
        inp('notes', 'Notes for this project', { area: true }),
        inp('must', 'Before installation, the customer will arrange', { area: true, ph: 'One point per line' }),
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', text: 'Save', onclick: () => {
          api.close();
          A.change((pp) => { pp.doc = {}; for (const k of Object.keys(FIELDS)) { const v = typeof FIELDS[k] === 'number' ? +f[k] || 0 : String(f[k] || '').trim(); if (v) pp.doc[k] = v; } }, { keepPanels: true });
          if (after) after();
        } })),
      ];
    } });
  };
  /* App settings, Company: the logo at the head of every page, the name, and the phone numbers and the
     website at the foot of page 1. The logo is a picture from the phone, kept as a PNG no bigger than
     900 x 360 so it stays small; Use the ST Green logo goes back to the one in the app. */
  function pickLogo(done) {
    const inp = h('input', { type: 'file', accept: 'image/*' });
    inp.onchange = () => {
      const file = inp.files && inp.files[0];
      if (!file) return;
      const url = URL.createObjectURL(file), im = new Image();
      im.onload = () => {
        URL.revokeObjectURL(url);
        if (!im.width || !im.height) { toast('Use a PNG or JPG picture of the logo'); return; }
        const k = Math.min(1, 900 / im.width, 360 / im.height), c = document.createElement('canvas');
        c.width = Math.max(1, Math.round(im.width * k)); c.height = Math.max(1, Math.round(im.height * k));
        c.getContext('2d').drawImage(im, 0, 0, c.width, c.height);
        done(c.toDataURL('image/png'));
      };
      im.onerror = () => { URL.revokeObjectURL(url); toast('This picture could not be read'); };
      im.src = url;
    };
    inp.click();
  }
  D.pickLogo = pickLogo;
  D.logoSrc = logoSrc;
  D.companySheet = function (after) {
    const S = A.S, f = company();
    sheet({ title: 'Company', sub: 'On every design PDF: the logo at the head of each page, the phone numbers and the website at the foot of page 1.', tall: true, content: (api) => {
      const img = h('img', { class: 'logo-pv', src: f.logo || ART.logo, alt: 'Logo' });
      const inp = (key, label, type) => h('div', { class: 'field' }, h('label', { text: label }), h('input', { class: 'inp', type: type || 'text', value: f[key] || '', oninput: (e) => { f[key] = e.target.value; } }));
      return [
        h('div', { class: 'field' }, h('label', { text: 'Logo' }), h('div', { class: 'logo-box' }, img),
          h('div', { class: 'chips', style: { marginTop: '8px' } },
            h('button', { class: 'chip', text: 'Change logo', onclick: () => pickLogo((url) => { f.logo = url; img.src = url; }) }),
            h('button', { class: 'chip', text: 'Use the ST Green logo', onclick: () => { f.logo = ''; img.src = ART.logo; } })),
          h('p', { class: 'hint', text: 'A PNG or JPG of the logo, wider than it is tall, on white.' })),
        inp('name', 'Company name'), inp('phone', 'Phone numbers'), inp('web', 'Website'),
        h('div', { class: 'acts pad' }, h('button', { class: 'bt f bl', text: 'Save', onclick: () => {
          api.close();
          S.company = Object.assign({}, S.company || {});
          for (const k of ['name', 'phone', 'web']) S.company[k] = String(f[k] || '').trim();
          S.company.logo = f.logo || '';
          A.saveSettings(); A.homeLogo(); toast('Saved'); if (after) after();
        } })),
      ];
    } });
  };
  /* App settings, Design PDF: the company's standing points, numbered under Additional Note on page 2.
     One box a point, in the order they are printed. */
  D.pointsSheet = function (after) {
    const S = A.S, list = pointsOf(company());
    if (!list.length) list.push('');
    sheet({ title: 'Additional notes', sub: 'Printed on page 2 of every design PDF, numbered in this order.', tall: true, content: (api) => {
      const box = h('div', { class: 'pts' });
      const draw = () => {
        box.innerHTML = '';
        list.forEach((t, i) => {
          const ta = h('textarea', { class: 'inp area pt', placeholder: 'Point ' + (i + 1), oninput: (e) => { list[i] = e.target.value; fitBox(e.target); } });
          ta.value = t;
          box.appendChild(h('div', { class: 'pt-row' }, h('span', { class: 'pt-n', text: i + 1 + '.' }), ta,
            h('button', { class: 'ib', 'aria-label': 'Remove point ' + (i + 1), onclick: () => { list.splice(i, 1); draw(); } }, ic('x', 18))));
        });
        requestAnimationFrame(() => box.querySelectorAll('textarea').forEach(fitBox));
      };
      // each box as tall as its point
      const fitBox = (ta) => { ta.style.height = 'auto'; ta.style.height = Math.max(72, ta.scrollHeight + 2) + 'px'; };
      draw();
      return [box,
        h('div', { class: 'acts pad' },
          h('button', { class: 'bt tn bl', onclick: () => { list.push(''); draw(); const all = box.querySelectorAll('textarea'); if (all.length) all[all.length - 1].focus(); } }, ic('plus', 18), 'Add a point'),
          h('button', { class: 'bt f bl', text: 'Save', onclick: () => { api.close(); S.company = Object.assign({}, S.company || {}, { points: list.map((t) => String(t || '').replace(/\s+/g, ' ').trim()).filter(Boolean).join('\n') }); A.saveSettings(); toast('Saved'); if (after) after(); } })),
        h('p', { class: 'hint', text: 'For the charges of one project, use Project details on the Share tab.' })];
    } });
  };
  D.pointsOf = () => pointsOf(company());
  D.APPROVAL = APPROVAL;
  D.approval = approval;

  D.company = company;
  D.docOf = docOf;
})(typeof globalThis !== 'undefined' ? globalThis : this);
