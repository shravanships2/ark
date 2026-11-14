import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_photo.dart';
import 'location_models.dart';
import 'location_repository.dart';
import 'location_trail.dart';

/// The location trail for the CEO and those who see attendance (note 46): one "last seen" line per tracked
/// person, and a person's day as a list of stops with times, not a live map. Read only.

/// The words of a person's last seen line and its tag.
({String line, String tag, ArkaStatus status}) lastSeenWords(LastSeen p, DateTime now) {
  final where = p.placeName == null ? '' : ', ${p.placeName}';
  final seen = p.lastAt == null ? null : 'Last seen ${OfficeTime.when(p.lastAt!, now)}$where';
  if (p.silent) {
    return (line: seen == null ? 'Checked in; the phone has sent nothing yet' : '$seen; nothing from the phone since', tag: 'Silent', status: ArkaStatus.late);
  }
  if (p.checkedIn) return (line: seen ?? 'Checked in; no stop sent yet', tag: 'In', status: ArkaStatus.ok);
  if (p.lastAt != null) return (line: seen!, tag: 'Out', status: ArkaStatus.wait);
  return (line: 'Not checked in today', tag: 'Not in', status: ArkaStatus.wait);
}

/// The icon tile of a stop: an office, a DISCOM office, a bank, a customer's site, or an area.
(IconData, ArkaTileColor) stopLook(DayStop s) {
  if (s.leadId != null) return (ArkaIcons.home, ArkaTileColor.blue);
  return switch (s.placeKind) {
    'office' => (LucideIcons.building, ArkaTileColor.green),
    'discom' => (ArkaIcons.discom, ArkaTileColor.orange),
    'bank' => (ArkaIcons.bank, ArkaTileColor.indigo),
    'other' => (ArkaIcons.place, ArkaTileColor.teal),
    _ => (ArkaIcons.place, ArkaTileColor.gray),
  };
}

/// "10:05 am to 11:30 am".
String stopTimes(DayStop s) => s.leftAt == null ? 'Came ${OfficeTime.clock(s.arrivedAt)}' : '${OfficeTime.clock(s.arrivedAt)} to ${OfficeTime.clock(s.leftAt!)}';

/// The last 7 office days, today first (the stops are kept 7 days).
List<DateTime> trailDays(DateTime now) => [for (var i = 0; i < 7; i++) OfficeTime.dayOf(now).subtract(Duration(days: i))];

/// "Today", "Yesterday", "Wed 11 Nov".
String dayWord(DateTime day, DateTime now) {
  final d = OfficeTime.dayOf(now).difference(day).inDays;
  if (d == 0) return 'Today';
  if (d == 1) return 'Yesterday';
  return OfficeTime.date(day);
}

Future<void> _openStop(DayStop s) async {
  if (s.lat == null || s.lng == null) return;
  await openMaps(lat: s.lat, lng: s.lng, query: s.placeName);
}

/// /location: where each tracked person was last seen today.
class LastSeenScreen extends ConsumerWidget {
  const LastSeenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final seen = ref.watch(teamLastSeenProvider);
    final rows = seen.valueOrNull;
    final wide = ArkaFrame.isWide(context);
    Future<void> refresh() async {
      ref.read(liveHubProvider).resync();
      ref.invalidate(teamLastSeenProvider);
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }

    void open(LastSeen p) => context.push('/location/${p.staffId}?name=${Uri.encodeQueryComponent(p.name)}');
    final inCount = rows?.where((p) => p.checkedIn).length;
    final silent = rows?.where((p) => p.silent).length ?? 0;
    final sub = [
      OfficeTime.longDate(now),
      if (rows != null) '$inCount of ${rows.length} checked in',
      if (silent > 0) silent == 1 ? '1 silent' : '$silent silent',
    ].join(' · ');
    const caption = 'Only people marked as tracked, only from check-in to check-out. Each phone sends where it '
        'stopped (5 minutes or more in one place) every 15 minutes; Silent means a checked-in phone has sent '
        'nothing for 20 minutes. Stops are kept 7 days.';

    Widget cell(LastSeen p) {
      final w = lastSeenWords(p, now);
      return ArkaCell(
        leading: PersonAvatar(staffId: p.staffId, name: p.name),
        title: p.name,
        subtitle: w.line,
        subtitleStyle: p.silent ? ArkaType.subRed : null,
        trailing: ArkaTag(w.tag, status: w.status, small: true),
        chevron: true,
        onTap: () => open(p),
      );
    }

    Widget row(LastSeen p) {
      final w = lastSeenWords(p, now);
      return ArkaRow(
        leading: PersonAvatar(staffId: p.staffId, name: p.name, size: ArkaAvatarSize.sm),
        title: p.name,
        subtitleWidget: Text(w.line, style: p.silent ? ArkaType.subRed : ArkaType.small),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [ArkaTag(w.tag, status: w.status, small: true), const SizedBox(width: 10), const ArkaChevron()]),
        onTap: () => open(p),
      );
    }

    if (wide) {
      return ArkaWinPage(onRefresh: refresh, children: [
        const ArkaCrumb(first: 'Home', firstPath: '/home', name: 'Last seen'),
        ArkaTop(title: 'Last seen', sub: sub),
        ArkaWinCard(children: [
          ArkaRows(children: [
            if (seen.hasError && rows == null)
              ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'Last seen could not load', subtitle: LocationRepository.explain(seen.error!)),
            if (rows == null && !seen.hasError) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray), title: 'Looking at the team'),
            if (rows != null && rows.isEmpty) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nobody is marked as tracked'),
            for (final p in rows ?? const <LastSeen>[]) row(p),
          ]),
        ]),
        Text(caption, style: ArkaType.tiny),
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(title: 'Last seen', back: 'Home', onBack: () => context.canPop() ? context.pop() : context.go('/home')),
      onRefresh: refresh,
      children: [
        ArkaLabel(OfficeTime.longDate(now), first: true, trailing: rows == null ? null : Text('$inCount of ${rows.length} in', style: ArkaType.label)),
        ArkaGroup(inset: ArkaInset.avatar, children: [
          if (seen.hasError && rows == null)
            ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'Last seen could not load', subtitle: LocationRepository.explain(seen.error!)),
          if (rows == null && !seen.hasError) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray), title: 'Looking at the team', dense: true),
          if (rows != null && rows.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nobody is marked as tracked', dense: true),
          for (final p in rows ?? const <LastSeen>[]) cell(p),
        ]),
        const ArkaCaption(caption),
      ],
    );
  }
}

/// /location/:staff?name=&day=: a person's day as a list of stops with times, for the last 7 days.
class DayStopsScreen extends ConsumerStatefulWidget {
  const DayStopsScreen({super.key, required this.staffId, this.name, this.day});

  final String staffId;
  final String? name;

  /// The office day, "yyyy-mm-dd"; null for today.
  final String? day;

  @override
  ConsumerState<DayStopsScreen> createState() => _DayStopsScreenState();
}

class _DayStopsScreenState extends ConsumerState<DayStopsScreen> {
  String? _day;

  @override
  void initState() {
    super.initState();
    _day = widget.day;
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final days = trailDays(now);
    final day = _day ?? OfficeTime.isoDay(days.first);
    final stops = ref.watch(locationDayProvider((staffId: widget.staffId, day: day)));
    final rows = stops.valueOrNull;
    final wide = ArkaFrame.isWide(context);
    final who = widget.name ?? 'Their';
    final title = widget.name == null ? 'The day of stops' : "$who's day";
    final shownDay = days.firstWhere((d) => OfficeTime.isoDay(d) == day, orElse: () => days.first);
    final total = rows?.fold<Duration>(Duration.zero, (s, x) => s + x.length);
    final sub = [
      dayWord(shownDay, now),
      if (rows != null) rows.length == 1 ? '1 stop' : '${rows.length} stops',
      if (total != null && total > Duration.zero) '${stayWords(total)} at stops',
    ].join(' · ');
    Future<void> refresh() async {
      ref.invalidate(locationDayProvider((staffId: widget.staffId, day: day)));
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }

    final chips = [
      for (final d in days)
        ArkaChip(
          dayWord(d, now),
          state: OfficeTime.isoDay(d) == day ? ArkaChipState.selected : ArkaChipState.plain,
          onTap: () => setState(() => _day = OfficeTime.isoDay(d)),
        ),
    ];
    const caption = 'A stop is 5 minutes or more within about 100 m, named from the places Arka knows (the office, '
        'customers\' sites, the DISCOM offices, bank branches), else the area. Tap a stop to see it on the map.';
    final empty = dayWord(shownDay, now) == 'Today' ? 'No stop yet today' : 'No stops that day';

    if (wide) {
      return ArkaWinPage(onRefresh: refresh, children: [
        ArkaCrumb(first: 'Last seen', firstPath: '/location', name: widget.name ?? 'Day of stops'),
        ArkaTop(title: title, sub: sub),
        ArkaChips(padding: EdgeInsets.zero, children: chips),
        ArkaWinCard(children: [
          ArkaRows(children: [
            if (stops.hasError && rows == null)
              ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The stops could not load', subtitle: LocationRepository.explain(stops.error!)),
            if (rows == null && !stops.hasError) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray), title: 'Looking at the day'),
            if (rows != null && rows.isEmpty) ArkaRow(leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: empty),
            for (final s in rows ?? const <DayStop>[])
              Builder(builder: (context) {
                final (icon, color) = stopLook(s);
                return ArkaRow(
                  leading: ArkaTile(icon: icon, color: color),
                  title: s.placeName ?? 'A place without a name',
                  subtitle: stopTimes(s),
                  trailing: Text(stayWords(s.length), style: ArkaType.small.copyWith(fontFeatures: ArkaType.tabular)),
                  onTap: s.lat == null ? null : () => _openStop(s),
                );
              }),
          ]),
        ]),
        Text(caption, style: ArkaType.tiny),
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(title: title, back: 'Last seen', onBack: () => context.canPop() ? context.pop() : context.go('/location')),
      onRefresh: refresh,
      children: [
        const ArkaGap(8),
        ArkaChips(children: chips),
        ArkaLabel(dayWord(shownDay, now) == 'Today' ? OfficeTime.longDate(now) : dayWord(shownDay, now), trailing: Text(rows == null ? '' : (rows.length == 1 ? '1 stop' : '${rows.length} stops'), style: ArkaType.label)),
        ArkaGroup(children: [
          if (stops.hasError && rows == null)
            ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The stops could not load', subtitle: LocationRepository.explain(stops.error!)),
          if (rows == null && !stops.hasError) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray), title: 'Looking at the day', dense: true),
          if (rows != null && rows.isEmpty) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: empty, dense: true),
          for (final s in rows ?? const <DayStop>[])
            Builder(builder: (context) {
              final (icon, color) = stopLook(s);
              return ArkaCell(
                leading: ArkaTile(icon: icon, color: color),
                title: s.placeName ?? 'A place without a name',
                subtitle: stopTimes(s),
                value: stayWords(s.length),
                onTap: s.lat == null ? null : () => _openStop(s),
              );
            }),
        ]),
        const ArkaCaption(caption),
      ],
    );
  }
}

/// The short why before Android's own question for the location (note 46): stops, not a trail; only from
/// check-in to check-out; who sees it; and "Allow all the time" so it keeps going with Arka in a pocket.
/// Returns true when the person said Allow (Android asks next).
Future<bool> showTrailWhy(BuildContext context, {required bool always}) async {
  final allow = await showArkaSheet<bool>(
    context,
    builder: (sheet) => ArkaSheet(
      title: 'Location while you are checked in',
      subtitle: always ? 'Android asks next: choose Allow all the time.' : 'Android asks next: allow the location for Arka.',
      children: [
        const ArkaGap(14),
        const ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.green),
            title: 'Stops, not a trail',
            subtitle: 'Where you stopped for 5 minutes or more, with the times. No dots in between, and no live map.',
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.blue),
            title: 'Only while checked in',
            subtitle: 'It starts at check-in and stops at check-out. The notification shows while it runs.',
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.team, color: ArkaTileColor.orange),
            title: 'Who sees it',
            subtitle: 'Shravan and those who see attendance, for 7 days. Then it is deleted.',
          ),
        ]),
        if (always)
          const ArkaNote(
            icon: ArkaIcons.info,
            kind: ArkaNoteKind.mint,
            strong: 'All the time',
            text: 'keeps it going while Arka is in your pocket; it still runs only between check-in and check-out.',
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            ArkaButton('Allow', block: true, onPressed: () => Navigator.pop(sheet, true)),
            ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
          ]),
        ),
      ],
    ),
  );
  return allow == true;
}

/// The note on a phone whose trail cannot run while checked in: the location is off, or Arka may not use it.
/// A tap asks again.
class TrailNote extends StatelessWidget {
  const TrailNote({super.key, required this.state, this.onTap});

  final TrailState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = switch (state) {
      TrailState.serviceOff => ('Location is off on this phone.', 'Turn it on: while you are checked in, Arka keeps where you stopped.'),
      TrailState.needsPermission => ('Arka may not use the location.', 'Tap to allow it: while you are checked in, Arka keeps where you stopped.'),
      _ => null,
    };
    if (words == null) return const SizedBox.shrink();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ArkaNote(icon: LucideIcons.mapPinOff, kind: ArkaNoteKind.gold, strong: words.$1, text: words.$2),
    );
  }
}
