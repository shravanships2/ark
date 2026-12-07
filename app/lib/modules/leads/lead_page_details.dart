import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/data/photos.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_documents.dart';
import 'lead_icons.dart';
import 'lead_location_ui.dart';
import 'roof_design.dart';
import 'lead_page_parts.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_whatsapp.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'survey_page.dart';

/// A detail nobody has asked yet, in amber.
const String notAsked = 'Not asked yet';

EdgeInsets _margin(bool wide) => wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16);

/// A key and its value in a card (.kv), the value in amber while nobody has asked it.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key, this.good = false, this.icon, this.onTap});

  final String label;

  /// Null: not asked yet.
  final String? value;

  /// A tick before the value, in green (the name on the bill matches).
  final bool good;

  /// A small mark after the value that says a tap shows more (the bill photo).
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final missing = value == null || value!.trim().isEmpty;
    final style = ArkaType.valueStrong.copyWith(color: missing ? ArkaColors.cust : (good ? ArkaColors.ok : ArkaColors.ink));
    final row = Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        SizedBox(width: 104, child: Text(label, style: ArkaType.value)),
        const SizedBox(width: 12),
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (good && !missing) ...[const Icon(ArkaIcons.check, size: 14, color: ArkaColors.ok), const SizedBox(width: 5)],
            Flexible(child: Text(missing ? notAsked : value!, style: style, textAlign: TextAlign.right)),
            if (icon != null) ...[const SizedBox(width: 6), Icon(icon, size: 16, color: ArkaColors.tint)],
          ]),
        ),
      ]),
    );
    return Material(color: ArkaColors.card, child: onTap == null ? row : InkWell(onTap: onTap, child: row));
  }
}

/// A soft coloured row at the foot of a card: eligibility, the worry.
class DetailFlag extends StatelessWidget {
  const DetailFlag({super.key, required this.icon, required this.tile, required this.background, required this.title, this.line, this.lineColor, this.trailing, this.onTap});

  final IconData icon;
  final ArkaTileColor tile;
  final Color background;
  final String title;
  final String? line;
  final Color? lineColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArkaTile(icon: icon, color: tile),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ArkaType.titleBold.copyWith(fontSize: 15)),
            if (line != null) Text(line!, style: leadSub.copyWith(color: lineColor ?? ArkaColors.onGoldSoft)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ]),
    );
    return Material(color: background, child: onTap == null ? row : InkWell(onTap: onTap, child: row));
  }
}

/// The eligibility row: Eligible (green), Eligible after corrections (amber), Not eligible (red), not
/// checked yet (gray).
DetailFlag eligibilityFlag(LeadView v) {
  final e = eligibilityOf(v.lead, survey: v.page.survey, planned: plannedKw(v.page));
  final inventory = firstOr(v.staff.active, (p) => p.isInventory)?.name;
  final line = eligibilityLine(e, discom: v.lead.discom, inventoryName: inventory);
  return switch (e.state) {
    EligibilityState.eligible => DetailFlag(icon: ArkaIcons.check, tile: ArkaTileColor.green, background: ArkaColors.okBg, title: e.title, line: line, lineColor: ArkaColors.ok),
    EligibilityState.afterCorrections => DetailFlag(icon: ArkaIcons.discom, tile: ArkaTileColor.yellow, background: ArkaColors.custBg, title: e.title, line: line),
    EligibilityState.notEligible => DetailFlag(icon: ArkaIcons.warning, tile: ArkaTileColor.red, background: ArkaColors.lateBg, title: e.title, line: line, lineColor: ArkaColors.onLateBg),
    EligibilityState.notKnown => DetailFlag(icon: ArkaIcons.discom, tile: ArkaTileColor.gray, background: ArkaColors.waitBg, title: e.title, line: line, lineColor: ArkaColors.wait),
  };
}

/// "3 kW, single phase".
String? sanctionedWords(LeadRow lead) {
  if (lead.sanctionedKw == null && lead.phase == null) return null;
  return [if (lead.sanctionedKw != null) '${plainNumber(lead.sanctionedKw)} kW', if (lead.phase != null) '${LeadWords.of(LeadWords.phases, lead.phase).toLowerCase()} phase'].join(', ');
}

/// "₹3,800 · about 450 units".
String? billWords(LeadRow lead) {
  if (lead.monthlyBill == null && lead.monthlyUnits == null) return null;
  return [if (lead.monthlyBill != null) rupees(lead.monthlyBill), if (lead.monthlyUnits != null) 'about ${lead.monthlyUnits} units'].join(' · ');
}

/// The Details tab: a card per topic (contact, address, the electricity connection with eligibility,
/// payment, the decision, the roof and site, where the lead came from), each with its own Edit; a detail
/// nobody has asked yet in amber.
class DetailsTab extends ConsumerWidget {
  const DetailsTab({super.key, required this.v, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = v.lead;
    final page = v.page;
    final edit = v.works;
    final survey = page.survey;
    final size = sizeLine(lead, survey);
    final first = lead.firstName;

    ArkaLabel label(String text, List<_Field> fields, {Widget? trailing}) => ArkaLabel(
          text,
          action: edit && fields.isNotEmpty ? 'Edit' : null,
          onAction: () => _openEdit(context, page, text, fields),
          trailing: trailing,
        );

    final secondPhone = lead.secondContactPhone;
    final km = kmFromOffice(lead, v.settings);
    final talked = [for (final l in page.timeline) if (l.kind == 'call' && l.result == 'talked') l]..sort((a, b) => a.at.compareTo(b.at));
    final firstCallMinutes = talked.isEmpty || lead.createdAt == null ? null : talked.first.at.difference(lead.createdAt!).inMinutes;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!wide)
        Padding(
          // the page already leaves 12 under the tabs
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Text('Each card has its own Edit. A detail nobody has asked yet shows in amber, and the next call asks for it.', style: leadCaption),
        ),
      // request R95: the roof design made in SuryaX, first on the tab; a tap opens its PDF, SuryaX opens the plan.
      // It takes no room when the lead has no plan and this person has no SuryaX.
      RoofDesignSection(leadId: lead.id, customer: lead.name, nameOf: (id) => v.staff.nameOf(id, nobody: ''), now: v.now, margin: _margin(wide)),
      label('Contact', _contactFields(lead)),
      ArkaGroup(margin: _margin(wide), children: [
        if (lead.phones.isEmpty)
          const ArkaCell(leading: ArkaTile(icon: ArkaIcons.call), title: 'No number yet', subtitle: notAsked, subtitleStyle: null, dense: true),
        for (var i = 0; i < lead.phones.length; i++)
          ArkaCell(
            dense: true,
            leading: const ArkaTile(icon: ArkaIcons.call),
            title: spacedPhone(lead.phones[i]),
            subtitle: i == 0 ? '$first · main number' : 'Another number',
            trailing: ArkaRoundButton(icon: ArkaIcons.call, label: 'Call $first', kind: i == 0 ? ArkaRoundKind.filled : ArkaRoundKind.soft, onPressed: () => callLead(context, page, phone: lead.phones[i])),
          ),
        if ((lead.secondContactName ?? '').isNotEmpty || (secondPhone ?? '').isNotEmpty)
          ArkaCell(
            dense: true,
            leading: const ArkaTile(icon: LeadIcons.contacts),
            title: lead.secondContactName ?? 'Second contact',
            subtitle: [if (secondPhone != null) spacedPhone(secondPhone), _decidesToo(lead) ? 'decides with $first' : 'second contact'].join(' · '),
            trailing: secondPhone == null ? null : ArkaRoundButton(icon: ArkaIcons.call, kind: ArkaRoundKind.soft, label: 'Call the second contact', onPressed: () => callLead(context, page, phone: secondPhone)),
          ),
        // when the customer likes to be called (lead_update best_time)
        ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: LeadIcons.bestTime),
          title: (lead.bestTime ?? '').trim().isEmpty ? notAsked : lead.bestTime!.trim(),
          titleStyle: (lead.bestTime ?? '').trim().isEmpty ? ArkaType.titleSmall.copyWith(color: ArkaColors.cust) : null,
          subtitle: 'Best time to call',
        ),
      ]),
      label('Address', _addressFields(lead)),
      ArkaGroup(margin: _margin(wide), children: [
        ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: ArkaIcons.place),
          title: (lead.address ?? '').isNotEmpty ? lead.address! : (lead.area ?? 'No address yet'),
          titleStyle: (lead.address ?? '').isEmpty && (lead.area ?? '').isEmpty ? ArkaType.titleSmall.copyWith(color: ArkaColors.cust) : null,
          subtitle: [
            if ((lead.address ?? '').isNotEmpty && (lead.area ?? '').isNotEmpty && !lead.address!.contains(lead.area!)) lead.area!,
            if (km != null) '${km.round()} km from the office',
          ].join(' · '),
          trailing: (lead.address ?? lead.area) == null && lead.lat == null
              ? null
              : ArkaButton('Directions', kind: ArkaButtonKind.plain, onPressed: () async {
                  final ok = await openMaps(lat: lead.lat, lng: lead.lng, query: [lead.address, lead.area, 'Agra'].whereType<String>().join(', '));
                  if (!ok && context.mounted) leadToast(context, 'Maps did not open on this device.');
                }),
        ),
        // Build 16 (F3): the Location line, pasted or shared from what the customer sent
        LocationCell(lead: lead, canWork: v.works && !v.viewOnly, setByName: lead.pinSetBy == null ? null : v.staff.nameOf(lead.pinSetBy)),
        // something near the house that helps find it (lead_update landmark)
        ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: LeadIcons.landmark),
          title: (lead.landmark ?? '').trim().isEmpty ? 'No landmark yet' : lead.landmark!.trim(),
          titleStyle: (lead.landmark ?? '').trim().isEmpty ? ArkaType.titleSmall.copyWith(color: ArkaColors.cust) : null,
          subtitle: 'Landmark, to find the house',
        ),
      ]),
      ConnectionGroup(v: v, wide: wide),
      if (size != null) ArkaCaption(size),
      LeadDocumentsCard(v: v, wide: wide),
      label('Payment', _paymentFields(lead)),
      _PaymentCard(v: v, wide: wide),
      label('Decision', _decisionFields(lead)),
      ArkaGroup(margin: _margin(wide), inset: ArkaInset.none, children: [
        DetailRow('Who decides', lead.decider),
        DetailRow('By when', lead.decidesBy == null ? null : OfficeTime.shortDay(OfficeTime.at(lead.decidesBy!, 12, 0))),
        _worryFlag(context),
      ]),
      ArkaLabel(
        'Roof and site',
        trailing: survey == null ? null : Text('From the survey, ${OfficeTime.shortDay(survey.doneAt)}', style: ArkaType.caption.copyWith(fontWeight: FontWeight.w500)),
        action: edit && survey == null ? 'Edit' : null,
        onAction: () => _openEdit(context, page, 'Roof and site', _roofFields(lead)),
      ),
      ArkaGroup(margin: _margin(wide), inset: ArkaInset.none, children: [
        DetailRow('Roof', lead.roofType == null ? null : [LeadWords.of(LeadWords.roofs, lead.roofType), if ((survey?.floors ?? lead.floors) != null) '${survey?.floors ?? lead.floors} floors'].join(', ')),
        DetailRow('Shade-free', (survey?.shadowFreeSqft ?? lead.shadowFreeSqft) == null ? null : 'About ${plainNumber(survey?.shadowFreeSqft ?? lead.shadowFreeSqft)} sq ft'),
        DetailRow('Fits', survey?.recommendedKw == null ? (lead.suggestedKw == null ? null : 'About ${plainNumber(lead.suggestedKw)} kW') : [('${plainNumber(survey!.recommendedKw)} kW'), if (survey.panelCount != null) '${survey.panelCount} panels'].join(' · ')),
        if ((survey?.photoCount ?? 0) > 0)
          ArkaCell(
            minHeight: 50,
            leading: const ArkaTile(icon: ArkaIcons.camera),
            title: '${survey!.photoCount} survey photos',
            titleStyle: ArkaType.titleSmall,
            chevron: survey.photoPaths.isNotEmpty,
            onTap: survey.photoPaths.isEmpty ? null : () => showSurveyPhotos(context, survey, name: lead.name),
          ),
      ]),
      ArkaLabel('Where $first came from'),
      ArkaGroup(margin: _margin(wide), children: [
        ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: LeadIcons.source),
          title: [LeadWords.of(LeadWords.sources, lead.source), if ((lead.campaign ?? '').isNotEmpty) lead.campaign!].join(', '),
          subtitle: [
            if (lead.createdAt != null) OfficeTime.dayAndTime(lead.createdAt!, now: v.now),
            if (firstCallMinutes != null && firstCallMinutes >= 0 && firstCallMinutes < 600) 'first call ${firstCallMinutes < 1 ? 1 : firstCallMinutes} min later',
            if (lead.enquiries > 0) '${lead.enquiries} ${lead.enquiries == 1 ? 'enquiry' : 'enquiries'}',
            if ((lead.referrerName ?? '').isNotEmpty) 'referred by ${lead.referrerName}',
          ].join(' · '),
        ),
      ]),
    ]);
  }

  Widget _worryFlag(BuildContext context) {
    final lead = v.lead;
    final worry = (lead.worry ?? '').trim();
    final first = lead.firstName;
    if (worry.isEmpty) {
      return DetailFlag(icon: ArkaIcons.warning, tile: ArkaTileColor.yellow, background: ArkaColors.custBg, title: "$first's main worry", line: '$notAsked · the next call asks');
    }
    final answered = worryAnswered(v.page);
    final title = "$first's worry: ${lowerPhrase(worry, names: [lead.name, lead.secondContactName ?? ''])}";
    if (answered) {
      return DetailFlag(icon: ArkaIcons.check, tile: ArkaTileColor.green, background: ArkaColors.okBg, title: title, line: 'Answered', lineColor: ArkaColors.ok);
    }
    return DetailFlag(
      icon: ArkaIcons.warning,
      tile: ArkaTileColor.yellow,
      background: ArkaColors.custBg,
      title: title,
      line: 'Not answered yet · the next call asks',
      onTap: v.works ? () => confirmWorryAnswered(context, v.page) : null,
    );
  }
}

/// The second contact decides too: the decider names them ("Ritu and Rajesh").
bool _decidesToo(LeadRow lead) {
  final second = (lead.secondContactName ?? '').trim().split(RegExp(r'[\s,]+')).first.toLowerCase();
  final decider = (lead.decider ?? '').toLowerCase();
  return second.length > 1 && RegExp('\\b${RegExp.escape(second)}\\b').hasMatch(decider);
}

/// How they pay: the three choices (a tap saves it) and what the plan means.
class _PaymentCard extends ConsumerWidget {
  const _PaymentCard({required this.v, required this.wide});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = v.lead;
    final plan = v.settings.cashPlan;
    final words = switch (lead.payWay) {
      'own_funds' => plan.length >= 3
          ? '${plan[0]}% at booking, ${plan[1]}% before dispatch and ${plan[2]}% after installation, as set in Settings.'
          : 'The payment plan in Settings.',
      'bank_loan' => [
          if ((lead.loanBank ?? '').isNotEmpty) '${lead.loanBank}.',
          'The bank pays its part after installation; the margin money is due before dispatch.',
        ].join(' '),
      'not_decided' => 'Ask before the quote: it changes the plan and the documents.',
      _ => 'Not asked yet. The next call asks.',
    };
    return ArkaCard(
      margin: _margin(wide),
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ArkaSegmented<String>(
          items: const [ArkaSegment('own_funds', 'Own funds'), ArkaSegment('bank_loan', 'Bank loan'), ArkaSegment('not_decided', 'Not decided')],
          selected: lead.payWay,
          onSelect: (p) async {
            if (!v.works || p == lead.payWay) return;
            final container = ProviderScope.containerOf(context, listen: false);
            try {
              await container.read(leadsRepositoryProvider).update(lead.id, {'pay_way': p});
              refreshAfterAction(container, lead.id);
            } catch (e) {
              if (context.mounted) leadToast(context, LeadsRepository.explain(e));
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(words, style: lead.payWay == 'not_asked' ? ArkaType.sub.copyWith(color: ArkaColors.cust) : ArkaType.sub),
        ),
      ]),
    );
  }
}

/// The Electricity connection on the phone: the bill's facts, the bill photo (or a row that asks for it)
/// and the eligibility note, with its own Edit. On the Details tab and in End the meeting (solution,
/// section 6: the bill photo and the connection facts sit on the meeting's screen).
class ConnectionGroup extends StatelessWidget {
  const ConnectionGroup({super.key, required this.v, this.wide = false, this.title = 'Electricity connection'});

  final LeadView v;
  final bool wide;
  final String title;

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final fields = _connectionFields(lead);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel(title, action: v.works ? 'Edit' : null, onAction: () => _openEdit(context, v.page, 'Electricity connection', fields)),
      ArkaGroup(margin: _margin(wide), inset: ArkaInset.none, children: [
        DetailRow('DISCOM', lead.discom),
        DetailRow('Consumer no.', lead.consumerNo),
        DetailRow('Name on bill', lead.nameOnBill, good: lead.namesMatch == true),
        DetailRow('Sanctioned', sanctionedWords(lead)),
        // with the bill photo in, the bill's row shows it; without, a row asks for it
        DetailRow('Monthly bill', billWords(lead), icon: lead.billPhotoPath == null ? null : ArkaIcons.camera, onTap: lead.billPhotoPath == null ? null : () => showBillPhoto(context, v)),
        if (lead.billPhotoPath == null) _BillPhotoRow(v: v),
        eligibilityFlag(v),
      ]),
    ]);
  }
}

/// No bill photo yet: ask for it on WhatsApp, or add it from the camera (a file on a PC). Once it is in,
/// the Monthly bill row shows it.
class _BillPhotoRow extends ConsumerWidget {
  const _BillPhotoRow({required this.v});

  final LeadView v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = v.lead;
    final ask = v.settings.whatsapp.containsKey('bill_ask') && lead.mainPhone != null;
    return ArkaCell(
      minHeight: 50,
      leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.softGold),
      title: 'No bill photo yet',
      titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.cust),
      trailing: !v.works
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (ask) ArkaButton('Ask on WhatsApp', kind: ArkaButtonKind.tint, small: true, onPressed: () => sendOnWhatsApp(context, v.page, [leadMessages['bill_ask']!])),
              if (ask) const SizedBox(width: 6),
              ArkaButton(canTakePhoto ? 'Take it' : 'Add', kind: ArkaButtonKind.gray, small: true, onPressed: () => addBillPhoto(context, v.page)),
            ]),
    );
  }
}

/// Takes (or picks) the bill photo, uploads it to lead-files and puts it on the lead (lead_set_bill).
Future<void> addBillPhoto(BuildContext context, LeadPage page) async {
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final jpeg = await pickPhoto(camera: canTakePhoto);
    if (jpeg == null) return;
    final stored = await uploadPhoto(bucket: 'lead-files', path: '${page.lead.id}/${photoName('bill')}', jpeg: jpeg);
    await container.read(leadsRepositoryProvider).setBill(page.lead.id, stored.path);
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'Bill photo added.');
  } on FormatException {
    if (context.mounted) leadToast(context, 'That file is not a photo.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// The bill photo, with Replace and Take it off.
Future<void> showBillPhoto(BuildContext context, LeadView v) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = container.read(leadsRepositoryProvider);
  final path = v.lead.billPhotoPath;
  if (path == null) return;
  String? url;
  try {
    url = await repo.photoLink(path);
  } catch (_) {
    url = null;
  }
  if (!context.mounted) return;
  await showLeadSheet<void>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'Bill photo', line: v.lead.name),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ArkaRadius.panel),
          child: url == null
              ? Container(height: 160, color: ArkaColors.card, alignment: Alignment.center, child: Text('The photo could not load.', style: ArkaType.sub))
              : Image.network(url, fit: BoxFit.contain),
        ),
      ),
      if (v.works) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton('Replace it', kind: ArkaButtonKind.tint, block: true, onPressed: () {
            Navigator.pop(sheet);
            addBillPhoto(context, v.page);
          }),
        ),
        Center(
          child: ArkaButton('Take it off', kind: ArkaButtonKind.red, onPressed: () async {
            Navigator.pop(sheet);
            try {
              await repo.setBill(v.lead.id, null);
              refreshAfterAction(container, v.lead.id);
            } catch (e) {
              if (context.mounted) leadToast(context, LeadsRepository.explain(e));
            }
          }),
        ),
      ],
    ]),
  );
}

// ====================================================================== the Edit sheet of a card

enum _Kind { text, number, phone, choice, yesno, date }

/// One field of a card's Edit sheet: a lead column, its words and how it is typed.
class _Field {
  const _Field(this.key, this.label, this.kind, {this.value, this.options = const {}, this.hint, this.unit});

  final String key;
  final String label;
  final _Kind kind;

  /// The value now (a String, a number, a bool, a plain day).
  final Object? value;
  final Map<Object, String> options;
  final String? hint;
  final String? unit;
}

List<_Field> _contactFields(LeadRow l) => [
      _Field('phone_0', 'Main number', _Kind.phone, value: l.phones.isEmpty ? null : l.phones.first, hint: '98370 10015'),
      _Field('phone_1', 'Another number', _Kind.phone, value: l.phones.length > 1 ? l.phones[1] : null, hint: 'Optional'),
      _Field('second_contact_name', 'Second contact', _Kind.text, value: l.secondContactName, hint: 'Rajesh Agrawal, her husband'),
      _Field('second_contact_phone', 'Their number', _Kind.phone, value: l.secondContactPhone, hint: 'Optional'),
      _Field('best_time', 'Best time to call', _Kind.text, value: l.bestTime, hint: 'After 6 pm, or Sunday morning'),
    ];

List<_Field> _addressFields(LeadRow l) => [
      _Field('address', 'Address', _Kind.text, value: l.address, hint: 'House, street, colony, city, PIN'),
      _Field('area', 'Area', _Kind.text, value: l.area, hint: 'Sikandra'),
      _Field('landmark', 'Landmark', _Kind.text, value: l.landmark, hint: 'Near the water tank'),
    ];

List<_Field> _connectionFields(LeadRow l) => [
      _Field('discom', 'DISCOM', _Kind.choice, value: l.discom, options: {for (final d in LeadWords.discoms) d: d}),
      _Field('consumer_no', 'Consumer no.', _Kind.text, value: l.consumerNo, hint: 'From the bill'),
      _Field('name_on_bill', 'Name on bill', _Kind.text, value: l.nameOnBill),
      _Field('names_match', 'Same name on Aadhaar, the bill and the bank', _Kind.yesno, value: l.namesMatch),
      _Field('sanctioned_kw', 'Sanctioned load', _Kind.number, value: l.sanctionedKw, unit: 'kW'),
      _Field('phase', 'Phase', _Kind.choice, value: l.phase, options: LeadWords.phases),
      _Field('monthly_bill', 'Monthly bill', _Kind.number, value: l.monthlyBill, unit: '₹'),
      _Field('monthly_units', 'Monthly units', _Kind.number, value: l.monthlyUnits, unit: 'units'),
    ];

List<_Field> _paymentFields(LeadRow l) => [
      _Field('pay_way', 'How they pay', _Kind.choice, value: l.payWay == 'not_asked' ? null : l.payWay, options: const {'own_funds': 'Own funds', 'bank_loan': 'Bank loan', 'not_decided': 'Not decided'}),
      _Field('loan_bank', 'Bank, for a loan', _Kind.text, value: l.loanBank, hint: 'SBI'),
    ];

List<_Field> _decisionFields(LeadRow l) => [
      _Field('decider', 'Who decides', _Kind.text, value: l.decider, hint: 'Ritu and Rajesh'),
      _Field('decides_by', 'By when', _Kind.date, value: l.decidesBy),
      _Field('worry', 'Main worry', _Kind.text, value: l.worry, hint: 'How long the load enhancement takes'),
      _Field('wanted_by', 'Wants it working by', _Kind.date, value: l.wantedBy),
    ];

List<_Field> _roofFields(LeadRow l) => [
      _Field('own_house', 'Own house', _Kind.yesno, value: l.ownHouse),
      _Field('roof_type', 'Roof', _Kind.choice, value: l.roofType, options: LeadWords.roofs),
      _Field('floors', 'Floors', _Kind.number, value: l.floors),
      _Field('shadow_free_sqft', 'Shade-free area', _Kind.number, value: l.shadowFreeSqft, unit: 'sq ft'),
    ];

/// The Edit sheet of one card: only that card's fields, saved with lead_update.
Future<void> _openEdit(BuildContext context, LeadPage page, String title, List<_Field> fields) =>
    showLeadSheet<void>(context, builder: (_) => _EditSheet(page: page, title: title, fields: fields));

class _EditSheet extends ConsumerStatefulWidget {
  const _EditSheet({required this.page, required this.title, required this.fields});

  final LeadPage page;
  final String title;
  final List<_Field> fields;

  @override
  ConsumerState<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends ConsumerState<_EditSheet> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, Object?> _picked = {};
  double? _lat;
  double? _lng;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      switch (f.kind) {
        case _Kind.text:
        case _Kind.phone:
          _text[f.key] = TextEditingController(text: f.kind == _Kind.phone && f.value is String ? spacedPhone(f.value as String) : (f.value as String? ?? ''));
        case _Kind.number:
          _text[f.key] = TextEditingController(text: f.value is num ? plainNumber(f.value as num) : '');
        case _Kind.choice:
        case _Kind.yesno:
        case _Kind.date:
          _picked[f.key] = f.value;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _changes() {
    final out = <String, dynamic>{};
    final phones = <String>[];
    var phonesTouched = false;
    for (final f in widget.fields) {
      Object? now;
      switch (f.kind) {
        case _Kind.text:
          final t = _text[f.key]!.text.trim();
          now = t.isEmpty ? null : t;
        case _Kind.phone:
          final t = _text[f.key]!.text.trim();
          now = t.isEmpty ? null : (cleanPhone(t) ?? '!');
        case _Kind.number:
          final t = _text[f.key]!.text.replaceAll(',', '').replaceAll('₹', '').trim();
          now = t.isEmpty ? null : (num.tryParse(t) ?? '!');
        case _Kind.choice:
        case _Kind.yesno:
          now = _picked[f.key];
        case _Kind.date:
          final d = _picked[f.key];
          now = d is DateTime ? OfficeTime.dayKey(d) : null;
      }
      if (now == '!') throw FormatException(f.label);
      if (f.key.startsWith('phone_')) {
        if (now is String) phones.add(now);
        if (now != f.value) phonesTouched = true;
        continue;
      }
      final before = f.value is DateTime ? OfficeTime.dayKey(f.value as DateTime) : f.value;
      if (now != before && !(now is num && before is num && now == before)) out[f.key] = now;
    }
    if (phonesTouched) out['phones'] = phones;
    if (_lat != null && _lng != null) {
      out['lat'] = _lat;
      out['lng'] = _lng;
    }
    return out;
  }

  Future<void> _save() async {
    if (_busy) return;
    final Map<String, dynamic> details;
    try {
      details = _changes();
    } on FormatException catch (e) {
      setState(() => _error = 'Check ${e.message.toLowerCase()}: it is not a number Arka can read.');
      return;
    }
    if (details.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.update(widget.page.lead.id, details);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop();
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pin() async {
    try {
      final p = await currentPosition();
      if (mounted) {
        setState(() {
          _lat = p.latitude;
          _lng = p.longitude;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'The location is off or not allowed. Turn it on and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    return LeadSheetBody(children: [
      LeadSheetTitle(title: widget.title, line: widget.page.lead.name),
      const ArkaGap(14),
      ArkaForm(children: [
        for (final f in widget.fields)
          switch (f.kind) {
            _Kind.text || _Kind.phone || _Kind.number => ArkaField(
                label: f.unit == null ? f.label : '${f.label}, in ${f.unit}',
                child: ArkaFieldText(
                  controller: _text[f.key],
                  hint: f.hint,
                  keyboardType: f.kind == _Kind.text ? TextInputType.text : (f.kind == _Kind.phone ? TextInputType.phone : const TextInputType.numberWithOptions(decimal: true)),
                ),
              ),
            _Kind.choice || _Kind.yesno => ArkaField(
                label: f.label,
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in (f.kind == _Kind.yesno ? const <Object, String>{true: 'Yes', false: 'No'} : f.options).entries)
                      pickChip(e.value, on: _picked[f.key] == e.key, onTap: () => setState(() => _picked[f.key] = _picked[f.key] == e.key ? null : e.key)),
                  ]),
                ),
              ),
            _Kind.date => ArkaField(
                label: f.label,
                value: _picked[f.key] is DateTime ? OfficeTime.date(_picked[f.key] as DateTime, now: now) : null,
                placeholder: 'Pick a day',
                trailing: const ArkaChevron(),
                onTap: () async {
                  final d = await pickDate(context, now: now, initial: _picked[f.key] as DateTime?);
                  if (d != null && mounted) setState(() => _picked[f.key] = d);
                },
              ),
          },
      ]),
      if (widget.fields.any((f) => f.key == 'address'))
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ArkaButton(_lat == null ? 'Set the pin to where I am now' : 'Pin set here', icon: ArkaIcons.place, kind: ArkaButtonKind.white, block: true, onPressed: _pin),
        ),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save', block: true, onPressed: _busy ? null : _save),
      ),
    ]);
  }
}

/// The Electricity connection card on Windows: the bill's facts in two columns and the eligibility note.
class WinConnectionCard extends StatelessWidget {
  const WinConnectionCard(this.v, {super.key});

  final LeadView v;

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final e = eligibilityOf(lead, survey: v.page.survey, planned: plannedKw(v.page));
    final inventory = firstOr(v.staff.active, (p) => p.isInventory)?.name;
    final line = eligibilityShort(e, discom: lead.discom, inventoryName: inventory);
    final rows = <(String, String?, bool)>[
      ('DISCOM', lead.discom, false),
      ('Consumer no.', lead.consumerNo, false),
      ('Name on bill', lead.nameOnBill == null ? null : '${lead.nameOnBill}${lead.namesMatch == true ? ', matches' : (lead.namesMatch == false ? ', does not match' : '')}', lead.namesMatch == true),
      ('Sanctioned', sanctionedWords(lead), false),
      ('Monthly bill', billWords(lead), false),
    ];
    final kind = switch (e.state) {
      EligibilityState.eligible => ArkaNoteKind.mint,
      EligibilityState.afterCorrections => ArkaNoteKind.gold,
      EligibilityState.notEligible => ArkaNoteKind.red,
      EligibilityState.notKnown => ArkaNoteKind.plain,
    };
    return ArkaWinCard(
      title: 'Electricity connection',
      trailing: v.works
          ? ArkaTap(
              onTap: () => _openEdit(context, v.page, 'Electricity connection', _connectionFields(lead)),
              child: Text('Edit', style: ArkaType.labelAction),
            )
          : null,
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 122, child: Text(r.$1, style: ArkaType.small)),
              Expanded(
                child: Text(
                  r.$2 ?? notAsked,
                  style: ArkaType.small.copyWith(fontWeight: FontWeight.w600, color: r.$2 == null ? ArkaColors.cust : (r.$3 ? ArkaColors.ok : ArkaColors.ink)),
                ),
              ),
            ]),
          ),
        ArkaNote(icon: ArkaIcons.discom, kind: kind, strong: '${e.title}:', text: line, margin: const EdgeInsets.only(top: 6)),
      ],
    );
  }
}
