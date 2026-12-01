import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/tokens.dart';
import '../../core/ui/arka_ui.dart' show ArkaSegment, ArkaSegmented;
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/leave.dart' show LeaveAhead, confirmOnLeave, leavesAheadProvider, onLeaveOn;
import '../people/people_repository.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Book a visit, or move the open one: the day, the slot, the exact time if the customer gave one, and the
/// executive, with who is busy when. Those who assign book for anyone (or pick the executive later); an
/// executive books and moves only his own. More than the comfortable number in a slot stays Tentative
/// until the executive accepts it. Calls survey_book, survey_move or survey_cancel. Returns true when done.
class BookVisitPage extends ConsumerStatefulWidget {
  const BookVisitPage({super.key, required this.page, this.booking, this.byCustomer = true});

  final LeadPage page;

  /// The open visit to move; null books a new one.
  final VisitBooking? booking;

  /// Build 16 (F1): who asked for the move, picked first: the customer (Another time on the visit) or us.
  final bool byCustomer;

  @override
  ConsumerState<BookVisitPage> createState() => _BookVisitPageState();
}

class _BookVisitPageState extends ConsumerState<BookVisitPage> {
  late DateTime _day;
  late String _slot;
  TimeOfDay? _time;
  String? _exec;
  final _reason = TextEditingController();
  late String _by = widget.byCustomer ? 'customer' : 'us';
  List<VisitBooking> _dayVisits = const [];
  bool _loadingDay = true;
  bool _busy = false;
  String? _error;

  bool get _moving => widget.booking != null;

  @override
  void initState() {
    super.initState();
    final b = widget.booking;
    if (b != null) {
      _day = b.day;
      _slot = b.slot;
      final t = b.time;
      _time = t == null ? null : TimeOfDay(hour: t.hour, minute: t.minute);
      _exec = b.executiveId;
    } else {
      _day = OfficeTime.nextWorkingDay(OfficeTime.today());
      _slot = 'morning';
      final rights = LeadRights(ref.read(myRightsProvider).valueOrNull ?? const <String>{});
      _exec = rights.canAssign ? null : ref.read(meProvider).valueOrNull?.id;
    }
    _loadDay();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadDay() async {
    final day = _day;
    try {
      final visits = await ref.read(leadsRepositoryProvider).visitsOn(day);
      if (!mounted || day != _day) return;
      setState(() {
        _dayVisits = visits;
        _loadingDay = false;
      });
    } catch (_) {
      if (mounted && day == _day) {
        setState(() {
          _dayVisits = const [];
          _loadingDay = false;
        });
      }
    }
  }

  void _setDay(DateTime d) {
    setState(() {
      _day = d;
      _loadingDay = true;
      _dayVisits = const [];
    });
    _loadDay();
  }

  Future<void> _pickDay() async {
    final d = await pickDay(context, initial: _day);
    if (d != null && mounted) _setDay(d);
  }

  Future<void> _pickTime(CrmSettings settings) async {
    final start = settings.slotStart(_slot);
    final t = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay(hour: start.hour, minute: start.minute));
    if (t != null && mounted) setState(() => _time = t);
  }

  String? get _timeText => _time == null ? null : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}';

  Future<void> _save({required bool confirm, required StaffDirectory staff}) async {
    if (_busy) return;
    if (_day.isBefore(OfficeTime.today())) {
      setState(() => _error = 'That day has passed. Pick today or a later day.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final reason = _reason.text.trim();
      final b = _moving
          ? await repo.visitMove(widget.booking!.id, _day, _slot, time: _timeText, executive: _exec, reason: reason.isEmpty ? null : reason, by: _by)
          : await repo.bookVisit(widget.page.lead.id, _day, _slot, time: _timeText, executive: _exec, confirm: confirm);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      final who = staff.nameOf(b.executiveId);
      final when = '${OfficeTime.dayAndTime(b.visitAt)}${b.exactTime == null ? ', ${LeadWords.of(LeadWords.slots, b.slot).toLowerCase()}' : ''}';
      final words = b.executiveId == null
          ? 'Visit ${_moving ? 'moved to' : 'booked for'} $when. Pick the executive${b.assignBy == null ? '' : ' by ${OfficeTime.dayAndTime(b.assignBy!)}'}.'
          : b.status == 'pencilled'
              ? 'Tentative: held for $who on $when, not confirmed yet. ${b.overCap ? '$who accepts it on his phone.' : 'Confirm it with him.'}'
              : 'Visit with $who, $when.';
      messenger.showSnackBar(SnackBar(content: Text(words)));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _callOff() async {
    final booking = widget.booking;
    if (booking == null || _busy) return;
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final reason = await askReason(context, title: 'Call the visit off?', hint: 'Why: the customer asked, no executive free', action: 'Call it off');
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      await repo.cancelVisit(booking.id, reason);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Visit called off. Its tasks are cancelled.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final today = OfficeTime.today();
    final days = [for (var i = 0; i < 10; i++) DateTime(today.year, today.month, today.day + i)];
    final picked = days.every((d) => d != _day);

    // Who can go: everyone in the sales team for those who assign; an executive only himself.
    final execs = rights.canAssign ? staff.executives : [for (final p in staff.people) if (p.id == meId) p];
    final others = [for (final v in _dayVisits) if (v.id != widget.booking?.id && v.takesTheSlot) v];
    int load(String id) => others.where((v) => v.executiveId == id && v.slot == _slot).length;
    String? suggested;
    if (rights.canAssign && execs.length > 1) {
      final sorted = [...execs]..sort((a, b) {
          final c = load(a.id).compareTo(load(b.id));
          return c != 0 ? c : others.where((v) => v.executiveId == a.id).length.compareTo(others.where((v) => v.executiveId == b.id).length);
        });
      suggested = sorted.first.id;
    }
    final chosen = staff.byId(_exec);
    final ahead = ref.watch(leavesAheadProvider).valueOrNull ?? const <LeaveAhead>[];
    final chosenName = _exec == meId ? 'you' : (chosen?.name ?? 'them');

    return Scaffold(
      appBar: AppBar(title: Text(_moving ? 'Move the visit' : 'Book a visit')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(lead.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text(
                [if ((lead.area ?? '').isNotEmpty) lead.area!, if ((lead.wants ?? '').isNotEmpty) lead.wants!].join(' · '),
                style: const TextStyle(fontSize: 14, color: ArkaColors.ink2),
              ),
            ),
            if (_moving)
              Note(
                icon: Icons.info_outline,
                text: 'Now: ${OfficeTime.dayAndTime(widget.booking!.visitAt)}, with ${staff.nameOf(widget.booking!.executiveId, nobody: 'no executive yet')}.',
              ),
            const SectionLabel('Day'),
            ChipLine(children: [
              for (final d in days)
                ArkaChip(
                  label: d == today ? 'Today' : (OfficeTime.daysBetween(today, d) == 1 ? 'Tomorrow' : DateFormat('EEE d').format(d)),
                  selected: d == _day,
                  onTap: () => _setDay(d),
                ),
              ArkaChip(label: picked ? OfficeTime.date(_day) : 'Pick a day', selected: picked, onTap: _pickDay),
            ]),
            const SectionLabel('Slot'),
            OneOf<String>(
              options: {for (final s in LeadWords.slots.keys) s: '${LeadWords.slots[s]}, ${settings.slotHours(s)}'},
              value: _slot,
              onChanged: (v) => setState(() => _slot = v ?? _slot),
            ),
            const SectionLabel('Exact time, if the customer gave one'),
            PickedField(
              icon: Icons.schedule,
              text: _time == null ? 'No exact time: the start of the slot' : OfficeTime.clock(DateTime(2000, 1, 1, _time!.hour, _time!.minute)),
              action: _time == null ? 'Set' : 'Change',
              onTap: () => _pickTime(settings),
            ),
            if (_time != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Align(alignment: Alignment.centerLeft, child: RowAction('No exact time', onPressed: () => setState(() => _time = null))),
              ),
            SectionLabel('Who goes, ${DateFormat('EEE d MMM').format(_day)}, ${LeadWords.of(LeadWords.slots, _slot).toLowerCase()}'),
            if (_loadingDay) const LinearProgressIndicator(minHeight: 2),
            Group(children: [
              for (final p in execs)
                _ExecRow(
                  person: p,
                  isMe: p.id == meId,
                  on: _exec == p.id,
                  suggested: p.id == suggested,
                  inSlot: load(p.id),
                  perSlot: settings.visitsPerSlot,
                  visits: [for (final v in others) if (v.executiveId == p.id) v]..sort((a, b) => a.visitAt.compareTo(b.visitAt)),
                  onLeave: onLeaveOn(ahead, p.id, _day),
                  onTap: () async {
                    // Build 20: on leave that day: one warning, then it goes ahead
                    if (onLeaveOn(ahead, p.id, _day) && !await confirmOnLeave(context, name: p.name, words: 'On leave ${DateFormat('EEE d MMM').format(_day)}')) return;
                    if (mounted) setState(() => _exec = p.id);
                  },
                ),
              if (rights.canAssign)
                _ExecRow(
                  person: null,
                  isMe: false,
                  on: _exec == null,
                  suggested: false,
                  inSlot: 0,
                  perSlot: settings.visitsPerSlot,
                  visits: const [],
                  onTap: () => setState(() => _exec = null),
                ),
            ]),
            if (!rights.canAssign) const Caption('You book visits for yourself. Anjali and Shravan give visits to someone else.'),
            if (_moving) ...[
              const SectionLabel('Who asked for it'),
              ArkaSegmented<String>(
                items: const [ArkaSegment('customer', 'The customer'), ArkaSegment('us', 'Us')],
                selected: _by,
                onSelect: (v) => setState(() => _by = v),
              ),
              const Caption('Moves by the customer and by us are counted apart. Two by the customer show as a risk on the lead.'),
              const SectionLabel('Why it moved'),
              FormBox(controller: _reason, hint: "At the customer's request, on the call before the visit", lines: 2),
              if (rights.canAssign || widget.booking!.executiveId == meId)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: ArkaColors.late),
                      onPressed: _busy ? null : _callOff,
                      child: const Text('Call the visit off'),
                    ),
                  ),
                ),
            ],
            const Caption('After booking, Arka offers the documents list on WhatsApp, so the customer has them ready by the visit.'),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(
        label: _moving
            ? 'Move the visit'
            : (_exec == null ? 'Book, pick the executive later' : 'Confirm with $chosenName'),
        busy: _busy,
        onPressed: () => _save(confirm: true, staff: staff),
        secondary: !_moving && _exec != null ? QuietButton(label: 'Keep it tentative', onPressed: _busy ? null : () => _save(confirm: false, staff: staff)) : null,
      ),
    );
  }
}

/// One executive on the booking page: how many visits he has in the slot, and that day's visits.
class _ExecRow extends StatelessWidget {
  const _ExecRow({
    required this.person,
    required this.isMe,
    required this.on,
    required this.suggested,
    required this.inSlot,
    required this.perSlot,
    required this.visits,
    required this.onTap,
    this.onLeave = false,
  });

  /// Null: nobody yet, the executive is picked later.
  final StaffMember? person;

  /// Build 20: on leave on the visit's day.
  final bool onLeave;
  final bool isMe;
  final bool on;
  final bool suggested;
  final int inSlot;
  final int perSlot;
  final List<VisitBooking> visits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = person;
    final full = inSlot >= perSlot;
    final words = p == null
        ? 'The visit waits on the board; pick the executive by the deadline'
        : onLeave
            ? 'On leave this day'
            : full
            ? '$inSlot in this slot already. One more is allowed: ${isMe ? 'you accept' : 'he accepts'} it on the phone.'
            : (inSlot == 0 ? 'Free in this slot' : '$inSlot in this slot, room for ${perSlot - inSlot} more');
    return Material(
      color: on ? const Color(0xFFF2F8F2) : ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: on ? ArkaColors.tint : ArkaColors.ink3),
            const SizedBox(width: 12),
            if (p != null) ...[Initials(p.name, size: 30), const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(p == null ? 'Nobody yet, pick later' : (isMe ? '${p.name} (you)' : p.name),
                        style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
                  ),
                  if (suggested) const Pill('Suggested', fg: ArkaColors.goldInk, bg: ArkaColors.goldSoft),
                ]),
                Padding(padding: const EdgeInsets.only(top: 2), child: SubLine(words, color: full || onLeave ? ArkaColors.cust : ArkaColors.ink2)),
                for (final v in visits)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: SubLine(
                      '${OfficeTime.clock(OfficeTime.wall(v.visitAt))}  ${v.leadName ?? 'A visit'}${(v.area ?? '').isNotEmpty ? ', ${v.area}' : ''}'
                      '${v.status == 'pencilled' ? ', tentative' : ''}',
                      color: ArkaColors.ink,
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
