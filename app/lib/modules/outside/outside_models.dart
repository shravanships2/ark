import '../jobs/job_waits.dart';
import '../jobs/jobs_format.dart';

// Outside work and trips (testing note 40, docs/build-15.md 4.2): the open tasks that happen somewhere
// else (the Torrent office, the DVVNL office, a bank branch, the PM Surya Ghar and JanSamarth portals),
// grouped by place by themselves, and the trips that take several of them at once. Pure Dart, so the
// unit tests read the rules directly.

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;
int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
DateTime? _moment(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

DateTime? _day(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

/// What to carry, from a text (one thing a line, or with semicolons) or a list of texts.
List<String> carryOf(Object? v) {
  if (v is List) return [for (final x in v) if (x is String && x.trim().isNotEmpty) x.trim()];
  if (v is String) return [for (final x in v.split(RegExp(r'[\n;]'))) if (x.trim().isNotEmpty) x.trim()];
  return const [];
}

/// The base of a place key: `bank` for `bank:<bank>|<branch>`, `dvvnl_subdivision` for
/// `dvvnl_sub:<subdivision>`, else the key itself.
String placeBase(String key) => key.startsWith('bank:') ? 'bank' : (key.startsWith('dvvnl_sub:') ? 'dvvnl_subdivision' : key);

/// A place in words when the row brings none: "Torrent office", "SBI, Sanjay Place", "DVVNL Shahganj
/// subdivision".
String placeNameOf(String key, {String? name}) {
  if (name != null && name.trim().isNotEmpty) return name.trim();
  if (key.startsWith('dvvnl_sub:')) {
    final sub = key.substring(10).trim();
    return sub.isEmpty ? 'DVVNL subdivision (ask the customer)' : 'DVVNL $sub subdivision';
  }
  if (key.startsWith('bank:')) {
    final parts = key.substring(5).split('|');
    final bank = parts.first.trim();
    final branch = parts.length > 1 ? parts[1].trim() : '';
    if (bank.isEmpty && branch.isEmpty) return 'The bank';
    return branch.isEmpty ? bank : (bank.isEmpty ? branch : '$bank, $branch');
  }
  return placeWords[key] ?? wordFor(const {}, key);
}

/// One open task at a place (a row of outside_work): the customer and job, what to do, what to carry,
/// days waiting, the do-by date, whose it is, and the trip it is on.
class OutsideTask {
  const OutsideTask({
    required this.taskId,
    required this.jobId,
    required this.jobNo,
    required this.customer,
    required this.stepTitle,
    required this.placeKey,
    required this.placeName,
    this.stepId,
    this.carry = const [],
    this.dueAt,
    this.waitingDays,
    this.ownerId,
    this.ownerName,
    this.tripId,
  });

  factory OutsideTask.fromMap(Map<String, dynamic> m) {
    final key = _text(m['place_key']) ?? 'other';
    return OutsideTask(
      taskId: '${m['task_id']}',
      jobId: _text(m['job_id']) ?? '',
      jobNo: _text(m['job_no']) ?? '',
      customer: _text(m['customer']) ?? 'Customer',
      stepId: _text(m['step_id']),
      stepTitle: _text(m['step_title']) ?? 'Task',
      placeKey: key,
      placeName: placeNameOf(key, name: _text(m['place_name'])),
      carry: carryOf(m['carry']),
      dueAt: _moment(m['due_at']),
      waitingDays: _int(m['waiting_days']),
      ownerId: _text(m['owner_id']),
      ownerName: _text(m['owner_name']),
      tripId: _text(m['trip_id']),
    );
  }

  final String taskId;
  final String jobId;
  final String jobNo;
  final String customer;
  final String? stepId;
  final String stepTitle;

  /// `torrent_office`, `dvvnl_office`, `bank:<bank>|<branch>`, `pm_portal`, `jansamarth`.
  final String placeKey;
  final String placeName;

  /// What to take along: the file, the estimate amount.
  final List<String> carry;
  final DateTime? dueAt;
  final int? waitingDays;
  final String? ownerId;
  final String? ownerName;

  /// The trip it is on, when one is planned.
  final String? tripId;

  /// "STG-2026-045".
  String get jobNoText => jobNoWords(jobNo);

  /// `discom`, `bank` or `portal`.
  String? get kind => placeKind(placeKey);

  /// Due today or before (office days): on My Day by itself.
  bool dueBy(DateTime now) => dueAt != null && !Ist.dayOf(dueAt!).isAfter(Ist.dayOf(now));

  /// Past its do-by day.
  bool late(DateTime now) => dueAt != null && Ist.dayOf(dueAt!).isBefore(Ist.dayOf(now));

  bool get onTrip => tripId != null;

  bool mine(String? me) => me != null && ownerId == me;
}

/// The open tasks at one place, the earliest do-by first.
class PlaceGroup {
  const PlaceGroup({required this.key, required this.name, required this.tasks});

  final String key;
  final String name;
  final List<OutsideTask> tasks;

  String? get kind => placeKind(key);

  /// Tasks due today or before.
  int dueCount(DateTime now) => tasks.where((t) => t.dueBy(now)).length;

  /// The longest wait at this place, in days.
  int get longestWait => tasks.fold(0, (m, t) => (t.waitingDays ?? 0) > m ? (t.waitingDays ?? 0) : m);

  /// The tasks not on a trip yet: what Plan a trip offers.
  List<OutsideTask> get free => [for (final t in tasks) if (!t.onTrip) t];
}

/// The tasks grouped by place by themselves: Torrent office, DVVNL office, each bank branch, then the
/// portals; inside a place the earliest do-by first, then the longest waiting.
List<PlaceGroup> groupByPlace(List<OutsideTask> tasks) {
  final byKey = <String, List<OutsideTask>>{};
  final names = <String, String>{};
  for (final t in tasks) {
    byKey.putIfAbsent(t.placeKey, () => []).add(t);
    names.putIfAbsent(t.placeKey, () => t.placeName);
  }
  int rank(String key) {
    final i = placeOrder.indexOf(placeBase(key));
    return i < 0 ? placeOrder.length : i;
  }

  final keys = byKey.keys.toList()
    ..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase());
    });
  return [
    for (final k in keys)
      PlaceGroup(
        key: k,
        name: names[k]!,
        tasks: byKey[k]!
          ..sort((a, b) {
            final ad = a.dueAt, bd = b.dueAt;
            if (ad != null && bd != null && ad != bd) return ad.compareTo(bd);
            if (ad == null && bd != null) return 1;
            if (ad != null && bd == null) return -1;
            return (b.waitingDays ?? 0).compareTo(a.waitingDays ?? 0);
          }),
      ),
  ];
}

/// One thing to carry, with whose it is.
class CarryLine {
  const CarryLine({required this.customer, required this.jobNo, required this.item});

  final String customer;
  final String jobNo;
  final String item;
}

/// One carry list for a trip: every task's things, customer by customer, each thing once per job.
List<CarryLine> carryList(List<OutsideTask> tasks) {
  final out = <CarryLine>[];
  final seen = <String>{};
  for (final t in tasks) {
    for (final item in t.carry) {
      if (seen.add('${t.jobId}|${item.toLowerCase()}')) out.add(CarryLine(customer: t.customer, jobNo: t.jobNoText, item: item));
    }
  }
  return out;
}

/// What a trip plan sends, as trip_plan takes it, and whose tasks it gives: the person who goes, the
/// place, the day, the tasks; the ones of other people are given to the person for the trip (a holder
/// of "Give tasks and plan trips" only).
class TripPlan {
  const TripPlan({required this.staffId, required this.placeKey, required this.day, required this.tasks});

  final String staffId;
  final String placeKey;
  final DateTime day;
  final List<OutsideTask> tasks;

  /// The tasks of other people, given to [staffId] for the trip.
  List<OutsideTask> get given => [for (final t in tasks) if (t.ownerId != null && t.ownerId != staffId) t];

  /// What stops the plan, in plain words; null when it can go. [mayGive] is the planner's right to put
  /// other people's tasks on a trip; [today] the office day now.
  String? problem({required bool mayGive, required DateTime today}) {
    if (tasks.isEmpty) return 'Tick at least one task for the trip.';
    if (tasks.any((t) => t.placeKey != placeKey)) return 'A trip goes to one place. Tick tasks of this place only.';
    if (day.isBefore(today)) return 'Pick today or a later day.';
    if (given.isNotEmpty && !mayGive) return 'Only your own tasks go on your trip. Ask the document coordinator, the Operations manager or the CEO to give you the others.';
    return null;
  }
}

/// A trip: one person, one place, one day, and its tasks.
class Trip {
  const Trip({
    required this.id,
    required this.staffId,
    required this.placeKey,
    required this.placeName,
    required this.day,
    required this.status,
    this.createdBy,
    this.createdAt,
    this.taskIds = const [],
  });

  factory Trip.fromMap(Map<String, dynamic> m) {
    final key = _text(m['place_key']) ?? 'other';
    final links = m['trip_tasks'];
    return Trip(
      id: '${m['id']}',
      staffId: _text(m['staff_id']) ?? '',
      placeKey: key,
      placeName: placeNameOf(key, name: _text(m['place_name'])),
      day: _day(m['day']) ?? Ist.dayOf(DateTime.now().toUtc()),
      status: _text(m['status']) ?? 'open',
      createdBy: _text(m['created_by']),
      createdAt: _moment(m['created_at']),
      taskIds: links is List ? [for (final l in links) if (l is Map && l['task_id'] != null) '${l['task_id']}'] : const [],
    );
  }

  final String id;
  final String staffId;
  final String placeKey;
  final String placeName;
  final DateTime day;
  final String status;
  final String? createdBy;
  final DateTime? createdAt;
  final List<String> taskIds;

  bool get open => status != 'done' && status != 'cancelled';

  Trip withTasks(List<String> ids) =>
      Trip(id: id, staffId: staffId, placeKey: placeKey, placeName: placeName, day: day, status: status, createdBy: createdBy, createdAt: createdAt, taskIds: ids);
}

/// One task of a trip as the trip page shows it: from the task itself (done or open), with the job's
/// customer and number, and the outside_work row while it is open (what to carry, days waiting).
class TripTask {
  const TripTask({required this.taskId, required this.title, required this.status, this.jobId, this.stepId, this.ownerId, this.doneAt, this.customer, this.jobNo, this.row});

  factory TripTask.fromMap(Map<String, dynamic> m, {String? customer, String? jobNo, OutsideTask? row}) => TripTask(
        taskId: '${m['id']}',
        title: _text(m['title']) ?? row?.stepTitle ?? 'Task',
        status: _text(m['status']) ?? 'open',
        jobId: _text(m['job_id']) ?? row?.jobId,
        stepId: _text(m['ref_table']) == 'job_steps' ? _text(m['ref_id']) : (row?.stepId ?? _text(m['ref_id'])),
        ownerId: _text(m['owner_id']) ?? row?.ownerId,
        doneAt: _moment(m['done_at']),
        customer: customer ?? row?.customer,
        jobNo: jobNo ?? row?.jobNo,
        row: row,
      );

  final String taskId;
  final String title;
  final String status;
  final String? jobId;
  final String? stepId;
  final String? ownerId;
  final DateTime? doneAt;
  final String? customer;
  final String? jobNo;
  final OutsideTask? row;

  bool get done => status == 'done';
  bool get open => status == 'open';
}

/// The tasks of a trip not finished when it is marked done: they stay on their owners' lists with
/// their own dates (a task never waits for a trip).
List<TripTask> unfinished(List<TripTask> tasks) => [for (final t in tasks) if (!t.done) t];
