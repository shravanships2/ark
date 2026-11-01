@Tags(['screenshots'])
library;

import 'package:arka/app/shell.dart';
import 'package:arka/modules/shared/more_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'shots.dart';

void main() {
  testWidgets('more (profile), phone (Aryan): design/boards/Profile.png', (tester) async {
    await shoot(
      tester,
      'more_phone',
      const AppShell(location: '/more', child: MoreScreen()),
      height: 900,
      overrides: demoOverrides(),
    );
  });

  testWidgets('more (profile), windows (Shravan): no board, the Windows pieces', (tester) async {
    await shoot(
      tester,
      'more_windows',
      const AppShell(location: '/more', child: MoreScreen()),
      size: windows,
      overrides: demoOverrides(me: demoShravan),
    );
  });
}
