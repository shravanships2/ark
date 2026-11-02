import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';

/// Installation day, as the Installation board draws it: the customer and the team, the steps done
/// with the bar, today's checklist (the dispatch list and the serials open their pages; the install
/// step with the after photos to take), and the rule that closes the stage.
class InstallationScreen extends ConsumerWidget {
  const InstallationScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final wide = ArkaFrame.isWide(context);
    Future<void> refresh() async {
      ref.invalidate(jobDetailProvider(id));
      try {
        await ref.read(jobDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$id');
      }
    }

    Widget shell(List<Widget> children, {String? name}) => wide
        ? WinNarrow(title: '5 Installation', sub: name, crumb: WinCrumb(first: 'Jobs', firstPath: '/jobs', name: name ?? 'Job'), onRefresh: refresh, actions: [RefreshButton(onPressed: refresh)], children: children)
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: '5 Installation', onBack: back), onRefresh: refresh, children: children);

    return detail.when(
      loading: () => shell(const [ArkaGap(8), LoadingCell('Opening the installation')]),
      error: (e, _) => shell([const ArkaGap(8), ErrorCell(title: 'The installation could not load', error: e, onRetry: refresh)]),
      data: (d) {
        if (d == null) return shell(const [ArkaGap(8), ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list')])]);
        final c = JobContext.watch(ref, d, now);
        return shell(_pieces(context, c), name: d.job.customerName);
      },
    );
  }

  /// The after photos the installation needs (Module 3, the photo plan).
  static const afterPhotos = [
    'Structure and anchors',
    'Full array, every module',
    'Inverter nameplate',
    'ACDB and DCDB open',
    'SPD and isolator',
    'Earthing pit and reading',
    'Lightning arrester',
    'Cable tags',
    'Stickers on modules, inverter and ACDB',
    'Roof from the 4 survey corners',
    'Waterproofing',
  ];

  List<Widget> _pieces(BuildContext context, JobContext c) {
    final j = c.job;
    final steps = c.detail.stepsOf('installation');
    final current = j.stage == 'installation';
    final done = steps.where((s) => !s.isTodo).length;
    final waiting = current ? waitingStep(steps) : null;
    final team = peopleWords(c).where((p) => p.words.contains('installation')).toList();
    final lead = c.detail.people.where((p) => p.role == 'installation_lead').firstOrNull;
    final leadName = lead == null ? (team.isEmpty ? null : team.first.name) : c.name(lead.staffId);
    final install = steps.where((s) => s.recipeKey == 'install').firstOrNull;
    final usual = c.usualDays(install);
    // the team installs today when the material went out today; else the install step's day
    final outToday = steps.any((s) => (s.recipeKey == 'dispatch' || s.recipeKey == 'serials') && s.doneAt != null && Ist.daysBetween(Ist.dayOf(s.doneAt!), Ist.dayOf(c.now)) == 0);
    final String when;
    if (install == null) {
      when = '';
    } else if (install.isDone) {
      when = install.doneAt == null ? '' : dayLower(Ist.of(install.doneAt!), c.now);
    } else if (outToday) {
      when = 'today';
    } else {
      when = dayLower(Ist.of(stepDueAt(install, steps, j.stageSince, usual)), c.now);
    }
    final teamLine = [
      if (leadName != null) team.length > 1 ? "$leadName's team of ${team.length}" : "$leadName's team",
      if (when.isNotEmpty) when,
    ].join(' · ');

    // the gate before installation: the loan sanctioned, or the before-dispatch payment verified
    final String gateWords;
    final ArkaStatus gateColor;
    if (j.isLoan) {
      final loan = c.detail.loan;
      final past = loan != null && (loan.done || c.names.position('loan', loan.step) > c.names.position('loan', 'sanction'));
      final sanctioned = past || c.detail.steps.any((s) => s.recipeKey == 'loan_sanctioned' && s.isDone);
      gateWords = sanctioned ? 'Loan sanctioned and checked' : 'Loan not sanctioned yet';
      gateColor = sanctioned ? ArkaStatus.ok : ArkaStatus.cust;
    } else {
      final verified = c.detail.steps.any((s) => s.recipeKey == 'cash_before_dispatch' && s.isDone);
      gateWords = verified ? 'Before-dispatch payment verified' : 'Before-dispatch payment not verified';
      gateColor = verified ? ArkaStatus.ok : ArkaStatus.late;
    }

    return [
      JobHeader(name: j.customerName, lines: [
        [j.systemWords, j.isLoan ? '${c.bank ?? 'Bank'} loan' : 'own funds', if (j.customerArea != null) j.customerArea!].join(' · '),
        teamLine,
      ], bottom: 14),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('$done of ${steps.length} steps done', style: ArkaType.titleBold)),
            ArkaTag(gateWords, status: gateColor),
          ]),
          Padding(padding: const EdgeInsets.only(top: 10), child: ArkaProgress(value: steps.isEmpty ? 0 : done / steps.length)),
        ]),
      ),
      const ArkaLabel("Today's checklist"),
      if (steps.isEmpty)
        const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'No installation steps on this job')])
      else
        ArkaGroup(children: [for (final s in steps) _cell(context, c, s, open: current && s.isTodo && s.id == waiting?.id)]),
      ArkaNote(
        icon: ArkaIcons.badgeCheck,
        kind: ArkaNoteKind.mint,
        text: 'The stage closes only when the photos, the serials and the ${kw(j.systemKw)} capacity all match'
            '${c.settings.capacityTolerancePercent > 0 ? ', within ${plainNumber(c.settings.capacityTolerancePercent)}%' : ''}.',
      ),
      const ArkaGap(30),
    ];
  }

  Widget _cell(BuildContext context, JobContext c, JobStep s, {required bool open}) {
    final j = c.job;
    final mine = c.canDoStep(s);
    final String? line;
    final String title;
    switch (s.recipeKey) {
      case 'dispatch':
        final items = RegExp(r'^(\d+) items').firstMatch(s.note ?? '')?.group(1);
        title = s.isDone ? 'Dispatch list${items == null ? ' ticked' : ': $items items'}' : 'Dispatch list';
        line = s.isDone ? _doneLine(c, s, extra: s.proofPath == null ? null : 'loading photo') : '${c.name(s.ownerId)} · with a loading photo';
      case 'serials':
        final panels = RegExp(r'^(\d+) panels').firstMatch(s.note ?? '')?.group(1);
        title = s.isDone ? 'Serials: ${panels == null ? 'scanned' : '$panels panels and the inverter'}' : 'Serials: the panels and the inverter';
        line = s.isDone ? _doneLine(c, s, extra: 'they match the kit') : '${c.name(s.ownerId)} · at dispatch, or on the roof at the latest';
      case 'install':
        title = s.isDone ? 'Installed${s.value == null ? '' : ', ${s.value} kW'}' : 'Install, with the after photos';
        line = s.isDone ? _doneLine(c, s) : 'Every module must show in the array photo';
      case 'install_check':
        title = '${c.name(s.ownerId)} checks the installation';
        line = s.isDone ? _doneLine(c, s) : 'Against the QC list and the after photos; problems come back as fix tasks';
      case 'install_approve':
        title = '${c.name(s.ownerId)} approves';
        line = s.isDone ? _doneLine(c, s) : 'The final approval before the inspection is asked for';
      case 'wcr_signed':
        title = 'Customer signs the handover and the WCR';
        line = s.isDone ? _doneLine(c, s) : 'The app fills in the WCR for the bank';
      default:
        title = s.title;
        line = stepLine(s: s, staff: c.staff, now: c.now, current: open);
    }
    final opensPage = s.recipeKey == 'dispatch' || s.recipeKey == 'serials';
    final showPhotos = s.recipeKey == 'install' && open;
    return StepCell(
      check: s.isDone ? ArkaCheckState.done : (open ? ArkaCheckState.part : ArkaCheckState.open),
      title: title,
      bold: open,
      line: line,
      background: open ? ArkaColors.attentionRow : ArkaColors.card,
      chevron: opensPage,
      below: showPhotos
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [for (final p in afterPhotos) ArkaTag(p, status: ArkaStatus.wait, small: true)]),
              if (mine)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ArkaButton('Done, with the installed kW', icon: ArkaIcons.camera, small: true,
                      onPressed: () => openJobSheet(context, j.id, (_) => StepDoneSheet(c: c, step: s), done: 'Installed. ${c.name(c.detail.steps.where((x) => x.recipeKey == 'install_check').firstOrNull?.ownerId)} checks next.')),
                ),
            ])
          : null,
      trailing: open && mine && !opensPage && !showPhotos ? ArkaButton(stepButtonWords(s), kind: ArkaButtonKind.tint, small: true, onPressed: () => doStep(context, c, s)) : null,
      onTap: opensPage ? () => context.push('/jobs/${j.id}/${s.recipeKey == 'dispatch' ? 'dispatch' : 'serials'}') : (open && mine && !showPhotos ? () => doStep(context, c, s) : null),
    );
  }

  String _doneLine(JobContext c, JobStep s, {String? extra}) => [
        if (s.doneAt != null) '${clockWords(s.doneAt!)}${Ist.daysBetween(Ist.dayOf(s.doneAt!), Ist.dayOf(c.now)) == 0 ? '' : ', ${momentShort(s.doneAt, now: c.now)}'}',
        c.name(s.doneBy),
        if (extra != null) extra,
      ].join(' · ');
}
