import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_sections.dart';
import 'my_day_time.dart';
import 'my_day_widgets.dart';

const Color _chevron = Color(0xFFC7C7CC);

/// My Day at the top of Home: how many left today, how many late, and the next one or two with their
/// time. Every row opens My Day. It reads the same list as the My Day tab, so both show the same.
class MyDaySummary extends ConsumerStatefulWidget {
  const MyDaySummary({super.key});

  @override
  ConsumerState<MyDaySummary> createState() => _MyDaySummaryState();
}

class _MyDaySummaryState extends ConsumerState<MyDaySummary> {
  Timer? _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open() => context.go('/my-day');

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(myDayProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('My Day'),
      day.when(
        loading: () => const Group(children: [Cell(icon: Icons.checklist_rounded, title: 'Looking at your day')]),
        error: (e, _) => Group(children: [
          Cell(
            icon: Icons.wifi_off_rounded,
            title: 'My Day could not load',
            subtitle: MyDayRepository.explain(e),
            trailing: const Icon(Icons.chevron_right, color: _chevron),
            onTap: _open,
          ),
        ]),
        data: _summary,
      ),
    ]);
  }

  Widget _summary(MyDayData d) {
    final now = _now;
    final counts = countDay(d.tasks, now);
    DayTask? oldestLate;
    for (final g in groupDay(d.tasks, now)) {
      if (g.section == DaySection.late && g.tasks.isNotEmpty) oldestLate = g.tasks.first;
    }
    final next = nextUp(d.tasks, now, skipLate: true);
    final help = counts.of(DaySection.help);
    final tomorrow = counts.of(DaySection.tomorrow);
    final parts = [
      if (oldestLate != null) counts.late == 1 ? '1 late: ${oldestLate.title}' : '${counts.late} late, the oldest ${oldestLate.title}',
      if (help > 0) help == 1 ? '1 help request' : '$help help requests',
      if (counts.done > 0) '${counts.done} done',
      if (counts.toDo == 0 && tomorrow > 0) '$tomorrow tomorrow',
      if (counts.toDo == 0 && tomorrow == 0 && counts.done == 0) 'New tasks show on My Day as soon as they are yours',
    ];
    return Group(children: [
      Cell(
        icon: Icons.checklist_rounded,
        tile: counts.late > 0 ? ArkaColors.lateBg : ArkaColors.mint,
        iconColor: counts.late > 0 ? ArkaColors.late : ArkaColors.tintDark,
        title: counts.toDo == 0 ? 'Nothing left for today' : '${counts.toDo} to do today',
        subtitle: parts.isEmpty ? null : parts.join(' · '),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (counts.late > 0) Pill('${counts.late} late', fg: ArkaColors.late, bg: ArkaColors.lateBg),
          const Icon(Icons.chevron_right, color: _chevron),
        ]),
        onTap: _open,
      ),
      for (final t in next) _next(t, d, now),
    ]);
  }

  Widget _next(DayTask t, MyDayData d, DateTime now) {
    final (icon, bg, fg) = kindLook(t.kind, t.filterGroup);
    final area = t.jobId == null ? t.leadArea : d.jobs[t.jobId]?.area;
    final when = OfficeTime.whenCapital(t.dueAt, now);
    final soon = OfficeTime.dayDiff(now, t.dueAt) == 0 && !t.dueAt.isBefore(now) ? OfficeTime.dueIn(t.dueAt, now) : null;
    final help = t.kind == 'help_request';
    final from = help && t.refId != null ? d.names[d.help[t.refId]?.fromStaff] : null;
    final line = [
      if (help) from == null ? 'Help request' : 'Help request from $from' else when,
      if (area != null && !t.title.toLowerCase().contains(area.toLowerCase())) area,
      if (!help && soon != null) soon,
    ];
    return Cell(
      icon: icon,
      tile: bg,
      iconColor: fg,
      title: t.title,
      subtitle: line.join(' · '),
      trailing: const Icon(Icons.chevron_right, color: _chevron),
      onTap: _open,
    );
  }
}
