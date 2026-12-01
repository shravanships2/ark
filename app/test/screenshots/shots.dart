// Screenshots of the app's screens, rendered by `flutter test` on the build machine with the real fonts.
// Every test file here starts with @Tags(['screenshots']) so the ordinary test run skips it.
// `flutter test test/screenshots --update-goldens` writes test/screenshots/goldens/<name>.png; the Check
// workflow pushes that folder to the branch shots/<branch>, and tool/ci_check.sh brings it back, so a
// screen can be compared with its board in design/boards without a device.
import 'dart:io';

import 'package:arka/core/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone: 390 by 844 logical pixels at 2x, like the design boards (390 wide).
const phone = Size(390, 844);

/// Windows: 1366 by 900 at 1x, like the Windows boards (1366 wide).
const windows = Size(1366, 900);

/// The phone's system insets, as the boards draw them: 44 for the status bar (the OS draws it; the
/// screen leaves the room) and 34 for the home indicator under the tab bar. With them a phone
/// screenshot lines up with its board pixel for pixel.
const phoneInsets = EdgeInsets.only(top: 44, bottom: 34);

/// The responsive pass (note 105, Build 20): every phone picture is drawn again on a small Android phone, 360 wide,
/// with the font at 115%, and saved as `goldens/narrow/NAME.png`. Flutter fails a test on any overflow, so a label
/// that a small phone or a bigger font would cut is found here. A test file of Jobs (on hold) turns it off.
bool narrowPass = true;
const narrowWidth = 360.0;
const narrowScale = 1.15;

/// The canvas of the small phone: as tall as the picture's, and a quarter more for the bigger font.
Size narrowSize(double height) => Size(narrowWidth, (height * 1.25).roundToDouble());

bool _fontsLoaded = false;

/// Inter from the app's assets, the Lucide icons from their package and the Material icons from the
/// Flutter SDK, once per test run. Without them text and icons render as blocks.
Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final inter = FontLoader('Inter');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$f.ttf'));
  }
  await inter.load();
  try {
    final lucide = FontLoader('packages/lucide_icons/Lucide');
    lucide.addFont(rootBundle.load('packages/lucide_icons/assets/lucide.ttf'));
    await lucide.load();
  } catch (e) {
    // the icons render as blocks; the picture still shows the layout
    stderr.writeln('Lucide font not loaded: $e');
  }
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
/// Providers that would reach the database are replaced through [overrides] (see fakes.dart).
/// A phone picture gets [phoneInsets] unless you pass [insets]; a Windows one gets none.
Future<void> shoot(
  WidgetTester tester,
  String name,
  Widget screen, {
  Size size = phone,
  double? height,
  List<Override> overrides = const [],
  ThemeData? theme,
  EdgeInsets? insets,
  Duration settle = const Duration(milliseconds: 600),
}) async {
  await loadFonts();
  final logical = Size(size.width, height ?? size.height);
  final ratio = size == phone ? 2.0 : 1.0;
  final padding = insets ?? (size == phone ? phoneInsets : EdgeInsets.zero);
  tester.view.physicalSize = logical * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  await precacheAllPictures(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme ?? buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: logical, devicePixelRatio: ratio, padding: padding),
          child: screen,
        ),
      ),
    ),
  );
  // pump a few frames rather than pumpAndSettle: some screens keep a timer running
  await tester.pump();
  await tester.pump(settle);
  // the 3D pictures are images: decode them for real before the picture is taken, then draw again
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  if (!narrowPass || size != phone) return;
  // the same screen, in the same state, on a small phone with a big font
  final small = narrowSize(height ?? size.height);
  tester.view.physicalSize = small * ratio;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme ?? buildArkaTheme(),
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: small, devicePixelRatio: ratio, padding: padding, textScaler: const TextScaler.linear(narrowScale)),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(settle);
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/narrow/$name.png'));
}

/// The responsive pass for a picture drawn with the view's own size ([shootApp] and the like): the view becomes the
/// small phone and [scale] takes the font to 130%, through the MaterialApp's builder the helper made with it.
Future<void> shootNarrowView(WidgetTester tester, String name, double height, ValueNotifier<double> scale) async {
  if (!narrowPass) return;
  tester.view.physicalSize = narrowSize(height) * 2.0;
  scale.value = narrowScale;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await precachePictures(tester);
  await tester.pump();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/narrow/$name.png'));
}

/// The MaterialApp builder of a helper that can be drawn again with a big font: [scale] is the font's size.
Widget scaledText(BuildContext context, ValueNotifier<double> scale, Widget child) => ValueListenableBuilder<double>(
      valueListenable: scale,
      builder: (context, s, _) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(s)), child: child),
    );


/// Decodes every image on the screen (the 3D pictures are PNG assets), so a screenshot shows them. Rows that
/// arrive while the pictures decode bring new images, so it looks again, up to three times.
Future<void> precachePictures(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    final images = find.byType(Image).evaluate().toList();
    await tester.runAsync(() async {
      for (final element in images) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump();
    if (find.byType(Image).evaluate().length == images.length) break;
  }
}

/// Puts every 3D picture in the image cache before a screen is built, so each picture is drawn in the first
/// frame with no decoding left to wait for.
Future<void> precacheAllPictures(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final context = tester.element(find.byType(SizedBox));
  final paths = [
    for (final f in Directory('assets/art3d').listSync()) if (f.path.endsWith('.png')) 'assets/art3d/${f.uri.pathSegments.last}',
    'assets/brand/whatsapp.png',
  ];
  await tester.runAsync(() async {
    for (final path in paths) {
      await precacheImage(AssetImage(path), context);
    }
  });
}

