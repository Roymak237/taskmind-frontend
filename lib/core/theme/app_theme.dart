import 'package:flutter/material.dart';

class AppTheme {
  static const _seed = Color(0xFF5B5FEF);
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness,
      surface: brightness == Brightness.light ? const Color(0xFFF7F8FC) : const Color(0xFF101321));
    return ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: scheme.surface,
      appBarTheme: const AppBarTheme(centerTitle: false, elevation: 0),
      cardTheme: CardThemeData(elevation: 0,
        color: brightness == Brightness.light ? Colors.white : const Color(0xFF1A1D2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      navigationRailTheme: const NavigationRailThemeData(backgroundColor: Colors.transparent,
        labelType: NavigationRailLabelType.all));
  }
}
