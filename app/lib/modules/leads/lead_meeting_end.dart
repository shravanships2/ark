import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import '../people/people_repository.dart' show myRightsProvider;
import '../quotes/quote_repository.dart' show quoteDueTimesProvider;
import '../quotes/quote_widgets.dart' show DueTiles, dueWords;
import 'lead_actions.dart';
import 'lead_page_details.dart' show ConnectionGroup;
import 'lead_page_parts.dart' show LeadView;
import 'lead_widgets.dart' show FormWidth, pickDayAndTime;
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'survey_page.dart' show surveyPhotoPath;

/// What follows the end of a meeting, done by the opener once the page is closed (openMeetingEnd).
typedef MeetingNext = ({bool close, String? quote, bool survey, bool booked, String words});

/// How many must photos a group has and wants.
int photosHave(Map<String, List<String>> photos) =>
    MeetingWords.photoMusts.entries.fold(0, (n, e) => n + (photos[e.key]?.length ?? 0).clamp(0, e.value));

int get photosWanted => MeetingWords.photoMusts.values.fold(0, (n, w) => n + w);

/// The day a customer who needs time decides on: this week (its Saturday), in 15 days, or the day picked.
DateTime? decidesDay(String? pick, DateTime today, DateTime? picked) => switch (pick) {
      'week' => today.add(Duration(days: (DateTime.saturday - today.weekday) % 7)),
      'fortnight' => today.add(const Duration(days: 15)),
      'pick' => picked,
      _ => null,
    };

/// Build 16 (F2, solution sections 6 and 15): End the meeting. The two musts first, the requirement and
/// the photos (house front, the roof from two corners, the meter; Arka's camera only), with the one way
/// out, "The customer did not allow photos" and its reason; then how ready the customer is, and what comes
/// next: the quote (I make it, the office makes it, make it now), a technical survey, booked, or not
/// interested. End the meeting stays closed until the musts are in, unless the lead is not interested.
class MeetingEndPage extends ConsumerStatefulWidget {
  const MeetingEndPage({super.key, required this.leadId, required this.bookingId});

  final String leadId;
  final String bookingId;

  @override
  ConsumerState<MeetingEndPage> createState() => _MeetingEndPageState();
}

class _MeetingEndPageState extends ConsumerState<MeetingEndPage> {
  final Map<String, List<String>> _photos = {};
  String? _taking;
  String? _noPhotos;
  final _noPhotosWords = TextEditingController();
  String? _ready;
  String? _decides;
  DateTime? _picked;
  bool _quote = true;
  String _quoteBy = 'me';
  final _quoteNote = TextEditingController();
  final _budget = TextEditingController();
  bool _urgent = false;
  // Build 17 (request R53): when his own quote is due, and the office's hours
  String _ownDue = 'default';
  DateTime? _ownPicked;
  int _hours = 24;
  String _sendBy = 'asker';
  bool _survey = false;
  bool _booked = false;
  bool _close = false;
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _noPhotosWords.dispose();
    _quoteNote.dispose();
    _budget.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _photosDone =>
      (_noPhotos != null && (_noPhotos != 'other' || _noPhotosWords.text.trim().isNotEmpty)) || photosHave(_photos) >= photosWanted;

  Future<void> _take(String group) async {
    if (_taking != null) return;
    setState(() {
      _taking = group;
      _error = null;
    });
    try {
      final jpeg = await pickPhoto(camera: canTakePhoto);
      if (jpeg == null) return;
      final stored = await uploadPhoto(bucket: 'lead-files', path: surveyPhotoPath(widget.leadId, group), jpeg: jpeg);
      if (mounted) setState(() => _photos.putIfAbsent(group, () => []).add(stored.path));
    } on FormatException {
      if (mounted) setState(() => _error = 'That file is not a photo.');
    } catch (e) {
      if (mounted) setState(() => _error = 'The photo did not upload. ${LeadsRepository.explain(e)}');
    } finally {
      if (mounted) setState(() => _taking = null);
    }
  }

  /// Build 17 (request R53): the requirement is the top half of the quote screen; the price can wait.
  Future<void> _requirement(LeadPage page) async {
    await openRequirement(context, page, how: 'visit');
    ref.invalidate(leadPageProvider(widget.leadId));
  }

  Future<void> _pickDay() async {
    final today = OfficeTime.today();
    final day = await showDatePicker(context: context, initialDate: today.add(const Duration(days: 7)), firstDate: today, lastDate: today.add(const Duration(days: 365)));
    if (day != null && mounted) {
      setState(() {
        _decides = 'pick';
        _picked = day;
      });
    }
  }

  /// The due times the choices give now (quote_due_times), and the option to quote.
  Map<String, dynamic> get _times => ref.read(quoteDueTimesProvider).valueOrNull ?? const {};

  String get _ownKey {
    if (_ownDue != 'default') return _ownDue;
    final today = DateTime.tryParse('${_times['today']}'), own = DateTime.tryParse('${_times['own_default']}');
    return today != null && own != null && own.isAtSameMomentAs(today) ? 'today' : 'tomorrow';
  }

  DateTime? get _ownDueAt => switch (_ownDue) {
        'today' => DateTime.tryParse('${_times['today']}'),
        'tomorrow' => DateTime.tryParse('${_times['tomorrow']}'),
        'pick' => _ownPicked,
        _ => null,
      };

  String? get _lineId {
    final page = ref.read(leadPageProvider(widget.leadId)).valueOrNull;
    final lines = [for (final l in page?.lines ?? const <RequirementLine>[]) if (l.active) l];
    return lines.isEmpty ? null : lines.last.id;
  }

  Future<void> _save(VisitBooking visit) async {
    if (_busy) return;
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final on = _ready == 'needs_time' ? decidesDay(_decides, OfficeTime.today(), _picked) : null;
      final budget = num.tryParse(_budget.text.replaceAll(RegExp(r'[^0-9.]'), ''));
      final quote = _quote && !_close ? _quoteBy : null;
      await repo.meetingEnd(visit.id, {
        if (!_close && _noPhotos != null) 'no_photos': {'reason': _noPhotos, if (_noPhotos == 'other') 'words': _noPhotosWords.text.trim()},
        if (_photos.isNotEmpty) 'photos': {for (final e in _photos.entries) if (e.value.isNotEmpty) e.key: e.value},
        if (_ready != null) 'ready': _ready,
        if (on != null) 'decides_on': OfficeTime.dayKey(on),
        if (quote != null) 'quote': quote,
        if (quote == 'office' && _quoteNote.text.trim().isNotEmpty) 'quote_note': _quoteNote.text.trim(),
        if (quote == 'office' && budget != null) 'budget': budget,
        if (quote == 'office') 'urgent': _hours < 24,
        if (quote == 'office') 'due_hours': _hours,
        if (quote == 'office') 'send_by': _sendBy,
        if (quote == 'office' && _lineId != null) 'line_id': _lineId,
        if ((quote == 'me' || quote == 'now') && _ownDueAt != null) 'quote_due_at': _ownDueAt!.toUtc().toIso8601String(),
        if (_close) 'close': true,
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      });
      refreshAfterAction(container, widget.leadId);
      final MeetingNext next = (
        close: _close,
        quote: quote,
        survey: _survey && !_close,
        booked: _booked && !_close,
        words: [
          'Meeting saved.',
          if (quote == 'me') 'The quote task is in your My Day.',
          if (quote == 'office') 'The quote request is on the quote desk, due ${_hours < 24 ? 'in $_hours office hours' : 'in $_hours hours'}.',
        ].join(' '),
      );
      navigator.pop(next);
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(quoteDueTimesProvider); // keeps the due times of the tiles fresh
    final page = ref.watch(leadPageProvider(widget.leadId)).valueOrNull;
    final visit = page == null ? null : firstOr(page.visits, (b) => b.id == widget.bookingId);
    if (page == null || visit == null) {
      return const ArkaPage(navBar: ArkaNavBar(back: 'Lead', title: 'End the meeting'), children: [Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))]);
    }
    final lead = page.lead;
    final first = lead.firstName;
    final reqDone = page.lines.any((l) => l.active);
    final photosDone = _photosDone;
    final canEnd = _close || (reqDone && photosDone);
    final now = ref.watch(clockProvider)();
    final minutes = visit.meetingStartedAt == null ? null : (visit.meetingEndedAt ?? now).toUtc().difference(visit.meetingStartedAt!.toUtc()).inMinutes;
    final have = photosHave(_photos);
    final view = LeadView(
      page: page,
      now: now,
      staff: ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []),
      rights: LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{}),
      meId: ref.watch(meProvider).valueOrNull?.id,
      settings: ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings(),
    );

    Widget must(bool done, String words) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(done ? ArkaIcons.check : ArkaIcons.warning, size: 15, color: done ? ArkaColors.ok : ArkaColors.cust),
          const SizedBox(width: 4),
          Text(words, style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600, color: done ? ArkaColors.ok : ArkaColors.cust)),
        ]);

    Widget choice(String title, bool on, ValueChanged<bool> onChanged, {String? line, bool enabled = true}) => InkWell(
          onTap: enabled ? () => onChanged(!on) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ArkaCheck(state: on ? ArkaCheckState.done : ArkaCheckState.open, size: 22, onTap: enabled ? () => onChanged(!on) : null),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600, color: enabled ? ArkaColors.ink : ArkaColors.ink3)),
                  if (line != null) Text(line, style: ArkaType.sub),
                ]),
              ),
            ]),
          ),
        );

    Widget radio(String key) => InkWell(
          onTap: () => setState(() => _quoteBy = key),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(34, 8, 0, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(_quoteBy == key ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: _quoteBy == key ? ArkaColors.tint : ArkaColors.ink3),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(MeetingWords.quoteBy[key]!, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(MeetingWords.quoteByLines[key]!, style: ArkaType.sub),
                ]),
              ),
            ]),
          ),
        );

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('End the meeting', style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
          Text([lead.name, if (minutes != null) '$minutes min', visit.verified == true ? 'Verified' : 'Not verified'].join(' · '), style: ArkaType.sub),
        ]),
      ),
      const ArkaGap(12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(12)),
          child: Wrap(spacing: 16, runSpacing: 6, children: [
            must(reqDone, reqDone ? 'Requirement saved' : 'Requirement not saved'),
            must(photosDone, _noPhotos != null ? 'No photos: customer did not allow' : 'Photos $have of $photosWanted'),
          ]),
        ),
      ),
      if (!reqDone) ...[
        const ArkaLabel('The requirement'),
        ArkaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('The top half of the quote: size and type, a kit, the parts. The price can wait, or go now.', style: ArkaType.body),
            const ArkaGap(10),
            ArkaButton('Take the requirement', kind: ArkaButtonKind.tint, onPressed: () => _requirement(page)),
          ]),
        ),
      ],
      ArkaLabel('Photos', trailing: Text(_noPhotos != null ? 'Skipped' : '$have of $photosWanted', style: ArkaType.caption)),
      if (_noPhotos == null)
        ArkaCard(
          child: Column(children: [
            for (final e in MeetingWords.photoMusts.entries)
              InkWell(
                onTap: _taking == null ? () => _take(e.key) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    ArkaCheck(state: (_photos[e.key]?.length ?? 0) >= e.value ? ArkaCheckState.done : ArkaCheckState.open, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: Text(MeetingWords.photoMustNames[e.key]!, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600))),
                    Text(_taking == e.key ? 'Uploading' : '${_photos[e.key]?.length ?? 0} of ${e.value}', style: ArkaType.sub),
                    const SizedBox(width: 8),
                    const Icon(ArkaIcons.camera, size: 18, color: ArkaColors.tint),
                  ]),
                ),
              ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => setState(() => _noPhotos = _noPhotos == null ? 'price_first' : null),
            child: Text(_noPhotos == null ? 'The customer did not allow photos' : 'Take the photos after all',
                style: ArkaType.body.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
      if (_noPhotos != null) ...[
        const ArkaGap(8),
        ArkaSegmented<String>(
          items: [for (final e in MeetingWords.noPhotos.entries) ArkaSegment(e.key, e.value)],
          selected: _noPhotos!,
          onSelect: (r) => setState(() => _noPhotos = r),
        ),
        if (_noPhotos == 'other')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ArkaTextArea(hint: 'Why the customer did not allow photos', controller: _noPhotosWords, lines: 2, onChanged: (_) => setState(() {})),
          ),
        const ArkaCaption('The quote from this visit is marked "Estimate, roof not seen".'),
      ],
      // the bill photo and the connection facts (solution, section 6), with their Edit
      ConnectionGroup(v: view, title: 'The bill and the connection'),
      ArkaLabel('How ready is $first?'),
      ArkaSegmented<String?>(
        items: [for (final e in MeetingWords.ready.entries) ArkaSegment<String?>(e.key, e.value)],
        selected: _ready,
        onSelect: (r) => setState(() => _ready = r),
      ),
      if (_ready == 'needs_time') ...[
        const ArkaLabel('Decides'),
        ArkaSegmented<String?>(
          items: [for (final e in MeetingWords.decides.entries) ArkaSegment<String?>(e.key, e.key == 'pick' && _picked != null ? DateFormat('EEE d MMM').format(_picked!) : e.value)],
          selected: _decides,
          onSelect: (d) => d == 'pick' ? _pickDay() : setState(() => _decides = d),
        ),
      ],
      const ArkaLabel('What comes next'),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          choice('The quote', _quote && !_close, (v) => setState(() => _quote = v), enabled: !_close),
          if (_quote && !_close) ...[
            for (final k in MeetingWords.quoteBy.keys) ...[
              radio(k),
              if (k == 'me' && _quoteBy == 'me')
                Padding(
                  padding: const EdgeInsets.fromLTRB(34, 0, 0, 8),
                  child: DueTiles(
                    items: [
                      if (DateTime.tryParse('${_times['today']}') != null) (key: 'today', top: 'Today', bottom: 'by ${OfficeTime.clock(OfficeTime.wall(DateTime.parse('${_times['today']}')))}'),
                      if (DateTime.tryParse('${_times['tomorrow']}') != null) (key: 'tomorrow', top: 'Tomorrow', bottom: 'by ${OfficeTime.clock(OfficeTime.wall(DateTime.parse('${_times['tomorrow']}')))}'),
                      (key: 'pick', top: 'Pick a time', bottom: _ownPicked == null ? 'day and hour' : dueWords(_ownPicked!, ref.read(clockProvider)())),
                    ],
                    selected: _ownKey,
                    onSelect: (k) async {
                      if (k == 'pick') {
                        final wall = await pickDayAndTime(context);
                        if (wall == null || !mounted) return;
                        setState(() {
                          _ownPicked = OfficeTime.moment(wall);
                          _ownDue = 'pick';
                        });
                      } else {
                        setState(() => _ownDue = k);
                      }
                    },
                  ),
                ),
            ],
            if (_quoteBy == 'office')
              Padding(
                padding: const EdgeInsets.fromLTRB(34, 4, 0, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ArkaTextArea(hint: 'For the office: what the customer wants, anything special', controller: _quoteNote, lines: 2),
                  const SizedBox(height: 8),
                  ArkaTextArea(hint: 'The customer\'s budget, if he said (rupees)', controller: _budget, lines: 1),
                  const SizedBox(height: 4),
                  Text('Due', style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  DueTiles(
                    items: [
                      for (final o in (_times['office'] as List? ?? const []))
                        if (o is Map)
                          (key: '${o['hours']}', top: '${o['hours']} hours', bottom: DateTime.tryParse('${o['at']}') == null ? '' : dueWords(DateTime.parse('${o['at']}'), ref.read(clockProvider)())),
                    ],
                    selected: '$_hours',
                    onSelect: (k) => setState(() {
                      _hours = int.parse(k);
                      _urgent = _hours < 24;
                    }),
                  ),
                  Padding(padding: const EdgeInsets.only(top: 4, bottom: 6), child: Text(MeetingWords.requestDue, style: ArkaType.sub)),
                  Text('Who sends the finished quote', style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  ArkaSegmented<String>(
                    items: [for (final e in MeetingWords.sendBy.entries) ArkaSegment(e.key, e.value)],
                    selected: _sendBy,
                    onSelect: (k) => setState(() => _sendBy = k),
                  ),
                ]),
              ),
          ],
          const Divider(height: 1, color: ArkaColors.sep),
          choice('A technical survey', _survey && !_close, (v) => setState(() => _survey = v), line: 'A request to the technician; it never holds up the quote', enabled: !_close),
          const Divider(height: 1, color: ArkaColors.sep),
          choice('Booked now', _booked && !_close, (v) => setState(() => _booked = v), line: 'The booking amount and the receipt photo', enabled: !_close),
          const Divider(height: 1, color: ArkaColors.sep),
          choice('Not interested, or not a fit', _close, (v) => setState(() => _close = v), line: 'Close the lead with a reason; no requirement or photos needed'),
        ]),
      ),
      const ArkaLabel('Notes from the meeting'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'What the customer said, anything for the quote', controller: _notes, lines: 3)),
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      if (!canEnd)
        ArkaCaption(!reqDone ? 'End the meeting opens once the requirement is saved and the photos are in.' : 'End the meeting opens once the photos are in, or the reason is given.'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'End the meeting', block: true, onPressed: _busy || _taking != null || !canEnd ? null : () => _save(visit)),
      ),
    ];
    return ArkaPage(
      navBar: ArkaNavBar(back: first, title: 'End the meeting'),
      children: [FormWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
    );
  }
}
