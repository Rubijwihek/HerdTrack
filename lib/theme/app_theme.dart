import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class AppColors {
  static const cream = Color(0xFFF6F1E7);
  static const surface = Color(0xFFFFFCF7);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF1E2A1F);
  static const inkSoft = Color(0xFF4A5548);
  static const muted = Color(0xFF8C9184);
  static const line = Color(0xFFEAE3D4);

  static const green = Color(0xFF2F7A45);
  static const greenDark = Color(0xFF1D4A2B);
  static const greenLight = Color(0xFFDDEFD8);
  static const leaf = Color(0xFF6DBE5B);

  static const amber = Color(0xFFE39328);
  static const amberLight = Color(0xFFFCEFD6);
  static const red = Color(0xFFDC5546);
  static const redLight = Color(0xFFFBE2DE);
  static const sky = Color(0xFF3F9AD6);
  static const skyLight = Color(0xFFDDEFFA);
  static const purple = Color(0xFF8566CF);
  static const purpleLight = Color(0xFFEDE7FA);
  static const brown = Color(0xFFA0703F);
  static const hay = Color(0xFFF7EBD3);

  static const dryGrass = Color(0xFFE6D7AC);
}

abstract final class AppText {
  /// Font family name for places that don't inherit the theme (painters).
  static final String family = GoogleFonts.plusJakartaSans().fontFamily!;

  static TextStyle display(double size, {Color color = AppColors.ink}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    height: 1.05,
    color: color,
  );

  static TextStyle title(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: family, fontSize: size, fontWeight: weight, letterSpacing: -0.3, color: color);

  static TextStyle body(double size, {Color color = AppColors.inkSoft, FontWeight weight = FontWeight.w500}) =>
      TextStyle(fontFamily: family, fontSize: size, fontWeight: weight, color: color, height: 1.35);

  static TextStyle label(double size, {Color color = AppColors.muted, FontWeight weight = FontWeight.w600}) =>
      TextStyle(fontFamily: family, fontSize: size, fontWeight: weight, color: color, letterSpacing: 0.1);
}

abstract final class AppShadows {
  static const soft = [BoxShadow(color: Color(0x14253A1F), blurRadius: 24, offset: Offset(0, 8))];
  static const lifted = [BoxShadow(color: Color(0x22253A1F), blurRadius: 30, offset: Offset(0, 12))];
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.cream,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      surface: AppColors.surface,
      brightness: Brightness.light,
    ),
  );
  return base.copyWith(
    splashFactory: InkSparkle.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: AppText.body(15, color: AppColors.muted),
      labelStyle: AppText.body(15, color: AppColors.muted),
      floatingLabelStyle: AppText.label(13, color: AppColors.green),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.green, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.red, width: 1.6),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: AppText.body(14, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      actionTextColor: AppColors.leaf,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: AppText.title(20),
      contentTextStyle: AppText.body(15),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.green,
      thumbColor: AppColors.green,
      inactiveTrackColor: AppColors.greenLight,
      trackHeight: 6,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.green : AppColors.line,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
