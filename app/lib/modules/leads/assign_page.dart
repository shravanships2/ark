import 'package:flutter/material.dart';

import 'leads_models.dart';

/// Give to an executive: written in the next part of step 3.
class AssignPage extends StatelessWidget {
  const AssignPage({super.key, required this.page});

  final LeadPage page;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Give to an executive')));
}
