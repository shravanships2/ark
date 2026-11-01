import 'package:flutter/material.dart';

import 'leads_models.dart';

/// The requirement form: written in the next part of step 3.
class RequirementPage extends StatelessWidget {
  const RequirementPage({super.key, required this.page, this.line, this.how = 'office'});

  final LeadPage page;
  final RequirementLine? line;
  final String how;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Requirement')));
}
