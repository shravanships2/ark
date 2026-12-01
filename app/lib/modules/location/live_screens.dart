import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/access.dart';
import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show rulesProvider;
import '../my_day/my_day_time.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart' show myRightsProvider;
import '../settings/settings_repository.dart' show attendanceSettingsProvider, settingsRepositoryProvider;
import 'live_models.dart';
import 'location_models.dart';
import 'location_repository.dart';

/// Live location's screens (Build 20, piece G; design/new-look/live): the map of Last seen on the phone and the
/// PC (LiveMap, LiveWindows), a person's day with the map (LivePerson, LiveSilent, TrailDay), and Settings,
/// Location (LiveSettings). Everyone who sees attendance gets the map with the trail; live is what the CEO's map
/// adds when his switch is on.

/// The ring of a pin for what the map knows of the person.
ArkaPinLook pinLook(PinState s) => switch (s) {
      PinState.liveMoving => ArkaPinLook.liveMoving,
      PinState.liveStill => ArkaPinLook.liveStill,
      PinState.lastSeen => ArkaPinLook.lastSeen,
      PinState.silent => ArkaPinLook.silent,
      PinState.afterCheckOut => ArkaPinLook.afterCheckOut,
      PinState.fakeGps => ArkaPinLook.fakeGps,
    };

/// The short form of a place for a heading: "Kamla Nagar" for "Site: Rakesh Sharma, Kamla Nagar".
String shortPlace(String place) {
  var p = place.startsWith('Site: ') ? place.substring(6) : place;
  final i = p.lastIndexOf(', ');
  if (i > 0 && i < p.length - 2) p = p.substring(i + 2);
  return p;
}

/// The colour of the words on the right of a person's row: green when live, red when silent.
TextStyle _trailingStyle(LivePin p) => switch (p.state) {
      PinState.liveMoving || PinState.liveStill => ArkaType.valueStrong.copyWith(color: ArkaColors.ok, fontFeatures: ArkaType.tabular),
      PinState.silent => ArkaType.valueStrong.copyWith(color: ArkaColors.late, fontFeatures: ArkaType.tabular),
      PinState.fakeGps => ArkaType.valueStrong.copyWith(color: ArkaColors.cust),
      _ => ArkaType.value.copyWith(fontFeatures: ArkaType.tabular),
    };

/// Whether the person looking has the live map now: the right location.live and the switch on.
bool liveNow(WidgetRef ref) {
  final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
  return seesLive(rights) && (ref.watch(attendanceSettingsProvider).valueOrNull?.liveOn ?? false);
}

/// Keeps the phones on the map live while it is in front: the two-minute request, renewed each minute; nothing
/// when Arka is behind another window or the map closed (the phones fall back to the trail by themselves).
class LiveWatcher extends ConsumerStatefulWidget {
  const LiveWatcher({super.key, required this.on, required this.child, this.staffId});

  /// The CEO with Live location on.
  final bool on;

  /// One person; null for every office phone.
  final String? staffId;
  final Widget child;

  @override
  ConsumerState<LiveWatcher> createState() => _LiveWatcherState();
}

class _LiveWatcherState extends ConsumerState<LiveWatcher> with WidgetsBindingObserver {
  Timer? _timer;
  bool _asked = false;
  LocationRepository? _repo;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(locationRepositoryProvider);
    WidgetsBinding.instance.addObserver(this);
    if (widget.on) _start();
  }

  @override
  void didUpdateWidget(covariant LiveWatcher old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on || old.staffId != widget.staffId) {
      _stop(unwatch: old.on, staffId: old.staffId);
      if (widget.on) _start();
    }
  }

  void _start() {
    _timer?.cancel();
    unawaited(_watch());
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => unawaited(_watch()));
  }

  Future<void> _watch() async {
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    try {
      await _repo?.liveWatch(widget.staffId);
      _asked = true;
    } catch (_) {
      // off in the meantime, or no network: the map shows the trail
    }
  }

  void _stop({required bool unwatch, String? staffId}) {
    _timer?.cancel();
    _timer = null;
    if (unwatch && _asked) unawaited(_repo?.liveUnwatch(staffId).catchError((Object _) {}));
    _asked = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.on) return;
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop(unwatch: widget.on, staffId: widget.staffId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The three figures under a person: speed, accuracy and battery (live), or the last position's time, accuracy
/// and the battery then (silent).
class LiveFigures extends StatelessWidget {
  const LiveFigures({super.key, required this.figures, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final List<(String number, String label)> figures;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: ArkaColors.sep)),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < figures.length; i++) ...[
            if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: ArkaColors.sep),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(figures[i].$1, style: ArkaType.widgetNumber, maxLines: 1)),
                  const SizedBox(height: 2),
                  Text(figures[i].$2, style: ArkaType.widgetLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A numbered stop in a list: the dark circle of the map's stop.
class StopNumber extends StatelessWidget {
  const StopNumber(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: ArkaColors.ink, shape: BoxShape.circle),
      child: Text('$number', style: ArkaType.tiny.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontFeatures: ArkaType.tabular)),
    );
  }
}

/// "10:02 to 10:42 am", as the boards write a stop's times.
String stopSpan(DayStop s) {
  final from = OfficeTime.clock(s.arrivedAt);
  final left = s.leftAt;
  if (left == null) return 'Since $from';
  final to = OfficeTime.clock(left);
  final fromAmPm = from.substring(from.length - 2);
  final toAmPm = to.substring(to.length - 2);
  return fromAmPm == toAmPm ? '${from.substring(0, from.length - 3)} to $to' : '$from to $to';
}

/// The map's stop marks for a day's stops that have a position.
List<ArkaMapStop> stopMarks(List<DayStop> stops) => [
      for (var i = 0; i < stops.length; i++)
        if (stops[i].lat != null && stops[i].lng != null) ArkaMapStop(point: LatLng(stops[i].lat!, stops[i].lng!), number: i + 1),
    ];

/// The pin of a person on the map, with its label.
ArkaMapPin mapPinOf(LivePin p, DateTime now, {VoidCallback? onTap, bool label = true, String? labelText}) => ArkaMapPin(
      point: LatLng(p.lat!, p.lng!),
      initials: initialsOf(p.name),
      look: pinLook(p.state),
      label: label ? (labelText ?? p.label(now)) : null,
      heading: p.heading,
      accuracyM: p.accuracyM,
      onTap: onTap,
    );

/// A person's row under the map: the pin's badge, the name, where and how (moving, here a while, silent), and
/// the age or the silent time on the right.
class LivePersonCell extends StatelessWidget {
  const LivePersonCell({super.key, required this.pin, required this.now, this.onTap});

  final LivePin pin;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ArkaCell(
      leading: ArkaPinBadge(initials: initialsOf(pin.name), look: pinLook(pin.state), size: 44, flat: true),
      title: pin.name,
      titleStyle: ArkaType.titleBold,
      subtitle: pin.line(now),
      trailing: Text(pin.trailing(now), style: _trailingStyle(pin), maxLines: 1),
      onTap: onTap,
    );
  }
}

/// The map of Last seen on the phone (LiveMap): the pins on the map, the Live tag when the CEO's switch is on, and
/// the people as rows in a sheet under it.
class LastSeenMapView extends ConsumerWidget {
  const LastSeenMapView({super.key, required this.onOpen});

  final void Function(LivePin p) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final pinsAsync = ref.watch(livePinsProvider);
    final pins = pinsAsync.valueOrNull ?? const <LivePin>[];
    final live = liveNow(ref);
    final office = ref.watch(rulesProvider).valueOrNull?.office;
    final shown = [for (final p in pins) if (p.hasPosition) p];
    return LiveWatcher(
      on: live,
      child: LayoutBuilder(builder: (context, box) {
        const rowH = 62.0;
        // the tab bar lies over the bottom of the page: the sheet runs under it, its rows above it
        final safe = MediaQuery.paddingOf(context).bottom;
        final sheetH = (30 + (pins.isEmpty ? 1 : pins.length) * rowH + safe).clamp(92.0 + safe, box.maxHeight * 0.5 + safe * 0.5);
        return Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: sheetH - 24,
            child: ArkaMap(
              live: live,
              office: office != null && office.isSet ? LatLng(office.lat!, office.lng!) : null,
              pins: [for (final p in shown) mapPinOf(p, now, onTap: () => onOpen(p))],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: sheetH,
            child: Container(
              decoration: const BoxDecoration(
                color: ArkaColors.card,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Color(0x1A14201A), blurRadius: 12, offset: Offset(0, -2))],
              ),
              child: Column(children: [
                Container(margin: const EdgeInsets.only(top: 8, bottom: 6), width: 36, height: 5, decoration: BoxDecoration(color: ArkaColors.grab, borderRadius: BorderRadius.circular(3))),
                Expanded(
                  child: ListView(padding: EdgeInsets.only(bottom: safe), children: [
                    if (pinsAsync.hasError && pinsAsync.valueOrNull == null)
                      ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The map could not load', subtitle: LocationRepository.explain(pinsAsync.error!)),
                    if (pinsAsync.valueOrNull == null && !pinsAsync.hasError)
                      const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray), title: 'Looking at the team', dense: true),
                    if (pinsAsync.valueOrNull != null && pins.isEmpty)
                      const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nobody is marked as tracked', dense: true),
                    for (var i = 0; i < pins.length; i++) ...[
                      if (i > 0) const Divider(height: 1, thickness: 1, indent: 78, color: ArkaColors.sep2),
                      LivePersonCell(pin: pins[i], now: now, onTap: () => onOpen(pins[i])),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

/// The map of Last seen on the PC (LiveWindows): the people and the chosen person's day on the left, the map on
/// the right.
class LastSeenWinMap extends ConsumerStatefulWidget {
  const LastSeenWinMap({super.key});

  @override
  ConsumerState<LastSeenWinMap> createState() => _LastSeenWinMapState();
}

class _LastSeenWinMapState extends ConsumerState<LastSeenWinMap> {
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final pinsAsync = ref.watch(livePinsProvider);
    final pins = pinsAsync.valueOrNull ?? const <LivePin>[];
    final live = liveNow(ref);
    final office = ref.watch(rulesProvider).valueOrNull?.office;
    LivePin? chosen;
    for (final p in pins) {
      if (p.staffId == (_chosen ?? (pins.isEmpty ? null : pins.first.staffId))) chosen = p;
    }
    final day = OfficeTime.isoDay(OfficeTime.dayOf(now));
    final stops = chosen == null ? const <DayStop>[] : (ref.watch(locationDayProvider((staffId: chosen.staffId, day: day))).valueOrNull ?? const <DayStop>[]);
    final trail = chosen == null ? const <TrailPoint>[] : (ref.watch(trailPointsProvider((staffId: chosen.staffId, day: day))).valueOrNull ?? const <TrailPoint>[]);
    final height = (MediaQuery.sizeOf(context).height - 150).clamp(460.0, 1400.0);
    return LiveWatcher(
      on: live,
      child: ArkaWinColumns(flex: const [5, 9], children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ArkaWinCard(padding: EdgeInsets.zero, children: [
            if (pinsAsync.hasError && pinsAsync.valueOrNull == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ArkaRow(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The map could not load', subtitle: LocationRepository.explain(pinsAsync.error!)),
              ),
            if (pinsAsync.valueOrNull != null && pins.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ArkaRow(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nobody is marked as tracked')),
            for (var i = 0; i < pins.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: ArkaColors.sep2),
              Container(
                color: chosen?.staffId == pins[i].staffId ? ArkaColors.mint2 : null,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ArkaRow(
                  leading: ArkaPinBadge(initials: initialsOf(pins[i].name), look: pinLook(pins[i].state), size: 44, flat: true),
                  title: pins[i].name,
                  subtitle: pins[i].line(now),
                  trailing: Text(pins[i].trailing(now), style: _trailingStyle(pins[i]), maxLines: 1),
                  onTap: () => setState(() => _chosen = pins[i].staffId),
                ),
              ),
            ],
          ]),
          if (chosen != null) ...[
            const SizedBox(height: 16),
            ArkaWinCard(children: [PersonCard(pin: chosen, stops: stops, now: now, wide: true)]),
          ],
        ]),
        SizedBox(
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ArkaMap(
              live: live,
              fitKey: chosen?.staffId,
              office: office != null && office.isSet ? LatLng(office.lat!, office.lng!) : null,
              trail: [for (final t in trail) LatLng(t.lat, t.lng)],
              stops: stopMarks(stops),
              pins: [for (final p in pins) if (p.hasPosition) mapPinOf(p, now, onTap: () => setState(() => _chosen = p.staffId))],
            ),
          ),
        ),
      ]),
    );
  }
}

/// What the page says of a person now: live (where, how old, speed, accuracy, battery), silent (since when, the
/// reason, the last position), or the trail (Last seen at a time). Call and Open in Maps, and today's stops.
class PersonCard extends StatelessWidget {
  const PersonCard({super.key, required this.pin, required this.stops, required this.now, this.wide = false, this.showStops = true});

  final LivePin pin;
  final List<DayStop> stops;
  final DateTime now;
  final bool wide;
  final bool showStops;

  @override
  Widget build(BuildContext context) {
    final at = pin.at;
    final state = pin.state;
    final silent = state == PinState.silent;
    final heading = personHeading(pin, now);
    final sub = personSub(pin, stops, now);
    final figures = personFigures(pin, now);
    final pad = wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 20);
    final reason = silent ? pin.reasonSentence : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: pad,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(heading, style: ArkaType.sectionTitle.copyWith(color: silent ? ArkaColors.late : ArkaColors.ink)),
          const SizedBox(height: 4),
          Text(sub, style: ArkaType.sub),
        ]),
      ),
      if (reason != null) ...[
        const SizedBox(height: 14),
        ArkaNote(icon: ArkaIcons.place, kind: ArkaNoteKind.red, text: reason, margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16)),
      ],
      if (figures.isNotEmpty) ...[
        const SizedBox(height: 14),
        LiveFigures(figures: figures, margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16)),
      ],
      const SizedBox(height: 14),
      Padding(
        padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: ArkaButton('Call', icon: ArkaIcons.call, block: true, onPressed: pin.phone == null ? null : () => openDialer(pin.phone!)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ArkaButton(
              'Open in Maps',
              icon: ArkaIcons.directions,
              kind: ArkaButtonKind.white,
              block: true,
              onPressed: at == null || pin.lat == null ? null : () => openMaps(lat: pin.lat, lng: pin.lng, see: true),
            ),
          ),
        ]),
      ),
      if (showStops && !silent) ...[
        const SizedBox(height: 6),
        if (wide)
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Text('TODAY  ${stops.length == 1 ? '1 STOP' : '${stops.length} STOPS'}', style: ArkaType.label),
          )
        else
          ArkaLabel('Today', trailing: Text(stops.length == 1 ? '1 stop' : '${stops.length} stops', style: ArkaType.label)),
        StopList(stops: stops, wide: wide),
      ],
    ]);
  }
}

/// The heading of a person: "Near Kamla Nagar" (live), "Silent since 3:10 pm", "Last seen 3:40 pm".
String personHeading(LivePin p, DateTime now) {
  final at = p.at;
  switch (p.state) {
    case PinState.silent:
      return 'Silent since ${OfficeTime.clock(p.silentSince ?? at ?? now)}';
    case PinState.liveMoving:
    case PinState.liveStill:
    case PinState.fakeGps:
      return 'Near ${shortPlace(p.place)}';
    case PinState.afterCheckOut:
    case PinState.lastSeen:
      return at == null ? 'No position yet' : 'Last seen ${OfficeTime.when(at, now)}';
  }
}

/// The line under the heading: "4 s ago · on the way from Dayal Bagh", "Last position: Sikandra, 32 min ago",
/// "Near Dayal Bagh · Tuesday, 1 December".
String personSub(LivePin p, List<DayStop> stops, DateTime now) {
  final at = p.at;
  switch (p.state) {
    case PinState.silent:
      return at == null ? 'No position from the phone today' : 'Last position: ${shortPlace(p.place)}, ${ageWords(at, now)} ago';
    case PinState.liveMoving:
    case PinState.liveStill:
    case PinState.fakeGps:
      final from = stops.where((s) => s.leftAt != null && s.placeName != null).lastOrNull;
      final tail = p.state == PinState.fakeGps
          ? 'Android marked this position as made up'
          : (p.moving && from != null ? 'on the way from ${shortPlace(from.placeName!)}' : (p.hereSince != null ? 'here ${stayWords(now.difference(p.hereSince!))}' : null));
      return [if (at != null) '${ageWords(at, now)} ago', if (tail != null) tail].join(' · ');
    case PinState.afterCheckOut:
      final out = p.checkedOutAt;
      return ['Near ${shortPlace(p.place)}', if (out != null) 'checked out ${OfficeTime.clock(out)}'].join(' · ');
    case PinState.lastSeen:
      return ['Near ${shortPlace(p.place)}', OfficeTime.longDate(at ?? now)].join(' · ');
  }
}

/// The three figures: live (speed, accuracy, battery), silent (the last position's time, its accuracy, the
/// battery then); none for the trail.
List<(String, String)> personFigures(LivePin p, DateTime now) {
  final acc = p.accuracyM == null ? '-' : '${p.accuracyM!.round()} m';
  final battery = p.battery == null ? '-' : '${p.battery}%';
  switch (p.state) {
    case PinState.liveMoving:
    case PinState.liveStill:
    case PinState.fakeGps:
      return [(kmhWords(p.speed) ?? 'Still', 'speed'), (acc, 'accuracy'), (battery, 'battery')];
    case PinState.silent:
      final at = p.at;
      return [(at == null ? '-' : OfficeTime.clock(at), 'last position'), (acc, 'accuracy'), (battery, 'battery then')];
    case PinState.afterCheckOut:
    case PinState.lastSeen:
      return const [];
  }
}

/// A day's stops, numbered as on the map, with their times and how long.
class StopList extends StatelessWidget {
  const StopList({super.key, required this.stops, this.wide = false, this.empty = 'No stop yet today'});

  final List<DayStop> stops;
  final bool wide;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return ArkaRows(children: [
        if (stops.isEmpty) ArkaRow(leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: empty),
        for (var i = 0; i < stops.length; i++)
          ArkaRow(
            leading: StopNumber(i + 1),
            title: stops[i].placeName ?? 'A place without a name',
            subtitle: stopSpan(stops[i]),
            trailing: Text(stayWords(stops[i].length), style: ArkaType.small.copyWith(fontFeatures: ArkaType.tabular)),
            onTap: stops[i].lat == null ? null : () => openMaps(lat: stops[i].lat, lng: stops[i].lng, query: stops[i].placeName),
          ),
      ]);
    }
    return ArkaGroup(inset: ArkaInset.icon, children: [
      if (stops.isEmpty) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: empty, dense: true),
      for (var i = 0; i < stops.length; i++)
        ArkaCell(
          leading: StopNumber(i + 1),
          title: stops[i].placeName ?? 'A place without a name',
          titleStyle: ArkaType.titleBold,
          subtitle: stopSpan(stops[i]),
          value: stayWords(stops[i].length),
          onTap: stops[i].lat == null ? null : () => openMaps(lat: stops[i].lat, lng: stops[i].lng, query: stops[i].placeName),
        ),
    ]);
  }
}

/// /location/:staff?name=&day=: a person's day with the map: live (LivePerson), silent (LiveSilent), or the trail
/// with its stops (TrailDay), for the last 7 days.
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

  /// The live positions since the page opened, for the solid tail.
  final List<LatLng> _tail = [];

  @override
  void initState() {
    super.initState();
    _day = widget.day;
  }

  void _onPins(AsyncValue<List<LivePin>>? before, AsyncValue<List<LivePin>> next) {
    final p = next.valueOrNull?.where((x) => x.staffId == widget.staffId).firstOrNull;
    if (p == null || !p.live || !p.hasPosition) return;
    final point = LatLng(p.lat!, p.lng!);
    final last = _tail.isEmpty ? null : _tail.last;
    if (last != null && metersBetween(last.latitude, last.longitude, point.latitude, point.longitude) < 3) return;
    setState(() => _tail.add(point));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<LivePin>>>(livePinsProvider, _onPins);
    final now = ref.watch(clockProvider)();
    final days = [for (var i = 0; i < 7; i++) OfficeTime.dayOf(now).subtract(Duration(days: i))];
    final day = _day ?? OfficeTime.isoDay(days.first);
    final today = day == OfficeTime.isoDay(days.first);
    final key = (staffId: widget.staffId, day: day);
    final stopsAsync = ref.watch(locationDayProvider(key));
    final stops = stopsAsync.valueOrNull ?? const <DayStop>[];
    final trail = ref.watch(trailPointsProvider(key)).valueOrNull ?? const <TrailPoint>[];
    final pins = ref.watch(livePinsProvider).valueOrNull;
    final found = pins?.where((p) => p.staffId == widget.staffId).firstOrNull;
    final pin = today ? found : null;
    final live = liveNow(ref) && today;
    final office = ref.watch(rulesProvider).valueOrNull?.office;
    final wide = ArkaFrame.isWide(context);
    final name = widget.name ?? found?.name ?? 'Their day';
    final shownDay = days.firstWhere((d) => OfficeTime.isoDay(d) == day, orElse: () => days.first);
    final state = pin?.state;
    final trailOnly = state == null || state == PinState.lastSeen || state == PinState.afterCheckOut;

    Future<void> refresh() async {
      ref.invalidate(locationDayProvider(key));
      ref.invalidate(trailPointsProvider(key));
      ref.invalidate(livePinsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 450));
    }

    // live: the camera fits where he is and the last two hours, not the whole day (LivePerson)
    final recent = pin != null && pin.hasPosition && !trailOnly
        ? [
            LatLng(pin.lat!, pin.lng!),
            for (final t in trail)
              if (now.difference(t.at) <= const Duration(hours: 2)) LatLng(t.lat, t.lng),
            for (final st in stops)
              if (st.lat != null && now.difference(st.leftAt ?? now) <= const Duration(hours: 2)) LatLng(st.lat!, st.lng!),
          ]
        : null;
    final officePoint = trailOnly && office != null && office.isSet ? LatLng(office.lat!, office.lng!) : null;
    final map = ArkaMap(
      live: live && (pin?.live ?? false),
      pan: wide,
      fitKey: '${widget.staffId}|$day',
      fit: recent != null && recent.length > 1 ? recent : null,
      office: officePoint,
      trail: [for (final t in trail) LatLng(t.lat, t.lng)],
      tail: _tail,
      // a stop at the office is the office's own mark (TrailDay)
      stops: [
        for (final m in stopMarks(stops))
          if (officePoint == null || metersBetween(m.point.latitude, m.point.longitude, officePoint.latitude, officePoint.longitude) > 150) m,
      ],
      pins: [
        if (pin != null && pin.hasPosition)
          mapPinOf(pin, now, label: trailOnly, labelText: pin.at == null ? null : OfficeTime.clock(pin.at!)),
      ],
    );

    final chips = [
      for (final d in days)
        ArkaChip(
          OfficeTime.dayDiff(d, OfficeTime.dayOf(now)) == 0 ? 'Today' : (OfficeTime.dayDiff(d, OfficeTime.dayOf(now)) == 1 ? 'Yesterday' : OfficeTime.date(d)),
          state: OfficeTime.isoDay(d) == day ? ArkaChipState.selected : ArkaChipState.plain,
          onTap: () => setState(() {
            _day = OfficeTime.isoDay(d);
            _tail.clear();
          }),
        ),
    ];
    final stopsWord = stops.length == 1 ? '1 stop' : '${stops.length} stops';
    final dayHeader = today ? null : 'The day of ${OfficeTime.longDate(shownDay)}';

    // the trail's header: Last seen at a time, the In tag, where and the day (TrailDay)
    Widget trailHeader() {
      final at = pin?.at;
      final title = dayHeader ?? (at == null ? 'No position yet today' : 'Last seen ${OfficeTime.when(at, now)}');
      final sub = dayHeader != null ? '$stopsWord · ${trail.length} positions' : [if (pin != null) 'Near ${shortPlace(pin.place)}', OfficeTime.longDate(now)].join(' · ');
      final tag = pin == null || !today ? null : (pin.checkedIn ? const ArkaTag('In', status: ArkaStatus.ok) : const ArkaTag('Out', status: ArkaStatus.wait));
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ArkaType.sectionTitle),
            const SizedBox(height: 4),
            Text(sub, style: ArkaType.sub),
          ]),
        ),
        if (tag != null) tag,
      ]);
    }

    if (wide) {
      return LiveWatcher(
        on: live,
        staffId: widget.staffId,
        child: ArkaWinPage(onRefresh: refresh, children: [
          ArkaCrumb(first: 'Last seen', firstPath: '/location', name: name),
          ArkaTop(title: name, sub: [OfficeTime.longDate(shownDay), stopsWord].join(' · ')),
          ArkaChips(padding: EdgeInsets.zero, children: chips),
          ArkaWinColumns(flex: const [5, 8], children: [
            ArkaWinCard(children: [
              if (pin != null && !trailOnly)
                PersonCard(pin: pin, stops: stops, now: now, wide: true)
              else ...[
                trailHeader(),
                const SizedBox(height: 14),
                Text(stops.length == 1 ? 'STOPS  1' : 'STOPS  ${stops.length}', style: ArkaType.label),
                StopList(stops: stops, wide: true, empty: today ? 'No stop yet today' : 'No stops that day'),
              ],
            ]),
            SizedBox(height: (MediaQuery.sizeOf(context).height - 200).clamp(420.0, 1200.0), child: ClipRRect(borderRadius: BorderRadius.circular(16), child: map)),
          ]),
        ]),
      );
    }

    final back = Navigator.of(context).canPop() ? (live ? 'Map' : 'Last seen') : 'Last seen';
    final children = <Widget>[
      if (pin != null && !trailOnly) ...[
        SizedBox(height: 318, child: map),
        const ArkaGap(18),
        PersonCard(pin: pin, stops: stops, now: now),
      ] else ...[
        const ArkaGap(10),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: trailHeader()),
        const ArkaGap(14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            height: 236,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: ArkaColors.sep)),
            child: ClipRRect(borderRadius: BorderRadius.circular(15), child: map),
          ),
        ),
        ArkaLabel('Stops', trailing: Text('${stops.length}', style: ArkaType.label)),
        StopList(stops: stops, empty: today ? 'No stop yet today' : 'No stops that day'),
      ],
      if (stopsAsync.hasError && stopsAsync.valueOrNull == null)
        ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: LocationRepository.explain(stopsAsync.error!)),
      const ArkaLabel('Other days'),
      ArkaChips(scroll: true, children: chips),
      const ArkaCaption('A position every 10 minutes, drawn dotted: the road between two of them is not known. A stop is 5 '
          'minutes or more within about 100 m, named from the places Arka knows. Kept 7 days.'),
    ];
    return LiveWatcher(
      on: live,
      staffId: widget.staffId,
      child: ArkaPage(
        navBar: ArkaNavBar(title: name, back: back, onBack: () => context.canPop() ? context.pop() : context.go('/location')),
        onRefresh: refresh,
        children: children,
      ),
    );
  }
}

/// Settings, Location (LiveSettings): the one switch Live location (the CEO), the trail's step, and each office
/// phone as Ready or Fix.
class LiveSettingsScreen extends ConsumerWidget {
  const LiveSettingsScreen({super.key, this.base = '/settings'});

  final String base;

  static const steps = [5, 10, 15, 20, 30];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canLive = seesLive(rights);
    final canEdit = rights.contains('settings.edit');
    final settings = ref.watch(attendanceSettingsProvider).valueOrNull;
    final phonesAsync = ref.watch(officePhonesProvider);
    final phones = phonesAsync.valueOrNull;
    final step = settings?.trailMinutes ?? 10;
    final liveOn = settings?.liveOn ?? false;
    final messenger = ScaffoldMessenger.maybeOf(context);

    Future<void> setLive(bool on) async {
      try {
        await ref.read(locationRepositoryProvider).liveSwitch(on);
        ref.invalidate(attendanceSettingsProvider);
      } catch (e) {
        messenger?.showSnackBar(SnackBar(content: Text(LocationRepository.explain(e))));
      }
    }

    Future<void> pickStep() async {
      final picked = await showArkaSheet<int>(
        context,
        builder: (sheet) => ArkaSheet(
          title: 'A position every',
          subtitle: 'Last seen is never older than this; Silent stays at 20 minutes.',
          children: [
            const ArkaGap(14),
            ArkaGroup(inset: ArkaInset.none, children: [
              for (final m in steps)
                ArkaCell(title: '$m min', trailing: m == step ? const Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20) : null, onTap: () => Navigator.pop(sheet, m)),
            ]),
            const ArkaGap(10),
          ],
        ),
      );
      if (picked == null || picked == step) return;
      try {
        await ref.read(settingsRepositoryProvider).update('attendance', {'trail_minutes': picked});
        ref.invalidate(attendanceSettingsProvider);
      } catch (e) {
        messenger?.showSnackBar(SnackBar(content: Text(LocationRepository.explain(e))));
      }
    }

    Widget phoneCell(OfficePhone p) => ArkaCell(
          leading: PersonAvatar(staffId: p.staffId, name: p.name),
          title: p.name,
          subtitle: p.line(now),
          trailing: p.ready ? const ArkaTag('Ready', status: ArkaStatus.ok) : const ArkaTag('Fix', status: ArkaStatus.cust),
          chevron: true,
          onTap: () => showPhoneSetup(context, p, now),
        );

    final caption = canLive
        ? 'Off: no phone ever sends live, and the map shows the trail only. On: while your map is open, each office phone '
            'sends where it is every 5 seconds when moving and every 30 seconds when still. Only you see it.'
        : 'Only Shravan switches Live location. The trail shows where each tracked person was, from check-in to check-out.';

    final rows = <Widget>[
      if (canLive) ...[
        const ArkaLabel('Live', first: true),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: 'Live location', trailing: ArkaSwitch(value: liveOn, onChanged: settings == null ? null : (v) => setLive(v))),
        ]),
        ArkaCaption(caption),
      ],
      ArkaLabel('Trail', first: !canLive),
      ArkaGroup(inset: ArkaInset.none, children: [
        ArkaCell(title: 'A position every', value: '$step min', chevron: canEdit, onTap: canEdit ? pickStep : null),
      ]),
      ArkaLabel('Office phones', trailing: phones == null ? null : Text('${phones.length}', style: ArkaType.label)),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        if (phonesAsync.hasError && phones == null)
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: 'The phones could not load', subtitle: LocationRepository.explain(phonesAsync.error!)),
        if (phones == null && !phonesAsync.hasError) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.softGray), title: 'Looking at the phones', dense: true),
        if (phones != null && phones.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.soft), title: 'Nobody is marked as tracked', dense: true),
        for (final p in phones ?? const <OfficePhone>[]) phoneCell(p),
      ]),
      const ArkaCaption('Each phone is set up once: Location allowed all the time, the battery with no limit for Arka, and '
          'notices on. On Xiaomi, Redmi, Poco, Oppo, Vivo and Realme also Autostart on and Arka locked in the recent apps.'),
    ];

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Location'),
        const ArkaTop(title: 'Location', sub: 'Live location, the trail and the office phones'),
        SizedBox(width: 640, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(title: 'Location', back: 'Settings', onBack: () => context.canPop() ? context.pop() : context.go(base)),
      children: rows,
    );
  }
}

/// A phone's setup, step by step: what Android lets Arka read, and what is done by hand once.
Future<void> showPhoneSetup(BuildContext context, OfficePhone p, DateTime now) {
  bool lacks(String what) => p.missing.contains(what);
  final known = p.hasKey && p.stateAt != null;
  ArkaCell step(String title, String sub, bool? ok) => ArkaCell(
        leading: ArkaTile(icon: ok == false ? ArkaIcons.warning : ArkaIcons.check, color: ok == false ? ArkaTileColor.orange : (ok == true ? ArkaTileColor.green : ArkaTileColor.softGray)),
        title: title,
        subtitle: sub,
      );
  return showArkaSheet<void>(
    context,
    builder: (sheet) => ArkaSheet(
      title: p.name,
      subtitle: p.line(now),
      children: [
        const ArkaGap(14),
        ArkaGroup(children: [
          step('The latest Arka, signed in', p.hasKey ? 'This phone signs its positions with its own key' : 'Install the latest test build on the phone and sign in', p.hasKey),
          step('Location on', 'In the phone\'s quick settings', known ? !lacks('Location is off') : null),
          step('Allowed all the time', 'Settings, Apps, Arka, Permissions, Location: Allow all the time', known ? !lacks('Location is not allowed all the time') : null),
          step('Battery: no restrictions', 'Settings, Apps, Arka, Battery: Unrestricted', known ? !lacks('Battery setting is restricted') : null),
          step('Notices on', 'Settings, Apps, Arka, Notifications: on', known ? !lacks('Notices are off') : null),
          step('Autostart and the lock', 'On Xiaomi, Redmi, Poco, Oppo, Vivo and Realme: Autostart on, and Arka locked in the recent apps. No app can read these', null),
        ]),
        const ArkaGap(10),
      ],
    ),
  );
}
