@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/modules/home/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'shots.dart';

void main() {
  testWidgets('home, phone (Aryan, sales executive): design/boards/Main.png', (tester) async {
    await shoot(
      tester,
      'home_phone',
      const AppShell(location: '/home', child: HomeScreen()),
      height: 970,
      overrides: demoOverrides(),
    );
  });

  testWidgets('home, windows (Shravan, owner): no board, the Windows pieces', (tester) async {
    await shoot(
      tester,
      'home_windows',
      const AppShell(location: '/home', child: HomeScreen()),
      size: windows,
      overrides: demoOverrides(me: demoShravan),
    );
  });
}
