import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/profile_accessibility/domain/accessibility_settings.dart';
import '../providers/app_providers.dart';

/// Понятная и просторная верхняя шапка приложения:
/// * Не перегружена мелкими кнопками — заголовок всегда читается целиком.
/// * Крупная понятная кнопка «Экран / Шрифт» открывает панель быстрого переключения:
///   размера букв, режима «3 Кнопки», режима для слабовидящих и роли («Пациент / Близкий»).
class AccessibilityAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const AccessibilityAppBar({
    super.key,
    required this.title,
    this.showRoleBadge = true,
    this.extraActions = const [],
  });

  final String title;
  final bool showRoleBadge;
  final List<Widget> extraActions;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;

    return AppBar(
      toolbarHeight: 70,
      titleSpacing: 16,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        ...extraActions,
        if (showRoleBadge)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _RoleQuickSwitchButton(settings: settings),
          ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Semantics(
            button: true,
            label: 'Настроить размер текста и вид экрана. Текущий режим: ${settings.mode.title}.',
            excludeSemantics: true,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(52, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                backgroundColor: isHc ? scheme.surface : scheme.primary.withValues(alpha: 0.08),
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
                size: 20,
              ),
              label: Text(
                switch (settings.mode) {
                  InterfaceMode.standard => 'Вид',
                  InterfaceMode.highContrast => 'Крупно',
                  InterfaceMode.threeButtons => '3 Кнопки',
                },
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoleQuickSwitchButton extends ConsumerWidget {
  const _RoleQuickSwitchButton({required this.settings});

  final AccessibilitySettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCaregiver = settings.role == UserRole.caregiver;
    final isHc = settings.isHighContrast;

    return Semantics(
      button: true,
      label: 'Текущий режим: ${settings.role.title}. '
          'Нажмите, чтобы переключить между Пациентом и Родственником.',
      excludeSemantics: true,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          backgroundColor: isHc
              ? settings.palette.foreground
              : (isCaregiver ? const Color(0xFFE3F2FD) : const Color(0xFFE6F4F1)),
          foregroundColor: isHc
              ? settings.palette.background
              : (isCaregiver ? const Color(0xFF0A4D6E) : const Color(0xFF005246)),
        ),
        onPressed: () {
          final nextRole = isCaregiver ? UserRole.patient : UserRole.caregiver;
          ref.read(accessibilityProvider.notifier).setRole(nextRole);
          if (nextRole == UserRole.caregiver) {
            context.go('/caregiver');
          } else {
            context.go('/');
          }
        },
        icon: Icon(settings.role.icon, size: 19),
        label: Text(
          isCaregiver ? 'Опекун' : 'Пациент',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
    );
  }
}

/// Удобное окно быстрой настройки экрана: размер букв, режим из 3 кнопок и контрастные цвета.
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

          // Быстрый выбор размера текста в 1 клик
          const Text(
            'Размер текста на экране:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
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
                  selected: settings.textScale > 1.05 && settings.textScale <= 1.25,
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
