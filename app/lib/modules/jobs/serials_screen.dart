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

/// The serial scanner (Module 3), as the SerialScanner board draws it: the camera frame with the
/// count, the last serial added, the serials on this job (typed ones marked, blocked ones in red),
/// and the buttons. The camera comes later; each serial is typed for now. Finishing does the job's
/// Serials step and keeps every serial in its note.
class SerialsScreen extends ConsumerWidget {
  const SerialsScreen({super.key, required this.id});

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
        context.go('/jobs/$id/dispatch');
      }
    }

    Widget shell(List<Widget> children) => wide
        ? WinNarrow(title: 'Scan panel serials', crumb: const WinCrumb(first: 'Jobs', firstPath: '/jobs', name: 'Serials'), children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Dispatch', title: 'Scan panel serials', onBack: back), children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the scanner', icon: ArkaIcons.serials)]),
      error: (e, _) => shell([ErrorCell(title: 'The scanner could not load', error: e)]),
      data: (d) {
        if (d == null) return shell(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list')])]);
        final c = JobContext.watch(ref, d, now);
        final kit = ref.watch(jobKitProvider(d.job.leadId)).valueOrNull;
        final state = ref.watch(serialsProvider(d.job.id)) ?? SerialsState(entries: const [], panelsWanted: kit?.panelCount);
        final body = _SerialsBody(c: c, state: state, wide: wide, onBack: back, onChange: (s) => ref.read(serialsProvider(d.job.id).notifier).state = s);
        return wide ? shell([body]) : body;
      },
    );
  }
}

class _SerialsBody extends StatelessWidget {
  const _SerialsBody({required this.c, required this.state, required this.wide, required this.onBack, required this.onChange});

  final JobContext c;
  final SerialsState state;
  final bool wide;
  final VoidCallback onBack;
  final ValueChanged<SerialsState> onChange;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final step = c.detail.steps.where((s) => s.recipeKey == 'serials').firstOrNull;
    final mine = step != null && c.canDoStep(step);
    final doneAlready = step != null && step.isDone;
    final panels = state.panels;
    final wanted = state.panelsWanted;
    final onPanels = wanted == null || !state.panelsDone;
    final what = onPanels ? 'panel' : 'inverter';
    final last = state.entries.isEmpty ? null : state.entries.first;
    final counter = wanted == null ? '${panels.length} panels' : '${panels.length} of $wanted panels';
    final atStage = j.stage == 'installation' ? 'at dispatch' : 'at ${c.names.stage(j.stage).toLowerCase()}';
    final String footLine;
    if (doneAlready) {
      footLine = 'Serials saved on the job';
    } else if (onPanels) {
      final more = wanted == null ? 'the panels' : '${wanted - panels.length} more ${wanted - panels.length == 1 ? 'panel' : 'panels'}';
      footLine = '$more, then the inverter and one photo of the labels';
    } else if (!state.inverterDone) {
      footLine = 'Now the inverter, then one photo of the labels';
    } else {
      footLine = state.labelsPhoto == null ? 'One photo of the labels, then finish' : 'Everything is in: finish to save the serials on the job';
    }

    final children = <Widget>[
      Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text('${j.customerName} · ${kw(j.systemKw)} · $atStage', style: ArkaType.sub)),
      _CameraFrame(counter: counter, onPanels: onPanels),
      if (last != null)
        ArkaNote(
          icon: last.counts ? ArkaIcons.check : ArkaIcons.warning,
          kind: last.counts ? ArkaNoteKind.mint : ArkaNoteKind.red,
          strong: last.counts ? 'New serial added' : 'Not added',
          text: '· ${last.serial} · ${last.counts ? (last.typed ? 'typed by hand' : 'scanned') : last.blocked}',
        ),
      ArkaLabel('Scanned on this job', trailing: Text('All ${state.entries.where((e) => e.counts).length}', style: ArkaType.labelAction)),
      ArkaGroup(children: [
        if (state.entries.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.serials, color: ArkaTileColor.soft), title: 'No serials yet', subtitle: 'Type the first one with the button below'),
        for (final e in state.entries) _SerialCell(entry: e, c: c),
      ]),
      if (!onPanels && state.inverterDone)
        ArkaGroup(margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.camera, color: state.labelsPhoto == null ? ArkaTileColor.gray : ArkaTileColor.green),
            title: 'One photo of the labels',
            subtitle: state.labelsPhoto ?? 'The proof that the serials are the ones on the roof',
            trailing: ArkaButton(state.labelsPhoto == null ? 'Take photo' : 'Retake', kind: ArkaButtonKind.tint, small: true, onPressed: () => _photo(context)),
          ),
        ]),
      const ArkaGap(24),
    ];

    final footer = JobFooter(
      line: footLine,
      child: ArkaActions(columns: 2, children: [
        ArkaButton('Type a serial', kind: ArkaButtonKind.gray, onPressed: doneAlready ? null : () => _type(context, what)),
        if (onPanels)
          // with the kit's count the inverter comes once every panel is in; without it, when the team says so
          ArkaButton('Next: inverter', onPressed: wanted == null && panels.isNotEmpty && !doneAlready ? () => onChange(state.copyWith(panelsWanted: panels.length)) : null)
        else
          ArkaButton('Finish', icon: ArkaIcons.check, onPressed: !doneAlready && mine && state.inverterDone && state.labelsPhoto != null ? () => _finish(context, step) : null),
      ]),
    );

    if (wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...children, footer]);
    return FooterPage(
      navBar: ArkaNavBar(back: 'Dispatch', title: 'Scan panel serials', onBack: onBack),
      footer: footer,
      children: [const ArkaGap(8), ...children],
    );
  }

  Future<void> _type(BuildContext context, String what) async {
    final typed = await showArkaSheet<String>(context, builder: (_) => _TypeSheet(what: what));
    if (typed == null) return;
    onChange(state.add(typed, what: what, at: c.now, by: c.name(c.meId), typed: true));
  }

  Future<void> _photo(BuildContext context) async {
    final name = await showArkaSheet<String>(context, builder: (_) => _LabelsSheet(suggested: fileFor(c.job.jobNo, 'Serial labels')));
    if (name != null) onChange(state.copyWith(labelsPhoto: name));
  }

  Future<void> _finish(BuildContext context, JobStep? step) async {
    if (step == null) return;
    await openJobSheet(
      context,
      c.job.id,
      (_) => ConfirmSheet(
        title: 'Save the serials',
        subtitle: c.job.customerName,
        words: '${state.summary}. They reach the office the moment you save, and the DCR entry uses them.',
        save: 'Save on the job',
        action: () => c.repo.stepDoneAndMoveOn(c.detail, step, proofPath: state.labelsPhoto, note: state.summary),
      ),
      done: 'Serials saved on the job.',
    );
  }
}

/// The dark camera box with the gold corners and the count. Camera scanning comes later; the words say so.
class _CameraFrame extends StatelessWidget {
  const _CameraFrame({required this.counter, required this.onPanels});

  final String counter;
  final bool onPanels;

  @override
  Widget build(BuildContext context) {
    const dark = Color(0xFF0F1C13);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 270,
      decoration: BoxDecoration(color: dark, borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(top: 12, right: 12, child: ArkaTag(counter, status: ArkaStatus.gold)),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 280,
              height: 146,
              child: Stack(children: [
                for (final corner in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight]) Align(alignment: corner, child: _Corner(corner)),
                Center(child: CustomPaint(size: const Size(250, 106), painter: _BarcodePainter(onPanels ? 'MODULE S/N' : 'INVERTER S/N'))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SizedBox(
                width: 290,
                child: Text(
                  'Camera scanning comes later. Type each serial from the label on the back of each ${onPanels ? 'panel' : 'inverter'}; a beep confirms each new one.',
                  style: JobType.onDark,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner(this.corner);

  final Alignment corner;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: ArkaColors.gold, width: 3);
    const none = BorderSide.none;
    final top = corner.y < 0;
    final left = corner.x < 0;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        border: Border(top: top ? side : none, bottom: top ? none : side, left: left ? side : none, right: left ? none : side),
        borderRadius: BorderRadius.only(
          topLeft: top && left ? const Radius.circular(10) : Radius.zero,
          topRight: top && !left ? const Radius.circular(10) : Radius.zero,
          bottomLeft: !top && left ? const Radius.circular(10) : Radius.zero,
          bottomRight: !top && !left ? const Radius.circular(10) : Radius.zero,
        ),
      ),
    );
  }
}

/// A cream label with bars and the words on it, as the board draws the sample.
class _BarcodePainter extends CustomPainter {
  const _BarcodePainter(this.words);

  final String words;

  @override
  void paint(Canvas canvas, Size size) {
    final label = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    canvas.drawRRect(label, Paint()..color = const Color(0xFFF2EEE3));
    final text = TextPainter(
      text: TextSpan(text: words, style: ArkaType.tiny.copyWith(fontSize: 9, fontWeight: FontWeight.w700, color: const Color(0xFF3A3A3C), letterSpacing: 0.5)),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, const Offset(12, 8));
    final bar = Paint()..color = const Color(0xFF1C1C1E);
    var x = 14.0;
    final widths = [2.0, 1.0, 3.0, 1.0, 2.0, 2.0, 1.0, 3.0, 1.0, 1.0, 2.0, 3.0, 1.0, 2.0, 1.0, 1.0, 3.0, 2.0, 1.0, 2.0, 3.0, 1.0, 1.0, 2.0, 1.0, 3.0, 2.0, 1.0, 2.0, 1.0, 3.0, 1.0, 2.0, 2.0, 1.0, 3.0, 1.0, 2.0];
    var i = 0;
    while (x < size.width - 16) {
      final w = widths[i % widths.length];
      canvas.drawRect(Rect.fromLTWH(x, 26, w, 52), bar);
      x += w + (i % 3 == 0 ? 2 : 1.5);
      i++;
    }
    canvas.drawLine(Offset(10, size.height / 2), Offset(size.width - 10, size.height / 2), Paint()..color = ArkaColors.gold..strokeWidth = 2);
    final number = TextPainter(
      text: TextSpan(text: 'W580TP2610004472', style: ArkaType.tiny.copyWith(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF3A3A3C), fontFeatures: ArkaType.tabular)),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(canvas, Offset((size.width - number.width) / 2, size.height - 20));
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => old.words != words;
}

/// One serial on the job: a round mark (green scanned, gold typed, red blocked), the serial and the line.
class _SerialCell extends StatelessWidget {
  const _SerialCell({required this.entry, required this.c});

  final SerialEntry entry;
  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (Color bg, Color fg, IconData icon) = !e.counts
        ? (ArkaColors.lateBg, ArkaColors.late, ArkaIcons.close)
        : e.typed
            ? (ArkaColors.custBg, ArkaColors.cust, ArkaIcons.edit)
            : (ArkaColors.okBg, ArkaColors.ok, ArkaIcons.check);
    final line = e.counts ? '${clockWords(e.at)} · ${e.by}${e.typed ? ' · typed by hand' : ''}${e.what == 'inverter' ? ' · inverter' : ''}' : e.blocked!;
    return ArkaCell(
      leading: Container(width: 30, height: 30, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: 15, color: fg)),
      title: e.serial,
      titleStyle: JobType.serial.copyWith(color: e.counts ? ArkaColors.ink : ArkaColors.onLateBg),
      subtitle: line,
      subtitleStyle: e.counts ? null : ArkaType.sub.copyWith(color: ArkaColors.onLateBg),
      color: e.counts ? ArkaColors.card : const Color(0xFFFFF8F7),
      dense: true,
    );
  }
}

/// Types one serial.
class _TypeSheet extends StatefulWidget {
  const _TypeSheet({required this.what});

  final String what;

  @override
  State<_TypeSheet> createState() => _TypeSheetState();
}

class _TypeSheetState extends State<_TypeSheet> {
  final _serial = TextEditingController();

  @override
  void dispose() {
    _serial.dispose();
    super.dispose();
  }

  void _done() {
    final v = _serial.text.trim();
    if (v.isEmpty) return;
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'Type the ${widget.what} serial',
      subtitle: 'From the label on the back, letters and digits',
      children: [
        const ArkaGap(14),
        ArkaForm(children: [
          ArkaField(label: 'Serial', child: ArkaFieldText(controller: _serial, hint: 'W580TP2610004471', textCapitalization: TextCapitalization.characters, autofocus: true)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Add it', icon: ArkaIcons.check, block: true, onPressed: _done),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ],
    );
  }
}

/// Types the file's name for the photo of the labels, until the in-app camera arrives.
class _LabelsSheet extends StatefulWidget {
  const _LabelsSheet({required this.suggested});

  final String suggested;

  @override
  State<_LabelsSheet> createState() => _LabelsSheetState();
}

class _LabelsSheetState extends State<_LabelsSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.suggested);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'One photo of the labels',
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
