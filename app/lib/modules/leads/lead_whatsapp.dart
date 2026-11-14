import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

/// A saved WhatsApp message (Settings, crm.whatsapp) and what it sends (lead_log's p_details.sent).
class LeadMessage {
  const LeadMessage(this.key, this.sent, this.label, this.line);

  /// The template's key in crm.whatsapp.
  final String key;

  /// What goes in p_details.sent: `brochure` `bill_ask` `documents_list` `quote` and the rest.
  final String sent;

  /// "Ask for the bill photo".
  final String label;

  /// The line under it.
  final String line;
}

/// The saved messages the lead page offers, by their key in Settings.
const Map<String, LeadMessage> leadMessages = {
  'intro': LeadMessage('intro', 'brochure', 'Send the brochure', 'The introduction message; attach the brochure in WhatsApp'),
  'bill_ask': LeadMessage('bill_ask', 'bill_ask', 'Ask for the bill photo', 'A photo of the latest electricity bill'),
  'documents_list': LeadMessage('documents_list', 'documents_list', 'Send the documents list', 'Aadhaar, PAN, the latest bill, the passbook and roof access'),
  'visit_confirm': LeadMessage('visit_confirm', 'visit_confirm', 'Confirm the visit time', 'Who comes and when'),
  'quote_follow_up': LeadMessage('quote_follow_up', 'quote', 'Follow up the quote', 'With the quote number and until when it holds'),
  'nurture': LeadMessage('nurture', 'nurture', 'Check in', 'A short check-in while the lead is in Nurture'),
  'referral_ask': LeadMessage('referral_ask', 'referral_ask', 'Ask for referrals', 'Neighbours or relatives who may want solar'),
};

/// A template with the lead's details filled in: {name}, {staff}, {company}, {visit}, {quote_no},
/// {valid_until}; a key with nothing to fill is left out.
String fillLeadMessage(String template, {required LeadPage page, required String? staff, required CrmSettings settings, required DateTime now}) {
  final visit = firstOr(page.visits, (v) => v.isOpen);
  final quote = page.latestQuote;
  return fillTemplate(template, {
    'name': page.lead.name,
    'staff': staff,
    'company': settings.companyName,
    'visit': visit == null ? null : OfficeTime.dayAndTime(visit.visitAt, now: now),
    'quote_no': quote?.quoteNo,
    'valid_until': quote?.validUntil == null ? null : OfficeTime.date(quote!.validUntil!, now: now),
  });
}

/// The messages that fit the lead now, the ones Settings has, in the order they are used.
List<LeadMessage> pageMessages(LeadPage page, CrmSettings settings) {
  final lead = page.lead;
  final stage = LeadRowStages.position(lead.stage);
  final keys = <String>[
    if (lead.status == 'won') 'referral_ask',
    if (lead.isNurture) 'nurture',
    if (page.visits.any((v) => v.isOpen)) 'visit_confirm',
    if (page.latestQuote != null && lead.status != 'won') 'quote_follow_up',
    if (lead.billPhotoPath == null && lead.status != 'won') 'bill_ask',
    // the documents list is for the booking (note 36): from the quote on, when booking is near
    if (stage >= 5 || lead.status == 'won') 'documents_list',
    if (lead.status != 'won') 'intro',
  ];
  return [
    for (final k in keys.toSet())
      if (settings.whatsapp.containsKey(k)) leadMessages[k]!,
  ];
}

/// The Do now messages after a connected call: the bill (when there is no bill photo), the documents list
/// once the quote is out (what to keep ready for the booking; before that only the bill is asked, note
/// 36) and the brochure (before the quote).
List<LeadMessage> doNowMessages(LeadPage page, CrmSettings settings) {
  final lead = page.lead;
  final stage = LeadRowStages.position(lead.stage);
  return [
    for (final k in [
      if (lead.billPhotoPath == null) 'bill_ask',
      if (stage >= 5) 'documents_list',
      if (stage <= 2) 'intro',
    ])
      if (settings.whatsapp.containsKey(k)) leadMessages[k]!,
  ];
}

/// Opens WhatsApp on the customer's chat with [messages] filled in (one message, or several one after the
/// other), then writes the `whatsapp` line with what was sent. On a device without WhatsApp the text shows
/// with Copy. Returns false when nothing could be logged because the open lead has no next action: then
/// the caller asks for one (the Log sheet).
Future<bool> sendOnWhatsApp(BuildContext context, LeadPage page, List<LeadMessage> messages) async {
  final lead = page.lead;
  final phone = lead.mainPhone;
  if (phone == null) {
    leadToast(context, 'This lead has no number yet.');
    return true;
  }
  final ref = ProviderScope.containerOf(context, listen: false);
  final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
  final now = ref.read(clockProvider)();
  final staff = ref.read(meProvider).valueOrNull?.name;
  final text = [
    for (final m in messages)
      if (settings.whatsapp[m.key] != null) fillLeadMessage(settings.whatsapp[m.key]!, page: page, staff: staff, settings: settings, now: now),
  ].join('\n\n');
  final repo = ref.read(leadsRepositoryProvider);
  final container = ref;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final opened = await openWhatsApp(phone, text: text.isEmpty ? null : text);
  if (!context.mounted) return true;
  if (!opened) {
    if (text.isNotEmpty) await showTextToCopy(context, title: 'WhatsApp ${lead.firstName}', text: text, phone: phone);
  }
  if (messages.isEmpty) return true;
  if (lead.isOpen && page.tasks.isEmpty) return false;
  try {
    await repo.log(lead.id, kind: 'whatsapp', details: {'sent': [for (final m in messages) m.sent]});
    container.invalidate(leadPageProvider(lead.id));
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
  }
  return true;
}

/// The WhatsApp button: the saved messages that fit, each with its words, and the chat on its own.
/// Returns the message picked (null for the chat alone), or nothing when the person backs out.
Future<({LeadMessage? message})?> pickWhatsApp(BuildContext context, LeadPage page) {
  final ref = ProviderScope.containerOf(context, listen: false);
  final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
  final now = ref.read(clockProvider)();
  final staff = ref.read(meProvider).valueOrNull?.name;
  final messages = pageMessages(page, settings);
  return showLeadSheet<({LeadMessage? message})>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'WhatsApp ${page.lead.firstName}', line: page.lead.mainPhone == null ? null : '${spacedPhone(page.lead.mainPhone!)} · from the saved messages'),
      const ArkaGap(14),
      ArkaGroup(children: [
        for (final m in messages)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
            title: m.label,
            subtitle: fillLeadMessage(settings.whatsapp[m.key]!, page: page, staff: staff, settings: settings, now: now),
            chevron: true,
            onTap: () => Navigator.pop(sheet, (message: m)),
          ),
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.soft),
          title: 'Open the chat',
          subtitle: 'Write your own message',
          chevron: true,
          onTap: () => Navigator.pop(sheet, (message: null)),
        ),
      ]),
      if (messages.isEmpty) const ArkaCaption('No saved messages yet: Shravan adds them in Sales settings.'),
      const ArkaCaption('Arka writes on the activity what was sent. Nothing goes until you tap Send in WhatsApp.'),
    ]),
  );
}
