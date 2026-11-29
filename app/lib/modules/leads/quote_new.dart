import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';

/// New quote from the Quotes page (29 Nov 2026, request R68). A quote always sits in a customer's quote file,
/// so the first question is whose: an open lead, picked by name, phone or area, or a new customer, who is
/// added as a lead first (Add a lead, then the quote). The quote file opens on a new option.
Future<void> startNewQuote(BuildContext context, WidgetRef ref) async {
  var open = const <LeadRow>[];
  try {
    open = await ref.read(leadsRepositoryProvider).list('open');
  } catch (_) {
    // offline: only a new customer can be picked, and Add a lead says what is wrong
  }
  if (!context.mounted) return;
  final pick = await showLeadSheet<QuoteFor>(context, builder: (_) => _QuoteForSheet(leads: open));
  if (pick == null || !context.mounted) return;
  context.push(pick.lead == null ? '/leads/new?then=quote' : '/leads/${pick.lead!.id}/quotes?new=1');
}

/// The answer of the sheet: a lead, or none for a new customer.
class QuoteFor {
  const QuoteFor(this.lead);

  final LeadRow? lead;
}

/// The open leads a quote can be for, as the sheet lists them: [query] matches a part of the name, the phone
/// or the area; the newest first.
List<LeadRow> leadsForQuote(List<LeadRow> leads, String query) {
  final q = query.trim().toLowerCase();
  final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
  bool hit(LeadRow l) =>
      q.isEmpty ||
      l.name.toLowerCase().contains(q) ||
      (l.area ?? '').toLowerCase().contains(q) ||
      (digits.length >= 3 && (l.mainPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '').contains(digits));
  return [for (final l in leads) if (hit(l)) l];
}

class _QuoteForSheet extends StatefulWidget {
  const _QuoteForSheet({required this.leads});

  final List<LeadRow> leads;

  @override
  State<_QuoteForSheet> createState() => _QuoteForSheetState();
}

class _QuoteForSheetState extends State<_QuoteForSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = leadsForQuote(widget.leads, _query.text);
    return LeadSheetBody(children: [
      const LeadSheetTitle(title: 'Who is the quote for?', line: 'Pick the customer, or add a new one. The quote opens in their quote file.'),
      const ArkaGap(10),
      ArkaGroup(children: [
        ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.green),
          title: 'A new customer',
          subtitle: 'Add the lead first, then the quote',
          chevron: true,
          onTap: () => Navigator.of(context).pop(const QuoteFor(null)),
        ),
      ]),
      const ArkaGap(10),
      ArkaSearchField(controller: _query, hint: 'Name, phone or area', onChanged: (_) => setState(() {})),
      const ArkaGap(8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: shown.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Text(widget.leads.isEmpty ? 'No open lead to pick.' : 'No lead matches.', style: ArkaType.sub),
              )
            : ListView(shrinkWrap: true, children: [
                ArkaGroup(children: [
                  for (final l in shown.take(40))
                    ArkaCell(
                      dense: true,
                      title: l.name,
                      subtitle: [if ((l.area ?? '').trim().isNotEmpty) l.area!.trim(), if ((l.mainPhone ?? '').isNotEmpty) l.mainPhone!].join(' · '),
                      chevron: true,
                      onTap: () => Navigator.of(context).pop(QuoteFor(l)),
                    ),
                ]),
              ]),
      ),
    ]);
  }
}
