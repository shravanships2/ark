import 'package:flutter/material.dart';

import '../../core/ui/being_built.dart';

/// Needs attention: the follow-ups and calls that broke their time limit (docs/build-14.md). The leads
/// queue part of Build 14 builds this page; until then it says so.
class NeedsAttentionScreen extends StatelessWidget {
  const NeedsAttentionScreen({super.key});

  @override
  Widget build(BuildContext context) => const BeingBuiltScreen(
        title: 'Needs attention',
        line: 'First calls, follow-ups and call outcomes that are late, with whose they are and how late.',
        back: 'Leads',
      );
}
