import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/profile_accessibility/domain/accessibility_settings.dart';
import '../providers/app_providers.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';

/// Понятная и просторная верхняя шапка приложения:
/// * Не перегружена мелкими кнопками — заголовок всегда читается целиком.
/// * Кнопка **«🔊 Озвучить»** зачитывает вслух содержимое текущей страницы.
/// * Крупная понятная кнопка «Вид / Крупно» открывает панель быстрого переключения:
///   размера букв, озвучки, режима «3 Кнопки», режима для слабовидящих и роли («Пациент / Опекун»).
class AccessibilityAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const AccessibilityAppBar({
    super.key,
    required this.title,
    this.showRoleBadge = true,
    this.showVoiceoverButton = true,
    this.customVoiceoverTitle,
    this.customVoiceoverText,
    this.extraActions = const [],
    this.fallbackBackRoute,
  });

  final String title;
  final bool showRoleBadge;
  final bool showVoiceoverButton;
  final String? customVoiceoverTitle;
  final String? customVoiceoverText;
  final List<Widget> extraActions;
  final String? fallbackBackRoute;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final textScale = media.textScaler.scale(1.0);
    final isCompactPhone = screenWidth <= 480 || textScale > 1.15;
    final isUltraCompact = screenWidth < 415 ||
        textScale > 1.25 ||
        extraActions.isNotEmpty ||
        settings.isThreeButtons;
    final canPop = Navigator.of(context).canPop();

    // Ограничиваем масштаб шрифта внутри фиксированной шапки AppBar до 1.2x,
    // чтобы кнопки управления и заголовок всегда помещались даже при 200% системном шрифте.
    final appBarScaler = TextScaler.linear(textScale.clamp(0.85, 1.2));

    return MediaQuery(
      data: media.copyWith(textScaler: appBarScaler),
      child: AppBar(
        toolbarHeight: isCompactPhone ? 62 : 70,
        titleSpacing: isUltraCompact ? 6 : (isCompactPhone ? 10 : 14),
        leading: (!canPop && fallbackBackRoute != null)
            ? IconButton(
                tooltip: 'Назад',
                onPressed: () => context.go(fallbackBackRoute!),
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : null,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isUltraCompact ? 15 : (isCompactPhone ? 17 : 20),
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          ...extraActions,
          if (showVoiceoverButton)
            Padding(
              padding: EdgeInsets.only(right: isUltraCompact ? 3 : (isCompactPhone ? 4 : 6)),
              child: _PageVoiceoverButton(
                customTitle: customVoiceoverTitle,
                customText: customVoiceoverText,
                compact: isCompactPhone,
                ultraCompact: isUltraCompact,
              ),
            ),
          if (showRoleBadge)
            Padding(
              padding: EdgeInsets.only(right: isUltraCompact ? 3 : (isCompactPhone ? 4 : 6)),
              child: _RoleQuickSwitchButton(
                settings: settings,
                compact: isCompactPhone,
                iconOnly: isUltraCompact,
              ),
            ),
          Padding(
            padding: EdgeInsets.only(right: isUltraCompact ? 6 : (isCompactPhone ? 8 : 10)),
            child: Semantics(
              button: true,
              label:
                  'Настроить размер текста, озвучку и вид экрана. Текущий режим: ${settings.mode.title}.',
              excludeSemantics: true,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(
                    isUltraCompact ? 36 : (isCompactPhone ? 40 : 48),
                    isUltraCompact ? 38 : (isCompactPhone ? 40 : 46),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: isUltraCompact ? 6 : (isCompactPhone ? 8 : 10),
                    vertical: isCompactPhone ? 6 : 8,
                  ),
                  backgroundColor:
                      isHc ? scheme.surface : scheme.primary.withValues(alpha: 0.08),
                  side: BorderSide(
                    color: isHc ? settings.palette.foreground : scheme.primary,
                    width: isHc ? 3 : 1.8,
                  ),
                ),
                onPressed: () => showInterfaceModeSelectorSheet(context),
                icon: Icon(
                  settings.isHighContrast
                      ? Icons.contrast_rounded
                      : (settings.isThreeButtons
                          ? Icons.view_agenda_rounded
                          : Icons.text_fields_rounded),
                  size: isUltraCompact ? 16 : (isCompactPhone ? 17 : 19),
                ),
                label: Text(
                  switch (settings.mode) {
                    InterfaceMode.standard => 'Вид',
                    InterfaceMode.highContrast => 'Крупно',
                    InterfaceMode.threeButtons => '3 Кнопки',
                  },
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: isUltraCompact ? 11 : (isCompactPhone ? 12 : 13),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Кнопка озвучки текущей страницы в верхней шапке (`AccessibilityAppBar`).
class _PageVoiceoverButton extends ConsumerWidget {
  const _PageVoiceoverButton({
    this.customTitle,
    this.customText,
    this.compact = false,
    this.ultraCompact = false,
  });

  final String? customTitle;
  final String? customText;
  final bool compact;
  final bool ultraCompact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(ttsProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final isActive = tts.isActive;

    return Semantics(
      button: true,
      label: isActive
          ? 'Остановить озвучку страницы'
          : 'Озвучить текущую страницу голосом',
      excludeSemantics: true,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          minimumSize: Size(
            ultraCompact ? 36 : (compact ? 40 : 46),
            ultraCompact ? 38 : (compact ? 40 : 46),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: ultraCompact ? 6 : (compact ? 8 : 10),
            vertical: compact ? 6 : 8,
          ),
          backgroundColor: isHc
              ? (isActive ? settings.palette.foreground : settings.palette.background)
              : (isActive ? AppTheme.brandPrimary : const Color(0xFFE6F4F1)),
          foregroundColor: isHc
              ? (isActive ? settings.palette.background : settings.palette.foreground)
              : (isActive ? Colors.white : AppTheme.brandPrimary),
          side: isHc
              ? BorderSide(color: scheme.onSurface, width: 2.5)
              : BorderSide(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.35),
                  width: 1.5,
                ),
        ),
        onPressed: () {
          if (isActive) {
            ref.read(ttsProvider.notifier).stop();
            return;
          }
          if (customText != null && customText!.trim().isNotEmpty) {
            ref.read(ttsProvider.notifier).speak(
                  customText!,
                  title: customTitle ?? 'Озвучка страницы',
                );
            return;
          }
          String location = '/';
          try {
            location = GoRouterState.of(context).uri.toString();
          } catch (_) {
            try {
              location = GoRouter.of(context)
                  .routerDelegate
                  .currentConfiguration
                  .uri
                  .toString();
            } catch (_) {}
          }
          final pageAudio = PageVoiceoverBuilder.buildForLocation(ref, location);
          ref.read(ttsProvider.notifier).speak(
                pageAudio.script,
                title: pageAudio.title,
              );
        },
        icon: Icon(
          isActive ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
          size: ultraCompact ? 16 : (compact ? 18 : 20),
        ),
        label: Text(
          isActive ? 'Стоп' : 'Вслух',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: ultraCompact ? 11 : (compact ? 12 : 13),
          ),
        ),
      ),
    );
  }
}

/// Плавающая панель управления голосовой озвучкой (появляется, когда диктор читает страницу или инструкцию).
class VoiceoverPlayerBar extends ConsumerWidget {
  const VoiceoverPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(ttsProvider);
    if (!tts.isActive) return const SizedBox.shrink();

    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(ttsProvider.notifier);

    return Material(
      color: isHc ? scheme.surface : const Color(0xFF0A3D35),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 12, 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
              width: isHc ? 3 : 2,
            ),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    tts.isPaused
                        ? Icons.pause_circle_filled_rounded
                        : Icons.record_voice_over_rounded,
                    color: isHc ? scheme.onSurface : const Color(0xFF5EEAD4),
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tts.currentTitle.isEmpty
                              ? 'Озвучка страницы'
                              : tts.currentTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: isHc ? scheme.onSurface : Colors.white,
                          ),
                        ),
                        if (tts.currentWord.isNotEmpty)
                          Text(
                            'Читаю: «${tts.currentWord}»',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isHc
                                  ? scheme.onSurface
                                  : const Color(0xFF99F6E4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Переключатель скорости речи
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(52, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      foregroundColor: isHc ? scheme.onSurface : Colors.white,
                      side: BorderSide(
                        color: isHc
                            ? scheme.onSurface
                            : Colors.white.withValues(alpha: 0.45),
                        width: isHc ? 2 : 1.2,
                      ),
                    ),
                    onPressed: notifier.cycleSpeechRate,
                    child: Text(
                      tts.ratePreset.shortLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Пауза / Продолжить
                  IconButton(
                    tooltip: tts.isPaused ? 'Продолжить чтение' : 'Пауза',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(42, 42),
                      foregroundColor: isHc ? scheme.onSurface : Colors.white,
                    ),
                    onPressed: () {
                      if (tts.isPaused) {
                        notifier.resume();
                      } else {
                        notifier.pause();
                      }
                    },
                    icon: Icon(
                      tts.isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      size: 24,
                    ),
                  ),
                  // Остановить
                  IconButton(
                    tooltip: 'Остановить озвучку',
                    style: IconButton.styleFrom(
                      minimumSize: const Size(42, 42),
                      foregroundColor: isHc ? scheme.onSurface : Colors.white,
                    ),
                    onPressed: notifier.stop,
                    icon: const Icon(Icons.close_rounded, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Быстрый выбор скорости озвучки прямо в плеере
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Text(
                      'Скорость: ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isHc ? scheme.onSurface : Colors.white70,
                      ),
                    ),
                    for (final preset in TtsRatePreset.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => notifier.setSpeechRate(preset),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tts.ratePreset == preset
                                  ? (isHc
                                      ? scheme.onSurface
                                      : const Color(0xFF2DD4BF))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isHc
                                    ? scheme.onSurface
                                    : Colors.white.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              preset.shortLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: tts.ratePreset == preset
                                    ? (isHc
                                        ? scheme.surface
                                        : const Color(0xFF0A3D35))
                                    : (isHc ? scheme.onSurface : Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: tts.progress.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: isHc
                      ? scheme.onSurface.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleQuickSwitchButton extends ConsumerWidget {
  const _RoleQuickSwitchButton({
    required this.settings,
    this.compact = false,
    this.iconOnly = false,
  });

  final AccessibilitySettings settings;
  final bool compact;
  final bool iconOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCaregiver = settings.role == UserRole.caregiver;
    final isHc = settings.isHighContrast;

    void toggleRole() {
      final nextRole = isCaregiver ? UserRole.patient : UserRole.caregiver;
      ref.read(accessibilityProvider.notifier).setRole(nextRole);
      if (nextRole == UserRole.caregiver) {
        context.go('/caregiver');
      } else {
        context.go('/');
      }
    }

    if (iconOnly) {
      return Semantics(
        button: true,
        label: 'Текущий режим: ${settings.role.title}. '
            'Нажмите, чтобы переключить между Пациентом и Родственником.',
        excludeSemantics: true,
        child: IconButton.filledTonal(
          tooltip: isCaregiver ? 'Режим Опекуна' : 'Режим Пациента',
          style: IconButton.styleFrom(
            minimumSize: const Size(36, 38),
            padding: const EdgeInsets.all(6),
            backgroundColor: isHc
                ? settings.palette.foreground
                : (isCaregiver ? const Color(0xFFE3F2FD) : const Color(0xFFE6F4F1)),
            foregroundColor: isHc
                ? settings.palette.background
                : (isCaregiver ? const Color(0xFF0A4D6E) : const Color(0xFF005246)),
          ),
          onPressed: toggleRole,
          icon: Icon(settings.role.icon, size: 18),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Текущий режим: ${settings.role.title}. '
          'Нажмите, чтобы переключить между Пациентом и Родственником.',
      excludeSemantics: true,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          minimumSize: Size(compact ? 40 : 46, compact ? 40 : 46),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 6 : 8,
          ),
          backgroundColor: isHc
              ? settings.palette.foreground
              : (isCaregiver ? const Color(0xFFE3F2FD) : const Color(0xFFE6F4F1)),
          foregroundColor: isHc
              ? settings.palette.background
              : (isCaregiver ? const Color(0xFF0A4D6E) : const Color(0xFF005246)),
        ),
        onPressed: toggleRole,
        icon: Icon(settings.role.icon, size: compact ? 16 : 18),
        label: Text(
          isCaregiver ? 'Опекун' : 'Пациент',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: compact ? 12 : 13,
          ),
        ),
      ),
    );
  }
}

/// Удобное окно быстрой настройки экрана: озвучка, размер букв, режим из 3 кнопок и контрастные цвета.
Future<void> showInterfaceModeSelectorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => const _InterfaceModeSelectorSheet(),
  );
}

class _InterfaceModeSelectorSheet extends ConsumerWidget {
  const _InterfaceModeSelectorSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final notifier = ref.read(accessibilityProvider.notifier);
    final tts = ref.watch(ttsProvider);
    final ttsNotifier = ref.read(ttsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.visibility_rounded, size: 28, color: scheme.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Как вам удобнее пользоваться?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                tooltip: 'Закрыть',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Быстрое управление озвучкой страницы
          const Text(
            'Голосовая озвучка страницы:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  if (tts.isActive) {
                    ttsNotifier.stop();
                  } else {
                    String location = '/';
                    try {
                      location = GoRouter.of(context)
                          .routerDelegate
                          .currentConfiguration
                          .uri
                          .toString();
                    } catch (_) {}
                    final pageAudio =
                        PageVoiceoverBuilder.buildForLocation(ref, location);
                    ttsNotifier.speak(pageAudio.script, title: pageAudio.title);
                  }
                },
                icon: Icon(
                  tts.isActive
                      ? Icons.stop_circle_rounded
                      : Icons.volume_up_rounded,
                ),
                label: Text(
                  tts.isActive
                      ? 'Остановить озвучку'
                      : 'Озвучить эту страницу',
                ),
              ),
              OutlinedButton(
                onPressed: ttsNotifier.cycleSpeechRate,
                child: Text(
                  tts.ratePreset.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Быстрый выбор размера текста в 1 клик
          const Text(
            'Размер текста на экране:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final useWrap = constraints.maxWidth < 340 || textScale > 1.3;
              if (useWrap) {
                final itemWidth = (constraints.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: _FontScaleButton(
                        label: 'Обычный',
                        sample: 'Аа',
                        selected: settings.textScale <= 1.05,
                        onTap: () => notifier.setTextScale(1.0),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _FontScaleButton(
                        label: 'Крупный',
                        sample: 'Аа+',
                        selected:
                            settings.textScale > 1.05 && settings.textScale <= 1.25,
                        onTap: () => notifier.setTextScale(1.2),
                      ),
                    ),
                    SizedBox(
                      width: constraints.maxWidth,
                      child: _FontScaleButton(
                        label: 'Очень крупный',
                        sample: 'АА++',
                        selected: settings.textScale > 1.25,
                        onTap: () => notifier.setTextScale(1.4),
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: _FontScaleButton(
                      label: 'Обычный',
                      sample: 'Аа',
                      selected: settings.textScale <= 1.05,
                      onTap: () => notifier.setTextScale(1.0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FontScaleButton(
                      label: 'Крупный',
                      sample: 'Аа+',
                      selected:
                          settings.textScale > 1.05 && settings.textScale <= 1.25,
                      onTap: () => notifier.setTextScale(1.2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FontScaleButton(
                      label: 'Очень крупный',
                      sample: 'АА++',
                      selected: settings.textScale > 1.25,
                      onTap: () => notifier.setTextScale(1.4),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          const Text(
            'Выберите вид приложения:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          for (final mode in InterfaceMode.values) ...[
            _ModeOptionCard(
              mode: mode,
              selected: settings.mode == mode,
              onTap: () {
                notifier.setMode(mode);
                Navigator.of(context).pop();
                if (mode == InterfaceMode.threeButtons) {
                  context.go('/');
                }
              },
            ),
            const SizedBox(height: 10),
          ],
          if (settings.isHighContrast) ...[
            const SizedBox(height: 8),
            const Text(
              'Цвет фона и букв (для слабовидящих):',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in HighContrastPalette.values)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: p.background,
                      foregroundColor: p.foreground,
                      side: BorderSide(
                        color: p.foreground,
                        width: settings.palette == p ? 4 : 2,
                      ),
                    ),
                    onPressed: () => notifier.setPalette(p),
                    child: Text(p.title),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FontScaleButton extends StatelessWidget {
  const _FontScaleButton({
    required this.label,
    required this.sample,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String sample;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outline,
          width: selected ? 2.5 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Text(
                sample,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: selected ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final InterfaceMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.title}. ${mode.subtitle}',
      excludeSemantics: true,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 3.5 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 74),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(mode.icon, size: 32, color: scheme.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mode.title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 4),
                        Text(mode.subtitle, style: const TextStyle(fontSize: 14)),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle_rounded, size: 28, color: scheme.primary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
