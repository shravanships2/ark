import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_repository.dart';
import 'customers_models.dart';
import 'customers_repository.dart';
import 'customers_screen.dart';

/// One customer (sprint 3a): who they are and how to reach them, the connection, the jobs with their stage,
/// the documents, the money due and received, the service tickets and the referrals. It only reads: its
/// buttons call, open WhatsApp or Maps, or open the job or the lead for those who may. Each part shows what
/// the person's own rights let them see. Phone and Windows. [leadId] is the won lead's id.
class CustomerScreen extends ConsumerWidget {
  const CustomerScreen({super.key, required this.leadId});

  final String leadId;

  Future<void> _refresh(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(customerPageProvider(leadId));
    try {
      await container.read(customerPageProvider(leadId).future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  static Future<void> _call(BuildContext context, String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await openDialer(phone)) {
      await Clipboard.setData(ClipboardData(text: spacedPhone(phone)));
      messenger.showSnackBar(SnackBar(content: Text('Calls go from the phone. ${spacedPhone(phone)} is copied.')));
    }
  }

  static Future<void> _whatsApp(BuildContext context, String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await openWhatsApp(phone)) {
      await Clipboard.setData(ClipboardData(text: spacedPhone(phone)));
      messenger.showSnackBar(SnackBar(content: Text('WhatsApp did not open here. ${spacedPhone(phone)} is copied.')));
    }
  }

  static Future<void> _maps(BuildContext context, CustomerPage p) async {
    final messenger = ScaffoldMessenger.of(context);
    final query = [p.address, p.area, 'Agra'].whereType<String>().join(', ');
    if (!await openMaps(lat: p.lat, lng: p.lng, query: query)) {
      await Clipboard.setData(ClipboardData(text: query));
      messenger.showSnackBar(const SnackBar(content: Text('Maps did not open here. The address is copied.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(customerPageProvider(leadId));
    final page = async.valueOrNull;
    final now = ref.watch(clockProvider)();
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final wide = ArkaFrame.isWide(context);
    String nameOf(String? id) => people.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? 'someone';

    if (page == null || page.row == null) {
      final String words;
      if (async.hasError) {
        words = CustomersRepository.explain(async.error!);
      } else if (page != null) {
        words = 'This customer is not open to you, or is no longer a customer.';
      } else {
        words = '';
      }
      final body = words.isEmpty
          ? const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)))
          : ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: words, margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0));
      return wide
          ? ArkaWinPage(children: [const ArkaCrumb(first: 'Customers', firstPath: '/customers', name: 'Customer'), body])
          : ArkaPage(navBar: const ArkaNavBar(back: 'Customers'), children: [body]);
    }

    final row = page.row!;
    final phone = page.phones.firstOrNull;
    final latest = page.jobs.where((j) => !j.cancelled).lastOrNull ?? page.jobs.lastOrNull;
    final canOpenLead = page.lead != null;
    void openLead() => context.push('/leads/$leadId');
    void openJob(CustomerJob j) => context.push('/jobs/${j.id}');
    final hasPlace = page.address != null || (page.lat != null && page.lng != null);
    final money = page.moneyAll;
    final docs = page.documentCount;
    final headLine = [
      if (row.jobNo != null) jobNoText(row.jobNo),
      if (row.jobNo != null) row.cancelled ? 'Cancelled' : stageWords(row.stage, name: row.stageName),
      if (page.area != null) page.area!,
      if (row.wonAt != null) 'Won ${OfficeTime.date(row.wonAt!)}',
    ].join(' · ');

    // ----- the parts, each as rows (Windows) or cells (phone)

    final contact = <(IconData, String, String?, VoidCallback?)>[
      for (final (i, ph) in page.phones.indexed) (ArkaIcons.call, spacedPhone(ph), i == 0 ? 'Mobile' : 'Another number', () => _call(context, ph)),
      if (page.secondName != null || page.secondPhone != null)
        (
          ArkaIcons.people,
          [page.secondName, if (page.secondPhone != null) spacedPhone(page.secondPhone!)].whereType<String>().join(' · '),
          'Second contact',
          page.secondPhone == null ? null : () => _call(context, page.secondPhone!),
        ),
      if (page.address != null || page.area != null)
        (ArkaIcons.place, [page.address, page.area].whereType<String>().join(', '), page.landmark == null ? 'Address' : 'Near ${page.landmark}', hasPlace ? () => _maps(context, page) : null),
    ];

    List<ArkaStep> stepsOf(CustomerJob j) => [
          for (var i = 1; i <= 9; i++)
            ArkaStep(
              icon: stageIcon(i),
              label: stageNames[i - 1],
              state: j.cancelled
                  ? ArkaStepState.next
                  : (i < j.stageNo ? ArkaStepState.done : (i == j.stageNo ? ArkaStepState.now : ArkaStepState.next)),
            ),
        ];
    String jobLine(CustomerJob j) => [
          if (j.systemKw != null) kwWords(j.installedKw ?? j.systemKw),
          payWayWords(j.payWay),
          if (j.discom != null) discomShort(j.discom),
          if (!j.cancelled && j.stageSince != null) '${j.stageText} since ${OfficeTime.date(j.stageSince!)}',
          if (!j.cancelled && j.nextStepTitle != null) 'next: ${j.nextStepTitle}',
        ].join(' · ');

    final moneyRows = <(String, String, bool)>[
      ('Due now', money.dueNow > 0 ? rupees(money.dueNow) : 'Nothing due', money.dueNow > 0),
      ('Received', '${rupees(money.received)} of ${rupees(money.planned)}', false),
      if (money.bankPlanned > 0) ('From the bank', '${rupees(money.bankReceived)} of ${rupees(money.bankPlanned)}', false),
      if (money.credit > 0) ('Credit', rupees(money.credit), false),
      if (money.refunded > 0) ('Refunded', rupees(money.refunded), false),
    ];
    final ticketsOpen = page.openTickets.length;
    String ticketLine(CustomerTicket t) => [
          '#${t.ticketNo}',
          if (page.jobs.length > 1 && t.jobId != null) page.jobNos[t.jobId] ?? '',
          if (t.openedAt != null) 'opened ${OfficeTime.date(t.openedAt!)}',
          if (t.open && t.dueAt != null) 'due ${OfficeTime.date(t.dueAt!)}',
          if (t.open && t.ownerId != null) 'with ${nameOf(t.ownerId)}',
          if (!t.open && t.closedAt != null) 'closed ${OfficeTime.date(t.closedAt!)}',
        ].where((s) => s.isNotEmpty).join(' · ');
    Widget ticketTag(CustomerTicket t) {
      if (!t.open) return const ArkaTag('Closed', status: ArkaStatus.ok, small: true);
      final late = t.dueAt != null && t.dueAt!.isBefore(now);
      return ArkaTag(late ? 'Open, late' : 'Open', status: late ? ArkaStatus.late : ArkaStatus.cust, small: true);
    }

    ArkaStatus docStatus(CustomerDocument d) => switch (d.status) {
          'verified' => ArkaStatus.ok,
          'received' => ArkaStatus.out,
          'rejected' => ArkaStatus.late,
          _ => ArkaStatus.wait,
        };
    final referred = page.referredCount ?? row.referredLeads;
    final referredLine = referred == 0
        ? 'No referrals yet. Ask after the handover: a happy customer is the best lead.'
        : '${referred == 1 ? '1 lead' : '$referred leads'} referred${page.referredWon == null ? '' : ', ${page.referredWon} won'}';
    const moneyHidden = 'The money of this customer\'s jobs shows to those who see their money.';
    const docsHidden = 'The ID and bank documents show to those who see them on the job.';

    // ----- Windows

    if (wide) {
      Widget card(String title, List<Widget> children, {Widget? trailing}) => ArkaWinCard(title: title, trailing: trailing, children: children);
      return ArkaWinPage(onRefresh: () => _refresh(context), children: [
        const ArkaCrumb(first: 'Customers', firstPath: '/customers', name: 'Customer'),
        ArkaTop(title: page.name, sub: headLine, actions: [
          if (phone != null) ArkaButton('WhatsApp', icon: ArkaIcons.whatsapp, kind: ArkaButtonKind.tint, small: true, onPressed: () => _whatsApp(context, phone)),
          if (hasPlace) ArkaButton('Maps', icon: ArkaIcons.directions, kind: ArkaButtonKind.gray, small: true, onPressed: () => _maps(context, page)),
          if (canOpenLead) ArkaButton('Open the lead', kind: ArkaButtonKind.gray, small: true, onPressed: openLead),
        ]),
        ArkaWinColumns(flex: const [2, 3], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            card('Contact', [
              ArkaRows(children: [
                if (contact.isEmpty) const ArkaRow(title: 'No contact details yet'),
                for (final c in contact) ArkaRow(leading: ArkaTile(icon: c.$1, color: ArkaTileColor.soft), title: c.$2, subtitle: c.$3, onTap: c.$4),
              ]),
            ]),
            const SizedBox(height: 16),
            card('Connection', [
              ArkaRows(children: [
                for (final (label, value) in page.connection) ArkaRow(title: value, subtitle: label, minHeight: 48, padding: const EdgeInsets.symmetric(vertical: 7)),
              ]),
            ]),
            const SizedBox(height: 16),
            card('Referrals', [
              Text(referredLine, style: ArkaType.small),
              if (page.referrals.isNotEmpty) ...[
                const SizedBox(height: 6),
                ArkaRows(children: [
                  for (final r in page.referrals)
                    ArkaRow(
                      leading: ArkaAvatar(r.name, size: ArkaAvatarSize.sm),
                      title: r.name,
                      subtitle: [r.area, if (r.createdAt != null) 'came ${OfficeTime.date(r.createdAt!)}'].whereType<String>().join(' · '),
                      trailing: ArkaTag(r.standing, status: r.won ? ArkaStatus.ok : ArkaStatus.wait, small: true),
                      onTap: () => context.push('/leads/${r.leadId}'),
                    ),
                ]),
              ],
            ]),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            card('Jobs', trailing: Text(page.jobs.isEmpty ? '' : '${page.jobs.length}', style: ArkaType.small), [
              if (page.jobs.isEmpty)
                Text(
                  row.jobNo == null ? 'Won. The job is not open to you.' : '${jobNoText(row.jobNo)} · ${stageWords(row.stage, name: row.stageName)}. The job is not open to you.',
                  style: ArkaType.small,
                ),
              if (latest != null && !latest.cancelled) ...[
                ArkaStepperWide(steps: stepsOf(latest)),
                const SizedBox(height: 8),
              ],
              ArkaRows(children: [
                for (final j in page.jobs)
                  ArkaRow(
                    leading: CustomerStageTile(stage: j.stage, cancelled: j.cancelled),
                    title: '${jobNoText(j.jobNo)} · ${j.stageText}',
                    subtitle: jobLine(j),
                    trailing: const ArkaChevron(),
                    onTap: () => openJob(j),
                  ),
              ]),
            ]),
            const SizedBox(height: 16),
            card('Money', [
              if (!page.moneyShown)
                Text(moneyHidden, style: ArkaType.small)
              else
                ArkaKpiRow(columns: 3, children: [
                  ArkaKpi(label: 'Due now', number: money.dueNow > 0 ? rupees(money.dueNow) : '₹0', look: money.dueNow > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain),
                  ArkaKpi(label: 'Received', number: rupees(money.received), small: 'of ${rupees(money.planned)} from the customer'),
                  ArkaKpi(
                    label: money.bankPlanned > 0 ? 'From the bank' : 'Credit',
                    number: money.bankPlanned > 0 ? rupees(money.bankReceived) : rupees(money.credit),
                    small: money.bankPlanned > 0 ? 'of ${rupees(money.bankPlanned)}' : null,
                  ),
                ]),
            ]),
            const SizedBox(height: 16),
            card('Documents', trailing: Text(page.documentsShown ? '${docs.inHand} of ${docs.of} in' : '', style: ArkaType.small), [
              if (!page.documentsShown)
                Text(docsHidden, style: ArkaType.small)
              else
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in page.documents) ArkaTag('${d.label}: ${documentStatusWords(d.status).toLowerCase()}', status: docStatus(d), small: true),
                ]),
            ]),
            const SizedBox(height: 16),
            card('Service', trailing: Text(ticketsOpen == 0 ? 'Nothing open' : '$ticketsOpen open', style: ArkaType.small), [
              ArkaRows(children: [
                if (page.tickets.isEmpty) const ArkaRow(title: 'No service tickets', subtitle: 'Complaints, AMC visits and checks after the handover show here.'),
                for (final t in page.tickets) ArkaRow(title: t.title, subtitle: ticketLine(t), trailing: ticketTag(t)),
              ]),
            ]),
          ]),
        ]),
      ]);
    }

    // ----- phone

    return ArkaPage(
      navBar: const ArkaNavBar(back: 'Customers'),
      onRefresh: () => _refresh(context),
      children: [
        ArkaCard(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
          child: Column(children: [
            ArkaAvatar(page.name, diameter: 72, fontSize: 26),
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(page.name, style: ArkaType.profileName, textAlign: TextAlign.center)),
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(headLine, style: ArkaType.sub, textAlign: TextAlign.center)),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
              ArkaTag(payWayWords(page.payWay), status: page.payWay == 'bank_loan' ? ArkaStatus.out : ArkaStatus.mint, small: true),
              if (page.discom != null) ArkaTag(page.discom!, small: true),
              if (row.moneyDue > 0) ArkaTag('${rupees(row.moneyDue)} due', status: ArkaStatus.late, small: true),
            ]),
          ]),
        ),
        const ArkaGap(),
        ArkaQuickActions(children: [
          ArkaQuickAction(icon: ArkaIcons.call, label: 'Call', onTap: phone == null ? null : () => _call(context, phone)),
          ArkaQuickAction(icon: ArkaIcons.whatsapp, label: 'WhatsApp', onTap: phone == null ? null : () => _whatsApp(context, phone)),
          ArkaQuickAction(icon: ArkaIcons.directions, label: 'Maps', onTap: hasPlace ? () => _maps(context, page) : null),
          ArkaQuickAction(icon: ArkaIcons.leads, label: 'Lead', onTap: canOpenLead ? openLead : null),
        ]),
        const ArkaLabel('Jobs'),
        if (latest != null && !latest.cancelled)
          ArkaCard(child: ArkaStepper(steps: stepsOf(latest))),
        if (latest != null && !latest.cancelled) const ArkaGap(10),
        ArkaGroup(children: [
          if (page.jobs.isEmpty)
            ArkaCell(
              leading: CustomerStageTile(stage: row.stage),
              title: row.jobNo == null ? 'Won' : '${jobNoText(row.jobNo)} · ${stageWords(row.stage, name: row.stageName)}',
              subtitle: 'The job is not open to you.',
            ),
          for (final j in page.jobs)
            ArkaCell(
              leading: CustomerStageTile(stage: j.stage, cancelled: j.cancelled),
              title: '${jobNoText(j.jobNo)} · ${j.stageText}',
              subtitle: jobLine(j),
              chevron: true,
              onTap: () => openJob(j),
            ),
        ]),
        const ArkaLabel('Money'),
        if (!page.moneyShown)
          const ArkaCaption(moneyHidden)
        else
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final (label, value, red) in moneyRows)
              ArkaCell(title: label, value: value, strongValue: red, titleStyle: red ? ArkaType.title.copyWith(color: ArkaColors.late) : null, minHeight: 50),
          ]),
        ArkaLabel('Documents', trailing: page.documentsShown ? Text('${docs.inHand} of ${docs.of} in', style: ArkaType.small) : null),
        if (!page.documentsShown)
          const ArkaCaption(docsHidden)
        else
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final d in page.documents)
              ArkaCell(title: d.label, trailing: ArkaTag(documentStatusWords(d.status), status: docStatus(d), small: true), minHeight: 48),
          ]),
        ArkaLabel('Service', trailing: Text(ticketsOpen == 0 ? 'Nothing open' : '$ticketsOpen open', style: ArkaType.small)),
        ArkaGroup(inset: ArkaInset.none, children: [
          if (page.tickets.isEmpty) const ArkaCell(title: 'No service tickets', subtitle: 'Complaints, AMC visits and checks after the handover show here.'),
          for (final t in page.tickets) ArkaCell(title: t.title, subtitle: ticketLine(t), trailing: ticketTag(t)),
        ]),
        const ArkaLabel('Contact'),
        ArkaGroup(children: [
          if (contact.isEmpty) const ArkaCell(title: 'No contact details yet'),
          for (final c in contact) ArkaCell(leading: ArkaTile(icon: c.$1, color: ArkaTileColor.soft), title: c.$2, subtitle: c.$3, onTap: c.$4),
        ]),
        const ArkaLabel('Connection'),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final (label, value) in page.connection) ArkaCell(title: label, value: value, minHeight: 50),
        ]),
        const ArkaLabel('Referrals'),
        ArkaGroup(children: [
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.orange), title: referred == 0 ? 'No referrals yet' : 'Referrals', subtitle: referredLine),
          for (final r in page.referrals)
            ArkaCell(
              leading: ArkaAvatar(r.name),
              title: r.name,
              subtitle: [r.area, if (r.createdAt != null) 'came ${OfficeTime.date(r.createdAt!)}'].whereType<String>().join(' · '),
              trailing: ArkaTag(r.standing, status: r.won ? ArkaStatus.ok : ArkaStatus.wait, small: true),
              onTap: () => context.push('/leads/${r.leadId}'),
            ),
        ]),
      ],
    );
  }
}
