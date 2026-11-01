import 'package:flutter/material.dart';

import 'cards.dart';
import 'frame.dart';
import 'groups.dart';
import 'icons.dart';
import 'type.dart';
import 'windows.dart';

/// A page whose module is not built yet: its name, one line on what it will show, in the frame of
/// the platform. The sidebar routes to these so nothing crashes before the page exists.
class BeingBuiltScreen extends StatelessWidget {
  const BeingBuiltScreen({super.key, required this.title, required this.line, this.icon = ArkaIcons.build, this.back = 'Home'});

  final String title;
  final String line;
  final IconData icon;
  final String back;

  @override
  Widget build(BuildContext context) {
    final body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ArkaTile(icon: icon, color: ArkaTileColor.soft, large: true),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('$title is being built', style: ArkaType.title),
          const SizedBox(height: 4),
          Text(line, style: ArkaType.sub),
          const SizedBox(height: 10),
          Text('It opens here as soon as its sprint is done. Until then, nothing to do on this page.', style: ArkaType.tiny),
        ]),
      ),
    ]);
    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(children: [
        ArkaTop(title: title, sub: 'Being built'),
        ArkaWinCard(children: [body]),
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(title: title, back: Navigator.of(context).canPop() ? back : null),
      children: [
        const SizedBox(height: 8),
        ArkaCard(child: body),
      ],
    );
  }
}

/// The pages the sidebar links to before their modules exist, by route, with the line the product
/// draft gives each one.
const Map<String, ({String title, String line, IconData icon})> beingBuiltPages = {
  '/visits': (
    title: 'Visits',
    line: 'The survey board: unassigned visits at the top, then each executive\'s slots for the day (morning, afternoon, evening) with the customer, the area and the exact time.',
    icon: ArkaIcons.visits,
  ),
  '/quotes': (
    title: 'Quotes',
    line: 'The quote queue: every open quotation task from the field with the lead, who asked, the lines to quote, the due time and who took it; late ones in red.',
    icon: ArkaIcons.quotes,
  ),
  '/attention': (
    title: 'Needs attention',
    line: 'One list of everything that slipped: missed first calls, overdue follow-ups, results missing, quiet leads, unassigned visits and late tasks, each with its owner and how late it is.',
    icon: ArkaIcons.attention,
  ),
  '/money': (
    title: 'Money',
    line: 'Pending from customers, received, cheques not cleared yet and pending from banks as four plain numbers, then the pending list, the cheque table and the bank block.',
    icon: ArkaIcons.money,
  ),
  '/bank': (
    title: 'Bank desk',
    line: 'The loan jobs by branch: branch day lists, the letters to print, the loan documents and what each bank still has to release.',
    icon: ArkaIcons.bank,
  ),
  '/discom': (
    title: 'DISCOM desk',
    line: 'The DISCOM day list: pending Torrent and DVVNL work grouped by office, so one visit clears many files, with the portal age of every application.',
    icon: ArkaIcons.discom,
  ),
  '/serials': (
    title: 'Serials and dispatch',
    line: 'A serial table per job as the installer scans, the Excel export for the DCR portal, the stock list check and the dispatch lists with who packed what.',
    icon: ArkaIcons.serials,
  ),
  '/team': (
    title: 'Sales team',
    line: 'One card per executive: where he checked in and out, his day as a timeline, four numbers and the month; then his leads, open help requests and Needs a word.',
    icon: ArkaIcons.salesTeam,
  ),
  '/attendance': (
    title: 'Attendance',
    line: 'Who checked in when and where, with the selfie, check-out, hours, late hours, early leave, the requests waiting for approval and the month day by day; export for the salary sheet.',
    icon: ArkaIcons.attendance,
  ),
  '/calls': (
    title: 'Calls',
    line: 'Every call with a lead: who called, when, how long, answered or missed, and whether the result was verified against a real call; filter by person and day.',
    icon: ArkaIcons.calls,
  ),
  '/settings': (
    title: 'Roles and Settings',
    line: 'Roles and their rights, responsibilities per step, due rules and escalation days, office hours and holidays, and every number the app uses.',
    icon: ArkaIcons.settings,
  ),
};
