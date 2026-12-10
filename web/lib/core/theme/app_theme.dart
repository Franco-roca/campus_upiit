import 'package:flutter/material.dart';

/// Paleta de colores compartida con la aplicación móvil para mantener
/// consistencia visual en modo claro y oscuro (superficies planas, bordes de 1px
/// y acento institucional guinda UPIIT).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.subtleFill,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primaryActionBg,
    required this.primaryActionFg,
    required this.brandAccent,
    required this.dangerText,
    required this.dangerSurface,
    required this.successText,
    required this.successSurface,
    required this.warningText,
    required this.warningSurface,
  });

  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color subtleFill;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primaryActionBg;
  final Color primaryActionFg;
  final Color brandAccent;
  final Color dangerText;
  final Color dangerSurface;
  final Color successText;
  final Color successSurface;
  final Color warningText;
  final Color warningSurface;

  static const AppPalette light = AppPalette(
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFEAEFFA),
    elevatedSurface: Color(0xFFFFFFFF),
    subtleFill: Color(0xFFE6EAF5),
    border: Color(0xFFD0D8EC),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    primaryActionBg: Color(0xFF00289E),
    primaryActionFg: Color(0xFFFFFFFF),
    brandAccent: Color(0xFF6C1D45),
    dangerText: Color(0xFFA63636),
    dangerSurface: Color(0xFFFAF0F0),
    successText: Color(0xFF1F6B45),
    successSurface: Color(0xFFEEF7F2),
    warningText: Color(0xFF8A5A12),
    warningSurface: Color(0xFFFDF6E9),
  );

  static const AppPalette dark = AppPalette(
    background: Color(0xFF0B0F1A),
    surface: Color(0xFF121829),
    elevatedSurface: Color(0xFF192136),
    subtleFill: Color(0xFF212B45),
    border: Color(0xFF2C3859),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    primaryActionBg: Color(0xFF2557D6),
    primaryActionFg: Color(0xFFFFFFFF),
    brandAccent: Color(0xFFA83265),
    dangerText: Color(0xFFD97777),
    dangerSurface: Color(0xFF2A1B1B),
    successText: Color(0xFF6CC093),
    successSurface: Color(0xFF17271F),
    warningText: Color(0xFFE0B463),
    warningSurface: Color(0xFF292214),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? elevatedSurface,
    Color? subtleFill,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primaryActionBg,
    Color? primaryActionFg,
    Color? brandAccent,
    Color? dangerText,
    Color? dangerSurface,
    Color? successText,
    Color? successSurface,
    Color? warningText,
    Color? warningSurface,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      subtleFill: subtleFill ?? this.subtleFill,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primaryActionBg: primaryActionBg ?? this.primaryActionBg,
      primaryActionFg: primaryActionFg ?? this.primaryActionFg,
      brandAccent: brandAccent ?? this.brandAccent,
      dangerText: dangerText ?? this.dangerText,
      dangerSurface: dangerSurface ?? this.dangerSurface,
      successText: successText ?? this.successText,
      successSurface: successSurface ?? this.successSurface,
      warningText: warningText ?? this.warningText,
      warningSurface: warningSurface ?? this.warningSurface,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      subtleFill: Color.lerp(subtleFill, other.subtleFill, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primaryActionBg: Color.lerp(primaryActionBg, other.primaryActionBg, t)!,
      primaryActionFg: Color.lerp(primaryActionFg, other.primaryActionFg, t)!,
      brandAccent: Color.lerp(brandAccent, other.brandAccent, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      dangerSurface: Color.lerp(dangerSurface, other.dangerSurface, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// Tema minimalista sobrio y responsivo para el Panel Web Administrativo.
class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light, AppPalette.light);
  static ThemeData get dark => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.primaryActionBg,
      onPrimary: p.primaryActionFg,
      secondary: p.subtleFill,
      onSecondary: p.textPrimary,
      error: p.dangerText,
      onError: isDark ? const Color(0xFF0F0F0F) : Colors.white,
      surface: p.background,
      onSurface: p.textPrimary,
      surfaceContainerHighest: p.subtleFill,
      outline: p.border,
    );

    final baseText = Typography.material2021().black.apply(
      bodyColor: p.textPrimary,
      displayColor: p.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.border,
      extensions: <ThemeExtension<dynamic>>[p],
      textTheme: baseText.copyWith(
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: p.textPrimary,
          height: 1.2,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: p.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
          color: p.textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: p.textPrimary,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: p.textSecondary,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: p.textSecondary,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: p.textPrimary,
        ),
        iconTheme: IconThemeData(color: p.textPrimary, size: 22),
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.textPrimary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.dangerText, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: p.dangerText, width: 1.4),
        ),
        errorStyle: TextStyle(color: p.dangerText, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primaryActionBg,
          foregroundColor: p.primaryActionFg,
          disabledBackgroundColor: p.subtleFill,
          disabledForegroundColor: p.textMuted,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: p.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark
            ? const Color(0xFF272727)
            : const Color(0xFF1F1F1F),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF1F1F1),
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.elevatedSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
    );
  }
}
