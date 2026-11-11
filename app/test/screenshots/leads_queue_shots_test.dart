@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/modules/leads/lead_add_screen.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_screen.dart';
import 'package:arka/modules/leads/needs_attention_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart' hide demoAnjali;
import 'leads_queue_fakes.dart';
import 'shots.dart';

void main() {
  testWidgets('leads, phone (Anjali, telecaller): design/boards/LeadQueue.png', (tester) async {
    await shoot(
      tester,
      'leads_queue_phone',
      const AppShell(location: '/leads', child: LeadsScreen()),
      height: 1310,
      overrides: queueOverrides(me: demoAnjali, rights: demoTelecallerRights, now: demoQueueNow, leads: demoAnjaliLeads),
    );
  });

  testWidgets('my leads, phone (Aryan, sales executive): design/boards/LeadQueueExec.png', (tester) async {
    await shoot(
      tester,
      'leads_queue_exec_phone',
      const AppShell(location: '/leads', child: LeadsScreen()),
      height: 1060,
      overrides: queueOverrides(me: demoAryan, rights: demoExecutiveRights, now: demoExecNow, leads: demoAryanLeads, calls: demoCallsToLog),
    );
  });

  testWidgets('leads, phone, Team (Anjali with leads.watch): the sales team\'s leads, read only', (tester) async {
    await shoot(
      tester,
      'leads_queue_team_phone',
      const AppShell(location: '/leads', child: LeadsScreen(queue: LeadQueue.team)),
      height: 1120,
      overrides: queueOverrides(me: demoAnjali, rights: demoTelecallerWatchRights, now: demoQueueNow, leads: [...demoAnjaliLeads, ...demoTeamLeads]),
    );
  });

  testWidgets('add a lead, phone, a known number: design/boards/AddLead.png', (tester) async {
    await shoot(
      tester,
      'lead_add_known_phone',
      const AddLeadScreen(phone: demoKnownNumber),
      height: 844,
      overrides: queueOverrides(
        me: demoAnjali,
        rights: demoTelecallerWatchRights,
        now: demoAddNow,
        leads: demoAnjaliLeads,
        matches: {demoKnownNumber: demoKnownMatches},
      ),
    );
  });

  testWidgets('leads, windows (Shravan): the queues as a table, design/boards/Pipeline.png', (tester) async {
    await shoot(
      tester,
      'leads_queue_windows',
      const AppShell(location: '/leads', child: LeadsScreen(queue: LeadQueue.all)),
      size: windows,
      height: 1620,
      overrides: queueOverrides(me: demoShravan, rights: demoOwnerQueueRights, now: demoQueueNow, leads: demoPipelineLeads, attention: demoAttention),
    );
  });

  testWidgets('leads, windows (Shravan): the Pipeline, a column per stage', (tester) async {
    await shoot(
      tester,
      'leads_pipeline_windows',
      const AppShell(location: '/leads', child: LeadsScreen(view: LeadsView.pipeline)),
      size: windows,
      height: 900,
      overrides: queueOverrides(me: demoShravan, rights: demoOwnerQueueRights, now: demoQueueNow, leads: demoPipelineLeads, attention: demoAttention),
    );
  });

  testWidgets('needs attention, phone (Shravan)', (tester) async {
    await shoot(
      tester,
      'needs_attention_phone',
      const AppShell(location: '/leads/attention', child: NeedsAttentionScreen()),
      height: 1100,
      overrides: queueOverrides(me: demoShravan, rights: demoOwnerQueueRights, now: demoQueueNow, attention: demoAttention),
    );
  });

  testWidgets('needs attention, windows (Shravan)', (tester) async {
    await shoot(
      tester,
      'needs_attention_windows',
      const AppShell(location: '/leads/attention', child: NeedsAttentionScreen()),
      size: windows,
      overrides: queueOverrides(me: demoShravan, rights: demoOwnerQueueRights, now: demoQueueNow, attention: demoAttention),
    );
  });
}
