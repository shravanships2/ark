import 'dart:convert';

// What a step asks for before Done (note 18): its proof fields as `job_step_recipe.proof` holds them, and the
// rules the Steps of each stage editor keeps. The database stays the judge: recipe_step_update refuses a locked
// field removed or loosened (`locked_field`), and job_step_done refuses Done until the required proof is in.
// These rules let the editor say what is wrong before anything is saved.

/// The kinds of proof, in the order the editor offers them.
const List<String> proofTypes = ['photo', 'number', 'text', 'date', 'choice', 'yesno'];

/// A kind of proof in words.
String proofTypeWords(String type) => switch (type) {
      'photo' => 'Photos',
      'number' => 'Number',
      'text' => 'Text',
      'date' => 'Date',
      'choice' => 'Pick from a list',
      'yesno' => 'Yes or no',
      _ => type,
    };

/// The units a number offers at a tap; any other short unit can be typed.
const List<String> proofUnits = ['₹', 'kW', 'units'];

/// The photo counts the editor offers.
const List<int> proofPhotoCounts = [1, 2, 3, 4, 5, 6, 8, 10];

/// The most photos one field may ask for, and the most fields on one step.
const int maxProofPhotos = 20;
const int maxProofFields = 12;

/// One proof field: `{"key", "label", "type", "required", "min", "unit", "options", "pattern", "locked"}`.
/// [extra] keeps any other key the database puts on a field (a rule of Arka's), so saving never drops it.
class ProofField {
  const ProofField({
    required this.key,
    required this.label,
    required this.type,
    this.isRequired = true,
    this.min,
    this.unit,
    this.options,
    this.pattern,
    this.locked = false,
    this.extra = const {},
  });

  factory ProofField.fromMap(Map<String, dynamic> m) {
    final options = m['options'];
    final min = m['min'];
    final key = m['key'];
    final label = m['label'];
    return ProofField(
      key: key is String ? key : '',
      label: label is String && label.trim().isNotEmpty ? label : (key is String ? key : ''),
      type: m['type'] is String ? m['type'] as String : 'text',
      isRequired: m['required'] != false,
      min: min is num ? min.toInt() : null,
      unit: m['unit'] is String ? m['unit'] as String : null,
      options: options is List ? [for (final o in options) if (o != null) o.toString()] : null,
      pattern: m['pattern'] is String ? m['pattern'] as String : null,
      locked: m['locked'] == true,
      extra: {for (final e in m.entries) if (!_known.contains(e.key)) e.key: e.value},
    );
  }

  static const Set<String> _known = {'key', 'label', 'type', 'required', 'min', 'unit', 'options', 'pattern', 'locked'};

  final String key;
  final String label;
  final String type;
  final bool isRequired;

  /// How many photos, at least (photo fields).
  final int? min;

  /// The word after a number: ₹, kW, units.
  final String? unit;

  /// The choices of a pick from a list.
  final List<String>? options;

  /// A regular expression a text must match (16 digits for a DCR number).
  final String? pattern;

  /// Arka's own rules need this field: it cannot be removed or loosened.
  final bool locked;
  final Map<String, dynamic> extra;

  /// As the database keeps it. Empty words become null.
  Map<String, dynamic> toJson() => {
        ...extra,
        'key': key,
        'label': label.trim(),
        'type': type,
        'required': isRequired,
        'min': min,
        'unit': _blankToNull(unit),
        'options': options,
        'pattern': _blankToNull(pattern),
        'locked': locked,
      };

  ProofField copyWith({String? label, bool? isRequired, int? min, String? unit, List<String>? options, String? pattern}) => ProofField(
        key: key,
        label: label ?? this.label,
        type: type,
        isRequired: isRequired ?? this.isRequired,
        min: min ?? this.min,
        unit: unit ?? this.unit,
        options: options ?? this.options,
        pattern: pattern ?? this.pattern,
        locked: locked,
        extra: extra,
      );

  /// The same field as another kind: what only the old kind uses is dropped, the new kind starts plain
  /// (one photo, no unit, any text, no options yet).
  ProofField withType(String newType) => ProofField(
        key: key,
        label: label,
        type: newType,
        isRequired: isRequired,
        min: newType == 'photo' ? (type == 'photo' ? min : 1) : null,
        unit: newType == 'number' && type == 'number' ? unit : null,
        options: newType == 'choice' ? (type == 'choice' ? options : const []) : null,
        pattern: newType == 'text' && type == 'text' ? pattern : null,
        locked: locked,
        extra: extra,
      );

  static String? _blankToNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
}

/// The proof list of a recipe row (jsonb), or none.
List<ProofField> proofFrom(Object? value) {
  if (value is! List) return const [];
  return [for (final m in value) if (m is Map) ProofField.fromMap(Map<String, dynamic>.from(m))];
}

/// The proof list as recipe_step_update and recipe_step_add take it.
List<Map<String, dynamic>> proofJson(List<ProofField> fields) => [for (final f in fields) f.toJson()];

/// Two proof lists that save the same.
bool sameProof(List<ProofField> a, List<ProofField> b) => jsonEncode(proofJson(a)) == jsonEncode(proofJson(b));

/// The key of a new field, from its words ("Receipt photo" is receipt_photo), not one of [taken]. The key never
/// changes after, since a job step keeps its values by key.
String proofKeyFor(String label, Iterable<String> taken) {
  var base = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (base.length > 40) base = base.substring(0, 40).replaceAll(RegExp(r'_+$'), '');
  if (base.isEmpty) base = 'field';
  final used = taken.toSet();
  var key = base;
  var n = 1;
  while (used.contains(key)) {
    n++;
    key = '${base}_$n';
  }
  return key;
}

/// Options typed one on each line: trimmed, without empty lines or repeats.
List<String> optionsFrom(String typed) {
  final out = <String>[];
  for (final line in typed.split('\n')) {
    final o = line.trim();
    if (o.isNotEmpty && !out.contains(o)) out.add(o);
  }
  return out;
}

/// The check "digits only" on a text.
const String digitsOnlyPattern = r'^[0-9]+$';

/// The check "exactly [n] digits" (16 for a DCR certificate number).
String digitsPattern(int n) => '^[0-9]{$n}\$';

/// [n] when [pattern] asks for exactly n digits, else null.
int? exactDigits(String? pattern) {
  final m = RegExp(r'^\^(?:\[0-9\]|\\d)\{(\d+)\}\$$').firstMatch(pattern ?? '');
  return m == null ? null : int.tryParse(m.group(1)!);
}

/// Whether [pattern] is a regular expression Arka can use.
bool patternValid(String pattern) {
  try {
    RegExp(pattern);
    return true;
  } on FormatException {
    return false;
  }
}

/// The check on a text in words: "Any text", "Digits only", "16 digits", "A set pattern".
String patternWords(String? pattern) {
  final p = pattern?.trim() ?? '';
  if (p.isEmpty) return 'Any text';
  if (p == digitsOnlyPattern || p == r'^\d+$') return 'Digits only';
  final n = exactDigits(p);
  if (n != null) return n == 1 ? '1 digit' : '$n digits';
  return 'A set pattern';
}

/// The checks a text field offers: any text, digits only, a set number of digits, or a pattern of its own.
enum TextCheck { any, digits, exact, pattern }

/// The check [pattern] stands for.
TextCheck checkOf(String? pattern) {
  final p = pattern?.trim() ?? '';
  if (p.isEmpty) return TextCheck.any;
  if (p == digitsOnlyPattern || p == r'^\d+$') return TextCheck.digits;
  if (exactDigits(p) != null) return TextCheck.exact;
  return TextCheck.pattern;
}

/// The pattern a check saves: none for any text, digits, exactly the [digits] typed, or the [pattern] typed.
/// Null when the count of digits is not a number from 1 to 30.
String? patternFor(TextCheck check, {String digits = '', String pattern = ''}) => switch (check) {
      TextCheck.any => '',
      TextCheck.digits => digitsOnlyPattern,
      TextCheck.exact => (int.tryParse(digits.trim()) ?? 0) >= 1 && (int.tryParse(digits.trim()) ?? 0) <= 30 ? digitsPattern(int.parse(digits.trim())) : null,
      TextCheck.pattern => pattern.trim(),
    };

/// "Photos, at least 5 · required" for a field's line in the list.
String proofLine(ProofField f) {
  final what = switch (f.type) {
    'photo' => (f.min ?? 1) <= 1 ? 'Photo' : 'Photos, at least ${f.min}',
    'number' => (f.unit ?? '').trim().isEmpty ? 'Number' : 'Number in ${f.unit!.trim()}',
    'text' => (f.pattern ?? '').trim().isEmpty ? 'Text' : 'Text, ${patternWords(f.pattern).toLowerCase()}',
    'choice' => (f.options ?? const <String>[]).isEmpty ? 'Pick from a list' : 'Pick: ${f.options!.join(', ')}',
    _ => proofTypeWords(f.type),
  };
  return '$what · ${f.isRequired ? 'required' : 'optional'}';
}

/// A step's proof in a few words for its line: "Proof: Receipt photo and 3 more".
String? proofSummary(List<ProofField> fields) {
  if (fields.isEmpty) return null;
  final first = fields.first.label.trim();
  return fields.length == 1 ? 'Proof: $first' : 'Proof: $first and ${fields.length - 1} more';
}

/// Whether the editor may take [field] off its step.
bool canRemoveProof(ProofField field) => !field.locked;

/// What is wrong with one field, in words, or null. [before] is the field as saved: a locked field keeps its
/// kind, stays required, keeps at least its photos and keeps its check, options and unit.
String? proofFieldProblem(ProofField field, {ProofField? before}) {
  final label = field.label.trim();
  if (label.isEmpty) return 'Say what to ask for.';
  if (label.length > 80) return 'Keep the words under 80 letters.';
  switch (field.type) {
    case 'photo':
      final n = field.min ?? 1;
      if (n < 1 || n > maxProofPhotos) return 'Ask for 1 to $maxProofPhotos photos.';
    case 'choice':
      final o = field.options ?? const <String>[];
      if (o.length < 2) return 'Give at least two options to pick from.';
      if (o.toSet().length != o.length) return 'Give each option once.';
    case 'text':
      final p = field.pattern?.trim() ?? '';
      if (p.isNotEmpty && !patternValid(p)) return 'That pattern is not one Arka can read.';
    case 'number':
      if ((field.unit ?? '').trim().length > 12) return 'Keep the unit short, such as kW.';
  }
  if (before != null && before.locked) {
    final name = before.label.trim();
    if (field.type != before.type) return 'Arka\'s rules need $name as ${proofTypeWords(before.type).toLowerCase()}.';
    if (before.isRequired && !field.isRequired) return 'Arka\'s rules need $name: it stays required.';
    if (before.type == 'photo' && (field.min ?? 1) < (before.min ?? 1)) return 'Arka\'s rules need at least ${before.min} photos for $name.';
    if ((field.pattern ?? '').trim() != (before.pattern ?? '').trim()) return 'Arka\'s rules need the check on $name as it is.';
    if (jsonEncode(field.options) != jsonEncode(before.options)) return 'Arka\'s rules need the options of $name as they are.';
    if ((field.unit ?? '').trim() != (before.unit ?? '').trim()) return 'Arka\'s rules need the unit of $name as it is.';
  }
  return null;
}

/// What is wrong with a step's proof list, or null. [before] is the list as saved: its locked fields stay.
String? proofListProblem(List<ProofField> fields, List<ProofField> before) {
  final keys = {for (final f in fields) f.key};
  for (final b in before) {
    if (b.locked && !keys.contains(b.key)) return 'Arka\'s rules need ${b.label.trim()}. It stays on the step.';
  }
  if (fields.length > maxProofFields) return 'Keep it to $maxProofFields fields or fewer.';
  final seen = <String>{};
  for (final f in fields) {
    if (!seen.add(f.label.trim().toLowerCase())) return 'Two fields are called ${f.label.trim()}. Give each its own words.';
  }
  final byKey = {for (final b in before) b.key: b};
  for (final f in fields) {
    final problem = proofFieldProblem(f, before: byKey[f.key]);
    if (problem != null) return problem;
  }
  return null;
}
