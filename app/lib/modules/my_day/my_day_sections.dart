import 'my_day_models.dart';
import 'my_day_time.dart';

// The My Day rules the screen works out from the clock, as plain functions the tests run with fixed times.
// They follow the database's my_day: help requests first, then late items (oldest first), then today in
// time order with the stronger lead first at the same time, then tomorrow, then what was done today. The
// screen splits today into Now (the next hour) and Later today, and keeps the calls that wait while a
// helper tries in their own section, so they do not count as late.

/// The sections of My Day, in the order they show. [covering] holds the tasks you cover today for someone
/// on leave (one group per person).
enum DaySection { help, late, now, later, covering, tomorrow, trying, done }

/// "Now" is anything due within this time.
const Duration nowWindow = Duration(minutes: 60);

const Map<DaySection, String> sectionWords = {
  DaySection.help: 'Help requests',
  DaySection.late: 'Late',
  DaySection.now: 'Now',
  DaySection.later: 'Later today',
  DaySection.covering: 'Cover calls',
  DaySection.tomorrow: 'Tomorrow',
  DaySection.trying: 'Help asked',
  DaySection.done: 'Done today',
};

/// Where a task sits at this moment, or null when it no longer belongs on today's list.
DaySection? sectionOf(DayTask t, DateTime now) {
  if (t.isDone) {
    final at = t.doneAt;
    return at != null && OfficeTime.dayDiff(now, at) == 0 ? DaySection.done : null;
  }
  if (!t.isOpen) return null;
  if (t.kind == 'help_request') return DaySection.help;
  if (t.paused) return DaySection.trying;
  // a cover lasts the day: the covered tasks stay together, late ones first
  if (t.coverFor != null) return DaySection.covering;
  if (t.dueAt.isBefore(now)) return DaySection.late;
  final days = OfficeTime.dayDiff(now, t.dueAt);
  if (days == 0) return t.dueAt.difference(now) <= nowWindow ? DaySection.now : DaySection.later;
  if (days == 1) return DaySection.tomorrow;
  // A visit still to assign sits on today from the moment it is booked, as the database has it.
  if (t.kind == 'assign_visit') return DaySection.later;
  return null;
}

/// The order inside a section: by due time, the stronger lead first at the same time (no dots last),
/// then the database's own order. Done items go by when they were done.
int compareInSection(DaySection s, DayTask a, DayTask b) {
  var c = 0;
  if (s == DaySection.done) {
    c = (a.doneAt ?? a.dueAt).compareTo(b.doneAt ?? b.dueAt);
  } else {
    c = a.dueAt.compareTo(b.dueAt);
    if (c == 0) c = (b.dots ?? -1).compareTo(a.dots ?? -1);
  }
  if (c == 0) c = a.sortOrder.compareTo(b.sortOrder);
  if (c == 0) c = a.id.compareTo(b.id);
  return c;
}

/// One section of the list with its tasks in order. A covering group names the person covered.
class DayGroup {
  const DayGroup(this.section, this.tasks, {this.coverFor});

  final DaySection section;
  final List<DayTask> tasks;

  /// Whose tasks these are, in a covering group.
  final String? coverFor;
}

/// The list as it shows now: the sections that have something, in order. With a filter (a filter_group
/// such as calls), only that group. Covered tasks come in one group per person covered.
List<DayGroup> groupDay(Iterable<DayTask> tasks, DateTime now, {String? filter}) {
  final by = <DaySection, List<DayTask>>{};
  for (final t in tasks) {
    if (filter != null && t.filterGroup != filter) continue;
    final s = sectionOf(t, now);
    if (s == null) continue;
    (by[s] ??= <DayTask>[]).add(t);
  }
  final out = <DayGroup>[];
  for (final s in DaySection.values) {
    final list = by[s];
    if (list == null) continue;
    list.sort((a, b) => compareInSection(s, a, b));
    if (s == DaySection.covering) {
      final people = <String, List<DayTask>>{};
      for (final t in list) {
        (people[t.coverFor!] ??= <DayTask>[]).add(t);
      }
      for (final e in people.entries) {
        out.add(DayGroup(s, e.value, coverFor: e.key));
      }
      continue;
    }
    out.add(DayGroup(s, list));
  }
  return out;
}

/// The groups as the boards show them: Now and Later today in one Today group, in time order (a task due
/// within the hour says so on its row).
List<DayGroup> boardGroups(List<DayGroup> groups) {
  final out = <DayGroup>[];
  DayGroup? today;
  for (final g in groups) {
    if (g.section == DaySection.now || g.section == DaySection.later) {
      if (today == null) {
        today = DayGroup(DaySection.now, [...g.tasks]);
        out.add(today);
      } else {
        today.tasks.addAll(g.tasks);
      }
      continue;
    }
    out.add(g);
  }
  return out;
}

/// The label over a group on the boards: "Today", "Cover calls for Gaurav" (Build 20: leave, late and asked covers), "Anjali is trying".
/// [names] are the staff names by id; [helper] is who tries on the waiting calls, when only one does.
String groupLabel(DayGroup g, {Map<String, String> names = const {}, String? helper}) => switch (g.section) {
      DaySection.now || DaySection.later => 'Today',
      DaySection.covering => g.coverFor != null && names[g.coverFor] != null ? 'Cover calls for ${names[g.coverFor]}' : 'Cover calls',
      DaySection.trying => helper == null ? 'Help asked, your calls wait' : '$helper is trying',
      _ => sectionWords[g.section]!,
    };

/// How many in each section.
class DayCounts {
  const DayCounts(this.bySection);

  final Map<DaySection, int> bySection;

  int of(DaySection s) => bySection[s] ?? 0;

  /// What is left for today: help requests, late, now, later today and the tasks you cover today. Calls
  /// that wait while a helper tries, and tomorrow, are not counted.
  int get toDo =>
      of(DaySection.help) + of(DaySection.late) + of(DaySection.now) + of(DaySection.later) + of(DaySection.covering);
  int get done => of(DaySection.done);
  int get late => of(DaySection.late);

  /// Done out of everything for today, 0 to 1.
  double get progress => done + toDo == 0 ? 0 : done / (done + toDo);
}

DayCounts countDay(Iterable<DayTask> tasks, DateTime now) {
  final by = <DaySection, int>{};
  for (final t in tasks) {
    final s = sectionOf(t, now);
    if (s != null) by[s] = (by[s] ?? 0) + 1;
  }
  return DayCounts(by);
}

const Set<DaySection> _toDoSections = {DaySection.help, DaySection.late, DaySection.now, DaySection.later, DaySection.covering};

/// The filters to offer, in order: every group with something on the list, with what is left for today.
List<(String, int)> filterCounts(Iterable<DayTask> tasks, DateTime now) {
  final present = <String>{};
  final toDo = <String, int>{};
  for (final t in tasks) {
    final s = sectionOf(t, now);
    if (s == null) continue;
    present.add(t.filterGroup);
    if (_toDoSections.contains(s)) toDo[t.filterGroup] = (toDo[t.filterGroup] ?? 0) + 1;
  }
  return [
    for (final g in groupWords.keys)
      if (present.contains(g)) (g, toDo[g] ?? 0),
  ];
}

/// The next things to do, in My Day order: what is left today first, then tomorrow.
List<DayTask> nextUp(Iterable<DayTask> tasks, DateTime now, {int count = 2, bool skipLate = false}) {
  final out = <DayTask>[];
  for (final g in groupDay(tasks, now)) {
    if (g.section == DaySection.trying || g.section == DaySection.done) continue;
    if (skipLate && g.section == DaySection.late) continue;
    for (final t in g.tasks) {
      if (out.length == count) return out;
      out.add(t);
    }
  }
  return out;
}

// The tasks that close through their own action (SCHEMA.md, Things to know 6): calls, help requests, a
// booked visit, assigning a visit, technical checks, job steps, collections and service tickets. Done here
// closes the rest with an outcome. A refund is left to the job page too: it is marked paid there
// (job_refund_paid), which also closes its task.
// Build 14's lead tasks (a WhatsApp, an office meeting, finding the number) close with what happened, on the
// lead page's Log sheet (lead_log with the task).
// Build 15: an issue closes when it is resolved (issue_resolve) and a check with its answer (job_step_check),
// both on the job; a passed message closes here with what was done about it.
const Set<String> _ownAction = {
  'assign_visit',
  'site_check',
  'job_step',
  'collection',
  'service',
  'refund',
  'whatsapp',
  'meeting',
  'find_number',
  'issue',
  'check',
};

/// True when My Day may close the task with task_done.
bool canMarkDone(DayTask t) =>
    t.isOpen &&
    !t.paused &&
    t.filterGroup != 'calls' &&
    !_ownAction.contains(t.kind) &&
    !(t.kind == 'visit' && t.refId != null);

/// Where a tap on the task goes: the technical check or the help request in My Day, else where its work is
/// done: the job (at the step or issue it is about) or the lead. A job task whose job the person cannot open
/// goes nowhere.
String? routeFor(DayTask t) {
  if (!t.canOpen) return null;
  if (t.kind == 'site_check' && t.refId != null) return '/my-day/site-check/${t.refId}';
  if (t.kind == 'help_request' && t.refId != null) return '/my-day/help/${t.refId}';
  // Build 20 (section 25): the feedback call opens its sheet on the lead page
  if (t.kind == 'visit_feedback' && t.leadId != null) return '/leads/${t.leadId}?feedback=${t.id}';
  if (t.jobId != null) return jobRouteFor(t);
  if (t.leadId != null) return '/leads/${t.leadId}';
  return null;
}

/// A job task's page (docs/build-15.md, 5.4). A job step opens the job with that step's sheet, and so do a
/// check (the step whose wait it checks: Waiting, Issue, Done) and a passed message about a step (the
/// current step's owner answers it there); an issue opens the job with that issue. The job page opens the
/// sheet named in the query (`step=<job_steps id>` or `issue=<issues id>`) once; the rest open the job.
String jobRouteFor(DayTask t) {
  final base = '/jobs/${t.jobId}';
  final ref = t.refId;
  if (ref == null) return base;
  final table = t.refTable;
  return switch (t.kind) {
    'job_step' || 'check' when table == null || table == 'job_steps' => '$base?step=$ref',
    'message' when table == 'job_steps' => '$base?step=$ref',
    'issue' when table == null || table == 'issues' => '$base?issue=$ref',
    'issue' when table == 'job_steps' => '$base?step=$ref',
    _ => base,
  };
}

/// The small words under a task's title: its kind, the customer, the area, the job number and the reason,
/// each only when the title does not say it already.
List<String> detailParts(DayTask t, {String? area, String? stage}) {
  final title = t.title.toLowerCase();
  bool fresh(String? s) => s != null && s.isNotEmpty && !title.contains(s.toLowerCase());
  final parts = <String>[];
  final kind = t.kind == 'job_step' ? stage : (t.kind == 'other' ? null : kindWord(t.kind));
  if (fresh(kind)) parts.add(kind!);
  final name = t.name;
  if (fresh(name)) parts.add(name!);
  final where = area ?? t.leadArea;
  if (fresh(where)) parts.add(where!);
  if (fresh(t.jobNo)) parts.add(t.jobNo!);
  final why = t.reason;
  if (fresh(why) && !parts.any((p) => p.toLowerCase() == why!.toLowerCase())) parts.add(why!);
  return parts;
}

// ---------------------------------------------------------------- the words on a row (note 12)

/// The tag that says where a task comes from: "Lead · Rakesh Sharma", or "Job · STG-2026-041" for a task of
/// a job (with the job's number from [jobNo] when the row has none). Null for a task of neither.
String? sourceTag(DayTask t, {String? jobNo}) {
  if (t.isJob) {
    final no = t.jobNo ?? jobNo;
    if (no != null) return 'Job · $no';
    return t.customerName == null ? 'Job' : 'Job · ${t.customerName}';
  }
  if (t.leadId != null || t.leadName != null) return t.leadName == null ? 'Lead' : 'Lead · ${t.leadName}';
  return null;
}

/// The title on a task's row, without what its tag already says: a lead task drops the lead's name ("Site
/// survey, Rakesh Sharma" reads "Site survey"), a job task its job number. A title left with nothing reads as
/// the task's kind.
String rowTitle(DayTask t, {String? jobNo}) {
  final drop = t.isJob ? (t.jobNo ?? jobNo) : t.leadName;
  var s = t.title;
  if (drop != null && drop.trim().isNotEmpty) {
    // the whole name only, so "Ram" leaves "Ramesh" alone
    s = s.replaceAll(RegExp("(?<!\\w)${RegExp.escape(drop.trim())}('s)?(?!\\w)", caseSensitive: false), ' ');
  }
  s = tidyTitle(s);
  if (s.isEmpty) return kindWord(t.kind);
  return s[0].toUpperCase() + s.substring(1);
}

/// A title put right after a word was taken out: no separator left alone or doubled, no "for" at the end.
String tidyTitle(String text) {
  var s = text.replaceAll(RegExp(r'\s+'), ' ');
  // "Visit: , Kamla Nagar" reads "Visit, Kamla Nagar": a separator right before another one goes
  s = s.replaceAll(RegExp(r'[:,·]\s*(?=[:,·])'), '');
  s = s.replaceAllMapped(RegExp(r'\s+([,:])'), (m) => m[1]!);
  for (var i = 0; i < 3; i++) {
    s = s.trim().replaceAll(RegExp(r'^[\s:,·\-]+|[\s:,·\-]+$'), '');
    s = s.replaceAll(RegExp(r'\s+(for|with|to|of|and|by)$', caseSensitive: false), '');
  }
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// "call 4 of 6": where a task stands in its cadence, when it has one.
String? attemptWords(DayTask t) {
  final step = t.cadenceStep ?? t.attempt;
  final of = t.cadenceOf;
  if (step == null || of == null || of <= 0) return null;
  return switch (t.doing) {
    'call' => 'call $step of $of',
    'whatsapp' => 'message $step of $of',
    _ => 'step $step of $of',
  };
}

/// The kinds that belong to a job's stage, so their row says the stage: a step, the check of a step's wait,
/// an issue on a step.
const Set<String> _stageKinds = {'job_step', 'check', 'issue'};

/// The small words under a row's title, after the tag, the lead score and the payment: the stage of a job
/// step, the area, the cadence step, the unanswered tries and the reason, each only once and only when the
/// title does not say it.
List<String> rowDetails(DayTask t, {String? title, String? area, String? stage}) {
  final shown = (title ?? rowTitle(t)).toLowerCase();
  final parts = <String>[];
  bool fresh(String? s) =>
      s != null && s.isNotEmpty && !shown.contains(s.toLowerCase()) && !parts.any((p) => p.toLowerCase() == s.toLowerCase());
  if (_stageKinds.contains(t.kind) && fresh(stage)) parts.add(stage!);
  final where = area ?? t.leadArea;
  if (fresh(where)) parts.add(where!);
  final step = attemptWords(t);
  if (step != null) parts.add(step);
  if (t.tries > 0) parts.add(t.tries == 1 ? '1 try, no answer' : '${t.tries} tries, no answer');
  if (fresh(t.reason)) parts.add(t.reason!);
  return parts;
}

/// Build 19 (solution, section 23): a lead task's row says the customer as its title; under it the action in a
/// few words ("Call", "Quote follow-up", "First call"), its step and the tries; the place for a visit; a help
/// request's message. No reasons written as sentences, no pay way: those are on the lead page.
bool leadTitled(DayTask t) => !t.isJob && t.leadId != null && (t.leadName ?? '').trim().isNotEmpty;

List<String> leadRowDetails(DayTask t, {String? area}) {
  final parts = <String>[rowTitle(t)];
  final step = attemptWords(t);
  if (step != null) parts.add(step);
  if (t.tries > 0) parts.add(t.tries == 1 ? '1 try' : '${t.tries} tries');
  final where = area ?? t.leadArea;
  if ((t.doing == 'site_visit' || t.kind == 'visit') && where != null && where.isNotEmpty) parts.add(where);
  if (t.kind == 'help_request' && (t.reason ?? '').isNotEmpty) parts.add(t.reason!);
  return parts;
}

/// A job task the person cannot open, as one line: what, whose and which job ("Register on PM Surya
/// Ghar · Akansha · Job · STG_2026_045"); the time is in its own column.
String oneLine(DayTask t, {String? ownerName, String? jobNo}) {
  final tag = sourceTag(t, jobNo: jobNo);
  return [rowTitle(t, jobNo: jobNo), if (ownerName != null) ownerName, if (tag != null) tag].join(' · ');
}

/// The words of a day's count by group, as the boards read it: "3 visits · 4 calls · 2 quotes · 1 collection".
List<String> breakdownWords(List<(String, int)> counts) {
  String word(String group, int n) => switch (group) {
        'calls' => n == 1 ? 'call' : 'calls',
        'visits' => n == 1 ? 'visit' : 'visits',
        'quotes' => n == 1 ? 'quote' : 'quotes',
        'money' => n == 1 ? 'collection' : 'collections',
        _ => n == 1 ? 'other task' : 'other tasks',
      };
  const order = ['visits', 'calls', 'quotes', 'money', 'other'];
  final sorted = [...counts]..sort((a, b) => order.indexOf(a.$1).compareTo(order.indexOf(b.$1)));
  return [for (final (g, n) in sorted) if (n > 0) '$n ${word(g, n)}'];
}

/// True when the row may offer the call button: a call to make on a lead, from the person's own day.
bool offersCall(DayTask t) => t.isOpen && !t.paused && t.canOpen && t.leadId != null && t.doing == 'call';

/// The late part of the day's summary on Home and My Day (note 91): who first, then what, so a job step's
/// name never reads as a status ("2 late, the oldest: Kamlesh Yadav, Approved by the manager or owner").
String dayLateWords(int late, DayTask oldest) {
  final who = oldest.leadName ?? oldest.customerName;
  var what = oldest.title;
  // a job step's title carries the job number and the customer after a colon; the name leads already
  final colon = what.indexOf(': ');
  if (who != null && colon > 0 && what.substring(colon + 2).contains(who)) what = what.substring(0, colon);
  final item = who == null || what.contains(who) ? what : '$who, $what';
  return late == 1 ? '1 late: $item' : '$late late, the oldest: $item';
}
