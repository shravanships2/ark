import 'dart:math' as math;

import 'package:arka/modules/location/live_models.dart';
import 'package:arka/modules/location/live_screens.dart' show personFigures, personHeading, personSub, shortPlace, stopSpan;
import 'package:arka/modules/location/location_models.dart';
import 'package:arka/modules/location/location_repository.dart';
import 'package:arka/modules/location/location_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 20, piece G (docs/attendance-leave-and-live.md, sections 2 and 3): live location's plain parts: the pin's
// state and words, the office phones' setup, and what the location service decides (when a point is due, what a
// call carries, what the answer changes).

DateTime ist(int h, int m, [int s = 0]) => DateTime.utc(2026, 12, 1, h, m, s).subtract(const Duration(hours: 5, minutes: 30));

void main() {
  final now = ist(15, 42);

  group('the pin (LivePins)', () {
    LivePin pin({bool live = false, double? speed, bool silent = false, bool mocked = false, bool afterHours = false, bool checkedIn = true, DateTime? at, DateTime? hereSince, List<String> missing = const []}) =>
        LivePin(
          staffId: 'a',
          name: 'Aryan',
          at: at ?? now.subtract(const Duration(seconds: 4)),
          lat: 27.21,
          lng: 78.01,
          live: live,
          speed: speed,
          silent: silent,
          silentSince: silent ? ist(15, 10) : null,
          mocked: mocked,
          afterHours: afterHours,
          checkedIn: checkedIn,
          placeName: 'Site: Rakesh Sharma, Kamla Nagar',
          hereSince: hereSince,
          missing: missing,
        );

    test('the state: fake GPS first, then live (moving or still), silent, after check-out, else last seen', () {
      expect(pin(live: true, speed: 6.1).state, PinState.liveMoving);
      expect(pin(live: true, speed: 0.2).state, PinState.liveStill);
      expect(pin(silent: true).state, PinState.silent);
      expect(pin(afterHours: true).state, PinState.afterCheckOut);
      expect(pin(mocked: true, live: true, speed: 6).state, PinState.fakeGps);
      expect(pin().state, PinState.lastSeen);
      expect(pinStateWord(PinState.silent), 'Silent');
    });

    test('the words of a row: speed when moving, here a while when still, the reason when silent', () {
      expect(pin(live: true, speed: 6.1).line(now), 'Site: Rakesh Sharma, Kamla Nagar · 22 km/h');
      expect(pin(live: true, speed: 0, hereSince: now.subtract(const Duration(minutes: 25))).line(now), 'Site: Rakesh Sharma, Kamla Nagar · here 25 min');
      expect(pin(silent: true, missing: const ['Location is off']).line(now), 'Site: Rakesh Sharma, Kamla Nagar · location off');
      expect(pin(live: true, speed: 6.1).trailing(now), '4 s');
      expect(pin(silent: true).trailing(now), 'Silent 3:10 pm');
      expect(pin(at: ist(15, 40)).trailing(now), '3:40 pm');
      expect(pin(live: true, speed: 6.1).label(now), 'Aryan · 4 s');
      expect(pin(silent: true).label(now), 'Aryan · Silent');
    });

    test('the page of a person: the heading, the line under it and the three figures', () {
      final moving = LivePin(
        staffId: 'a', name: 'Aryan', at: now.subtract(const Duration(seconds: 4)), lat: 27.21, lng: 78.01, live: true, speed: 6.1, accuracyM: 8, battery: 62, placeName: 'Kamla Nagar');
      final stops = [DayStop(arrivedAt: ist(13, 55), leftAt: ist(15, 35), placeName: 'Site: Mukesh Jain, Dayal Bagh')];
      expect(personHeading(moving, now), 'Near Kamla Nagar');
      expect(personSub(moving, stops, now), '4 s ago · on the way from Dayal Bagh');
      expect(personFigures(moving, now), [('22 km/h', 'speed'), ('8 m', 'accuracy'), ('62%', 'battery')]);
      final silent = LivePin(
        staffId: 'g', name: 'Gaurav', at: ist(15, 10), lat: 27.2, lng: 77.95, silent: true, silentSince: ist(15, 10), accuracyM: 12, battery: 41, placeName: 'Sikandra',
        checkedIn: true, missing: const ['Location is off']);
      expect(personHeading(silent, now), 'Silent since 3:10 pm');
      expect(personSub(silent, const [], now), 'Last position: Sikandra, 32 min ago');
      expect(silent.reasonSentence, 'Location was turned off on the phone');
      expect(personFigures(silent, now), [('3:10 pm', 'last position'), ('12 m', 'accuracy'), ('41%', 'battery then')]);
      final seen = LivePin(staffId: 'a', name: 'Aryan', at: ist(15, 40), lat: 27.2, lng: 78.0, checkedIn: true, placeName: 'Dayal Bagh');
      expect(personHeading(seen, now), 'Last seen 3:40 pm');
      expect(personSub(seen, const [], now), 'Near Dayal Bagh · Tuesday, 1 December');
      expect(personFigures(seen, now), isEmpty);
    });

    test('short places, speeds, ages and a stop\'s times as the boards write them', () {
      expect(shortPlace('Site: Rakesh Sharma, Kamla Nagar'), 'Kamla Nagar');
      expect(shortPlace('Sikandra'), 'Sikandra');
      expect(kmhWords(6.1), '22 km/h');
      expect(kmhWords(0.1), isNull);
      expect(ageWords(now.subtract(const Duration(seconds: 9)), now), '9 s');
      expect(ageWords(now.subtract(const Duration(minutes: 32)), now), '32 min');
      expect(ageWords(now.subtract(const Duration(minutes: 80)), now), '1 h 20 min');
      expect(stopSpan(DayStop(arrivedAt: ist(10, 2), leftAt: ist(10, 42))), '10:02 to 10:42 am');
      expect(stopSpan(DayStop(arrivedAt: ist(11, 20), leftAt: ist(12, 40))), '11:20 am to 12:40 pm');
    });

    test('the list under the map: live first, then the silent, then the rest', () {
      final rows = [
        LivePin(staffId: 'g', name: 'Gaurav', silent: true, checkedIn: true, at: ist(15, 10)),
        LivePin(staffId: 's', name: 'Saurav', at: ist(9, 0)),
        LivePin(staffId: 'p', name: 'Pankaj', live: true, at: now.subtract(const Duration(seconds: 9))),
        LivePin(staffId: 'a', name: 'Aryan', live: true, speed: 6, at: now.subtract(const Duration(seconds: 4))),
      ]..sort(livePinOrder);
      expect([for (final r in rows) r.name], ['Aryan', 'Pankaj', 'Gaurav', 'Saurav']);
    });

    test('a row from the database', () {
      final p = LivePin.fromMap({
        'staff_id': 'a', 'name': 'Aryan', 'phone': '9811100001', 'at': '2026-12-01T10:11:56Z', 'lat': 27.2, 'lng': 78.0, 'accuracy_m': 8,
        'speed': 6.1, 'heading': 45, 'battery': 62, 'mocked': false, 'live': true, 'after_hours': false, 'checked_in': true,
        'checked_out_at': null, 'silent': false, 'silent_since': null, 'place_name': 'Kamla Nagar', 'here_since': null,
        'missing': ['Notices are off'], 'state_at': '2026-12-01T04:32:00Z',
      });
      expect(p.live && p.moving && p.battery == 62 && p.missing.single == 'Notices are off' && p.phone == '9811100001', isTrue);
    });
  });

  group('the office phones (LiveSettings)', () {
    test('Ready, what to fix, or not set up', () {
      expect(OfficePhone(staffId: 'a', name: 'Aryan', hasKey: true, ready: true, stateAt: ist(10, 2)).line(now), 'Checked today, 10:02 am');
      expect(const OfficePhone(staffId: 'g', name: 'Gaurav', hasKey: true, missing: ['Battery setting is restricted']).line(now), 'Battery setting is restricted');
      expect(const OfficePhone(staffId: 'p', name: 'Pankaj').line(now), startsWith('Not set up'));
    });

    test('the phone check, as the database takes it', () {
      const c = PhoneCheck(locationOn: true, always: false, batteryOk: true, notices: true);
      expect(c.toJson(), {'location_on': true, 'always': false, 'battery_ok': true, 'notices': true});
      expect(c.ready, isFalse);
    });
  });

  group('the location service decides (TrailEngine)', () {
    Map<String, dynamic> point(DateTime at) => {'lat': 27.2, 'lng': 78.0, 'at': at.toUtc().toIso8601String(), 'acc': 10, 'battery': 60, 'mocked': false};

    test('a point every step: due at once, then after 10 minutes (20 s early so a tick never skips one)', () {
      final e = TrailEngine();
      expect(e.pointDue(now), isTrue);
      e.addPoint(point(now), now);
      expect(e.pointDue(now.add(const Duration(minutes: 9))), isFalse);
      expect(e.pointDue(now.add(const Duration(minutes: 9, seconds: 41))), isTrue);
      e.stepMinutes = 15;
      expect(e.pointDue(now.add(const Duration(minutes: 10))), isFalse);
    });

    test('a call carries at most 300 points and 20 stops; the answer takes off what went and sets the step and the watch', () {
      final e = TrailEngine();
      for (var i = 0; i < 320; i++) {
        e.addPoint(point(now.add(Duration(minutes: i))), now);
      }
      for (var i = 0; i < 25; i++) {
        e.stops.add(TrailStop(lat: 27.2 + i * 0.01, lng: 78.0, arrivedAt: now.add(Duration(hours: i)), leftAt: now.add(Duration(hours: i, minutes: 30))));
      }
      final body = e.body('k' * 64, state: {'location_on': true});
      expect((body['p_points'] as List).length, 300);
      expect((body['p_stops'] as List).length, 20);
      expect(body['p_key'], 'k' * 64);
      e.applyReply({'live': true, 'until': now.add(const Duration(minutes: 2)).toUtc().toIso8601String(), 'step': 15, 'checked_in': true},
          sentPoints: 300, sentStops: e.stops.batch(), sentState: {'location_on': true}, now: now);
      expect(e.points.length, 20);
      expect(e.stops.length, 5);
      expect(e.stepMinutes, 15);
      expect(e.liveAt(now.add(const Duration(minutes: 1))), isTrue);
      expect(e.liveAt(now.add(const Duration(minutes: 3))), isFalse);
      expect(e.checkedIn, isTrue);
    });

    test('checked out since: the open stop closes, to go with the next call', () {
      final e = TrailEngine()..checkedIn = true;
      final t0 = ist(14, 0);
      e.feed(Fix(27.2, 78.0, t0, accuracy: 10));
      e.feed(Fix(27.2001, 78.0001, t0.add(const Duration(minutes: 6)), accuracy: 10), confirm: true);
      expect(e.detector.open, isNotNull);
      e.applyReply({'live': false, 'step': 10, 'checked_in': false}, sentPoints: 0, sentStops: const [], now: ist(18, 1));
      expect(e.stops.length, 1);
      expect(e.stops.stops.single.leftAt, ist(18, 1));
      e.feed(Fix(27.3, 78.1, ist(18, 30), accuracy: 10));
      expect(e.stops.length, 1, reason: 'no stops while not checked in');
    });

    test('the phone check goes when it changed, or every 30 minutes', () {
      final e = TrailEngine();
      const ok = PhoneCheck(locationOn: true, always: true, batteryOk: true, notices: true);
      expect(e.stateToSend(ok, now), isNotNull);
      e.applyReply({'live': false, 'step': 10}, sentPoints: 0, sentStops: const [], sentState: ok.toJson(), now: now);
      expect(e.stateToSend(ok, now.add(const Duration(minutes: 10))), isNull);
      expect(e.stateToSend(const PhoneCheck(locationOn: false, always: true, batteryOk: true, notices: true), now.add(const Duration(minutes: 10))), isNotNull);
      expect(e.stateToSend(ok, now.add(const Duration(minutes: 31))), isNotNull);
    });

    test('what waits is kept on the phone between the service\'s starts', () {
      final e = TrailEngine()
        ..stepMinutes = 20
        ..checkedIn = true;
      e.addPoint(point(now), now);
      e.stops.add(TrailStop(lat: 27.2, lng: 78.0, arrivedAt: now, leftAt: now.add(const Duration(minutes: 9))));
      final again = TrailEngine()..restore(e.toJson());
      expect(again.stepMinutes, 20);
      expect(again.points.length, 1);
      expect(again.stops.length, 1);
      expect(again.checkedIn, isTrue);
      expect(again.lastPointAt, now);
    });

    test('a key made on the phone: 64 hex characters, never the same twice', () {
      final a = newDeviceKey(math.Random(1));
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(a), isTrue);
      expect(newDeviceKey(), isNot(newDeviceKey()));
    });

    test('the new error words', () {
      expect(LocationRepository.explain(Exception('live_off')), contains('Live location is off'));
    });
  });
}
