import 'my_day_models.dart';
import 'my_day_time.dart';

// The My Day rules the screen works out from the clock, as plain functions the tests run with fixed times.
// They follow the database's my_day: help requests first, then late items (oldest first), then today in
// time order with the stronger lead first at the same time, then tomorrow, then what was done today. The
// screen splits today into Now (the next hour) and Later today, and keeps the calls that wait while a
// helper tries in their own section, so they do not count as late.

/// The sections of My Day, in the order they show.
enum DaySection { help, late, now, later, tomorrow, trying, done }

/// "Now" is anything due within this time.
const Duration nowWindow = Duration(minutes: 60);

const Map<DaySection, String> sectionWords = {
  DaySection.help: 'Help requests',
  DaySection.late: 'Late',
  DaySection.now: 'Now',
  DaySection.later: 'Later today',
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

/// One section of the list with its tasks in order.
class DayGroup {
  const DayGroup(this.section, this.tasks);

  final DaySection section;
  final List<DayTask> tasks;
}

/// The list as it shows now: the sections that have something, in order. With a filter (a filter_group
/// such as calls), only that group.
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
    out.add(DayGroup(s, list));
  }
  return out;
}

/// How many in each section.
class DayCounts {
  const DayCounts(this.bySection);

  final Map<DaySection, int> bySection;

  int of(DaySection s) => bySection[s] ?? 0;

  /// What is left for today: help requests, late, now and later today. Calls that wait while a helper
  /// tries, and tomorrow, are not counted.
  int get toDo => of(DaySection.help) + of(DaySection.late) + of(DaySection.now) + of(DaySection.later);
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

const Set<DaySection> _toDoSections = {DaySection.help, DaySection.late, DaySection.now, DaySection.later};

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
const Set<String> _ownAction = {'assign_visit', 'site_check', 'job_step', 'collection', 'service', 'refund'};

/// True when My Day may close the task with task_done.
bool canMarkDone(DayTask t) =>
    t.isOpen &&
    !t.paused &&
    t.filterGroup != 'calls' &&
    !_ownAction.contains(t.kind) &&
    !(t.kind == 'visit' && t.refId != null);

/// Where a tap on the task goes: the technical check or the help request in My Day, else the job or the lead.
String? routeFor(DayTask t) {
  if (t.kind == 'site_check' && t.refId != null) return '/my-day/site-check/${t.refId}';
  if (t.kind == 'help_request' && t.refId != null) return '/my-day/help/${t.refId}';
  if (t.jobId != null) return '/jobs/${t.jobId}';
  if (t.leadId != null) return '/leads/${t.leadId}';
  return null;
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
