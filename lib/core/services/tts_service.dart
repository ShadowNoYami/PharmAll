import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../features/caregiver/domain/caregiver_request.dart';
import '../../features/smart_cart/domain/generic_matcher.dart';
import '../domain/models/drug.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Скорость речи голосового диктора (6 уровней от 0.8× до 2.0×).
enum TtsRatePreset {
  slow('0.8×', '0.8× Медленно', 'Размеренная речь', 0.48, 280),
  normal('1.0×', '1.0× Обычная', 'Стандартный темп чтения', 0.64, 200),
  brisk('1.25×', '1.25× Бодро', 'Живая естественная скорость', 0.76, 150),
  fast('1.5×', '1.5× Быстро', 'Ускоренное чтение экрана', 0.86, 120),
  veryFast('1.75×', '1.75× Очень быстро', 'Быстрый обзор страницы', 0.94, 96),
  max('2.0×', '2.0× Турбо', 'Максимальная скорость диктора', 1.00, 78);

  const TtsRatePreset(
    this.shortLabel,
    this.label,
    this.subtitle,
    this.engineRate,
    this.msPerWord,
  );

  final String shortLabel;
  final String label;
  final String subtitle;
  final double engineRate;
  final int msPerWord;

  double get speedMultiplier => switch (this) {
        TtsRatePreset.slow => 0.8,
        TtsRatePreset.normal => 1.0,
        TtsRatePreset.brisk => 1.25,
        TtsRatePreset.fast => 1.5,
        TtsRatePreset.veryFast => 1.75,
        TtsRatePreset.max => 2.0,
      };

  TtsRatePreset get next => switch (this) {
        TtsRatePreset.slow => TtsRatePreset.normal,
        TtsRatePreset.normal => TtsRatePreset.brisk,
        TtsRatePreset.brisk => TtsRatePreset.fast,
        TtsRatePreset.fast => TtsRatePreset.veryFast,
        TtsRatePreset.veryFast => TtsRatePreset.max,
        TtsRatePreset.max => TtsRatePreset.slow,
      };
}

/// Описание доступного системного или нейронного голоса TTS.
class TtsVoiceOption {
  const TtsVoiceOption({
    required this.name,
    required this.locale,
    required this.displayTitle,
    required this.isNeuralOrNatural,
    required this.qualityScore,
  });

  final String name;
  final String locale;
  final String displayTitle;
  final bool isNeuralOrNatural;
  final int qualityScore;
}

/// Подготовка текста для естественного, живого звучания без роботизированного чтения символов.
abstract final class TtsTextHumanizer {
  static String humanize(String input) {
    var text = input;

    // Убираем эмодзи и декоративные значки, которые синтезатор может называть вслух
    text = text.replaceAll(
      RegExp(
        r'[🔊🏥🚚💰⏰✓👤🏠❤️🎯🔍🛒🧭•·→]',
      ),
      ' ',
    );

    // Заменяем символы валюты и номеров на естественные слова
    text = text.replaceAll('₸', ' тенге ');
    text = text.replaceAll('№', ' номер ');

    // Расшифровываем медицинские и адресные сокращения для плавного чтения
    // (используем кириллические границы слов, так как \b в Dart работает только для ASCII)
    const lb = r'(?<![а-яёa-z0-9])';
    const rb = r'(?![а-яёa-z0-9])';
    final replacements = <RegExp, String>{
      RegExp('$lbмкг$rb', caseSensitive: false): 'микрограмм',
      RegExp('$lbмг$rb', caseSensitive: false): 'миллиграмм',
      RegExp('$lbмл$rb', caseSensitive: false): 'миллилитров',
      RegExp('$lbЕД$rb'): 'единиц',
      RegExp('$lbр/д$rb', caseSensitive: false): 'раза в день',
      RegExp('$lbуп\\.?$rb', caseSensitive: false): 'упаковок',
      RegExp('$lbтаб\\.?$rb', caseSensitive: false): 'таблетки',
      RegExp('$lbкапс\\.?$rb', caseSensitive: false): 'капсулы',
      RegExp('$lbпреп\\.?$rb', caseSensitive: false): 'препаратов',
      RegExp('$lbмин\\.?$rb', caseSensitive: false): 'минут',
      RegExp('$lbг\\.\\s*Алматы$rb', caseSensitive: false): 'город Алматы',
      RegExp('$lbГП\\s+номер\\s+', caseSensitive: false):
          'Городская поликлиника номер ',
      RegExp('$lbул\\.\\s*', caseSensitive: false): 'улица ',
      RegExp('$lbпр\\.\\s*', caseSensitive: false): 'проспект ',
      RegExp('$lbмкр\\.\\s*', caseSensitive: false): 'микрорайон ',
      RegExp('$lbкв\\.\\s*', caseSensitive: false): 'квартира ',
      RegExp('$lbМНН$rb'): 'действующее вещество',
      RegExp('$lbГОБМП$rb'): 'бесплатного лекарственного обеспечения',
      RegExp('$lbОСМС$rb'): 'медицинского страхования',
    };

    for (final entry in replacements.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }

    // Заменяем длинные тире и двоеточия на мягкие интонационные паузы
    text = text.replaceAll(RegExp(r'\s*[—–]\s*'), ', ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }
}

/// Состояние озвучки экрана (Text-to-Speech).
class TtsState {
  const TtsState({
    this.isSpeaking = false,
    this.isPaused = false,
    this.currentTitle = '',
    this.currentText = '',
    this.currentWord = '',
    this.progress = 0.0,
    this.ratePreset = TtsRatePreset.brisk,
    this.customSpeedMultiplier = 1.25,
    this.pitch = 1.03,
    this.autoReadPages = false,
    this.availableVoices = const [],
    this.selectedVoice,
  });

  final bool isSpeaking;
  final bool isPaused;
  final String currentTitle;
  final String currentText;
  final String currentWord;
  final double progress;
  final TtsRatePreset ratePreset;
  final double customSpeedMultiplier;
  final double pitch;

  /// Автоматически озвучивать краткую сводку при переходе на новый экран.
  final bool autoReadPages;

  /// Доступные русскоязычные голоса на устройстве (с приоритетом Neural / Natural).
  final List<TtsVoiceOption> availableVoices;
  final TtsVoiceOption? selectedVoice;

  bool get isActive => isSpeaking || isPaused;

  /// Вычисленная скорость для движка `FlutterTts` (от `0.45` до `1.0`).
  double get effectiveEngineRate {
    // Преобразуем множитель 0.8x..2.0x в диапазон движка 0.48..1.0
    final normalized = ((customSpeedMultiplier - 0.8) / (2.0 - 0.8)).clamp(0.0, 1.0);
    return (0.48 + normalized * 0.52).clamp(0.45, 1.0);
  }

  /// Интервал визуального бегунка слов в миллисекундах.
  int get effectiveMsPerWord {
    return (240 / customSpeedMultiplier).round().clamp(70, 320);
  }

  TtsState copyWith({
    bool? isSpeaking,
    bool? isPaused,
    String? currentTitle,
    String? currentText,
    String? currentWord,
    double? progress,
    TtsRatePreset? ratePreset,
    double? customSpeedMultiplier,
    double? pitch,
    bool? autoReadPages,
    List<TtsVoiceOption>? availableVoices,
    TtsVoiceOption? selectedVoice,
  }) =>
      TtsState(
        isSpeaking: isSpeaking ?? this.isSpeaking,
        isPaused: isPaused ?? this.isPaused,
        currentTitle: currentTitle ?? this.currentTitle,
        currentText: currentText ?? this.currentText,
        currentWord: currentWord ?? this.currentWord,
        progress: progress ?? this.progress,
        ratePreset: ratePreset ?? this.ratePreset,
        customSpeedMultiplier: customSpeedMultiplier ?? this.customSpeedMultiplier,
        pitch: pitch ?? this.pitch,
        autoReadPages: autoReadPages ?? this.autoReadPages,
        availableVoices: availableVoices ?? this.availableVoices,
        selectedVoice: selectedVoice ?? this.selectedVoice,
      );
}

/// Сервис полноценной голосовой озвучки страниц и карточек лекарств (`FlutterTts` + `SemanticsService`).
class TtsNotifier extends Notifier<TtsState> {
  FlutterTts? _tts;
  bool _engineReady = false;
  bool _isInternalStop = false;
  Timer? _fallbackProgressTimer;
  List<String> _words = const [];
  int _wordIndex = 0;
  int _speakGeneration = 0;

  @override
  TtsState build() {
    ref.onDispose(_disposeResources);
    return const TtsState();
  }

  void _disposeResources() {
    _speakGeneration++;
    _fallbackProgressTimer?.cancel();
    try {
      _tts?.stop();
    } catch (_) {}
  }

  Future<void> _ensureInitialized() async {
    if (_engineReady) return;
    try {
      final tts = FlutterTts();

      await tts.setLanguage('ru-RU');
      await tts.setVolume(1.0);
      await tts.setPitch(state.pitch);
      await tts.setSpeechRate(state.effectiveEngineRate);

      _tts = tts;
      _engineReady = true;

      // Подбираем наиболее живой и наименее синтетический голос (Neural / Natural / Online)
      await _discoverAndSelectBestVoice(tts);

      tts.setStartHandler(() {
        state = state.copyWith(isSpeaking: true, isPaused: false);
      });

      tts.setCompletionHandler(() {
        _fallbackProgressTimer?.cancel();
        state = state.copyWith(
          isSpeaking: false,
          isPaused: false,
          progress: 1.0,
          currentWord: '',
        );
      });

      tts.setCancelHandler(() {
        if (_isInternalStop) return;
        _fallbackProgressTimer?.cancel();
        state = state.copyWith(
          isSpeaking: false,
          isPaused: false,
          progress: 0.0,
          currentWord: '',
        );
      });

      tts.setPauseHandler(() {
        state = state.copyWith(isSpeaking: false, isPaused: true);
      });

      tts.setContinueHandler(() {
        state = state.copyWith(isSpeaking: true, isPaused: false);
      });

      tts.setProgressHandler((String text, int start, int end, String word) {
        final len = text.isEmpty ? 1 : text.length;
        final prog = (end / len).clamp(0.0, 1.0);
        state = state.copyWith(
          currentWord: word.trim(),
          progress: prog,
        );
      });

      tts.setErrorHandler((_) {
        // Если системный движок вернул ошибку — продолжаем визуальное сопровождение.
      });
    } catch (_) {
      // В тестовом окружении или без плагина используем таймер сопровождения.
      _tts = null;
      _engineReady = false;
    }
  }

  /// Поиск и автоматический выбор самого естественного (Neural / Natural / WaveNet) русского голоса.
  Future<void> _discoverAndSelectBestVoice(FlutterTts tts) async {
    try {
      final rawVoices = await tts.getVoices;
      if (rawVoices is! List) return;

      final options = <TtsVoiceOption>[];
      for (final item in rawVoices) {
        if (item is! Map) continue;
        final name = (item['name']?.toString() ?? '').trim();
        final locale = (item['locale']?.toString() ?? '').trim();
        if (name.isEmpty) continue;

        final lowerName = name.toLowerCase();
        final lowerLocale = locale.toLowerCase();

        final isRussian = lowerLocale.startsWith('ru') ||
            lowerName.contains('ru-ru') ||
            lowerName.contains('ru_ru') ||
            lowerName.contains('russian') ||
            lowerName.contains('русск') ||
            lowerName.contains('svetlana') ||
            lowerName.contains('dmitry') ||
            lowerName.contains('dariya') ||
            lowerName.contains('irina') ||
            lowerName.contains('pavel') ||
            lowerName.contains('milena') ||
            lowerName.contains('yuri') ||
            lowerName.contains('katya');

        if (!isRussian) continue;

        int score = 10;
        bool isNatural = false;

        if (lowerName.contains('natural') ||
            lowerName.contains('neural') ||
            lowerName.contains('wavenet') ||
            lowerName.contains('enhanced') ||
            lowerName.contains('premium')) {
          score += 100;
          isNatural = true;
        }
        if (lowerName.contains('online') ||
            lowerName.contains('network') ||
            lowerName.contains('cloud') ||
            lowerName.contains('multi')) {
          score += 60;
          isNatural = true;
        }
        if (lowerName.contains('svetlana') ||
            lowerName.contains('dmitry') ||
            lowerName.contains('dariya') ||
            lowerName.contains('milena') ||
            lowerName.contains('katya')) {
          score += 40;
        }
        if (lowerName.contains('google') || lowerName.contains('microsoft')) {
          score += 25;
        }
        if (lowerName.contains('compact') || lowerName.contains('espeak')) {
          score -= 30;
        }

        final readableTitle = _buildReadableVoiceTitle(name, isNatural);
        options.add(
          TtsVoiceOption(
            name: name,
            locale: locale.isEmpty ? 'ru-RU' : locale,
            displayTitle: readableTitle,
            isNeuralOrNatural: isNatural,
            qualityScore: score,
          ),
        );
      }

      if (options.isEmpty) return;
      options.sort((a, b) => b.qualityScore.compareTo(a.qualityScore));

      // Убираем дубликаты по имени
      final unique = <String, TtsVoiceOption>{};
      for (final opt in options) {
        unique.putIfAbsent(opt.name, () => opt);
      }
      final sortedList = unique.values.toList();
      final best = sortedList.first;

      await tts.setVoice({'name': best.name, 'locale': best.locale});
      state = state.copyWith(
        availableVoices: sortedList,
        selectedVoice: best,
      );
    } catch (_) {}
  }

  String _buildReadableVoiceTitle(String rawName, bool isNatural) {
    final lower = rawName.toLowerCase();
    String speaker = 'Русский голос';
    if (lower.contains('svetlana')) {
      speaker = 'Светлана (Мягкий женский)';
    } else if (lower.contains('dmitry')) {
      speaker = 'Дмитрий (Мужской)';
    } else if (lower.contains('dariya')) {
      speaker = 'Дарья (Женский)';
    } else if (lower.contains('irina')) {
      speaker = 'Ирина (Женский)';
    } else if (lower.contains('pavel')) {
      speaker = 'Павел (Мужской)';
    } else if (lower.contains('milena')) {
      speaker = 'Милена (Женский)';
    } else if (lower.contains('yuri')) {
      speaker = 'Юрий (Мужской)';
    } else if (lower.contains('katya')) {
      speaker = 'Екатерина (Женский)';
    } else if (lower.contains('google')) {
      speaker = 'Google Русский';
    }
    return isNatural ? '$speaker · Живой Neural' : speaker;
  }

  /// Озвучить произвольный текст с заголовком.
  Future<void> speak(
    String text, {
    String title = 'Озвучка страницы',
  }) async {
    final humanized = TtsTextHumanizer.humanize(text);
    if (humanized.isEmpty) return;

    final currentGen = ++_speakGeneration;
    _fallbackProgressTimer?.cancel();
    _isInternalStop = true;
    try {
      await _tts?.stop();
    } catch (_) {
    } finally {
      _isInternalStop = false;
    }

    if (currentGen != _speakGeneration) return;

    _words = humanized.split(' ').where((w) => w.isNotEmpty).toList();
    _wordIndex = 0;

    state = state.copyWith(
      isSpeaking: true,
      isPaused: false,
      currentTitle: title,
      currentText: humanized,
      currentWord: _words.isNotEmpty ? _words.first : '',
      progress: 0.0,
    );

    _startFallbackTicker();

    // Дублируем в системный экранный диктор (TalkBack / VoiceOver)
    try {
      SemanticsService.announce(humanized, TextDirection.ltr);
    } catch (_) {}

    await _ensureInitialized();
    if (currentGen != _speakGeneration || !state.isSpeaking) return;

    try {
      await _tts?.setPitch(state.pitch);
      await _tts?.setSpeechRate(state.effectiveEngineRate);
      await _tts?.speak(humanized);
    } catch (_) {}
  }

  void _startFallbackTicker() {
    _fallbackProgressTimer?.cancel();
    if (_words.isEmpty) return;

    final msPerWord = state.effectiveMsPerWord;

    _fallbackProgressTimer = Timer.periodic(
      Duration(milliseconds: msPerWord),
      (timer) {
        if (!state.isActive) {
          timer.cancel();
          return;
        }
        if (state.isPaused) return;

        if (_wordIndex < _words.length) {
          final word = _words[_wordIndex];
          final progress = ((_wordIndex + 1) / _words.length).clamp(0.0, 1.0);
          _wordIndex++;
          state = state.copyWith(
            currentWord: word,
            progress: progress,
          );
        } else {
          timer.cancel();
          state = state.copyWith(
            isSpeaking: false,
            isPaused: false,
            progress: 1.0,
            currentWord: '',
          );
        }
      },
    );
  }

  /// Переключить озвучку: если уже читается этот же раздел — остановить, иначе начать.
  Future<void> toggleSpeak(
    String text, {
    String title = 'Озвучка страницы',
  }) async {
    if (state.isActive && state.currentTitle == title) {
      await stop();
    } else {
      await speak(text, title: title);
    }
  }

  Future<void> pause() async {
    if (!state.isSpeaking) return;
    state = state.copyWith(isSpeaking: false, isPaused: true);
    try {
      await _tts?.pause();
    } catch (_) {}
  }

  Future<void> resume() async {
    if (!state.isPaused) return;
    if (_wordIndex >= _words.length) {
      _wordIndex = 0;
    }
    final remaining = _words.skip(_wordIndex).join(' ');
    if (remaining.isEmpty) {
      await stop();
      return;
    }
    state = state.copyWith(isSpeaking: true, isPaused: false);
    _startFallbackTicker();
    try {
      await _tts?.setSpeechRate(state.effectiveEngineRate);
      await _tts?.speak(remaining);
    } catch (_) {}
  }

  Future<void> stop() async {
    _speakGeneration++;
    _fallbackProgressTimer?.cancel();
    state = state.copyWith(
      isSpeaking: false,
      isPaused: false,
      currentWord: '',
      progress: 0.0,
    );
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  Future<void> setSpeechRate(TtsRatePreset preset) async {
    state = state.copyWith(
      ratePreset: preset,
      customSpeedMultiplier: preset.speedMultiplier,
    );
    await _applyLiveSpeedChange();
  }

  /// Плавная установка произвольной скорости чтения (от 0.8× до 2.0×).
  Future<void> setCustomSpeed(double multiplier) async {
    final clamped = multiplier.clamp(0.8, 2.0);
    TtsRatePreset closest = TtsRatePreset.brisk;
    double bestDiff = 999;
    for (final p in TtsRatePreset.values) {
      final diff = (p.speedMultiplier - clamped).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        closest = p;
      }
    }
    state = state.copyWith(
      ratePreset: closest,
      customSpeedMultiplier: clamped,
    );
    await _applyLiveSpeedChange();
  }

  Future<void> _applyLiveSpeedChange() async {
    try {
      await _tts?.setSpeechRate(state.effectiveEngineRate);
      // Если сейчас идёт озвучка — перезапускаем чтение с текущего слова на новой скорости!
      if (state.isSpeaking && _words.isNotEmpty && _wordIndex < _words.length) {
        final remaining = _words.skip(_wordIndex).join(' ');
        if (remaining.isNotEmpty) {
          await _tts?.speak(remaining);
        }
      }
    } catch (_) {}
    if (state.isSpeaking) {
      _startFallbackTicker();
    }
  }

  Future<void> cycleSpeechRate() async {
    await setSpeechRate(state.ratePreset.next);
  }

  Future<void> setPitch(double pitch) async {
    final clamped = pitch.clamp(0.85, 1.20);
    state = state.copyWith(pitch: clamped);
    try {
      await _tts?.setPitch(clamped);
    } catch (_) {}
  }

  Future<void> selectVoice(TtsVoiceOption voice) async {
    state = state.copyWith(selectedVoice: voice);
    try {
      await _tts?.setVoice({'name': voice.name, 'locale': voice.locale});
      if (state.isSpeaking && _words.isNotEmpty && _wordIndex < _words.length) {
        final remaining = _words.skip(_wordIndex).join(' ');
        if (remaining.isNotEmpty) {
          await _tts?.speak(remaining);
        }
      }
    } catch (_) {}
  }

  void toggleAutoReadPages(bool enabled) {
    state = state.copyWith(autoReadPages: enabled);
  }
}

final ttsProvider = NotifierProvider<TtsNotifier, TtsState>(TtsNotifier.new);

/// Генератор понятных голосовых сценариев озвучки для всех экранов приложения.
abstract final class PageVoiceoverBuilder {
  /// Определить заголовок и полный текст озвучки для текущего маршрута (`location`).
  static ({String title, String script}) buildForLocation(
    WidgetRef ref,
    String location,
  ) {
    final uri = Uri.tryParse(location);
    final path = uri?.path ?? '/';

    if (path.startsWith('/drug/')) {
      final id = path.replaceFirst('/drug/', '').trim();
      return buildDrugDetailScript(ref, id);
    }
    if (path.startsWith('/cart')) {
      return buildCartScript(ref);
    }
    if (path.startsWith('/checkout')) {
      return buildCheckoutScript(ref);
    }
    if (path.startsWith('/caregiver')) {
      return buildCaregiverScript(ref);
    }
    if (path.startsWith('/accessibility')) {
      return buildAccessibilityScript(ref);
    }

    final settings = ref.read(accessibilityProvider);
    if (settings.isThreeButtons) {
      return buildThreeButtonsHomeScript(ref);
    }
    return buildSearchCatalogScript(ref);
  }

  /// 1. Озвучка главного экрана поиска и каталога лекарств.
  static ({String title, String script}) buildSearchCatalogScript(WidgetRef ref) {
    final filter = ref.read(searchFilterProvider);
    final results = ref.read(searchResultsProvider);
    final market = ref.read(marketProvider);
    final cart = ref.read(cartProvider);
    final pricing = ref.read(activeOrderPricingProvider);
    final profile = ref.read(userProfileProvider);

    final parts = <String>[
      'Главный экран поиска лекарств Фармалл.',
      if (profile.isAuthenticated)
        'Подключён медицинский профиль Дамумед пациента ${profile.patient.name}.',
    ];

    if (filter.query.isNotEmpty) {
      parts.add('Поисковый запрос: ${filter.query}.');
    }
    if (filter.category != null) {
      parts.add('Категория: ${AppTheme.shortCategoryLabel(filter.category!)}.');
    }
    if (filter.onlyOtc) {
      parts.add('Фильтр: только препараты без рецепта.');
    }

    if (results.isEmpty) {
      parts.add(
        'Лекарства не найдены. Нажмите Показать все лекарства '
        'или воспользуйтесь Голосовым поиском и Сканером рецепта.',
      );
    } else {
      parts.add(
        'Доступно препаратов: ${results.length}. Основные позиции:',
      );
      final top = results.take(3).toList();
      for (var i = 0; i < top.length; i++) {
        final drug = top[i].drug;
        final minPrice = market.minPrice(drug.id);
        final priceText =
            minPrice != null ? 'от ${spokenTenge(minPrice)}' : 'нет в наличии';
        parts.add(
          '${i + 1}: ${drug.displayName}, ${drug.humanPurpose}, $priceText.',
        );
      }
    }

    if (cart.totalPacks > 0) {
      parts.add(
        'В корзине ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.total)}.',
      );
    }

    return (
      title: 'Экран: Поиск и каталог лекарств',
      script: parts.join(' '),
    );
  }

  /// 2. Озвучка упрощённого экрана «3 Кнопки» для пожилых людей.
  static ({String title, String script}) buildThreeButtonsHomeScript(WidgetRef ref) {
    final profile = ref.read(userProfileProvider);
    final cart = ref.read(cartProvider);
    final pricing = ref.read(activeOrderPricingProvider);

    final parts = <String>[
      'Здравствуйте, ${profile.patient.name}! Включён простой режим из трёх крупных кнопок.',
      'Первая кнопка сверху: Найти лекарство голосом, по фото рецепта или текстом.',
      'Вторая кнопка посередине: Повторить прошлый заказ в одно нажатие.',
      'Третья кнопка внизу: Помощь фармацевта или отправить корзину близкому ${profile.caregiver.name}.',
      if (cart.totalPacks > 0)
        'В корзине ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.total)}.',
    ];

    return (
      title: 'Экран: Простой режим (3 Кнопки)',
      script: parts.join(' '),
    );
  }

  /// 3. Полная озвучка страницы конкретного лекарства (`/drug/:id`).
  static ({String title, String script}) buildDrugDetailScript(
    WidgetRef ref,
    String drugId,
  ) {
    final market = ref.read(marketProvider);
    final drug = market.drugById(drugId);
    if (drug == null) {
      return (
        title: 'Страница лекарства',
        script: 'Лекарство не найдено. Вернитесь к списку препаратов.',
      );
    }
    return (
      title: 'Инструкция: ${drug.displayName}',
      script: buildFullDrugGuideText(drug, market: market),
    );
  }

  /// Сформировать подробный человекопонятный аудио-гид по препарату.
  static String buildFullDrugGuideText(
    Drug drug, {
    required dynamic market,
  }) {
    final minPrice = market.minPrice(drug.id) as int?;
    final genericMatch = GenericMatcher.findCheaperGeneric(drug, market);

    final parts = <String>[
      'Препарат ${drug.displayName}.',
      'Действующее вещество: ${drug.inn}. В упаковке ${drug.packSize} штук, производство ${drug.country}.',
      drug.isRx ? 'Отпускается по рецепту врача.' : 'Отпускается без рецепта.',
      'Назначение: ${drug.humanPurpose}.',
      if (drug.indications.isNotEmpty)
        'Помогает при: ${drug.indications.join(", ")}.',
      'Как действует: ${drug.humanWhatItDoes}',
      'Как принимать: ${drug.mealRelation.isNotEmpty ? "${drug.mealRelation}, " : ""}'
          '${drug.humanWhenToTake}. ${drug.humanHowToTake}',
      if (drug.warnings.isNotEmpty)
        'Важно помнить: ${drug.warnings.join(". ")}.',
      if (minPrice != null)
        'Лучшая цена в аптеках: от ${spokenTenge(minPrice)}.',
      if (genericMatch != null)
        'Доступен сертифицированный аналог ${genericMatch.generic.displayName} '
            'по цене от ${spokenTenge(genericMatch.genericMinPrice)}, '
            'экономия ${spokenTenge(genericMatch.unitSaving)}.',
    ];

    return parts.join(' ');
  }

  /// 4. Озвучка экрана «Умная корзина» (`/cart`).
  static ({String title, String script}) buildCartScript(WidgetRef ref) {
    final cart = ref.read(cartProvider);
    final market = ref.read(marketProvider);
    final scenario = ref.read(activeScenarioProvider);
    final pricing = ref.read(activeOrderPricingProvider);

    if (cart.items.isEmpty) {
      return (
        title: 'Экран: Корзина пуста',
        script:
            'В вашей корзине пока нет лекарств. Перейдите на главный экран, чтобы найти препараты.',
      );
    }

    final parts = <String>[
      'Умная корзина. Выбрано ${packsLabel(cart.totalPacks)}:',
    ];

    for (var i = 0; i < cart.items.length; i++) {
      final item = cart.items[i];
      final price = (market.minPrice(item.drug.id) ?? 0) * item.quantity;
      parts.add(
        '${i + 1}: ${item.drug.displayName}, ${item.quantity} упаковок, '
        '${item.drug.humanPurpose}, ${spokenTenge(price)}.',
      );
    }

    parts.add(
      'Способ сборки: ${scenario.type.title}, доставка около ${minutesLabel(scenario.etaMinutes)}.',
    );

    if (pricing.totalSavings > 0) {
      parts.add(
        'Общая экономия составила ${spokenTenge(pricing.totalSavings)}.',
      );
    }

    parts.add(
      'Итого к оплате: ${spokenTenge(pricing.payableNow)}.',
    );

    return (
      title: 'Экран: Умная корзина (${packsLabel(cart.totalPacks)})',
      script: parts.join(' '),
    );
  }

  /// 5. Озвучка экрана оформления заказа (`/checkout`).
  static ({String title, String script}) buildCheckoutScript(WidgetRef ref) {
    final profile = ref.read(userProfileProvider);
    final pricing = ref.read(activeOrderPricingProvider);
    final delivery = ref.read(inclusiveDeliveryProvider);
    final payment = ref.read(selectedPaymentMethodProvider);
    final completed = ref.read(lastCompletedOrderProvider);

    if (completed != null) {
      return (
        title: 'Заказ №${completed.orderNumber} оформлен',
        script:
            'Заказ номер ${completed.orderNumber} успешно принят! '
            'Сумма к оплате: ${spokenTenge(completed.pricing.payableNow)}. '
            'Способ оплаты: ${completed.paymentMethod.title}. '
            'Курьер доставит лекарства лично в руки по адресу ${completed.recipientAddress}.',
      );
    }

    final instructions = delivery.activeInstructions;
    final parts = <String>[
      'Экран оформления доставки лично в руки.',
      'Получатель: ${profile.patient.name}, адрес: ${profile.patient.address}.',
      if (instructions.isNotEmpty)
        'Инструкции для курьера: ${instructions.join(", ")}.',
      'Способ оплаты: ${payment.title}.',
      'Итого к оплате: ${spokenTenge(pricing.payableNow)}.',
    ];

    return (
      title: 'Экран: Доставка и оплата',
      script: parts.join(' '),
    );
  }

  /// 6. Озвучка экрана «Кабинет Опекуна» (`/caregiver`).
  static ({String title, String script}) buildCaregiverScript(WidgetRef ref) {
    final profile = ref.read(userProfileProvider);
    final cart = ref.read(cartProvider);
    final request = ref.read(caregiverRequestProvider);
    final pricing = ref.read(activeOrderPricingProvider);
    final interactions = CaregiverSafetyAnalyzer.analyzeInteractions(cart.items);

    final parts = <String>[
      'Кабинет Опекуна. Помощник ${profile.caregiver.name}, пациент ${profile.patient.name}.',
      'Заявка ${request.id}, статус: ${request.status.title}.',
      'В корзине ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.payableNow)}.',
      if (interactions.isEmpty)
        'Проверка безопасности: опасных лекарственных взаимодействий не обнаружено.'
      else
        'Внимание! Обнаружено предупреждений о совместимости: ${interactions.length}.',
    ];

    return (
      title: 'Экран: Кабинет Опекуна',
      script: parts.join(' '),
    );
  }

  /// 7. Озвучка экрана настроек доступности (`/accessibility`).
  static ({String title, String script}) buildAccessibilityScript(WidgetRef ref) {
    final settings = ref.read(accessibilityProvider);
    final tts = ref.read(ttsProvider);
    final profile = ref.read(userProfileProvider);
    final scalePct = (settings.effectiveTextScale * 100).round();

    final parts = <String>[
      'Экран настроек удобства, озвучки и аккаунта Дамумед.',
      'Аккаунт пациента: ${profile.patient.name}, поликлиника ${profile.patient.clinicName}.',
      'Режим экрана: ${settings.mode.title}, масштаб шрифта $scalePct процентов.',
      'Скорость голосовой озвучки: ${tts.ratePreset.label}.',
    ];

    return (
      title: 'Экран: Настройки удобства и озвучки',
      script: parts.join(' '),
    );
  }
}
