import 'package:arka/core/clock.dart';
import 'package:arka/modules/attendance/attendance_place.dart';
import 'package:arka/modules/attendance/attendance_repository.dart';
import 'package:arka/modules/attendance/attendance_rules.dart';
import 'package:arka/modules/location/live_models.dart';
import 'package:arka/modules/location/location_repository.dart';
import 'package:arka/modules/settings/settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes.dart';

// Build 20, piece G (design/new-look/live): Tuesday 1 December 2026 at 3:42 pm, as on the boards. Aryan is live
// and moving near Kamla Nagar after four stops, Pankaj is live at Sanjay Place, Gaurav's phone has been silent
// since 3:10 pm with the location turned off. Names, places and numbers are samples.

/// 3:42 pm IST on Tuesday 1 December 2026.
final DateTime liveNow = DateTime.utc(2026, 12, 1, 10, 12);
const String liveDay = '2026-12-01';

DateTime _at(int h, int m, [int s = 0]) => DateTime.utc(2026, 12, 1, h, m, s).subtract(const Duration(hours: 5, minutes: 30));

/// The CEO's rights with live location (the owner role since Build 20).
const Set<String> liveCeoRights = {...demoOwnerRights, 'location.live'};

/// Anjali, the telecaller: Everyone's attendance, so the trail, never live.
const Set<String> liveTelecallerRights = {'leads.new', 'attendance.view_all'};

const _office = (27.198554, 77.933763);
const _kamla = (27.2125, 78.0097);
const _sanjay = (27.1990, 78.0050);
const _dayal = (27.2240, 78.0100);
const _sikandra = (27.2200, 77.9500);

/// Aryan's four stops of the day (LivePerson, TrailDay).
final List<DayStop> liveStops = [
  DayStop(id: 'a1', arrivedAt: _at(10, 2), leftAt: _at(10, 42), placeName: 'Office, Shastripuram', placeKind: 'office', lat: _office.$1, lng: _office.$2),
  DayStop(id: 'a2', arrivedAt: _at(11, 20), leftAt: _at(12, 40), placeName: 'Rakesh Sharma, Kamla Nagar', placeKind: 'lead', leadId: 'l1', lat: _kamla.$1, lng: _kamla.$2),
  DayStop(id: 'a3', arrivedAt: _at(12, 55), leftAt: _at(13, 30), placeName: 'Sanjay Place', placeKind: 'area', lat: _sanjay.$1, lng: _sanjay.$2),
  DayStop(id: 'a4', arrivedAt: _at(13, 55), leftAt: _at(15, 35), placeName: 'Mukesh Jain, Dayal Bagh', placeKind: 'lead', leadId: 'l2', lat: _dayal.$1, lng: _dayal.$2),
];

/// Aryan's 10-minute positions from 10:00 am: the office, Kamla Nagar, Sanjay Place, Dayal Bagh, and on the way.
final List<TrailPoint> liveTrail = () {
  const legs = [
    (_office, 10, 0, 10, 40),
    (_kamla, 11, 20, 12, 40),
    (_sanjay, 12, 55, 13, 30),
    (_dayal, 13, 55, 15, 35),
  ];
  final out = <TrailPoint>[];
  (double, double) from = _office;
  var t = _at(10, 0);
  for (final leg in legs) {
    final arrive = _at(leg.$2, leg.$3);
    final leave = _at(leg.$4, leg.$5);
    // on the way: straight steps from the last place
    while (t.isBefore(arrive)) {
      final f = arrive.difference(t).inMinutes <= 0 ? 1.0 : 1 - arrive.difference(t).inMinutes / 40;
      final k = f.clamp(0.0, 1.0);
      out.add(TrailPoint(at: t, lat: from.$1 + (leg.$1.$1 - from.$1) * k, lng: from.$2 + (leg.$1.$2 - from.$2) * k, accuracyM: 14, battery: 80));
      t = t.add(const Duration(minutes: 10));
    }
    while (t.isBefore(leave)) {
      out.add(TrailPoint(at: t, lat: leg.$1.$1, lng: leg.$1.$2, accuracyM: 10, battery: 70));
      t = t.add(const Duration(minutes: 10));
    }
    from = leg.$1;
  }
  out.add(TrailPoint(at: _at(15, 40), lat: 27.2180, lng: 78.0102, accuracyM: 9, battery: 62));
  return out;
}();

/// The pins as the CEO sees them with Live location on.
final List<LivePin> livePinsCeo = [
  LivePin(
    staffId: 'aryan', name: 'Aryan', phone: '9811100001', at: liveNow.subtract(const Duration(seconds: 4)), lat: 27.2150, lng: 78.0100,
    accuracyM: 8, speed: 6.1, heading: 170, battery: 62, live: true, checkedIn: true, placeName: 'Kamla Nagar',
    stateAt: _at(10, 2),
  ),
  LivePin(
    staffId: 'pankaj', name: 'Pankaj', phone: '9811100002', at: liveNow.subtract(const Duration(seconds: 9)), lat: _sanjay.$1, lng: _sanjay.$2,
    accuracyM: 11, speed: 0, battery: 78, live: true, checkedIn: true, placeName: 'Sanjay Place', hereSince: _at(15, 17),
  ),
  LivePin(
    staffId: 'gaurav', name: 'Gaurav', phone: '9811100003', at: _at(15, 10), lat: _sikandra.$1, lng: _sikandra.$2, accuracyM: 12,
    battery: 41, checkedIn: true, silent: true, silentSince: _at(15, 10), placeName: 'Sikandra', missing: const ['Location is off'],
  ),
];

/// The same people as the telecaller sees them: Last seen, inside the check-in.
final List<LivePin> livePinsTrail = [
  LivePin(staffId: 'aryan', name: 'Aryan', phone: '9811100001', at: _at(15, 40), lat: 27.2180, lng: 78.0102, accuracyM: 9, battery: 62, checkedIn: true, placeName: 'Dayal Bagh'),
  LivePin(staffId: 'pankaj', name: 'Pankaj', phone: '9811100002', at: _at(15, 35), lat: _sanjay.$1, lng: _sanjay.$2, checkedIn: true, placeName: 'Sanjay Place'),
  LivePin(staffId: 'gaurav', name: 'Gaurav', phone: '9811100003', at: _at(15, 10), lat: _sikandra.$1, lng: _sikandra.$2, checkedIn: true, silent: true, silentSince: _at(15, 10), placeName: 'Sikandra'),
];

/// Settings, Location: two phones ready, one to fix.
final List<OfficePhone> livePhones = [
  OfficePhone(staffId: 'aryan', name: 'Aryan', hasKey: true, ready: true, stateAt: _at(10, 2), usedAt: liveNow),
  OfficePhone(staffId: 'pankaj', name: 'Pankaj', hasKey: true, ready: true, stateAt: _at(9, 58), usedAt: liveNow),
  const OfficePhone(staffId: 'gaurav', name: 'Gaurav', hasKey: true, missing: ['Battery setting is restricted']),
];

/// A repository that asks nothing of a server: the map's request goes nowhere.
class _QuietLocations extends LocationRepository {
  @override
  Future<void> liveWatch(String? staffId) async {}

  @override
  Future<void> liveUnwatch(String? staffId) async {}
}

/// The live location's providers for a screenshot: [ceo] with Live location on, else the telecaller's trail.
List<Override> liveOverrides({bool ceo = true, bool liveOn = true}) => [
      clockProvider.overrideWithValue(() => liveNow),
      locationRepositoryProvider.overrideWithValue(_QuietLocations()),
      rulesProvider.overrideWith((ref) async => const AttendanceRules(office: OfficePin(lat: 27.198554, lng: 77.933763, radiusM: 100, name: 'Office, Shastripuram'))),
      settingValueProvider('attendance').overrideWith((ref) async => {'office_start': '10:00', 'office_end': '19:00', 'trail_minutes': 10, 'live_on': liveOn}),
      livePinsProvider.overrideWith((ref) async => ceo ? livePinsCeo : livePinsTrail),
      for (final who in ['aryan', 'pankaj', 'gaurav']) ...[
        locationDayProvider((staffId: who, day: liveDay)).overrideWith((ref) async => who == 'aryan' ? liveStops : const <DayStop>[]),
        trailPointsProvider((staffId: who, day: liveDay)).overrideWith((ref) async => who == 'aryan' ? liveTrail : const <TrailPoint>[]),
      ],
      officePhonesProvider.overrideWith((ref) async => livePhones),
    ];
