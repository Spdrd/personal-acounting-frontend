import 'package:flutter/material.dart';

/// Colores tomados de los billetes colombianos.
abstract final class Notes {
  static const violet = Color(0xFF5A3B8C); // 50 mil: lo disponible
  static const green = Color(0xFF1C7457); // 100 mil: ingresos
  static const orange = Color(0xFFB24E12); // 20 mil: avisos

  /// Uno por bolsillo, en orden de creación.
  static const pockets = [
    Color(0xFFB24E12), // 20 mil
    Color(0xFF2B5C9E), // 2 mil
    Color(0xFFA32F4B), // 10 mil
    Color(0xFF1C7457), // 100 mil
    Color(0xFF6E5136), // 5 mil
    Color(0xFF4F6470), // monedas
  ];
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: Notes.violet, brightness: brightness).copyWith(
    primary: dark ? const Color(0xFFCDB8F2) : Notes.violet,
    tertiary: dark ? const Color(0xFF86D3B4) : Notes.green,
    error: dark ? const Color(0xFFFFB68F) : Notes.orange,
    surface: dark ? const Color(0xFF1B1726) : const Color(0xFFF5F4F9),
    onSurface: dark ? const Color(0xFFEAE6F4) : const Color(0xFF241B3D),
  );
  const figures = [FontFeature.tabularFigures()];
  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: scheme.surface);
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: text.displaySmall!.copyWith(fontWeight: FontWeight.w700, letterSpacing: -1, fontFeatures: figures),
      headlineSmall: text.headlineSmall!.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w600, fontFeatures: figures),
      bodyLarge: text.bodyLarge!.copyWith(fontFeatures: figures),
      bodyMedium: text.bodyMedium!.copyWith(fontFeatures: figures),
    ),
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, scrolledUnderElevation: 0, centerTitle: false),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
