import 'dart:convert';

// What a step asks for before Done (note 18): its proof fields as `job_step_recipe.proof` holds them, and the
// rules the Steps of each stage editor keeps. The database stays the judge: recipe_step_update refuses a locked
// field removed or loosened (`locked_field`), and job_step_done refuses Done until the required proof is in.
// These rules let the editor say what is wrong before anything is saved.

/// The kinds of proof, in the order the editor offers them. A checklist (Build 15) is a list of items ticked
/// present, such as the DVVNL file and the bank file; its value is the list of ticked keys, and required means
/// every item ticked.
const List<String> proofTypes = ['photo', 'number', 'text', 'date', 'choice', 'yesno', 'checklist'];

/// A kind of proof in words.
String proofTypeWords(String type) => switch (type) {
      'photo' => 'Photos',
      'number' => 'Number',
      'text' => 'Text',
      'date' => 'Date',
      'choice' => 'Pick from a list',
      'yesno' => 'Yes or no',
      'checklist' => 'Checklist',
      _ => type,
    };

/// The most items one checklist may hold.
const int maxChecklistItems = 30;

/// The documents a checklist item can stand for (documents.kind), in the order the editor offers them: the
/// customer's documents first, then the papers of the DISCOM file and the bank file.
const List<String> checklistDocumentKinds = [
  'aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'photo', 'ownership_proof',
  'agreement', 'feasibility_report', 'feasibility_approval', 'digital_approval_letter', 'quotation', 'e_token',
  'acknowledgement_letter', 'empanelment_letter', 'dcr_certificate', 'jcr', 'pre_photo', 'post_photo', 'wcr',
  'margin_receipt', 'loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken', 'sanction_letter',
  'loan_agreement', 'bank_stamp_page', 'satisfaction_letter', 'handover_sheet',
];

/// A document kind in words, as the documents checklist names it.
String documentKindWords(String kind) => switch (kind) {
      'aadhaar_front' => 'Aadhaar front',
      'aadhaar_back' => 'Aadhaar back',
      'pan' => 'PAN',
      'bill' => 'Electricity bill',
      'passbook' => 'Passbook or cancelled cheque',
      'bank_stamp_page' => 'Bank stamp page',
      'photo' => 'Photo',
      'ownership_proof' => 'Ownership proof or NOC',
      'loan_papers' => 'Loan papers',
      'income_proof' => 'Income proof',
      'co_borrower_kyc' => 'Co-borrower KYC',
      'jan_samarth_etoken' => 'Jan Samarth e-token',
      'sanction_letter' => 'Sanction letter',
      'loan_agreement' => 'Loan agreement',
      'quotation' => 'Quotation',
      'feasibility_report' => 'Feasibility report',
      'agreement' => 'Agreement',
      'wcr' => 'WCR',
      'satisfaction_letter' => 'Satisfaction letter',
      'dcr_certificate' => 'DCR certificate',
      'handover_sheet' => 'Handover sheet',
      'digital_approval_letter' => 'Digital approval letter',
      'feasibility_approval' => 'Approval of feasibility',
      'e_token' => 'E-token',
      'acknowledgement_letter' => 'Acknowledgement letter',
      'empanelment_letter' => 'Empanelment letter',
      'pre_photo' => 'Pre-photo',
      'post_photo' => 'Post photo',
      'jcr' => 'JCR',
      'margin_receipt' => 'Margin money receipt',
      _ => kind.replaceAll('_', ' '),
    };

/// One item of a checklist: `{"key", "label", "document_kind"}`. [documentKind] (optional) is the document it
/// stands for, so the job shows "in Arka" beside it when the job has that document.
class ChecklistItem {
  const ChecklistItem({required this.key, required this.label, this.documentKind});

  factory ChecklistItem.fromMap(Map<String, dynamic> m) {
    final key = m['key'];
    final label = m['label'];
    final kind = m['document_kind'];
    return ChecklistItem(
      key: key is String ? key : '',
      label: label is String && label.trim().isNotEmpty ? label : (key is String ? key : ''),
      documentKind: kind is String && kind.trim().isNotEmpty ? kind.trim() : null,
    );
  }

  final String key;
  final String label;
  final String? documentKind;

  Map<String, dynamic> toJson() => {'key': key, 'label': label.trim(), 'document_kind': documentKind};

  /// [documentKind] '' takes the document off.
  ChecklistItem copyWith({String? label, String? documentKind}) => ChecklistItem(
        key: key,
        label: label ?? this.label,
        documentKind: documentKind == null ? this.documentKind : (documentKind.isEmpty ? null : documentKind),
      );
}

/// The items of a checklist as the database keeps them, or none.
List<ChecklistItem> checklistFrom(Object? value) {
  if (value is! List) return const [];
  return [for (final m in value) if (m is Map) ChecklistItem.fromMap(Map<String, dynamic>.from(m))];
}

/// "1 item", "10 items".
String itemsWords(int n) => n == 1 ? '1 item' : '$n items';

/// The units a number offers at a tap; any other short unit can be typed.
const List<String> proofUnits = ['₹', 'kW', 'units'];

/// The photo counts the editor offers.
const List<int> proofPhotoCounts = [1, 2, 3, 4, 5, 6, 8, 10];

/// The most photos one field may ask for, and the most fields on one step.
const int maxProofPhotos = 20;
const int maxProofFields = 12;

/// One proof field: `{"key", "label", "type", "required", "min", "unit", "options", "pattern", "locked"}`, and
/// for a checklist its `items`. [extra] keeps any other key the database puts on a field (a rule of Arka's),
/// so saving never drops it.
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
    this.items,
    this.extra = const {},
  });

  factory ProofField.fromMap(Map<String, dynamic> m) {
    final options = m['options'];
    final min = m['min'];
    final key = m['key'];
    final label = m['label'];
    final type = m['type'] is String ? m['type'] as String : 'text';
    return ProofField(
      key: key is String ? key : '',
      label: label is String && label.trim().isNotEmpty ? label : (key is String ? key : ''),
      type: type,
      isRequired: m['required'] != false,
      min: min is num ? min.toInt() : null,
      unit: m['unit'] is String ? m['unit'] as String : null,
      options: options is List ? [for (final o in options) if (o != null) o.toString()] : null,
      pattern: m['pattern'] is String ? m['pattern'] as String : null,
      locked: m['locked'] == true,
      items: type == 'checklist' || m['items'] is List ? checklistFrom(m['items']) : null,
      extra: {for (final e in m.entries) if (!_known.contains(e.key)) e.key: e.value},
    );
  }

  static const Set<String> _known = {'key', 'label', 'type', 'required', 'min', 'unit', 'options', 'pattern', 'locked', 'items'};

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

  /// A checklist's items, in order (null for the other kinds).
  final List<ChecklistItem>? items;
  final Map<String, dynamic> extra;

  /// As the database keeps it. Empty words become null. `items` goes only with a checklist.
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
        if (type == 'checklist' || items != null) 'items': [for (final i in items ?? const <ChecklistItem>[]) i.toJson()],
      };

  ProofField copyWith({String? label, bool? isRequired, int? min, String? unit, List<String>? options, String? pattern, List<ChecklistItem>? items}) =>
      ProofField(
        key: key,
        label: label ?? this.label,
        type: type,
        isRequired: isRequired ?? this.isRequired,
        min: min ?? this.min,
        unit: unit ?? this.unit,
        options: options ?? this.options,
        pattern: pattern ?? this.pattern,
        locked: locked,
        items: items ?? this.items,
        extra: extra,
      );

  /// The same field as another kind: what only the old kind uses is dropped, the new kind starts plain
  /// (one photo, no unit, any text, no options or items yet).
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
        items: newType == 'checklist' ? (type == 'checklist' ? items : const []) : null,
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
String proofKeyFor(String label, Iterable<String> taken) => _keyFor(label, taken, 'field');

/// The key of a new checklist item, the same way ("Feasibility letter" is feasibility_letter).
String checklistKeyFor(String label, Iterable<String> taken) => _keyFor(label, taken, 'item');

String _keyFor(String label, Iterable<String> taken, String fallback) {
  var base = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (base.length > 40) base = base.substring(0, 40).replaceAll(RegExp(r'_+$'), '');
  // a key starts with a letter ([a-z][a-z0-9_]*)
  if (base.isNotEmpty && !RegExp('^[a-z]').hasMatch(base)) base = '${fallback}_$base';
  if (base.isEmpty) base = fallback;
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
    'checklist' => (f.items ?? const <ChecklistItem>[]).isEmpty ? 'Checklist, no items yet' : 'Checklist of ${itemsWords(f.items!.length)}',
    _ => proofTypeWords(f.type),
  };
  final need = f.type == 'checklist' ? (f.isRequired ? 'every item ticked' : 'optional') : (f.isRequired ? 'required' : 'optional');
  return '$what · $need';
}

/// An item's line in the checklist editor: "Kept in Arka as the Aadhaar front", or that it is ticked by hand.
String checklistItemLine(ChecklistItem item) =>
    item.documentKind == null ? 'Ticked by hand' : 'In Arka as ${documentKindWords(item.documentKind!).toLowerCase()}: shows when the job has it';

/// What is wrong with a checklist's items, or null.
String? checklistProblem(List<ChecklistItem> items) {
  if (items.isEmpty) return 'Add at least one item to tick.';
  if (items.length > maxChecklistItems) return 'Keep it to $maxChecklistItems items or fewer.';
  final seen = <String>{};
  final keys = <String>{};
  for (final i in items) {
    final label = i.label.trim();
    if (label.isEmpty) return 'Give each item its words.';
    if (label.length > 80) return 'Keep each item under 80 letters.';
    if (!seen.add(label.toLowerCase())) return 'Two items are called $label. Give each its own words.';
    if (!keys.add(i.key)) return 'Two items share a key. Take one off and add it again.';
    if (i.documentKind != null && !checklistDocumentKinds.contains(i.documentKind)) return 'Pick a document Arka knows for $label, or none.';
  }
  return null;
}

/// What is wrong with one checklist item as typed, or null. [otherLabels] are the other items' words, lower case.
String? checklistItemProblem(String label, {List<String> otherLabels = const []}) {
  final l = label.trim();
  if (l.isEmpty) return 'Say what to tick, such as the JCR.';
  if (l.length > 80) return 'Keep it under 80 letters.';
  if (otherLabels.contains(l.toLowerCase())) return 'Another item is called $l. Give this one its own words.';
  return null;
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
    case 'checklist':
      final problem = checklistProblem(field.items ?? const []);
      if (problem != null) return problem;
  }
  if (before != null && before.locked) {
    final name = before.label.trim();
    if (field.type != before.type) return 'Arka\'s rules need $name as ${proofTypeWords(before.type).toLowerCase()}.';
    if (before.isRequired && !field.isRequired) return 'Arka\'s rules need $name: it stays required.';
    if (before.type == 'photo' && (field.min ?? 1) < (before.min ?? 1)) return 'Arka\'s rules need at least ${before.min} photos for $name.';
    if ((field.pattern ?? '').trim() != (before.pattern ?? '').trim()) return 'Arka\'s rules need the check on $name as it is.';
    if (jsonEncode(field.options) != jsonEncode(before.options)) return 'Arka\'s rules need the options of $name as they are.';
    if ((field.unit ?? '').trim() != (before.unit ?? '').trim()) return 'Arka\'s rules need the unit of $name as it is.';
    if (before.type == 'checklist' && !_sameItems(field.items, before.items)) return 'Arka\'s rules need the items of $name as they are.';
  }
  return null;
}

/// Two checklists with the same items: the same keys, in the same order, standing for the same documents.
bool _sameItems(List<ChecklistItem>? a, List<ChecklistItem>? b) {
  final x = a ?? const <ChecklistItem>[];
  final y = b ?? const <ChecklistItem>[];
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    if (x[i].key != y[i].key || x[i].documentKind != y[i].documentKind) return false;
  }
  return true;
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
