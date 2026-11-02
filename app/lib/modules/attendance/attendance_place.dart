import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geocoding/geocoding.dart' as geo;

/// The office pin from Settings (`attendance.office`): where the office is, how far around it still counts
/// as the office, and the name a check-in there reads ("Office, Sanjay Place"). [lat] and [lng] stay null
/// until someone sets the pin; until then nobody counts as away (as in the database).
class OfficePin {
  const OfficePin({this.lat, this.lng, this.radiusM = 150, this.name = 'Office'});

  /// From the `office` object of the attendance settings, with the defaults for anything missing.
  factory OfficePin.fromSettings(Object? office) {
    if (office is! Map) return const OfficePin();
    double? number(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
    final radius = office['radius_m'];
    final name = office['name'];
    return OfficePin(
      lat: number(office['lat']),
      lng: number(office['lng']),
      radiusM: radius is num ? radius.toInt() : 150,
      name: name is String && name.trim().isNotEmpty ? name.trim() : 'Office',
    );
  }

  final double? lat;
  final double? lng;
  final int radiusM;
  final String name;

  bool get isSet => lat != null && lng != null;

  /// The pin as people read it and paste it into Maps: "27.19930, 78.00550".
  String get pinWords => isSet ? '${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}' : 'Not set yet';
}

/// The distance in metres between two points on the earth, the same sum as the database's
/// `private.distance_m` (haversine, radius 6,371 km), so the phone and the server agree on away.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  double rad(double degrees) => degrees * math.pi / 180;
  final sinLat = math.sin(rad(lat2 - lat1) / 2);
  final sinLng = math.sin(rad(lng2 - lng1) / 2);
  final a = sinLat * sinLat + math.cos(rad(lat1)) * math.cos(rad(lat2)) * sinLng * sinLng;
  return 2 * 6371000 * math.asin(math.sqrt(a));
}

/// The area of an address lookup: the placemark's sub-locality ("Sikandra"), else its locality ("Agra").
String? areaName({String? subLocality, String? locality}) {
  for (final v in [subLocality, locality]) {
    final words = v?.trim() ?? '';
    if (words.isNotEmpty) return words.length > 60 ? words.substring(0, 60).trim() : words;
  }
  return null;
}

/// Where the phone is against the office pin, and the words a check-in there reads.
class PlaceHere {
  const PlaceHere({required this.pin, this.meters, this.area});

  /// [lat], [lng] against [pin]; [area] is the area name the phone looked up, if any.
  factory PlaceHere.of(OfficePin pin, double lat, double lng, {String? area}) => PlaceHere(
        pin: pin,
        meters: pin.isSet ? distanceMeters(lat, lng, pin.lat!, pin.lng!) : null,
        area: area,
      );

  final OfficePin pin;

  /// From the pin; null until the pin is set.
  final double? meters;
  final String? area;

  /// Inside the office radius.
  bool get atOffice => meters != null && meters! <= pin.radiusM;

  /// Further than the radius. Never before the pin is set, as in the database.
  bool get away => meters != null && meters! > pin.radiusM;

  /// The distance as the database writes it, in km with one decimal: "2.4".
  String get km => ((meters ?? 0) / 1000).toStringAsFixed(1);

  /// The place as the database labels a check-in (attendance_check_in): the office name at the office;
  /// away, "Away, Sikandra, 2.4 km from the office" (without the area when the lookup found none); before
  /// the pin is set, the area or "Phone location".
  String get words {
    if (meters == null) return area ?? 'Phone location';
    if (atOffice) return pin.name;
    return area == null ? 'Away, $km km from the office' : 'Away, $area, $km km from the office';
  }

  /// What the app sends as `p_place`: the area name when the phone is not at the office (away, or before the
  /// pin is set); null at the office, where the database writes the office name itself.
  String? get placeToSend => atOffice ? null : area;
}

/// The area name of a place from the phone's own address lookup (Android's geocoder, no paid map service), in
/// English. Null on Windows, offline, or when nothing comes back within [wait]; the database then labels the
/// place by its distance alone.
Future<String?> lookUpArea(double lat, double lng, {Duration wait = const Duration(seconds: 6)}) async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    await geo.setLocaleIdentifier('en_IN');
    final marks = await geo.placemarkFromCoordinates(lat, lng).timeout(wait);
    for (final m in marks) {
      final area = areaName(subLocality: m.subLocality, locality: m.locality);
      if (area != null) return area;
    }
  } catch (_) {
    // no network, no answer or no geocoder on this phone: the distance alone is enough
  }
  return null;
}
