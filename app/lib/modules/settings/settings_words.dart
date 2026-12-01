import 'package:flutter/widgets.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'proof_rules.dart';
import 'settings_models.dart';

/// The icon and tile colour of a role, so each one is easy to spot in a list. The keys stay as the rules
/// know them: `owner` is shown as CEO, `manager` as Operations manager (Build 15).
(IconData, ArkaTileColor) roleLook(String key) => switch (key) {
      'owner' => (ArkaIcons.badgeCheck, ArkaTileColor.green),
      'founder' => (LucideIcons.star, ArkaTileColor.gray),
      'manager' => (ArkaIcons.team, ArkaTileColor.blue),
      'telecaller' => (ArkaIcons.call, ArkaTileColor.teal),
      'sales_exec' => (ArkaIcons.visits, ArkaTileColor.orange),
      'doc_coordinator' => (ArkaIcons.document, ArkaTileColor.purple),
      'inventory' => (ArkaIcons.truck, ArkaTileColor.yellow),
      'installation_lead' || 'installer' => (ArkaIcons.build, ArkaTileColor.indigo),
      'bank_coordinator' => (ArkaIcons.bank, ArkaTileColor.pink),
      _ => (ArkaIcons.person, ArkaTileColor.gray),
    };

/// "Aryan", "Aryan and Gaurav", "Anjali, Aryan and Gaurav".
String namesList(List<String> names) {
  if (names.isEmpty) return '';
  if (names.length == 1) return names.first;
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

/// The people in the team who hold a role (archived people are out of every list).
List<Person> holdersOf(Role role, List<Person> people) => [for (final p in people) if (p.roleIds.contains(role.id) && !p.archived) p];

/// Who holds it, in words, for a role's line in a list: "Aryan and Gaurav", "Nobody yet".
String holdersLine(Role role, List<Person> people) {
  final names = [for (final p in holdersOf(role, people)) p.name];
  return names.isEmpty ? 'Nobody yet' : namesList(names);
}

/// "7 ticks", "1 tick", "Nothing ticked".
String ticksWords(int n) => n == 0 ? 'Nothing ticked' : (n == 1 ? '1 tick' : '$n ticks');

/// What a role adds, in the editor's words: "Their own leads, Quotes, Collect payments".
String rightsSummary(Role role, List<RightInfo> catalogue) {
  if (role.rights.isEmpty) return 'Only what they have a step or a task on';
  final labels = [for (final r in catalogue) if (role.rights.contains(r.key)) r.label];
  if (labels.length <= 4) return labels.join(', ');
  return '${labels.take(4).join(', ')} and ${labels.length - 4} more';
}

/// How long a step has, in words: "the same day", "1 day", "15 days".
String dueWords(RecipeStepInfo s) => s.dueDays <= 0 ? 'the same day' : (s.dueDays == 1 ? '1 day' : '${s.dueDays} days');

/// Which jobs a step is on, when not all of them.
String? appliesWords(String appliesTo) => switch (appliesTo) {
      'own_funds' => 'own funds jobs',
      'bank_loan' => 'loan jobs',
      'dvvnl' => 'DVVNL jobs',
      'torrent' => 'Torrent jobs',
      'no_survey' => 'jobs booked without a survey',
      _ => null,
    };

/// A right the CEO always keeps, in the words its row shows beside the lock.
const String ownerKeepsWords = 'The CEO always keeps this, so nobody is locked out';

/// What View everything means on a role that has it with nothing else to change: read only.
const String viewAllWords = 'Sees every screen and record, with no button that changes anything';

/// The rest of the View everything note on a role: what the role's other ticks still let it change.
String viewAllMore(Set<String> rights) {
  final changes = rights.where((r) => r != 'view.all' && r != 'attendance.view_all').length;
  if (changes == 0) return '$viewAllWords.';
  return 'It sees every screen and record. Its other ticks are what it may change${rights.contains('attendance.approve') ? ', such as approving attendance' : ''}.';
}

/// Whether a person with [rights] only reads in the team pages: they see everything (View everything) but may
/// not change people and roles.
bool readsOnly(Set<String> rights, {String need = 'people.manage'}) => !rights.contains(need) && rights.contains('view.all');

/// Whether [rights] may open the roles, the people and Settings at all: to change them, or to read them with
/// View everything.
bool seesTeamPages(Set<String> rights) => rights.contains('people.manage') || rights.contains('settings.edit') || rights.contains('view.all');

/// What a step takes, in words: "2 days · loan jobs · optional · Proof: Receipt photo and 3 more".
String stepFacts(RecipeStepInfo s) => [
      dueWords(s),
      if (appliesWords(s.appliesTo) != null) appliesWords(s.appliesTo)!,
      if (s.optional) 'optional',
      if (proofSummary(s.proof) != null) proofSummary(s.proof)!,
    ].join(' · ');

/// A step's line on the role page: "Registration · 2 days · loan jobs · optional".
String stepLine(RecipeStepInfo s) => '${s.stageName} · ${stepFacts(s)}';

/// A step's kind in words, with what it means.
String kindWords(String kind) => switch (kind) {
      'check' => 'Check',
      'ask' => 'Ask',
      _ => 'Do',
    };

String kindHelp(String kind) => switch (kind) {
      'check' => 'Check: we wait for someone outside (Torrent, DVVNL, the bank) and look again after the days.',
      'ask' => 'Ask: we wait for the customer.',
      _ => 'Do: someone in the team does it.',
    };

/// Who does a step: the named person, or the role ("The job's sales executive" for sales_exec).
String whoDoes(RecipeStepInfo s, List<Role> roles, List<Person> people) {
  if (s.staffId != null) {
    for (final p in people) {
      if (p.id == s.staffId) return p.name;
    }
  }
  return roleWords(s.roleKey, roles);
}

/// A role by key, in the words of the step recipe.
String roleWords(String key, List<Role> roles) {
  if (key == 'sales_exec') return 'The job\'s sales executive';
  for (final r in roles) {
    if (r.key == key) return r.name;
  }
  return key.replaceAll('_', ' ');
}

/// DO, CHECK or ASK for a step's kind.
ArkaTaskKind kindOf(String kind) => switch (kind) {
      'check' => ArkaTaskKind.check,
      'ask' => ArkaTaskKind.ask,
      _ => ArkaTaskKind.doIt,
    };

/// The days a step can be given, with its own days among them.
List<int> dayChoices(int current) {
  final days = {0, 1, 2, 3, 5, 7, 15, 30, 45, 60, 90, current}.toList()..sort();
  return days;
}

/// The steps a role does on jobs (the ones given to a named person instead are not the role's).
List<RecipeStepInfo> stepsOf(Role role, List<RecipeStepInfo> recipe) =>
    [for (final s in recipe) if (s.roleKey == role.key && s.staffId == null) s];

/// Why a role cannot be removed, or null when it can.
String? whyKept(Role role, List<Person> holders, List<RecipeStepInfo> steps) {
  if (role.isSystem) return 'Arka\'s rules need this role, so it stays. You can rename it.';
  if (holders.isNotEmpty) return 'To remove it, take it off ${namesList([for (final p in holders) p.name])} first.';
  if (steps.isNotEmpty) {
    return 'It does ${steps.length == 1 ? 'a step' : '${steps.length} steps'} on jobs. Give ${steps.length == 1 ? 'it' : 'them'} to another role first.';
  }
  return null;
}

/// The login of a person in a word, as a tag (Archived for someone out of the team).
class LoginTag extends StatelessWidget {
  const LoginTag({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    if (person.archived) return const ArkaTag('Archived', status: ArkaStatus.wait, small: true);
    if (!person.active) return const ArkaTag('Turned off', status: ArkaStatus.late, small: true);
    if (person.hasLogin) return const ArkaTag('Can log in', status: ArkaStatus.ok, small: true);
    return const ArkaTag('No login', status: ArkaStatus.wait, small: true);
  }
}

/// "2 Nov" for a day this year, "2 Nov 2025" for another year.
String shortDate(DateTime d, {DateTime? now}) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final thisYear = (now ?? DateTime.now()).year == d.year;
  return '${d.day} ${months[d.month - 1]}${thisYear ? '' : ' ${d.year}'}';
}

// ----- sales settings: the words of every number, and what each sheet offers

/// "1, 3 and 7".
String listWords(List<int> numbers) => namesList([for (final n in numbers) '$n']);

/// "30 minutes", "1 hour", "2 hours", "1 h 30 min".
String minutesWords(int minutes) {
  if (minutes < 60) return minutes == 1 ? '1 minute' : '$minutes minutes';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (m == 0) return h == 1 ? '1 hour' : '$h hours';
  return '$h h $m min';
}

/// "9:00 pm" for "21:00".
String clockWords(String hhmm) {
  final parts = hhmm.split(':');
  final h = int.tryParse(parts.first) ?? 0;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

/// Minutes counted in office hours only (Needs attention, note 27), in words: a whole number of working days
/// when it is one ("1 working day" for 540 with the office open 10 am to 7 pm), else the office hours or
/// minutes ("4 office hours", "30 office minutes"). [dayMinutes] is the length of the office day.
String officeMinutesWords(int minutes, {int dayMinutes = 540}) {
  if (dayMinutes > 0 && minutes >= dayMinutes && minutes % dayMinutes == 0) {
    final days = minutes ~/ dayMinutes;
    return days == 1 ? '1 working day' : '$days working days';
  }
  if (minutes < 60) return minutes == 1 ? '1 office minute' : '$minutes office minutes';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (m == 0) return h == 1 ? '1 office hour' : '$h office hours';
  return '$h h $m min of office time';
}

/// The limits in office time a sheet offers: an hour, two, four, then one to three working days.
List<int> officeMinuteChoices(int dayMinutes) => {60, 120, 240, dayMinutes, 2 * dayMinutes, 3 * dayMinutes}.toList()..sort();

/// Rupees with Indian grouping: 2500 is "₹2,500", 150000 is "₹1,50,000".
String _rupees(int n) {
  final whole = n.abs().toString();
  if (whole.length <= 3) return '${n < 0 ? '-' : ''}₹$whole';
  final head = whole.substring(0, whole.length - 3);
  final parts = <String>[];
  for (var i = head.length; i > 0; i -= 2) {
    parts.insert(0, head.substring(i - 2 < 0 ? 0 : i - 2, i));
  }
  return '${n < 0 ? '-' : ''}₹${parts.join(',')},${whole.substring(whole.length - 3)}';
}

/// A number with its unit: "20 seconds", "1 day", "3 tries", "1 try".
String unitWords(int n, String unit) {
  if (unit == 'minutes') return minutesWords(n);
  if (unit == 'rupees') return _rupees(n);
  if (unit == 'office_minutes') return officeMinutesWords(n);
  if (unit.isEmpty) return '$n';
  const one = {'seconds': 'second', 'hours': 'hour', 'days': 'day', 'tries': 'try', 'rounds': 'round', 'photos': 'photo'};
  return n == 1 ? '1 ${one[unit] ?? unit}' : '$n $unit';
}

/// How a part of a setting is chosen: one number, a set of numbers (days, hours) or a clock time.
enum SettingPartKind { one, many, clock }

/// One value a settings sheet changes: where it sits in `settings.crm`, its label and its choices.
class SettingPart {
  const SettingPart(this.path, this.label, this.kind, this.choices, {this.unit = ''});

  final List<String> path;
  final String label;
  final SettingPartKind kind;

  /// Numbers for one and many, "21:00" for a clock. The value saved now is always offered too.
  final List<Object> choices;

  /// seconds, minutes, hours, days, tries, rounds.
  final String unit;
}

/// One line of a settings page (the sales settings, the office hours): what it is, what its sheet changes,
/// the line under it, and [check], what is wrong with the edits before they are saved (null when nothing).
class SettingItem {
  const SettingItem({required this.title, required this.help, required this.parts, required this.summary, this.check, this.caption});

  final String title;
  final String help;
  final List<SettingPart> parts;
  final String Function(SettingValues s) summary;
  final String? Function(SettingValues s, Map<List<String>, Object?> edits)? check;

  /// The line under the chips of a set (days, hours): how to pick them.
  final String? caption;
}

/// A group of the sales settings page.
class SettingGroup {
  const SettingGroup(this.title, this.items, {this.caption});

  final String title;
  final List<SettingItem> items;
  final String? caption;
}

const _talk = ['calls', 'min_talk_seconds'];
const _redial = ['calls', 'redial_minutes'];
const _tries = ['limits', 'attempts_per_day'];
const _gap = ['limits', 'min_gap_minutes'];
const _quietFrom = ['limits', 'whatsapp_quiet_from'];
const _quietTo = ['limits', 'whatsapp_quiet_to'];
const _newRetry = ['cadences', 'speed_to_lead', 'retry_hours'];
const _newDays = ['cadences', 'speed_to_lead', 'days'];
const _newNurture = ['cadences', 'speed_to_lead', 'nurture_days'];
const _newRounds = ['cadences', 'speed_to_lead', 'rounds'];
const _qualDays = ['cadences', 'qualification', 'days'];
const _visitBefore = ['cadences', 'visit_confirmation', 'minutes_before'];
const _visitRetry = ['cadences', 'visit_confirmation', 'retry_minutes'];
const _quoteDays = ['cadences', 'proposal', 'days'];
const _nurtureBefore = ['cadences', 'nurture', 'whatsapp_days_before'];
const _firstCall = ['sla', 'first_call_minutes'];
const _overdue = ['sla', 'attempt_overdue_minutes'];
const _outcome = ['sla', 'outcome_missing_minutes'];
const _quoteLate = ['sla', 'quote_late_minutes'];
const _checkLate = ['sla', 'check_late_minutes'];
const _valid = ['quote_valid_days'];
const _rBill = ['rating', 'bill_min'];
const _rHotDays = ['rating', 'hot_decides_within_days'];
const _rHotTalk = ['rating', 'hot_talk_within_days'];
const _rColdDays = ['rating', 'cold_decides_after_days'];
const _rColdTries = ['rating', 'cold_no_answer_tries'];
const _rColdQuiet = ['rating', 'cold_quiet_days'];
const _rHotQuiet = ['rating', 'hot_quiet_minutes'];
const _fuWindow = ['follow_ups', 'customer_window_hours'];
const _fuMax = ['follow_ups', 'customer_max_days'];
const _fuBack = ['follow_ups', 'typed_back_hours'];
const _fuTalk = ['follow_ups', 'conversation_days'];
const _fuRescue = ['follow_ups', 'rescue_after_days'];
const _fuSpot = ['follow_ups', 'spot_checks_per_week'];
const _fuBooking = ['follow_ups', 'collect_booking_days'];
const _fuAsks = ['follow_ups', 'customer_asks_risk'];
const _rHotQuote = ['rating', 'hot_quote_days'];
const _rColdQuote = ['rating', 'cold_quote_days'];
const _farKm = ['location', 'far_km'];
const _vfDue = ['visit_feedback', 'due_before'];
const _vfNext = ['visit_feedback', 'next_day_by'];
const _vfTries = ['visit_feedback', 'tries'];
const _vfDays = ['visit_feedback', 'try_days'];
const _vfConcern = ['visit_feedback', 'concern_days'];
const _coverDay = ['cover', 'per_day'];
const _coverAsked = ['cover', 'asked_open'];

/// The sales settings page, in its groups (Settings, Sales settings). The default telecaller and the WhatsApp
/// messages have sheets of their own.
final List<SettingGroup> salesGroups = [
  SettingGroup('Calls', [
    SettingItem(
      title: 'Talk line',
      help: 'A call counts as connected from this much talk. A shorter call is a try, folded into one line a day.',
      parts: const [SettingPart(_talk, 'Connected from', SettingPartKind.one, [10, 15, 20, 30, 45, 60], unit: 'seconds')],
      summary: (s) => 'Connected from ${s.number(_talk)} seconds of talk',
    ),
    SettingItem(
      title: 'Redial',
      help: 'Calling the same number again within this time is one conversation, with one outcome.',
      parts: const [SettingPart(_redial, 'One conversation within', SettingPartKind.one, [5, 10, 15, 20, 30], unit: 'minutes')],
      summary: (s) => 'Called again within ${minutesWords(s.number(_redial))} is one conversation',
    ),
    SettingItem(
      title: 'Tries a day',
      help: 'The most tries to one lead in a day, and the least time between two of them.',
      parts: const [
        SettingPart(_tries, 'At most', SettingPartKind.one, [1, 2, 3, 4, 5, 6], unit: 'tries'),
        SettingPart(_gap, 'At least this far apart', SettingPartKind.one, [15, 30, 45, 60, 90, 120], unit: 'minutes'),
      ],
      summary: (s) => 'At most ${unitWords(s.number(_tries), 'tries')}, ${minutesWords(s.number(_gap))} apart',
    ),
    SettingItem(
      title: 'WhatsApp quiet hours',
      help: 'No WhatsApp goes to a customer in these hours; it waits for the morning.',
      parts: const [
        SettingPart(_quietFrom, 'Quiet from', SettingPartKind.clock, ['20:00', '20:30', '21:00', '21:30', '22:00']),
        SettingPart(_quietTo, 'Until', SettingPartKind.clock, ['07:00', '07:30', '08:00', '08:30', '09:00']),
      ],
      summary: (s) => 'None from ${clockWords(s.clock(_quietFrom))} to ${clockWords(s.clock(_quietTo))}',
    ),
  ]),
  SettingGroup('Follow-ups', caption: 'Each follow-up is a task at the time proposed, in office hours, within the tries a day.', [
    SettingItem(
      title: 'New lead',
      help: 'Speed to lead: tries until the customer is reached. After the last round the lead is Lost: not reachable.',
      parts: const [
        SettingPart(_newRetry, 'No answer: again after', SettingPartKind.many, [1, 2, 3, 4, 6], unit: 'hours'),
        SettingPart(_newDays, 'Then on day', SettingPartKind.many, [1, 2, 3, 5, 7, 10, 14]),
        SettingPart(_newNurture, 'Then Nurture for', SettingPartKind.one, [15, 30, 45, 60, 90], unit: 'days'),
        SettingPart(_newRounds, 'Rounds before Lost: not reachable', SettingPartKind.one, [1, 2, 3], unit: 'rounds'),
      ],
      summary: (s) => 'Again after ${listWords(s.numbers(_newRetry))} hours, then day ${listWords(s.numbers(_newDays))}; '
          'Nurture for ${s.number(_newNurture)} days, ${unitWords(s.number(_newRounds), 'rounds')}',
    ),
    SettingItem(
      title: 'Contacted, no visit booked',
      help: 'Qualification: on the day the customer gave; with none, on these days.',
      parts: const [SettingPart(_qualDays, 'On day', SettingPartKind.many, [1, 2, 3, 5, 7, 10, 14])],
      summary: (s) => 'Day ${listWords(s.numbers(_qualDays))}',
    ),
    SettingItem(
      title: 'Visit confirmation',
      help: 'The executive calls before the visit, and once more when there is no answer.',
      parts: const [
        SettingPart(_visitBefore, 'Before the visit', SettingPartKind.one, [30, 45, 60, 90, 120], unit: 'minutes'),
        SettingPart(_visitRetry, 'No answer: again after', SettingPartKind.one, [5, 10, 15, 20, 30], unit: 'minutes'),
      ],
      summary: (s) => '${minutesWords(s.number(_visitBefore))} before, again after ${minutesWords(s.number(_visitRetry))}',
    ),
    // Build 16, finishing (solution section 2): the days go by the lead's rating
    SettingItem(
      title: 'After the quote',
      help: 'Proposal: the executive\'s follow-ups after a quote is sent, by the lead\'s rating. They end when the quote is no '
          'longer valid. A Cold lead goes to Nurture once its follow-ups are done; the others get a task to quote again.',
      parts: const [
        SettingPart(_rHotQuote, 'Hot: on day', SettingPartKind.many, [1, 2, 3, 4, 5, 7, 10]),
        SettingPart(_quoteDays, 'Warm: on day', SettingPartKind.many, [1, 2, 3, 5, 7, 10, 15, 21, 30]),
        SettingPart(_rColdQuote, 'Cold: on day', SettingPartKind.many, [2, 3, 5, 7, 10, 15, 21, 30]),
      ],
      summary: (s) => 'Hot day ${listWords(s.numbers(_rHotQuote))}; Warm day ${listWords(s.numbers(_quoteDays))}; '
          'Cold day ${listWords(s.numbers(_rColdQuote))}, then Nurture',
    ),
    SettingItem(
      title: 'Nurture',
      help: 'A WhatsApp before the date the customer gave, then a call on the day.',
      parts: const [SettingPart(_nurtureBefore, 'WhatsApp before the date', SettingPartKind.one, [1, 2, 3, 5, 7], unit: 'days')],
      summary: (s) => 'A WhatsApp ${unitWords(s.number(_nurtureBefore), 'days')} before, a call on the day',
    ),
  ]),
  SettingGroup('Response times', caption: 'Past these, the lead shows on Needs attention with its owner and how late it is.', [
    SettingItem(
      title: 'First call',
      help: 'A new lead not called within this time shows on Needs attention.',
      parts: const [SettingPart(_firstCall, 'Within', SettingPartKind.one, [5, 10, 15, 30, 45, 60], unit: 'minutes')],
      summary: (s) => 'Within ${minutesWords(s.number(_firstCall))}',
    ),
    SettingItem(
      title: 'A follow-up overdue',
      help: 'A follow-up not done this long after its time shows on Needs attention.',
      parts: const [SettingPart(_overdue, 'Late after', SettingPartKind.one, [30, 60, 90, 120, 180, 240], unit: 'minutes')],
      summary: (s) => 'Late after ${minutesWords(s.number(_overdue))}',
    ),
    SettingItem(
      title: 'Outcome missing',
      help: 'A call with no outcome this long after it ended shows on Needs attention.',
      parts: const [SettingPart(_outcome, 'After', SettingPartKind.one, [10, 15, 30, 45, 60], unit: 'minutes')],
      summary: (s) => 'After ${minutesWords(s.number(_outcome))}',
    ),
    SettingItem(
      title: 'A quote overdue',
      help: 'A quote not sent this long after its due time shows on Needs attention, with the name of whoever has it. '
          'Counted in office hours only: nights, Sundays and holidays do not count.',
      parts: const [SettingPart(_quoteLate, 'Late after', SettingPartKind.one, [], unit: 'office_minutes')],
      summary: (s) => 'Late after ${officeMinutesWords(s.number(_quoteLate), dayMinutes: s.officeDayMinutes)}',
    ),
    SettingItem(
      title: 'A Hot lead not touched',
      help: 'A lead rated Hot that nobody called, sent a WhatsApp or met for this long shows on Needs attention, in the '
          'name of whoever works it. Counted in office hours only.',
      parts: const [SettingPart(_rHotQuiet, 'After', SettingPartKind.one, [], unit: 'office_minutes')],
      summary: (s) => 'After ${officeMinutesWords(s.number(_rHotQuiet), dayMinutes: s.officeDayMinutes)} with no touch',
    ),
    SettingItem(
      title: 'A technical check overdue',
      help: 'A technical check not done this long after its time shows on Needs attention, in the name of the person '
          'doing it. The quote never waits for it. Counted in office hours only.',
      parts: const [SettingPart(_checkLate, 'Late after', SettingPartKind.one, [], unit: 'office_minutes')],
      summary: (s) => 'Late after ${officeMinutesWords(s.number(_checkLate), dayMinutes: s.officeDayMinutes)}',
    ),
  ]),
  // Build 16 (D1, solution section 2): the numbers the rating runs on
  SettingGroup('Lead rating', caption: 'Arka rates every lead Hot, Warm or Cold by itself, after each action and every night. Nobody types the rating.', [
    SettingItem(
      title: 'Fit',
      help: 'A lead fits when the house is their own and the monthly bill is at least this much.',
      parts: const [SettingPart(_rBill, 'Monthly bill at least', SettingPartKind.one, [1500, 2000, 2500, 3000, 4000, 5000], unit: 'rupees')],
      summary: (s) => 'Own house and a bill of ${unitWords(s.number(_rBill), 'rupees')} a month or more',
    ),
    SettingItem(
      title: 'Hot',
      help: 'The fit is confirmed, there was a talk within these days, and a buying sign: decides soon, asked for the visit or '
          'the quote, a visit is booked or done, or said ready to book.',
      parts: const [
        SettingPart(_rHotDays, 'Decides within', SettingPartKind.one, [7, 10, 15, 21, 30], unit: 'days'),
        SettingPart(_rHotTalk, 'A talk within', SettingPartKind.one, [3, 5, 7, 10, 14], unit: 'days'),
      ],
      summary: (s) => 'Decides within ${unitWords(s.number(_rHotDays), 'days')}, a talk in the last ${unitWords(s.number(_rHotTalk), 'days')}',
    ),
    SettingItem(
      title: 'Cold',
      help: 'Decides later than this or is only asking, no answer on this many tries in a row, or no talk for this long. '
          'Every other lead with a talk is Warm.',
      parts: const [
        SettingPart(_rColdDays, 'Decides after', SettingPartKind.one, [30, 45, 60, 90, 120], unit: 'days'),
        SettingPart(_rColdTries, 'No answer on', SettingPartKind.one, [2, 3, 4, 5, 6], unit: 'tries'),
        SettingPart(_rColdQuiet, 'No talk for', SettingPartKind.one, [14, 21, 30, 45, 60], unit: 'days'),
      ],
      summary: (s) => 'Decides after ${unitWords(s.number(_rColdDays), 'days')}, ${unitWords(s.number(_rColdTries), 'tries')} '
          'with no answer, or ${unitWords(s.number(_rColdQuiet), 'days')} with no talk',
    ),
  ]),
  // Build 18 (solution section 21): follow-ups that cannot be gamed
  SettingGroup('Follow-up rules', caption: 'A follow-up keeps the day it was due. Only the customer moves it far, and only Arka says not reachable.', [
    SettingItem(
      title: 'The customer asks for a day',
      help: 'A follow-up moves to the day the customer gave only after a talk with them (a Connected call, a visit or their WhatsApp) '
          'within these hours, and that far at most; later than that is Nurture. "My day is full" moves it once, to the next working day.',
      parts: const [
        SettingPart(_fuWindow, 'A talk within', SettingPartKind.one, [12, 24, 48], unit: 'hours'),
        SettingPart(_fuMax, 'At most', SettingPartKind.one, [15, 30, 45, 60], unit: 'days'),
      ],
      summary: (s) => 'After a talk in the last ${unitWords(s.number(_fuWindow), 'hours')}, up to ${unitWords(s.number(_fuMax), 'days')}',
    ),
    SettingItem(
      title: 'Not now',
      help: 'Nurture, and a close reason that quotes the customer (the price, another installer, the timing, interest or money), '
          'need a talk with the customer within these days.',
      parts: const [SettingPart(_fuTalk, 'A talk within', SettingPartKind.one, [3, 5, 7, 10, 14], unit: 'days')],
      summary: (s) => 'A talk in the last ${unitWords(s.number(_fuTalk), 'days')}',
    ),
    SettingItem(
      title: 'A line logged later',
      help: 'A call or a visit typed in later can be dated this far back at most. A typed No answer is kept as a note and moves no date: '
          'a try counts only when the call log shows it.',
      parts: const [SettingPart(_fuBack, 'Back at most', SettingPartKind.one, [6, 12, 24, 48], unit: 'hours')],
      summary: (s) => '${unitWords(s.number(_fuBack), 'hours')} back at most',
    ),
    SettingItem(
      title: 'The rescue call',
      help: 'A follow-up this many working days past its due day: its owner is told, and it becomes a cover call by itself '
          '(After the visit, Cover calls). The rest stay on Needs attention.',
      parts: const [SettingPart(_fuRescue, 'Late by', SettingPartKind.one, [1, 2, 3, 5], unit: 'days')],
      summary: (s) => 'After ${unitWords(s.number(_fuRescue), 'days')} late',
    ),
    SettingItem(
      title: 'Spot checks',
      help: 'Every Monday Arka picks this many typed talks (a WhatsApp call typed in) of each person at random, and the one who '
          'watches the sales team calls those customers. Visits have their feedback call instead. 0 turns them off.',
      parts: const [SettingPart(_fuSpot, 'Each week', SettingPartKind.one, [0, 1, 2, 3, 5])],
      summary: (s) => s.number(_fuSpot) == 0 ? 'Off' : '${s.number(_fuSpot)} a week for each person',
    ),
    SettingItem(
      title: 'Collect the booking',
      help: 'When the customer is ready to book, the booking amount is collected within these days. Only Won closes it.',
      parts: const [SettingPart(_fuBooking, 'Within', SettingPartKind.one, [1, 2, 3, 5, 7], unit: 'days')],
      summary: (s) => 'Within ${unitWords(s.number(_fuBooking), 'days')}',
    ),
    SettingItem(
      title: 'The customer keeps moving it',
      help: 'The customer asking for another day this many times shows as a risk on the lead.',
      parts: const [SettingPart(_fuAsks, 'Asked', SettingPartKind.one, [2, 3, 4, 5])],
      summary: (s) => 'A risk after ${s.number(_fuAsks)} times',
    ),
  ]),
  // Build 20 (section 25): the feedback call after a visit, and the cover calls
  SettingGroup('After the visit', [
    SettingItem(
      title: 'Visit feedback',
      help: 'The office calls the customer after every meeting that ended without a booking. A meeting that ends before the '
          'first time is called the same day; a later one by the second time on the next working day.',
      parts: const [
        SettingPart(_vfDue, 'Same day when it ends before', SettingPartKind.clock, ['14:00', '15:00', '16:00', '17:00']),
        SettingPart(_vfNext, 'Else the next working day by', SettingPartKind.clock, ['11:00', '12:00', '13:00', '14:00', '15:00']),
      ],
      summary: (s) => 'Same day before ${clockWords(s.clock(_vfDue))}, else next day by ${clockWords(s.clock(_vfNext))}',
    ),
    SettingItem(
      title: 'Feedback: no answer',
      help: 'With no answer the call comes back in 2 office hours. After these tries, or these working days, it closes as Not reached.',
      parts: const [
        SettingPart(_vfTries, 'Tries', SettingPartKind.one, [1, 2, 3, 4, 5, 6], unit: 'tries'),
        SettingPart(_vfDays, 'Within', SettingPartKind.one, [1, 2, 3, 4, 5], unit: 'days'),
      ],
      summary: (s) => '${unitWords(s.number(_vfTries), 'tries')} within ${unitWords(s.number(_vfDays), 'days')}',
    ),
    SettingItem(
      title: 'A concern still open',
      help: 'A concern the feedback call found, with no Connected talk since, shows on the CEO\'s Needs attention after these working days.',
      parts: const [SettingPart(_vfConcern, 'After', SettingPartKind.one, [1, 2, 3, 5, 7, 10], unit: 'days')],
      summary: (s) => 'On Needs attention after ${unitWords(s.number(_vfConcern), 'days')}',
    ),
    SettingItem(
      title: 'Cover calls',
      help: 'A follow-up late by the rescue days becomes a cover call by itself: the office calls once and the lead stays its owner\'s. '
          'At most this many a day for each executive, and this many asked by him and still open. 0 turns either off.',
      parts: const [
        SettingPart(_coverDay, 'By themselves, a day', SettingPartKind.one, [0, 1, 2, 3, 4, 5]),
        SettingPart(_coverAsked, 'Asked, open at a time', SettingPartKind.one, [0, 1, 2, 3, 4]),
      ],
      summary: (s) => '${s.number(_coverDay)} a day by themselves, ${s.number(_coverAsked)} asked at a time',
    ),
  ]),
  // Build 16 (solution section 16): the check of a pasted location
  SettingGroup('Location', [
    SettingItem(
      title: 'Far from the office',
      help: 'A pasted or shared location farther than this from the office gets a warning to check what was sent. It can '
          'still be saved; a place outside India cannot.',
      parts: const [SettingPart(_farKm, 'Warn beyond', SettingPartKind.one, [25, 40, 60, 80, 100, 150], unit: 'km')],
      summary: (s) => 'A warning beyond ${unitWords(s.number(_farKm), 'km')}',
    ),
  ]),
  SettingGroup('Quotes', [
    SettingItem(
      title: 'Quote valid for',
      help: 'A sent quote is valid this long. The follow-ups end then, with a task to quote again.',
      parts: const [SettingPart(_valid, 'Valid for', SettingPartKind.one, [7, 10, 15, 21, 30, 45, 60], unit: 'days')],
      summary: (s) => '${unitWords(s.number(_valid), 'days')} after it is sent',
    ),
  ]),
];

/// Build 20 (piece G): the line of Settings, Location: "Live location off · a position every 10 min".
String attendanceLocationLine(AttendanceSettings? s) {
  if (s == null) return 'Live location, the trail and the office phones';
  return '${s.liveOn ? 'Live location on' : 'Live location off'} · a position every ${s.trailMinutes} min';
}
