import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../leads/lead_sheets.dart';
import '../leads/leads_repository.dart' show LeadsRepository;
import 'my_day_time.dart';

/// Build 18 (solution, section 21): every Monday Arka picks talks of each person at random; the one who watches
/// the sales team calls those customers and records what they said. Since Build 20 (section 25) only typed talks
/// (a WhatsApp call typed in) are picked: visits have their feedback call. These are the ones waiting for the
/// signed-in person (spot_checks_open).
class SpotCheck {
  const SpotCheck({
    required this.id,
    required this.leadId,
    required this.leadName,
    required this.staffName,
    required this.what,
    required this.happenedAt,
    this.phone,
  });

  factory SpotCheck.fromMap(Map<String, dynamic> m) => SpotCheck(
        id: m['id'] as String,
        leadId: m['lead_id'] as String,
        leadName: (m['lead_name'] as String?) ?? '',
        phone: m['phone'] as String?,
        staffName: (m['staff_name'] as String?) ?? '',
        what: (m['what'] as String?) ?? 'call',
        happenedAt: DateTime.parse(m['happened_at'] as String),
      );

  final String id;
  final String leadId;
  final String leadName;
  final String? phone;
  final String staffName;

  /// `call` or `visit`.
  final String what;
  final DateTime happenedAt;

  String get whatWords => what == 'visit' ? 'visit' : 'call';
}

/// What the customer said, in the order the sheet offers it.
const spotResults = {
  'confirmed': 'Confirmed',
  'nobody_came': 'Nobody came or called',
  'not_happy': 'Not happy',
  'not_reached': 'Not reached',
};

final spotChecksProvider = FutureProvider<List<SpotCheck>>((ref) async {
  watchLive(ref, {'spot_checks'});
  try {
    final rows = await Supabase.instance.client.rpc('spot_checks_open');
    return [for (final r in (rows as List)) SpotCheck.fromMap(Map<String, dynamic>.from(r as Map))];
  } catch (_) {
    // an older database has no spot checks yet
    return const [];
  }
});

/// The spot checks waiting, as one quiet row after the day's work (request R73, note 103: the priority work first,
/// nothing to wade through): how many customers to call; it opens the list.
class SpotChecksRow extends StatelessWidget {
  const SpotChecksRow({super.key, required this.checks, this.wide = false});

  final List<SpotCheck> checks;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final n = checks.length;
    final line = '${n == 1 ? '1 customer' : '$n customers'} to call: was the call or visit clear?';
    const tile = ArkaTile(icon: ArkaIcons.calendarCheck, color: ArkaTileColor.indigo);
    if (wide) {
      return ArkaWinCard(children: [
        ArkaRows(children: [
          ArkaRow(leading: tile, title: 'Spot checks', subtitle: line, trailing: const ArkaChevron(), onTap: () => openSpotCheckList(context)),
        ]),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: ArkaGroup(children: [
        ArkaCell(leading: tile, title: 'Spot checks', subtitle: line, chevron: true, onTap: () => openSpotCheckList(context)),
      ]),
    );
  }
}

/// The list of spot checks waiting: each customer to call, with whose call or visit it was. A check opens over the
/// list, so they can be done one after another.
Future<void> openSpotCheckList(BuildContext context) => showLeadSheet<void>(context, builder: (_) => const _SpotCheckList());

class _SpotCheckList extends ConsumerWidget {
  const _SpotCheckList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checks = ref.watch(spotChecksProvider).valueOrNull ?? const <SpotCheck>[];
    return LeadSheetBody(children: [
      LeadSheetTitle(
        title: 'Spot checks',
        line: checks.isEmpty ? 'All done. Arka picks the next ones on Monday.' : 'Call each customer and ask if everything was clear.',
      ),
      if (checks.isNotEmpty)
        ArkaGroup(children: [
          for (final c in checks)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.calendarCheck, color: ArkaTileColor.indigo),
              title: c.leadName,
              subtitle: "${c.staffName}'s ${c.whatWords}, ${OfficeTime.date(c.happenedAt)}",
              chevron: true,
              onTap: () => openSpotCheck(context, c),
            ),
        ]),
      const ArkaGap(16),
    ]);
  }
}

/// The sheet of one spot check: call the customer, then what they said (a word is a must unless confirmed).
Future<void> openSpotCheck(BuildContext context, SpotCheck c) => showLeadSheet<void>(context, builder: (_) => _SpotCheckSheet(check: c));

class _SpotCheckSheet extends ConsumerStatefulWidget {
  const _SpotCheckSheet({required this.check});

  final SpotCheck check;

  @override
  ConsumerState<_SpotCheckSheet> createState() => _SpotCheckSheetState();
}

class _SpotCheckSheetState extends ConsumerState<_SpotCheckSheet> {
  String? _result;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_result == null) return setState(() => _error = 'Pick what the customer said.');
    if (_result != 'confirmed' && _result != 'not_reached' && _note.text.trim().isEmpty) {
      return setState(() => _error = 'Write in a few words what the customer said.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await Supabase.instance.client.rpc('spot_check_done', params: {
        'p_check': widget.check.id,
        'p_result': _result,
        'p_note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      });
      ref.invalidate(spotChecksProvider);
      navigator.pop();
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.check;
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Spot check: ${c.leadName}', line: "${c.staffName}'s ${c.whatWords}, ${OfficeTime.date(c.happenedAt)}"),
      ArkaCaption('Ask: "${c.staffName} ${c.what == 'visit' ? 'came' : 'called'} on ${OfficeTime.date(c.happenedAt)}. Was everything clear?" '
          'Anything but Confirmed goes to the CEO.'),
      if (c.phone != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Call ${c.phone}', icon: ArkaIcons.call, kind: ArkaButtonKind.tint, block: true,
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: c.phone))),
        ),
      const ArkaLabel('What the customer said'),
      ArkaChips(children: [
        for (final e in spotResults.entries)
          pickChip(e.value, on: _result == e.key, onTap: () => setState(() {
                _result = e.key;
                _error = null;
              })),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: ArkaTextArea(hint: 'In a few words, what they said', controller: _note, lines: 2),
      ),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save', block: true, onPressed: _busy ? null : _save),
      ),
    ]);
  }
}
