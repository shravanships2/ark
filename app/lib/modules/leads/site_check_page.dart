import 'package:flutter/material.dart';

import 'leads_models.dart';

/// Ask for a technical check: written in the next part of step 3.
class SiteCheckPage extends StatelessWidget {
  const SiteCheckPage({super.key, required this.page});

  final LeadPage page;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Technical check')));
}
