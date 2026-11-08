import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/utils/iin_validator.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../auth/presentation/damumed_auth_sheet.dart';
import '../domain/accessibility_settings.dart';

/// Экран настроек удобства, озвучки и аккаунта пациента (Damumed / ИИН):
/// * Полноценный вход и переключение профиля пациента через **Damumed ID** или **ИИН (12 цифр)**.
/// * Быстрый выбор вида приложения («Обычный», «Для слабовидящих», «3 большие кнопки»).
/// * Расширенное управление озвучкой страниц: 6 скоростей чтения (0.8×–2.0×), плавный ползунок,
///   выбор естественного нейроголоса и настройка мягкости тембра.
/// * Настройка размера букв в 1 нажатие + компенсация тремора рук.
class AccessibilitySettingsScreen extends ConsumerWidget {
  const AccessibilitySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final notifier = ref.read(accessibilityProvider.notifier);
    final tts = ref.watch(ttsProvider);
    final ttsNotifier = ref.read(ttsProvider.notifier);
    final profile = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Удобство, озвучка и аккаунт',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          // 1. Аккаунт пациента: Вход через Damumed или ИИН (eGov)
          const Text(
            'Аккаунт пациента (Damumed / ИИН):',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const DamumedAccountBanner(),
          const SizedBox(height: 16),

          // 2. Выбор режима интерфейса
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

          // 3. Расширенная голосовая озвучка страниц (TTS)
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.record_voice_over_rounded, size: 28),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Озвучка страниц голосом (диктор)',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tts.selectedVoice != null
                        ? 'Активный голос: ${tts.selectedVoice!.displayTitle}'
                        : 'Автоматический подбор живого русского голоса (Neural / Natural) с естественными паузами.',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      const Text(
                        'Скорость чтения:',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${tts.customSpeedMultiplier.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '')}× '
                        '(${tts.ratePreset.subtitle})',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in TtsRatePreset.values)
                        tts.ratePreset == preset
                            ? FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(88, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                onPressed: () => ttsNotifier.setSpeechRate(preset),
                                child: Text(
                                  preset.label,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              )
                            : OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(88, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                onPressed: () => ttsNotifier.setSpeechRate(preset),
                                child: Text(
                                  preset.label,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Slider(
                    value: tts.customSpeedMultiplier.clamp(0.8, 2.0),
                    min: 0.8,
                    max: 2.0,
                    divisions: 12,
                    label: '${tts.customSpeedMultiplier.toStringAsFixed(2)}×',
                    onChanged: ttsNotifier.setCustomSpeed,
                  ),

                  // Выбор голоса (если в системе установлено несколько русских голосов)
                  if (tts.availableVoices.length > 1) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Голос диктора:',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final voice in tts.availableVoices.take(4))
                          tts.selectedVoice?.name == voice.name
                              ? FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(88, 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  onPressed: () => ttsNotifier.selectVoice(voice),
                                  child: Text(
                                    voice.displayTitle,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                )
                              : OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(88, 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  onPressed: () => ttsNotifier.selectVoice(voice),
                                  child: Text(
                                    voice.displayTitle,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      const Text(
                        'Интонация и мягкость тембра:',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        tts.pitch < 0.98
                            ? 'Бархатный низкий'
                            : (tts.pitch > 1.07 ? 'Звонкий' : 'Естественный мягкий'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  Slider(
                    value: tts.pitch.clamp(0.85, 1.20),
                    min: 0.85,
                    max: 1.20,
                    divisions: 7,
                    onChanged: ttsNotifier.setPitch,
                  ),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Автоматически озвучивать экран при переходе',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    subtitle: const Text(
                      'Диктор сам прочитает краткую сводку при открытии Корзины, Каталога или Опекуна',
                    ),
                    value: tts.autoReadPages,
                    onChanged: ttsNotifier.toggleAutoReadPages,
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      final pageAudio =
                          PageVoiceoverBuilder.buildAccessibilityScript(ref);
                      ttsNotifier.toggleSpeak(
                        pageAudio.script,
                        title: pageAudio.title,
                      );
                    },
                    icon: Icon(
                      tts.isActive
                          ? Icons.stop_circle_rounded
                          : Icons.volume_up_rounded,
                    ),
                    label: Text(
                      tts.isActive
                          ? 'Остановить проверку озвучки'
                          : 'Проверить озвучку на выбранной скорости',
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. Размер букв и крупные кнопки
          const SizedBox(height: 14),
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => notifier.setTextScale(1.0),
                        child: const Text('Обычный'),
                      ),
                      OutlinedButton(
                        onPressed: () => notifier.setTextScale(1.2),
                        child: const Text('Крупный'),
                      ),
                      OutlinedButton(
                        onPressed: () => notifier.setTextScale(1.4),
                        child: const Text('Максимум'),
                      ),
                      OutlinedButton(
                        onPressed: () => notifier.setTextScale(2.0),
                        child: const Text('200%'),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.textScale.clamp(1.0, 2.0),
                    min: 1.0,
                    max: 2.0,
                    divisions: 10,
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
                      'Голосовые подсказки при действиях',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    subtitle: const Text(
                      'Озвучивать вслух добавление лекарств в корзину и смену режима',
                    ),
                    value: settings.voiceAnnouncementsEnabled,
                    onChanged: notifier.toggleVoiceAnnouncements,
                  ),
                ],
              ),
            ),
          ),

          // 5. Контрастная цветовая схема (для слабовидящих)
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

          // 6. Профиль пациента и связанного родственника
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Медицинский профиль и близкие:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '👤 Пациент: ${profile.patient.name} (ИИН ${IinValidator.format(profile.patient.iin)})\n'
                    '🏥 Поликлиника (Damumed): ${profile.patient.clinicName}\n'
                    '🩺 Участковый врач: ${profile.patient.doctorName}\n'
                    '🏠 Адрес доставки: ${profile.patient.address}\n'
                    '❤️ Помощник (родственник): ${profile.caregiver.title} (${profile.caregiver.phone})',
                    style: const TextStyle(fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => showDamumedAuthSheet(context),
                    icon: const Icon(Icons.switch_account_rounded),
                    label: const Text('Сменить аккаунт Damumed или войти по ИИН'),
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
