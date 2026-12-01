@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/core/theme/theme.dart';
import 'package:arka/modules/jobs/cancel_screen.dart';
import 'package:arka/modules/jobs/collect_screen.dart';
import 'package:arka/modules/jobs/dispatch_screen.dart';
import 'package:arka/modules/jobs/installation_screen.dart';
import 'package:arka/modules/jobs/job_proof.dart';
import 'package:arka/modules/jobs/job_screen.dart';
import 'package:arka/modules/jobs/jobs_list_screen.dart';
import 'package:arka/modules/jobs/serials_screen.dart';
import 'package:arka/modules/jobs/stage_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'jobs_fakes.dart';
import 'jobs_money_fakes.dart' show FakePhotoStore;
import 'shots.dart';

/// Like shoot, with [act] run on the page before the picture: typing an amount, picking a choice.
Future<void> shootAfter(WidgetTester tester, String name, Widget screen, {required double height, required List<Override> overrides, required Future<void> Function(WidgetTester) act}) async {
  await loadFonts();
  final logical = Size(phone.width, height);
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await precacheAllPictures(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(data: MediaQueryData(size: logical, devicePixelRatio: 2, padding: phoneInsets), child: screen),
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

  testWidgets('jobs, windows (Shravan): design/boards/Jobs.png', (tester) async {
    await shoot(
      tester,
      'jobs_windows',
      const AppShell(location: '/jobs', child: JobsListScreen()),
      size: windows,
      height: 1560,
      overrides: [...demoOverrides(me: demoShravan), ...demoJobsOverrides()],
    );
  });

  testWidgets('jobs board, windows (Shravan): design/boards/Board.png', (tester) async {
    await shoot(
      tester,
      'jobs_board_windows',
      const AppShell(location: '/jobs', child: JobsListScreen(view: JobsView.board)),
      size: windows,
      height: 960,
      overrides: [...demoOverrides(me: demoShravan), ...demoJobsOverrides()],
    );
  });

  testWidgets('jobs, phone (Aryan): the list by stage, in the style of design/boards/Leads.png', (tester) async {
    await shoot(
      tester,
      'jobs_phone',
      const AppShell(location: '/jobs', child: JobsListScreen()),
      height: 1690,
      overrides: [...demoOverrides(), ...demoJobsOverrides(items: demoJobItemsFor('aryan'))],
    );
  });

  testWidgets('job, phone (Aryan): design/boards/Job.png', (tester) async {
    await shoot(
      tester,
      'job_phone',
      const AppShell(location: '/jobs/kavita', child: JobScreen(id: 'kavita')),
      height: 3300,
      overrides: [...demoOverrides(), ...demoJobsOverrides()],
    );
  });

  testWidgets('job, windows (Shravan): design/boards/JobWin.png', (tester) async {
    await shoot(
      tester,
      'job_windows',
      const AppShell(location: '/jobs/kavita', child: JobScreen(id: 'kavita')),
      size: windows,
      height: 1290,
      overrides: [...demoOverrides(me: demoShravan), ...demoJobsOverrides()],
    );
  });

  testWidgets('stage, phone (Akansha): design/boards/Stage.png', (tester) async {
    await shoot(
      tester,
      'stage_phone',
      const AppShell(location: '/jobs/anil/stage/registration', child: StageScreen(id: 'anil', stage: 'registration')),
      height: 1500,
      overrides: [...demoOverrides(me: demoAkansha, rights: demoDocRights), ...demoJobsOverrides()],
    );
  });

  testWidgets('installation, phone (Saurav): design/boards/Installation.png', (tester) async {
    await shoot(
      tester,
      'installation_phone',
      const AppShell(location: '/jobs/suresh/installation', child: InstallationScreen(id: 'suresh')),
      height: 1180,
      overrides: [...demoOverrides(me: demoSaurav, rights: demoInstallerRights), ...demoJobsOverrides()],
    );
  });

  testWidgets('collect, phone (Aryan): design/boards/Collect.png, with 50,000 by cheque typed in', (tester) async {
    await shootAfter(
      tester,
      'collect_phone',
      const AppShell(location: '/jobs/anil/collect/anil_p2', child: CollectScreen(jobId: 'anil', stepId: 'anil_p2')),
      height: 2290,
      overrides: [...demoOverrides(), ...demoJobsOverrides(), jobPhotoStoreProvider.overrideWithValue(const FakePhotoStore())],
      act: (tester) async {
        await tester.enterText(find.byType(TextField).first, '50000');
        await tester.pump();
        await tester.tap(find.text('Cheque'));
        await tester.pump();
        await tester.enterText(find.byType(TextField).at(1), '004512');
        await tester.enterText(find.byType(TextField).at(2), 'SBI, Dayal Bagh');
        await tester.pump();
        // the photo of the cheque: on a PC the files open; the stand-in gives a photo and keeps it
        await tester.tap(find.text('Add'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        FocusManager.instance.primaryFocus?.unfocus();
      },
    );
  });

  testWidgets('cancel, windows (Shravan): design/boards/CancelJob.png', (tester) async {
    await shoot(
      tester,
      'cancel_windows',
      const AppShell(location: '/jobs/naveen/cancel', child: CancelScreen(id: 'naveen')),
      size: windows,
      height: 1210,
      overrides: [...demoOverrides(me: demoShravan), ...demoJobsOverrides()],
    );
  });

  testWidgets('dispatch, phone (Pankaj): design/boards/Dispatch.png', (tester) async {
    await shoot(
      tester,
      'dispatch_phone',
      const AppShell(location: '/jobs/rohit/dispatch', child: DispatchScreen(id: 'rohit')),
      height: 1760,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights), ...demoJobsOverrides(inverterScanned: true)],
    );
  });

  testWidgets('serials, phone (Saurav): design/boards/SerialScanner.png', (tester) async {
    await shoot(
      tester,
      'serials_phone',
      const AppShell(location: '/jobs/rohit/serials', child: SerialsScreen(id: 'rohit')),
      height: 1060,
      overrides: [...demoOverrides(me: demoSaurav, rights: demoInstallerRights), ...demoJobsOverrides()],
    );
  });
}
