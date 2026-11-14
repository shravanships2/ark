import 'package:intl/intl.dart';

/// India time for every date and time on the job screens. The database sends UTC; the office works in
/// Asia/Kolkata, which has no summer time, so the fixed offset is exact on any phone or PC.
class Ist {
  static const offset = Duration(hours: 5, minutes: 30);

  /// The wall clock in India at [moment], held in a UTC DateTime so nothing converts it again.
  static DateTime of(DateTime moment) => moment.toUtc().add(offset);

  static DateTime now() => of(DateTime.now());

  /// The office date in India today, at midnight.
  static DateTime today() => dateOf(now());

  /// The date part of an India wall-clock time (or of a date already at midnight).
  static DateTime dateOf(DateTime wall) => DateTime.utc(wall.year, wall.month, wall.day);

  /// The office date in India of [moment].
  static DateTime dayOf(DateTime moment) => dateOf(of(moment));

  /// The moment of a wall-clock time in India: [day] gives the date, [hour] and [minute] the time.
  static DateTime moment(DateTime day, int hour, int minute) =>
      DateTime.utc(day.year, day.month, day.day, hour, minute).subtract(offset);

  /// Whole days from [from] to [to], both office dates.
  static int daysBetween(DateTime from, DateTime to) => dateOf(to).difference(dateOf(from)).inDays;

  /// yyyy-mm-dd, as the database takes a date.
  static String dateParam(DateTime day) => DateFormat('yyyy-MM-dd').format(dateOf(day));
}

final _whole = NumberFormat('#,##,##0', 'en_IN');
final _paise = NumberFormat('#,##,##0.00', 'en_IN');

/// Rupees as the spec writes them, with Indian grouping: ₹1,20,000. Paise show only when there are any.
String inr(num? value) {
  if (value == null) return '';
  final v = value.toDouble();
  return '₹${v == v.roundToDouble() ? _whole.format(v) : _paise.format(v)}';
}

/// A number without trailing zeros: 3, 3.5, 3.24.
String plainNumber(num? value) {
  if (value == null) return '';
  final v = value.toDouble();
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// System size: 3 kW.
String kw(num? value) => value == null ? 'Size not set' : '${plainNumber(value)} kW';

/// A day in words: Today, Tomorrow, Yesterday, Mon 2 Nov, or 2 Nov 2025 in another year.
/// [date] is an office date (midnight) or an India wall-clock time. [now] pins the clock (a screenshot).
String dayWords(DateTime? date, {bool relative = true, DateTime? now}) {
  if (date == null) return '';
  final day = Ist.dateOf(date);
  final today = now == null ? Ist.today() : Ist.dayOf(now);
  final diff = day.difference(today).inDays;
  if (relative) {
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
  }
  return DateFormat(day.year == today.year ? 'EEE d MMM' : 'd MMM y').format(day);
}

/// A date without the weekday: 2 Oct, or 2 Oct 2025 in another year.
String shortDate(DateTime? date, {DateTime? now}) {
  if (date == null) return '';
  final day = Ist.dateOf(date);
  final today = now == null ? Ist.today() : Ist.dayOf(now);
  return DateFormat(day.year == today.year ? 'd MMM' : 'd MMM y').format(day);
}

/// A date with its year and no weekday, as a cheque carries it: 30 Oct 2026.
String fullDate(DateTime? date) => date == null ? '' : DateFormat('d MMM y').format(Ist.dateOf(date));

/// The office date of a moment without the weekday: 22 Oct.
String momentShort(DateTime? moment, {DateTime? now}) => moment == null ? '' : shortDate(Ist.of(moment), now: now);

/// The time of a moment in India: 11:30 am.
String clockWords(DateTime moment) => DateFormat('h:mm a').format(Ist.of(moment)).toLowerCase();

/// A moment in India in words: Today, 11:30 am, or Mon 2 Nov, 6:00 pm.
String momentWords(DateTime? moment, {DateTime? now}) {
  if (moment == null) return '';
  return '${dayWords(Ist.of(moment), now: now)}, ${clockWords(moment)}';
}

/// "Mon 6 pm", "Mon 2 Nov, 11 am": the short form the Jobs list uses for a collection.
String momentBrief(DateTime moment, {DateTime? now}) {
  final wall = Ist.of(moment);
  final today = now == null ? Ist.today() : Ist.dayOf(now);
  final diff = Ist.dateOf(wall).difference(today).inDays;
  final minutes = wall.minute == 0 ? DateFormat('h a').format(wall) : DateFormat('h:mm a').format(wall);
  final time = minutes.toLowerCase();
  if (diff == 0) return 'today $time';
  if (diff == 1) return 'tomorrow $time';
  if (diff > 1 && diff < 7) return '${DateFormat('EEE').format(wall)} $time';
  return '${DateFormat('EEE d MMM').format(wall)}, $time';
}

/// The office date of a moment in words: Today, Mon 2 Nov.
String momentDay(DateTime? moment, {DateTime? now}) => moment == null ? '' : dayWords(Ist.of(moment), now: now);

/// The words for a stored value, from a list of words; unknown values read as plain words.
String wordFor(Map<String, String> words, String? key) {
  if (key == null || key.isEmpty) return '';
  final known = words[key];
  if (known != null) return known;
  final plain = key.replaceAll('_', ' ');
  return plain[0].toUpperCase() + plain.substring(1);
}

/// "1 day", "3 days".
String dayCount(int n) => n == 1 ? '1 day' : '$n days';

/// A label inside a sentence: "Receipt photo" reads "receipt photo"; "DCR certificate number" keeps
/// its capitals.
String lowerFirst(String words) {
  if (words.length < 2) return words.toLowerCase();
  final second = words[1];
  final isWord = second == second.toLowerCase() && second != second.toUpperCase();
  return isWord ? '${words[0].toLowerCase()}${words.substring(1)}' : words;
}

/// "a", "a and b", "a, b and c".
String joinAnd(List<String> parts) {
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first;
  return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
}

// ------------------------------------------------------------------ amounts in words, the Indian way

const _ones = [
  '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen',
  'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

String _below100(int n) => n < 20 ? _ones[n] : [_tens[n ~/ 10], if (n % 10 > 0) _ones[n % 10]].join(' ');

String _below1000(int n) => [if (n >= 100) '${_ones[n ~/ 100]} Hundred', if (n % 100 > 0) _below100(n % 100)].join(' ');

/// A whole number in Indian words, with lakh and crore: 1,20,500 is "One Lakh Twenty Thousand Five
/// Hundred"; 1,50,00,000 is "One Crore Fifty Lakh".
String indianWords(int n) {
  if (n < 0) return 'Minus ${indianWords(-n)}';
  if (n == 0) return 'Zero';
  final crore = n ~/ 10000000;
  final lakh = (n ~/ 100000) % 100;
  final thousand = (n ~/ 1000) % 100;
  final rest = n % 1000;
  return [
    if (crore > 0) '${indianWords(crore)} Crore',
    if (lakh > 0) '${_below100(lakh)} Lakh',
    if (thousand > 0) '${_below100(thousand)} Thousand',
    if (rest > 0) _below1000(rest),
  ].join(' ');
}

/// An amount as a receipt writes it: "Rupees Fifty Four Thousand Five Hundred only"; paise after
/// "and" ("Rupees Twelve and Fifty Paise only").
String rupeesInWords(num amount) {
  final paiseTotal = (amount.abs() * 100).round();
  final rupees = paiseTotal ~/ 100;
  final paise = paiseTotal % 100;
  final words = 'Rupees ${indianWords(rupees)}';
  return paise == 0 ? '$words only' : '$words and ${_below100(paise)} Paise only';
}

/// The first word of a name: Kavita.
String firstName(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return words.isEmpty ? name : words.first;
}

/// "Kavita's", "Shiv Shakti Flour Mill's": a short possessive of the customer's name (the first
/// name for a person, the whole name for a business of three words or more).
String possessive(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final base = words.length >= 3 ? name.trim() : (words.isEmpty ? name : words.first);
  return base.endsWith('s') ? "$base'" : "$base's";
}

/// "Torrent" or "DVVNL" from the DISCOM's full name; "the DISCOM" when none is set.
String discomShort(String? discom) {
  if (discom == null || discom.isEmpty) return 'the DISCOM';
  if (discom.toLowerCase().startsWith('torrent')) return 'Torrent';
  return discom;
}

/// "STG-2026-045" from the stored STG_2026_045.
String jobNoWords(String jobNo) => jobNo.replaceAll('_', '-');

const kindWords = {'do': 'Do', 'check': 'Check', 'ask': 'Ask'};

const payWayWords = {'own_funds': 'own funds', 'bank_loan': 'loan'};

const systemTypeWords = {'on_grid': 'on-grid', 'hybrid': 'hybrid', 'off_grid': 'off-grid'};

/// People on the job: who did what (Module 2, "People on every job").
const personRoleWords = {
  'telecaller': 'Telecaller',
  'sales_executive': 'Sales executive',
  'surveyor': 'Surveyed the site',
  'documents': 'Collected the documents',
  'installation_lead': 'Installation lead',
  'installer': 'Installer',
  'checker': 'Checked the installation',
  'approver': 'Approved the installation',
  'discom': 'DISCOM work',
  'bank': 'Bank work',
  'closer': 'Closed the job',
};

/// The short word after a name on the People card: "Aryan · sales, loan work".
const personRoleShort = {
  'telecaller': 'first call',
  'sales_executive': 'sales',
  'surveyor': 'survey',
  'documents': 'documents',
  'installation_lead': 'installation',
  'installer': 'installation',
  'checker': 'check',
  'approver': 'approval',
  'discom': 'DISCOM',
  'bank': 'loan work',
  'closer': 'closing',
};

/// The role names as Roles and Settings writes them, by role key.
const roleNames = {
  'owner': 'owner',
  'manager': 'manager',
  'telecaller': 'telecaller',
  'sales_exec': 'sales executive',
  'doc_coordinator': 'document coordinator',
  'inventory': 'inventory manager',
  'installation_lead': 'installation lead',
  'installer': 'installer',
  'bank_coordinator': 'bank coordinator',
};

const documentStatusWords = {'missing': 'Missing', 'received': 'Received', 'verified': 'Verified', 'rejected': 'Rejected'};

/// Every document kind the checklist takes, in the order the booking scan uses.
const documentKinds = [
  'aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page', 'photo', 'ownership_proof',
  'loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken', 'sanction_letter', 'loan_agreement',
  'quotation', 'feasibility_report', 'agreement', 'wcr', 'satisfaction_letter', 'dcr_certificate', 'handover_sheet',
  // Build 15: the DVVNL file and the bank file
  'digital_approval_letter', 'feasibility_approval', 'e_token', 'acknowledgement_letter', 'empanelment_letter',
  'pre_photo', 'post_photo', 'jcr', 'margin_receipt',
];

/// The same labels the database gives a document it adds (private.doc_label).
const documentKindWords = {
  'aadhaar_front': 'Aadhaar front',
  'aadhaar_back': 'Aadhaar back',
  'pan': 'PAN',
  'bill': 'Electricity bill',
  'passbook': 'Passbook or cancelled cheque',
  'bank_stamp_page': 'Bank stamp page',
  'photo': 'Photo',
  'ownership_proof': 'Ownership proof or NOC',
  'loan_papers': 'Loan papers',
  'income_proof': 'Income proof',
  'co_borrower_kyc': 'Co-borrower KYC',
  'jan_samarth_etoken': 'Jan Samarth e-token',
  'sanction_letter': 'Sanction letter',
  'loan_agreement': 'Loan agreement',
  'quotation': 'Quotation',
  'feasibility_report': 'Feasibility report',
  'agreement': 'Agreement',
  'wcr': 'WCR',
  'satisfaction_letter': 'Satisfaction letter',
  'dcr_certificate': 'DCR certificate',
  'handover_sheet': 'Handover sheet',
  'digital_approval_letter': 'Digital approval letter',
  'feasibility_approval': 'Approval of feasibility',
  'e_token': 'E-token',
  'acknowledgement_letter': 'Acknowledgement letter',
  'empanelment_letter': 'Empanelment letter',
  'pre_photo': 'Pre-photo',
  'post_photo': 'Post photo',
  'jcr': 'JCR',
  'margin_receipt': 'Receipt of the margin money',
};

/// The Bank folder kinds (private.doc_folder).
const bankFolderKinds = {
  'loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken', 'sanction_letter', 'loan_agreement', 'wcr',
  'satisfaction_letter',
};

const modeWords = {'cash': 'Cash', 'cheque': 'Cheque', 'demand_draft': 'Demand draft', 'upi': 'UPI', 'bank_transfer': 'Bank transfer'};

/// "in cash", "by cheque", "by demand draft", "by UPI", "by bank transfer".
String modeIn(String mode) => mode == 'cash' ? 'in cash' : 'by ${mode == 'upi' ? 'UPI' : wordFor(modeWords, mode).toLowerCase()}';

/// What a receipt is for (collections.kind).
const receiptKindWords = {
  'booking': 'Booking amount',
  'advance': 'Advance',
  'margin': 'Margin money',
  'loan_disbursement': 'Loan disbursement',
  'milestone': 'Milestone payment',
  'variation': 'Variation',
  'refund': 'Refund',
};

/// The types a person picks when recording a receipt, in this order.
const receiptKinds = ['booking', 'advance', 'margin', 'loan_disbursement', 'milestone', 'variation'];

/// Who paid (collections.payer).
const payerWords = {'customer': 'Customer', 'bank': 'Bank', 'other': 'Someone else'};

const ticketKindWords = {
  'complaint': 'Complaint',
  'amc_visit': 'AMC visit',
  'portal_complaint': 'Portal complaint',
  'inspection_defect': 'Inspection defect',
  'first_bill_check': 'First bill check',
};

const ticketCategoryWords = {
  'no_generation': 'No generation',
  'low_generation': 'Low generation',
  'inverter_error': 'Inverter error',
  'bill_not_reduced': 'Bill not reduced',
  'panel_damage': 'Panel damage',
  'leakage': 'Leakage',
  'loose_wire': 'Loose wire or sparking',
  'app_offline': 'App offline',
  'meter': 'Meter',
  'structure': 'Structure',
  'other': 'Other',
};

const ticketSourceWords = {
  'call': 'Call',
  'whatsapp': 'WhatsApp',
  'page': 'Customer page',
  'portal': 'Portal',
  'inspection': 'Inspection',
  'schedule': 'Schedule',
  'staff': 'Staff',
};

/// Why a booked customer cancels (the spec's list); the last choice lets staff type it in.
const cancelReasons = [
  'Price or a better offer',
  'Loan rejected',
  'Family decided against',
  'DISCOM or portal problem',
  'Name or property problem',
  'Roof problem found late',
  'Moved or sold the house',
  'Unhappy with our delay',
];

/// A portal-ready file name (letters, numbers and underscores), with the job number in front:
/// jobs/STG_2026_045/STG_2026_045_Aadhaar_front.pdf
String fileFor(String jobNo, String what, {String ext = 'jpg'}) {
  final clean = what.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return 'jobs/$jobNo/${jobNo}_$clean.$ext';
}
