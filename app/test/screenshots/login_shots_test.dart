@Tags(['screenshots'])
library;

import 'package:arka/core/theme/theme.dart';
import 'package:arka/modules/auth/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';

void main() {
  testWidgets('login, phone', (tester) async {
    await shoot(tester, 'login_phone', const LoginScreen(), theme: buildArkaTheme());
  });
  testWidgets('login, windows', (tester) async {
    await shoot(tester, 'login_windows', const LoginScreen(), size: windows, theme: buildArkaTheme());
  });
}
