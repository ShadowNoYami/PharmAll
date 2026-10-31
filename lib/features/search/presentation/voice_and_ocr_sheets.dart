import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../domain/search_models.dart';

/// Модальное окно голосового поиска с крупной пульсирующей анимацией микрофона
/// и симуляцией распознавания речи в текст.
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
  VoiceSearchSample _selectedSample = kVoiceSearchSamples.first;
  String _streamingTranscript = '';
  bool _isListening = true;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    _startSimulatedRecognition(_selectedSample);
  }

  void _startSimulatedRecognition(VoiceSearchSample sample) {
    _typingTimer?.cancel();
    setState(() {
      _selectedSample = sample;
      _streamingTranscript = '';
      _isListening = true;
    });

    final words = sample.spokenPhrase.split(' ');
    var idx = 0;
    _typingTimer = Timer.periodic(const Duration(milliseconds: 220), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (idx < words.length) {
        setState(() {
          _streamingTranscript = words.take(idx + 1).join(' ');
        });
        idx++;
      } else {
        timer.cancel();
        setState(() => _isListening = false);
      }
    });
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
              IconButton(
                tooltip: 'Закрыть',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Пульсирующий микрофон
          Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = _isListening ? 1.0 + (_pulseController.value * 0.18) : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isHc ? scheme.onSurface : scheme.primary,
                      boxShadow: isHc
                          ? null
                          : [
                              BoxShadow(
                                color: scheme.primary.withValues(alpha: 0.35),
                                blurRadius: 28,
                                spreadRadius: 6,
                              ),
                            ],
                    ),
                    child: Icon(
                      _isListening ? Icons.mic_rounded : Icons.check_rounded,
                      size: 54,
                      color: isHc ? scheme.surface : Colors.white,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _isListening
                ? 'Слушаю вас... Произнесите название лекарства или симптом'
                : 'Речь распознана: «${_selectedSample.recognizedQuery}»',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outline, width: isHc ? 3 : 1.5),
            ),
            child: Text(
              _streamingTranscript.isEmpty ? '...' : _streamingTranscript,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Выберите голосовую демо-фразу для проверки:',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final sample in kVoiceSearchSamples) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                minimumSize: const Size.fromHeight(60),
              ),
              onPressed: () => _startSimulatedRecognition(sample),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sample.spokenPhrase,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    sample.hint,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            onPressed: () => Navigator.of(context).pop(_selectedSample.recognizedQuery),
            icon: const Icon(Icons.search_rounded),
            label: Text(
              'Искать «${_selectedSample.recognizedQuery}»',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

/// Модальное окно ИИ-сканера бумажных рецептов и упаковок таблеток (OCR).
/// Реализует рабочий демо-сценарий: распознавание 4 препаратов из фото рецепта
/// (включая защиту от ошибок OCR и подбор казахстанских дженериков) и автоматическое
/// добавление их в Умную корзину.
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

class _OcrScannerSheetState extends ConsumerState<_OcrScannerSheet> {
  OcrScanMode _mode = OcrScanMode.paperPrescription;
  bool _isScanning = false;
  OcrScanResult? _scanResult;

  @override
  void initState() {
    super.initState();
    _runScan(OcrScanMode.paperPrescription);
  }

  Future<void> _runScan(OcrScanMode mode) async {
    setState(() {
      _mode = mode;
      _isScanning = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    final market = ref.read(marketProvider);
    setState(() {
      _scanResult = OcrPrescriptionScanner.scanDemo(mode: mode, market: market);
      _isScanning = false;
    });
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
      minChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.document_scanner_rounded, size: 30),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'ИИ-сканер рецептов и упаковок (OCR)',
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
              const SizedBox(height: 12),

              // Переключатель: Бумажный рецепт (4 препарата) / Коробка таблеток
              Row(
                children: [
                  Expanded(
                    child: _ModeTabButton(
                      title: 'Бумажный рецепт (4 позиции)',
                      selected: _mode == OcrScanMode.paperPrescription,
                      onTap: () => _runScan(OcrScanMode.paperPrescription),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModeTabButton(
                      title: 'Коробка таблеток',
                      selected: _mode == OcrScanMode.medicineBox,
                      onTap: () => _runScan(OcrScanMode.medicineBox),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Видоискатель камеры с имитацией бланка рецепта
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isHc ? scheme.surface : const Color(0xFF10221F),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                    width: 3,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.camera_alt_rounded,
                          color: isHc ? scheme.onSurface : const Color(0xFF2DD4BF),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            scan?.documentHeader ?? 'Наведите камеру на бланк рецепта...',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isHc ? scheme.onSurface : Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_isScanning)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (scan != null)
                      for (final line in scan.recognizedLines)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '• ${line.rawLine}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isHc
                                  ? scheme.onSurface
                                  : Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (scan != null && !_isScanning) ...[
                Text(
                  'Распознано препаратов: ${scan.recognizedLines.length}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                for (final line in scan.recognizedLines) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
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
                          const SizedBox(height: 4),
                          Text(
                            'МНН: ${line.matchedDrug.inn} · '
                            'Оригинал от ${formatTenge(market.minPrice(line.matchedDrug.id) ?? 0)}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          if (line.cheaperGeneric != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Доступен сертифицированный аналог РК: '
                              '${line.cheaperGeneric!.displayName} от '
                              '${formatTenge(market.minPrice(line.cheaperGeneric!.id) ?? 0)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                  onPressed: () {
                    ref.read(cartProvider.notifier).addFromOcrScan(
                          scan,
                          preferGenerics: false,
                        );
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Все ${scan.recognizedLines.length} препарата из рецепта добавлены в Умную корзину!',
                        ),
                      ),
                    );
                    context.go('/cart');
                  },
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(
                    'Добавить все (${scan.recognizedLines.length}) в Умную корзину',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
                  onPressed: () {
                    ref.read(cartProvider.notifier).addFromOcrScan(
                          scan,
                          preferGenerics: true,
                        );
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Препараты добавлены сразу в виде доступных сертифицированных аналогов РК!',
                        ),
                      ),
                    );
                    context.go('/cart');
                  },
                  icon: const Icon(Icons.savings_outlined),
                  label: const Text(
                    'Добавить сразу выгодные аналоги (по МНН)',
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
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: onTap,
        child: Text(title, textAlign: TextAlign.center),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      onPressed: onTap,
      child: Text(title, textAlign: TextAlign.center),
    );
  }
}
