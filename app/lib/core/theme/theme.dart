import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData buildArkaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ArkaColors.tint,
    primary: ArkaColors.tint,
    surface: ArkaColors.card,
  );
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(ArkaRadius.button));
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: ArkaColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: ArkaColors.bg,
      foregroundColor: ArkaColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ArkaColors.tint,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: buttonShape,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ArkaColors.tint, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ArkaColors.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(ArkaRadius.button), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Color(0xFFF9F9FB),
      indicatorColor: ArkaColors.mint,
      height: 64,
    ),
  );
}
