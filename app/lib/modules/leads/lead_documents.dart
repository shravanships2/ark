import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_page_parts.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'survey_page.dart' show LeadPhotoThumb, showLeadPhoto;

/// Where a document's photo goes: `<lead id>/documents/<kind>-<millis>.jpg` in lead-files.
String leadDocumentPath(String leadId, String kind) => '$leadId/documents/${photoName(kind)}';

/// The words of a document kind: "Aadhaar, front".
String documentWords(LeadDocument d) => LeadWords.documentKinds[d.kind] ?? (d.label ?? LeadWords.plain(d.kind));

/// Documents before booking (note 36), on Details: only the bill is asked before booking (it sits with
/// the connection above); Aadhaar, PAN and the passbook are added here only when the customer offers them
/// (lead_document_add), else they come at booking. They join the job when it is made; a lead that never
/// books has them erased after 12 months.
class LeadDocumentsCard extends ConsumerWidget {
  const LeadDocumentsCard({super.key, required this.v, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = v.lead;
    final docs = [for (final d in v.page.documents) if (d.jobId == null || lead.status == 'won') d];
    final canAdd = v.works && lead.status != 'won';
    final paths = [for (final d in docs) if ((d.filePath ?? '').isNotEmpty) d.filePath!];
    final links = paths.isEmpty ? const <String, String>{} : (ref.watch(leadFileLinksProvider(paths.join('\n'))).valueOrNull ?? const <String, String>{});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Documents', action: canAdd ? 'Add' : null, onAction: () => addLeadDocument(context, v.page)),
      ArkaGroup(margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: [
        if (docs.isEmpty)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.softGray),
            title: 'Only the bill before booking',
            subtitle: 'Aadhaar, PAN and the passbook when ${lead.firstName} offers them, else at booking',
            onTap: canAdd ? () => addLeadDocument(context, v.page) : null,
          ),
        for (final d in docs)
          ArkaCell(
            leading: (d.filePath ?? '').isEmpty ? const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.soft) : LeadPhotoThumb(url: links[d.filePath], size: 38),
            title: documentWords(d),
            subtitle: [
              if (d.receivedAt != null) 'Added ${OfficeTime.dayAndTime(d.receivedAt!, now: v.now)}',
              if (d.receivedBy != null) 'by ${v.name(d.receivedBy)}',
              if (d.jobId != null) 'with the job',
            ].join(' · '),
            chevron: true,
            onTap: () => showLeadDocument(context, v, d, url: links[d.filePath]),
          ),
      ]),
      ArkaCaption('Offered, not asked: they go with the job at booking. A lead that never books has them erased after 12 months.'),
    ]);
  }
}

/// Add a document the customer offered: which one, then its photo (a file on a PC).
Future<void> addLeadDocument(BuildContext context, LeadPage page) async {
  final kind = await showLeadSheet<String>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'A document ${page.lead.firstName} offered', line: 'Its photo goes on the lead, and with the job at booking'),
      const ArkaGap(14),
      ArkaGroup(children: [
        for (final k in LeadWords.offeredKinds)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.soft),
            title: LeadWords.documentKinds[k] ?? LeadWords.plain(k),
            trailing: const ArkaChevron(),
            onTap: () => Navigator.pop(sheet, k),
          ),
      ]),
      const ArkaCaption('Only when the customer offers it. Nobody is asked for these before booking.'),
    ]),
  );
  if (kind == null || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final jpeg = await pickPhoto(camera: canTakePhoto);
    if (jpeg == null) return;
    final stored = await uploadPhoto(bucket: 'lead-files', path: leadDocumentPath(page.lead.id, kind), jpeg: jpeg);
    await container.read(leadsRepositoryProvider).addLeadDocument(page.lead.id, kind, stored.path);
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, '${LeadWords.documentKinds[kind] ?? 'Document'} added.');
  } on FormatException {
    if (context.mounted) leadToast(context, 'That file is not a photo.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// One document: its photo, large, with Take it off for whoever works the lead (before it joins the job).
Future<void> showLeadDocument(BuildContext context, LeadView v, LeadDocument d, {String? url}) {
  final container = ProviderScope.containerOf(context, listen: false);
  return showLeadSheet<void>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: documentWords(d), line: v.lead.name),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ArkaRadius.panel),
          child: url == null
              ? Container(height: 160, color: ArkaColors.card, alignment: Alignment.center, child: Text('The photo could not load.', style: ArkaType.sub))
              : GestureDetector(onTap: () => showLeadPhoto(context, url), child: Image.network(url, fit: BoxFit.contain)),
        ),
      ),
      if (v.works && d.jobId == null)
        Center(
          child: ArkaButton('Take it off', kind: ArkaButtonKind.red, onPressed: () async {
            Navigator.pop(sheet);
            try {
              await container.read(leadsRepositoryProvider).removeLeadDocument(d.id);
              refreshAfterAction(container, v.lead.id);
            } catch (e) {
              if (context.mounted) leadToast(context, LeadsRepository.explain(e));
            }
          }),
        ),
    ]),
  );
}
