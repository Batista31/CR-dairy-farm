// Implements: UI-040, NFR-006
import 'package:flutter/material.dart';

/// Large touch targets (>= 48 dp) and high-contrast colours that stay readable outdoors.
// @req UI-040
class AppTheme {
  AppTheme._();

  static const Color seed = Color(0xFF1B6E3C);
  static const Color warning = Color(0xFFB45309);
  static const Color danger = Color(0xFFB3261E);
  static const double minTarget = 48;
  static const double buttonHeight = 56;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light).copyWith(surface: Colors.white);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF7F8F5),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        centerTitle: false,
        titleTextStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(minTarget, buttonHeight), textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(minTarget, buttonHeight), textStyle: const TextStyle(fontSize: 18)),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(minTarget, minTarget))),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
      navigationBarTheme: const NavigationBarThemeData(height: 72),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6), elevation: 1),
    );
  }
}
