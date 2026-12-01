import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_photo.dart';
import 'live_models.dart';
import 'live_screens.dart';
import 'location_models.dart';
import 'location_repository.dart';
import 'location_trail.dart';

export 'live_screens.dart' show DayStopsScreen, LiveSettingsScreen;

/// The location trail for the CEO and those who see attendance (note 46): one "last seen" line per tracked
/// person, and a person's day as a list of stops with times. Read only. Build 20 (piece G): Last seen has List and
/// Map, and a person's day opens with the map (live_screens.dart).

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

/// /location: where each tracked person was last seen today, as a list or on the map (Build 20). [back] is the
/// page it was opened from on the phone (More or Home).
class LastSeenScreen extends ConsumerStatefulWidget {
  const LastSeenScreen({super.key, this.back = 'Home'});

  final String back;

  @override
  ConsumerState<LastSeenScreen> createState() => _LastSeenScreenState();
}

class _LastSeenScreenState extends ConsumerState<LastSeenScreen> {
  /// The view chosen on this page; the CEO with Live location on starts on the map.
  bool? _map;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final seen = ref.watch(teamLastSeenProvider);
    final rows = seen.valueOrNull;
    final wide = ArkaFrame.isWide(context);
    final live = liveNow(ref);
    final onMap = _map ?? live;
    Future<void> refresh() async {
      ref.read(liveHubProvider).resync();
      ref.invalidate(teamLastSeenProvider);
      ref.invalidate(livePinsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }

    void open(String staffId, String name) => context.push('/location/$staffId?name=${Uri.encodeQueryComponent(name)}');
    final inCount = rows?.where((p) => p.checkedIn).length;
    final silent = rows?.where((p) => p.silent).length ?? 0;
    final sub = [
      OfficeTime.longDate(now),
      if (rows != null) '$inCount of ${rows.length} checked in',
      if (silent > 0) silent == 1 ? '1 silent' : '$silent silent',
    ].join(' · ');
    const caption = 'Office phones are tracked at any hour; those who see attendance see the day from check-in to '
        'check-out. Each phone sends a position every 10 minutes and its stops (5 minutes or more in one place); Silent '
        'means a checked-in phone has sent nothing for 20 minutes. Kept 7 days.';
    final views = ArkaSegmented<bool>(
      compact: wide,
      items: const [ArkaSegment(false, 'List'), ArkaSegment(true, 'Map')],
      selected: onMap,
      onSelect: (v) => setState(() => _map = v),
    );

    Widget cell(LastSeen p) {
      final w = lastSeenWords(p, now);
      return ArkaCell(
        leading: PersonAvatar(staffId: p.staffId, name: p.name),
        title: p.name,
        subtitle: w.line,
        subtitleStyle: p.silent ? ArkaType.subRed : null,
        trailing: ArkaTag(w.tag, status: w.status, small: true),
        chevron: true,
        onTap: () => open(p.staffId, p.name),
      );
    }

    Widget row(LastSeen p) {
      final w = lastSeenWords(p, now);
      return ArkaRow(
        leading: PersonAvatar(staffId: p.staffId, name: p.name, size: ArkaAvatarSize.sm),
        title: p.name,
        subtitleWidget: Text(w.line, style: p.silent ? ArkaType.subRed : ArkaType.small),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [ArkaTag(w.tag, status: w.status, small: true), const SizedBox(width: 10), const ArkaChevron()]),
        onTap: () => open(p.staffId, p.name),
      );
    }

    if (wide) {
      final pins = ref.watch(livePinsProvider).valueOrNull;
      final mapSub = [
        pins == null ? null : (pins.length == 1 ? '1 office phone' : '${pins.length} office phones'),
        '${OfficeTime.longDate(now)}, ${OfficeTime.clock(now)}',
      ].whereType<String>().join(' · ');
      return ArkaWinPage(onRefresh: refresh, children: [
        const ArkaCrumb(first: 'Home', firstPath: '/home', name: 'Last seen'),
        ArkaTop(title: 'Last seen', sub: onMap ? mapSub : sub, actions: [
          if (live && onMap) const ArkaLiveTag(),
          views,
        ]),
        if (onMap)
          const LastSeenWinMap()
        else ...[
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
        ],
      ]);
    }
    final navBar = ArkaNavBar(title: 'Last seen', back: widget.back, onBack: () => context.canPop() ? context.pop() : context.go('/home'));
    if (onMap) {
      return ArkaPage.fill(
        navBar: navBar,
        body: Column(children: [
          Padding(padding: const EdgeInsets.only(top: 8, bottom: 12), child: views),
          Expanded(child: LastSeenMapView(onOpen: (LivePin p) => open(p.staffId, p.name))),
        ]),
      );
    }
    return ArkaPage(
      navBar: navBar,
      onRefresh: refresh,
      children: [
        Padding(padding: const EdgeInsets.only(top: 8), child: views),
        ArkaLabel(OfficeTime.longDate(now), trailing: rows == null ? null : Text('$inCount of ${rows.length} in', style: ArkaType.label)),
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

/// The short why before Android's own question for the location (note 46; Build 20, R89): an office phone shares
/// its location at any hour; who sees what; and "Allow all the time" so it keeps going with Arka closed.
/// Returns true when the person said Allow (Android asks next).
Future<bool> showTrailWhy(BuildContext context, {required bool always}) async {
  final allow = await showArkaSheet<bool>(
    context,
    builder: (sheet) => ArkaSheet(
      title: 'Location on this office phone',
      subtitle: always ? 'Android asks next: choose Allow all the time.' : 'Android asks next: allow the location for Arka.',
      children: [
        const ArkaGap(14),
        const ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.green),
            title: 'A position every 10 minutes',
            subtitle: 'Where this phone is, at any hour, as the company rule on office phones says, and where you stopped while checked in.',
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.blue),
            title: 'Always shown',
            subtitle: "Android shows Arka's notice and the location mark the whole time. Nothing is hidden.",
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.team, color: ArkaTileColor.orange),
            title: 'Who sees it',
            subtitle: 'Those who see attendance see your day from check-in to check-out; only Shravan sees the rest, and the map live. Kept 7 days.',
          ),
        ]),
        if (always)
          const ArkaNote(
            icon: ArkaIcons.info,
            kind: ArkaNoteKind.mint,
            strong: 'All the time',
            text: 'keeps it going while Arka is closed or the phone is in a pocket.',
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

/// The note on an office phone whose location cannot be shared: the location is off, or Arka may not use it.
/// A tap asks again.
class TrailNote extends StatelessWidget {
  const TrailNote({super.key, required this.state, this.onTap});

  final TrailState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = switch (state) {
      TrailState.serviceOff => ('Location is off on this phone.', "Turn it on: Arka shares this office phone's location."),
      TrailState.needsPermission => ('Arka may not use the location.', "Tap to allow it: Arka shares this office phone's location."),
      _ => null,
    };
    if (words == null) return const SizedBox.shrink();
    return ArkaTap(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ArkaNote(icon: LucideIcons.mapPinOff, kind: ArkaNoteKind.gold, strong: words.$1, text: words.$2),
    );
  }
}
