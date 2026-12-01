import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'attendance_repository.dart' show meProvider;

// Build 20 (docs/attendance-leave-and-live.md, section 1; approved 1 Dec 2026, request R89): leave. Anyone asks for
// leave (More, Leave); those who approve attendance approve or decline it on the Attendance page, never their own,
// and put anyone else on leave at once. The rules live in the database (leave_ask, leave_put, leave_decide,
// leave_cancel); the screens follow his rule of R87: one-line rows with fixed short labels, picks, no helper text.

/// Why, as the picks on the sheet.
const leaveReasons = <String, String>{
  'sick': 'Sick',
  'personal': 'Personal',
  'family': 'Family',
  'out_of_town': 'Out of town',
};

/// The part of a day.
const leaveParts = <String, String>{
  'full': 'Full day',
  'first_half': 'First half',
  'second_half': 'Second half',
};

/// A plain day as OfficeTime.dayOf gives it (midnight UTC), so days compare with today.
DateTime _date(Object? v) {
  final t = DateTime.parse(v as String);
  return DateTime.utc(t.year, t.month, t.day);
}

DateTime _plain(DateTime d) => DateTime.utc(d.year, d.month, d.day);

String _iso(DateTime d) => OfficeTime.isoDay(d);

/// "Wed": the weekday of a plain day.
String _weekday(DateTime day) => DateFormat('EEE').format(day);

/// One leave (table leaves).
class Leave {
  const Leave({
    required this.id,
    required this.staffId,
    required this.fromDay,
    required this.toDay,
    required this.part,
    required this.reason,
    required this.status,
    this.note,
    this.askedBy,
    this.decidedBy,
  });

  factory Leave.fromMap(Map<String, dynamic> m) => Leave(
        id: m['id'] as String,
        staffId: m['staff_id'] as String,
        fromDay: _date(m['from_day']),
        toDay: _date(m['to_day']),
        part: (m['part'] as String?) ?? 'full',
        reason: (m['reason'] as String?) ?? 'personal',
        status: (m['status'] as String?) ?? 'pending',
        note: m['note'] as String?,
        askedBy: m['asked_by'] as String?,
        decidedBy: m['decided_by'] as String?,
      );

  final String id;
  final String staffId;
  final DateTime fromDay;
  final DateTime toDay;

  /// full, first_half, second_half.
  final String part;

  /// sick, personal, family, out_of_town.
  final String reason;

  /// pending, approved, declined, cancelled.
  final String status;
  final String? note;
  final String? askedBy;
  final String? decidedBy;

  bool get pending => status == 'pending';
  bool get approved => status == 'approved';
  int get days => toDay.difference(fromDay).inDays + 1;

  bool covers(DateTime day) {
    final d = _plain(day);
    return !d.isBefore(fromDay) && !d.isAfter(toDay);
  }

  /// "Tue 13 Apr to Wed 14 Apr", "Mon 12 Apr, first half".
  String get dayWords {
    final f = OfficeTime.date(OfficeTime.at(fromDay, 12, 0));
    final halfWords = part == 'first_half' ? ', first half' : (part == 'second_half' ? ', second half' : '');
    if (fromDay == toDay) return '$f$halfWords';
    return '$f to ${OfficeTime.date(OfficeTime.at(toDay, 12, 0))}';
  }

  /// "Tue 13 Apr to Wed 14 Apr · Family".
  String get words => '$dayWords · ${leaveReasons[reason] ?? reason}';
}

/// An approved leave from today on, as everyone reads it (leaves_ahead): the days and the half, never why.
class LeaveAhead {
  const LeaveAhead({required this.staffId, required this.fromDay, required this.toDay, required this.part});

  factory LeaveAhead.fromMap(Map<String, dynamic> m) =>
      LeaveAhead(staffId: m['staff_id'] as String, fromDay: _date(m['from_day']), toDay: _date(m['to_day']), part: (m['part'] as String?) ?? 'full');

  final String staffId;
  final DateTime fromDay;
  final DateTime toDay;
  final String part;
}

/// The On leave words beside a name wherever a person is picked: "On leave until Wed", "On leave Tue 13 Apr", "On
/// leave, first half"; null when the person has no leave from today on.
String? onLeaveWords(List<LeaveAhead> ahead, String? staffId, DateTime now) {
  if (staffId == null) return null;
  final today = OfficeTime.dayOf(now);
  LeaveAhead? next;
  for (final l in ahead) {
    if (l.staffId != staffId || l.toDay.isBefore(today)) continue;
    if (next == null || l.fromDay.isBefore(next.fromDay)) next = l;
  }
  if (next == null) return null;
  final half = next.part == 'first_half' ? ', first half' : (next.part == 'second_half' ? ', second half' : '');
  if (!next.fromDay.isAfter(today)) {
    if (next.toDay == today) return 'On leave today$half';
    final until = OfficeTime.dayDiff(OfficeTime.at(today, 12, 0), OfficeTime.at(next.toDay, 12, 0)) < 7
        ? _weekday(next.toDay)
        : OfficeTime.date(OfficeTime.at(next.toDay, 12, 0));
    return 'On leave until $until';
  }
  return 'On leave ${OfficeTime.date(OfficeTime.at(next.fromDay, 12, 0))}$half';
}

/// On leave on a day (any part of it): [day] by its year, month and day, whichever way it was made.
bool onLeaveOn(List<LeaveAhead> ahead, String? staffId, DateTime day) {
  final d = DateTime.utc(day.year, day.month, day.day);
  return ahead.any((l) => l.staffId == staffId && !l.fromDay.isAfter(d) && !l.toDay.isBefore(d));
}

/// On leave today (any part of it).
bool onLeaveToday(List<LeaveAhead> ahead, String? staffId, DateTime now) {
  final today = OfficeTime.dayOf(now);
  return ahead.any((l) => l.staffId == staffId && !l.fromDay.isAfter(today) && !l.toDay.isBefore(today));
}

/// Before giving work to someone on leave: one warning, then it goes ahead. True to go on.
Future<bool> confirmOnLeave(BuildContext context, {required String name, required String words}) async {
  final go = await showArkaSheet<bool>(
    context,
    builder: (sheet) => ArkaSheet(title: '$name is on leave', subtitle: words.replaceFirst('On leave ', ''), children: [
      const ArkaGap(16),
      ArkaActions(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        ArkaButton('Give anyway', block: true, onPressed: () => Navigator.pop(sheet, true)),
        ArkaButton('Pick someone else', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
      ]),
    ]),
  );
  return go == true;
}

// ------------------------------------------------------------------ reads and actions

class LeaveRepository {
  LeaveRepository(this._db);

  final SupabaseClient _db;

  /// The leaves still open or to come (and the last week's), the person's own or everyone's (row security decides).
  Future<List<Leave>> leaves({required DateTime today}) async {
    final rows = await _db
        .from('leaves')
        .select()
        .inFilter('status', ['pending', 'approved'])
        .gte('to_day', _iso(today.subtract(const Duration(days: 7))))
        .order('from_day')
        .order('asked_at');
    return [for (final r in rows) Leave.fromMap(r)];
  }

  Future<List<LeaveAhead>> ahead() async {
    final rows = await _db.rpc('leaves_ahead');
    return [for (final r in (rows as List)) LeaveAhead.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  Future<Leave> ask({required DateTime from, required DateTime to, required String reason, String part = 'full', String? note}) async {
    final row = await _db.rpc('leave_ask', params: {'p_from': _iso(from), 'p_to': _iso(to), 'p_reason': reason, 'p_part': part, 'p_note': note});
    return Leave.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<Leave> put({required String staffId, required DateTime from, required DateTime to, required String reason, String part = 'full', String? note}) async {
    final row = await _db.rpc('leave_put',
        params: {'p_staff': staffId, 'p_from': _iso(from), 'p_to': _iso(to), 'p_reason': reason, 'p_part': part, 'p_note': note});
    return Leave.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<Leave> decide(String leaveId, {required bool approve}) async {
    final row = await _db.rpc('leave_decide', params: {'p_leave': leaveId, 'p_approve': approve});
    return Leave.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<void> cancel(String leaveId) => _db.rpc('leave_cancel', params: {'p_leave': leaveId});

  /// The visits booked on the days of a leave.
  Future<List<({String leadId, String leadName, DateTime visitAt})>> visits(String leaveId) async {
    final rows = await _db.rpc('leave_visits', params: {'p_leave': leaveId});
    return [
      for (final r in (rows as List))
        (leadId: r['lead_id'] as String, leadName: (r['lead_name'] as String?) ?? '', visitAt: DateTime.parse(r['visit_at'] as String)),
    ];
  }

  /// The database answers with short codes; these are the words people see.
  static String explain(Object error) {
    final text = error is PostgrestException ? error.message : error.toString();
    const words = {
      'date_in_past': 'A leave starts today or later.',
      'leave_too_long': 'That is longer than one request allows. Ask for the rest in a second request.',
      'half_one_day': 'A half day is for one day.',
      'leave_overlaps': 'There is a leave on those days already.',
      'leave_not_pending': 'Someone has decided this leave already, or it is over.',
      'not_allowed': 'Only someone who approves attendance decides a leave, and nobody decides their own.',
      'not_staff': 'This person is not in the team.',
      'invalid_value': 'Pick the days and why.',
    };
    for (final e in words.entries) {
      if (text.contains(e.key)) return e.value;
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final leaveRepositoryProvider = Provider<LeaveRepository>((ref) => LeaveRepository(Supabase.instance.client));

/// The leaves still open or to come, live.
final leavesProvider = FutureProvider<List<Leave>>((ref) async {
  watchLive(ref, {'leaves'});
  await ref.watch(meProvider.future);
  return ref.watch(leaveRepositoryProvider).leaves(today: OfficeTime.dayOf(ref.watch(clockProvider)()));
});

/// Who is on leave from today on, for the On leave tag, live.
final leavesAheadProvider = FutureProvider<List<LeaveAhead>>((ref) async {
  watchLive(ref, {'leaves'});
  await ref.watch(meProvider.future);
  return ref.watch(leaveRepositoryProvider).ahead();
});

// ------------------------------------------------------------------ Ask for leave, Put on leave

/// Ask for leave for yourself, or, with [put], put someone else on leave (those who approve attendance).
Future<void> openLeaveSheet(BuildContext context, {bool put = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showArkaSheet<Leave>(context, builder: (_) => LeaveSheet(put: put));
  if (saved == null || !context.mounted) return;
  messenger.showSnackBar(SnackBar(content: Text(put ? 'On leave: ${saved.dayWords}.' : 'Asked: ${saved.dayWords}. It waits for an approver.')));
  if (put) await showLeaveVisits(context, saved);
}

class LeaveSheet extends ConsumerStatefulWidget {
  const LeaveSheet({super.key, this.put = false, this.initialFrom, this.initialPerson});

  final bool put;

  /// For a screenshot: the day picked and the person picked.
  final DateTime? initialFrom;
  final String? initialPerson;

  @override
  ConsumerState<LeaveSheet> createState() => _LeaveSheetState();
}

class _LeaveSheetState extends ConsumerState<LeaveSheet> {
  DateTime? _from;
  DateTime? _to;
  String _part = 'full';
  String? _reason;
  String? _person;
  bool _busy = false;
  String? _error;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final from = widget.initialFrom;
    _from = from == null ? null : _plain(from);
    _to = _from;
    _person = widget.initialPerson;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool from, required DateTime today}) async {
    // the calendar works in the phone's own days; the sheet keeps plain days (midnight UTC), as OfficeTime does
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final first = from ? today : (_from ?? today);
    final start = (from ? _from : _to) ?? first;
    final picked = await showDatePicker(
      context: context,
      initialDate: local(start.isBefore(first) ? first : start),
      firstDate: local(first),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null || !mounted) return;
    final day = _plain(picked);
    setState(() {
      _error = null;
      if (from) {
        _from = day;
        if (_to == null || _to!.isBefore(day)) _to = day;
      } else {
        _to = day;
      }
      if (_from != _to) _part = 'full';
    });
  }

  Future<void> _save() async {
    final from = _from, to = _to, reason = _reason;
    if (from == null || to == null || reason == null || (widget.put && _person == null)) return;
    final navigator = Navigator.of(context);
    final repo = ref.read(leaveRepositoryProvider);
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = widget.put
          ? await repo.put(staffId: _person!, from: from, to: to, reason: reason, part: _part, note: note)
          : await repo.ask(from: from, to: to, reason: reason, part: _part, note: note);
      ref.invalidate(leavesProvider);
      ref.invalidate(leavesAheadProvider);
      navigator.pop(saved);
    } catch (e) {
      if (mounted) setState(() => _error = LeaveRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = OfficeTime.dayOf(now);
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final people = widget.put ? teamOf(ref.watch(peopleProvider).valueOrNull ?? const <Person>[], except: meId) : const <Person>[];
    String day(DateTime? d) => d == null ? '' : (d == today ? 'Today, ${OfficeTime.date(OfficeTime.at(d, 12, 0))}' : OfficeTime.date(OfficeTime.at(d, 12, 0)));
    final oneDay = _from != null && _from == _to;
    final ready = _from != null && _to != null && _reason != null && (!widget.put || _person != null);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: widget.put ? 'Put on leave' : 'Ask for leave',
        children: [
          if (widget.put) ...[
            const ArkaLabel('Who'),
            ArkaChips(children: [
              for (final p in people)
                ArkaChip(p.name, state: _person == p.id ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() {
                      _person = p.id;
                      _error = null;
                    })),
            ]),
          ],
          const ArkaLabel('Days'),
          ArkaForm(children: [
            ArkaField(label: 'From', value: day(_from), placeholder: 'Pick a day', trailing: const ArkaChevron(), onTap: () => _pick(from: true, today: today)),
            ArkaField(label: 'To', value: day(_to), placeholder: 'Pick a day', trailing: const ArkaChevron(), onTap: () => _pick(from: false, today: today)),
          ]),
          if (oneDay) ...[
            const ArkaLabel('Part'),
            ArkaChips(children: [
              for (final e in leaveParts.entries)
                ArkaChip(e.value, state: _part == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _part = e.key)),
            ]),
          ],
          const ArkaLabel('Why'),
          ArkaChips(children: [
            for (final e in leaveReasons.entries)
              ArkaChip(e.value, state: _reason == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() {
                    _reason = e.key;
                    _error = null;
                  })),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: ArkaTextArea(hint: 'A note, if you like', controller: _note, lines: 1),
          ),
          if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
          const ArkaGap(16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ArkaButton(widget.put ? 'Put on leave' : 'Ask', block: true, onPressed: !ready || _busy ? null : _save),
          ),
        ],
      ),
    );
  }
}

/// After a leave is approved or put: the visits booked on those days, each to open (to move it or give it to someone
/// else from the lead page). Nothing shows when there are none.
Future<void> showLeaveVisits(BuildContext context, Leave leave) async {
  final container = ProviderScope.containerOf(context, listen: false);
  List<({String leadId, String leadName, DateTime visitAt})> visits;
  try {
    visits = await container.read(leaveRepositoryProvider).visits(leave.id);
  } catch (_) {
    return;
  }
  if (visits.isEmpty || !context.mounted) return;
  final now = container.read(clockProvider)();
  final open = await showArkaSheet<String>(
    context,
    builder: (sheet) => ArkaSheet(
      title: visits.length == 1 ? '1 visit on these days' : '${visits.length} visits on these days',
      children: [
        const ArkaGap(12),
        ArkaGroup(children: [
          for (final v in visits)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.blue),
              title: v.leadName,
              subtitle: OfficeTime.when(v.visitAt, now),
              chevron: true,
              onTap: () => Navigator.pop(sheet, v.leadId),
            ),
        ]),
      ],
    ),
  );
  if (open != null && context.mounted) context.push('/leads/$open');
}

// ------------------------------------------------------------------ More, Leave: your own

/// The line under Leave on More: "On leave until Wed", "Waiting: Tue 13 Apr", or "Ask for leave".
String myLeaveLine(List<Leave> mine, DateTime now) {
  final today = OfficeTime.dayOf(now);
  final current = mine.where((l) => l.approved && l.covers(today)).firstOrNull;
  if (current != null) return current.toDay == today ? 'On leave today' : 'On leave until ${_weekday(current.toDay)}';
  final waiting = mine.where((l) => l.pending && !l.toDay.isBefore(today)).firstOrNull;
  if (waiting != null) return 'Waiting: ${waiting.dayWords}';
  final next = mine.where((l) => l.approved && l.fromDay.isAfter(today)).firstOrNull;
  if (next != null) return 'On leave ${next.dayWords}';
  return 'Ask for leave';
}

/// Your leaves to come, with Call off, and Ask for leave.
Future<void> openMyLeave(BuildContext context) => showArkaSheet<void>(context, builder: (_) => const MyLeaveSheet());

class MyLeaveSheet extends ConsumerWidget {
  const MyLeaveSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final today = OfficeTime.dayOf(now);
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final mine = [for (final l in ref.watch(leavesProvider).valueOrNull ?? const <Leave>[]) if (l.staffId == meId && !l.toDay.isBefore(today)) l];
    return ArkaSheet(title: 'Leave', children: [
      const ArkaGap(12),
      if (mine.isNotEmpty)
        ArkaGroup(children: [
          for (final l in mine)
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.calendarCheck, color: l.approved ? ArkaTileColor.green : ArkaTileColor.softGray),
              title: l.dayWords,
              subtitle: leaveReasons[l.reason],
              trailing: ArkaTag(l.approved ? 'Approved' : 'Waiting', status: l.approved ? ArkaStatus.ok : ArkaStatus.wait, small: true),
              onTap: () => _callOff(context, ref, l),
            ),
        ]),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaButton('Ask for leave', block: true, onPressed: () {
          Navigator.pop(context);
          openLeaveSheet(context);
        }),
      ),
    ]);
  }
}

/// Call off a leave (the person, or someone who approves attendance), after a yes.
Future<void> _callOff(BuildContext context, WidgetRef ref, Leave l) async {
  final messenger = ScaffoldMessenger.of(context);
  final go = await showArkaSheet<bool>(
    context,
    builder: (sheet) => ArkaSheet(title: 'Call off this leave?', subtitle: l.words, children: [
      const ArkaGap(16),
      ArkaActions(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        ArkaButton('Call it off', kind: ArkaButtonKind.red, block: true, onPressed: () => Navigator.pop(sheet, true)),
        ArkaButton('Keep it', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
      ]),
    ]),
  );
  if (go != true) return;
  try {
    await ref.read(leaveRepositoryProvider).cancel(l.id);
    ref.invalidate(leavesProvider);
    ref.invalidate(leavesAheadProvider);
    messenger.showSnackBar(const SnackBar(content: Text('Called off.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(LeaveRepository.explain(e))));
  }
}

// ------------------------------------------------------------------ the Attendance page: Leave

/// The Leave part of the Attendance page: the leaves waiting (Approve and Decline for an approver, never their own),
/// those approved from today on, and Put on leave.
class LeaveSection extends ConsumerStatefulWidget {
  const LeaveSection({super.key, this.wide = false});

  final bool wide;

  @override
  ConsumerState<LeaveSection> createState() => _LeaveSectionState();
}

class _LeaveSectionState extends ConsumerState<LeaveSection> {
  final Set<String> _busy = {};

  Future<void> _decide(Leave l, String name, {required bool approve}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(l.id));
    try {
      final saved = await ref.read(leaveRepositoryProvider).decide(l.id, approve: approve);
      ref.invalidate(leavesProvider);
      ref.invalidate(leavesAheadProvider);
      messenger.showSnackBar(SnackBar(content: Text('${approve ? 'Approved' : 'Declined'}: $name, ${l.dayWords}.')));
      if (approve && mounted) await showLeaveVisits(context, saved);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(LeaveRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(l.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = OfficeTime.dayOf(now);
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final approves = rights.contains('attendance.approve');
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final all = ref.watch(leavesProvider).valueOrNull ?? const <Leave>[];
    String nameOf(String id) => people.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? 'Someone';
    final waiting = [for (final l in all) if (l.pending && !l.toDay.isBefore(today)) l];
    final onLeave = [for (final l in all) if (l.approved && !l.toDay.isBefore(today)) l];

    Widget? trailing(Leave l, {bool wrap = false}) {
      if (_busy.contains(l.id)) return const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ArkaColors.tint));
      if (l.staffId == meId) return const ArkaTag('Yours', small: true);
      if (!approves) return const ArkaTag('Waiting', small: true);
      final decline = ArkaButton('Decline', kind: ArkaButtonKind.gray, small: true, onPressed: () => _decide(l, nameOf(l.staffId), approve: false));
      final approve = ArkaButton('Approve', small: true, onPressed: () => _decide(l, nameOf(l.staffId), approve: true));
      // under the request on the phone the two wrap, so a small phone keeps them whole
      return wrap
          ? Wrap(spacing: 8, runSpacing: 6, children: [decline, approve])
          : Row(mainAxisSize: MainAxisSize.min, children: [decline, const SizedBox(width: 8), approve]);
    }

    String line(Leave l) => [leaveReasons[l.reason] ?? l.reason, if ((l.note ?? '').trim().isNotEmpty) l.note!.trim()].join(' · ');
    final put = approves ? ArkaButton('Put on leave', kind: ArkaButtonKind.tint, small: true, onPressed: () => openLeaveSheet(context, put: true)) : null;

    if (widget.wide) {
      return ArkaWinCard(
        title: 'Leave',
        trailing: put,
        children: [
          ArkaRows(children: [
            if (waiting.isEmpty && onLeave.isEmpty) const ArkaRow(title: 'Nobody on leave', minHeight: 44),
            for (final l in waiting)
              ArkaRow(
                leading: PersonAvatar(staffId: l.staffId, name: nameOf(l.staffId), size: ArkaAvatarSize.sm),
                title: '${nameOf(l.staffId)} · ${l.dayWords}',
                subtitle: line(l),
                trailing: trailing(l),
              ),
            for (final l in onLeave)
              ArkaRow(
                leading: PersonAvatar(staffId: l.staffId, name: nameOf(l.staffId), size: ArkaAvatarSize.sm),
                title: '${nameOf(l.staffId)} · ${l.dayWords}',
                subtitle: line(l),
                trailing: ArkaTag(l.covers(today) ? 'On leave' : 'Approved', status: l.covers(today) ? ArkaStatus.out : ArkaStatus.ok, small: true),
                onTap: approves || l.staffId == meId ? () => _callOff(context, ref, l) : null,
              ),
          ]),
        ],
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Leave', trailing: put),
      ArkaGroup(children: [
        if (waiting.isEmpty && onLeave.isEmpty) const ArkaCell(title: 'Nobody on leave'),
        for (final l in waiting)
          ArkaCell(
            leading: PersonAvatar(staffId: l.staffId, name: nameOf(l.staffId)),
            title: nameOf(l.staffId),
            subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${l.dayWords} · ${line(l)}', style: ArkaType.sub),
              if (approves && l.staffId != meId) ...[const SizedBox(height: 8), trailing(l, wrap: true)!],
            ]),
            trailing: approves && l.staffId != meId ? null : trailing(l),
          ),
        for (final l in onLeave)
          ArkaCell(
            leading: PersonAvatar(staffId: l.staffId, name: nameOf(l.staffId)),
            title: nameOf(l.staffId),
            subtitle: '${l.dayWords} · ${line(l)}',
            trailing: ArkaTag(l.covers(today) ? 'On leave' : 'Approved', status: l.covers(today) ? ArkaStatus.out : ArkaStatus.ok, small: true),
            onTap: approves || l.staffId == meId ? () => _callOff(context, ref, l) : null,
          ),
      ]),
    ]);
  }
}
