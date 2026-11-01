import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/grouped.dart';
import 'lead_widgets.dart';
import 'leads_repository.dart';

/// The lead page: filled in by step 3 of this module.
class LeadScreen extends ConsumerWidget {
  const LeadScreen({super.key, required this.leadId});

  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(leadPageProvider(leadId));
    return Scaffold(
      appBar: AppBar(title: const Text('Lead')),
      body: async.when(
        loading: () => const LoadingList(),
        error: (e, _) => ListView(children: [Note(icon: Icons.wifi_off_rounded, text: LeadsRepository.explain(e), gold: true)]),
        data: (page) => ListView(children: [
          if (page == null) const Note(icon: Icons.info_outline, text: 'This lead is not there, or it is not yours to see.', gold: true),
          if (page != null) const SectionLabel('Lead'),
          if (page != null) Group(children: [Cell(icon: Icons.person_outline, title: page.lead.name)]),
        ]),
      ),
    );
  }
}
