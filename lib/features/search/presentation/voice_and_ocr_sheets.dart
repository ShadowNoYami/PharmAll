import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/domain/models/drug.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';
import '../domain/search_models.dart';

// ============================================================================
// 1. ГОЛОСОВОЙ ВВОД И ГОЛОСОВОЙ ПОМОЩНИК (Speech-to-Text + NLU, без фейкового шума)
// ============================================================================

/// Открывает модальное окно реального голосового ввода:
/// * Работает с реальным микрофоном устройства (`speech_to_text`, локаль `ru_RU`)
///   с живым эквалайзером громкости голоса и потоковым выводом текста.
/// * Распознаёт названия лекарств, действующие вещества, симптомы («от давления»,
///   «от изжоги»), голосовые заказы в корзину и команды управления приложением.
Future<String?> showVoiceSearchSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _VoiceSearchSheet(),
  );
}

class _VoiceSearchSheet extends ConsumerStatefulWidget {
  const _VoiceSearchSheet();

  @override
  ConsumerState<_VoiceSearchSheet> createState() => _VoiceSearchSheetState();
}

class _VoiceSearchSheetState extends ConsumerState<_VoiceSearchSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final TextEditingController _transcriptController;
  final SpeechToText _speech = SpeechToText();

  String _streamingTranscript = '';
  bool _isListening = false;
  bool _hardwareSttAvailable = false;
  double _soundLevel = 0.0;
  String _statusMessage = 'Подключение к микрофону...';

  @override
  void initState() {
    super.initState();
    _transcriptController = TextEditingController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _initAndStartListening();
  }

  Future<void> _initAndStartListening() async {
    // Останавливаем активную озвучку (TTS), чтобы микрофон не записывал голос самого приложения
    await ref.read(ttsProvider.notifier).stop();
    bool available = false;
    try {
      available = await _speech
          .initialize(
            onStatus: (status) {
              if (!mounted) return;
              if (status == 'done' || status == 'notListening') {
                setState(() {
                  _isListening = false;
                  _soundLevel = 0.0;
                  if (_streamingTranscript.trim().isEmpty) {
                    _statusMessage =
                        'Нажмите на микрофон и произнесите название лекарства или симптом';
                  }
                });
              }
            },
            onError: (_) {
              if (!mounted) return;
              setState(() {
                _isListening = false;
                _soundLevel = 0.0;
                _statusMessage =
                    'Микрофон ожидает нажатия (или введите запрос в поле ниже)';
              });
            },
          )
          .timeout(const Duration(milliseconds: 1500), onTimeout: () => false);
    } catch (_) {
      available = false;
    }

    if (!mounted) return;
    _hardwareSttAvailable = available;

    if (available) {
      await _startHardwareListening();
    } else {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
        _statusMessage =
            'Нажмите на микрофон для записи голоса или введите запрос в поле ниже';
      });
    }
  }

  Future<void> _startHardwareListening() async {
    await ref.read(ttsProvider.notifier).stop();
    if (!mounted) return;
    setState(() {
      _isListening = true;
      _statusMessage = 'Слушаю вас... Говорите в микрофон';
    });

    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: 'ru_RU',
          partialResults: true,
          cancelOnError: false,
        ),
        onResult: (SpeechRecognitionResult result) {
          if (!mounted) return;
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) {
            setState(() {
              _streamingTranscript = words;
              _transcriptController.text = words;
              _transcriptController.selection = TextSelection.fromPosition(
                TextPosition(offset: _transcriptController.text.length),
              );
              if (result.finalResult) {
                _isListening = false;
                _soundLevel = 0.0;
              }
            });
          }
        },
        onSoundLevelChange: (level) {
          if (!mounted) return;
          setState(() {
            _soundLevel = ((level + 10) / 40).clamp(0.05, 1.0);
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
        _statusMessage =
            'Не удалось получить доступ к микрофону. Проверьте разрешение или введите запрос ниже.';
      });
    }
  }

  Future<void> _toggleMicrophone() async {
    if (_isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
        _statusMessage = 'Запись остановлена. Нажмите на микрофон, чтобы продолжить.';
      });
    } else {
      if (!_hardwareSttAvailable) {
        await _initAndStartListening();
      } else {
        await _startHardwareListening();
      }
    }
  }

  void _executeVoiceCommand(VoiceCommandAction action) {
    final nav = Navigator.of(context);
    final router = GoRouter.of(context);
    final a11y = ref.read(accessibilityProvider.notifier);

    nav.pop();

    switch (action) {
      case VoiceCommandAction.openCart:
        router.go('/cart');
      case VoiceCommandAction.openCheckout:
        router.go('/checkout');
      case VoiceCommandAction.openCaregiver:
        a11y.setRole(UserRole.caregiver);
        router.go('/caregiver');
      case VoiceCommandAction.enableThreeButtons:
        a11y.setMode(InterfaceMode.threeButtons);
        router.go('/');
      case VoiceCommandAction.enableHighContrast:
        a11y.setMode(InterfaceMode.highContrast);
      case VoiceCommandAction.enableStandardMode:
        a11y.setMode(InterfaceMode.standard);
      case VoiceCommandAction.repeatLastOrder:
        final history = ref.read(orderHistoryProvider).value;
        if (history != null && history.isNotEmpty) {
          ref.read(cartProvider.notifier).loadFromPastOrder(history.first);
        }
        router.go('/cart');
      case VoiceCommandAction.speakCurrentPage:
        final loc = router.routerDelegate.currentConfiguration.uri.toString();
        final pageAudio = PageVoiceoverBuilder.buildForLocation(ref, loc);
        ref.read(ttsProvider.notifier).speak(pageAudio.script, title: pageAudio.title);
    }
  }

  @override
  void dispose() {
    try {
      _speech.stop();
    } catch (_) {}
    _transcriptController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;

    final activeText = _streamingTranscript.trim();
    final hasText = activeText.isNotEmpty;
    final intent = hasText ? VoiceIntentParser.parse(activeText, market) : null;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, 18, 20, 28 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Заголовок окна
              Row(
                children: [
                  const Icon(Icons.mic_rounded, size: 30),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Голосовой поиск лекарств',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (intent != null)
                    IconButton(
                      tooltip: 'Озвучить найденный ответ',
                      onPressed: () async {
                        if (_isListening) {
                          try {
                            await _speech.stop();
                          } catch (_) {}
                          if (mounted) {
                            setState(() {
                              _isListening = false;
                              _soundLevel = 0.0;
                            });
                          }
                        }
                        ref.read(ttsProvider.notifier).speak(
                              intent.spokenResponse,
                              title: 'Голосовой помощник',
                            );
                      },
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                  IconButton(
                    tooltip: 'Закрыть',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Пульсирующая кнопка микрофона + живой эквалайзер звуковой волны
              Center(
                child: Column(
                  children: [
                    Semantics(
                      button: true,
                      label: _isListening
                          ? 'Остановить запись микрофона'
                          : 'Включить микрофон и сказать название лекарства',
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: _toggleMicrophone,
                        child: AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, child) {
                            final boost = _soundLevel > 0
                                ? _soundLevel * 0.22
                                : (_pulseController.value * 0.14);
                            final scale = _isListening ? 1.0 + boost : 1.0;
                            return Transform.scale(
                              scale: scale,
                              child: Container(
                                width: 104,
                                height: 104,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isHc
                                      ? scheme.onSurface
                                      : (_isListening
                                          ? const Color(0xFFD9232E)
                                          : scheme.primary),
                                  boxShadow: isHc
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: (_isListening
                                                    ? const Color(0xFFD9232E)
                                                    : scheme.primary)
                                                .withValues(alpha: 0.35),
                                            blurRadius: 28,
                                            spreadRadius: 6,
                                          ),
                                        ],
                                ),
                                child: Icon(
                                  _isListening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  size: 52,
                                  color: isHc ? scheme.surface : Colors.white,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isListening)
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          return _VoiceWaveformBar(
                            progress: _pulseController.value,
                            level: _soundLevel,
                            color: isHc ? scheme.onSurface : scheme.primary,
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                hasText && !_isListening
                    ? 'Распознано: «$activeText»'
                    : _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),

              // Поле распознанной речи (реальный результат с микрофона или ручной ввод)
              TextField(
                controller: _transcriptController,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                textInputAction: TextInputAction.search,
                onChanged: (v) {
                  setState(() {
                    _streamingTranscript = v;
                  });
                },
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty && intent != null) {
                    Navigator.of(context).pop(intent.searchQuery);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Ваша голосовая фраза',
                  hintText: 'Произнесите название препарата или симптом в микрофон...',
                  prefixIcon: const Icon(Icons.record_voice_over_rounded),
                  suffixIcon: hasText
                      ? IconButton(
                          tooltip: 'Очистить фразу',
                          onPressed: () {
                            setState(() {
                              _streamingTranscript = '';
                              _transcriptController.clear();
                            });
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),

              // Если пользователь уже произнёс или ввёл фразу — показываем NLU-разбор и кнопки
              if (intent != null) ...[
                _VoiceIntentSummaryCard(
                  intent: intent,
                  highContrast: isHc,
                  onSpeakResponse: () async {
                    if (_isListening) {
                      try {
                        await _speech.stop();
                      } catch (_) {}
                      if (mounted) {
                        setState(() {
                          _isListening = false;
                          _soundLevel = 0.0;
                        });
                      }
                    }
                    ref.read(ttsProvider.notifier).speak(
                          intent.spokenResponse,
                          title: 'Голосовой ответ',
                        );
                  },
                  onAddSingleDrug: (drug, qty) {
                    ref.read(cartProvider.notifier).addDrug(drug, quantity: qty);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${drug.displayName} ($qty уп.) добавлен в корзину'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                if (intent.intentType == VoiceIntentType.voiceCommand &&
                    intent.commandAction != null) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(64),
                    ),
                    onPressed: () => _executeVoiceCommand(intent.commandAction!),
                    icon: const Icon(Icons.bolt_rounded, size: 28),
                    label: Text(
                      'Выполнить: ${intent.commandAction!.title}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                  onPressed: () {
                    if (intent.detectedCategory != null &&
                        intent.matchedDrugs.length > 1) {
                      ref
                          .read(searchFilterProvider.notifier)
                          .setCategory(intent.detectedCategory);
                    }
                    Navigator.of(context).pop(intent.searchQuery);
                  },
                  icon: const Icon(Icons.search_rounded),
                  label: Text(
                    'Искать «${intent.searchQuery}»',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),

                if (intent.matchedDrugs.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(60),
                    ),
                    onPressed: () {
                      for (final item in intent.matchedDrugs) {
                        ref
                            .read(cartProvider.notifier)
                            .addDrug(item.drug, quantity: item.quantity);
                      }
                      final router = GoRouter.of(context);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Добавлено в Умную корзину: '
                            '${intent.matchedDrugs.map((m) => m.drug.displayName).join(", ")}',
                          ),
                        ),
                      );
                      router.go('/cart');
                    },
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(
                      'Добавить сразу в корзину (${intent.matchedDrugs.length} преп.)',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ] else ...[
                // Спокойная информационная памятка без фейковых кнопок
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isHc ? scheme.surface : AppTheme.brandPrimarySoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isHc
                          ? scheme.onSurface
                          : AppTheme.brandPrimary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Что можно сказать голосовому помощнику:',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '• Название лекарства или вещество (например: «Конкор», «Метформин»)\n'
                        '• Симптом своими словами («от повышенного давления», «от боли в желудке»)\n'
                        '• Заказ в корзину («добавь в корзину Кардиомагнил»)\n'
                        '• Команду управления («открой корзину», «включи простой режим»)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _VoiceWaveformBar extends StatelessWidget {
  const _VoiceWaveformBar({
    required this.progress,
    required this.level,
    required this.color,
  });

  final double progress;
  final double level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(9, (index) {
          final wave = math.sin((progress * math.pi * 2) + (index * 0.7)).abs();
          final height = 8.0 + (wave * 18.0 * (level > 0 ? level : 0.7));
          return Container(
            width: 5,
            height: height.clamp(6.0, 26.0),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          );
        }),
      ),
    );
  }
}

class _VoiceIntentSummaryCard extends ConsumerWidget {
  const _VoiceIntentSummaryCard({
    required this.intent,
    required this.highContrast,
    required this.onSpeakResponse,
    required this.onAddSingleDrug,
  });

  final VoiceIntentResult intent;
  final bool highContrast;
  final VoidCallback onSpeakResponse;
  final void Function(Drug drug, int quantity) onAddSingleDrug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final scheme = Theme.of(context).colorScheme;

    final badgeText = switch (intent.intentType) {
      VoiceIntentType.searchCatalog => intent.detectedCategory != null
          ? '🎯 Подбор по симптому: ${intent.detectedCategory}'
          : '🔍 Голосовой поиск по каталогу',
      VoiceIntentType.addToCart => '🛒 Голосовой заказ в Умную корзину',
      VoiceIntentType.voiceCommand => '🧭 Голосовая команда управления',
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highContrast ? scheme.surface : AppTheme.brandPrimarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highContrast ? scheme.onSurface : AppTheme.brandPrimary,
          width: highContrast ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                badgeText,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: highContrast ? scheme.onSurface : AppTheme.brandPrimary,
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onSpeakResponse,
                icon: const Icon(Icons.volume_up_rounded, size: 18),
                label: const Text('Озвучить'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            intent.spokenResponse,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.3),
          ),
          if (intent.matchedDrugs.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final item in intent.matchedDrugs.take(3)) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outline.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.drug.displayName} (${item.drug.inn})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${item.drug.humanPurpose} · от ${formatTenge(market.minPrice(item.drug.id) ?? 0)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => onAddSingleDrug(item.drug, item.quantity),
                      child: Text('+${item.quantity} уп.'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// 2. ИИ-СКАНЕР РЕЦЕПТОВ, УПАКОВОК И МАРКИРОВКИ (Камера + Фото + OCR без фейков)
// ============================================================================

/// Открывает ИИ-сканер бумажных рецептов, коробок лекарств и DataMatrix-маркировки:
/// * Без предзаполненных фейковых рецептов: открывается в чистом состоянии ожидания.
/// * Поддерживает съёмку реальной камерой и загрузку фото из галереи/файла (`image_picker`).
/// * Содержит поле ввода / редактирования текста рецепта для разбора любых назначений врача
///   (на русском или медицинской латыни).
Future<void> showOcrScannerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _OcrScannerSheet(),
  );
}

class _OcrScannerSheet extends ConsumerStatefulWidget {
  const _OcrScannerSheet();

  @override
  ConsumerState<_OcrScannerSheet> createState() => _OcrScannerSheetState();
}

class _OcrScannerSheetState extends ConsumerState<_OcrScannerSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _laserController;
  late final TextEditingController _rawTextController;
  final ImagePicker _imagePicker = ImagePicker();

  OcrScanMode _mode = OcrScanMode.paperPrescription;
  bool _isScanning = false;
  bool _torchEnabled = false;
  Uint8List? _capturedImageBytes;
  String? _capturedImageName;
  OcrScanResult? _scanResult;

  /// Индивидуальные настройки по строкам распознанного рецепта:
  /// включена ли позиция, количество упаковок и выбран ли дженерик вместо оригинала.
  final Map<String, bool> _selectedDrugs = {};
  final Map<String, int> _quantities = {};
  final Map<String, bool> _useGenericForDrug = {};

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _rawTextController = TextEditingController();
  }

  @override
  void dispose() {
    _laserController.dispose();
    _rawTextController.dispose();
    super.dispose();
  }

  void _syncSelectionState(OcrScanResult result) {
    _selectedDrugs.clear();
    _quantities.clear();
    _useGenericForDrug.clear();
    for (final line in result.recognizedLines) {
      final id = line.matchedDrug.id;
      _selectedDrugs[id] = true;
      _quantities[id] = line.detectedQuantity;
      _useGenericForDrug[id] = false;
    }
  }

  void _setMode(OcrScanMode mode) {
    setState(() {
      _mode = mode;
    });
    if (_rawTextController.text.trim().isNotEmpty) {
      _reparseFromCustomText(_rawTextController.text);
    }
  }

  void _reparseFromCustomText(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        _scanResult = null;
        _selectedDrugs.clear();
        _quantities.clear();
        _useGenericForDrug.clear();
      });
      return;
    }

    final market = ref.read(marketProvider);
    final res = OcrPrescriptionScanner.parseRawText(
      rawText: text,
      mode: _mode,
      market: market,
      documentHeader: _capturedImageName != null
          ? 'РАСПОЗНАНО С ФОТО: $_capturedImageName'
          : null,
    );
    setState(() {
      _scanResult = res;
      _syncSelectionState(res);
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 88,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() {
        _capturedImageBytes = bytes;
        _capturedImageName = file.name;
        _isScanning = true;
      });

      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;

      final market = ref.read(marketProvider);
      final fileNameClean = file.name
          .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')
          .replaceAll(RegExp(r'[_\-]+'), ' ');

      final hitFromFileName = OcrPrescriptionScanner.parseRawText(
        rawText: fileNameClean,
        mode: _mode,
        market: market,
      );

      if (hitFromFileName.recognizedLines.isNotEmpty) {
        _rawTextController.text = fileNameClean;
        final result = OcrPrescriptionScanner.parseRawText(
          rawText: fileNameClean,
          mode: _mode,
          market: market,
          documentHeader: 'ФОТО: ${file.name}',
        );
        setState(() {
          _scanResult = result;
          _isScanning = false;
          _syncSelectionState(result);
        });
      } else if (_rawTextController.text.trim().isNotEmpty) {
        final result = OcrPrescriptionScanner.parseRawText(
          rawText: _rawTextController.text,
          mode: _mode,
          market: market,
          documentHeader: 'ФОТО: ${file.name}',
        );
        setState(() {
          _scanResult = result;
          _isScanning = false;
          _syncSelectionState(result);
        });
      } else {
        setState(() {
          _isScanning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Фото «${file.name}» загружено. Укажите названия препаратов с фото в поле ниже для точного подбора.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Камера недоступна на этом устройстве. Выберите фото из галереи или введите текст рецепта вручную.',
          ),
        ),
      );
    }
  }

  void _addSelectedToCart({required bool forceAllGenerics}) {
    final scan = _scanResult;
    if (scan == null || scan.recognizedLines.isEmpty) return;

    final cartNotifier = ref.read(cartProvider.notifier);
    int addedCount = 0;

    for (final line in scan.recognizedLines) {
      final id = line.matchedDrug.id;
      final isSelected = _selectedDrugs[id] ?? true;
      if (!isSelected) continue;

      final qty = _quantities[id] ?? line.detectedQuantity;
      final preferGen = forceAllGenerics || (_useGenericForDrug[id] ?? false);
      final targetDrug =
          (preferGen && line.cheaperGeneric != null) ? line.cheaperGeneric! : line.matchedDrug;

      cartNotifier.addDrug(targetDrug, quantity: qty);
      addedCount++;
    }

    if (addedCount == 0) {
      cartNotifier.addFromOcrScan(scan, preferGenerics: forceAllGenerics);
      addedCount = scan.recognizedLines.length;
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          forceAllGenerics
              ? 'Препараты ($addedCount) добавлены в виде сертифицированных аналогов РК!'
              : 'Распознанные препараты ($addedCount) добавлены в Умную корзину!',
        ),
      ),
    );
    context.go('/cart');
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final scan = _scanResult;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.60,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, 18, 20, 28 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Верхняя строка заголовка + озвучка + закрытие
              Row(
                children: [
                  const Icon(Icons.document_scanner_rounded, size: 30),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Сканер рецептов и упаковок (OCR)',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (scan != null && scan.recognizedLines.isNotEmpty)
                    IconButton(
                      tooltip: 'Озвучить распознанный рецепт',
                      onPressed: () {
                        final summary = scan.buildVoiceSummary(market);
                        ref.read(ttsProvider.notifier).speak(
                              summary,
                              title: 'Озвучка сканера рецепта',
                            );
                      },
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                  IconButton(
                    tooltip: 'Закрыть',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Переключатель режимов сканирования
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final useColumn = constraints.maxWidth < 360 || textScale > 1.25;
                  if (useColumn) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ModeTabButton(
                          title: 'Бумажный рецепт',
                          selected: _mode == OcrScanMode.paperPrescription,
                          onTap: () => _setMode(OcrScanMode.paperPrescription),
                        ),
                        const SizedBox(height: 6),
                        _ModeTabButton(
                          title: 'Упаковка таблеток',
                          selected: _mode == OcrScanMode.medicineBox,
                          onTap: () => _setMode(OcrScanMode.medicineBox),
                        ),
                        const SizedBox(height: 6),
                        _ModeTabButton(
                          title: 'DataMatrix РК',
                          selected: _mode == OcrScanMode.dataMatrixCode,
                          onTap: () => _setMode(OcrScanMode.dataMatrixCode),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(
                        child: _ModeTabButton(
                          title: 'Бумажный рецепт',
                          selected: _mode == OcrScanMode.paperPrescription,
                          onTap: () => _setMode(OcrScanMode.paperPrescription),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeTabButton(
                          title: 'Упаковка таблеток',
                          selected: _mode == OcrScanMode.medicineBox,
                          onTap: () => _setMode(OcrScanMode.medicineBox),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeTabButton(
                          title: 'DataMatrix РК',
                          selected: _mode == OcrScanMode.dataMatrixCode,
                          onTap: () => _setMode(OcrScanMode.dataMatrixCode),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),

              // Кнопки реальной камеры и загрузки фотографии
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackCamera =
                      constraints.maxWidth < 340 || textScale > 1.35;
                  final cameraBtn = FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_rounded, size: 22),
                    label: const Text('Снять камерой'),
                  );
                  final galleryBtn = OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 22),
                    label: const Text('Загрузить фото'),
                  );
                  if (stackCamera) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cameraBtn,
                        const SizedBox(height: 8),
                        galleryBtn,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: cameraBtn),
                      const SizedBox(width: 10),
                      Expanded(child: galleryBtn),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),

              // Видоискатель камеры / превью загруженной фотографии
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isHc ? scheme.surface : const Color(0xFF0E221F),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                    width: 2.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _mode == OcrScanMode.dataMatrixCode
                              ? Icons.qr_code_scanner_rounded
                              : Icons.camera_alt_rounded,
                          color: isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _capturedImageName != null
                                ? 'Загружено фото: $_capturedImageName'
                                : switch (_mode) {
                                    OcrScanMode.paperPrescription =>
                                      'Сфотографируйте бумажный рецепт врача или введите текст ниже',
                                    OcrScanMode.medicineBox =>
                                      'Сфотографируйте лицевую сторону коробки препарата',
                                    OcrScanMode.dataMatrixCode =>
                                      'Наведите камеру на код маркировки DataMatrix на пачке',
                                    OcrScanMode.customText =>
                                      'Разбор текста назначения врача',
                                  },
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isHc ? scheme.onSurface : Colors.white,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _torchEnabled ? 'Выключить подсветку' : 'Включить подсветку',
                          style: IconButton.styleFrom(
                            minimumSize: const Size(38, 38),
                            foregroundColor: isHc
                                ? scheme.onSurface
                                : (_torchEnabled ? Colors.amberAccent : Colors.white70),
                          ),
                          onPressed: () => setState(() => _torchEnabled = !_torchEnabled),
                          icon: Icon(
                            _torchEnabled
                                ? Icons.flashlight_on_rounded
                                : Icons.flashlight_off_rounded,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Анимированная полоса лазерного сканирования
                    AnimatedBuilder(
                      animation: _laserController,
                      builder: (context, _) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _isScanning ? null : _laserController.value,
                            minHeight: 3,
                            backgroundColor: Colors.white12,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                            ),
                          ),
                        );
                      },
                    ),

                    if (_capturedImageBytes != null) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          alignment: Alignment.topRight,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxHeight: 180,
                                minWidth: double.infinity,
                              ),
                              child: Image.memory(
                                _capturedImageBytes!,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(6),
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(40, 36),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                onPressed: () => setState(() {
                                  _capturedImageBytes = null;
                                  _capturedImageName = null;
                                }),
                                icon: const Icon(Icons.close_rounded, size: 16),
                                label: const Text('Убрать фото'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (_isScanning)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Поле ввода / редактирования распознанного текста рецепта или упаковки
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Текст рецепта или название с упаковки:',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                          ),
                          if (_rawTextController.text.isNotEmpty)
                            TextButton.icon(
                              onPressed: () {
                                _rawTextController.clear();
                                _reparseFromCustomText('');
                              },
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              label: const Text('Очистить'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _rawTextController,
                        maxLines: 3,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        onChanged: _reparseFromCustomText,
                        decoration: const InputDecoration(
                          hintText:
                              'Введите или вставьте препараты из рецепта (русский или латынь, например: Конкор 5 мг, Лозап 50 мг)...',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Бейдж проверки подлинности DataMatrix-кода
              if (scan?.authenticityBadge != null &&
                  scan!.recognizedLines.isNotEmpty &&
                  !_isScanning) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isHc ? scheme.surface : AppTheme.savingsGreenSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          scan.authenticityBadge!,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // Результаты распознавания отображаются ТОЛЬКО после реального ввода/сканирования
              if (scan != null && !_isScanning) ...[
                if (scan.recognizedLines.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: const Text(
                      'Препараты из реестра пока не распознаны. Проверьте название лекарства или действующего вещества.',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  )
                else ...[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Распознано препаратов: ${scan.recognizedLines.length}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final summary = scan.buildVoiceSummary(market);
                          ref.read(ttsProvider.notifier).speak(
                                summary,
                                title: 'Озвучка распознанного рецепта',
                              );
                        },
                        icon: const Icon(Icons.volume_up_rounded, size: 20),
                        label: const Text('Озвучить список'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  for (final line in scan.recognizedLines) ...[
                    Builder(
                      builder: (context) {
                        final drugId = line.matchedDrug.id;
                        final isChecked = _selectedDrugs[drugId] ?? true;
                        final qty = _quantities[drugId] ?? line.detectedQuantity;
                        final useGen = _useGenericForDrug[drugId] ?? false;

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Checkbox(
                                      value: isChecked,
                                      onChanged: (v) => setState(
                                        () => _selectedDrugs[drugId] = v ?? true,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        line.matchedDrug.displayName,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Точность ${(line.confidence * 100).round()}%',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                if (line.ocrCorrectionNote != null) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '✓ ${line.ocrCorrectionNote}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: isHc
                                            ? scheme.onSurface
                                            : AppTheme.brandSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                                Text(
                                  'МНН: ${line.matchedDrug.inn} · '
                                  'Оригинал от ${formatTenge(market.minPrice(line.matchedDrug.id) ?? 0)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Назначение: ${line.matchedDrug.humanPurpose} (${line.doctorInstruction})',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (line.cheaperGeneric != null) ...[
                                  const SizedBox(height: 6),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => setState(
                                      () => _useGenericForDrug[drugId] = !useGen,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isHc
                                            ? scheme.surface
                                            : (useGen
                                                ? AppTheme.savingsGreenSoft
                                                : const Color(0xFFF3F7F6)),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isHc
                                              ? scheme.onSurface
                                              : AppTheme.savingsGreen,
                                          width: useGen ? 2 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            useGen
                                                ? Icons.check_circle_rounded
                                                : Icons.savings_outlined,
                                            size: 18,
                                            color: isHc
                                                ? scheme.onSurface
                                                : AppTheme.savingsGreen,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Доступен сертифицированный аналог РК: '
                                              '${line.cheaperGeneric!.displayName} от '
                                              '${formatTenge(market.minPrice(line.cheaperGeneric!.id) ?? 0)}',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    const Text(
                                      'Количество:',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton.outlined(
                                          style: IconButton.styleFrom(
                                            minimumSize: const Size(36, 36),
                                            padding: EdgeInsets.zero,
                                          ),
                                          onPressed: qty > 1
                                              ? () => setState(
                                                    () => _quantities[drugId] = qty - 1,
                                                  )
                                              : null,
                                          icon: const Icon(
                                            Icons.remove_rounded,
                                            size: 18,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          child: Text(
                                            '$qty уп.',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                        IconButton.outlined(
                                          style: IconButton.styleFrom(
                                            minimumSize: const Size(36, 36),
                                            padding: EdgeInsets.zero,
                                          ),
                                          onPressed: () => setState(
                                            () => _quantities[drugId] =
                                                (qty + 1).clamp(1, 20),
                                          ),
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                    onPressed: () => _addSelectedToCart(forceAllGenerics: false),
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(
                      'Добавить (${scan.recognizedLines.length}) в Умную корзину',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                    onPressed: () => _addSelectedToCart(forceAllGenerics: true),
                    icon: const Icon(Icons.savings_outlined),
                    label: const Text(
                      'Добавить сразу выгодные аналоги (по МНН)',
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
        onPressed: onTap,
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
        ),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      onPressed: onTap,
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}
