import 'package:flutter/material.dart';

/// Add a lead: filled in by the next step of this module.
class AddLeadScreen extends StatelessWidget {
  const AddLeadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text('Add a lead')), body: const SizedBox.shrink());
  }
}
