@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/modules/jobs/cancel_screen.dart';
import 'package:arka/modules/jobs/collect_screen.dart';
import 'package:arka/modules/jobs/dispatch_screen.dart';
import 'package:arka/modules/jobs/installation_screen.dart';
import 'package:arka/modules/jobs/job_screen.dart';
import 'package:arka/modules/jobs/jobs_list_screen.dart';
import 'package:arka/modules/jobs/serials_screen.dart';
import 'package:arka/modules/jobs/stage_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'jobs_fakes.dart';
import 'shots.dart';

void main() {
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
      height: 2400,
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
      height: 1240,
      overrides: [...demoOverrides(me: demoAkansha, rights: demoDocRights), ...demoJobsOverrides()],
    );
  });

  testWidgets('installation, phone (Saurav): design/boards/Installation.png', (tester) async {
    await shoot(
      tester,
      'installation_phone',
      const AppShell(location: '/jobs/suresh/installation', child: InstallationScreen(id: 'suresh')),
      height: 1060,
      overrides: [...demoOverrides(me: demoSaurav, rights: demoInstallerRights), ...demoJobsOverrides()],
    );
  });

  testWidgets('collect, phone (Aryan): design/boards/Collect.png', (tester) async {
    await shoot(
      tester,
      'collect_phone',
      const AppShell(location: '/jobs/anil/collect/anil_p2', child: CollectScreen(jobId: 'anil', stepId: 'anil_p2')),
      height: 2210,
      overrides: [...demoOverrides(), ...demoJobsOverrides()],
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
      height: 1660,
      overrides: [...demoOverrides(me: demoPankaj, rights: demoInventoryRights), ...demoJobsOverrides()],
    );
  });

  testWidgets('serials, phone (Saurav): design/boards/SerialScanner.png', (tester) async {
    await shoot(
      tester,
      'serials_phone',
      const AppShell(location: '/jobs/rohit/serials', child: SerialsScreen(id: 'rohit')),
      height: 940,
      overrides: [...demoOverrides(me: demoSaurav, rights: demoInstallerRights), ...demoJobsOverrides()],
    );
  });
}
