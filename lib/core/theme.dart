import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const mint = Color(0xFFD9F2CF);
  static const mintLight = Color(0xFFF4FBF1);
  static const green = Color(0xFF5E9E4A);
  static const greenSoft = Color(0xFFA9D593);
  static const yellow = Color(0xFFF4CF5D);
  static const orange = Color(0xFFEF8B3A);
  static const red = Color(0xFFD64541);
  static const ink = Color(0xFF16231A);
  static const muted = Color(0xFF66756A);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    surface: Colors.white,
    onSurface: AppColors.ink,
  );
  const pill = StadiumBorder();
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
          fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink),
      titleLarge: TextStyle(
          fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink),
      titleMedium: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.35, color: AppColors.ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.35, color: AppColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: pill,
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.ink,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: pill,
        foregroundColor: AppColors.ink,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.mintLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
