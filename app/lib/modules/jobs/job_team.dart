import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'job_access.dart';
import 'job_issues.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

// The job's team (testing note 29): each stage's person ahead of time (documents, DISCOM work,
// installation and the rest, from job_team), and the installation lead of this job, picked by the CEO
// or the Operations manager before dispatch, with the other installers added under him.

/// The team from the job's own steps, while job_team loads or when it cannot be read: each stage's
/// step owners with the role their recipe step names.
List<TeamRow> teamFromSteps(JobContext c) {
  final out = <TeamRow>[];
  final seen = <String>{};
  for (final st in c.names.jobStages) {
    for (final s in c.detail.stepsOf(st.key)) {
      final id = s.ownerId;
      if (id == null || s.noButton) continue;
      final role = c.recipeOf(s)?.roleKey ?? '';
      if (!seen.add('${st.key}|$id|$role')) continue;
      out.add(TeamRow(stage: st.key, stageName: st.label, roleKey: role, staffId: id, staffName: c.staff[id]?.name, source: 'rule'));
    }
  }
  return out;
}

/// The team rows of each stage from the stage now on (ahead of time; who did the earlier stages is
/// under People on this job), in the stages' order; stages with nobody are left out.
List<({String stage, String label, int position, List<TeamRow> rows})> teamByStage(JobContext c, List<TeamRow> team) {
  final here = c.names.position('job', c.job.stage);
  return [
    for (final st in c.names.jobStages)
      if (st.position >= here && team.any((r) => r.stage == st.key)) (stage: st.key, label: st.label, position: st.position, rows: [for (final r in team) if (r.stage == st.key) r]),
  ];
}

/// "Akansha, document coordinator" or "Shravan, as nobody holds the installation lead role".
String teamWords(JobContext c, TeamRow r) {
  final name = r.staffName ?? c.name(r.staffId);
  final role = JobContext.roleWord(r.roleKey);
  return switch (r.source) {
    'ceo' => '$name, as nobody holds the $role role',
    'job' => '$name, $role on this job',
    _ => role.isEmpty ? name : '$name, $role',
  };
}

/// The line of a stage on the Team section: its people in one line.
String stageTeamLine(JobContext c, List<TeamRow> rows) {
  final seen = <String>{};
  return [for (final r in rows) if (seen.add('${r.staffId}|${r.roleKey}')) teamWords(c, r)].join(' · ');
}

/// The installation lead of this job: the job's own pick, else the person the rule gives.
String? installationLead(JobContext c, List<TeamRow> team) {
  JobPerson? picked;
  for (final p in c.detail.people) {
    if (p.role == 'installation_lead' && (picked == null || p.addedAt.isAfter(picked.addedAt))) picked = p;
  }
  if (picked != null) return picked.staffId;
  for (final r in team) {
    if (r.roleKey == 'installation_lead' && r.staffId != null) return r.staffId;
  }
  for (final s in c.detail.steps) {
    if (s.recipeKey == 'install' && s.ownerId != null) return s.ownerId;
  }
  return null;
}

/// The installers added under the lead on this job.
List<String> installersOf(JobContext c, String? lead) {
  final out = <String>[];
  for (final p in c.detail.people) {
    if (p.role == 'installer' && p.staffId != lead && !out.contains(p.staffId)) out.add(p.staffId);
  }
  return out;
}

/// Who can lead an installation: the holders of the installation lead and installer roles.
List<StaffInfo> leadChoices(Map<String, StaffInfo> staff) {
  final list = [for (final s in staff.values) if (s.active && (s.roleKeys.contains('installation_lead') || s.roleKeys.contains('installer'))) s];
  list.sort((a, b) {
    final la = a.roleKeys.contains('installation_lead') ? 0 : 1;
    final lb = b.roleKeys.contains('installation_lead') ? 0 : 1;
    return la != lb ? la.compareTo(lb) : a.name.compareTo(b.name);
  });
  return list;
}

/// The line under the lead: who installs with him.
String crewLine(JobContext c, String? lead) {
  final crew = installersOf(c, lead);
  if (lead == null) return 'Not picked yet: the CEO or the Operations manager picks the lead before dispatch';
  if (crew.isEmpty) return 'Installation lead · the installation steps are his';
  return 'Installation lead · ${joinAnd([for (final id in crew) c.name(id)])} ${crew.length == 1 ? 'installs' : 'install'} with him';
}

/// The Team section on the phone: each stage's person ahead of time, then the installation lead with
/// Change (before dispatch) and the installers under him.
class TeamSection extends ConsumerWidget {
  const TeamSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(jobTeamProvider(c.job.id)).valueOrNull ?? teamFromSteps(c);
    final stages = teamByStage(c, team);
    final here = c.names.position('job', c.job.stage);
    final lead = installationLead(c, team);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Team', trailing: Text('who has each stage from now', style: ArkaType.label)),
      ArkaGroup(children: [
        for (final st in stages)
          ArkaCell(
            leading: ArkaTile(color: st.position < here ? ArkaTileColor.softGreen : (st.position == here ? ArkaTileColor.softGold : ArkaTileColor.soft), child: stageIcon(st.position, size: 17)),
            title: '${st.position} ${st.label}',
            titleStyle: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600),
            subtitle: stageTeamLine(c, st.rows),
            trailing: st.position == here ? const ArkaTag('Now', status: ArkaStatus.cust, small: true) : null,
            dense: true,
          ),
      ]),
      const ArkaGap(),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        ArkaCell(
          leading: lead == null ? const ArkaTile(icon: ArkaIcons.build, color: ArkaTileColor.softGold) : PersonAvatar(staffId: lead, name: c.name(lead)),
          title: lead == null ? 'Installation lead' : c.name(lead),
          subtitle: crewLine(c, lead),
          trailing: c.canPickLead
              ? ArkaButton(lead == null ? 'Pick' : 'Change', kind: ArkaButtonKind.tint, small: true, onPressed: () => openLeadSheet(context, c, lead))
              : null,
        ),
        for (final id in installersOf(c, lead)) ArkaCell(leading: PersonAvatar(staffId: id, name: c.name(id), size: ArkaAvatarSize.sm), title: c.name(id), subtitle: 'Installer', dense: true),
        if (c.canAddPerson && lead != null)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.soft),
            title: 'Add an installer',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            dense: true,
            onTap: () => openJobSheet(context, c.job.id, (_) => AddPersonSheet(c: c), done: 'Added to the job.'),
          ),
      ]),
    ]);
  }
}

/// The Team card on Windows.
class WinTeamCard extends ConsumerWidget {
  const WinTeamCard({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(jobTeamProvider(c.job.id)).valueOrNull ?? teamFromSteps(c);
    final stages = teamByStage(c, team);
    final here = c.names.position('job', c.job.stage);
    final lead = installationLead(c, team);
    return ArkaWinCard(
      title: 'Team',
      trailing: c.canPickLead ? ArkaButton(lead == null ? 'Pick the installation lead' : 'Change the lead', kind: ArkaButtonKind.tint, small: true, onPressed: () => openLeadSheet(context, c, lead)) : null,
      children: [
        ArkaRows(children: [
          for (final st in stages)
            ArkaRow(
              leading: ArkaTile(color: st.position < here ? ArkaTileColor.softGreen : (st.position == here ? ArkaTileColor.softGold : ArkaTileColor.soft), child: stageIcon(st.position, size: 17)),
              title: '${st.position} ${st.label}',
              subtitle: stageTeamLine(c, st.rows),
              trailing: st.position == here ? const ArkaTag('Now', status: ArkaStatus.cust, small: true) : null,
              minHeight: 50,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ArkaRow(
            leading: lead == null ? const ArkaTile(icon: ArkaIcons.build, color: ArkaTileColor.softGold) : PersonAvatar(staffId: lead, name: c.name(lead), size: ArkaAvatarSize.sm),
            title: lead == null ? 'Installation lead' : '${c.name(lead)} leads the installation',
            subtitle: crewLine(c, lead),
            minHeight: 50,
            padding: const EdgeInsets.symmetric(vertical: 8),
          ),
        ]),
      ],
    );
  }
}

/// Opens the lead's pick; once saved, the installation steps go to the new lead.
Future<bool> openLeadSheet(BuildContext context, JobContext c, String? lead) =>
    openJobSheet(context, c.job.id, (_) => InstallationLeadSheet(c: c, current: lead), done: 'Saved. The installation steps go to the new lead.');

/// The installation lead of this job (job_set_installation_lead): Saurav, Vishal or another, before
/// dispatch; the installation steps go to him.
class InstallationLeadSheet extends StatefulWidget {
  const InstallationLeadSheet({super.key, required this.c, this.current});

  final JobContext c;
  final String? current;

  @override
  State<InstallationLeadSheet> createState() => _InstallationLeadSheetState();
}

class _InstallationLeadSheetState extends State<InstallationLeadSheet> with SavingState<InstallationLeadSheet> {
  late String? _lead = widget.current;

  void _save() {
    final lead = _lead;
    if (lead == null) return refuse('Pick the lead.');
    if (lead == widget.current) return Navigator.of(context).pop(false);
    save(() => widget.c.repo.setInstallationLead(widget.c.job.id, lead));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ArkaSheet(
      title: 'Installation lead',
      subtitle: '${c.job.customerName} · ${c.job.jobNoText}',
      children: [
        sheetWords('He leads the team on the site: the serials, the installation and the handover papers are his. The other installers are added under him.'),
        const ArkaGap(14),
        PersonPicker(people: leadChoices(c.staff), value: _lead, proposed: widget.current, proposedWords: 'Now', onPick: (id) => setState(() => _lead = id)),
        ProblemNote(problem),
        sheetButtons(context, save: 'Save the lead', onSave: _save, saving: saving, icon: ArkaIcons.check),
      ],
    );
  }
}
