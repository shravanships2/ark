/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Length input and display. Staff type feet the way they measure them:
   32   32.5   32'6   32' 6"   32 6   32ft 6in   46f   6in   9.75m   250cm */
(function (root) {
  const RP = root.RP || (root.RP = {});

  function parseLen(input) {
    if (input == null) return null;
    let s = String(input).trim().toLowerCase();
    if (!s) return null;
    s = s.replace(/[’‘`]/g, "'").replace(/[”“]/g, '"').replace(/''/g, '"').replace(/,/g, '.');
    let m = s.match(/^(\d+(?:\.\d+)?)\s*(m|mt|mtr|meter|metre|meters|metres)$/);
    if (m) return +m[1] * 3.28084;
    m = s.match(/^(\d+(?:\.\d+)?)\s*(cm)$/);
    if (m) return +m[1] / 30.48;
    m = s.match(/^(\d+(?:\.\d+)?)\s*("|in|inch|inches)$/);
    if (m) return +m[1] / 12;
    m = s.match(/^(\d+(?:\.\d+)?)\s*(?:'|ft|feet|foot|f)?\s*(?:-\s*)?(?:(\d+(?:\.\d+)?)\s*(?:"|in|inch|inches)?)?$/);
    if (m) {
      const ft = +m[1];
      const inch = m[2] != null ? +m[2] : 0;
      if (m[2] != null && /\./.test(m[1])) return null; // "32.5 6" is ambiguous
      if (inch >= 12) return null;
      return ft + inch / 12;
    }
    return null;
  }

  function fmtLen(ft) {
    if (ft == null || !isFinite(ft)) return '';
    const neg = ft < 0;
    let half = Math.round(Math.abs(ft) * 24); // nearest half inch
    const f = Math.floor(half / 24);
    const rem = (half - f * 24) / 2;
    const inch = rem === Math.floor(rem) ? String(rem) : Math.floor(rem) + '½';
    return (neg ? '-' : '') + (rem === 0 ? f + "'" : f + "' " + inch + '"');
  }

  const fmtNum = (n, dp) =>
    n == null || !isFinite(n) ? '' : n.toLocaleString('en-IN', { minimumFractionDigits: dp || 0, maximumFractionDigits: dp || 0 });

  RP.units = { parseLen, fmtLen, fmtNum, MM_PER_FT: 304.8 };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.units;
})(typeof globalThis !== 'undefined' ? globalThis : this);
