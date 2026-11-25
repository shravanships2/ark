import '../../core/contact.dart';
import '../../core/data/photos.dart';
import '../../core/location.dart';
import 'leads_models.dart';
import 'leads_repository.dart';

/// Build 16 (F1): the visit's moves that need the phone, the place or the camera, shared by the lead page's
/// visit card, the visit bar and the visit row in My Day, so the three always do the same thing.
class VisitMoves {
  const VisitMoves(this.repo);

  final LeadsRepository repo;

  /// Where the phone is now. Location is read only at the taps (solution, section 4).
  static Future<(double, double)?> here() async {
    final p = await currentPosition();
    return (p.latitude, p.longitude);
  }

  /// Start the trip: the time and the place; with the site's pin, the route opens in the same tap (F3).
  Future<void> leave(VisitBooking b, {double? lat, double? lng}) async {
    final p = await here();
    await repo.visitLeave(b.id, lat: p?.$1, lng: p?.$2);
    if (lat != null && lng != null) await openMaps(lat: lat, lng: lng);
  }

  /// I have reached: checked against the site's pin, or the pin set from here.
  Future<void> reach(VisitBooking b) async {
    final p = await here();
    await repo.visitReach(b.id, lat: p?.$1, lng: p?.$2);
  }

  /// The meeting starts with a photo at the site while the customer's code is off (Not verified).
  Future<void> startMeeting(VisitBooking b) async {
    final jpeg = await pickPhoto(camera: true);
    if (jpeg == null) throw StateError('A photo at the site starts the meeting while the code is off.');
    final stored = await uploadPhoto(bucket: 'lead-files', path: '${b.leadId}/visit/${b.id}-${DateTime.now().millisecondsSinceEpoch}.jpg', jpeg: jpeg);
    await repo.visitStartWithoutCode(b.id, b.codeState == 'off' || b.codeState == null ? 'code_off' : 'not_arrived', stored.path);
  }
}

/// After this long in a meeting Arka asks "Still in the meeting?" (solution, section 4).
const stillInMeetingAfter = Duration(hours: 2);

/// "2 h 10 min", "45 min": how long something has run.
String spanWords(Duration d) {
  final m = d.inMinutes.clamp(0, 100000);
  if (m < 60) return '$m min';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h h' : '$h h $r min';
}

/// When to leave for a visit, from the office to the site's pin: the road taken as 1.3 times the straight
/// line at 25 km an hour, 10 minutes kept in hand, rounded down to 5 minutes. Null without both pins.
DateTime? leaveBy(DateTime visitAt, {double? officeLat, double? officeLng, double? siteLat, double? siteLng, required double Function(double, double, double, double) meters}) {
  if (officeLat == null || officeLng == null || siteLat == null || siteLng == null) return null;
  final km = meters(officeLat, officeLng, siteLat, siteLng) * 1.3 / 1000;
  final minutes = (km / 25 * 60).ceil() + 10;
  final at = visitAt.subtract(Duration(minutes: minutes));
  return at.subtract(Duration(minutes: at.minute % 5, seconds: at.second, milliseconds: at.millisecond, microseconds: at.microsecond));
}
