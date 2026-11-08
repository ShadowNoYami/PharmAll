import 'package:flutter/material.dart';

/// Режим интерфейса (глобальный переключатель в AppBar и настройках).
enum InterfaceMode {
  standard(
    'Стандартный',
    'Чистый интерфейс без рекламного шума и мелких баннеров',
    Icons.grid_view_rounded,
  ),
  highContrast(
    'Для слабовидящих (AAA)',
    'Контрастная схема, крупный шрифт, кнопки от 64×64 dp, жирные рамки',
    Icons.contrast_rounded,
  ),
  threeButtons(
    '3 Кнопки (Упрощённый)',
    '3 гигантские карточки во весь экран для пожилых людей',
    Icons.view_agenda_rounded,
  );

  const InterfaceMode(this.title, this.subtitle, this.icon);

  final String title;
  final String subtitle;
  final IconData icon;

  static InterfaceMode fromName(String? name) => InterfaceMode.values.firstWhere(
        (m) => m.name == name,
        orElse: () => InterfaceMode.standard,
      );
}

/// Палитра для режима слабовидящих (WCAG 2.1 AAA, контраст ≥ 19:1).
enum HighContrastPalette {
  blackOnYellow(
    'Чёрный на жёлтом',
    'Классическая офтальмологическая схема — минимум бликов',
    Color(0xFFFFF200),
    Color(0xFF000000),
  ),
  yellowOnBlack(
    'Жёлтый на чёрном',
    'Тёмный фон для светобоязни и вечернего чтения',
    Color(0xFF000000),
    Color(0xFFFFEA00),
  ),
  blackOnWhite(
    'Чёрный на белом',
    'Максимальная чёткость печатных знаков (21:1)',
    Color(0xFFFFFFFF),
    Color(0xFF000000),
  );

  const HighContrastPalette(
    this.title,
    this.subtitle,
    this.background,
    this.foreground,
  );

  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;

  static HighContrastPalette fromName(String? name) => HighContrastPalette.values.firstWhere(
        (p) => p.name == name,
        orElse: () => HighContrastPalette.yellowOnBlack,
      );
}

/// Роль пользователя в приложении («Семейный аккаунт»).
enum UserRole {
  patient('Режим Пациента', 'Покупка лекарств для себя', Icons.elderly_rounded),
  caregiver('Режим Опекуна', 'Проверка и оплата корзины близкого', Icons.favorite_rounded);

  const UserRole(this.title, this.subtitle, this.icon);

  final String title;
  final String subtitle;
  final IconData icon;

  static UserRole fromName(String? name) =>
      UserRole.values.firstWhere((r) => r.name == name, orElse: () => UserRole.patient);
}

/// Настройки цифровой доступности (WCAG 2.1 Level AAA).
class AccessibilitySettings {
  const AccessibilitySettings({
    this.mode = InterfaceMode.standard,
    this.palette = HighContrastPalette.yellowOnBlack,
    this.textScale = 1.0,
    this.tremorFilterEnabled = false,
    this.voiceAnnouncementsEnabled = true,
    this.role = UserRole.patient,
  });

  final InterfaceMode mode;
  final HighContrastPalette palette;

  /// Пользовательский множитель текста (1.0 .. 2.0).
  /// В режиме слабовидящих автоматически применяется не ниже 1.28.
  final double textScale;

  /// Режим компенсации тремора рук: увеличенные отступы между кнопками и защита от случайного двойного нажатия.
  final bool tremorFilterEnabled;

  /// Голосовые подсказки при ключевых действиях (озвучивание добавления в корзину и смены режима).
  final bool voiceAnnouncementsEnabled;

  /// Текущая роль («Пациент» или «Опекун»).
  final UserRole role;

  bool get isHighContrast => mode == InterfaceMode.highContrast;
  bool get isThreeButtons => mode == InterfaceMode.threeButtons;

  /// Итоговый коэффициент масштабирования текста для `MediaQuery.textScaler`.
  double get effectiveTextScale {
    if (isHighContrast) {
      return textScale < 1.28 ? 1.28 : textScale;
    }
    if (isThreeButtons) {
      return textScale < 1.18 ? 1.18 : textScale;
    }
    return textScale;
  }

  /// Минимальная высота/ширина всех интерактивных элементов (по ТЗ: ≥ 64×64 dp в режиме слабовидящих).
  double get minTouchTargetSize {
    if (isHighContrast || isThreeButtons || tremorFilterEnabled) {
      return 64.0;
    }
    return 52.0;
  }

  AccessibilitySettings copyWith({
    InterfaceMode? mode,
    HighContrastPalette? palette,
    double? textScale,
    bool? tremorFilterEnabled,
    bool? voiceAnnouncementsEnabled,
    UserRole? role,
  }) =>
      AccessibilitySettings(
        mode: mode ?? this.mode,
        palette: palette ?? this.palette,
        textScale: textScale ?? this.textScale,
        tremorFilterEnabled: tremorFilterEnabled ?? this.tremorFilterEnabled,
        voiceAnnouncementsEnabled:
            voiceAnnouncementsEnabled ?? this.voiceAnnouncementsEnabled,
        role: role ?? this.role,
      );
}
