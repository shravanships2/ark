import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// What Won made, for the Won moment: the job, the agreed price, and the booking amount taken today (none
/// on a loan job booked without one).
class WonMade {
  const WonMade({required this.job, required this.price, this.token});

  final JobLink job;
  final num price;
  final num? token;
}

/// "Ritu Agrawal · 4 kW on-grid · ₹2,05,000": the line under Booked.
String wonLine(LeadRow lead, num price) {
  final kw = lead.sizeWantedKw;
  final type = lead.systemType == null ? null : LeadWords.of(LeadWords.systemTypes, lead.systemType).toLowerCase();
  return [
    lead.name,
    if (kw != null) [('${plainNumber(kw)} kW'), if (type != null) type].join(' '),
    rupees(price),
  ].join(' · ');
}

/// Build 16 (the WonMoment board, solution section 14): the moment after the booking amount. The trophy,
/// Booked, the lead with its size and price; the booking amount and the job made; Open the job, or back to
/// Leads. Pops true for Open the job, false for Back to Leads.
class WonMomentPage extends StatelessWidget {
  const WonMomentPage({super.key, required this.lead, required this.made});

  final LeadRow lead;
  final WonMade made;

  @override
  Widget build(BuildContext context) {
    final token = made.token;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaMoment(picture: 'trophy', size: 112, big: true, title: 'Booked', line: wonLine(lead, made.price), margin: const EdgeInsets.fromLTRB(24, 56, 24, 8)),
      const ArkaGap(16),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaPicture('coin', size: 36),
          title: token == null || token <= 0 ? 'No booking amount today' : 'Booking amount received',
          titleStyle: ArkaType.titleBold,
          subtitle: token == null || token <= 0 ? 'The bank loan pays the rest' : '${rupees(token)} · the receipt photo is saved',
        ),
        ArkaCell(
          leading: const ArkaPicture('roof', size: 36),
          title: 'The job is ready',
          titleStyle: ArkaType.titleBold,
          subtitle: '${made.job.jobNo} · in Booking, with its tasks and the payment plan',
        ),
      ]),
    ]);
    final buttons = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaButton('Open the job', block: true, onPressed: () => Navigator.pop(context, true)),
      const ArkaGap(10),
      ArkaButton('Back to Leads', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context, false)),
    ]);
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              Expanded(child: SingleChildScrollView(child: body)),
              Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: buttons),
            ]),
          ),
        ),
      ),
    );
  }
}
