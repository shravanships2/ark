import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// Shown by builds made before the Supabase project exists, so a test install explains itself.
class NotConnectedScreen extends StatelessWidget {
  const NotConnectedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(radius: 34, backgroundColor: ArkaColors.tint, child: Icon(Icons.wb_sunny, color: Colors.white, size: 34)),
            SizedBox(height: 16),
            Text('Arka', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text('This build is not connected to its database yet. It connects once the Supabase project is set up.',
                textAlign: TextAlign.center, style: TextStyle(color: ArkaColors.ink2)),
          ]),
        ),
      ),
    );
  }
}
