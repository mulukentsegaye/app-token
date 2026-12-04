import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() => _buildTheme(Brightness.light);
  static ThemeData dark() => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final tokens =
        isDark ? TokenGuardThemeTokens.dark : TokenGuardThemeTokens.light;
    final background =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.emerald,
      brightness: brightness,
    );

    final colorScheme = baseScheme.copyWith(
      primary: AppColors.emerald,
      onPrimary: Colors.white,
      surface: tokens.cardBackground,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.border,
      outlineVariant: tokens.border,
      error: AppColors.crimson,
    );

    final rawTextTheme =
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final baseTextTheme = TextTheme(
      displayLarge:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.displayLarge),
      displayMedium:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.displayMedium),
      displaySmall:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.displaySmall),
      headlineLarge:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.headlineLarge),
      headlineMedium:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.headlineMedium),
      headlineSmall:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.headlineSmall),
      titleLarge:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.titleLarge),
      titleMedium:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.titleMedium),
      titleSmall:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.titleSmall),
      bodyLarge: GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.bodyLarge),
      bodyMedium:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.bodyMedium),
      bodySmall: GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.bodySmall),
      labelLarge:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.labelLarge),
      labelMedium:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.labelMedium),
      labelSmall:
          GoogleFonts.plusJakartaSans(textStyle: rawTextTheme.labelSmall),
    ).apply(
      bodyColor: tokens.textPrimary,
      displayColor: tokens.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: baseTextTheme.copyWith(
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          color: tokens.textSecondary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: tokens.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: tokens.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.elevatedSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.emerald, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      extensions: [tokens],
    );
  }

  static TextStyle tabular(TextStyle? base) {
    return (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

extension TokenGuardThemeX on BuildContext {
  TokenGuardThemeTokens get tokenColors =>
      Theme.of(this).extension<TokenGuardThemeTokens>() ??
      TokenGuardThemeTokens.light;
}
