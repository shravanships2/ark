import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import 'book_visit_page.dart';
import 'lead_icons.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_whatsapp.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The types of the Log sheet, the type first, as the board draws them.
const List<TypeChoice> logTypeChoices = [
  TypeChoice('call', 'Call', LeadTile(ArkaIcons.call, ArkaTileColor.green)),
  TypeChoice('whatsapp_call', 'WhatsApp call', LeadTile(ArkaIcons.call, ArkaTileColor.teal)),
  TypeChoice('whatsapp', 'WhatsApp chat', LeadTile(ArkaIcons.whatsapp, ArkaTileColor.teal)),
  TypeChoice('site_visit', 'Site visit', LeadTile(LeadIcons.house, ArkaTileColor.blue)),
  TypeChoice('office_visit', 'Office visit', LeadTile(LeadIcons.office, ArkaTileColor.blue)),
  TypeChoice('note', 'Note', LeadTile(LeadIcons.note, ArkaTileColor.soft)),
];

/// What the Log sheet ends with: saved (with its words), or a call to log on the outcome sheet instead.
sealed class LogEnd {
  const LogEnd();
}

class LogSaved extends LogEnd {
  const LogSaved(this.words);
  final String words;
}

class LogCall extends LogEnd {
  const LogCall(this.kind);

  /// `call` or `whatsapp_call`.
  final String kind;
}

/// What was sent on WhatsApp, as the chat's picks offer it.
const Map<String, String> _sentPicks = {
  'brochure': 'Brochure',
  'quote': 'Quote',
  'bill_ask': 'Bill ask',
  'documents_list': 'Documents list',
};

/// Log what happened, for what Arka could not see: the type first (Call, WhatsApp call, WhatsApp chat,
/// Site visit, Office visit, Note), then only that type's fields and the next action. A call or a WhatsApp
/// call goes on to the outcome sheet. Saves with lead_log.
class LeadLogSheet extends ConsumerStatefulWidget {
  const LeadLogSheet({super.key, required this.page, this.kind, this.sent = const []});

  final LeadPage page;

  /// Opens on this type.
  final String? kind;

  /// A WhatsApp chat: what was just sent from the WhatsApp button.
  final List<String> sent;

  @override
  ConsumerState<LeadLogSheet> createState() => _LeadLogSheetState();
}

class _LeadLogSheetState extends ConsumerState<LeadLogSheet> {
  String? _kind;
  String? _who;
  DateTime? _at;
  String? _metBy;
  String _from = 'customer';
  final Set<String> _sent = {};
  final Set<String> _tags = {};
  final _note = TextEditingController();

  // the next action
  String? _type;
  DateTime? _next;
  String? _owner;
  String? _reason;
  bool _typing = false;
  final _typed = TextEditingController();

  bool _busy = false;
  String? _error;

  LeadRow get _lead => widget.page.lead;
  LeadTask? get _current => widget.page.nextTask;
  bool get _needsNext => _lead.isOpen || _lead.isNurture;

  @override
  void initState() {
    super.initState();
    _kind = widget.kind;
    _sent.addAll(widget.sent);
    if (widget.sent.isNotEmpty) _from = 'us';
    final now = ref.read(clockProvider)();
    final w = OfficeTime.wall(now);
    // A visit is logged after it happened: the last half hour.
    _at = OfficeTime.at(DateTime(w.year, w.month, w.day), w.hour, w.minute < 30 ? 0 : 30);
    _metBy = ref.read(meProvider).valueOrNull?.id;
    final second = (_lead.secondContactName ?? '').trim();
    _who = second.isEmpty ? _lead.firstName : '${_lead.firstName} and ${second.split(RegExp(r'[\s,]+')).first}';
    final t = _current;
    if (t != null) {
      _type = t.actionKey == 'other' ? 'call' : t.actionKey;
      _next = t.dueAt;
      _owner = t.ownerId;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _typed.dispose();
    super.dispose();
  }

  NextProposal? _proposal() {
    if (_current != null || !_needsNext) return null;
    return ref.watch(leadProposalProvider((lead: _lead.id, result: null, task: null, said: null))).valueOrNull;
  }

  NextChoice? _choice(NextProposal? p) {
    final type = _type ?? (p?.closes == true ? null : p?.type);
    if (type == null) return null;
    return NextChoice(
      type: type,
      at: type == 'site_visit' ? null : (_next ?? p?.at),
      ownerId: _owner ?? p?.ownerId,
      reason: _typing ? _typed.text.trim() : _reason,
    );
  }

  bool _changed(NextChoice? c, NextProposal? p) {
    if (c == null) return false;
    final current = _current;
    if (current != null) return !sameAsTask(c, current);
    return p != null && !sameAsProposal(c, p);
  }

  void _pickKind(String k) {
    if (k == 'call' || k == 'whatsapp_call') {
      Navigator.pop(context, LogCall(k));
      return;
    }
    setState(() {
      _kind = k;
      _tags.clear();
      _error = null;
    });
  }

  Future<void> _pickNext() async {
    final now = ref.read(clockProvider)();
    final at = await pickMoment(context, now: now, initial: _next);
    if (at != null && mounted) setState(() => _next = at);
  }

  Future<void> _pickWhen() async {
    final now = ref.read(clockProvider)();
    final at = await pickMoment(context, now: now.subtract(const Duration(days: 30)), initial: _at);
    if (at != null && mounted) setState(() => _at = at);
  }

  Future<void> _save(NextProposal? proposal) async {
    if (_busy) return;
    final now = ref.read(clockProvider)();
    final kind = _kind;
    final note = _note.text.trim();
    final choice = _needsNext ? _choice(proposal) : null;
    final changed = _changed(choice, proposal);
    String? problem;
    if (kind == null) {
      problem = 'Pick what to log.';
    } else if (kind == 'note' && note.isEmpty && _tags.isEmpty) {
      problem = 'Write what happened, or pick a tag.';
    } else if (kind == 'whatsapp' && note.isEmpty && _sent.isEmpty && _tags.isEmpty) {
      problem = 'Say what was sent or said.';
    } else if (_needsNext && choice == null) {
      problem = 'Pick the next action.';
    } else if (_needsNext && changed) {
      problem = nextProblem(choice, now: now, proposal: _current == null ? proposal : null, current: _current);
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final current = _current;
      Map<String, dynamic>? next;
      String? task;
      LeadTask? move;
      if (_needsNext && choice != null && changed) {
        if (choice.type == 'site_visit') {
          final booked = await navigator.push<bool>(MaterialPageRoute(builder: (_) => BookVisitPage(page: widget.page)));
          if (booked != true) return;
          task = current?.id;
        } else if (current != null && choice.timed && choice.type == current.actionKey && !current.isVisitTask) {
          move = current;
        } else {
          next = nextPayload(choice, current == null ? proposal : null);
          task = current?.id;
        }
      } else if (_needsNext && choice != null && current == null) {
        next = nextPayload(choice, proposal);
      }
      final tags = {..._tags, if (kind == 'whatsapp' && _from == 'customer') 'replied_whatsapp'}.toList();
      await repo.log(
        _lead.id,
        kind: kind!,
        note: note.isEmpty ? null : note,
        tags: tags,
        details: {
          if (kind == 'site_visit' || kind == 'office_visit') ...{
            if ((_who ?? '').isNotEmpty) 'met': _who,
            if (_metBy != null) 'met_by': _metBy,
            if (_at != null) 'at': _at!.toUtc().toIso8601String(),
          },
          if (kind == 'whatsapp') ...{'from': _from, if (_sent.isNotEmpty) 'sent': _sent.toList()},
        },
        next: next,
        task: task,
      );
      if (move != null && choice != null && choice.at != null) {
        await repo.moveTask(move.id, choice.at!, (choice.reason ?? '').trim(), owner: choice.ownerId != move.ownerId ? choice.ownerId : null);
      }
      container.invalidate(leadPageProvider(_lead.id));
      container.invalidate(leadListProvider);
      navigator.pop(LogSaved('${LeadWords.of(LeadWords.logKinds, kind)} saved.'));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final proposal = _proposal();
    final kind = _kind;
    final choice = _needsNext ? _choice(proposal) : null;
    final changed = _changed(choice, proposal);
    final first = _lead.firstName;

    String whenWords(DateTime at) {
      final w = OfficeTime.wall(at);
      final days = OfficeTime.daysBetween(w, OfficeTime.wall(now));
      final day = days == 0 ? 'Today' : (days == 1 ? 'Yesterday' : OfficeTime.shortDay(at));
      return '$day, ${OfficeTime.clock(w)}';
    }

    final fields = <Widget>[
      if (kind == 'site_visit' || kind == 'office_visit') ...[
        ArkaLabel(LeadWords.of(LeadWords.logKinds, kind)),
        ArkaForm(children: [
          ArkaField(
            label: kind == 'office_visit' ? 'Who came' : 'Who was met',
            value: _who,
            placeholder: 'Who',
            trailing: const ArkaChevron(),
            onTap: () async {
              final second = (_lead.secondContactName ?? '').trim();
              final w = await pickWords(context, title: kind == 'office_visit' ? 'Who came' : 'Who was met', initial: _who, options: [
                first,
                if (second.isNotEmpty) second,
                if (second.isNotEmpty) '$first and ${second.split(RegExp(r'[\s,]+')).first}',
              ]);
              if (w != null && mounted) setState(() => _who = w);
            },
          ),
          ArkaField(label: 'When', value: _at == null ? null : whenWords(_at!), trailing: const ArkaChevron(), onTap: _pickWhen),
          ArkaField(
            label: kind == 'office_visit' ? 'Met by' : 'Who went',
            value: staff.nameOf(_metBy, nobody: ''),
            trailing: const ArkaChevron(),
            onTap: () async {
              final p = await pickPerson(context, title: kind == 'office_visit' ? 'Met by' : 'Who went', people: staff.leadWorkers, selected: _metBy);
              if (p != null && mounted) setState(() => _metBy = p.id);
            },
          ),
        ]),
        const ArkaLabel('What was said'),
        ArkaChips(children: [
          for (final t in LeadWords.visitPicks) pickChip(LeadWords.of(LeadWords.tags, t), on: _tags.contains(t), onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t))),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaTextArea(hint: 'What happened, in your words', controller: _note, lines: 3)),
      ],
      if (kind == 'whatsapp') ...[
        const ArkaLabel('WhatsApp chat'),
        ArkaChips(children: [
          pickChip('$first wrote', on: _from == 'customer', onTap: () => setState(() => _from = 'customer')),
          pickChip('We wrote', on: _from == 'us', onTap: () => setState(() => _from = 'us')),
        ]),
        const ArkaLabel('What was sent'),
        ArkaChips(children: [
          for (final e in _sentPicks.entries) pickChip(e.value, on: _sent.contains(e.key), onTap: () => setState(() => _sent.contains(e.key) ? _sent.remove(e.key) : _sent.add(e.key))),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaTextArea(hint: 'What was said, in your words', controller: _note, lines: 3)),
        ArkaCaption(_from == 'customer' ? 'A reply on WhatsApp counts in the lead score.' : 'Sending the saved messages from the WhatsApp button logs them by itself.'),
      ],
      if (kind == 'note') ...[
        const ArkaLabel('Note'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'What happened, in your own words', controller: _note, lines: 4)),
        const ArkaGap(10),
        ArkaChips(children: [
          for (final t in LeadWords.noteTags) pickChip(LeadWords.of(LeadWords.tags, t), on: _tags.contains(t), onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t))),
        ]),
        const ArkaCaption('Not answering, Price and Comparing quotes count in the lead score; the other picks only save typing.'),
      ],
    ];

    final nextSection = <Widget>[
      if (kind != null && _needsNext) ...[
        const ArkaLabel('Next action'),
        ArkaChips(children: [
          for (final t in LeadWords.logNextTypes)
            pickChip(LeadWords.of(LeadWords.actions, t), on: choice?.type == t, onTap: () => setState(() {
                  _type = t;
                  if (timedTypes.contains(t)) _next ??= _current?.dueAt ?? proposal?.at ?? quickTimes(now: now, time: const (hour: 11, minute: 0)).first.at;
                })),
        ]),
        if (choice?.type == 'site_visit')
          const ArkaCaption('The booking page opens when you save.')
        else
          DueField(text: choice?.at == null ? 'Pick the time' : OfficeTime.dayAndTime(choice!.at!, now: now), onTap: _pickNext),
        if (changed) ...[
          ArkaLabel('Why it moves', action: _typing ? null : 'Type it', onAction: () => setState(() => _typing = true)),
          if (!_typing)
            ArkaChips(children: [for (final r in LeadWords.moveReasons) pickChip(r, on: _reason == r, onTap: () => setState(() => _reason = r))])
          else
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'Why it moves', controller: _typed, lines: 2, onChanged: (_) => setState(() {}))),
        ],
      ],
    ];

    return LeadSheetBody(children: [
      const LeadSheetTitle(title: 'Log what happened', line: 'For what Arka could not see. Calls it saw log themselves.'),
      const ArkaLabel('Type'),
      TypeGrid(choices: logTypeChoices, selected: kind, onPick: _pickKind),
      ...fields,
      ...nextSection,
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      if (kind != null) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton(_busy ? 'Saving' : (choice?.type == 'site_visit' && changed ? 'Save, book the visit next' : 'Save'), block: true, onPressed: _busy ? null : () => _save(proposal)),
        ),
      ],
      const ArkaCaption('A call logged by hand reads Not verified until it shows in the call log.', center: true),
    ]);
  }
}

/// What the WhatsApp button sent, for a chat logged by hand (the lead had no next action to keep).
List<String> sentOf(List<LeadMessage> messages) => [for (final m in messages) m.sent];
