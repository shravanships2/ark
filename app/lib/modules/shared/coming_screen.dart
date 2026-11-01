import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// A tab whose module arrives in a later sprint.
class ComingScreen extends StatelessWidget {
  const ComingScreen({super.key, required this.title, required this.sprint});

  final String title;
  final String sprint;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('$title arrives in sprint $sprint.',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: ArkaColors.ink2)),
        ),
      ),
    );
  }
}
