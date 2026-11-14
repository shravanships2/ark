import 'dart:math' as math;

// The location trail as plain Dart (note 46), so the tests can run it with fixed times: what a fix is, how
// fixes become stops, and how stops wait on the phone and go in small batches.
//
// The phone records stops, not a dot every few minutes. The position stream reports a point only after
// about 200 m of movement ([pointFilterM]); a stop is the person staying within about 100 m ([stopRadiusM])
// for 5 minutes ([stopDwell]). While the stream is quiet (the person has not moved 200 m), the phone takes
// one fix to confirm the stop once the 5 minutes have passed; while a stop is open no fix is needed, as the
// stream reports leaving. Closed stops wait on the phone and go every 15 minutes ([syncEvery]), when the
// network returns, and at check-out.

/// A point is reported after about this much movement.
const int pointFilterM = 200;

/// A stop is the person staying within about this distance...
const double stopRadiusM = 100;

/// ...for this long.
const Duration stopDwell = Duration(minutes: 5);

/// A fix less sure than this (the phone's own estimate, in metres) says nothing about where the person is.
const double worstAccuracyM = 150;

/// Stops wait on the phone and go in one small batch this often.
const Duration syncEvery = Duration(minutes: 15);

/// Two stops at the same place with a gap this short were one stop, split by a stray fix.
const Duration mergeGap = Duration(minutes: 10);

/// The distance in metres between two points on the earth (haversine, radius 6,371 km), the same sum as the
/// database's private.distance_m.
double metersBetween(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// One position from the phone: where, when, and how sure (metres; 0 when the phone does not say).
class Fix {
  const Fix(this.lat, this.lng, this.at, {this.accuracy = 0});

  final double lat;
  final double lng;
  final DateTime at;
  final double accuracy;

  double metersTo(double lat2, double lng2) => metersBetween(lat, lng, lat2, lng2);

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'at': at.toUtc().toIso8601String(), 'accuracy': accuracy};

  static Fix? fromJson(Object? v) {
    if (v is! Map) return null;
    final lat = _number(v['lat']);
    final lng = _number(v['lng']);
    final at = DateTime.tryParse('${v['at']}');
    if (lat == null || lng == null || at == null) return null;
    return Fix(lat, lng, at, accuracy: _number(v['accuracy']) ?? 0);
  }
}

/// A stop: the place, when the person came and when they left; [area] is the phone's own name for the place
/// (the database names it from the places it knows first). An open stop has no [leftAt] yet.
class TrailStop {
  const TrailStop({required this.lat, required this.lng, required this.arrivedAt, this.leftAt, this.area});

  final double lat;
  final double lng;
  final DateTime arrivedAt;
  final DateTime? leftAt;
  final String? area;

  bool get closed => leftAt != null;

  Duration get length => (leftAt ?? arrivedAt).difference(arrivedAt);

  TrailStop copyWith({DateTime? leftAt, String? area}) =>
      TrailStop(lat: lat, lng: lng, arrivedAt: arrivedAt, leftAt: leftAt ?? this.leftAt, area: area ?? this.area);

  /// As location_sync takes one of `p_stops`: `{lat, lng, arrived_at, left_at, area}`.
  Map<String, dynamic> toJson() => {
        'lat': double.parse(lat.toStringAsFixed(6)),
        'lng': double.parse(lng.toStringAsFixed(6)),
        'arrived_at': arrivedAt.toUtc().toIso8601String(),
        'left_at': leftAt?.toUtc().toIso8601String(),
        'area': area,
      };

  static TrailStop? fromJson(Object? v) {
    if (v is! Map) return null;
    final lat = _number(v['lat']);
    final lng = _number(v['lng']);
    final arrived = DateTime.tryParse('${v['arrived_at']}');
    if (lat == null || lng == null || arrived == null) return null;
    final area = v['area'];
    return TrailStop(
      lat: lat,
      lng: lng,
      arrivedAt: arrived,
      leftAt: v['left_at'] == null ? null : DateTime.tryParse('${v['left_at']}'),
      area: area is String && area.trim().isNotEmpty ? area.trim() : null,
    );
  }
}

double? _number(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);

/// Turns fixes into stops.
///
/// The anchor is where the person has been since [_Anchor.since]. A fix within [radiusM] of it keeps it; once
/// a fix confirms the person is still there [dwell] after it began, the stop opens, from [_Anchor.since]. A
/// fix further away closes the open stop at that fix's time and starts a new anchor there. When a confirming
/// fix finds the person a little further on but still within the stream's [filterM] of a reported point, they
/// never left the area, so the anchor moves there and keeps its start.
class StopDetector {
  StopDetector({
    this.radiusM = stopRadiusM,
    this.dwell = stopDwell,
    this.filterM = pointFilterM,
    this.worstAccuracy = worstAccuracyM,
    this.confirmEvery = const Duration(minutes: 1),
  });

  final double radiusM;
  final Duration dwell;
  final int filterM;
  final double worstAccuracy;

  /// The least time between two confirming fixes.
  final Duration confirmEvery;

  _Anchor? _anchor;
  TrailStop? _open;
  DateTime? _lastConfirm;
  Fix? _last;

  /// The stop the person is at now, if any.
  TrailStop? get open => _open;

  /// The latest good fix: the position sent as "now" with each batch.
  Fix? get last => _last;

  /// A point from the position stream (the person moved about [filterM]) or a confirming fix ([confirm]).
  /// Returns the stop that closed, if this fix closed one.
  TrailStop? add(Fix f, {bool confirm = false}) {
    if (f.accuracy > worstAccuracy) return null; // a poor fix says nothing either way
    _last = f;
    if (confirm) _lastConfirm = f.at;
    final a = _anchor;
    if (a == null) {
      _anchor = _Anchor(f.lat, f.lng, f.at, fromStream: !confirm);
      return null;
    }
    final d = f.metersTo(a.lat, a.lng);
    if (d <= radiusM) {
      if (_open == null && !f.at.isBefore(a.since.add(dwell))) {
        _open = TrailStop(lat: a.lat, lng: a.lng, arrivedAt: a.since);
      }
      return null;
    }
    if (_open != null) {
      // the stream reported a point away from the stop: the person left
      final closed = _open!.copyWith(leftAt: f.at);
      _open = null;
      _anchor = _Anchor(f.lat, f.lng, f.at, fromStream: !confirm);
      return closed;
    }
    if (confirm && a.fromStream && d <= filterM) {
      // quiet stream, a little further on: still in the area of the last point since it was reported
      _anchor = _Anchor(f.lat, f.lng, a.since, fromStream: false);
      return null;
    }
    _anchor = _Anchor(f.lat, f.lng, f.at, fromStream: !confirm);
    return null;
  }

  /// Whether a confirming fix is due at [now]: the person has been in one area for [dwell] with no stop open
  /// yet, and no confirming fix was taken in the last [confirmEvery].
  bool confirmDue(DateTime now) {
    final a = _anchor;
    if (a == null || _open != null) return false;
    if (now.isBefore(a.since.add(dwell))) return false;
    final c = _lastConfirm;
    return c == null || !now.isBefore(c.add(confirmEvery));
  }

  /// At check-out: the open stop closes at [now].
  TrailStop? finish(DateTime now) {
    final o = _open;
    _open = null;
    _anchor = null;
    _lastConfirm = null;
    return o?.copyWith(leftAt: now.isBefore(o.arrivedAt) ? o.arrivedAt : now);
  }

  /// The detector's state, kept on the phone so a restart of the app mid-stop keeps the stop's arrival.
  Map<String, dynamic> toJson() => {
        if (_anchor != null) 'anchor': _anchor!.toJson(),
        if (_open != null) 'open': _open!.toJson(),
        if (_last != null) 'last': _last!.toJson(),
      };

  void restore(Object? json) {
    if (json is! Map) return;
    _anchor = _Anchor.fromJson(json['anchor']);
    _open = TrailStop.fromJson(json['open']);
    _last = Fix.fromJson(json['last']);
  }
}

class _Anchor {
  const _Anchor(this.lat, this.lng, this.since, {required this.fromStream});

  final double lat;
  final double lng;
  final DateTime since;

  /// A point the stream reported (the person had moved about 200 m to get there), not a confirming fix.
  final bool fromStream;

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'since': since.toUtc().toIso8601String(), 'stream': fromStream};

  static _Anchor? fromJson(Object? v) {
    if (v is! Map) return null;
    final lat = _number(v['lat']);
    final lng = _number(v['lng']);
    final since = DateTime.tryParse('${v['since']}');
    if (lat == null || lng == null || since == null) return null;
    return _Anchor(lat, lng, since, fromStream: v['stream'] == true);
  }
}

/// Closed stops waiting on the phone, oldest first. A stop at the same place as the one before it, starting
/// within [mergeGap] of its end, extends it (a stray fix split one stop in two), as long as neither has gone.
class TrailQueue {
  TrailQueue([List<TrailStop> stops = const []]) : _stops = [...stops];

  final List<TrailStop> _stops;

  List<TrailStop> get stops => List.unmodifiable(_stops);
  bool get isEmpty => _stops.isEmpty;
  int get length => _stops.length;

  void add(TrailStop s, {double radiusM = stopRadiusM, Duration gap = mergeGap}) {
    if (_stops.isNotEmpty) {
      final prev = _stops.last;
      final end = prev.leftAt ?? prev.arrivedAt;
      final near = metersBetween(prev.lat, prev.lng, s.lat, s.lng) <= radiusM;
      if (near && !s.arrivedAt.isAfter(end.add(gap))) {
        final left = s.leftAt == null ? prev.leftAt : (prev.leftAt == null || s.leftAt!.isAfter(prev.leftAt!) ? s.leftAt : prev.leftAt);
        _stops[_stops.length - 1] = TrailStop(lat: prev.lat, lng: prev.lng, arrivedAt: prev.arrivedAt, leftAt: left, area: prev.area ?? s.area);
        return;
      }
    }
    _stops.add(s);
  }

  /// Fills in the area the phone found for a stop.
  void name(TrailStop s, String area) {
    for (var i = 0; i < _stops.length; i++) {
      final x = _stops[i];
      if (x.arrivedAt == s.arrivedAt && x.lat == s.lat && x.lng == s.lng && x.area == null) _stops[i] = x.copyWith(area: area);
    }
  }

  /// The first [max] stops, for one batch.
  List<TrailStop> batch({int max = 20}) => _stops.take(max).toList();

  /// Takes off the stops a batch sent.
  void sent(List<TrailStop> batch) {
    for (final s in batch) {
      final i = _stops.indexWhere((x) => x.arrivedAt == s.arrivedAt && x.lat == s.lat && x.lng == s.lng);
      if (i >= 0) _stops.removeAt(i);
    }
  }

  List<Map<String, dynamic>> toJson() => [for (final s in _stops) s.toJson()];

  static TrailQueue fromJson(Object? v) =>
      TrailQueue([if (v is List) for (final x in v) if (TrailStop.fromJson(x) case final s?) s]);
}

/// Whether a batch should go at [now]: every [every] since the last one (the heartbeat that keeps the person
/// from showing as silent), or at once when there is something to send and the last try found no network
/// ([pending] after a failure).
bool syncDue({required DateTime now, DateTime? lastSent, Duration every = syncEvery}) =>
    lastSent == null || !now.isBefore(lastSent.add(every));

/// "1 h 25 min", "40 min": how long a stop lasted.
String stayWords(Duration d) {
  final m = d.inMinutes;
  if (m < 60) return '${m < 1 ? 1 : m} min';
  final h = m ~/ 60;
  final rest = m % 60;
  return rest == 0 ? '$h h' : '$h h $rest min';
}
