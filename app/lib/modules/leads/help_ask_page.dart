import 'package:flutter/material.dart';

import 'leads_models.dart';

/// Ask Anjali to help: written in the next part of step 3.
class HelpAskPage extends StatelessWidget {
  const HelpAskPage({super.key, required this.page, this.message});

  final LeadPage page;
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Ask for help')));
}
