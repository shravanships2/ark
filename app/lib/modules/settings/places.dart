import '../attendance/attendance_place.dart';

// The places Arka knows (Build 15, note 46): the office, the Torrent and DVVNL offices, bank branches and
// others. A location stop within a place's radius is named after it ("Torrent office, 11:00 to 12:15"). Saved
// with place_save (`settings.edit`); a place taken off the list stays on the stops that already name it.

/// The kinds of place, in the order the page lists them.
const List<String> placeKinds = ['office', 'discom', 'bank', 'other'];

/// One kind in words, for a chip: "The office", "DISCOM office", "Bank branch", "Other".
String placeKindWords(String kind) => switch (kind) {
      'office' => 'The office',
      'discom' => 'DISCOM office',
      'bank' => 'Bank branch',
      _ => 'Other',
    };

/// The heading of a kind's group on the page.
String placeGroupWords(String kind) => switch (kind) {
      'office' => 'The office',
      'discom' => 'DISCOM offices',
      'bank' => 'Bank branches',
      _ => 'Other places',
    };

/// A name to start from for a kind ("Torrent Power office, Sanjay Place").
String placeHint(String kind) => switch (kind) {
      'office' => 'ST Green office, Sanjay Place',
      'discom' => 'Torrent Power office, Sanjay Place',
      'bank' => 'SBI, Sanjay Place branch',
      _ => 'Store, Lohamandi',
    };

/// The radii a place offers, in metres.
const List<int> placeRadii = [50, 100, 150, 200, 300, 500];

/// A place as `places` holds it.
class Place {
  const Place({required this.id, required this.kind, required this.name, required this.lat, required this.lng, this.radiusM = 150, this.active = true});

  factory Place.fromMap(Map<String, dynamic> m) {
    double number(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
    final kind = m['kind'];
    final radius = m['radius_m'];
    return Place(
      id: m['id'] as String,
      kind: kind is String && placeKinds.contains(kind) ? kind : 'other',
      name: m['name'] is String ? (m['name'] as String).trim() : '',
      lat: number(m['lat']),
      lng: number(m['lng']),
      radiusM: radius is num ? radius.toInt() : 150,
      active: m['active'] != false,
    );
  }

  final String id;
  final String kind;
  final String name;
  final double lat;
  final double lng;
  final int radiusM;
  final bool active;

  /// "27.19930, 78.00550"
  String get pinWords => OfficePin(lat: lat, lng: lng).pinWords;

  /// "Within 150 m · 27.19930, 78.00550"
  String get line => 'Within $radiusM m · $pinWords';
}

/// A place being added or changed on its sheet.
class PlaceDraft {
  const PlaceDraft({this.id, this.kind = 'discom', this.name = '', this.lat, this.lng, this.radiusM = 150});

  factory PlaceDraft.of(Place p) => PlaceDraft(id: p.id, kind: p.kind, name: p.name, lat: p.lat, lng: p.lng, radiusM: p.radiusM);

  final String? id;
  final String kind;
  final String name;
  final double? lat;
  final double? lng;
  final int radiusM;

  bool get isNew => id == null;
  bool get hasPin => lat != null && lng != null;

  PlaceDraft copyWith({String? kind, String? name, double? lat, double? lng, int? radiusM}) => PlaceDraft(
        id: id,
        kind: kind ?? this.kind,
        name: name ?? this.name,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        radiusM: radiusM ?? this.radiusM,
      );
}

/// What is wrong with a place before it is saved, or null: a kind, a name of its own, a pin on the map and a
/// radius of 50 to 1000 m. [others] are the places already on the list.
String? placeProblem(PlaceDraft d, {List<Place> others = const []}) {
  if (!placeKinds.contains(d.kind)) return 'Pick what kind of place it is.';
  final name = d.name.trim();
  if (name.length < 2) return 'Give the place a name, such as ${placeHint(d.kind)}.';
  if (name.length > 80) return 'Keep the name under 80 letters.';
  if (!d.hasPin) return 'Set the pin: stand at its door and tap Set to where I am now, or paste the pin from Maps.';
  if (d.lat!.abs() > 90 || d.lng!.abs() > 180) return 'That pin is not on the map. Paste it again from Maps.';
  if (d.radiusM < 50 || d.radiusM > 1000) return 'Give a radius from 50 to 1000 metres.';
  final same = others.where((p) => p.active && p.id != d.id && p.name.trim().toLowerCase() == name.toLowerCase());
  if (same.isNotEmpty) return 'Another place is already called $name. Give this one its own name.';
  return null;
}

/// The places on the list (not taken off), by kind in the page's order, each kind by name.
List<(String, List<Place>)> placesByKind(List<Place> places) => [
      for (final k in placeKinds)
        (k, [for (final p in places) if (p.active && p.kind == k) p]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()))),
    ];

/// The places to suggest adding, as drafts: the office from the office pin when no office place exists yet,
/// and the Torrent and DVVNL offices when no DISCOM office does.
List<PlaceDraft> placeSuggestions(List<Place> places, OfficePin office) {
  final active = [for (final p in places) if (p.active) p];
  bool has(String kind, [String? word]) => active.any((p) => p.kind == kind && (word == null || p.name.toLowerCase().contains(word)));
  return [
    if (!has('office')) PlaceDraft(kind: 'office', name: office.name, lat: office.lat, lng: office.lng, radiusM: office.isSet ? office.radiusM : 150),
    if (!has('discom', 'torrent')) const PlaceDraft(kind: 'discom', name: 'Torrent Power office'),
    if (!has('discom', 'dvvnl')) const PlaceDraft(kind: 'discom', name: 'DVVNL office'),
  ];
}
