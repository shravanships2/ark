import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import '../leads/roof_design.dart';
import '../people/people_repository.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_time.dart';
import 'tech_survey.dart';
import 'my_day_widgets.dart';

/// A technical site check, for the installation team: who and where (the phone to copy), what the
/// executive asked, the survey's measurements, the time and its moves, and the result: Feasible, Feasible
/// with changes, Not feasible, or Couldn't check with a new time (site_check_move, site_check_record).
class SiteCheckScreen extends ConsumerWidget {
  const SiteCheckScreen({super.key, required this.checkId});

  final String checkId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() async {
      ref.invalidate(siteCheckProvider(checkId));
      try {
        await ref.read(siteCheckProvider(checkId).future);
      } catch (_) {
        // the screen shows the error itself
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Technical check'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ref.watch(siteCheckProvider(checkId)).when(
              loading: () => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [ListMessage(icon: Icons.roofing, text: 'Opening the technical check')],
              ),
              error: (e, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [Note(icon: Icons.wifi_off_rounded, text: MyDayRepository.explain(e), gold: true)],
              ),
              data: (v) => _CheckBody(view: v),
            ),
      ),
    );
  }
}

/// What has to change, the picks the spec names; his own words go in the box under them.
const List<String> _changePicks = [
  'Structure height',
  'Extra legs or bracing',
  'Panel layout or count',
  'Cable route',
  'Wiring or load',
];

const List<String> _couldntPicks = ['Nobody home', 'No roof access', 'Rain'];

class _CheckBody extends ConsumerStatefulWidget {
  const _CheckBody({required this.view});

  final SiteCheckView view;

  @override
  ConsumerState<_CheckBody> createState() => _CheckBodyState();
}

class _CheckBodyState extends ConsumerState<_CheckBody> {
  final _words = TextEditingController();
  String _result = 'feasible';
  bool _couldnt = false;
  final Set<String> _changes = {};
  final Set<String> _why = {};
  DateTime? _newAt;
  bool _busy = false;
  bool _locating = false;
  String? _error;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String get _typed => _words.text.trim();

  /// The phone's place at the site, when it gives one. Windows PCs and a refused or slow fix save without it.
  Future<({double lat, double lng})?> _place() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final p = await currentPosition();
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final check = widget.view.check;
    final asker = widget.view.names[check.askedBy] ?? 'The executive';
    final String result;
    String? changes;
    String? note;
    DateTime? newAt;
    if (_couldnt) {
      result = 'couldnt_check';
      note = [for (final p in _couldntPicks) if (_why.contains(p)) p, if (_typed.isNotEmpty) _typed].join('. ');
      if (note.isEmpty) {
        _fail("Say why you couldn't check.");
        return;
      }
      if (_newAt == null) {
        _fail('Pick the new date and time.');
        return;
      }
      newAt = _newAt;
    } else if (_result == 'feasible_with_changes') {
      result = _result;
      final picked = [for (final p in _changePicks) if (_changes.contains(p)) p];
      changes = [if (picked.isNotEmpty) picked.join(', '), if (_typed.isNotEmpty) _typed].join('. ');
      if (changes.isEmpty) {
        _fail('Say what has to change.');
        return;
      }
    } else if (_result == 'not_feasible') {
      result = _result;
      if (_typed.isEmpty) {
        _fail('Write why it is not feasible.');
        return;
      }
      note = _typed;
    } else {
      result = 'feasible';
      note = _typed.isEmpty ? null : _typed;
    }
    final repo = ref.read(myDayRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    // Only the installer's own phone marks where the site is; someone saving for him from the office does not.
    final atSite = ref.read(meProvider).valueOrNull?.id == check.installerId;
    setState(() {
      _busy = true;
      _locating = atSite;
      _error = null;
    });
    final place = atSite ? await _place() : null;
    if (mounted) setState(() => _locating = false);
    try {
      await repo.recordCheck(check.id,
          result: result, changes: changes, note: note, newAt: newAt, lat: place?.lat, lng: place?.lng);
      container.invalidate(siteCheckProvider(check.id));
      container.invalidate(myDayProvider);
      messenger.showSnackBar(SnackBar(
        content: Text(result == 'couldnt_check'
            ? 'Saved. The check moves to ${OfficeTime.dateTime(newAt!)}; $asker is told.'
            : 'Saved: ${checkResultWords[result]}. $asker gets the result with a push.'),
      ));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _couldnt = false;
        _newAt = null;
        _why.clear();
        _changes.clear();
        _words.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = MyDayRepository.explain(e);
      });
    }
  }

  void _fail(String words) => setState(() => _error = words);

  Future<void> _pickNewAt() async {
    final now = DateTime.now();
    final picked = await pickOfficeDateTime(context,
        initial: _newAt ?? OfficeTime.daysLater(now, 1, 11, 0), help: 'The new day for the check');
    if (picked != null && mounted) setState(() => _newAt = picked);
  }

  Future<void> _move(bool isInstaller) async {
    final check = widget.view.check;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final other = isInstaller ? (widget.view.names[check.askedBy] ?? 'The executive') : (widget.view.names[check.installerId] ?? 'The installer');
    final moved = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ArkaColors.bg,
      builder: (sheet) => _MoveSheet(check: check, reasonRequired: isInstaller),
    );
    if (moved == null) return;
    container.invalidate(siteCheckProvider(check.id));
    container.invalidate(myDayProvider);
    messenger.showSnackBar(SnackBar(content: Text('Moved to ${OfficeTime.dateTime(moved)}. $other is told.')));
  }

  Future<void> _copy(String text, String what) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text('Copied $what.')));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final c = v.check;
    final lead = v.lead;
    final now = DateTime.now();
    final asker = v.names[c.askedBy] ?? 'The executive';
    final installer = v.names[c.installerId] ?? 'the installer';
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final isInstaller = me?.id == c.installerId;
    final canRecord = isInstaller || rights.contains('leads.all');

    final headerLine = <InlineSpan>[
      TextSpan(text: 'Asked by $asker'),
      if (lead?.area != null) TextSpan(text: ' · ${lead!.area}'),
      if (lead?.suggestedKw != null) TextSpan(text: ' · about ${number(lead!.suggestedKw!)} kW'),
      if (lead?.payWay != null) ...[const TextSpan(text: '  ·  '), ...leadMarks(payWay: lead!.payWay)],
    ];
    final house = lead == null
        ? const <String>[]
        : [
            if (lead.roofType != null) roofWords[lead.roofType] ?? humanize(lead.roofType!),
            if (lead.floors != null) lead.floors == 1 ? '1 floor' : '${lead.floors} floors',
            if (lead.discom != null) lead.discom!,
            if (lead.sanctionedKw != null) '${number(lead.sanctionedKw!)} kW sanctioned',
            if (lead.phase != null) '${lead.phase} phase',
          ];
    final surveyLines = v.survey?.lines ?? const <String>[];

    return WideList(
      bottom: 40,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(children: [
            Initials(asker, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(lead?.name ?? 'Technical check',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: ArkaColors.ink)),
                const SizedBox(height: 2),
                Text.rich(TextSpan(children: headerLine), style: const TextStyle(fontSize: 13, height: 1.35, color: ArkaColors.ink2)),
              ]),
            ),
          ]),
        ),
        if (c.status == 'cancelled')
          const Note(icon: Icons.block, text: 'This check was called off: the lead was closed or the check was cancelled.', gold: true),
        if (lead == null)
          const Note(icon: Icons.info_outline, text: 'The lead could not be opened. Ask the executive for the address.', gold: true)
        else
          Group(children: [
            Cell(
              icon: Icons.place_outlined,
              title: lead.address ?? lead.area ?? 'No address on the lead yet',
              subtitle: lead.address != null && lead.area != null ? lead.area : null,
              trailing: lead.address == null ? null : const Icon(Icons.content_copy, size: 18, color: ArkaColors.tint),
              onTap: lead.address == null ? null : () => _copy(lead.address!, 'the address'),
            ),
            for (final p in lead.phones)
              Cell(
                icon: Icons.phone_outlined,
                title: _phoneText(p),
                subtitle: p == lead.phones.first ? 'Copy it to call ${lead.name}' : 'Another number',
                trailing: const Icon(Icons.content_copy, size: 18, color: ArkaColors.tint),
                onTap: () => _copy(p, _phoneText(p)),
              ),
            if (lead.secondContactPhone != null)
              Cell(
                icon: Icons.person_outline,
                title: '${lead.secondContactName ?? 'Second contact'}: ${_phoneText(lead.secondContactPhone!)}',
                subtitle: 'Also answers the phone',
                trailing: const Icon(Icons.content_copy, size: 18, color: ArkaColors.tint),
                onTap: () => _copy(lead.secondContactPhone!, _phoneText(lead.secondContactPhone!)),
              ),
          ]),
        DayLabel('What $asker asked'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('What to check', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
            if (c.what.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final w in c.what) Pill(checkWhatWords[w] ?? humanize(w), fg: ArkaColors.out, bg: ArkaColors.outBg),
                ]),
              ),
            if (c.note != null) Quote(c.note!),
            if (house.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('The house: ${house.join(', ')}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                c.photos.isEmpty
                    ? 'No survey photos sent with it'
                    : '${c.photos.length} survey ${c.photos.length == 1 ? 'photo' : 'photos'} sent with it; they open once Drive is connected',
                style: const TextStyle(fontSize: 13, color: ArkaColors.ink2),
              ),
            ),
          ]),
        ),
        if (surveyLines.isNotEmpty) ...[
          DayLabel('From the survey${v.survey?.doneAt == null ? '' : ', ${OfficeTime.date(v.survey!.doneAt!)}'}'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final line in surveyLines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(line, style: const TextStyle(fontSize: 14, height: 1.35, color: ArkaColors.ink)),
                ),
              if (v.survey?.notes != null) Quote(v.survey!.notes!),
            ]),
          ),
        ],
        const DayLabel('When'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(OfficeTime.dateTime(c.checkAt),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
              ),
              if (c.isOpen)
                TextButton(onPressed: _busy ? null : () => _move(isInstaller), child: const Text('Change')),
            ]),
            if (c.isOpen && c.checkAt.isBefore(now))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(OfficeTime.lateBy(c.checkAt, now),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.late)),
              ),
            const SizedBox(height: 8),
            _Line(at: c.askedAt, now: now, text: 'Asked by $asker, for $installer'),
            if (c.reachedAt != null && c.isOpen) _Line(at: c.reachedAt!, now: now, text: "Went to the site, couldn't check; new time set"),
            if (c.reachedAt != null && !c.isOpen) _Line(at: c.reachedAt!, now: now, text: 'Reached the site'),
            if (c.doneAt != null) _Line(at: c.doneAt!, now: now, text: 'Result saved by $installer'),
          ]),
        ),
        if (!c.isOpen && c.result != null) _Result(check: c),
        // Build 16 (Step 2 D): the survey's visit and its guided form, for its technician
        if (c.isOpen && canRecord) ...[
          const SizedBox(height: 12),
          // request R95: the roof plan of this survey, made in SuryaX with the lead's details filled in
          RoofDesignSection(leadId: c.leadId, customer: lead?.name, surveyor: true),
          TechSurveySteps(check: c, lat: lead?.lat, lng: lead?.lng, onChanged: () => ref.invalidate(siteCheckProvider(c.id))),
          TechSurveyForm(check: c, onChanged: () => ref.invalidate(siteCheckProvider(c.id))),
        ],
        if (c.isOpen && !canRecord)
          Note(icon: Icons.info_outline, text: 'Only $installer, or someone who sees all leads, records the result.'),
        if (c.isOpen && canRecord) ..._form(asker),
      ],
    );
  }

  List<Widget> _form(String asker) {
    final newAt = _newAt;
    final String label;
    if (_busy) {
      label = _locating ? 'Saving, finding your place' : 'Saving';
    } else if (_couldnt) {
      label = newAt == null ? "Save, couldn't check" : "Save, couldn't check, next ${OfficeTime.dateTime(newAt)}";
    } else {
      label = 'Save, ${(checkResultWords[_result] ?? '').toLowerCase()}';
    }
    return [
      const DayLabel('Result'),
      Seg<String>(
        items: const [
          ('feasible', 'Feasible', null),
          ('feasible_with_changes', 'With changes', null),
          ('not_feasible', 'Not feasible', null),
        ],
        selected: _couldnt ? '' : _result,
        onSelect: (r) => setState(() {
          _result = r;
          _couldnt = false;
          _error = null;
        }),
      ),
      if (!_couldnt && _result == 'feasible_with_changes') ...[
        const DayLabel('What has to change'),
        ChipWrap(children: [
          for (final p in _changePicks)
            PickChip(
              label: p,
              selected: _changes.contains(p),
              onTap: () => setState(() => _changes.contains(p) ? _changes.remove(p) : _changes.add(p)),
            ),
        ]),
        const SizedBox(height: 10),
        NoteBox(controller: _words, hint: 'In your words: back legs about 10 ft, 8 panels fit there, not 10', lines: 4),
      ],
      if (!_couldnt && _result == 'feasible') ...[
        const DayLabel('What you found'),
        NoteBox(controller: _words, hint: 'Slab is sound, no cracks below', lines: 3),
      ],
      if (!_couldnt && _result == 'not_feasible') ...[
        const DayLabel('Why it is not feasible'),
        NoteBox(controller: _words, hint: 'Tin shed cannot take the structure', lines: 3),
      ],
      const SizedBox(height: 16),
      Group(children: [
        Cell(
          icon: Icons.event_busy_outlined,
          tile: _couldnt ? ArkaColors.goldSoft : ArkaColors.mint,
          iconColor: _couldnt ? ArkaColors.goldInk : ArkaColors.tintDark,
          title: "Couldn't check today",
          subtitle: 'Nobody home, no roof access or rain: pick a new date',
          trailing: Icon(_couldnt ? Icons.check_circle : Icons.chevron_right,
              color: _couldnt ? ArkaColors.tint : const Color(0xFFC7C7CC)),
          onTap: () => setState(() {
            _couldnt = !_couldnt;
            _error = null;
          }),
        ),
      ]),
      if (_couldnt) ...[
        const DayLabel('Why'),
        ChipWrap(children: [
          for (final p in _couldntPicks)
            PickChip(
              label: p,
              selected: _why.contains(p),
              onTap: () => setState(() => _why.contains(p) ? _why.remove(p) : _why.add(p)),
            ),
        ]),
        const SizedBox(height: 10),
        NoteBox(controller: _words, hint: 'In your words', lines: 2),
        const DayLabel('New date and time'),
        WhenField(
          text: newAt == null ? 'Pick the new date and time' : OfficeTime.dateTime(newAt),
          onTap: _pickNewAt,
        ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Text(_error!, style: const TextStyle(fontSize: 13, color: ArkaColors.late, fontWeight: FontWeight.w600)),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      Caption(_couldnt
          ? '$asker is told the new time. Saving also saves where you are, as you reached the site.'
          : '$asker gets the result with a push, and updates the requirement and the quote from it, with your note '
              'beside the line. Saving also saves where you are, as you reached the site.'),
    ];
  }
}

/// One line on the check's story: when, and what happened.
class _Line extends StatelessWidget {
  const _Line({required this.at, required this.now, required this.text});

  final DateTime at;
  final DateTime now;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 118,
          child: Text(OfficeTime.whenCapital(at, now), style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
        ),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: ArkaColors.ink))),
      ]),
    );
  }
}

/// The result once saved.
class _Result extends StatelessWidget {
  const _Result({required this.check});

  final SiteCheck check;

  @override
  Widget build(BuildContext context) {
    final c = check;
    final color = switch (c.result) {
      'feasible' => ArkaColors.ok,
      'feasible_with_changes' => ArkaColors.cust,
      'not_feasible' => ArkaColors.late,
      _ => ArkaColors.ink,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const DayLabel('Result'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(checkResultWords[c.result] ?? humanize(c.result ?? ''),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: color)),
          if (c.changes != null) ...[
            const SizedBox(height: 8),
            const Text('What has to change', style: TextStyle(fontSize: 13, color: ArkaColors.ink2)),
            Quote(c.changes!),
          ],
          if (c.resultNote != null) ...[
            const SizedBox(height: 8),
            Text(c.result == 'not_feasible' ? 'Why' : 'What was found', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
            Quote(c.resultNote!),
          ],
          if (c.resultPhotos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('${c.resultPhotos.length} ${c.resultPhotos.length == 1 ? 'photo' : 'photos'} with the result',
                  style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
            ),
        ]),
      ),
    ]);
  }
}

/// A new time for the check, with the reason (the installer must give one; the other side is told).
class _MoveSheet extends ConsumerStatefulWidget {
  const _MoveSheet({required this.check, required this.reasonRequired});

  final SiteCheck check;
  final bool reasonRequired;

  @override
  ConsumerState<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends ConsumerState<_MoveSheet> {
  static const _picks = ['Installing at another site', 'Customer asked for another time', 'Material or team not free'];

  final _reason = TextEditingController();
  late DateTime _at = widget.check.checkAt.isAfter(DateTime.now())
      ? widget.check.checkAt
      : OfficeTime.daysLater(DateTime.now(), 1, 11, 0);
  String? _pick;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await pickOfficeDateTime(context, initial: _at, help: 'The new day for the check');
    if (picked != null && mounted) setState(() => _at = picked);
  }

  Future<void> _save() async {
    final reason = [if (_pick != null) _pick!, if (_reason.text.trim().isNotEmpty) _reason.text.trim()].join('. ');
    if (widget.reasonRequired && reason.isEmpty) {
      setState(() => _error = 'Write the reason; the executive sees it.');
      return;
    }
    if (_at == widget.check.checkAt) {
      setState(() => _error = 'Pick a new day or time.');
      return;
    }
    final repo = ref.read(myDayRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.moveCheck(widget.check.id, _at, reason.isEmpty ? null : reason);
      if (!mounted) return;
      Navigator.pop(context, _at);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = MyDayRepository.explain(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: myDayMaxWidth),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Text('Move the technical check',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Text('Now ${OfficeTime.dateTime(widget.check.checkAt)}',
                    style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
              const DayLabel('New date and time'),
              WhenField(text: OfficeTime.dateTime(_at), onTap: _pickTime),
              DayLabel(widget.reasonRequired ? 'The reason' : 'The reason, if you like'),
              ChipWrap(children: [
                for (final p in _picks)
                  PickChip(label: p, selected: _pick == p, onTap: () => setState(() => _pick = _pick == p ? null : p)),
              ]),
              const SizedBox(height: 10),
              NoteBox(controller: _reason, hint: 'In your words', lines: 2),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Text(_error!, style: const TextStyle(fontSize: 13, color: ArkaColors.late, fontWeight: FontWeight.w600)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Saving' : 'Move to ${OfficeTime.dateTime(_at)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 9837010006 as "98370 10006".
String _phoneText(String p) => p.length == 10 ? '${p.substring(0, 5)} ${p.substring(5)}' : p;
