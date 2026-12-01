@Tags(['screenshots'])
library;

// Build 18, follow-ups that cannot be gamed (solution section 21): the Monday scorecard (PC and phone) and a
// spot check, the sheet Anjali records what the customer said on.
import 'package:arka/core/ui/arka_ui.dart' show ArkaButton;
import 'package:arka/modules/leads/scorecard_screen.dart';
import 'package:arka/modules/my_day/spot_checks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_leads_fakes.dart' show shootApp;
import 'fakes.dart';
import 'shots.dart';

const _rows = [
  ScoreRow(staffId: 'aryan', name: 'Aryan', due: 18, onTime: 15, movedByUs: 2, lateNow: 1, calls: 46, typed: 3, firstCalls: 4,
      firstCallMinutes: 12, visits: 5, closedLost: 1, closedLater: 2, spotChecked: 2, spotFlagged: 1, coversAsked: 1, coversLate: 2, visitsDisputed: 1),
  ScoreRow(staffId: 'gaurav', name: 'Gaurav', due: 14, onTime: 13, movedByUs: 1, calls: 39, typed: 1, firstCalls: 3,
      firstCallMinutes: 9, visits: 4, closedLater: 1, spotChecked: 2, handedBack: 1),
  ScoreRow(staffId: 'anjali', name: 'Anjali', due: 31, onTime: 29, calls: 112, typed: 6, firstCalls: 21, firstCallMinutes: 7,
      closedLost: 3, closedLater: 4),
];

final _check = SpotCheck(
  id: 'spot-1',
  leadId: 'ritu',
  leadName: 'Ritu Agrawal',
  phone: '9811170301',
  staffName: 'Aryan',
  what: 'visit',
  happenedAt: DateTime.utc(2026, 11, 28, 6, 30),
);

/// A page with one button that opens a sheet, for the sheet's picture.
class _Opener extends StatelessWidget {
  const _Opener(this.open);

  final Future<void> Function(BuildContext context) open;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Builder(builder: (context) => ArkaButton('Open', onPressed: () => open(context)))),
      );
}

void main() {
  testWidgets('the scorecard, windows (Shravan): one row a person, the ones worth a word in gold', (tester) async {
    await shoot(
      tester,
      'scorecard_windows',
      const ScorecardScreen(),
      size: windows,
      overrides: [...demoOverrides(me: demoShravan), scorecardProvider.overrideWith((ref) async => _rows)],
    );
  });

  testWidgets('the scorecard, phone (Shravan)', (tester) async {
    await shoot(
      tester,
      'scorecard_phone',
      const ScorecardScreen(),
      overrides: [...demoOverrides(me: demoShravan), scorecardProvider.overrideWith((ref) async => _rows)],
    );
  });

  testWidgets('a spot check, phone (Anjali): call the customer, then what they said', (tester) async {
    await shootApp(
      tester,
      'spot_check_sheet_phone',
      _Opener((context) => openSpotCheck(context, _check)),
      height: 844,
      now: demoNow,
      overrides: [...demoOverrides(me: demoAnjali)],
      act: (tester) async {
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Not happy'));
      },
    );
  });

  testWidgets('the spot checks list, phone (Anjali): one row on My Day opens it; a check opens over it (note 103)', (tester) async {
    await shootApp(
      tester,
      'spot_check_list_phone',
      _Opener(openSpotCheckList),
      height: 844,
      now: demoNow,
      overrides: [
        ...demoOverrides(me: demoAnjali),
        spotChecksProvider.overrideWith((ref) async => [
              _check,
              SpotCheck(id: 'spot-2', leadId: 'manoj', leadName: 'Manoj Tiwari', staffName: 'Gaurav', what: 'call', happenedAt: DateTime.utc(2026, 11, 27, 9)),
            ]),
      ],
      act: (tester) async {
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  });
}
