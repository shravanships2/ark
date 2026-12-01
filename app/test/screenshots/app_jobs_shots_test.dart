@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/modules/jobs/job_screen.dart';
import 'package:arka/modules/jobs/running_job_screen.dart';
import 'package:arka/modules/jobs/stage_screen.dart';
import 'package:arka/modules/outside/outside_screen.dart';
import 'package:arka/modules/outside/trip_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'jobs_fakes.dart';
import 'shots.dart';

// Build 15, app-jobs: the job process of 12 and 13 Nov on the screens. A loan job at Payment with the
// bank's approval as a wait and a small issue the branch raised (phone and Windows), its Payment stage,
// the check of a wait, the DVVNL file's checklist with the documents already in Arka, the pick of the
// installation lead, Give to with its one-tap reasons, Outside work grouped by place (phone and Windows),
// Plan a trip with one carry list, and Add a running job. There are no boards for these: they are built
// in the look of the Job, Stage and My Day boards.

const Set<String> _giveRights = {...demoDocRights, 'tasks.give'};
const Set<String> _ceoRights = {
  'leads.all', 'leads.assign', 'discount.unlimited', 'customers.edit', 'jobs.all', 'jobs.cancel', 'money.all', 'money.refund',
  'people.manage', 'settings.edit', 'attendance.view_all', 'attendance.approve', 'jobs.reopen', 'tasks.give',
};

/// Like shoot, at [size], with [act] run on the page before the picture (a tap that opens a sheet).
Future<void> _after(
  WidgetTester tester,
  String name,
  Widget screen, {
  Size size = phone,
  required double height,
  required List<Override> overrides,
  required Future<void> Function(WidgetTester tester) act,
}) async {
  await loadFonts();
  final logical = Size(size.width, height);
  final ratio = size == phone ? 2.0 : 1.0;
  tester.view.physicalSize = logical * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  await precacheAllPictures(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: logical, devicePixelRatio: ratio, padding: size == phone ? phoneInsets : EdgeInsets.zero),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await act(tester);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  // Jobs are on hold: no responsive pass for their screens
  narrowPass = false;

  testWidgets('loan job, phone (Shravan): the bank approval waiting on the branch, a small issue, the team', (tester) async {
    await shoot(
      tester,
      'b15_job_loan_phone',
      const AppShell(location: '/jobs/shalini', child: JobScreen(id: 'shalini')),
      height: 3300,
      overrides: [...demoOverrides(me: demoShravan, rights: _ceoRights), ...b15Overrides()],
    );
  });

  testWidgets('loan job, windows (Shravan)', (tester) async {
    await shoot(
      tester,
      'b15_job_loan_windows',
      const AppShell(location: '/jobs/shalini', child: JobScreen(id: 'shalini')),
      size: windows,
      height: 1500,
      overrides: [...demoOverrides(me: demoShravan, rights: _ceoRights), ...b15Overrides()],
    );
  });

  testWidgets('Payment stage of a loan job, phone (Aryan): the application, the bank file, its submission, the approval', (tester) async {
    await shoot(
      tester,
      'b15_stage_payment_phone',
      const AppShell(location: '/jobs/shalini/stage/payment', child: StageScreen(id: 'shalini', stage: 'payment')),
      height: 2000,
      overrides: [...demoOverrides(me: demoAryan), ...b15Overrides()],
    );
  });

  testWidgets('check of a wait, phone (Aryan): Still waiting with a new day, Bank asked for something, Approved, Rejected', (tester) async {
    await _after(
      tester,
      'b15_check_phone',
      const AppShell(location: '/jobs/shalini/stage/payment', child: StageScreen(id: 'shalini', stage: 'payment')),
      height: 1800,
      overrides: [...demoOverrides(me: demoAryan), ...b15Overrides()],
      act: (tester) async {
        await tester.tap(find.text('Check now').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  });

  testWidgets('a check task from My Day opens the job at its check, phone (Aryan)', (tester) async {
    await _after(
      tester,
      'b15_check_from_my_day_phone',
      const AppShell(location: '/jobs/shalini', child: JobScreen(id: 'shalini', openStepId: 'shalini_loan_sanctioned')),
      height: 1800,
      overrides: [...demoOverrides(me: demoAryan), ...b15Overrides()],
      // the sheet opens by itself once the job is in; the frames after it draw it
      act: (tester) async => tester.pump(const Duration(milliseconds: 300)),
    );
  });

  testWidgets('the DVVNL file, phone (Akansha): its 10 documents, the ones already in Arka marked', (tester) async {
    await _after(
      tester,
      'b15_dvvnl_file_phone',
      const AppShell(location: '/jobs/vinod/stage/net_meter', child: StageScreen(id: 'vinod', stage: 'net_meter')),
      height: 2200,
      overrides: [...demoOverrides(me: demoAkansha, rights: demoDocRights), ...b15Overrides()],
      act: (tester) async {
        await tester.tap(find.text('DVVNL file made and handed over').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        // and on to the checklist itself
        await tester.tap(find.text('Done, the file is handed over').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  });

  testWidgets('the installation lead for this job, phone (Shravan)', (tester) async {
    await _after(
      tester,
      'b15_lead_pick_phone',
      const AppShell(location: '/jobs/shalini', child: JobScreen(id: 'shalini')),
      // taller since Jobs take the 3D pictures (R39): the Team section must be built to be found
      height: 3400,
      overrides: [...demoOverrides(me: demoShravan, rights: _ceoRights), ...b15Overrides()],
      act: (tester) async {
        // the phone's Team section, below the stages, says Pick, or Change when the rule already names a lead
        final pick = find.text('Pick');
        final button = pick.evaluate().isNotEmpty ? pick.first : find.text('Change').first;
        await tester.ensureVisible(button);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  });

  testWidgets('Give to, phone (Akansha): the person, a one-tap reason, this task or all the bank tasks of the job', (tester) async {
    await _after(
      tester,
      'b15_give_phone',
      const AppShell(location: '/jobs/shalini/stage/payment', child: StageScreen(id: 'shalini', stage: 'payment')),
      height: 1900,
      overrides: [...demoOverrides(me: demoAkansha, rights: _giveRights), ...b15Overrides()],
      act: (tester) async {
        await tester.tap(find.text('Loan approved by the bank').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(find.text('Give to someone else').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  });

  testWidgets('outside work, phone (Pankaj): his DISCOM tasks by place, the trip for tomorrow', (tester) async {
    await shoot(
      tester,
      'b15_outside_phone',
      const AppShell(location: '/outside', child: OutsideScreen()),
      height: 1900,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights), ...b15Overrides()],
    );
  });

  testWidgets('outside work, windows (Akansha): everyone\'s, grouped by place', (tester) async {
    await shoot(
      tester,
      'b15_outside_windows',
      const AppShell(location: '/outside', child: OutsideScreen()),
      size: windows,
      height: 1300,
      overrides: [...demoOverrides(me: demoAkansha, rights: _giveRights), ...b15Overrides()],
    );
  });

  testWidgets('plan a trip, phone (Pankaj): the Torrent office tomorrow, one carry list', (tester) async {
    await shoot(
      tester,
      'b15_plan_trip_phone',
      const AppShell(location: '/outside/plan', child: PlanTripScreen(place: 'torrent_office')),
      height: 1700,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights), ...b15Overrides()],
    );
  });

  testWidgets('add a running job, phone (Shravan)', (tester) async {
    await shoot(
      tester,
      'b15_running_job_phone',
      const AppShell(location: '/jobs/running', child: RunningJobScreen()),
      height: 1800,
      overrides: [...demoOverrides(me: demoShravan, rights: _ceoRights), ...b15Overrides()],
    );
  });
}
