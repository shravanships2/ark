import '../../core/contact.dart';

// The settings Arka keeps in the `settings` table (crm, attendance, company), read with their defaults and
// changed with settings_update, which merges the top-level keys of a patch. A change deep inside one key
// (one cadence's days) therefore sends that whole top-level key, with everything else in it kept.

/// A deep copy of a JSON value, so an edit never touches the value a provider holds.
Object? jsonCopy(Object? value) {
  if (value is Map) return <String, dynamic>{for (final e in value.entries) e.key.toString(): jsonCopy(e.value)};
  if (value is List) return [for (final v in value) jsonCopy(v)];
  return value;
}

/// [value] with whatever it lacks filled in from [defaults], at every level (a list is taken whole).
Map<String, dynamic> withDefaults(Map<String, dynamic> defaults, Map<String, dynamic> value) {
  final out = <String, dynamic>{for (final e in value.entries) e.key: jsonCopy(e.value)};
  defaults.forEach((key, d) {
    final v = out[key];
    if (!out.containsKey(key)) {
      out[key] = jsonCopy(d);
    } else if (d is Map && v is Map) {
      out[key] = withDefaults(Map<String, dynamic>.from(d), Map<String, dynamic>.from(v));
    }
  });
  return out;
}

/// The value at [path] in [value], or null.
Object? valueAt(Map<String, dynamic> value, List<String> path) {
  Object? node = value;
  for (final key in path) {
    if (node is! Map) return null;
    node = node[key];
  }
  return node;
}

/// The patch for settings_update that makes each of [edits] (a path and its new value): every top-level key it
/// touches goes whole, from [current] filled in from [defaults], with the edits made. [current] is not changed.
Map<String, dynamic> patchWith(Map<String, dynamic> current, Map<List<String>, Object?> edits, {Map<String, dynamic> defaults = const {}}) {
  final full = withDefaults(defaults, current);
  final patch = <String, dynamic>{};
  edits.forEach((path, value) {
    if (path.isEmpty) return;
    final top = path.first;
    if (path.length == 1) {
      patch[top] = jsonCopy(value);
      return;
    }
    final had = patch[top];
    final fromFull = full[top];
    final base = had is Map<String, dynamic> ? had : (fromFull is Map ? jsonCopy(fromFull) as Map<String, dynamic> : <String, dynamic>{});
    var node = base;
    for (final key in path.sublist(1, path.length - 1)) {
      final next = node[key];
      if (next is Map<String, dynamic>) {
        node = next;
      } else {
        final made = <String, dynamic>{};
        node[key] = made;
        node = made;
      }
    }
    node[path.last] = jsonCopy(value);
    patch[top] = base;
  });
  return patch;
}

/// The same for one edit.
Map<String, dynamic> patchAt(Map<String, dynamic> current, List<String> path, Object? value, {Map<String, dynamic> defaults = const {}}) =>
    patchWith(current, {path: value}, defaults: defaults);

/// The sales settings (`settings.crm`) as the Build 14 migration seeds them (contract 4.2). The WhatsApp texts
/// come from the database only.
const Map<String, dynamic> crmDefaults = {
  'default_telecaller': null,
  'quote_valid_days': 15,
  'calls': {'min_talk_seconds': 20, 'redial_minutes': 15, 'settle_time': '20:30'},
  'cadences': {
    'speed_to_lead': {
      'retry_hours': [1, 3],
      'days': [1, 3, 7],
      'nurture_days': 30,
      'rounds': 2,
    },
    'qualification': {
      'days': [2, 5, 10],
    },
    'visit_confirmation': {'minutes_before': 60, 'retry_minutes': 10},
    'proposal': {
      'days': [1, 3, 7, 15],
    },
    'nurture': {'whatsapp_days_before': 2},
  },
  'limits': {'attempts_per_day': 3, 'min_gap_minutes': 60, 'whatsapp_quiet_from': '21:00', 'whatsapp_quiet_to': '08:00'},
  // Build 15 (note 27): the quote and technical check limits, in office minutes (540 is one working day)
  'sla': {'first_call_minutes': 30, 'attempt_overdue_minutes': 120, 'outcome_missing_minutes': 30, 'quote_late_minutes': 540, 'check_late_minutes': 540},
  // Build 16 (D1): the rating's numbers, and the Hot lead with no touch on Needs attention (office minutes)
  'rating': {
    'bill_min': 2500,
    'hot_decides_within_days': 15,
    'hot_talk_within_days': 7,
    'cold_decides_after_days': 60,
    'cold_no_answer_tries': 3,
    'cold_quiet_days': 21,
    'hot_quiet_minutes': 540,
    // Build 16, finishing (solution section 2): the follow-ups after a quote for a Hot and a Cold lead
    'hot_quote_days': [1, 2, 4, 7],
    'cold_quote_days': [3, 10],
  },
  // Build 18 (solution section 21): follow-ups that cannot be gamed; on switches the rules on
  'follow_ups': {
    'on': true,
    'customer_window_hours': 24,
    'customer_max_days': 30,
    'typed_back_hours': 24,
    'conversation_days': 7,
    'rescue_after_days': 2,
    'spot_checks_per_week': 2,
    'collect_booking_days': 3,
    'customer_asks_risk': 3,
  },
  // Build 16 (solution section 16): a pasted location farther than this from the office gets a warning
  'location': {'far_km': 60},
  // Build 20 (R89, note 151): the letters of the lead code, before its running number (AG1042)
  'lead_code_letters': 'AG',
  // Build 20 (section 25): the feedback call after a visit, and the cover calls
  'visit_feedback': {'on': true, 'due_before': '16:00', 'next_day_by': '13:00', 'tries': 3, 'try_days': 2, 'concern_days': 2},
  'cover': {'per_day': 3, 'asked_open': 2},
};

/// A setting's values read by path with their defaults filled in, and the patch for settings_update that
/// makes some edits: what a settings sheet works on (the sales settings, the office hours).
abstract class SettingValues {
  Map<String, dynamic> get raw;

  /// The length of the office day in minutes (10 am to 7 pm is 540), for limits counted in office time.
  int get officeDayMinutes;

  Object? at(List<String> path) => valueAt(raw, path);

  int number(List<String> path) {
    final v = at(path);
    return v is num ? v.toInt() : 0;
  }

  List<int> numbers(List<String> path) {
    final v = at(path);
    return v is List ? [for (final x in v) if (x is num) x.toInt()] : const [];
  }

  /// "21:00" style.
  String clock(List<String> path) {
    final v = at(path);
    return v is String ? v : '';
  }

  /// The settings_update patch for [edits].
  Map<String, dynamic> patch(Map<List<String>, Object?> edits);
}

/// `settings.crm` with its defaults, read by path. [officeDayMinutes] is the length of the office day
/// (Settings, Office hours), so a limit in office time reads as working days.
class SalesSettings extends SettingValues {
  SalesSettings(Map<String, dynamic> crm, {this.officeDayMinutes = 540}) : raw = withDefaults(crmDefaults, crm);

  @override
  final Map<String, dynamic> raw;
  @override
  final int officeDayMinutes;

  /// The telecaller new leads go to when the person adding one does not take new leads; null for whoever has
  /// the fewest new leads open.
  String? get defaultTelecaller {
    final v = raw['default_telecaller'];
    return v is String && v.isNotEmpty ? v : null;
  }

  /// The letters before a lead's number (AG in AG1042); new leads only.
  String get leadCodeLetters {
    final v = raw['lead_code_letters'];
    final t = v is String ? v.toUpperCase().replaceAll(RegExp('[^A-Z]'), '') : '';
    return t.isEmpty ? 'AG' : (t.length > 3 ? t.substring(0, 3) : t);
  }

  String template(String key) {
    final w = raw['whatsapp'];
    final t = w is Map ? w[key] : null;
    return t is String ? t : '';
  }

  @override
  Map<String, dynamic> patch(Map<List<String>, Object?> edits) => patchWith(raw, edits, defaults: crmDefaults);
}

/// The office rules in `settings.attendance` as the foundation migration reads them when a key is missing
/// (private.att_*): office 10 am to 7 pm, 10 minutes of grace, a late check-in counted at least 2 hours,
/// Sunday off, a plain notice at the 3rd late day of a month and an alert from the 5th.
const Map<String, dynamic> attendanceDefaults = {
  'office_start': '10:00',
  'office_end': '19:00',
  'grace_minutes': 10,
  'late_counts_minutes': 120,
  'weekly_off': [0],
  'notice_after_late_days': 3,
  'alert_after_late_days': 5,
  // Build 20 (piece G): a position every 10 minutes; Live location off (changed only with live_switch)
  'trail_minutes': 10,
  'live_on': false,
};

/// `settings.attendance` with its defaults, read by path: the office hours, the late rule and the days off.
/// The office pin in it is changed with office_set, never here.
class AttendanceSettings extends SettingValues {
  AttendanceSettings(Map<String, dynamic> attendance) : raw = withDefaults(attendanceDefaults, attendance);

  @override
  final Map<String, dynamic> raw;

  int get startMinutes => clockMinutes(clock(const ['office_start'])) ?? 600;
  int get endMinutes => clockMinutes(clock(const ['office_end'])) ?? 1140;

  @override
  int get officeDayMinutes => endMinutes > startMinutes ? endMinutes - startMinutes : 540;

  /// The weekly days off, 0 Sunday to 6 Saturday, as the database numbers them.
  List<int> get daysOff => numbers(const ['weekly_off']);

  /// Build 20 (piece G): the trail's step, a position every so many minutes (5 to 60).
  int get trailMinutes => number(const ['trail_minutes']);

  /// Build 20: Live location, the CEO's switch (live_switch).
  bool get liveOn => at(const ['live_on']) == true;

  @override
  Map<String, dynamic> patch(Map<List<String>, Object?> edits) => patchWith(raw, edits, defaults: attendanceDefaults);
}

/// Minutes after midnight of "10:30", or null when it is not a time.
int? clockMinutes(String hhmm) {
  final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(hhmm.trim());
  if (m == null) return null;
  return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

/// "10:30" for 630 minutes after midnight, as settings_update takes a time.
String clockOf(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// The WhatsApp messages of `settings.crm.whatsapp`: the key, its name and when it goes.
const List<(String, String, String)> whatsappTemplates = [
  ('intro', 'First hello', 'To a new lead, with the first call'),
  ('bill_ask', 'Ask for the bill', 'A photo of the latest electricity bill'),
  ('documents_list', 'The documents list', 'Aadhaar, PAN, the bill, the passbook or a cancelled cheque, roof access'),
  ('visit_confirm', 'Visit confirmed', 'The day and time of the site visit'),
  ('quote_follow_up', 'After the quote', 'The quote number and the date it is valid until'),
  ('nurture', 'Nurture', 'A short hello before the date the customer gave'),
  ('referral_ask', 'Ask for referrals', 'Neighbours or relatives who may want solar'),
];

/// What a message can fill in, with the words for each.
const List<(String, String)> templateFields = [
  ('name', 'Customer\'s name'),
  ('staff', 'Your name'),
  ('company', 'Company'),
  ('visit', 'Visit day and time'),
  ('quote_no', 'Quote number'),
  ('valid_until', 'Valid until'),
];

/// The longest message settings_update keeps.
const int maxTemplateLength = 1000;

/// The values a preview fills in.
Map<String, String?> templateExample({String staff = 'Aryan', String company = 'ST Green Energy'}) => {
      'name': 'Rakesh Sharma',
      'staff': staff,
      'company': company,
      'visit': 'Sat 31 Oct, 11:00 am',
      'quote_no': 'R-118',
      'valid_until': '15 Nov',
    };

/// The fields a message uses, in order: {name}, {staff}.
List<String> placeholdersIn(String template) {
  final out = <String>[];
  for (final m in RegExp(r'\{([A-Za-z_]+)\}').allMatches(template)) {
    final key = m.group(1)!;
    if (!out.contains(key)) out.add(key);
  }
  return out;
}

/// The fields a message uses that Arka cannot fill in: they would reach the customer as typed.
List<String> unknownPlaceholders(String template) {
  final known = {for (final f in templateFields) f.$1};
  return [for (final p in placeholdersIn(template)) if (!known.contains(p)) p];
}

/// A message as the customer would get it, filled in with [values] (contact.dart's fillTemplate).
String templatePreview(String template, Map<String, String?> values) => fillTemplate(template, values);

/// A pin typed or pasted from Maps ("27.19930, 78.00550", or with a space), or null when it is not one.
({double lat, double lng})? parseLatLng(String typed) {
  final m = RegExp(r'^\s*(-?\d{1,2}(?:\.\d+)?)\s*[, ]\s*(-?\d{1,3}(?:\.\d+)?)\s*$').firstMatch(typed);
  if (m == null) return null;
  final lat = double.parse(m.group(1)!);
  final lng = double.parse(m.group(2)!);
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  return (lat: lat, lng: lng);
}

/// The radii the office pin offers, in metres (office_set takes 50 to 1000).
const List<int> officeRadii = [50, 100, 150, 200, 300, 500, 1000];

/// The company details printed on receipts (`settings.company`). Nothing is made up: a missing value stays empty.
class CompanyDetails {
  const CompanyDetails({this.name = 'ST Green Energy', this.address = '', this.phone = '', this.email = '', this.gstin = ''});

  factory CompanyDetails.fromSettings(Map<String, dynamic> m) {
    String text(String key, String fallback) => m[key] is String ? (m[key] as String) : fallback;
    return CompanyDetails(
      name: text('name', 'ST Green Energy'),
      address: text('address', ''),
      phone: text('phone', ''),
      email: text('email', ''),
      gstin: text('gstin', ''),
    );
  }

  final String name;
  final String address;
  final String phone;
  final String email;
  final String gstin;

  Map<String, dynamic> toJson() => {'name': name.trim(), 'address': address.trim(), 'phone': phone.trim(), 'email': email.trim(), 'gstin': gstin.trim().toUpperCase()};

  /// How many of the five are filled in.
  int get filled => [name, address, phone, email, gstin].where((v) => v.trim().isNotEmpty).length;
}

/// What is wrong with the company details, or null. Empty is allowed for all but the name.
String? companyProblem(CompanyDetails c) {
  if (c.name.trim().isEmpty) return 'Give the company name as it goes on a receipt.';
  final email = c.email.trim();
  if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return 'Check the email address.';
  final digits = c.phone.replaceAll(RegExp(r'\D'), '');
  if (c.phone.trim().isNotEmpty && (digits.length < 10 || digits.length > 13 || RegExp(r'[^0-9+\- ]').hasMatch(c.phone.trim()))) {
    return 'Check the phone number: digits, spaces and + only.';
  }
  final gstin = c.gstin.trim().toUpperCase();
  if (gstin.isNotEmpty && !RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$').hasMatch(gstin)) {
    return 'A GSTIN is 15 letters and digits, such as 09ABCDE1234F1Z5.';
  }
  if (c.address.trim().length > 300) return 'Keep the address under 300 letters.';
  return null;
}
