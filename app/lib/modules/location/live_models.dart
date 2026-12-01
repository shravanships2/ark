import '../my_day/my_day_time.dart';
import 'location_models.dart';

/// Live location (Build 20, piece G; docs/attendance-leave-and-live.md, section 2): plain Dart, tested in
/// test/live_test.dart. What the map shows of each office phone, the day's points, and each phone's setup.

/// What a pin says (design/new-look/live/LivePins): a person keeps the initials, the ring says the state.
enum PinState {
  /// Live, moving: a position every 5 s; the arrow is the way he is going.
  liveMoving,

  /// Live, not moving: a position every 30 s.
  liveStill,

  /// The trail: at most 10 minutes old. What the manager and the telecaller see.
  lastSeen,

  /// Checked in and nothing for 20 minutes; the reason when the phone told it.
  silent,

  /// After check-out: office phones report at any hour. Only the CEO sees this.
  afterCheckOut,

  /// Android marked the position as made up by an app.
  fakeGps,
}

/// The word of each state, always shown with the ring.
String pinStateWord(PinState s) => switch (s) {
      PinState.liveMoving => 'Live',
      PinState.liveStill => 'Live',
      PinState.lastSeen => 'Last seen',
      PinState.silent => 'Silent',
      PinState.afterCheckOut => 'Checked out',
      PinState.fakeGps => 'Fake GPS',
    };

/// A speed the phone gave (metres a second) as the map says it: "22 km/h"; under 1 km/h, null.
String? kmhWords(double? metresPerSecond) {
  if (metresPerSecond == null || metresPerSecond.isNaN || metresPerSecond < 0.28) return null;
  return '${(metresPerSecond * 3.6).round()} km/h';
}

/// How old a position is, short: "4 s", "50 s", "3 min", "1 h 20 min".
String ageWords(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inSeconds < 60) return '${d.inSeconds < 1 ? 1 : d.inSeconds} s';
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  return stayWords(d);
}

/// Moving: faster than about 3.6 km/h, the speed at which the phone sends every 5 s.
const double movingMetresPerSecond = 1.0;

/// One office phone on the map (location_latest).
class LivePin {
  const LivePin({
    required this.staffId,
    required this.name,
    this.phone,
    this.at,
    this.lat,
    this.lng,
    this.accuracyM,
    this.speed,
    this.heading,
    this.battery,
    this.mocked = false,
    this.live = false,
    this.afterHours = false,
    this.checkedIn = false,
    this.checkedOutAt,
    this.silent = false,
    this.silentSince,
    this.placeName,
    this.hereSince,
    this.missing = const [],
    this.stateAt,
  });

  factory LivePin.fromMap(Map<String, dynamic> m) => LivePin(
        staffId: '${m['staff_id']}',
        name: _text(m['name']) ?? '',
        phone: _text(m['phone']),
        at: _time(m['at']),
        lat: _num(m['lat']),
        lng: _num(m['lng']),
        accuracyM: _num(m['accuracy_m']),
        speed: _num(m['speed']),
        heading: _num(m['heading']),
        battery: _num(m['battery'])?.round(),
        mocked: m['mocked'] == true,
        live: m['live'] == true,
        afterHours: m['after_hours'] == true,
        checkedIn: m['checked_in'] == true,
        checkedOutAt: _time(m['checked_out_at']),
        silent: m['silent'] == true,
        silentSince: _time(m['silent_since']),
        placeName: _text(m['place_name']),
        hereSince: _time(m['here_since']),
        missing: [for (final x in (m['missing'] is List ? m['missing'] as List : const [])) if (x is String && x.trim().isNotEmpty) x.trim()],
        stateAt: _time(m['state_at']),
      );

  final String staffId;
  final String name;
  final String? phone;

  /// When the position was taken; null when the phone has sent none in the last 7 days.
  final DateTime? at;
  final double? lat;
  final double? lng;
  final double? accuracyM;

  /// Metres a second.
  final double? speed;

  /// Degrees from north.
  final double? heading;
  final int? battery;
  final bool mocked;

  /// A live position, in the last two minutes (only the CEO, with Live location on).
  final bool live;

  /// Taken outside the check-in (only the CEO sees such positions).
  final bool afterHours;
  final bool checkedIn;
  final DateTime? checkedOutAt;

  /// Checked in, and nothing from the phone for 20 minutes.
  final bool silent;
  final DateTime? silentSince;
  final String? placeName;

  /// Since when the phone has been within 150 m of this position.
  final DateTime? hereSince;

  /// What the phone said it is not set up for, in words ("Location is off").
  final List<String> missing;
  final DateTime? stateAt;

  bool get hasPosition => lat != null && lng != null && at != null;

  bool get moving => (speed ?? 0) >= movingMetresPerSecond;

  PinState get state {
    if (mocked) return PinState.fakeGps;
    if (live) return moving ? PinState.liveMoving : PinState.liveStill;
    if (silent) return PinState.silent;
    if (afterHours || (!checkedIn && checkedOutAt != null)) return PinState.afterCheckOut;
    return PinState.lastSeen;
  }

  /// Why a silent phone is silent, when the phone told it: "location off".
  String? get reason {
    for (final m in missing) {
      if (m == 'Location is off') return 'location off';
      if (m == 'Location is not allowed all the time') return 'permission removed';
    }
    return null;
  }

  /// The reason as a sentence for the silent page: "Location was turned off on the phone".
  String? get reasonSentence => switch (reason) {
        'location off' => 'Location was turned off on the phone',
        'permission removed' => 'Arka may no longer use the location all the time',
        _ => null,
      };

  /// The short place: "Kamla Nagar" (a place's own name, a site, an area or how far from the office).
  String get place => placeName ?? 'Phone location';

  /// The line under the name in the list under the map: "Kamla Nagar · 22 km/h", "Sanjay Place · here 25 min",
  /// "Sikandra · location off", "Checked out 6:40 pm".
  String line(DateTime now) {
    final s = state;
    if (s == PinState.silent) return [place, if (reason != null) reason!].join(' · ');
    if (s == PinState.afterCheckOut) {
      final out = checkedOutAt;
      return [place, if (out != null) 'checked out ${OfficeTime.clock(out)}'].join(' · ');
    }
    final speedWords = kmhWords(speed);
    if (s == PinState.liveMoving && speedWords != null) return '$place · $speedWords';
    final here = hereSince;
    final at0 = at;
    if (here != null && at0 != null && at0.difference(here).inMinutes >= 5) return '$place · here ${stayWords(now.difference(here))}';
    return place;
  }

  /// The words on the right: "4 s" when live, "Silent 3:10 pm", else the time of the position.
  String trailing(DateTime now) {
    final s = state;
    if (s == PinState.silent) return 'Silent ${OfficeTime.clock(silentSince ?? at ?? now)}';
    final at0 = at;
    if (at0 == null) return 'No position';
    if (live) return ageWords(at0, now);
    return OfficeTime.when(at0, now);
  }

  /// The label over the pin on the map: "Aryan · 4 s", "Gaurav · Silent".
  String label(DateTime now) {
    final first = name.split(' ').first;
    final s = state;
    if (s == PinState.silent) return '$first · Silent';
    if (s == PinState.fakeGps) return '$first · Fake GPS';
    if (s == PinState.afterCheckOut) return '$first · Checked out';
    final at0 = at;
    if (at0 == null) return first;
    return '$first · ${live ? ageWords(at0, now) : OfficeTime.clock(at0)}';
  }
}

/// As the map's list shows them (LiveMap): live first, the newest first, then a fake position, the silent, those
/// checked in by the newest position, then the rest by name.
int livePinOrder(LivePin a, LivePin b) {
  int rank(LivePin p) => switch (p.state) {
        PinState.liveMoving || PinState.liveStill => 0,
        PinState.fakeGps => 1,
        PinState.silent => 2,
        PinState.lastSeen => p.checkedIn ? 3 : 4,
        PinState.afterCheckOut => 4,
      };
  final r = rank(a).compareTo(rank(b));
  if (r != 0) return r;
  final t = (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000));
  if (t != 0 && rank(a) < 4) return t;
  return a.name.compareTo(b.name);
}

/// One point of a day's trail (location_trail): the dotted path between the 10-minute positions.
class TrailPoint {
  const TrailPoint({required this.at, required this.lat, required this.lng, this.accuracyM, this.speed, this.battery, this.mocked = false, this.afterHours = false});

  factory TrailPoint.fromMap(Map<String, dynamic> m) => TrailPoint(
        at: _time(m['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        lat: _num(m['lat']) ?? 0,
        lng: _num(m['lng']) ?? 0,
        accuracyM: _num(m['accuracy_m']),
        speed: _num(m['speed']),
        battery: _num(m['battery'])?.round(),
        mocked: m['mocked'] == true,
        afterHours: m['after_hours'] == true,
      );

  final DateTime at;
  final double lat;
  final double lng;
  final double? accuracyM;
  final double? speed;
  final int? battery;
  final bool mocked;
  final bool afterHours;
}

/// One office phone and its setup (office_phones), for Settings, Location.
class OfficePhone {
  const OfficePhone({required this.staffId, required this.name, this.hasKey = false, this.ready = false, this.missing = const [], this.stateAt, this.usedAt});

  factory OfficePhone.fromMap(Map<String, dynamic> m) => OfficePhone(
        staffId: '${m['staff_id']}',
        name: _text(m['name']) ?? '',
        hasKey: m['has_key'] == true,
        ready: m['ready'] == true,
        missing: [for (final x in (m['missing'] is List ? m['missing'] as List : const [])) if (x is String && x.trim().isNotEmpty) x.trim()],
        stateAt: _time(m['state_at']),
        usedAt: _time(m['used_at']),
      );

  final String staffId;
  final String name;

  /// Arka of Build 20 or later was signed in on the phone.
  final bool hasKey;
  final bool ready;
  final List<String> missing;
  final DateTime? stateAt;
  final DateTime? usedAt;

  /// The line under the name: "Checked today, 10:02 am", what to fix, or that Arka is not set up there.
  String line(DateTime now) {
    if (!hasKey) return 'Not set up: sign in on this phone with the new Arka';
    if (missing.isNotEmpty) return missing.first;
    final at = stateAt;
    if (at == null) return 'Waiting for the phone to report';
    return 'Checked ${OfficeTime.dayDiff(at, now) == 0 ? 'today' : OfficeTime.date(at)}, ${OfficeTime.clock(at)}';
  }
}

/// What the phone says of itself (the phone check): what Android lets an app read.
class PhoneCheck {
  const PhoneCheck({required this.locationOn, required this.always, required this.batteryOk, required this.notices});

  final bool locationOn;
  final bool always;
  final bool batteryOk;
  final bool notices;

  bool get ready => locationOn && always && batteryOk && notices;

  Map<String, dynamic> toJson() => {'location_on': locationOn, 'always': always, 'battery_ok': batteryOk, 'notices': notices};

  @override
  bool operator ==(Object other) =>
      other is PhoneCheck && other.locationOn == locationOn && other.always == always && other.batteryOk == batteryOk && other.notices == notices;

  @override
  int get hashCode => Object.hash(locationOn, always, batteryOk, notices);
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : (v is DateTime ? v : null);
