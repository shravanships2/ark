/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission. */
/* Lengths. Every size in a plan is a whole number of millimetres. Staff type mm, feet and inches
   (as on the tape: 12'6 is 12 ft 6 in, 12'6½ is 12 ft 6½ in) or metres; the app keeps mm. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const MM_FT = 304.8, MM_IN = 25.4;

  /* Text typed in one unit to mm, or null. unit: 'mm' | 'ft' | 'm' */
  function parse(text, unit) {
    if (text == null) return null;
    let s = String(text).trim().toLowerCase().replace(/,/g, '').replace(/½/g, '.5').replace(/[’‘`]/g, "'").replace(/[”“]/g, '"');
    if (!s) return null;
    if (unit === 'mm') { const v = Number(s); return isFinite(v) ? Math.round(v) : null; }
    if (unit === 'm') { const v = Number(s); return isFinite(v) ? Math.round(v * 1000) : null; }
    if (unit === 'ft') {
      // 12  12.5  12'  12'6  12'6.5  0'6  6"
      let m = s.match(/^(\d+(?:\.\d+)?)"$/);
      if (m) return Math.round(+m[1] * MM_IN);
      m = s.match(/^(\d+(?:\.\d+)?)'?$/);
      if (m) return Math.round(+m[1] * MM_FT);
      m = s.match(/^(\d+)'\s*(\d+(?:\.\d+)?)"?$/);
      if (m) { const inch = +m[2]; if (inch >= 12) return null; return Math.round(+m[1] * MM_FT + inch * MM_IN); }
      return null;
    }
    return any(s);
  }

  /* Text with its unit written: 3810, 3810 mm, 3.81 m, 381 cm, 12'6, 12 ft 6 in, 6 in. */
  function any(text) {
    if (text == null) return null;
    const s = String(text).trim().toLowerCase().replace(/,/g, '');
    let m = s.match(/^(\d+(?:\.\d+)?)\s*mm$/);
    if (m) return Math.round(+m[1]);
    m = s.match(/^(\d+(?:\.\d+)?)\s*(m|mt|mtr|metre|meter|metres|meters)$/);
    if (m) return Math.round(+m[1] * 1000);
    m = s.match(/^(\d+(?:\.\d+)?)\s*cm$/);
    if (m) return Math.round(+m[1] * 10);
    m = s.match(/^(\d+(?:\.\d+)?)\s*("|in|inch|inches)$/);
    if (m) return Math.round(+m[1] * MM_IN);
    m = s.match(/^(\d+(?:\.\d+)?)\s*(?:'|ft|feet|foot)\s*(?:(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)?)?$/);
    if (m) { const inch = m[2] != null ? +m[2] : 0; if (inch >= 12) return null; return Math.round(+m[1] * MM_FT + inch * MM_IN); }
    m = s.match(/^(\d+(?:\.\d+)?)$/);
    if (m) return Math.round(+m[1]);
    return null;
  }

  /* 3810 -> "3,810" (Indian grouping, as the rest of the company's papers) */
  const mm = (v) => (v == null || !isFinite(v) ? '' : Math.round(v).toLocaleString('en-IN'));
  /* 3810 -> 12' 6"  (to the nearest half inch) */
  function ft(v) {
    if (v == null || !isFinite(v)) return '';
    const neg = v < 0;
    const half = Math.round((Math.abs(v) / MM_IN) * 2);
    const f = Math.floor(half / 24);
    const rem = (half - f * 24) / 2;
    const inch = rem === Math.floor(rem) ? String(rem) : Math.floor(rem) + '½';
    return (neg ? '-' : '') + (rem === 0 ? f + "'" : f + "' " + inch + '"');
  }
  /* 3810 -> "3.81 m" */
  const m = (v, dp) => (v == null || !isFinite(v) ? '' : (v / 1000).toFixed(dp == null ? 2 : dp) + ' m');
  /* the text the pad starts from, in its unit */
  function inUnit(v, unit) {
    if (v == null || !isFinite(v)) return '';
    if (unit === 'm') return String(Math.round(v) / 1000);
    if (unit === 'ft') {
      const half = Math.round((v / MM_IN) * 2), f = Math.floor(half / 24), rem = (half - f * 24) / 2;
      return f + "'" + (rem ? (rem === Math.floor(rem) ? String(rem) : Math.floor(rem) + '½') : '');
    }
    return String(Math.round(v));
  }
  /* area in mm2 -> "36.0 m² (388 sq ft)" */
  const area = (a) => (a / 1e6).toFixed(1) + ' m² (' + Math.round(a / (MM_FT * MM_FT)).toLocaleString('en-IN') + ' sq ft)';
  const num = (n, dp) => (n == null || !isFinite(n) ? '' : n.toLocaleString('en-IN', { minimumFractionDigits: dp || 0, maximumFractionDigits: dp || 0 }));
  const fromFt = (f) => Math.round(f * MM_FT);

  RP.units = { parse, any, mm, ft, m, inUnit, area, num, fromFt, MM_FT, MM_IN };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.units;
})(typeof globalThis !== 'undefined' ? globalThis : this);
