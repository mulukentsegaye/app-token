import 'package:flutter/material.dart';
import '../utils/budget_status.dart';

class AppColors {
  AppColors._();

  // Brand & Semantic Status Accents
  static const Color emerald = Color(0xFF059669);
  static const Color emeraldSoftLight = Color(0xFFECFDF5);
  static const Color emeraldSoftDark = Color(0xFF064E3B);

  static const Color amber = Color(0xFFD97706);
  static const Color amberSoftLight = Color(0xFFFFFBEB);
  static const Color amberSoftDark = Color(0xFF451A03);

  static const Color crimson = Color(0xFFDC2626);
  static const Color crimsonSoftLight = Color(0xFFFEF2F2);
  static const Color crimsonSoftDark = Color(0xFF450A0A);

  // Light Palette
  static const Color lightBackground = Color(0xFFF3F4F6);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF9FAFB);
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF6B7280);
  static const Color lightTrackMuted = Color(0xFFE5E7EB);

  // Dark Palette
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkCard = Color(0xFF151E32);
  static const Color darkSurfaceElevated = Color(0xFF1C2740);
  static const Color darkBorder = Color(0xFF23304C);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTrackMuted = Color(0xFF26334D);

  static Color statusColor(BudgetHealthStatus status) {
    switch (status) {
      case BudgetHealthStatus.healthy:
        return emerald;
      case BudgetHealthStatus.warning:
        return amber;
      case BudgetHealthStatus.depleted:
        return crimson;
    }
  }

  static Color statusBackground(BudgetHealthStatus status, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (status) {
      case BudgetHealthStatus.healthy:
        return isDark ? emeraldSoftDark.withValues(alpha: 0.45) : emeraldSoftLight;
      case BudgetHealthStatus.warning:
        return isDark ? amberSoftDark.withValues(alpha: 0.45) : amberSoftLight;
      case BudgetHealthStatus.depleted:
        return isDark ? crimsonSoftDark.withValues(alpha: 0.45) : crimsonSoftLight;
    }
  }

  /// Smooth color transition across healthy -> amber (75%+) -> crimson (100%+).
  static Color colorForRatio(double ratio) {
    if (ratio >= 1.0) return crimson;
    if (ratio >= 0.75) {
      final t = ((ratio - 0.75) / 0.25).clamp(0.0, 1.0);
      return Color.lerp(amber, crimson, t) ?? amber;
    }
    if (ratio >= 0.55) {
      final t = ((ratio - 0.55) / 0.20).clamp(0.0, 1.0);
      return Color.lerp(emerald, amber, t * 0.45) ?? emerald;
    }
    return emerald;
  }
}

@immutable
class TokenGuardThemeTokens extends ThemeExtension<TokenGuardThemeTokens> {
  const TokenGuardThemeTokens({
    required this.cardBackground,
    required this.elevatedSurface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.progressTrack,
  });

  final Color cardBackground;
  final Color elevatedSurface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color progressTrack;

  static const light = TokenGuardThemeTokens(
    cardBackground: AppColors.lightCard,
    elevatedSurface: AppColors.lightSurfaceElevated,
    border: AppColors.lightBorder,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    progressTrack: AppColors.lightTrackMuted,
  );

  static const dark = TokenGuardThemeTokens(
    cardBackground: AppColors.darkCard,
    elevatedSurface: AppColors.darkSurfaceElevated,
    border: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    progressTrack: AppColors.darkTrackMuted,
  );

  @override
  TokenGuardThemeTokens copyWith({
    Color? cardBackground,
    Color? elevatedSurface,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? progressTrack,
  }) {
    return TokenGuardThemeTokens(
      cardBackground: cardBackground ?? this.cardBackground,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      progressTrack: progressTrack ?? this.progressTrack,
    );
  }

  @override
  TokenGuardThemeTokens lerp(
    covariant ThemeExtension<TokenGuardThemeTokens>? other,
    double t,
  ) {
    if (other is! TokenGuardThemeTokens) return this;
    return TokenGuardThemeTokens(
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
    );
  }
}
