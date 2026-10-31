import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../domain/accessibility_settings.dart';

/// Экран настроек удобства и доступности:
/// * Без сложных технических терминов — всё написано понятным человеческим языком.
/// * Быстрый выбор вида приложения («Обычный», «Для слабовидящих», «3 большие кнопки»).
/// * Настройка размера букв в 1 нажатие + компенсация тремора рук + голосовые подсказки.
class AccessibilitySettingsScreen extends ConsumerWidget {
  const AccessibilitySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final notifier = ref.read(accessibilityProvider.notifier);
    final profile = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Удобство и размер букв',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          // 1. Выбор режима интерфейса
          const Text(
            'Выберите удобный вид экрана:',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          for (final mode in InterfaceMode.values) ...[
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: settings.mode == mode
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline,
                  width: settings.mode == mode ? 3.5 : 1.5,
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                leading: Icon(mode.icon, size: 34),
                title: Text(
                  mode.title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
                subtitle: Text(mode.subtitle),
                trailing: settings.mode == mode
                    ? const Icon(Icons.check_circle_rounded, size: 28)
                    : null,
                onTap: () {
                  notifier.setMode(mode);
                  if (mode == InterfaceMode.threeButtons) {
                    context.go('/');
                  }
                },
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 2. Размер букв и крупные кнопки
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Размер букв на экране: ${(settings.effectiveTextScale * 100).round()}%',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => notifier.setTextScale(1.0),
                          child: const Text('Обычный'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => notifier.setTextScale(1.2),
                          child: const Text('Крупный'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => notifier.setTextScale(1.4),
                          child: const Text('Максимум'),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.textScale,
                    min: 1.0,
                    max: 1.5,
                    divisions: 5,
                    label: '${(settings.textScale * 100).round()}%',
                    onChanged: notifier.setTextScale,
                  ),
                  const Divider(height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Защита от дрожания рук (очень крупные кнопки)',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    subtitle: const Text(
                      'Увеличивает расстояние между кнопками, чтобы не нажать случайно мимо',
                    ),
                    value: settings.tremorFilterEnabled,
                    onChanged: notifier.toggleTremorFilter,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Голосовые подсказки',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    subtitle: const Text(
                      'Озвучивать вслух добавление лекарств в корзину и инструкции',
                    ),
                    value: settings.voiceAnnouncementsEnabled,
                    onChanged: notifier.toggleVoiceAnnouncements,
                  ),
                ],
              ),
            ),
          ),

          // 3. Контрастная цветовая схема (для слабовидящих)
          const SizedBox(height: 16),
          const Text(
            'Контрастные цвета для слабовидящих:',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          for (final palette in HighContrastPalette.values) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: palette.background,
                  foregroundColor: palette.foreground,
                  minimumSize: const Size.fromHeight(64),
                  side: BorderSide(
                    color: palette.foreground,
                    width: settings.palette == palette ? 4.5 : 2,
                  ),
                ),
                onPressed: () => notifier.setPalette(palette),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${palette.title} — ${palette.subtitle}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: palette.foreground,
                        ),
                      ),
                    ),
                    if (settings.palette == palette)
                      Icon(Icons.check_circle_rounded, color: palette.foreground),
                  ],
                ),
              ),
            ),
          ],

          // 4. Профиль пациента и связанного родственника
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ваш профиль и близкие:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '👤 Пациент: ${profile.patient.name}\n'
                    '🏠 Адрес доставки: ${profile.patient.address}\n'
                    '❤️ Помощник (родственник): ${profile.caregiver.title} (${profile.caregiver.phone})',
                    style: const TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
