import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Env.isConfigured) {
    // anonKey is the name every 2.x version accepts; newer ones also call it publishableKey
    // ignore: deprecated_member_use
    await Supabase.initialize(url: Env.supabaseUrl, anonKey: Env.supabaseKey);
  }
  runApp(const ProviderScope(child: ArkaApp()));
}
