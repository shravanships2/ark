@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/location/live_screens.dart';
import 'package:arka/modules/location/location_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'live_fakes.dart';
import 'shots.dart';

// Build 20, piece G (design/new-look/live, the seven boards approved at R90): Last seen as a map on the phone
// (LiveMap) and the PC (LiveWindows), a person live (LivePerson), a silent phone (LiveSilent), the telecaller's
// trail of a day (TrailDay), Settings, Location (LiveSettings) and the six pins (LivePins). The map is the
// screenshots' sketch: the app draws OpenStreetMap's map.

void main() {
  testWidgets('last seen as a map, phone (Shravan, Live location on): the pins and the people under the map (LiveMap)', (tester) async {
    await shoot(
      tester,
      'b20_live_map_phone',
      const AppShell(location: '/location', child: LastSeenScreen(back: 'More')),
      overrides: [...demoOverrides(me: demoShravan, rights: liveCeoRights), ...liveOverrides()],
    );
  });

  testWidgets('a person live, phone (Shravan looking at Aryan): the trail, the stops, speed, accuracy, battery (LivePerson)', (tester) async {
    await shoot(
      tester,
      'b20_live_person_phone',
      const AppShell(location: '/location/aryan', child: DayStopsScreen(staffId: 'aryan', name: 'Aryan')),
      height: 1780,
      overrides: [...demoOverrides(me: demoShravan, rights: liveCeoRights), ...liveOverrides()],
    );
  });

  testWidgets('a silent phone, phone (Shravan looking at Gaurav): since when, why, the last position (LiveSilent)', (tester) async {
    await shoot(
      tester,
      'b20_live_silent_phone',
      const AppShell(location: '/location/gaurav', child: DayStopsScreen(staffId: 'gaurav', name: 'Gaurav')),
      height: 1200,
      overrides: [...demoOverrides(me: demoShravan, rights: liveCeoRights), ...liveOverrides()],
    );
  });

  testWidgets('the trail of a day, phone (Anjali looking at Aryan): Last seen, the dotted path, the stops (TrailDay)', (tester) async {
    await shoot(
      tester,
      'b20_trail_day_phone',
      const AppShell(location: '/location/aryan', child: DayStopsScreen(staffId: 'aryan', name: 'Aryan')),
      height: 1500,
      overrides: [...demoOverrides(me: demoAnjali, rights: liveTelecallerRights), ...liveOverrides(ceo: false)],
    );
  });

  testWidgets('settings, location, phone (Shravan): the switch, the trail\'s step, the office phones (LiveSettings)', (tester) async {
    await shoot(
      tester,
      'b20_live_settings_phone',
      const AppShell(location: '/more/settings/location', child: LiveSettingsScreen(base: '/more/settings')),
      height: 1000,
      overrides: [...demoOverrides(me: demoShravan, rights: liveCeoRights), ...liveOverrides()],
    );
  });

  testWidgets('last seen as a map, windows (Shravan): the people and Aryan\'s day on the left, the map (LiveWindows)', (tester) async {
    await shoot(
      tester,
      'b20_live_map_windows',
      const AppShell(location: '/location', child: LastSeenScreen()),
      size: windows,
      overrides: [...demoOverrides(me: demoShravan, rights: liveCeoRights), ...liveOverrides()],
    );
  });

  testWidgets('the six pins (LivePins)', (tester) async {
    await shoot(tester, 'b20_live_pins', const _Pins(), height: 560, insets: EdgeInsets.zero);
  });
}

class _Pins extends StatelessWidget {
  const _Pins();

  static const _pins = [
    ('AR', ArkaPinLook.liveMoving, 'Live, moving', 'A position every 5 s. The arrow is the way he is going.'),
    ('PA', ArkaPinLook.liveStill, 'Live, not moving', 'A position every 30 s.'),
    ('AR', ArkaPinLook.lastSeen, 'Last seen', 'The trail: at most 10 min old. What the manager and the telecaller see.'),
    ('GA', ArkaPinLook.silent, 'Silent', 'Nothing for 20 min. The reason, when the phone told it.'),
    ('AR', ArkaPinLook.afterCheckOut, 'After check-out', 'Office phones report at any hour. Only the CEO sees this.'),
    ('GA', ArkaPinLook.fakeGps, 'Fake GPS', 'Android marked the position as made up by an app.'),
  ];

  @override
  Widget build(BuildContext context) {
    return ArkaPage(children: [
      const ArkaLargeTitle(title: 'The pin', sub: 'A person keeps the initials. The ring says the state, always with its word.'),
      for (final p in _pins)
        ArkaCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            SizedBox(width: 72, height: 64, child: OverflowBox(maxWidth: 140, maxHeight: 140, child: ArkaPin(initials: p.$1, look: p.$2, heading: 45))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.$3, style: ArkaType.titleBold),
                Text(p.$4, style: ArkaType.sub),
              ]),
            ),
          ]),
        ),
    ]);
  }
}
