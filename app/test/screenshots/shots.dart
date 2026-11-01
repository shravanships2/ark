// Screenshots of the app's screens, rendered by `flutter test` on the build machine with the real fonts.
// Every test file here starts with @Tags(['screenshots']) so the ordinary test run skips it.
// `flutter test test/screenshots --update-goldens` writes test/screenshots/goldens/<name>.png; the Check
// workflow pushes that folder to the branch shots/<branch>, and tool/ci_check.sh brings it back, so a
// screen can be compared with its board in design/boards without a device.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone: 390 by 844 logical pixels at 2x, like the design boards (390 wide).
const phone = Size(390, 844);

/// Windows: 1366 by 900 at 1x, like the Windows boards (1366 wide).
const windows = Size(1366, 900);

bool _fontsLoaded = false;

/// Inter from the app's assets and the Material icons from the Flutter SDK, once per test run.
Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final inter = FontLoader('Inter');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$f.ttf'));
  }
  await inter.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final file = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (file.existsSync()) {
      final icons = FontLoader('MaterialIcons');
      icons.addFont(Future.value(ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer)));
      await icons.load();
    }
  }
}

/// Renders [screen] inside the app's theme at [size] and saves it as goldens/[name].png.
/// [height] makes a taller canvas for long scrolling screens, so the whole page is in the picture.
/// Providers that would reach the database are replaced through [overrides].
Future<void> shoot(
  WidgetTester tester,
  String name,
  Widget screen, {
  Size size = phone,
  double? height,
  List<Override> overrides = const [],
  ThemeData? theme,
  Duration settle = const Duration(milliseconds: 600),
}) async {
  await loadFonts();
  final logical = Size(size.width, height ?? size.height);
  final ratio = size == phone ? 2.0 : 1.0;
  tester.view.physicalSize = logical * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme,
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: logical, devicePixelRatio: ratio),
          child: screen,
        ),
      ),
    ),
  );
  // pump a few frames rather than pumpAndSettle: some screens keep a timer running
  await tester.pump();
  await tester.pump(settle);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}
