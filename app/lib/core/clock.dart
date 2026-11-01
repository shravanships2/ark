import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app's clock. Screens read `ref.watch(clockProvider)()` instead of DateTime.now(), so a
/// screenshot test can pin the time (test/screenshots/fakes.dart overrides it) and a screen shows
/// the same picture every time.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
