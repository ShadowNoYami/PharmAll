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

/// Скорость речи голосового диктора (озвучки страниц).
enum TtsRatePreset {
  slow('0.8× Медленно', 'Размеренная речь для пожилых людей', 0.40),
  normal('1.0× Обычная', 'Стандартная скорость чтения', 0.50),
  fast('1.2× Быстро', 'Ускоренное чтение для опытных пользователей', 0.62);

  const TtsRatePreset(this.label, this.subtitle, this.engineRate);

  final String label;
  final String subtitle;
  final double engineRate;

  TtsRatePreset get next => switch (this) {
        TtsRatePreset.slow => TtsRatePreset.normal,
        TtsRatePreset.normal => TtsRatePreset.fast,
        TtsRatePreset.fast => TtsRatePreset.slow,
      };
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
    this.ratePreset = TtsRatePreset.normal,
    this.autoReadPages = false,
  });

  final bool isSpeaking;
  final bool isPaused;
  final String currentTitle;
  final String currentText;
  final String currentWord;
  final double progress;
  final TtsRatePreset ratePreset;

  /// Автоматически озвучивать краткую сводку при переходе на новый экран.
  final bool autoReadPages;

  bool get isActive => isSpeaking || isPaused;

  TtsState copyWith({
    bool? isSpeaking,
    bool? isPaused,
    String? currentTitle,
    String? currentText,
    String? currentWord,
    double? progress,
    TtsRatePreset? ratePreset,
    bool? autoReadPages,
  }) =>
      TtsState(
        isSpeaking: isSpeaking ?? this.isSpeaking,
        isPaused: isPaused ?? this.isPaused,
        currentTitle: currentTitle ?? this.currentTitle,
        currentText: currentText ?? this.currentText,
        currentWord: currentWord ?? this.currentWord,
        progress: progress ?? this.progress,
        ratePreset: ratePreset ?? this.ratePreset,
        autoReadPages: autoReadPages ?? this.autoReadPages,
      );
}

/// Сервис полноценной голосовой озвучки страниц и карточек лекарств (`FlutterTts` + `SemanticsService`).
class TtsNotifier extends Notifier<TtsState> {
  FlutterTts? _tts;
  bool _engineReady = false;
  Timer? _fallbackProgressTimer;
  List<String> _words = const [];
  int _wordIndex = 0;

  @override
  TtsState build() {
    ref.onDispose(_disposeResources);
    return const TtsState();
  }

  void _disposeResources() {
    _fallbackProgressTimer?.cancel();
    try {
      _tts?.stop();
    } catch (_) {}
  }

  Future<void> _ensureInitialized() async {
    if (_engineReady) return;
    try {
      final tts = FlutterTts();
      _tts = tts;

      await tts.setLanguage('ru-RU');
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);
      await tts.setSpeechRate(state.ratePreset.engineRate);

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

      _engineReady = true;
    } catch (_) {
      // В тестовом окружении или без плагина используем таймер сопровождения.
      _engineReady = false;
    }
  }

  /// Озвучить произвольный текст с заголовком.
  Future<void> speak(
    String text, {
    String title = 'Озвучка страницы',
  }) async {
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return;

    _fallbackProgressTimer?.cancel();
    try {
      await _tts?.stop();
    } catch (_) {}

    _words = cleaned.split(' ').where((w) => w.isNotEmpty).toList();
    _wordIndex = 0;

    state = state.copyWith(
      isSpeaking: true,
      isPaused: false,
      currentTitle: title,
      currentText: cleaned,
      currentWord: _words.isNotEmpty ? _words.first : '',
      progress: 0.0,
    );

    // Дублируем в системный экранный диктор (TalkBack / VoiceOver)
    try {
      SemanticsService.announce(cleaned, TextDirection.ltr);
    } catch (_) {}

    await _ensureInitialized();
    try {
      await _tts?.setSpeechRate(state.ratePreset.engineRate);
      await _tts?.speak(cleaned);
    } catch (_) {}

    _startFallbackTicker();
  }

  void _startFallbackTicker() {
    _fallbackProgressTimer?.cancel();
    if (_words.isEmpty) return;

    final msPerWord = switch (state.ratePreset) {
      TtsRatePreset.slow => 380,
      TtsRatePreset.normal => 290,
      TtsRatePreset.fast => 220,
    };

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
    final remaining = _words.skip(_wordIndex).join(' ');
    state = state.copyWith(isSpeaking: true, isPaused: false);
    try {
      if (remaining.isNotEmpty) {
        await _tts?.speak(remaining);
      }
    } catch (_) {}
  }

  Future<void> stop() async {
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
    state = state.copyWith(ratePreset: preset);
    try {
      await _tts?.setSpeechRate(preset.engineRate);
    } catch (_) {}
    if (state.isSpeaking) {
      _startFallbackTicker();
    }
  }

  Future<void> cycleSpeechRate() async {
    await setSpeechRate(state.ratePreset.next);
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

    final parts = <String>[
      'Вы на главном экране поиска лекарств Фармалл.',
    ];

    if (filter.query.isNotEmpty) {
      parts.add('Текущий поисковый запрос: ${filter.query}.');
    }
    if (filter.category != null) {
      parts.add('Выбрана категория: ${AppTheme.shortCategoryLabel(filter.category!)}.');
    }
    if (filter.onlyOtc) {
      parts.add('Включён фильтр: только лекарства без рецепта врача.');
    }

    if (results.isEmpty) {
      parts.add(
        'По вашему запросу лекарства не найдены. Нажмите кнопку Сбросить фильтр '
        'или воспользуйтесь Голосовым поиском и Сканером рецепта.',
      );
    } else {
      parts.add(
        'Найдено препаратов: ${results.length}. Перечисляю основные позиции:',
      );
      final top = results.take(3).toList();
      for (var i = 0; i < top.length; i++) {
        final drug = top[i].drug;
        final minPrice = market.minPrice(drug.id);
        final priceText = minPrice != null ? 'цена от ${spokenTenge(minPrice)}' : 'нет в наличии';
        parts.add(
          '${i + 1}: ${drug.displayName}. Для чего: ${drug.humanPurpose}. '
          'Когда принимать: ${drug.usage}. $priceText.',
        );
      }
    }

    if (cart.totalPacks > 0) {
      parts.add(
        'В вашей корзине сейчас ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.total)}.',
      );
    } else {
      parts.add(
        'В верхней части экрана расположены крупные кнопки Голосовой поиск и Сканер рецепта врача.',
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
      'Первая зелёная кнопка сверху: Найти лекарство. Нажмите её, чтобы сказать название лекарства голосом, сфотографировать бумажный рецепт врача или набрать название крупными буквами.',
      'Вторая синяя кнопка посередине: Повторить прошлый заказ. В одно нажатие соберёт ваши регулярные таблетки по самой низкой цене дня.',
      'Третья фиолетовая кнопка внизу: Помощь фармацевта или позвать родственника. Отправит вашу корзину дочери ${profile.caregiver.name} на проверку и оплату, либо соединит с дежурным провизором.',
      if (cart.totalPacks > 0)
        'В вашей корзине уже выбрано ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.total)}.',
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
      'Действующее вещество: ${drug.inn}. В упаковке ${drug.packSize} штук, страна производства ${drug.country}.',
      drug.isRx ? 'Отпускается по рецепту врача.' : 'Отпускается без рецепта врача.',
      'Коротко — зачем нужны эти таблетки: ${drug.humanPurpose}.',
      if (drug.indications.isNotEmpty)
        'От чего помогает: ${drug.indications.join("; ")}.',
      'Что делает лекарство в организме: ${drug.humanWhatItDoes}',
      'Когда и как правильно принимать: ${drug.mealRelation.isNotEmpty ? "${drug.mealRelation}. " : ""}'
          '${drug.humanWhenToTake}. ${drug.humanHowToTake}',
      if (drug.warnings.isNotEmpty)
        'Важно помнить: ${drug.warnings.join(". ")}.',
      if (minPrice != null)
        'Лучшая цена в аптеках города: от ${spokenTenge(minPrice)}.',
      if (genericMatch != null)
        'Внимание: доступен сертифицированный аналог с тем же действующим веществом — '
            '${genericMatch.generic.displayName} по цене от ${spokenTenge(genericMatch.genericMinPrice)}. '
            'Экономия составит ${spokenTenge(genericMatch.unitSaving)}.',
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
            'В вашей корзине пока нет лекарств. Перейдите на главный экран, чтобы найти таблетки голосом или отсканировать рецепт врача.',
      );
    }

    final parts = <String>[
      'Экран Умная корзина. Всего выбрано ${packsLabel(cart.totalPacks)}:',
    ];

    for (var i = 0; i < cart.items.length; i++) {
      final item = cart.items[i];
      final price = (market.minPrice(item.drug.id) ?? 0) * item.quantity;
      parts.add(
        '${i + 1}: ${item.drug.displayName}, ${item.quantity} штук, '
        'назначение — ${item.drug.humanPurpose}, сумма ${spokenTenge(price)}.',
      );
    }

    parts.add(
      'Выбран способ сборки заказа: ${scenario.type.title}. '
      'Время доставки курьером лично в руки: около ${minutesLabel(scenario.etaMinutes)}.',
    );

    if (pricing.totalSavings > 0) {
      parts.add(
        'Ваша общая выгода благодаря сравнению аптек и аналогам составила ${spokenTenge(pricing.totalSavings)}.',
      );
    }

    parts.add(
      'Итого к оплате с учётом доставки: ${spokenTenge(pricing.payableNow)}. '
      'Внизу экрана расположены две крупные кнопки: Оформить доставку и Попросить близких проверить и оплатить.',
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
            'Ваш заказ номер ${completed.orderNumber} успешно принят! '
            'Сумма к оплате: ${spokenTenge(completed.pricing.payableNow)}. '
            'Способ оплаты: ${completed.paymentMethod.title}. '
            'Курьер доставит лекарства лично в руки по адресу ${completed.recipientAddress}.',
      );
    }

    final instructions = delivery.activeInstructions;
    final parts = <String>[
      'Экран оформления инклюзивной доставки В руки и выбора оплаты.',
      'Получатель: ${profile.patient.name}, адрес: ${profile.patient.address}, ${profile.patient.floor} этаж.',
      if (instructions.isNotEmpty)
        'Включены специальные инструкции для курьера: ${instructions.join("; ")}.',
      'Выбранный способ оплаты: ${payment.title}. ${payment.subtitle}.',
      'Итого к оплате: ${spokenTenge(pricing.payableNow)}. '
          'Нажмите крупную кнопку Подтвердить заказ внизу экрана.',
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
      'Экран Кабинет Опекуна. Семейный аккаунт: ${profile.caregiver.name}, пациент на попечении — ${profile.patient.name}.',
      'Активна заявка ${request.id}. Статус: ${request.status.title}.',
      if (request.noteFromPatient != null)
        'Сообщение от близкого: ${request.noteFromPatient}',
      'В корзине ${packsLabel(cart.totalPacks)} на сумму ${spokenTenge(pricing.payableNow)}.',
      if (interactions.isEmpty)
        'Автоматическая проверка безопасности: опасных лекарственных взаимодействий между препаратами не обнаружено.'
      else
        'Внимание! Обнаружено межлекарственных предупреждений: ${interactions.length}. '
            '${interactions.map((w) => "${w.drugA.tradeName} и ${w.drugB.tradeName}: ${w.description}").join(" ")}',
      'Вы можете заменить дорогие бренды на сертифицированные аналоги РК и оплатить заказ родителя в один клик через Kaspi Pay.',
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
    final scalePct = (settings.effectiveTextScale * 100).round();

    final parts = <String>[
      'Экран настроек удобства, размера букв и озвучки.',
      'Текущий режим экрана: ${settings.mode.title}.',
      'Размер шрифта: $scalePct процентов.',
      settings.tremorFilterEnabled
          ? 'Защита от дрожания рук включена — кнопки и отступы увеличены.'
          : 'Защита от дрожания рук выключена.',
      'Скорость голосовой озвучки страниц: ${tts.ratePreset.label}.',
      'На этом экране вы можете в одно нажатие увеличить буквы, включить контрастные цвета для слабовидящих или режим из трёх гигантских кнопок.',
    ];

    return (
      title: 'Экран: Настройки удобства и озвучки',
      script: parts.join(' '),
    );
  }
}
