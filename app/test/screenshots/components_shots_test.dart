@Tags(['screenshots'])
library;

// One tall picture of every component in core/ui once, at phone width, so an engineer sees the
// system at a glance (goldens/components.png). Each block is named after the CSS class it mirrors.

import 'package:arka/core/ui/arka_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';

void main() {
  testWidgets('components sheet', (tester) async {
    await shoot(tester, 'components', const _ComponentsSheet(), height: 6400, insets: EdgeInsets.zero);
  });
}

class _ComponentsSheet extends StatelessWidget {
  const _ComponentsSheet();

  @override
  Widget build(BuildContext context) {
    final tiles = ArkaTileColor.values.take(11).toList();
    final stages = [
      for (var i = 1; i <= 9; i++)
        ArkaStep(
          icon: stageIcon(i, size: 20),
          label: stageNames[i - 1],
          state: i < 6 ? ArkaStepState.done : (i == 6 ? ArkaStepState.now : ArkaStepState.next),
        ),
    ];
    return ArkaPage(
      children: [
        const ArkaLargeTitle(eyebrow: 'core/ui, every piece once', title: 'Components', trailing: ArkaAvatar.me('Aryan')),
        const ArkaLabel('.lt .ey .sh .lbl .cap', first: true),
        const ArkaSectionHeader('Section title', action: 'Action'),
        const ArkaCaption('A caption under a group, 13 on 18, ink2.'),

        const ArkaLabel('.g .c .it (ArkaGroup, ArkaCell, ArkaTile)'),
        ArkaGroup(children: [
          const ArkaCell(leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.green), title: 'Title 16 medium', subtitle: 'The line under it, 13 ink2', chevron: true),
          const ArkaCell(leading: ArkaTile(icon: ArkaIcons.visits, color: ArkaTileColor.blue), title: 'With a value', value: 'Value', chevron: true),
          const ArkaCell(leading: ArkaTile(icon: ArkaIcons.money, color: ArkaTileColor.yellow), title: 'With a strong value', value: '₹4,500', strongValue: true),
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.problem, color: ArkaTileColor.red), title: 'A red line', subtitleStyle: ArkaType.subRed, subtitle: '1 day late'),
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.sounds, color: ArkaTileColor.purple), title: 'With a switch', subtitle: 'ArkaSwitch', trailing: ArkaSwitch(value: true, onChanged: (_) {})),
          const ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Dense, 15 px', subtitle: 'dense: true, as on Home', dense: true, chevron: true),
        ]),
        const ArkaLabel('.g.ia (avatars in cells)'),
        const ArkaGroup(inset: ArkaInset.avatar, children: [
          ArkaCell(leading: ArkaAvatar('Kamlesh Tomar'), title: 'Kamlesh Tomar', subtitle: 'With Gaurav · no answer since Tue 27 Oct', trailing: ArkaTag('In', status: ArkaStatus.ok)),
          ArkaCell(leading: ArkaAvatar('Vikas Jain'), title: 'Vikas Jain', subtitle: 'Call 4 of 6', trailing: ArkaRoundButton(icon: ArkaIcons.call, onPressed: null)),
        ]),

        const ArkaLabel('.it colours'),
        ArkaCard(
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in tiles) ArkaTile(icon: ArkaIcons.call, color: c),
            const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft, large: true),
            const ArkaTile(color: ArkaTileColor.teal, child: ArkaPanelIcon(size: 17)),
          ]),
        ),

        const ArkaLabel('.av (ArkaAvatar)'),
        const ArkaCard(
          child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ArkaAvatar('Aryan', size: ArkaAvatarSize.xs),
            ArkaAvatar('Anjali', size: ArkaAvatarSize.sm, color: ArkaAvatarColor.blue),
            ArkaAvatar('Akansha', color: ArkaAvatarColor.yellow),
            ArkaAvatar('Gaurav', color: ArkaAvatarColor.red),
            ArkaAvatar('Pankaj', color: ArkaAvatarColor.gray),
            ArkaAvatar('Saurav', color: ArkaAvatarColor.purple),
            ArkaAvatar.me('Shravan'),
            ArkaAvatar('Rakesh Sharma', size: ArkaAvatarSize.lg),
          ]),
        ),

        const ArkaLabel('.card .wg .w (ArkaCard, ArkaWidgetGrid)'),
        const ArkaWidgetGrid(children: [
          ArkaWidget(number: '26', label: 'Days present'),
          ArkaWidget(number: '1', label: 'Late day, 2 hours', look: ArkaWidgetLook.red),
          ArkaWidget(number: '15', label: 'On time in a row', look: ArkaWidgetLook.gold),
        ]),

        const ArkaLabel('.bt (ArkaButton) .cb .acts'),
        ArkaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ArkaActions(columns: 2, children: [
              ArkaButton('Main action', icon: ArkaIcons.call, onPressed: () {}),
              ArkaButton('Second action', icon: ArkaIcons.directions, kind: ArkaButtonKind.tint, onPressed: () {}),
              ArkaButton('Quiet', kind: ArkaButtonKind.gray, onPressed: () {}),
              ArkaButton('White', kind: ArkaButtonKind.white, onPressed: () {}),
              ArkaButton('Gold', kind: ArkaButtonKind.gold, onPressed: () {}),
              const ArkaButton('Not ready'),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              ArkaButton('Small', icon: ArkaIcons.exportExcel, kind: ArkaButtonKind.tint, small: true, onPressed: () {}),
              ArkaButton('Small gray', kind: ArkaButtonKind.gray, small: true, onPressed: () {}),
              ArkaButton('Plain', kind: ArkaButtonKind.plain, onPressed: () {}),
              ArkaButton('Red', kind: ArkaButtonKind.red, onPressed: () {}),
              ArkaRoundButton(icon: ArkaIcons.call, onPressed: () {}),
              ArkaRoundButton(icon: ArkaIcons.whatsapp, kind: ArkaRoundKind.soft, onPressed: () {}),
              ArkaRoundButton(icon: ArkaIcons.close, kind: ArkaRoundKind.gray, onPressed: () {}),
            ]),
            const SizedBox(height: 10),
            ArkaButton('Block', block: true, onPressed: () {}),
          ]),
        ),

        const ArkaLabel('.qa (ArkaQuickActions)'),
        const ArkaQuickActions(children: [
          ArkaQuickAction(icon: ArkaIcons.call, label: 'Call'),
          ArkaQuickAction(icon: ArkaIcons.whatsapp, label: 'WhatsApp'),
          ArkaQuickAction(icon: ArkaIcons.document, label: 'Her page'),
          ArkaQuickAction(icon: ArkaIcons.addNote, label: 'Add a note'),
        ]),

        const ArkaLabel('.chip .chips (ArkaChip)'),
        const ArkaChips(children: [
          ArkaChip('Chip'),
          ArkaChip('On', state: ArkaChipState.on),
          ArkaChip('Picked chip', state: ArkaChipState.selected),
          ArkaChip('Stage: all', trailing: ArkaIcons.chevronDown),
          ArkaChip('With icon', icon: ArkaIcons.call),
        ]),

        const ArkaLabel('.seg (ArkaSegmented)'),
        ArkaSegmented<int>(
          items: const [ArkaSegment(0, 'All', count: 8), ArkaSegment(1, 'Calls', count: 4), ArkaSegment(2, 'Help', count: 3), ArkaSegment(3, 'Visits', count: 1), ArkaSegment(4, 'Waiting', count: 3)],
          selected: 0,
          onSelect: (_) {},
        ),
        const ArkaGap(10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaSegmented<int>(
            compact: true,
            items: const [ArkaSegment(0, 'List', icon: ArkaIcons.list), ArkaSegment(1, 'Board', icon: ArkaIcons.board)],
            selected: 0,
            onSelect: (_) {},
          ),
        ),

        const ArkaLabel('.sf .search (ArkaSearchField, ArkaWinSearch)'),
        const ArkaSearchField(hint: 'Name, phone or area'),
        const ArkaGap(10),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ArkaWinSearch(hint: 'Name, phone, job number or serial')),

        const ArkaLabel('.tg .dt .kd .vf .nv .dots .badge (status)'),
        const ArkaCard(
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ArkaTag('On track', status: ArkaStatus.ok),
            ArkaTag('Our delay: 1 day late', status: ArkaStatus.late),
            ArkaTag('DVVNL: day 18 of 15', status: ArkaStatus.out),
            ArkaTag('Waiting on customer', status: ArkaStatus.cust),
            ArkaTag('Torrent: day 6 of 15', status: ArkaStatus.wait),
            ArkaTag('Hot', status: ArkaStatus.gold),
            ArkaTag('New', status: ArkaStatus.mint),
            ArkaTag('We are 1 day late', status: ArkaStatus.late, small: true),
            ArkaTag('We are late 3', status: ArkaStatus.late, dot: true),
            ArkaKind(ArkaTaskKind.doIt),
            ArkaKind(ArkaTaskKind.check),
            ArkaKind(ArkaTaskKind.ask),
            ArkaVerified(verified: true),
            ArkaVerified(verified: false),
            ArkaDots(4),
            ArkaDots(2, warm: true),
            ArkaBadge(5),
          ]),
        ),

        const ArkaLabel('.stp .si .bd (ArkaStepper, ArkaStepIcon)'),
        ArkaCard(
          child: Column(children: [
            ArkaStepper(steps: stages),
            const SizedBox(height: 16),
            const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              ArkaStepIcon(icon: Icon(ArkaIcons.booking), state: ArkaStepState.done, size: ArkaStepSize.lg),
              ArkaStepIcon(icon: Icon(ArkaIcons.registration), state: ArkaStepState.now, size: ArkaStepSize.lg),
              ArkaStepIcon(icon: Icon(ArkaIcons.discomApproval), state: ArkaStepState.pend, size: ArkaStepSize.lg),
              ArkaStepIcon(icon: Icon(ArkaIcons.payment), state: ArkaStepState.next, size: ArkaStepSize.lg),
              ArkaStepIcon(icon: ArkaPanelIcon(size: 20), state: ArkaStepState.late, size: ArkaStepSize.lg),
            ]),
          ]),
        ),
        const ArkaLabel('.stw (ArkaStepperWide)'),
        ArkaCard(child: ArkaStepperWide(steps: stages.take(6).toList())),

        const ArkaLabel('.ck .pr .ladder (ArkaCheck, ArkaProgress, ArkaLadder)'),
        const ArkaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ArkaCheck(state: ArkaCheckState.done),
              SizedBox(width: 14),
              ArkaCheck(state: ArkaCheckState.part),
              SizedBox(width: 14),
              ArkaCheck(state: ArkaCheckState.warn),
              SizedBox(width: 14),
              ArkaCheck(),
            ]),
            SizedBox(height: 14),
            ArkaProgress(value: 0.625),
            SizedBox(height: 10),
            ArkaProgress.segments(count: 9, done: 5, now: 5),
            SizedBox(height: 14),
            ArkaLadder(count: 4),
          ]),
        ),

        const ArkaLabel('.nt (ArkaNote)'),
        const ArkaNote(icon: ArkaIcons.info, text: 'Touch targets at least 44 px, text contrast 4.5 to 1, no scroll bars, no dashes in copy.'),
        const ArkaNote(icon: ArkaIcons.badgeCheck, kind: ArkaNoteKind.mint, strong: 'On time 15 days in a row.', text: 'Thank you.'),
        const ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: 'The material went out before SBI paid, so ₹1,79,000 is at risk until the bank pays.'),
        const ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.blue, text: 'DVVNL feasibility, filed 11 Oct, usually 15 days.'),
        const ArkaNote(icon: ArkaIcons.problem, kind: ArkaNoteKind.red, text: 'Cheque bounced: insufficient funds. Back to Aryan as a task.'),

        const ArkaLabel('.inp .frm .fld .ta (inputs)'),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Phone number', icon: ArkaIcons.call)),
        const ArkaGap(10),
        const ArkaForm(children: [
          ArkaField(label: 'Roof length', value: '32', unit: 'ft'),
          ArkaField(label: 'DISCOM', value: 'Torrent Power', trailing: ArkaChevron()),
          ArkaField(label: 'Sanctioned load', placeholder: 'Not filled yet'),
          ArkaField(label: 'Notes', child: ArkaFieldText(hint: 'In your own words')),
        ]),
        const ArkaGap(10),
        const ArkaTextArea(hint: 'What the customer said', margin: EdgeInsets.symmetric(horizontal: 16)),

        const ArkaLabel('.sheet .grab (ArkaSheet, inline)'),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: ArkaColors.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(ArkaRadius.sheet)),
            boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 30, offset: Offset(0, -10))],
          ),
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: ArkaSheet(
              title: 'Profile photo',
              subtitle: 'Your team and your customers will see it.',
              scrollable: false,
              children: [
                const ArkaGap(14),
                const ArkaGroup(children: [
                  ArkaCell(leading: ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.green), title: 'Take a photo'),
                  ArkaCell(leading: ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.blue), title: 'Choose from the gallery'),
                ]),
                Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () {})),
              ],
            ),
          ),
        ),

        const ArkaLabel('.nb .ib (ArkaNavBar) and .tb (ArkaTabBar)'),
        MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          child: Column(children: [
            ArkaNavBar(title: 'Check in', back: 'Home', onBack: () {}, actions: [ArkaIconButton(icon: ArkaIcons.menu, onPressed: () {})]),
            const ArkaGap(10),
            ArkaTabBar(
              tabs: const [
                ArkaTab(icon: ArkaIcons.home, label: 'Home', path: '/home'),
                ArkaTab(icon: ArkaIcons.myDay, label: 'My Day', path: '/my-day'),
                ArkaTab(icon: ArkaIcons.leads, label: 'Leads', path: '/leads'),
                ArkaTab(icon: ArkaIcons.jobs, label: 'Jobs', path: '/jobs'),
                ArkaTab(icon: ArkaIcons.more, label: 'More', path: '/more'),
              ],
              index: 0,
              onTap: (_) {},
            ),
          ]),
        ),

        const ArkaLabel('.top .kp .k (ArkaTop, ArkaKpi)'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ArkaTop(title: 'Jobs', sub: '16 running · Friday, 30 October'),
            SizedBox(height: 12),
            ArkaKpiRow(children: [
              ArkaKpi(label: 'Running jobs', number: '16'),
              ArkaKpi(label: 'We are late', number: '3', small: 'on our side', look: ArkaKpiLook.red),
            ]),
            SizedBox(height: 12),
            ArkaKpiRow(children: [
              ArkaKpi(label: 'Waiting on the customer', number: '3', look: ArkaKpiLook.gold),
              ArkaKpi(label: 'Received this month', number: '₹9,86,500', look: ArkaKpiLook.green),
            ]),
          ]),
        ),

        const ArkaLabel('.wc .ph .row (ArkaWinCard, ArkaRow)'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaWinCard(
            title: 'Pending from banks',
            trailing: Text('₹2,97,000', style: ArkaType.winCardTitle),
            children: [
              ArkaRows(children: [
                const ArkaRow(leading: ArkaTile(icon: ArkaIcons.bank, color: ArkaTileColor.blue), title: 'Kavita Rawat · ₹1,79,000 · SBI Sanjay Place', subtitle: 'Work completion report filed 22 Oct · bank visit awaited'),
                ArkaRow(leading: const ArkaAvatar('Gaurav', size: ArkaAvatarSize.sm), title: 'Gaurav · check in away', subtitle: '"Survey at 10:15 in Lohamandi" · sent 6:41 pm', trailing: ArkaButton('Approve', small: true, onPressed: () {})),
              ]),
            ],
          ),
        ),

        const ArkaLabel('.tw .tbl (ArkaTable)'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: ArkaTable(
            columns: [ArkaTableColumn('Customer', flex: 1.6), ArkaTableColumn('Stage', flex: 1.2), ArkaTableColumn('Days', right: true, width: 64), ArkaTableColumn('Status', flex: 1.5)],
            rows: [
              ArkaTableRow([ArkaTableName('Geeta Devi', line: '2 kW · DVVNL · loan'), ArkaTableText('1 Booking'), ArkaTableText('3', tabular: true), ArkaTag('1 day late', status: ArkaStatus.late, small: true)]),
              ArkaTableRow([ArkaTableName('Anil Bansal', line: '3 kW · Torrent'), ArkaTableText('2 Registration'), ArkaTableText('1', tabular: true), ArkaTag('Needs his code', status: ArkaStatus.cust, small: true)], attention: true),
              ArkaTableRow([ArkaTableName('Rohit Khandelwal', line: '5 kW · Torrent'), ArkaTableText('5 Installation'), ArkaTableText('0', tabular: true), ArkaTag('On track', status: ArkaStatus.ok, small: true)]),
            ],
          ),
        ),

        const ArkaLabel('.col .colh .kc (ArkaBoardColumn, ArkaBoardCard)'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: ArkaBoardColumn(title: '1 Booking', count: 2, children: [
                ArkaBoardCard(title: 'Geeta Devi', line: '2 kW · DVVNL · loan', tag: ArkaTag('We are 1 day late', status: ArkaStatus.late, small: true, wrap: true), note: 'Verify her documents · Akansha'),
                ArkaBoardCard(title: 'Harish Pal', line: '4 kW · Torrent · own funds', tag: ArkaTag('Waiting for his PAN', status: ArkaStatus.cust, small: true, wrap: true), note: '2nd reminder sent · Akansha'),
              ]),
            ),
            SizedBox(width: 10),
            Expanded(
              child: ArkaBoardColumn(title: '2 Registration', count: 1, children: [
                ArkaBoardCard(title: 'Anil Bansal', line: '3 kW · Torrent · own funds', tag: ArkaTag('Needs his one-time code', status: ArkaStatus.cust, small: true, wrap: true), note: 'Approve the agreement · Akansha'),
              ]),
            ),
          ]),
        ),

        const ArkaLabel('.side .brand .grp .glbl .badge .me (ArkaSidebar)'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: 560,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ArkaSidebar(
                location: '/jobs',
                onGo: (_) {},
                name: 'Shravan',
                role: 'Owner',
                groups: const [
                  ArkaSideGroup('Work', [
                    ArkaSideLink(icon: ArkaIcons.home, label: 'Home', path: '/home'),
                    ArkaSideLink(icon: ArkaIcons.jobs, label: 'Jobs', path: '/jobs'),
                    ArkaSideLink(icon: ArkaIcons.leads, label: 'Leads', path: '/leads'),
                    ArkaSideLink(icon: ArkaIcons.attention, label: 'Needs attention', path: '/attention', badge: 5),
                  ]),
                  ArkaSideGroup('Money', [
                    ArkaSideLink(icon: ArkaIcons.money, label: 'Money', path: '/money'),
                    ArkaSideLink(icon: ArkaIcons.bank, label: 'Bank desk', path: '/bank'),
                  ]),
                  ArkaSideGroup('Settings', [
                    ArkaSideLink(icon: ArkaIcons.settings, label: 'Roles and Settings', path: '/settings'),
                  ]),
                ],
              ),
            ),
          ),
        ),
        const ArkaGap(24),
      ],
    );
  }
}
