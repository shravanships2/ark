import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import 'lead_actions.dart';
import 'lead_rating.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Ask for a technical check by the installation team: who goes (Saurav by default), when, what to check
/// and a note. The installer gets the task and a push; either of them can move the time. The lead stays
/// with whoever asked. Calls site_check_ask. Returns true once sent.
class SiteCheckPage extends ConsumerStatefulWidget {
  const SiteCheckPage({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<SiteCheckPage> createState() => _SiteCheckPageState();
}

class _SiteCheckPageState extends ConsumerState<SiteCheckPage> {
  String? _installer;
  final Set<String> _what = {};
  final _note = TextEditingController();
  late DateTime _at;
  String _pick = 'next';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final next = OfficeTime.nextWorkingDay(OfficeTime.today());
    _at = DateTime(next.year, next.month, next.day, 10);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final at = await pickDayAndTime(context, initial: _at);
    if (at == null || !mounted) return;
    setState(() {
      _at = at;
      _pick = 'picked';
    });
  }

  Future<void> _send(String? installer, String name) async {
    if (_busy) return;
    final note = _note.text.trim();
    if (_what.isEmpty && note.isEmpty) {
      setState(() => _error = 'Say what to check, or write it in the note.');
      return;
    }
    if (!OfficeTime.moment(_at).isAfter(DateTime.now().toUtc())) {
      setState(() => _error = 'That time has passed. Pick a later one.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // The visit it comes from, when there is one (the survey photos go with it once photos upload).
    final visits = widget.page.visits;
    final booking = firstOr(visits, (v) => v.status == 'met' || v.status == 'done') ?? firstOr(visits, (v) => v.isOpen);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.askSiteCheck(
        widget.page.lead.id,
        OfficeTime.moment(_at),
        _what.toList(),
        note: note.isEmpty ? null : note,
        installer: installer,
        booking: booking?.id,
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text('Sent to $name for ${OfficeTime.dayAndTime(OfficeTime.moment(_at))}.')));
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
    final installers = staff.installers;
    final fallback = staff.defaultInstaller;
    final chosenId = _installer ?? fallback?.id;
    final name = staff.byId(chosenId)?.name ?? 'the installation team';
    final today = OfficeTime.today();
    final next = OfficeTime.nextWorkingDay(today);
    final after = OfficeTime.nextWorkingDay(next);
    final quick = {
      'next': ('${OfficeTime.daysBetween(today, next) == 1 ? 'Tomorrow' : DateFormat('EEE').format(next)} 10 am', DateTime(next.year, next.month, next.day, 10)),
      'after': ('${DateFormat('EEE').format(after)} morning', DateTime(after.year, after.month, after.day, 10)),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Technical check')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(children: [
                Flexible(child: Text(lead.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5))),
                const SizedBox(width: 10),
                if (lead.hasRating)
                  LeadScoreMark(hasRating: true, rating: lead.rating, dots: lead.dots, emptyWords: 'No talk yet')
                else
                  Dots(lead.dots, size: 8),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                PayWayText(lead.payWay, size: 14),
                if ((lead.area ?? '').isNotEmpty) Text(' · ${lead.area}', style: const TextStyle(fontSize: 14, color: ArkaColors.ink2)),
                if (lead.suggestedKw != null) Text(' · about ${plainNumber(lead.suggestedKw)} kW', style: const TextStyle(fontSize: 14, color: ArkaColors.ink2)),
              ]),
            ),
            const LeadCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.engineering, color: ArkaColors.cust),
                SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Ask the installation team', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    SizedBox(height: 2),
                    SubLine("For the occasional roof or request that needs an installer's eye before you quote. The lead stays yours."),
                  ]),
                ),
              ]),
            ),
            const SectionLabel('Who goes'),
            if (installers.isEmpty)
              const Group(children: [Cell(icon: Icons.info_outline, title: 'Nobody in the installation team has a login yet')])
            else
              Group(children: [
                for (final p in installers)
                  Material(
                    color: chosenId == p.id ? const Color(0xFFF2F8F2) : ArkaColors.card,
                    child: InkWell(
                      onTap: () => setState(() => _installer = p.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(children: [
                          Icon(chosenId == p.id ? Icons.check_circle : Icons.radio_button_unchecked,
                              size: 22, color: chosenId == p.id ? ArkaColors.tint : ArkaColors.ink3),
                          const SizedBox(width: 12),
                          Initials(p.name, size: 30),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              SubLine(p.roleKeys.contains('installation_lead') ? 'Installation lead' : 'Installation team'),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            const SectionLabel('What to check'),
            SomeOf(
              options: LeadWords.checkWhat,
              values: _what,
              onChanged: (v) => setState(() => _what
                ..clear()
                ..addAll(v)),
            ),
            SectionLabel('Note for $name'),
            FormBox(controller: _note, hint: 'Old slab over the back room. Can it take an elevated structure, and how high should the legs be?', lines: 4),
            const SectionLabel('When'),
            ChipWrap(children: [
              for (final e in quick.entries)
                ArkaChip(
                  label: e.value.$1,
                  selected: _pick == e.key,
                  onTap: () => setState(() {
                    _pick = e.key;
                    _at = e.value.$2;
                  }),
                ),
              ArkaChip(label: 'Pick a day and time', selected: _pick == 'picked', onTap: _pickTime),
            ]),
            const SizedBox(height: 10),
            PickedField(icon: Icons.event_outlined, text: OfficeTime.dayAndTime(OfficeTime.moment(_at)), onTap: _pickTime),
            Caption('$name gets a push and the task on My Day. Either of you can move the time, and the other sees it. '
                'You tell the customer who is coming and when; nothing goes to them by itself.'),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(
        label: 'Send to $name',
        busy: _busy,
        onPressed: installers.isEmpty ? null : () => _send(chosenId, name),
      ),
    );
  }
}
