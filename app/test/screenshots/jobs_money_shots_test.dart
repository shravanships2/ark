@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/jobs/job_screen.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/money_screen.dart';
import 'package:arka/modules/jobs/receipt_screen.dart';
import 'package:arka/modules/jobs/stage_screen.dart';
import 'package:arka/modules/jobs/step_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'jobs_fakes.dart' as jf;
import 'jobs_money_fakes.dart';
import 'shots.dart';

// Build 14, jobs-money: the confirm sheet with the step's proof, the Undo bar, a step's history, the
// receipts ledger on the phone and on Windows, Record a receipt, a DISCOM correction on the job page
// and Add a step. There are no boards for these: they are built in the look of the Job, Stage,
// Collect and Money boards.

/// Like shoot, at [size], with [act] run on the page before the picture (a tap, typing, a sheet).
Future<void> shootAfter(
  WidgetTester tester,
  String name,
  Widget screen, {
  Size size = phone,
  required double height,
  required List<Override> overrides,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  await loadFonts();
  final ratio = size == phone ? 2.0 : 1.0;
  final logical = Size(size.width, height);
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
        home: MediaQuery(data: MediaQueryData(size: logical, devicePixelRatio: ratio, padding: size == phone ? phoneInsets : EdgeInsets.zero), child: screen),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  if (act != null) {
    await act(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

JobStep estimateOf(JobDetail d) => d.steps.firstWhere((s) => s.recipeKey == 'estimate_paid');

void main() {
  testWidgets('step done, phone (Pankaj): the confirm sheet of Estimate paid with its proof, the date still missing', (tester) async {
    await shootAfter(
      tester,
      'step_done_phone',
      const AppShell(location: '/jobs/kavita/stage/net_meter', child: StageScreen(id: 'kavita', stage: 'net_meter')),
      height: 1560,
      overrides: [...demoOverrides(me: jf.demoPankaj, rights: jf.demoInventoryRights), ...jobsMoneyOverrides(jobs: {'kavita': kavitaEstimateOpen})],
      act: (tester) async {
        await tester.tap(find.text('Done, paid').first);
        await settle(tester);
        await tester.tap(find.text('Choose a photo').first);
        await settle(tester);
        await tester.enterText(find.byType(TextField).at(0), 'TP/AGR/EST/26/4471');
        await tester.enterText(find.byType(TextField).at(1), '2500');
        await tester.pump();
        await tester.tap(find.text('Done, paid').last);
        await settle(tester);
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets('undo bar, phone (Pankaj): Estimate paid just done, the 10 seconds running', (tester) async {
    await shootAfter(
      tester,
      'undo_bar_phone',
      const AppShell(location: '/jobs/kavita/stage/net_meter', child: StageScreen(id: 'kavita', stage: 'net_meter')),
      height: 1240,
      overrides: [...demoOverrides(me: jf.demoPankaj, rights: jf.demoInventoryRights), ...jobsMoneyOverrides(jobs: {'kavita': kavitaEstimateJustDone})],
      act: (tester) async {
        showUndoBar(tester.element(find.byType(StageScreen)), detail: kavitaEstimateJustDone, step: estimateOf(kavitaEstimateJustDone), names: StageNames.fallback);
        await settle(tester);
      },
    );
  });

  testWidgets('step history, phone (Pankaj): Estimate paid done, reopened with the reason, done again; Reopen offered', (tester) async {
    await shootAfter(
      tester,
      'step_history_phone',
      const AppShell(location: '/jobs/kavita/stage/net_meter', child: StageScreen(id: 'kavita', stage: 'net_meter')),
      height: 1560,
      overrides: [
        ...demoOverrides(me: jf.demoPankaj, rights: jf.demoInventoryRights),
        ...jobsMoneyOverrides(jobs: {'kavita': kavitaEstimateHistory}, lines: {'kavita': kavitaEstimateLines}),
      ],
      act: (tester) async {
        await tester.tap(find.text('Estimate paid').first);
        await settle(tester);
      },
    );
  });

  testWidgets('money, phone (Shravan): the receipts ledger of Anil Bansal', (tester) async {
    await shootAfter(
      tester,
      'money_phone',
      const AppShell(location: '/jobs/anil/money', child: MoneyScreen(id: 'anil')),
      height: 2180,
      overrides: [...demoOverrides(me: demoShravan), ...jobsMoneyOverrides(jobs: {'anil': anilLedger})],
    );
  });

  testWidgets('money, windows (Shravan): the receipts ledger in the look of design/boards/Money.png', (tester) async {
    await shootAfter(
      tester,
      'money_windows',
      const AppShell(location: '/jobs/anil/money', child: MoneyScreen(id: 'anil')),
      size: windows,
      height: 1180,
      overrides: [...demoOverrides(me: demoShravan), ...jobsMoneyOverrides(jobs: {'anil': anilLedger})],
    );
  });

  testWidgets('receipt, phone (Aryan): Record a receipt, a milestone payment by cheque with its photo', (tester) async {
    await shootAfter(
      tester,
      'receipt_phone',
      const AppShell(location: '/jobs/anil/receipt', child: ReceiptScreen(jobId: 'anil')),
      height: 2160,
      overrides: [...demoOverrides(), ...jobsMoneyOverrides(jobs: {'anil': anilLedger})],
      act: (tester) async {
        await tester.tap(find.text('Cheque'));
        await tester.pump();
        await tester.enterText(find.byType(TextField).at(1), '004512');
        await tester.enterText(find.byType(TextField).at(2), 'SBI, Dayal Bagh');
        await tester.pump();
        await tester.tap(find.text('Add'));
        await settle(tester);
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets('job, phone (Pankaj): Name correction from 3 DISCOM approval, open at Registration', (tester) async {
    await shootAfter(
      tester,
      'job_correction_phone',
      const AppShell(location: '/jobs/anil', child: JobScreen(id: 'anil')),
      height: 1500,
      overrides: [...demoOverrides(me: jf.demoPankaj, rights: jf.demoInventoryRights), ...jobsMoneyOverrides(jobs: {'anil': anilLedger})],
    );
  });

  testWidgets('add a step, phone (Shravan): Load enhancement by hand, from the job menu', (tester) async {
    await shootAfter(
      tester,
      'add_step_phone',
      const AppShell(location: '/jobs/anil', child: JobScreen(id: 'anil')),
      height: 1100,
      overrides: [...demoOverrides(me: demoShravan), ...jobsMoneyOverrides(jobs: {'anil': anilLedger})],
      act: (tester) async {
        await tester.tap(find.byIcon(ArkaIcons.menu).first);
        await settle(tester);
        await tester.tap(find.text('Add a step'));
        await settle(tester);
      },
    );
  });
}
