/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Sun position from the NOAA solar calculator equations (accuracy well under 1 degree,
   more than enough for shadow planning). Azimuth in degrees clockwise from true north. */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const rad = (d) => (d * Math.PI) / 180;
  const deg = (r) => (r * 180) / Math.PI;

  /* utcMs: milliseconds since epoch (UTC). Returns { az, el } in degrees. */
  function position(utcMs, lat, lon) {
    const jd = utcMs / 86400000 + 2440587.5;
    const T = (jd - 2451545) / 36525;
    const L0 = (((280.46646 + T * (36000.76983 + T * 0.0003032)) % 360) + 360) % 360;
    const M = 357.52911 + T * (35999.05029 - 0.0001537 * T);
    const e = 0.016708634 - T * (0.000042037 + 0.0000001267 * T);
    const C =
      Math.sin(rad(M)) * (1.914602 - T * (0.004817 + 0.000014 * T)) +
      Math.sin(rad(2 * M)) * (0.019993 - 0.000101 * T) +
      Math.sin(rad(3 * M)) * 0.000289;
    const trueLong = L0 + C;
    const omega = 125.04 - 1934.136 * T;
    const appLong = trueLong - 0.00569 - 0.00478 * Math.sin(rad(omega));
    const eps0 = 23 + (26 + (21.448 - T * (46.815 + T * (0.00059 - T * 0.001813))) / 60) / 60;
    const eps = eps0 + 0.00256 * Math.cos(rad(omega));
    const decl = deg(Math.asin(Math.sin(rad(eps)) * Math.sin(rad(appLong))));
    const y = Math.tan(rad(eps / 2)) ** 2;
    const eqTime =
      4 *
      deg(
        y * Math.sin(2 * rad(L0)) -
          2 * e * Math.sin(rad(M)) +
          4 * e * y * Math.sin(rad(M)) * Math.cos(2 * rad(L0)) -
          0.5 * y * y * Math.sin(4 * rad(L0)) -
          1.25 * e * e * Math.sin(2 * rad(M))
      );
    const d = new Date(utcMs);
    const minutesUtc = d.getUTCHours() * 60 + d.getUTCMinutes() + d.getUTCSeconds() / 60 + d.getUTCMilliseconds() / 60000;
    const tst = (((minutesUtc + eqTime + 4 * lon) % 1440) + 1440) % 1440;
    const ha = tst / 4 < 0 ? tst / 4 + 180 : tst / 4 - 180;
    const cosZ =
      Math.sin(rad(lat)) * Math.sin(rad(decl)) + Math.cos(rad(lat)) * Math.cos(rad(decl)) * Math.cos(rad(ha));
    const zen = deg(Math.acos(Math.max(-1, Math.min(1, cosZ))));
    let az;
    const den = Math.cos(rad(lat)) * Math.sin(rad(zen));
    if (Math.abs(den) < 1e-9) az = 180;
    else {
      const c = Math.max(-1, Math.min(1, (Math.sin(rad(lat)) * Math.cos(rad(zen)) - Math.sin(rad(decl))) / den));
      az = ha > 0 ? (deg(Math.acos(c)) + 180) % 360 : (540 - deg(Math.acos(c))) % 360;
    }
    return { az, el: 90 - zen, decl, eqTime };
  }

  /* Local clock time (hours, e.g. 9.5 = 9:30) on a calendar day, in a fixed UTC offset (IST = 5.5). */
  function utcMs(year, month, day, hours, tz) {
    return Date.UTC(year, month - 1, day, 0, 0, 0) + (hours - tz) * 3600000;
  }

  function at(loc, year, month, day, hours) {
    return position(utcMs(year, month, day, hours, loc.tz == null ? 5.5 : loc.tz), loc.lat, loc.lon);
  }

  /* Clear-sky direct normal irradiance (W/m2), Meinel model with Kasten-Young air mass. */
  function dni(el) {
    if (el <= 0) return 0;
    const z = 90 - el;
    const am = 1 / (Math.cos(rad(z)) + 0.50572 * Math.pow(96.07995 - z, -1.6364));
    return 1353 * Math.pow(0.7, Math.pow(am, 0.678));
  }

  const POINTS = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
  const compass = (b) => POINTS[Math.round((((b % 360) + 360) % 360) / 22.5) % 16];

  RP.sun = { position, utcMs, at, dni, compass, rad, deg };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.sun;
})(typeof globalThis !== 'undefined' ? globalThis : this);
