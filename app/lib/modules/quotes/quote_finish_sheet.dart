import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../leads/lead_widgets.dart' show pickDayAndTime;
import '../leads/leads_models.dart';
import '../leads/leads_repository.dart';
import '../leads/leads_time.dart' show OfficeTime;
import 'quote_picker.dart';
import 'quote_repository.dart';
import 'quote_widgets.dart';
import 'quote_words.dart';

/// Finish later (request R53): I finish it (my task in My Day, due today 7 pm by default, tomorrow 12 pm, or a time I
/// pick), or the office makes it (a quote request on the Quote desk, due in 24 hours, or urgent in 6 or 2 office
/// hours, with a note, and who sends it when it is ready). Pops with the words to show, or null.
Future<String?> showFinishLater(BuildContext context, {required LeadRow lead, required String lineId, List<String> left = const []}) =>
    showQuoteSheet<String>(context, builder: (ctx) => _FinishLater(lead: lead, lineId: lineId, left: left));

class _FinishLater extends ConsumerStatefulWidget {
  const _FinishLater({required this.lead, required this.lineId, required this.left});

  final LeadRow lead;
  final String lineId;
  final List<String> left;

  @override
  ConsumerState<_FinishLater> createState() => _FinishLaterState();
}

class _FinishLaterState extends ConsumerState<_FinishLater> {
  String _who = 'office';
  String? _own;
  DateTime? _picked;
  int _hours = 24;
  String _sendBy = 'asker';
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _go(Map<String, dynamic> times) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      DateTime? due;
      if (_who == 'me') {
        due = switch (_own ?? 'default') {
          'today' => DateTime.tryParse('${times['today']}'),
          'tomorrow' => DateTime.tryParse('${times['tomorrow']}'),
          'pick' => _picked,
          _ => null,
        };
      }
      final r = await ref.read(quoteRepositoryProvider).finishLater(widget.lead.id, {
        'who': _who,
        'line_id': widget.lineId,
        if (due != null) 'due_at': due.toUtc().toIso8601String(),
        if (_who == 'office') 'due_hours': _hours,
        if (_who == 'office') 'send_by': _sendBy,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (!mounted) return;
      final at = DateTime.tryParse('${r['due_at']}');
      final when = at == null ? '' : ', due ${dueWords(at, ref.read(clockProvider)()).toLowerCase()}';
      Navigator.pop(context, _who == 'me' ? 'The quote is in your My Day$when' : 'Sent to the Quote desk$when');
    } catch (e) {
      if (mounted) setState(() => _error = QuoteRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final times = ref.watch(quoteDueTimesProvider).valueOrNull ?? const <String, dynamic>{};
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final desk = staff?.active.where((p) => p.rights.contains('quotes.desk')).firstOrNull?.name ?? 'the office';
    final today = DateTime.tryParse('${times['today']}');
    final tomorrow = DateTime.tryParse('${times['tomorrow']}');
    final own = DateTime.tryParse('${times['own_default']}');
    final office = [
      for (final o in (times['office'] as List? ?? const []))
        if (o is Map) (hours: (o['hours'] as num).toInt(), at: DateTime.tryParse('${o['at']}')),
    ];
    final ownKey = _own ?? (today != null && own != null && own.isAtSameMomentAs(today) ? 'today' : 'tomorrow');
    final what = [
      '${widget.lead.name}',
      if (widget.left.isNotEmpty) '${widget.left.map(missingWord).join(', ').toLowerCase()} ${widget.left.length == 1 ? 'is' : 'are'} left',
    ].join(' · ');

    Widget choice(String key, String title, String line, List<Widget> inner) {
      final on = _who == key;
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        decoration: BoxDecoration(
          color: on ? ArkaColors.okBg.withValues(alpha: 0.45) : ArkaColors.card,
          borderRadius: BorderRadius.circular(ArkaRadius.card),
          border: Border.all(color: on ? ArkaColors.tint : ArkaColors.sep, width: on ? 1.5 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => _who = key),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 22, color: on ? ArkaColors.tint : ArkaColors.ink3),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ArkaType.title.copyWith(fontWeight: FontWeight.w600)),
                    Text(line, style: ArkaType.sub),
                  ]),
                ),
              ]),
            ),
          ),
          if (on) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: inner)),
        ]),
      );
    }

    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: Text(t.toUpperCase(), style: ArkaType.label));

    return ArkaSheet(children: [
      SheetHead('Finish later', line: what),
      choice('me', 'I finish it', 'A task in My Day, due ${own == null ? 'today 7 pm' : dueWords(own, now).toLowerCase()}', [
        DueTiles(
          items: [
            if (today != null) (key: 'today', top: 'Today', bottom: 'by ${OfficeTime.clock(OfficeTime.wall(today))}'),
            if (tomorrow != null) (key: 'tomorrow', top: 'Tomorrow', bottom: 'by ${OfficeTime.clock(OfficeTime.wall(tomorrow))}'),
            (key: 'pick', top: 'Pick a time', bottom: _picked == null ? 'day and hour' : dueWords(_picked!, now)),
          ],
          selected: ownKey,
          onSelect: (k) async {
            if (k == 'pick') {
              final wall = await pickDayAndTime(context);
              if (wall == null || !mounted) return;
              setState(() {
                _picked = OfficeTime.moment(wall);
                _own = 'pick';
              });
            } else {
              setState(() => _own = k);
            }
          },
        ),
      ]),
      choice('office', finishOffice, 'On the Quote desk, with $desk', [
        label('Due'),
        DueTiles(
          items: [
            for (final o in office) (key: '${o.hours}', top: '${o.hours} hours', bottom: o.at == null ? '' : dueWords(o.at!, now)),
          ],
          selected: '$_hours',
          onSelect: (k) => setState(() => _hours = int.parse(k)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('${office.length > 1 ? office.skip(1).map((o) => o.hours).join(' or ') : '6 or 2'} hours marks it urgent and rings $desk.', style: ArkaType.caption),
        ),
        label('Note for the office'),
        ArkaTextArea(hint: 'Anything you are not sure of: "10 kWh battery, or 5?"', controller: _note, lines: 2),
        label('When it is ready'),
        Row(children: [
          Expanded(child: _pill('Back to me to send', _sendBy == 'asker', () => setState(() => _sendBy = 'asker'))),
          const SizedBox(width: 8),
          Expanded(child: _pill('The office sends it', _sendBy == 'maker', () => setState(() => _sendBy = 'maker'))),
        ]),
      ]),
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : (_who == 'office' ? 'Send to the office' : 'Keep it in My Day'), block: true, onPressed: _busy ? null : () => _go(times)),
      ),
    ]);
  }

  Widget _pill(String text, bool on, VoidCallback tap) => Material(
        color: on ? ArkaColors.okBg : ArkaColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: on ? ArkaColors.tint : ArkaColors.sep, width: on ? 1.5 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
            child: Text(text, textAlign: TextAlign.center, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: on ? ArkaColors.tint : ArkaColors.ink)),
          ),
        ),
      );
}
