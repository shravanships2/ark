import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_proof.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';
import 'step_sheets.dart';

/// The dispatch list (Module 3), as the Dispatch board draws it: the kit from the quote and the
/// standard items, each ticked as it is packed, the serials from the scanner, a photo of the loaded
/// vehicle (uploaded to job-files under the step), and Dispatch, which is locked until every item is
/// ticked. The list lives in the app while it is packed; Dispatch opens the step's confirm sheet with the
/// photo in and the list as its note. The database waits for the dues before dispatch (payment_due).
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
        final serials = ref.watch(serialsProvider(d.job.id)) ?? SerialsState(entries: const [], panelsWanted: kit?.panelCount);
        final body = _DispatchBody(c: c, list: list, serials: serials, wide: wide, onBack: back, onChange: (l) => ref.read(dispatchListProvider(d.job.id).notifier).state = l);
        return wide ? shell([body]) : body;
      },
    );
  }
}

class _DispatchBody extends StatelessWidget {
  const _DispatchBody({required this.c, required this.list, required this.serials, required this.wide, required this.onBack, required this.onChange});

  final JobContext c;
  final DispatchList list;
  final SerialsState serials;
  final bool wide;
  final VoidCallback onBack;
  final ValueChanged<DispatchList> onChange;

  /// What is still left, in the "Left:" line: "panel serials, the inverter serial, conduit pipe". A
  /// name that starts with a word loses its capital; ACDB, DCDB and MC4 keep theirs.
  String _leftName(DispatchItem i) {
    if (i.key == 'panels') return 'panel serials';
    if (i.key == 'inverter') return 'the inverter serial';
    final name = i.title.split(',').first;
    final word = name.length > 1 && name[1] == name[1].toLowerCase() && name[1] != name[1].toUpperCase();
    return word ? '${name[0].toLowerCase()}${name.substring(1)}' : name;
  }

  /// An item is packed when it is ticked; the panels and the inverter when their serials are in.
  bool _packed(DispatchItem i) {
    if (i.key == 'panels') return serials.panelsDone;
    if (i.key == 'inverter') return serials.inverterDone;
    return i.packed;
  }

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final now = c.now;
    final step = c.detail.steps.where((s) => s.recipeKey == 'dispatch').firstOrNull;
    final mine = step != null && c.canDoStep(step);
    final doneAlready = step != null && step.isDone;
    // View everything sees the list as it is, and nothing on it changes
    final edit = c.acts && !doneAlready;
    final packer = c.name(step?.ownerId);
    final team = c.detail.people.where((p) => p.role == 'installation_lead').firstOrNull;
    final outAt = step == null || !step.isDone ? null : step.doneAt;
    final outWords = outAt == null ? 'Material out today' : 'Material out ${dayLower(Ist.of(outAt), now)}';
    final left = [for (final i in list.items) if (!_packed(i)) i];
    final leftNames = [for (final i in left) _leftName(i)];
    final fromQuote = [for (final i in list.items) if (i.fromQuote) i];
    final standard = [for (final i in list.items) if (!i.fromQuote) i];
    final packedCount = list.total - left.length;
    final leftCount = left.length + (list.vehiclePhoto == null ? 1 : 0);
    final complete = left.isEmpty && list.vehiclePhoto != null;
    // the dues before dispatch: the customer's dues of the stages up to Payment not cleared yet
    final paymentPos = c.names.position('job', 'payment');
    final dueBefore = c.detail.customerSteps
        .where((p) => p.dueStage != null && c.names.position('job', p.dueStage!) <= paymentPos && c.names.position('job', p.dueStage!) > 0)
        .fold(0.0, (sum, p) => sum + p.balance);

    final children = <Widget>[
      JobHeader(name: j.customerName, photo: false, bottom: 14, lines: [
        [j.jobNoText, j.systemWords, discomShort(j.discom), j.isCommercial ? 'commercial' : (j.isLoan ? 'loan' : 'own funds')].join(' · '),
        [outWords, if (team != null) "${c.name(team.staffId)}'s team", 'packed by $packer'].join(' · '),
      ]),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text('$packedCount of ${list.total} items packed', style: ArkaType.titleBold)),
            Text(left.isEmpty ? 'All packed' : '${left.length} left', style: left.isEmpty ? ArkaType.subGreen : ArkaType.subOrange),
          ]),
          Padding(padding: const EdgeInsets.only(top: 10), child: ArkaProgress(value: list.total == 0 ? 0 : packedCount / list.total)),
          if (left.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Left: ${leftNames.join(', ')}', style: ArkaType.sub)),
        ]),
      ),
      const ArkaLabel('From the quote'),
      ArkaGroup(children: [for (final i in fromQuote) _itemCell(context, i, edit: edit)]),
      ArkaLabel(
        'Standard items',
        action: edit ? 'Edit the list' : null,
        onAction: edit ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shravan edits the standard list in Settings. Add an item to this job below.'))) : null,
      ),
      ArkaGroup(children: [
        for (final i in standard) _itemCell(context, i, edit: edit),
        if (edit)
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
          subtitle: list.vehiclePhoto == null ? 'Needed before dispatch' : 'Added, kept with the Dispatch step',
          trailing: edit ? ArkaButton(list.vehiclePhoto == null ? 'Take photo' : 'Retake', kind: ArkaButtonKind.tint, small: true, onPressed: () => _photo(context, step)) : null,
        ),
      ]),
      const ArkaNote(icon: ArkaIcons.truck, text: 'Saved on the job as what went to the customer. When the inventory module comes, each dispatch takes these items out of stock.'),
      if (dueBefore > 0)
        ArkaNote(
          icon: ArkaIcons.rupee,
          kind: ArkaNoteKind.gold,
          strong: '${inr(dueBefore)} is due before dispatch.',
          text: 'Dispatch opens once it is received; each payment is a receipt on the Money page.',
        ),
      if (step != null && step.isDone)
        ArkaNote(icon: ArkaIcons.badgeCheck, kind: ArkaNoteKind.mint, strong: 'Dispatched${outAt == null ? '' : ' ${dayLower(Ist.of(outAt), now)}'}.', text: step.note ?? 'The list is on the job.'),
      const ArkaGap(24),
    ];

    final footer = JobFooter(
      line: doneAlready
          ? 'Already dispatched'
          : (leftCount == 0 ? 'Everything is packed and the photo is in' : '$leftCount ${leftCount == 1 ? 'item' : 'items'} left before dispatch'),
      child: c.readOnly
          ? Text('Read only: the list as it is packed', style: ArkaType.sub, textAlign: TextAlign.center)
          : ArkaButton(
              'Dispatch ${list.total} items',
              icon: ArkaIcons.truck,
              block: true,
              onPressed: !doneAlready && mine && complete ? () => _dispatch(context, step) : null,
            ),
    );

    if (wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...children, footer]);
    return FooterPage(navBar: ArkaNavBar(back: 'Job', title: 'Dispatch list', onBack: onBack), footer: footer, children: [const ArkaGap(8), ...children]);
  }

  Widget _itemCell(BuildContext context, DispatchItem i, {required bool edit}) {
    final j = c.job;
    final String? line;
    final ArkaCheckState check;
    var partial = false;
    if (i.key == 'panels') {
      final have = serials.panels.length;
      final wanted = serials.panelsWanted;
      partial = have > 0 && !serials.panelsDone;
      check = serials.panelsDone ? ArkaCheckState.done : (partial ? ArkaCheckState.part : ArkaCheckState.open);
      line = serials.panelsDone ? 'Serials scanned' : (have == 0 ? 'Serials to scan' : 'Serials $have of ${wanted ?? '?'} scanned');
    } else if (i.key == 'inverter') {
      check = serials.inverterDone ? ArkaCheckState.done : ArkaCheckState.open;
      line = serials.inverterDone ? 'Serial scanned' : 'Serial to scan';
    } else {
      check = i.packed ? ArkaCheckState.done : ArkaCheckState.open;
      line = i.line;
    }
    return StepCell(
      check: check,
      title: i.title,
      line: line,
      lineStyle: partial ? ArkaType.subOrange : null,
      value: i.quantity,
      chevron: i.serials,
      onTap: i.serials ? () => context.push('/jobs/${j.id}/serials') : (edit ? () => onChange(list.toggle(i.key)) : null),
      onValueTap: i.serials || !edit ? null : () => _quantity(context, i),
    );
  }

  Future<void> _quantity(BuildContext context, DispatchItem i) async {
    final typed = await showArkaSheet<String>(context, builder: (_) => _QuantitySheet(item: i));
    if (typed != null) onChange(list.quantity(i.key, typed));
  }

  Future<void> _addItem(BuildContext context) async {
    final added = await showArkaSheet<DispatchItem>(context, builder: (_) => const _ItemSheet());
    if (added != null) onChange(list.withItem(added));
  }

  /// The loading photo: taken on the phone (chosen from files on a PC), uploaded under the Dispatch step.
  Future<void> _photo(BuildContext context, JobStep? step) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final store = container.read(jobPhotoStoreProvider);
    final jobId = c.job.id;
    PhotoSlot? added;
    final words = await addPhotoTo(
      store,
      camera: store.hasCamera,
      path: () => stepPhotoPath(jobId, step?.id ?? 'dispatch', 'loading_photo'),
      onAdded: (slot) {
        added = slot;
        messenger.showSnackBar(const SnackBar(content: Text('Uploading the photo.')));
      },
      onChanged: () {},
      place: store.place,
    );
    if (words != null) messenger.showSnackBar(SnackBar(content: Text(words)));
    final stored = added?.stored;
    if (added != null && stored == null) messenger.showSnackBar(const SnackBar(content: Text('The photo did not upload. Take it again.')));
    if (stored == null) return;
    final notifier = container.read(dispatchListProvider(jobId).notifier);
    notifier.state = (notifier.state ?? list).copyWith(vehiclePhoto: stored.path);
  }

  Future<void> _dispatch(BuildContext context, JobStep? step) async {
    if (step == null) return;
    final photo = list.vehiclePhoto;
    await openStepDone(context, c, step, note: list.summary, photos: [if (photo != null) StoredPhoto(path: photo, at: c.now)]);
  }
}

/// Changes an item's quantity on this job.
class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({required this.item});

  final DispatchItem item;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  late final TextEditingController _quantity = TextEditingController(text: widget.item.quantity);

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: widget.item.title,
      subtitle: 'The quantity for this job',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [textField('Quantity', _quantity, autofocus: true, hint: '2, 10 m, 1 set')]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Save', block: true, onPressed: () => Navigator.of(context).pop(_quantity.text.trim().isEmpty ? null : _quantity.text.trim())),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ],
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
