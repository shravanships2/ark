import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../my_day/my_day_time.dart';

/// The Today feed (note 44): one live list of what just happened across the company (a new lead, a visit
/// booked, a quote sent, a booking, a step done, an installation finished, a payment received, an issue
/// raised), newest first, with who did it and when, and a filter by person. Read only; a tap opens its job
/// or lead. For the CEO and the Founder (today_feed answers View everything and the CEO).

/// One line of today_feed.
class FeedLine {
  const FeedLine({
    required this.at,
    required this.kind,
    required this.title,
    this.staffId,
    this.staffName,
    this.leadId,
    this.jobId,
    this.line,
  });

  factory FeedLine.fromMap(Map<String, dynamic> m) => FeedLine(
        at: DateTime.tryParse('${m['at']}') ?? DateTime.now(),
        kind: (m['kind'] as String?) ?? 'other',
        staffId: m['staff_id'] as String?,
        staffName: _text(m['staff_name']),
        leadId: m['lead_id'] as String?,
        jobId: m['job_id'] as String?,
        title: _text(m['title']) ?? '',
        line: _text(m['line']),
      );

  final DateTime at;
  final String kind;
  final String? staffId;
  final String? staffName;
  final String? leadId;
  final String? jobId;
  final String title;
  final String? line;

  /// Where a tap goes: the job when there is one (a booking, a step, a payment), else the lead.
  String? get route => jobId != null ? '/jobs/$jobId' : (leadId != null ? '/leads/$leadId' : null);
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

/// The icon tile of a line, by what happened (docs/build-14.md, 6.6): a new lead a yellow spark, a visit a
/// blue house, a quote an indigo sheet, a booking or Won a gold trophy, money a gold rupee, a step done an
/// orange tick list, an installation a green hammer, an issue a red warning, a call a green phone. The
/// kinds are the database's; one this app does not know yet gets the plain gray tile.
(IconData, ArkaTileColor) feedLook(String kind) {
  final k = kind.toLowerCase();
  bool has(String w) => k.contains(w);
  if (has('issue')) return (ArkaIcons.problem, ArkaTileColor.red);
  if (has('install')) return (ArkaIcons.build, ArkaTileColor.green);
  if (has('booking') || has('won') || has('booked')) return (LucideIcons.trophy, ArkaTileColor.yellow);
  if (has('payment') || has('receipt') || has('collect') || has('money') || has('refund')) return (ArkaIcons.rupee, ArkaTileColor.yellow);
  if (has('quote')) return (ArkaIcons.quotes, ArkaTileColor.indigo);
  if (has('visit') || has('survey')) return (ArkaIcons.home, ArkaTileColor.blue);
  if (has('step') || has('stage')) return (ArkaIcons.myDay, ArkaTileColor.orange);
  if (has('lead') || has('enquiry')) return (LucideIcons.sparkles, ArkaTileColor.yellow);
  if (has('call')) return (ArkaIcons.call, ArkaTileColor.green);
  if (has('message') || has('whatsapp')) return (ArkaIcons.whatsapp, ArkaTileColor.teal);
  return (ArkaIcons.myDay, ArkaTileColor.gray);
}

/// The people in a feed, in the order they first appear (the newest first), for the filter.
List<({String id, String name})> feedPeople(List<FeedLine> lines) {
  final out = <({String id, String name})>[];
  final seen = <String>{};
  for (final l in lines) {
    final id = l.staffId;
    if (id == null || !seen.add(id)) continue;
    out.add((id: id, name: l.staffName ?? 'Someone'));
  }
  return out;
}

/// The feed newest first (the database sends it so; a line arriving out of order is put right).
List<FeedLine> newestFirst(List<FeedLine> lines) => [...lines]..sort((a, b) => b.at.compareTo(a.at));

/// The tables whose changes make a feed line. A change reloads the feed after 2 seconds, so a burst of
/// writes is one reload.
const Set<String> feedTables = {'leads', 'survey_bookings', 'quotes', 'jobs', 'job_steps', 'collections', 'timeline'};

/// The feed for everyone (null) or one person, today, live.
final todayFeedProvider = FutureProvider.autoDispose.family<List<FeedLine>, String?>((ref, staffId) async {
  watchLive(ref, feedTables, wait: const Duration(seconds: 2));
  await ref.watch(meProvider.future);
  final rows = await Supabase.instance.client.rpc('today_feed', params: {if (staffId != null) 'p_staff': staffId});
  return newestFirst([
    for (final r in rows as List)
      if (r is Map) FeedLine.fromMap(Map<String, dynamic>.from(r)),
  ]);
});

/// "Aryan · ₹54,500 booking amount": who did it, then the line.
String feedSubtitle(FeedLine l) => [if (l.staffName != null) l.staffName!, if (l.line != null) l.line!].join(' · ');

/// One line of the feed as a phone cell: the tile, what happened, who and the line, the time on the right.
class FeedCell extends StatelessWidget {
  const FeedCell({super.key, required this.line, this.onTap});

  final FeedLine line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = feedLook(line.kind);
    final sub = feedSubtitle(line);
    return ArkaCell(
      leading: ArkaTile(icon: icon, color: color),
      title: line.title,
      titleStyle: ArkaType.titleSmall,
      subtitle: sub.isEmpty ? null : sub,
      value: OfficeTime.clock(line.at),
      onTap: onTap,
    );
  }
}

/// One line of the feed as a Windows row.
class FeedRow extends StatelessWidget {
  const FeedRow({super.key, required this.line, this.onTap});

  final FeedLine line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = feedLook(line.kind);
    final sub = feedSubtitle(line);
    return ArkaRow(
      leading: ArkaTile(icon: icon, color: color),
      title: line.title,
      subtitle: sub.isEmpty ? null : sub,
      trailing: Text(OfficeTime.clock(line.at), style: ArkaType.small.copyWith(fontFeatures: ArkaType.tabular)),
      onTap: onTap,
    );
  }
}

/// The feed on Home: the latest few lines and See all (the Today page).
class TodayFeedCard extends ConsumerWidget {
  const TodayFeedCard({super.key, this.wide = false, this.count = 5});

  final bool wide;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(todayFeedProvider(null));
    void open(FeedLine l) {
      final r = l.route;
      if (r != null) context.push(r);
    }

    void all() => context.push('/home/today');
    final lines = feed.valueOrNull;
    final total = lines?.length;
    if (wide) {
      return ArkaWinCard(
        title: 'Today',
        trailing: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: all,
          child: Text(total == null || total == 0 ? 'Open' : 'See all $total', style: ArkaType.labelAction),
        ),
        children: [
          ArkaRows(children: [
            if (feed.hasError && lines == null)
              ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The feed could not load', subtitle: _why(feed.error!)),
            if (lines == null && !feed.hasError) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray), title: 'Looking at today'),
            if (lines != null && lines.isEmpty)
              const ArkaRow(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft), title: 'Nothing has happened yet today', subtitle: 'New leads, visits, quotes, bookings, steps, payments and issues show here as they happen'),
            for (final l in (lines ?? const <FeedLine>[]).take(count)) FeedRow(line: l, onTap: l.route == null ? null : () => open(l)),
          ]),
        ],
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Today', action: total == null || total <= count ? null : 'See all', onAction: all, trailing: total == null || total <= count ? Text('${total ?? ''}', style: ArkaType.label) : null),
      ArkaGroup(children: [
        if (feed.hasError && lines == null)
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The feed could not load', subtitle: _why(feed.error!), dense: true),
        if (lines == null && !feed.hasError) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray), title: 'Looking at today', dense: true),
        if (lines != null && lines.isEmpty)
          const ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft),
            title: 'Nothing has happened yet today',
            subtitle: 'New leads, visits, quotes, bookings, steps, payments and issues show here as they happen',
            dense: true,
          ),
        for (final l in (lines ?? const <FeedLine>[]).take(count)) FeedCell(line: l, onTap: l.route == null ? null : () => open(l)),
      ]),
    ]);
  }
}

String _why(Object error) {
  final text = error is PostgrestException ? error.message : '$error';
  if (text.contains('not_allowed')) return 'Your role does not see the Today feed.';
  return 'Check the network; it loads again by itself.';
}

/// The Today page (/home/today): the whole feed with a filter by person.
class TodayFeedScreen extends ConsumerStatefulWidget {
  const TodayFeedScreen({super.key, this.staffId});

  /// The person to start on; null for everyone.
  final String? staffId;

  @override
  ConsumerState<TodayFeedScreen> createState() => _TodayFeedScreenState();
}

class _TodayFeedScreenState extends ConsumerState<TodayFeedScreen> {
  late String? _staff = widget.staffId;

  Future<void> _refresh() async {
    ref.read(liveHubProvider).resync();
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  void _open(FeedLine l) {
    final r = l.route;
    if (r != null) context.push(r);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final everyone = ref.watch(todayFeedProvider(null));
    final shown = _staff == null ? everyone : ref.watch(todayFeedProvider(_staff));
    final people = feedPeople(everyone.valueOrNull ?? const []);
    final lines = shown.valueOrNull;
    final wide = ArkaFrame.isWide(context);
    final chips = [
      ArkaChip('Everyone', state: _staff == null ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _staff = null)),
      for (final p in people)
        ArkaChip(p.name, state: _staff == p.id ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _staff = p.id)),
    ];
    final empty = _staff == null ? 'Nothing has happened yet today.' : 'Nothing from this person yet today.';
    final sub = [OfficeTime.longDate(now), if (lines != null) lines.length == 1 ? '1 thing so far' : '${lines.length} things so far'].join(' · ');
    if (wide) {
      return ArkaWinPage(onRefresh: _refresh, children: [
        const ArkaCrumb(first: 'Home', firstPath: '/home', name: 'Today'),
        ArkaTop(title: 'Today', sub: sub),
        ArkaChips(padding: EdgeInsets.zero, children: chips),
        ArkaWinCard(children: [
          ArkaRows(children: [
            if (shown.hasError && lines == null)
              ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The feed could not load', subtitle: _why(shown.error!)),
            if (lines == null && !shown.hasError) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray), title: 'Looking at today'),
            if (lines != null && lines.isEmpty) ArkaRow(leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft), title: empty),
            for (final l in lines ?? const <FeedLine>[]) FeedRow(line: l, onTap: l.route == null ? null : () => _open(l)),
          ]),
        ]),
        Text('Read only. A line opens its job or lead. Newest first; it follows what happens on every phone and PC.', style: ArkaType.tiny),
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(title: 'Today', back: 'Home', onBack: () => context.canPop() ? context.pop() : context.go('/home')),
      onRefresh: _refresh,
      children: [
        const ArkaGap(8),
        ArkaChips(children: chips),
        ArkaLabel(OfficeTime.longDate(now), trailing: lines == null ? null : Text('${lines.length}', style: ArkaType.label)),
        ArkaGroup(children: [
          if (shown.hasError && lines == null)
            ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The feed could not load', subtitle: _why(shown.error!), dense: true),
          if (lines == null && !shown.hasError) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray), title: 'Looking at today', dense: true),
          if (lines != null && lines.isEmpty) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft), title: empty, dense: true),
          for (final l in lines ?? const <FeedLine>[]) FeedCell(line: l, onTap: l.route == null ? null : () => _open(l)),
        ]),
        const ArkaCaption('Read only. A line opens its job or lead. Newest first; it follows what happens on every phone and PC.'),
      ],
    );
  }
}
