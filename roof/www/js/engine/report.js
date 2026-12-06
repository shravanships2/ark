/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Everything the screens show about a plan: the built site, the tables and whether they fit, the
   shade, the numbers, what still needs doing, and the message for the customer. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geo, PL = RP.plan, SO = RP.solar, SH = RP.shade, U = RP.units;

  /* the quick part, done on every change: blocks stacked, tables shaped and checked */
  function evaluate(plan, S) {
    const W = PL.world(plan, S);
    const tables = SO.build(plan, W, S);
    const ours = tables.filter((g) => g.ours);
    const count = ours.reduce((a, g) => a + g.count, 0);
    const res = { W, tables, ours, count, kwp: (count * (plan.solar.watt || 580)) / 1000, want: SO.panelsWanted(plan), shade: null, units: null, issues: [] };
    res.issues = issues(plan, S, res);
    return res;
  }

  /* the slow part, done after a change settles: shade on every panel, the units a year */
  function shadeOf(plan, S, res) {
    const sh = SH.panelsShade(res.W, res.tables, plan, S);
    // the doubt check: blocks whose height is not sure, a little taller
    const boost = (w) => {
      if (w.own) return 0;
      const how = w.b.how || (w.b.floors ? 'floors' : 'typed');
      return PL.HOW_ERR[how] || 0;
    };
    const dbl = SH.panelsShade(res.W, res.tables, plan, S, { decOnly: true, boost });
    let units = 0;
    for (const g of res.ours) {
      const list = sh.panels.get(g.id) || [];
      const d = dbl.panels.get(g.id) || [];
      list.forEach((p, k) => { p.doubt = !p.decAt.length && d[k] && d[k].decAt.length > 0; });
      const loss = list.length ? list.reduce((a, p) => a + p.loss, 0) / list.length : 0;
      g.loss = loss;
      g.factor = SH.directionFactor(Math.round(g.tiltDeg * 10) / 10, g.facing, S.location);
      units += (g.count * (plan.solar.watt || 580)) / 1000 * S.unitsPerKwp * g.factor * (1 - loss);
    }
    res.shade = sh;
    res.units = units;
    res.doubtPanels = [...sh.panels.values()].flat().filter((p) => p.doubt).length;
    res.issues = issues(plan, S, res);
    return res;
  }

  function issues(plan, S, res) {
    const out = [], W = res.W;
    const add = (level, text, ref) => out.push({ level, text, ref });
    if (plan.site.faces == null) add('stop', 'Set which way the house faces: Build, Direction. The sun and the shade use it.');
    for (const g of res.ours) {
      if (!g.fit.ok) add('stop', g.name + ' does not fit: ' + g.fit.why + '.', { table: g.id });
      else for (const o of g.fit.out || []) add('warn', g.name + ': panels overhang the house by ' + U.mm(o.mm) + ' mm at wall ' + (o.i + 1) + '.', { table: g.id });
    }
    for (const w of W.list) {
      if (!w.parent || w.shape === 'zone') continue;
      const P = W.by.get(w.parent);
      if (P.shape === 'round' || P.shape === 'tree' || P.shape === 'tower') continue;
      if (!G.inside(w.poly, P.poly, 30)) add('warn', 'The ' + w.label.toLowerCase() + ' goes over the edge of the ' + P.label.toLowerCase() + '.', { block: w.id });
    }
    if (res.want !== Infinity && res.count < res.want && res.count > 0) add('warn', res.count + ' panels placed; ' + res.want + ' needed for ' + targetText(plan) + '.');
    if (!res.count) add('warn', 'No panels on the roof yet: Solar, pick the size.');
    if (res.shade) {
      if (res.shade.decPanels) add('warn', res.shade.decPanels + (res.shade.decPanels === 1 ? ' panel gets' : ' panels get') + ' shade on 21 December between ' + hourText(S.checkFrom) + ' and ' + hourText(S.checkTo) + '.');
      if (res.doubtPanels) add('note', res.doubtPanels + (res.doubtPanels === 1 ? ' panel may get' : ' panels may get') + ' shade if a neighbour is taller than set. Measure that height.');
    }
    const house = W.house;
    if (house && house.b.pts) {
      const n = house.b.pts.length, miss = [];
      for (let i = 0; i < n; i++) if (!(house.b.m && house.b.m['e' + i])) miss.push(i + 1);
      if (miss.length) add('note', 'Walls of the house not taped yet: ' + miss.join(', ') + '.', { block: house.id });
    }
    const est = W.roots.filter((w) => !w.own && w.kind === 'neighbour' && (!w.b.how || w.b.how === 'floors'));
    if (est.length) add('note', est.length + (est.length === 1 ? ' neighbour height is' : ' neighbour heights are') + ' from counted floors.');
    if (!plan.site.customer) add('note', 'No customer name yet.');
    return out;
  }

  const hourText = (h) => { const t = Math.round(h * 60), hh = Math.floor(t / 60) % 24, mm = t % 60; const ap = hh >= 12 ? 'pm' : 'am', h12 = ((hh + 11) % 12) + 1; return h12 + (mm ? ':' + String(mm).padStart(2, '0') : '') + ' ' + ap; };
  const targetText = (plan) => { const t = plan.solar.target; return !t ? 'all that fit' : t.panels ? t.panels + ' panels' : t.kw + ' kW'; };
  const kwText = (kw) => (Math.round(kw * 100) / 100).toFixed(2).replace(/\.?0+$/, '') + ' kW';

  function structureText(plan, g) {
    const st = g || plan.solar.structure;
    if (st.kind === 'prefab') { const kit = plan.solar.kit || RP.kit.KIT, set = kit.sets[plan.solar.structure.set] || kit.sets.hdg; return 'prefab kit, ' + set.label.toLowerCase() + (g && g.size ? ', ' + ((RP.kit.sizeOf(kit, g.size) || {}).label || g.size) + (g.size.includes('+') ? ' joined' : ' set') : ''); }
    const kind = st.kind === 'low' ? 'low' : 'raised';
    return kind + ' ' + U.ft(st.front) + ' × ' + U.ft(st.back) + ', ' + (st.rows || plan.solar.structure.rows) + (st.rows === 1 ? ' row' : ' rows');
  }

  /* the numbers as a WhatsApp message for the customer */
  function message(plan, S, res) {
    const name = (plan.site.customer || '').replace(/^(mr|mrs|ms|shri|smt)\.?\s+/i, '').trim();
    const lines = [];
    lines.push('Namaste' + (name ? ' ' + name + ' ji' : '') + ',');
    lines.push('Your rooftop solar plan from ST Green Energy:');
    lines.push('• ' + kwText(res.kwp) + ', ' + res.count + ' panels of ' + plan.solar.watt + ' W');
    const g0 = res.ours[0];
    if (g0 && g0.kind === 'prefab') lines.push('• Structure: prefabricated, ' + (plan.solar.structure.set === 'zam' ? 'ZAM coated steel' : 'hot dip galvanised steel') + ', tilt ' + Math.round(g0.tiltDeg) + '°, panels ' + U.ft(g0.front) + ' to ' + U.ft(g0.back) + ' above the roof');
    else if (g0) lines.push('• Structure: ' + (g0.kind === 'low' ? 'low' : 'raised') + ', tilt ' + Math.round(g0.tiltDeg) + '°, steel ' + (plan.solar.structure.steel === 'hdg' ? 'hot dip galvanised' : 'GI'));
    if (res.units != null) lines.push('• About ' + U.num(Math.round(res.units / 10) * 10) + ' units a year*');
    if (res.shade) lines.push(res.shade.decPanels ? '• ' + res.shade.decPanels + ' panels get some shade on 21 December' : '• No shade on the panels on 21 December from ' + hourText(S.checkFrom) + ' to ' + hourText(S.checkTo));
    if (plan.site.executive) lines.push('Measured by our expert ' + plan.site.executive + '.');
    lines.push('*Estimate, from the sun data for Agra and the roof as measured.');
    lines.push('ST Green Energy, Solar Done Right. 97626 69501');
    return lines.join('\n');
  }

  /* the check list for the visit */
  function checks(plan, S, res) {
    const W = res.W, house = W.house;
    const walls = house && house.b.pts ? house.b.pts.every((_, i) => house.b.m && house.b.m['e' + i]) : false;
    const heights = W.ours.filter((w) => w.kind !== 'house' && w.shape !== 'zone' && w.shape !== 'hole').every((w) => w.b.m && w.b.m.h);
    const around = W.roots.filter((w) => !w.own).every((w) => w.b.how && w.b.how !== 'floors' && w.b.how !== 'finger');
    return [
      { key: 'walls', ok: walls, text: 'Walls of the house taped' },
      { key: 'heights', ok: heights, text: 'Heights of the things on the roof measured' },
      { key: 'around', ok: around, text: 'Neighbour and tree heights measured, not guessed' },
      { key: 'faces', ok: plan.site.faces != null, text: 'Direction the house faces set' },
      { key: 'fit', ok: res.count > 0 && res.ours.every((g) => g.fit.ok), text: 'Panels placed and they fit' },
    ];
  }

  RP.report = { evaluate, shadeOf, issues, message, checks, hourText, targetText, kwText, structureText };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.report;
})(typeof globalThis !== 'undefined' ? globalThis : this);
