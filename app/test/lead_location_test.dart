import 'package:arka/modules/leads/lead_location.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part F3 (docs/leads-visits-quotes.md, section 16): reading what the customer sent.

void main() {
  void pin(FoundLocation f, double lat, double lng, {double within = 0.0005}) {
    expect(f, isA<FoundPin>());
    final p = f as FoundPin;
    expect((p.lat - lat).abs() < within && (p.lng - lng).abs() < within, isTrue, reason: '${p.lat}, ${p.lng}');
  }

  test('plain coordinates, as copied from Maps', () {
    pin(readLocation('27.1767, 78.0081'), 27.1767, 78.0081);
    pin(readLocation('Here: 27.17670 78.00810'), 27.1767, 78.0081);
  });

  test('long Google Maps links, the forms that carry the pin', () {
    pin(readLocation('https://www.google.com/maps/place/Taj+Mahal/@27.1751448,78.0421422,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d27.1751448!4d78.0421422'), 27.1751448, 78.0421422);
    pin(readLocation('https://maps.google.com/?q=27.1767,78.0081'), 27.1767, 78.0081);
    pin(readLocation('Location: https://www.google.com/maps/search/?api=1&query=27.1767%2C78.0081'), 27.1767, 78.0081);
  });

  test('an Apple Maps link from an iPhone', () {
    pin(readLocation('https://maps.apple.com/?ll=27.1767,78.0081&q=Home'), 27.1767, 78.0081);
  });

  test('a short link goes to the server', () {
    final f = readLocation('https://maps.app.goo.gl/AbCdEf123xyz');
    expect(f, isA<FoundShortLink>());
    expect((f as FoundShortLink).url, 'https://maps.app.goo.gl/AbCdEf123xyz');
  });

  test('plus codes: full, and short with the office as the place nearby', () {
    expect(encodePlusCode(27.1767, 78.0081), '7JVW52G5+M6');
    pin(readLocation('7JVW52G5+M6'), 27.1767, 78.0081, within: 0.0002);
    pin(readLocation('52G5+M6 Agra, Uttar Pradesh', refLat: 27.2000, refLng: 78.0064), 27.1767, 78.0081, within: 0.0002);
    expect(readLocation('52G5+M6 Agra'), isA<FoundNothing>(), reason: 'a short code needs the office pin');
  });

  test('a live location is refused, anything else is not a location', () {
    expect(readLocation('Live location shared, ends in 1 hour'), isA<FoundLive>());
    expect(readLocation('Please call me after 6'), isA<FoundNothing>());
    expect(readLocation(''), isA<FoundNothing>());
  });

  test('in India, as the database checks it; the route link', () {
    expect(inIndia(27.17, 78.0), isTrue);
    expect(inIndia(51.5, -0.12), isFalse);
    expect(routeTo(27.1767, 78.0081).toString(), 'https://www.google.com/maps/dir/?api=1&destination=27.1767%2C78.0081');
  });
}
