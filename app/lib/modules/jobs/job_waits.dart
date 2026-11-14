import 'jobs_format.dart';
import 'jobs_models.dart';

// The rules of the outside work (testing notes 39 to 42, docs/build-15.md 4.2): where a step is done,
// the wait after a file or request is submitted and its next check, the answers of a check, the issues
// found at a bank, a DISCOM or a portal, and Give to. Pure Dart, so the unit tests read them directly;
// the database decides, and these say the same things before a call.

// ------------------------------------------------------------------ places

/// The places of outside work, as the recipe names them, in the order the lists show them.
const placeOrder = ['torrent_office', 'dvvnl_office', 'dvvnl_subdivision', 'dvvnl_division', 'bank', 'pm_portal', 'jansamarth'];

/// A place in words: "Torrent office", "PM Surya Ghar portal".
const placeWords = {
  'torrent_office': 'Torrent office',
  'dvvnl_office': 'DVVNL office',
  'dvvnl_subdivision': 'DVVNL subdivision',
  'dvvnl_division': 'DVVNL division office, Kamla Nagar',
  'bank': 'The bank',
  'pm_portal': 'PM Surya Ghar portal',
  'jansamarth': 'JanSamarth portal',
};

/// The DVVNL places: the customer's subdivision, where its JE signs the file, and the division office at
/// Kamla Nagar, where the signed file is submitted.
const dvvnlPlaces = {'dvvnl_office', 'dvvnl_subdivision', 'dvvnl_division'};

/// What kind of place it is: `discom` (a Torrent or DVVNL office), `bank` (a branch), `portal` (work on a
/// screen); null at the office or the site. Takes a recipe place or an outside_work place key
/// (`bank:<bank>|<branch>`, `dvvnl_sub:<subdivision>`).
String? placeKind(String? place) {
  if (place == null || place.isEmpty) return null;
  if (place == 'torrent_office' || dvvnlPlaces.contains(place) || place.startsWith('dvvnl_sub:')) return 'discom';
  if (place == 'bank' || place.startsWith('bank:')) return 'bank';
  if (place == 'pm_portal' || place == 'jansamarth') return 'portal';
  return null;
}

/// Who a wait at [place] is on, in a few words: "Torrent", "DVVNL", "SBI", "The portal", "JanSamarth".
/// Without a place, the job's DISCOM.
String placeParty(String? place, {String? bank, String? discom}) => switch (place) {
      'torrent_office' => 'Torrent',
      'dvvnl_office' || 'dvvnl_subdivision' || 'dvvnl_division' => 'DVVNL',
      'bank' => bank == null || bank.isEmpty ? 'The bank' : bank,
      'pm_portal' => 'The portal',
      'jansamarth' => 'JanSamarth',
      _ => capitalFirst(discomShort(discom)),
    };

/// "the DISCOM" at the start of a line reads "The DISCOM".
String capitalFirst(String words) => words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);

// ------------------------------------------------------------------ waits

/// A day the offices are open: a Sunday moves to the Monday.
DateTime officeDay(DateTime day) => day.weekday == DateTime.sunday ? day.add(const Duration(days: 1)) : day;

/// The next check dates offered in one tap (in 3 days, in a week), from today, never on a Sunday; a
/// date of one's own is picked beside them.
List<({String label, DateTime day})> nextCheckChoices(DateTime now) {
  final today = Ist.dayOf(now);
  return [
    (label: 'In 3 days', day: officeDay(today.add(const Duration(days: 3)))),
    (label: 'In a week', day: officeDay(today.add(const Duration(days: 7)))),
  ];
}

/// The fix-by dates an issue offers in one tap (tomorrow, in 3 days, in a week), never on a Sunday.
List<({String label, DateTime day})> fixByChoices(DateTime now) {
  final today = Ist.dayOf(now);
  return [
    (label: 'Tomorrow', day: officeDay(today.add(const Duration(days: 1)))),
    (label: 'In 3 days', day: officeDay(today.add(const Duration(days: 3)))),
    (label: 'In a week', day: officeDay(today.add(const Duration(days: 7)))),
  ];
}

/// "today", "tomorrow", "yesterday", else "Mon 2 Nov": a day inside a sentence.
String dayIn(DateTime day, DateTime now) {
  final words = dayWords(day, now: now);
  return const {'Today', 'Tomorrow', 'Yesterday'}.contains(words) ? words.toLowerCase() : words;
}

/// A wait outside as the step shows it: who we wait on, since when, how many days of the expected, and
/// the next check.
class WaitInfo {
  const WaitInfo({required this.party, required this.today, this.since, this.expected, this.nextCheck});

  /// "Torrent office", "SBI Sanjay Place, R. K. Verma".
  final String party;
  final DateTime today;

  /// The office day the wait started.
  final DateTime? since;
  final int? expected;
  final DateTime? nextCheck;

  /// Whole days waited so far.
  int? get days => since == null ? null : Ist.daysBetween(since!, today);

  /// Past its expected days: it shows red and goes to Needs attention under its owner's name.
  bool get over => days != null && expected != null && days! > expected!;

  /// The check is due: today or before.
  bool get checkDue => nextCheck != null && !nextCheck!.isAfter(today);

  /// "Waiting on Torrent office · day 9 of 7 · check today".
  String words(DateTime now, {bool withParty = true}) => [
        if (withParty) 'Waiting on $party',
        if (days != null) expected == null ? 'day $days' : 'day $days of $expected',
        if (nextCheck != null) nextCheck!.isBefore(today) ? 'check was due ${dayIn(nextCheck!, now)}' : 'check ${dayIn(nextCheck!, now)}',
      ].join(' · ');
}

/// The wait of a check step: [waitingOn] and [waitSince] when the database keeps them, else from
/// [fallbackSince] (the day it became current) and [party] (its place).
WaitInfo waitOf(JobStep s, {required DateTime now, required DateTime fallbackSince, required String party, int? expected}) => WaitInfo(
      party: s.waitingOn == null || s.waitingOn!.trim().isEmpty ? party : s.waitingOn!.trim(),
      today: Ist.dayOf(now),
      since: Ist.dayOf(s.waitSince ?? fallbackSince),
      expected: s.waitDays ?? expected,
      nextCheck: s.nextCheckOn,
    );

// ------------------------------------------------------------------ the answers of a check

/// The answers of a check (job_step_check): still waiting with a new date, an issue, done, or, on the
/// loan status, rejected.
enum CheckAnswer { waiting, issue, done, rejected }

/// The loan status checked at the bank: its answer can also be Rejected (the application is made again).
bool isLoanStatusCheck(JobStep s, RecipeStep? r) => s.kind == 'check' && (r?.place == 'bank' || s.recipeKey == 'loan_sanctioned');

/// The answers a check offers, in the order of the sheet.
List<CheckAnswer> checkAnswers(JobStep s, RecipeStep? r) => [
      CheckAnswer.waiting,
      CheckAnswer.issue,
      CheckAnswer.done,
      if (isLoanStatusCheck(s, r)) CheckAnswer.rejected,
    ];

/// The words of an answer; on the loan status, the bank's own words (Pending, Approved).
String checkAnswerWords(CheckAnswer a, {required bool loan}) => switch (a) {
      CheckAnswer.waiting => loan ? 'Pending' : 'Still waiting',
      CheckAnswer.issue => loan ? 'Bank asked for something' : 'Report an issue',
      CheckAnswer.done => loan ? 'Approved' : 'Done',
      CheckAnswer.rejected => 'Rejected',
    };

/// What stops a check answer from being saved, in plain words; null when it can go: a wait needs its
/// next date after today (next_check_required), a rejection its reason, an issue its line.
String? checkProblem(CheckAnswer a, {required DateTime now, DateTime? nextOn, String? note, IssueInput? issue}) {
  if (a == CheckAnswer.waiting) {
    if (nextOn == null) return 'Pick the next check date: in 3 days, in a week, or a date.';
    if (!nextOn.isAfter(Ist.dayOf(now))) return 'The next check is tomorrow or later.';
    return null;
  }
  if (a == CheckAnswer.rejected) return note == null || note.trim().isEmpty ? 'Say why the bank rejected it.' : null;
  if (a == CheckAnswer.issue) return issue == null ? 'Say what the issue is.' : issue.problem;
  return null;
}

/// The parameters of job_step_check for an answer, as the database takes them.
Map<String, dynamic> checkParams(String stepId, CheckAnswer a, {String? note, DateTime? nextOn, IssueInput? issue}) => {
      'p_step': stepId,
      'p_answer': a.name,
      'p_note': note == null || note.trim().isEmpty ? null : note.trim(),
      'p_next_on': a == CheckAnswer.waiting && nextOn != null ? Ist.dateParam(nextOn) : null,
      'p_issue': a == CheckAnswer.issue ? issue?.toCheck() : null,
    };

// ------------------------------------------------------------------ issues

/// Where an issue came from (issues.source), as the sheet offers them.
const issueSourceWords = {
  'bank': 'Bank query',
  'discom': 'DISCOM objection',
  'portal': 'Portal rejection',
  'customer': 'Customer',
  'ours': 'Our own mistake',
};

/// What is wrong (issues.type).
const issueTypeWords = {
  'document_missing': 'Document missing',
  'document_wrong': 'Document wrong',
  'eligibility': 'Eligibility or CIBIL',
  'co_applicant': 'Co-applicant needed',
  'lower_amount': 'Lower amount sanctioned',
  'connection_dues': 'Dues on the connection',
  'other': 'Other',
};

/// The source an issue on a step most likely has, from where the step is done.
String? sourceFor(String? place) => switch (placeKind(place)) {
      'bank' => 'bank',
      'discom' => 'discom',
      'portal' => 'portal',
      _ => null,
    };

/// Who fixes an issue, proposed from its type (note 42): what needs the customer (a missing document,
/// eligibility, a co-applicant, a lower amount, dues on the connection) goes to the executive who gets
/// it from the customer; a wrong document to the document coordinator; the rest to the step's owner.
/// Give to changes it.
String? proposedFixer({required String? type, String? stepOwner, String? salesId, String? documentsId}) {
  switch (type) {
    case 'document_missing':
    case 'eligibility':
    case 'co_applicant':
    case 'lower_amount':
    case 'connection_dues':
      return salesId ?? stepOwner;
    case 'document_wrong':
      return documentsId ?? stepOwner;
  }
  return stepOwner;
}

/// An issue as it is raised: from a step, or from a check's answer.
class IssueInput {
  const IssueInput({required this.source, required this.type, required this.note, this.photos = const [], this.fixerId, this.dueOn, this.holds = true});

  final String source;
  final String type;
  final String note;

  /// Stored photos (StoredPhoto.toJson()).
  final List<Map<String, dynamic>> photos;
  final String? fixerId;
  final DateTime? dueOn;

  /// Holds the step (the default); a small issue does not.
  final bool holds;

  /// What stops it from being raised, in plain words.
  String? get problem {
    if (!issueSourceWords.containsKey(source)) return 'Pick where it came from.';
    if (!issueTypeWords.containsKey(type)) return 'Pick what is wrong.';
    if (note.trim().isEmpty) return 'Say in a line what is wrong.';
    return null;
  }

  /// As job_step_check takes it in p_issue: issue_raise's fields, by its parameter names and by the
  /// issues table's columns (a jsonb parameter ignores the keys it does not read).
  Map<String, dynamic> toCheck() => {
        'source': source,
        'type': type,
        'note': note.trim(),
        'photos': photos,
        'fixer': fixerId,
        'fixer_id': fixerId,
        'due_on': dueOn == null ? null : Ist.dateParam(dueOn!),
        'holds': holds,
        'holds_step': holds,
      };
}

/// How long an issue held, or has held, its job: "4 days", "since today".
String issueAge(JobIssue i, DateTime now) {
  final end = i.resolvedAt ?? now;
  final days = Ist.daysBetween(Ist.dayOf(i.raisedAt), Ist.dayOf(end));
  if (i.isOpen) return days <= 0 ? 'open since today' : 'open ${dayCount(days)}';
  return days <= 0 ? 'held it less than a day' : 'held it ${dayCount(days)}';
}

/// An open issue past its fix-by date.
bool issueLate(JobIssue i, DateTime now) => i.isOpen && i.dueOn != null && i.dueOn!.isBefore(Ist.dayOf(now));

// ------------------------------------------------------------------ Give to

/// Why a task goes to someone else (task_give's reasons): one tap, nothing to type.
const giveReasonWords = {
  'going_there': 'Already going there',
  'free_today': 'Free today',
  'away': 'The usual person is away',
  'busy': 'The usual person is busy',
  'knows_officer': 'Knows the officer',
  'other': 'Other',
};

/// Which tasks go (task_give's scopes).
const giveScopeWords = {
  'task': 'Only this task',
  'job_bank': 'All open bank tasks of this job',
  'job_discom': 'All open DISCOM tasks of this job',
};

/// The scopes offered for a task at [place]: this task, and all the job's bank or DISCOM tasks for a
/// bank or a DISCOM office.
List<String> giveScopes(String? place) => [
      'task',
      if (placeKind(place) == 'bank') 'job_bank',
      if (placeKind(place) == 'discom') 'job_discom',
    ];

/// Who may give a task of a job to someone else and put other people's tasks on a trip: holders of
/// "Give tasks and plan trips" (the CEO, the Operations manager, the Document coordinator role).
bool mayGive(Set<String> rights) => rights.contains('tasks.give');

/// Who sees everyone's outside work ("where jobs are stuck"): those who give tasks, see every job, or see
/// everything read only.
bool seesEveryonesWork(Set<String> rights) => rights.contains('tasks.give') || rights.contains('jobs.all') || rights.contains('view.all');

/// The people a task can go to: the active team, without the person who has it now, by name.
List<StaffInfo> giveTargets(Map<String, StaffInfo> staff, {String? owner}) =>
    [for (final s in staff.values) if (s.active && s.id != owner && !s.roleKeys.contains('founder')) s]..sort((a, b) => a.name.compareTo(b.name));
