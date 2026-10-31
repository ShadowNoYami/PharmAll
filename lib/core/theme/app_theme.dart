import 'package:flutter/material.dart';

import '../../features/profile_accessibility/domain/accessibility_settings.dart';

/// Построитель тем Material 3 с поддержкой стандарта WCAG 2.1 Level AAA
/// и дружелюбной визуальной иерархией без информационного шума.
abstract final class AppTheme {
  static const Color brandPrimary = Color(0xFF006B5B);
  static const Color brandPrimarySoft = Color(0xFFE6F4F1);
  static const Color brandSecondary = Color(0xFF0A6894);
  static const Color brandSecondarySoft = Color(0xFFE6F2F8);
  static const Color rxBadgeColor = Color(0xFFB91C1C);
  static const Color rxBadgeSoft = Color(0xFFFEF2F2);
  static const Color savingsGreen = Color(0xFF0F7B43);
  static const Color savingsGreenSoft = Color(0xFFECFDF3);
  static const Color warningAmber = Color(0xFFB45309);
  static const Color warningAmberSoft = Color(0xFFFFFBEB);

  /// Понятная иконка для каждой категории лекарств.
  static IconData categoryIcon(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('сердц') || lower.contains('давлен')) {
      return Icons.favorite_rounded;
    }
    if (lower.contains('обезбол') || lower.contains('жаропониж')) {
      return Icons.healing_rounded;
    }
    if (lower.contains('желуд') || lower.contains('пищевар')) {
      return Icons.spa_rounded;
    }
    if (lower.contains('диабет')) {
      return Icons.water_drop_rounded;
    }
    if (lower.contains('холестерин')) {
      return Icons.shield_rounded;
    }
    if (lower.contains('щитовид')) {
      return Icons.wb_sunny_rounded;
    }
    return Icons.medication_rounded;
  }

  /// Акцентный цвет категории в стандартном режиме.
  static Color categoryColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('сердц') || lower.contains('давлен')) {
      return const Color(0xFFC81E45);
    }
    if (lower.contains('обезбол') || lower.contains('жаропониж')) {
      return const Color(0xFFD97706);
    }
    if (lower.contains('желуд') || lower.contains('пищевар')) {
      return const Color(0xFF0D9488);
    }
    if (lower.contains('диабет')) {
      return const Color(0xFF1D4ED8);
    }
    if (lower.contains('холестерин')) {
      return const Color(0xFF4338CA);
    }
    if (lower.contains('щитовид')) {
      return const Color(0xFF7C3AED);
    }
    return brandPrimary;
  }

  /// Короткое понятное название категории для кнопок фильтрации.
  static String shortCategoryLabel(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('сердц') || lower.contains('давлен')) {
      return 'Сердце и давление';
    }
    if (lower.contains('обезбол') || lower.contains('жаропониж')) {
      return 'От боли и жара';
    }
    if (lower.contains('желуд') || lower.contains('пищевар')) {
      return 'Для желудка';
    }
    if (lower.contains('диабет')) {
      return 'От сахара (диабет)';
    }
    if (lower.contains('холестерин')) {
      return 'От холестерина';
    }
    if (lower.contains('щитовид')) {
      return 'Щитовидная железа';
    }
    return category;
  }

  static ThemeData build(AccessibilitySettings settings) {
    if (settings.isHighContrast) {
      return _buildHighContrast(settings);
    }
    return _buildStandard(settings);
  }

  static ThemeData _buildStandard(AccessibilitySettings settings) {
    final minTarget = settings.minTouchTargetSize;
    const bg = Color(0xFFF2F6F5);
    const surface = Color(0xFFFFFFFF);
    const ink = Color(0xFF10201D);

    final scheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      brightness: Brightness.light,
      primary: brandPrimary,
      onPrimary: Colors.white,
      secondary: brandSecondary,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: ink,
      error: rxBadgeColor,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: ink,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFD5E3DF), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: Colors.white,
          minimumSize: Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: Colors.white,
          minimumSize: Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          side: const BorderSide(color: brandPrimary, width: 2),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size(minTarget, minTarget),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FBFA),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF9AB2AC), width: 1.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF9AB2AC), width: 1.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: brandPrimary, width: 3),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: brandPrimarySoft,
        selectedColor: brandPrimary,
        labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink),
        secondaryLabelStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: brandPrimarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            color: selected ? brandPrimary : const Color(0xFF3E5450),
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFD5E3DF),
        thickness: 1.2,
      ),
    );
  }

  static ThemeData _buildHighContrast(AccessibilitySettings settings) {
    final bg = settings.palette.background;
    final fg = settings.palette.foreground;
    final isDarkBg = bg.computeLuminance() < 0.2;
    const minTarget = 64.0;

    final scheme = ColorScheme(
      brightness: isDarkBg ? Brightness.dark : Brightness.light,
      primary: fg,
      onPrimary: bg,
      primaryContainer: fg,
      onPrimaryContainer: bg,
      secondary: fg,
      onSecondary: bg,
      secondaryContainer: bg,
      onSecondaryContainer: fg,
      surface: bg,
      onSurface: fg,
      error: fg,
      onError: bg,
      outline: fg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      dividerColor: fg,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: _highContrastTextTheme(fg),
      iconTheme: IconThemeData(color: fg, size: 28),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: fg, width: 3)),
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          color: fg,
        ),
      ),
      cardTheme: CardThemeData(
        color: bg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: fg, width: 3),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: fg,
          foregroundColor: bg,
          minimumSize: const Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: fg, width: 3),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: fg,
          foregroundColor: bg,
          minimumSize: const Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: fg, width: 3),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size(minTarget, minTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          side: BorderSide(color: fg, width: 3),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: fg,
          minimumSize: const Size(minTarget, minTarget),
          side: BorderSide(color: fg, width: 2.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        hintStyle: TextStyle(color: fg.withValues(alpha: 0.8), fontWeight: FontWeight.w700),
        labelStyle: TextStyle(color: fg, fontWeight: FontWeight.w800),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: fg, width: 3),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: fg, width: 3),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: fg, width: 4.5),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? fg : bg,
        ),
        checkColor: WidgetStatePropertyAll(bg),
        side: BorderSide(color: fg, width: 3),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? bg : fg,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? fg : bg,
        ),
        trackOutlineColor: WidgetStatePropertyAll(fg),
      ),
      dividerTheme: DividerThemeData(color: fg, thickness: 2.5),
      dialogTheme: DialogThemeData(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: fg, width: 3.5),
        ),
      ),
    );
  }

  static TextTheme _highContrastTextTheme(Color fg) => TextTheme(
        headlineLarge: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: fg),
        headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: fg),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: fg),
        titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fg),
        bodyLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg, height: 1.35),
        bodyMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.35),
        labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: fg),
      );
}
