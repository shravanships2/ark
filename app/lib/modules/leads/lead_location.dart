/// Build 16 (F3, docs/leads-visits-quotes.md, section 16): reading a location from what the customer sent
/// on WhatsApp, as pasted or shared: plain coordinates, a long Google Maps link, an Apple Maps link, a plus
/// code (full, or short with the office as the place nearby), or a short link that only the server can
/// open (maps-link). A live location is refused: it moves and then ends.
sealed class FoundLocation {
  const FoundLocation();
}

/// A pin, read on the device.
class FoundPin extends FoundLocation {
  const FoundPin(this.lat, this.lng);
  final double lat;
  final double lng;
}

/// A short link (maps.app.goo.gl, goo.gl/maps): the server opens it to find the pin.
class FoundShortLink extends FoundLocation {
  const FoundShortLink(this.url);
  final String url;
}

/// A live location, refused.
class FoundLive extends FoundLocation {
  const FoundLive();
}

/// Nothing Arka can read.
class FoundNothing extends FoundLocation {
  const FoundNothing();
}

/// The pin in a long map link: !3d..!4d.., q= / query= / destination= / ll= / center= / daddr= lat,lng,
/// @lat,lng, or /place/lat,lng.
({double lat, double lng})? pinInLink(String link) {
  final text = Uri.decodeFull(link.replaceAll('+', ' '));
  final forms = [
    RegExp(r'!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)'),
    RegExp(r'[?&](?:q|query|destination|ll|center|daddr|sll)=\s*(-?\d{1,2}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)'),
    RegExp(r'@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)'),
    RegExp(r'/place/(-?\d{1,2}\.\d+),\s*(-?\d{1,3}\.\d+)'),
    RegExp(r'geo:(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)'),
  ];
  for (final f in forms) {
    final m = f.firstMatch(text);
    if (m == null) continue;
    final lat = double.parse(m.group(1)!);
    final lng = double.parse(m.group(2)!);
    if (lat.abs() <= 90 && lng.abs() <= 180) return (lat: lat, lng: lng);
  }
  return null;
}

// ------------------------------------------------------------------ plus codes (Open Location Code)

const _olcAlphabet = '23456789CFGHJMPQRVWX';

/// A full plus code ("7JRQ52G5+8X") to the centre of its area; null when it is not one.
({double lat, double lng})? decodePlusCode(String code) {
  final c = code.toUpperCase().replaceAll('0', '');
  final plus = c.indexOf('+');
  if (plus != 8) return null;
  final digits = c.replaceAll('+', '');
  if (digits.length < 8 || digits.split('').any((d) => !_olcAlphabet.contains(d))) return null;
  var lat = -90.0, lng = -180.0;
  var res = 20.0;
  // the pairs: up to 10 digits
  final pairs = digits.length < 10 ? digits.length : 10;
  for (var i = 0; i < pairs; i += 2) {
    lat += _olcAlphabet.indexOf(digits[i]) * res;
    lng += _olcAlphabet.indexOf(digits[i + 1]) * res;
    if (i + 2 < pairs) res /= 20;
  }
  var latSize = res, lngSize = res;
  // the grid: digits after the tenth, 4 rows by 5 columns
  for (var i = 10; i < digits.length && i < 15; i++) {
    latSize /= 5;
    lngSize /= 4;
    final v = _olcAlphabet.indexOf(digits[i]);
    lat += (v ~/ 4) * latSize;
    lng += (v % 4) * lngSize;
  }
  return (lat: lat + latSize / 2, lng: lng + lngSize / 2);
}

/// A short plus code ("52G5+8X") recovered against a place nearby (the office): the nearest full code.
String? recoverPlusCode(String short, double refLat, double refLng) {
  final s = short.toUpperCase();
  final plus = s.indexOf('+');
  if (plus < 0 || plus > 8 || plus % 2 != 0) return null;
  if (plus == 8) return s;
  final missing = 8 - plus;
  // the reference's full code, to borrow its leading digits
  final ref = encodePlusCode(refLat, refLng);
  final candidate = ref.substring(0, missing) + s;
  final decoded = decodePlusCode(candidate);
  if (decoded == null) return null;
  // the area the borrowed digits stand for; move by one area when the reference is nearer the next one
  final area = switch (missing) { 2 => 20.0, 4 => 1.0, 6 => 0.05, _ => 0.0025 };
  var lat = decoded.lat, lng = decoded.lng;
  if (refLat + area / 2 < lat && lat - area >= -90) lat -= area;
  if (refLat - area / 2 > lat && lat + area <= 90) lat += area;
  if (refLng + area / 2 < lng) lng -= area;
  if (refLng - area / 2 > lng) lng += area;
  return encodePlusCode(lat, lng, length: 8 + (s.length - plus - 1));
}

/// A place to a full plus code of [length] digits (10 by default, 11 with one grid digit).
String encodePlusCode(double lat, double lng, {int length = 10}) {
  var la = (lat.clamp(-90.0, 89.9999999) + 90);
  var lo = ((lng + 180) % 360);
  final out = StringBuffer();
  var res = 20.0;
  for (var i = 0; i < 10; i += 2) {
    final a = (la / res).floor().clamp(0, 19);
    final b = (lo / res).floor().clamp(0, 19);
    out
      ..write(_olcAlphabet[a])
      ..write(_olcAlphabet[b]);
    la -= a * res;
    lo -= b * res;
    res /= 20;
    if (out.length == 8) out.write('+');
  }
  var latSize = res * 20, lngSize = res * 20;
  for (var i = 10; i < length; i++) {
    latSize /= 5;
    lngSize /= 4;
    final row = (la / latSize).floor().clamp(0, 4);
    final col = (lo / lngSize).floor().clamp(0, 3);
    out.write(_olcAlphabet[row * 4 + col]);
    la -= row * latSize;
    lo -= col * lngSize;
  }
  return out.toString();
}

// ------------------------------------------------------------------ the reader

/// What the customer sent, read: a pin, a short link for the server, a live location, or nothing.
/// [refLat] and [refLng] are the office, for a short plus code.
FoundLocation readLocation(String text, {double? refLat, double? refLng}) {
  final t = text.trim();
  if (t.isEmpty) return const FoundNothing();
  final lower = t.toLowerCase();
  if (lower.contains('live location') || lower.contains('maps/live') || lower.contains('/live/')) return const FoundLive();
  // plain coordinates
  final plain = RegExp(r'(-?\d{1,2}\.\d{3,})\s*[,\s]\s*(-?\d{1,3}\.\d{3,})').firstMatch(t);
  final url = RegExp(r'https?://\S+').firstMatch(t)?.group(0);
  if (url != null) {
    final pin = pinInLink(url);
    if (pin != null) return FoundPin(pin.lat, pin.lng);
    final host = Uri.tryParse(url)?.host ?? '';
    if (host == 'maps.app.goo.gl' || host == 'goo.gl' || host == 'g.co') return FoundShortLink(url);
  }
  if (plain != null) {
    final lat = double.parse(plain.group(1)!);
    final lng = double.parse(plain.group(2)!);
    if (lat.abs() <= 90 && lng.abs() <= 180) return FoundPin(lat, lng);
  }
  // a plus code: full, or short with the office as the place nearby
  final code = RegExp(r'\b([23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{2,3})\b', caseSensitive: false).firstMatch(t)?.group(1);
  if (code != null) {
    final plus = code.indexOf('+');
    final full = plus == 8 ? code : (refLat == null || refLng == null ? null : recoverPlusCode(code, refLat, refLng));
    final pin = full == null ? null : decodePlusCode(full);
    if (pin != null) return FoundPin(pin.lat, pin.lng);
  }
  return const FoundNothing();
}

/// In India, as the database checks it (outside_india otherwise).
bool inIndia(double lat, double lng) => lat >= 6 && lat <= 37.5 && lng >= 68 && lng <= 97.5;

/// The route to the pin in the maps app (on the phone from where he is; on Windows in the browser).
Uri routeTo(double lat, double lng) => Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '$lat,$lng'});
