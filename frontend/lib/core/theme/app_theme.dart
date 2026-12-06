import 'package:flutter/material.dart';

/// Base brand color constants.
abstract final class AppColors {
  static const Color seed = Color(0xFF4F46E5);
}

/// Semantic color palette supporting both light and dark application themes.
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens({
    required this.scaffoldBackground,
    required this.cardSurface,
    required this.appBarSurface,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textHeading,
    required this.textLabel,
    required this.textSecondary,
    required this.textPlaceholder,
    required this.errorBackground,
    required this.errorBorder,
    required this.errorIcon,
    required this.errorText,
    required this.successBackground,
    required this.successBorder,
    required this.successIcon,
    required this.successText,
  });

  static const AppColorTokens light = AppColorTokens(
    scaffoldBackground: Color(0xFFF8FAFC),
    cardSurface: Colors.white,
    appBarSurface: Colors.white,
    surfaceSubtle: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF0F172A),
    textHeading: Color(0xFF1E293B),
    textLabel: Color(0xFF334155),
    textSecondary: Color(0xFF64748B),
    textPlaceholder: Color(0xFF94A3B8),
    errorBackground: Color(0xFFFEF2F2),
    errorBorder: Color(0xFFFECACA),
    errorIcon: Color(0xFFEF4444),
    errorText: Color(0xFFB91C1C),
    successBackground: Color(0xFFF0FDF4),
    successBorder: Color(0xFFBBF7D0),
    successIcon: Color(0xFF16A34A),
    successText: Color(0xFF166534),
  );

  static const AppColorTokens dark = AppColorTokens(
    scaffoldBackground: Color(0xFF0F172A),
    cardSurface: Color(0xFF1E293B),
    appBarSurface: Color(0xFF1E293B),
    surfaceSubtle: Color(0xFF0F172A),
    border: Color(0xFF334155),
    textPrimary: Color(0xFFF8FAFC),
    textHeading: Color(0xFFF1F5F9),
    textLabel: Color(0xFFE2E8F0),
    textSecondary: Color(0xFF94A3B8),
    textPlaceholder: Color(0xFF64748B),
    errorBackground: Color(0xFF450A0A),
    errorBorder: Color(0xFF7F1D1D),
    errorIcon: Color(0xFFF87171),
    errorText: Color(0xFFFECACA),
    successBackground: Color(0xFF052E16),
    successBorder: Color(0xFF14532D),
    successIcon: Color(0xFF4ADE80),
    successText: Color(0xFFBBF7D0),
  );

  final Color scaffoldBackground;
  final Color cardSurface;
  final Color appBarSurface;
  final Color surfaceSubtle;
  final Color border;

  final Color textPrimary;
  final Color textHeading;
  final Color textLabel;
  final Color textSecondary;
  final Color textPlaceholder;

  final Color errorBackground;
  final Color errorBorder;
  final Color errorIcon;
  final Color errorText;

  final Color successBackground;
  final Color successBorder;
  final Color successIcon;
  final Color successText;

  @override
  AppColorTokens copyWith({
    Color? scaffoldBackground,
    Color? cardSurface,
    Color? appBarSurface,
    Color? surfaceSubtle,
    Color? border,
    Color? textPrimary,
    Color? textHeading,
    Color? textLabel,
    Color? textSecondary,
    Color? textPlaceholder,
    Color? errorBackground,
    Color? errorBorder,
    Color? errorIcon,
    Color? errorText,
    Color? successBackground,
    Color? successBorder,
    Color? successIcon,
    Color? successText,
  }) {
    return AppColorTokens(
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      cardSurface: cardSurface ?? this.cardSurface,
      appBarSurface: appBarSurface ?? this.appBarSurface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textHeading: textHeading ?? this.textHeading,
      textLabel: textLabel ?? this.textLabel,
      textSecondary: textSecondary ?? this.textSecondary,
      textPlaceholder: textPlaceholder ?? this.textPlaceholder,
      errorBackground: errorBackground ?? this.errorBackground,
      errorBorder: errorBorder ?? this.errorBorder,
      errorIcon: errorIcon ?? this.errorIcon,
      errorText: errorText ?? this.errorText,
      successBackground: successBackground ?? this.successBackground,
      successBorder: successBorder ?? this.successBorder,
      successIcon: successIcon ?? this.successIcon,
      successText: successText ?? this.successText,
    );
  }

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) {
    if (other is! AppColorTokens) {
      return this;
    }
    return AppColorTokens(
      scaffoldBackground: Color.lerp(
        scaffoldBackground,
        other.scaffoldBackground,
        t,
      )!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      appBarSurface: Color.lerp(appBarSurface, other.appBarSurface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textHeading: Color.lerp(textHeading, other.textHeading, t)!,
      textLabel: Color.lerp(textLabel, other.textLabel, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textPlaceholder: Color.lerp(textPlaceholder, other.textPlaceholder, t)!,
      errorBackground: Color.lerp(errorBackground, other.errorBackground, t)!,
      errorBorder: Color.lerp(errorBorder, other.errorBorder, t)!,
      errorIcon: Color.lerp(errorIcon, other.errorIcon, t)!,
      errorText: Color.lerp(errorText, other.errorText, t)!,
      successBackground: Color.lerp(
        successBackground,
        other.successBackground,
        t,
      )!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      successIcon: Color.lerp(successIcon, other.successIcon, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
    );
  }
}

/// Centralized Material 3 light and dark theme configurations.
abstract final class AppTheme {
  static AppColorTokens colorsOf(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColorTokens>() ??
        (theme.brightness == Brightness.dark
            ? AppColorTokens.dark
            : AppColorTokens.light);
  }

  static ThemeData get light => _buildTheme(
    brightness: Brightness.light,
    tokens: AppColorTokens.light,
    shadowColor: Colors.black12,
  );

  static ThemeData get dark => _buildTheme(
    brightness: Brightness.dark,
    tokens: AppColorTokens.dark,
    shadowColor: Colors.black38,
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppColorTokens tokens,
    required Color shadowColor,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.scaffoldBackground,
      fontFamily: 'Roboto',
      cardTheme: CardThemeData(
        elevation: 4,
        shadowColor: shadowColor,
        color: tokens.cardSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerTheme: DividerThemeData(
        space: 1,
        thickness: 1,
        color: tokens.border,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSubtle,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      extensions: [tokens],
    );
  }
}
