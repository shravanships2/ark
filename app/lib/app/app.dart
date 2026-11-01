import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/theme.dart';
import 'router.dart';

class ArkaApp extends ConsumerWidget {
  const ArkaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Arka',
      debugShowCheckedModeBanner: false,
      theme: buildArkaTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
