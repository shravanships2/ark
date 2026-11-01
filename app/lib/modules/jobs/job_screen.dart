import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import 'job_access.dart';
import 'job_money.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

/// The job page: who and what, the stage path with the current stage's steps to do, money and the loan
/// track for those who see money, the documents checklist, people on the job, every stage, service
/// tickets, cancelling, and the activity.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(jobDetailProvider(id));
    Future<void> refresh() async {
      ref.invalidate(jobDetailProvider(id));
      try {
        await ref.read(jobDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    final loaded = detail.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(loaded == null ? 'Job' : loaded.job.jobNo),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: detail.when(
          loading: () => const LoadingList('Opening the job'),
          error: (e, _) => ListView(children: [
            Note(icon: Icons.wifi_off_rounded, text: 'The job did not load. ${JobsRepository.explain(e)}', gold: true),
          ]),
          data: (d) => d == null
              ? ListView(children: const [
                  Note(icon: Icons.info_outline, text: 'This job is not on your list. It may belong to another team, or it is no longer there.'),
                ])
              : _JobBody(detail: d),
        ),
      ),
    );
  }
}

class _JobBody extends ConsumerWidget {
  const _JobBody({required this.detail});

  final JobDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = JobContext.watch(ref, detail);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 1000;
      final side = sideFor(box.maxWidth, wide ? 1240 : 720);
      final padding = EdgeInsets.fromLTRB(side, 0, side, 32);
      if (wide) {
        return ListView(padding: padding, children: [
          _Header(c: c),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 11,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _NowSection(c: c),
                _AllStages(c: c),
                _PeopleSection(c: c),
                _Activity(c: c),
              ]),
            ),
            Expanded(
              flex: 9,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                MoneySection(c: c),
                LoanSection(c: c),
                DocumentsSection(c: c),
                ServiceSection(c: c),
                CancelSection(c: c),
              ]),
            ),
          ]),
        ]);
      }
      return ListView(padding: padding, children: [
        _Header(c: c),
        _NowSection(c: c),
        MoneySection(c: c),
        LoanSection(c: c),
        DocumentsSection(c: c),
        _PeopleSection(c: c),
        _AllStages(c: c),
        ServiceSection(c: c),
        CancelSection(c: c),
        _Activity(c: c),
      ]);
    });
  }
}

// ------------------------------------------------------------------ who and what

class _Header extends StatelessWidget {
  const _Header({required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final bank = c.detail.loan?.bank;
    final pay = j.isLoan ? (bank == null ? 'bank loan' : '$bank loan') : 'own funds';
    final lines = [
      [j.jobNo, j.systemWords, if (j.isCommercial) 'commercial', pay].join(' · '),
      [if (j.customerArea != null) j.customerArea!, if (j.discom != null) j.discom!].join(' · '),
    ];
    final age = j.portalAgeDays;
    final pills = <Widget>[
      if (j.cancelAsked) tonePill('Cancel asked', 'late'),
      if (j.isCancelled) tonePill('Cancelled', 'wait'),
      if (j.givesUpSubsidy) tonePill('Give It Up: no subsidy', 'cust'),
      if (age != null)
        tonePill('Portal age ${dayCount(age)}', age >= c.settings.portalAgeRedDays ? 'late' : age >= c.settings.portalAgeAmberDays ? 'cust' : 'wait'),
      if (j.installedKw != null) tonePill('Installed ${kw(j.installedKw)}', 'ok'),
    ];
    final second = j.secondContactPhone;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: JobCard(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.home_outlined, color: ArkaColors.tintDark),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(j.customerName,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: ArkaColors.ink)),
              for (final l in lines)
                if (l.isNotEmpty) Text(l, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
            ]),
          ),
        ]),
        if (pills.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: pills)),
        const Divider(height: 24, color: ArkaColors.sep2),
        Wrap(spacing: 4, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final p in j.customerPhones) _PhoneButton(phone: p),
          if (second != null) _PhoneButton(phone: second, who: j.secondContactName ?? 'Second contact'),
          if (j.leadId.isNotEmpty)
            TextButton.icon(
              onPressed: () => context.push('/leads/${j.leadId}'),
              icon: const Icon(Icons.history, size: 18),
              label: const Text('Lead and sales history'),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Booked ${momentDay(j.bookedAt)} by ${c.name(j.bookedBy)}'
            '${j.salesExecutiveName == null ? '' : ' · sales executive ${j.salesExecutiveName}'}',
            style: const TextStyle(fontSize: 12, color: ArkaColors.ink3),
          ),
        ),
      ]),
    );
  }
}

/// A phone number to copy (calling from the app comes with the phone-call package).
class _PhoneButton extends StatelessWidget {
  const _PhoneButton({required this.phone, this.who});

  final String phone;
  final String? who;

  @override
  Widget build(BuildContext context) {
    final spaced = phone.length == 10 ? '${phone.substring(0, 5)} ${phone.substring(5)}' : phone;
    final name = who;
    return Tooltip(
      message: 'Copy the number',
      child: TextButton.icon(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: phone));
          messenger.showSnackBar(SnackBar(content: Text('$spaced copied.')));
        },
        icon: const Icon(Icons.content_copy, size: 18),
        label: Text(name == null ? spaced : '$name, $spaced'),
      ),
    );
  }
}

// ------------------------------------------------------------------ the stage now and its steps

class _NowSection extends StatelessWidget {
  const _NowSection({required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final names = c.names;
    final steps = c.detail.currentSteps;
    final pos = names.position('job', j.stage);
    final total = names.stageCount;
    final next = c.detail.nextStage(names);
    final waiting = waitingStep(steps);
    final status = jobStatus(job: j, waiting: waiting, usualDays: c.recipe[waiting?.recipeKey]?.dueDays, now: DateTime.now().toUtc());
    final done = steps.where((s) => !s.isTodo).length;
    final open = steps.where((s) => s.isTodo && !s.optional).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('Now'),
      JobCard(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text('${names.stage(j.stage)} · stage $pos of $total',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ArkaColors.ink)),
          ),
          const SizedBox(width: 8),
          StatusPill(status),
        ]),
        const SizedBox(height: 14),
        StagePath(total: total, now: pos, big: true, stopped: j.isCancelled),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('${pos - 1} of $total stages done', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2))),
          if (next != null) Text('Next: ${names.stage(next)}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Here since ${momentDay(j.stageSince)} · $done of ${steps.length} steps done',
              style: const TextStyle(fontSize: 12, color: ArkaColors.ink3)),
        ),
      ]),
      const SizedBox(height: 10),
      if (steps.isNotEmpty) Group(children: [for (final s in steps) _StepRow(c: c, step: s, actions: true)]),
      _moveOn(context, next, open),
      ..._stageNotes(),
    ]);
  }

  Widget _moveOn(BuildContext context, String? next, int open) {
    final j = c.job;
    final names = c.names;
    if (j.isCancelled) return const Caption('This job is cancelled. Its steps stay as they were.');
    if (next == null) return const Caption('Service is the last stage. It runs for 5 years: AMC visits and complaints are below.');
    if (open > 0) {
      return Caption('$open required ${open == 1 ? 'step' : 'steps'} left before ${names.numbered(next)}. '
          'Steps marked "if needed" do not hold the stage.');
    }
    if (!c.canMoveOn) return Caption('Every required step is done. The office or a step owner moves it to ${names.numbered(next)}.');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: FilledButton.icon(
        onPressed: () => openJobDialog(context, j.id, NextStageDialog(c: c, next: next), done: 'Moved to ${names.stage(next)}.'),
        icon: const Icon(Icons.arrow_forward),
        label: Text('Move to ${names.numbered(next)}'),
      ),
    );
  }

  List<Widget> _stageNotes() {
    final j = c.job;
    if (j.isCancelled) return const [];
    switch (j.stage) {
      case 'registration':
        return const [
          Note(
            icon: Icons.info_outline,
            text: 'Approve the agreement last. Until it is approved the portal keeps Upload Installation locked, and any '
                'edit after approval cancels it.',
          ),
        ];
      case 'payment':
        return [
          Note(
            icon: Icons.info_outline,
            text: j.isLoan
                ? 'Installation starts once the loan is sanctioned and checked by the bank. It does not wait for the bank\'s money.'
                : 'Dispatch waits for the 50% before dispatch, verified against the bank.',
          ),
        ];
      case 'installation':
        return [
          Note(
            icon: Icons.wb_sunny_outlined,
            text: 'The stage closes only when the installed kW matches the applied ${kw(j.systemKw)} within '
                '${plainNumber(c.settings.capacityTolerancePercent)}%, and the manager or the owner approves.',
          ),
        ];
    }
    return const [];
  }
}

/// The step's line under its title: who did it and when, or who will do it and by when.
String stepLine(JobContext c, JobStep s) {
  if (s.isDone) {
    return [
      momentDay(s.doneAt),
      c.name(s.doneBy),
      if (s.value != null) s.value!,
      if (s.proofPath != null) 'photo saved',
    ].join(' · ');
  }
  if (s.isSkipped) return [s.note ?? 'Not needed', c.name(s.doneBy)].join(' · ');
  switch (s.recipeKey) {
    case 'token':
      return 'Done at Won, with the receipt photo';
    case 'scan_documents':
      return 'Done by itself when every required document is in';
    case 'verify_documents':
      return 'Done by itself when every required document is verified';
  }
  final who = c.name(s.ownerId);
  if (c.locked(s)) return '$who · waits for the customer\'s agreement approval';
  final current = s.stage == c.job.stage && c.active;
  final usual = c.recipe[s.recipeKey]?.dueDays;
  switch (s.kind) {
    case 'check':
      return [
        who,
        if (current && s.nextCheckOn != null) 'next check ${dayWords(s.nextCheckOn)}',
        if (usual != null) 'usually ${dayCount(usual)}',
      ].join(' · ');
    case 'ask':
      return '$who asks the customer';
  }
  if (current && usual != null) {
    final due = c.job.stageSince.add(Duration(days: usual));
    final past = due.isBefore(DateTime.now().toUtc());
    return '$who · ${past ? 'was due' : 'due'} ${momentWords(due)}';
  }
  return who;
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.c, required this.step, this.actions = false});

  final JobContext c;
  final JobStep step;

  /// The current stage's list shows the Done button; the all-stages list opens the step instead.
  final bool actions;

  @override
  Widget build(BuildContext context) {
    final s = step;
    final locked = c.locked(s);
    final (IconData icon, Color color) = s.isDone
        ? (Icons.check_circle, ArkaColors.ok)
        : s.isSkipped
            ? (Icons.remove_circle_outline, ArkaColors.ink3)
            : locked
                ? (Icons.lock_outline, ArkaColors.ink3)
                : switch (s.kind) {
                    'check' => (Icons.schedule, ArkaColors.out),
                    'ask' => (Icons.person_outline, ArkaColors.cust),
                    _ => (Icons.radio_button_unchecked, ArkaColors.ink3),
                  };
    final canDo = actions && c.canDoStep(s) && !locked;
    return InkWell(
      onTap: () => showStepSheet(context, c, s),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 22, color: color)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (s.isTodo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Wrap(spacing: 6, runSpacing: 4, children: [
                    _KindTag(s.kind),
                    if (s.optional) tonePill('If needed', 'wait'),
                    if (locked) tonePill('Locked', 'wait'),
                  ]),
                ),
              Text(
                s.title,
                style: TextStyle(
                  fontSize: 15,
                  color: s.isSkipped ? ArkaColors.ink3 : ArkaColors.ink,
                  decoration: s.isSkipped ? TextDecoration.lineThrough : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(stepLine(c, s), style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
            ]),
          ),
          if (canDo)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TextButton(
                onPressed: () => openJobDialog(context, c.job.id, StepDoneDialog(c: c, step: s), done: '${s.title}: done.'),
                child: const Text('Done'),
              ),
            ),
        ]),
      ),
    );
  }
}

/// DO, CHECK or ASK, as the process canvas marks them.
class _KindTag extends StatelessWidget {
  const _KindTag(this.kind);

  final String kind;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (kind) {
      'check' => (ArkaColors.out, ArkaColors.outBg),
      'ask' => (ArkaColors.cust, ArkaColors.custBg),
      _ => (ArkaColors.tintDark, ArkaColors.mint),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
      child: Text(wordFor(kindWords, kind).toUpperCase(),
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: fg)),
    );
  }
}

// ------------------------------------------------------------------ every stage

class _AllStages extends StatelessWidget {
  const _AllStages({required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final here = c.names.position('job', c.job.stage);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('All stages'),
      Group(children: [
        for (final st in c.names.jobStages) _StageTile(c: c, stage: st.key, position: st.position, label: st.label, here: here),
      ]),
      const Caption('Tap a stage to see its steps: who did each one and when, or who will do it.'),
    ]);
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({required this.c, required this.stage, required this.position, required this.label, required this.here});

  final JobContext c;
  final String stage;
  final int position;
  final String label;
  final int here;

  @override
  Widget build(BuildContext context) {
    final steps = c.detail.stepsOf(stage);
    final title = Text('$position $label',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: steps.isEmpty ? ArkaColors.ink3 : ArkaColors.ink));
    if (steps.isEmpty) {
      return ListTile(
        leading: const SizedBox(width: 22, child: Icon(Icons.remove, color: ArkaColors.ink3)),
        title: title,
        subtitle: const Text('Not on this job', style: TextStyle(fontSize: 13, color: ArkaColors.ink2)),
      );
    }
    final done = steps.where((s) => !s.isTodo).length;
    final visit = c.detail.lastVisit(stage);
    final String sub;
    final Widget mark;
    if (position < here) {
      final left = visit?.leftAt;
      sub = [if (left != null) 'Done ${momentDay(left)}', '$done of ${steps.length} steps'].join(' · ');
      mark = const CircleAvatar(radius: 11, backgroundColor: ArkaColors.tint, child: Icon(Icons.check, size: 14, color: Colors.white));
    } else if (position == here) {
      sub = c.job.isCancelled ? 'Stopped here · $done of ${steps.length} steps done' : 'Now · $done of ${steps.length} steps done';
      mark = Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.job.isCancelled ? ArkaColors.late : ArkaColors.gold, width: 2)),
        child: Center(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.job.isCancelled ? ArkaColors.late : ArkaColors.gold),
          ),
        ),
      );
    } else {
      final owners = <String>{for (final s in steps) c.name(s.ownerId)};
      sub = 'With ${owners.join(', ')}';
      mark = Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ArkaColors.sep, width: 2)),
      );
    }
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: mark,
      title: title,
      subtitle: Text(sub, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
      children: [for (final s in steps) _StepRow(c: c, step: s)],
    );
  }
}

// ------------------------------------------------------------------ people on the job

class _PeopleSection extends StatelessWidget {
  const _PeopleSection({required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final order = personRoleWords.keys.toList();
    int rank(String role) {
      final i = order.indexOf(role);
      return i < 0 ? order.length : i;
    }

    final people = [...c.detail.people]..sort((a, b) => rank(a.role).compareTo(rank(b.role)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('People on the job'),
      Group(children: [
        if (people.isEmpty) const Cell(icon: Icons.person_off_outlined, title: 'Nobody yet'),
        for (final p in people)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Initials(c.name(p.staffId), size: 32),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name(p.staffId), style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
                  Text('${wordFor(personRoleWords, p.role)} · since ${momentDay(p.addedAt)}',
                      style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ]),
              ),
            ]),
          ),
      ]),
      if (c.canAddPerson)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openJobDialog(context, c.job.id, AddPersonDialog(c: c), done: 'Added to the job.'),
              icon: const Icon(Icons.person_add_outlined, size: 18),
              label: const Text('Add a person'),
            ),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ activity

class _Activity extends StatefulWidget {
  const _Activity({required this.c});

  final JobContext c;

  @override
  State<_Activity> createState() => _ActivityState();
}

class _ActivityState extends State<_Activity> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final lines = widget.c.detail.timeline;
    if (lines.isEmpty) return const SizedBox.shrink();
    final shown = _all ? lines : lines.take(8).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('Activity'),
      Group(children: [
        for (final l in shown)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.summary, style: const TextStyle(fontSize: 14, color: ArkaColors.ink)),
              if (l.note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('"${l.note}"', style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: ArkaColors.ink2)),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(momentWords(l.at), style: const TextStyle(fontSize: 12, color: ArkaColors.ink3)),
              ),
            ]),
          ),
      ]),
      if (lines.length > shown.length)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: () => setState(() => _all = true), child: Text('Show all ${lines.length}')),
          ),
        ),
      if (_all && lines.length >= 40) const Caption('The latest 40 lines. The sales history is on the lead.'),
    ]);
  }
}
