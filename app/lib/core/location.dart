import 'package:geolocator/geolocator.dart';

/// The phone's place right now, asking for permission the first time.
/// Throws an error whose text holds 'location_required' when location is off or refused, and a
/// TimeoutException when no fix comes within 20 seconds (indoors, far from a window).
Future<Position> currentPosition() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError('location_required');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    throw StateError('location_required');
  }
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
  );
}
