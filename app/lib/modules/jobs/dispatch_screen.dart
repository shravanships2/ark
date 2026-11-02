import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';

/// The dispatch list (Module 3), as the Dispatch board draws it: the kit from the quote and the
/// standard items, each ticked as it is packed, the serials from the scanner, a photo of the loaded
/// vehicle, and Dispatch, which is locked until every item is ticked. The list lives in the app while
/// it is packed; Dispatch does the job's Dispatch step with the photo and keeps the list in its note.
class DispatchScreen extends ConsumerWidget {
  const DispatchScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final wide = ArkaFrame.isWide(context);
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$id');
      }
    }

    Widget shell(List<Widget> children) => wide
        ? WinNarrow(title: 'Dispatch list', crumb: const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Dispatch list'), children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: 'Dispatch list', onBack: back), children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the dispatch list', icon: ArkaIcons.truck)]),
      error: (e, _) => shell([ErrorCell(title: 'The dispatch list could not load', error: e)]),
      data: (d) {
        if (d == null) return shell(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list')])]);
        final c = JobContext.watch(ref, d, now);
        final kit = ref.watch(jobKitProvider(d.job.leadId)).valueOrNull;
        final list = ref.watch(dispatchListProvider(d.job.id)) ?? DispatchList.start(d.job, kit);
        final body = _DispatchBody(c: c, list: list, wide: wide, onBack: back, onChange: (l) => ref.read(dispatchListProvider(d.job.id).notifier).state = l);
        return wide ? shell([body]) : body;
      },
    );
  }
}

class _DispatchBody extends StatelessWidget {
  const _DispatchBody({required this.c, required this.list, required this.wide, required this.onBack, required this.onChange});

  final JobContext c;
  final DispatchList list;
  final bool wide;
  final VoidCallback onBack;
  final ValueChanged<DispatchList> onChange;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final now = c.now;
    final step = c.detail.steps.where((s) => s.recipeKey == 'dispatch').firstOrNull;
    final serials = c.detail.steps.where((s) => s.recipeKey == 'serials').firstOrNull;
    final mine = step != null && c.canDoStep(step);
    final doneAlready = step != null && step.isDone;
    final packer = c.name(step?.ownerId);
    final team = c.detail.people.where((p) => p.role == 'installation_lead').firstOrNull;
    final install = c.detail.steps.where((s) => s.recipeKey == 'install').firstOrNull;
    final usual = c.usualDays(install);
    final out = install == null ? null : stepDueAt(install, c.detail.currentSteps, j.stageSince, usual);
    final outWords = out == null ? 'Material out when the list is done' : 'Material out ${dayLower(Ist.of(out), now)}';
    final left = list.left;
    final leftNames = [for (final i in left) i.serials ? '${i.title.split(',').first.toLowerCase()} serials' : i.title.toLowerCase()];
    final fromQuote = [for (final i in list.items) if (i.fromQuote) i];
    final standard = [for (final i in list.items) if (!i.fromQuote) i];
    final leftCount = left.length + (list.vehiclePhoto == null ? 1 : 0);

    final children = <Widget>[
      JobHeader(name: j.customerName, photo: false, bottom: 14, lines: [
        [j.jobNoText, j.systemWords, discomShort(j.discom), j.isCommercial ? 'commercial' : (j.isLoan ? 'loan' : 'own funds')].join(' · '),
        [outWords, if (team != null) "${c.name(team.staffId)}'s team", 'packed by $packer'].join(' · '),
      ]),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text('${list.packedCount} of ${list.total} items packed', style: ArkaType.titleBold)),
            Text(left.isEmpty ? 'All packed' : '${left.length} left', style: left.isEmpty ? ArkaType.subGreen : ArkaType.subOrange),
          ]),
          Padding(padding: const EdgeInsets.only(top: 10), child: ArkaProgress(value: list.total == 0 ? 0 : list.packedCount / list.total)),
          if (left.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Left: ${leftNames.join(', ')}', style: ArkaType.sub)),
        ]),
      ),
      const ArkaLabel('From the quote'),
      ArkaGroup(children: [for (final i in fromQuote) _itemCell(context, i, serials: serials)]),
      ArkaLabel('Standard items', trailing: Text('Shravan edits the list in Settings', style: ArkaType.label)),
      ArkaGroup(children: [
        for (final i in standard) _itemCell(context, i),
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.soft),
          title: 'Add an item to this job',
          titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
          dense: true,
          onTap: () => _addItem(context),
        ),
      ]),
      const ArkaCaption('Tap an item to tick it, tap its number to change it. This is a starting list; Shravan edits the standard list in Settings.'),
      const ArkaLabel('Proof'),
      ArkaGroup(children: [
        ArkaCell(
          leading: ArkaTile(icon: ArkaIcons.camera, color: list.vehiclePhoto == null ? ArkaTileColor.gray : ArkaTileColor.green),
          title: 'Photo of the loaded vehicle',
          subtitle: list.vehiclePhoto ?? 'Needed before dispatch',
          trailing: ArkaButton(list.vehiclePhoto == null ? 'Take photo' : 'Retake', kind: ArkaButtonKind.tint, small: true, onPressed: () => _photo(context)),
        ),
      ]),
      const ArkaNote(icon: ArkaIcons.truck, text: 'Saved on the job as what went to the customer. When the inventory module comes, each dispatch takes these items out of stock.'),
      if (step != null && step.isDone)
        ArkaNote(icon: ArkaIcons.badgeCheck, kind: ArkaNoteKind.mint, strong: 'Dispatched${step.doneAt == null ? '' : ' ${dayLower(Ist.of(step.doneAt!), now)}'}.', text: step.note ?? 'The list is on the job.'),
      const ArkaGap(24),
    ];

    final footer = JobFooter(
      line: doneAlready
          ? 'Already dispatched'
          : (leftCount == 0 ? 'Everything is packed and the photo is in' : '$leftCount ${leftCount == 1 ? 'item' : 'items'} left before dispatch'),
      child: ArkaButton(
        'Dispatch ${list.total} items',
        icon: ArkaIcons.truck,
        block: true,
        onPressed: !doneAlready && mine && list.complete ? () => _dispatch(context, step) : null,
      ),
    );

    if (wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...children, footer]);
    return FooterPage(navBar: ArkaNavBar(back: 'Job', title: 'Dispatch list', onBack: onBack), footer: footer, children: [const ArkaGap(8), ...children]);
  }

  Widget _itemCell(BuildContext context, DispatchItem i, {JobStep? serials}) {
    final j = c.job;
    final scanned = serials != null && serials.isDone;
    final String? line;
    final ArkaCheckState check;
    if (i.serials) {
      check = scanned && i.packed ? ArkaCheckState.done : (i.packed ? ArkaCheckState.part : ArkaCheckState.open);
      line = scanned ? 'Serials scanned' : (i.key == 'panels' ? 'Serials to scan' : 'Serial to scan');
    } else {
      check = i.packed ? ArkaCheckState.done : ArkaCheckState.open;
      line = i.line;
    }
    return StepCell(
      check: check,
      title: i.title,
      line: line,
      lineStyle: i.serials && !scanned && i.packed ? ArkaType.subOrange : null,
      value: i.quantity,
      chevron: i.serials,
      onTap: i.serials ? () => context.push('/jobs/${j.id}/serials') : () => onChange(list.toggle(i.key)),
    );
  }

  Future<void> _addItem(BuildContext context) async {
    final added = await showArkaSheet<DispatchItem>(context, builder: (_) => const _ItemSheet());
    if (added != null) onChange(list.withItem(added));
  }

  Future<void> _photo(BuildContext context) async {
    final name = await showArkaSheet<String>(context, builder: (_) => _NameSheet(title: 'Photo of the loaded vehicle', suggested: fileFor(c.job.jobNo, 'Dispatch vehicle')));
    if (name != null) onChange(list.copyWith(vehiclePhoto: name));
  }

  Future<void> _dispatch(BuildContext context, JobStep? step) async {
    if (step == null) return;
    await openJobSheet(
      context,
      c.job.id,
      (_) => ConfirmSheet(
        title: 'Dispatch ${list.total} items',
        subtitle: c.job.customerName,
        words: 'The list is saved on the job as what went to the customer, with the loading photo and who packed it. ${list.summary}',
        save: 'Dispatch',
        action: () => c.repo.stepDoneAndMoveOn(c.detail, step, proofPath: list.vehiclePhoto, note: list.summary),
      ),
      done: 'Dispatched: ${list.total} items.',
    );
  }
}

/// A new item for this job's list: its name and quantity.
class _ItemSheet extends StatefulWidget {
  const _ItemSheet();

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Add an item to this job',
      subtitle: 'For this job only; the standard list stays as it is',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [textField('Item', _name, autofocus: true), textField('Quantity', _quantity, hint: '2, 10 m, 1 set')]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Add', block: true, onPressed: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              Navigator.of(context).pop(DispatchItem(key: 'extra_${DateTime.now().microsecondsSinceEpoch}', title: name, quantity: _quantity.text.trim().isEmpty ? '1' : _quantity.text.trim()));
            }),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ],
    );
  }
}

/// Types the file's name for a photo, until the in-app camera and the Drive upload arrive.
class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.title, required this.suggested});

  final String title;
  final String suggested;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.suggested);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: widget.title,
      subtitle: 'The in-app camera comes with the Drive upload',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [fileField('File name in the job\'s Drive folder', _name)]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Use this name', block: true, onPressed: () => Navigator.of(context).pop(_name.text.trim().isEmpty ? null : _name.text.trim())),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ],
    );
  }
}
