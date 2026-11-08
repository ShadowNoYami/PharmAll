import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmall/core/data/market_repository.dart';
import 'package:pharmall/core/domain/models/user_profile.dart';
import 'package:pharmall/core/providers/app_providers.dart';
import 'package:pharmall/core/router/app_router.dart';
import 'package:pharmall/core/services/tts_service.dart';
import 'package:pharmall/core/utils/iin_validator.dart';
import 'package:pharmall/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:pharmall/features/profile_accessibility/domain/accessibility_settings.dart';
import 'package:pharmall/features/search/domain/search_models.dart';
import 'package:pharmall/features/smart_cart/domain/cart_item.dart';
import 'package:pharmall/features/smart_cart/domain/generic_matcher.dart';
import 'package:pharmall/features/smart_cart/domain/smart_cart_optimizer.dart';
import 'package:pharmall/features/smart_cart/domain/smart_cart_scenario.dart';
import 'package:pharmall/main.dart';

void main() {
  test('SmartCartOptimizer calculates all 3 scenarios and GenericMatcher finds INN analogs', () {
    final now = DateTime(2026, 10, 21, 12, 0);
    final market = MarketRepository.buildSnapshot(now);
    const optimizer = SmartCartOptimizer();

    final items = [
      CartItem.create(market.drugById('d05')!), // Конкор 5 мг
      CartItem.create(market.drugById('d13')!), // Кардиомагнил 75 мг
      CartItem.create(market.drugById('d09')!), // Лозап 50 мг
    ];

    final result = optimizer.optimize(
      items: items,
      market: market,
      now: now,
      freeDelivery: false,
    );

    expect(result[ScenarioType.cheapest].isAvailable, isTrue);
    expect(result[ScenarioType.singlePharmacy].isAvailable, isTrue);
    expect(result[ScenarioType.fastest].isAvailable, isTrue);
    expect(
      result[ScenarioType.cheapest].total,
      lessThanOrEqualTo(result[ScenarioType.singlePharmacy].total),
    );

    final concor = market.drugById('d05')!;
    expect(concor.humanPurpose, isNotEmpty);
    expect(concor.humanWhatItDoes, isNotEmpty);

    final genericMatch = GenericMatcher.findCheaperGeneric(
      concor,
      market,
    );
    expect(genericMatch, isNotNull);
    expect(genericMatch!.generic.inn, equals('Бисопролол'));
    expect(genericMatch.unitSaving, greaterThan(0));

    // Проверка валидатора и расшифровки ИИН РК
    expect(IinValidator.isValid('450312400124'), isTrue);
    final meta = IinValidator.extractPersonMetadata('450312400124');
    expect(meta, isNotNull);
    expect(meta!.birthDateText, equals('12.03.1945'));
  });

  test('Full-fledged OCR scanner parses Russian, medical Latin, and OCR typos', () {
    final now = DateTime(2026, 10, 21, 12, 0);
    final market = MarketRepository.buildSnapshot(now);

    final scan = OcrPrescriptionScanner.parseRawText(
      rawText: 'Rp.: Tab. Concor 5 mg — по 1 т. утром\n'
          'Rp.: Бисопрол0л 5 мг\n'
          'Rp.: Омез 20 мг 2 уп. — утром натощак',
      mode: OcrScanMode.paperPrescription,
      market: market,
    );

    expect(scan.recognizedLines.length, equals(2));
    expect(scan.recognizedLines.first.matchedDrug.inn, equals('Бисопролол'));
    expect(scan.recognizedLines.first.cheaperGeneric, isNotNull);
    expect(scan.recognizedLines.last.matchedDrug.tradeName, equals('Омез'));
    expect(scan.recognizedLines.last.detectedQuantity, equals(2));
    expect(scan.buildVoiceSummary(market), contains('Распознано препаратов'));
  });

  test('VoiceIntentParser and TtsTextHumanizer process natural speech and speeds', () {
    final now = DateTime(2026, 10, 21, 12, 0);
    final market = MarketRepository.buildSnapshot(now);

    final cartIntent = VoiceIntentParser.parse(
      'Добавь в корзину две упаковки Конкор и Кардиомагнил',
      market,
    );
    expect(cartIntent.intentType, equals(VoiceIntentType.addToCart));
    expect(cartIntent.matchedDrugs.length, greaterThanOrEqualTo(2));
    expect(cartIntent.matchedDrugs.first.quantity, equals(2));

    // Проверка гуманизатора текста для естественной озвучки без робо-символов
    final humanized = TtsTextHumanizer.humanize(
      'Конкор 5 мг №30 — 2790 ₸ · г. Алматы, ул. Абая, 52',
    );
    expect(humanized, contains('миллиграмм'));
    expect(humanized, contains('номер 30'));
    expect(humanized, contains('тенге'));
    expect(humanized, contains('город Алматы'));
    expect(TtsRatePreset.values.length, equals(6));
  });

  testWidgets(
      'PharmallApp renders Damumed/IIN login, multi-speed voiceover, drug detail guide, and 3 Buttons mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Pharmall'), findsWidgets);
    expect(find.text('Вслух'), findsOneWidget);
    expect(find.text('Голосовой поиск'), findsOneWidget);
    expect(find.text('Сканер рецепта'), findsOneWidget);
    expect(find.textContaining('Damumed'), findsWidgets);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PharmallApp)),
    );

    // Проверяем авторизацию по ИИН и смену режима аккаунта
    container.read(userProfileProvider.notifier).logoutToGuest();
    expect(container.read(userProfileProvider).isAuthenticated, isFalse);

    container.read(userProfileProvider.notifier).loginWithIin(
          iin: '450312400124',
          customName: 'Сауле Каримовна',
        );
    expect(container.read(userProfileProvider).isAuthenticated, isTrue);
    expect(container.read(userProfileProvider).authMethod, equals(AuthMethodType.iinEgov));

    // Проверяем запуск озвучки текущей страницы и переключение скоростей (0.8x..2.0x)
    await tester.tap(find.text('Вслух'));
    await tester.pump();
    expect(find.text('Стоп'), findsOneWidget);
    expect(container.read(ttsProvider).isActive, isTrue);

    await container.read(ttsProvider.notifier).setSpeechRate(TtsRatePreset.fast);
    expect(container.read(ttsProvider).ratePreset, equals(TtsRatePreset.fast));

    await tester.tap(find.text('Стоп'));
    await tester.pump();
    expect(find.text('Вслух'), findsOneWidget);
    expect(container.read(ttsProvider).isActive, isFalse);

    // Переходим на страницу лекарства
    container.read(appRouterProvider).go('/drug/d05');
    await tester.pumpAndSettle();
    expect(find.textContaining('Для чего применяется'), findsOneWidget);

    // Возвращаемся и переключаемся в упрощённый режим «3 Кнопки»
    container.read(appRouterProvider).go('/');
    container.read(accessibilityProvider.notifier).setMode(InterfaceMode.threeButtons);
    await tester.pumpAndSettle();

    expect(find.text('Найти лекарство'), findsOneWidget);
    expect(find.text('Повторить прошлый заказ'), findsOneWidget);
    expect(find.text('Помощь фармацевта или близких'), findsOneWidget);
    // Убеждаемся, что лишние описания снизу кнопок убраны
    expect(
      find.textContaining('Сказать голосом, сфотографировать рецепт врача'),
      findsNothing,
    );
    expect(
      find.textContaining('В 1 клик соберём ваши регулярные таблетки'),
      findsNothing,
    );
  });

  testWidgets(
      'Mobile phone resolution test (360x780): 3 Buttons mode and Caregiver tab fit cleanly without text overflow',
      (WidgetTester tester) async {
    // Устанавливаем разрешение компактного смартфона (360x780 dp)
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PharmallApp)),
    );

    // 1. Проверяем режим «3 Кнопки» на экране телефона 360x780
    container.read(accessibilityProvider.notifier).setMode(InterfaceMode.threeButtons);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final label in [
      'Найти лекарство',
      'Повторить прошлый заказ',
      'Помощь фармацевта или близких',
    ]) {
      final textFinder = find.text(label);
      expect(textFinder, findsOneWidget);
      final rect = tester.getRect(textFinder);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
    }

    // Проверяем модальное окно «Найти лекарство» на узком экране телефона
    await tester.tap(find.text('Найти лекарство'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Сказать голосом'), findsOneWidget);
    expect(find.text('Сфотографировать рецепт'), findsOneWidget);
    expect(find.text('Ввести название текстом'), findsOneWidget);
    Navigator.of(tester.element(find.text('Сказать голосом'))).pop();
    await tester.pumpAndSettle();

    // 2. Переходим во вкладку «Близкие» (/caregiver) на экране телефона 360x780
    container.read(appRouterProvider).go('/caregiver');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.textContaining('Близкие · Опекун'), findsOneWidget);
    expect(find.textContaining('Заявка'), findsOneWidget);
    expect(find.text('Ждёт оплаты'), findsOneWidget);

    // Прокручиваем весь экран вкладки «Близкие» сверху вниз на телефоне и проверяем отсутствие переполнений
    final listFinder = find.descendant(
      of: find.byType(CaregiverDashboardScreen),
      matching: find.byType(Scrollable),
    ).first;
    for (var i = 0; i < 6; i++) {
      await tester.drag(listFinder, const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.scrollUntilVisible(
      find.text('Подписка «Забота Плюс»'),
      240,
      scrollable: listFinder,
    );
    await tester.scrollUntilVisible(
      find.text('Приём таблеток сегодня:'),
      240,
      scrollable: listFinder,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Подписка «Забота Плюс»'), findsOneWidget);
    expect(find.text('Приём таблеток сегодня:'), findsOneWidget);

    // Проверяем, что все видимые текстовые элементы на экране телефона полностью помещаются по ширине 360px
    for (final element in find.byType(Text).evaluate()) {
      final renderBox = element.renderObject as RenderBox?;
      if (renderBox != null && renderBox.hasSize) {
        final topLeft = renderBox.localToGlobal(Offset.zero);
        final bottomRight =
            renderBox.localToGlobal(Offset(renderBox.size.width, renderBox.size.height));
        if (bottomRight.dy > 0 && topLeft.dy < 780) {
          expect(topLeft.dx, greaterThanOrEqualTo(-1.0));
          expect(bottomRight.dx, lessThanOrEqualTo(361.0));
        }
      }
    }
  });

  test('CartNotifier recalculates generic savings accurately and OrderPricing sets 0 serviceFee on empty cart', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final market = container.read(marketProvider);
    final concor = market.drugById('d05')!;
    final match = GenericMatcher.findCheaperGeneric(concor, market)!;

    // Заменяем Конкор на дженерик Бисопролол
    container.read(cartProvider.notifier).replaceWithGeneric(match);
    expect(container.read(cartProvider).accumulatedGenericSavings, equals(match.unitSaving));

    // Увеличиваем количество дженерика до 3 упаковок — экономия пересчитывается пропорционально
    container.read(cartProvider.notifier).setQuantity(match.generic.id, 3);
    expect(
      container.read(cartProvider).accumulatedGenericSavings,
      equals(match.unitSaving * 3),
    );

    // Удаляем дженерик из корзины — экономия по дженерикам сбрасывается в 0
    container.read(cartProvider.notifier).removeDrug(match.generic.id);
    expect(container.read(cartProvider).accumulatedGenericSavings, equals(0));

    // Очищаем корзину — сервисный сбор равен 0
    container.read(cartProvider.notifier).clear();
    expect(container.read(activeOrderPricingProvider).serviceFee, equals(0));
    expect(container.read(activeOrderPricingProvider).total, equals(0));
  });

  testWidgets(
      'Responsive audit across 320x568, 360x640, 393x852, 430x932 with 100% and 200% text scaling and High Contrast',
      (WidgetTester tester) async {
    const screenSizes = [
      Size(320, 568),
      Size(360, 640),
      Size(393, 852),
      Size(430, 932),
    ];

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    for (final size in screenSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('scope_${size.width}x${size.height}'),
          child: const PharmallApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Initial render on $size');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PharmallApp)),
      );
      final router = container.read(appRouterProvider);

      for (final scale in [1.0, 2.0]) {
        container.read(accessibilityProvider.notifier).setTextScale(scale);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'SearchScreen on $size at scale $scale',
        );

        // Проверяем открытие экранной клавиатуры на главном экране поиска
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'SearchScreen with open keyboard on $size at scale $scale',
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();

        // Проверяем экран описания препарата
        router.go('/drug/d05');
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'DrugDetailScreen on $size at scale $scale',
        );

        // Проверяем Умную корзину
        router.go('/cart');
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'SmartCartScreen on $size at scale $scale',
        );

        // Проверяем экран Опекуна (с Deep Link параметром сценария)
        router.go('/caregiver?items=d05:1:p,d13:1:n&sc=singlePharmacy');
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'CaregiverDashboardScreen on $size at scale $scale',
        );
        expect(
          container.read(cartProvider).selectedScenario,
          equals(ScenarioType.singlePharmacy),
        );

        // Проверяем экран настроек доступности
        router.go('/accessibility');
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'AccessibilitySettingsScreen on $size at scale $scale',
        );

        // Проверяем экран оформления заказа (Checkout) и возврат без залипания прошлого заказа
        router.go('/checkout');
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'CheckoutScreen on $size at scale $scale',
        );

        // Проверяем режим «3 Кнопки» и «Для слабовидящих (AAA)»
        router.go('/');
        container
            .read(accessibilityProvider.notifier)
            .setMode(InterfaceMode.threeButtons);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'ThreeButtonsHomeScreen on $size at scale $scale',
        );

        container
            .read(accessibilityProvider.notifier)
            .setMode(InterfaceMode.highContrast);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'HighContrast mode on $size at scale $scale',
        );

        container
            .read(accessibilityProvider.notifier)
            .setMode(InterfaceMode.standard);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Standard mode restore on $size at scale $scale',
        );
      }
    }
  });

  testWidgets(
      'CheckoutScreen resets completed order when returning to catalog and provides back navigation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PharmallApp)),
    );
    final router = container.read(appRouterProvider);

    router.go('/checkout');
    await tester.pumpAndSettle();

    // Кнопка «Назад» доступна даже при переходе через context.go('/checkout')
    expect(find.byTooltip('Назад'), findsOneWidget);

    // Прокручиваем до кнопки подтверждения заказа и оформляем заказ
    final confirmFinder = find.textContaining('Подтвердить заказ');
    final pageScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      confirmFinder,
      200,
      scrollable: pageScrollable,
    );
    await tester.ensureVisible(confirmFinder);
    await tester.pumpAndSettle();
    await tester.tap(confirmFinder);
    await tester.pumpAndSettle();

    expect(container.read(lastCompletedOrderProvider), isNotNull);
    expect(find.textContaining('принят!'), findsOneWidget);

    // Нажимаем «Вернуться на главный экран» и проверяем, что завершённый заказ сброшен
    final backHomeFinder = find.text('Вернуться на главный экран');
    await tester.ensureVisible(backHomeFinder);
    await tester.pumpAndSettle();
    await tester.tap(backHomeFinder);
    await tester.pumpAndSettle();

    expect(container.read(lastCompletedOrderProvider), isNull);
  });

  testWidgets(
      'Smart adaptive search header collapses on scroll down, stays pinned, ignores micro-jitter, and expands on scroll up',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final searchFieldFinder = find.byType(TextField).first;
    final drugListFinder = find.byType(ListView).first;

    // 1. Вверху страницы панель полностью раскрыта: видны кнопки и категории
    expect(searchFieldFinder, findsOneWidget);
    expect(find.text('Голосовой поиск'), findsOneWidget);
    expect(find.text('Сканер рецепта'), findsOneWidget);
    expect(find.text('Все лекарства'), findsOneWidget);

    final initialListTop = tester.getTopLeft(drugListFinder).dy;
    final initialSearchTop = tester.getTopLeft(searchFieldFinder).dy;
    expect(initialSearchTop, greaterThanOrEqualTo(0));

    // 2. Минимальные колебания пальца (превышающие kTouchSlop = 18px, но меньшие порога 26px)
    //    не должны сворачивать панель
    await tester.drag(drugListFinder, const Offset(0, -28));
    await tester.pumpAndSettle();
    await tester.drag(drugListFinder, const Offset(0, 26));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(drugListFinder).dy, closeTo(initialListTop, 2.0));

    // 3. Прокрутка вниз плавно сворачивает дополнительные элементы и поднимает список,
    //    оставляя поле поиска закреплённым в верхней части экрана
    await tester.drag(drugListFinder, const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final collapsedListTop = tester.getTopLeft(drugListFinder).dy;
    final collapsedSearchRect = tester.getRect(searchFieldFinder);
    expect(collapsedListTop, lessThan(initialListTop - 80));
    expect(collapsedSearchRect.top, greaterThanOrEqualTo(0));
    expect(collapsedSearchRect.bottom, lessThanOrEqualTo(collapsedListTop + 1));

    // 4. Поле поиска в свёрнутом состоянии сохраняет текст, фокус и фильтрацию
    await tester.enterText(searchFieldFinder, 'Конкор');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Конкор'), findsWidgets);
    expect(find.byTooltip('Голосовой ввод в строку поиска'), findsOneWidget);

    // Очищаем текст поиска
    await tester.tap(find.byTooltip('Очистить поиск'));
    await tester.pumpAndSettle();

    // 5. Прокрутка обратно вверх плавно раскрывает верхнюю панель в исходное состояние
    await tester.drag(drugListFinder, const Offset(0, 260));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final restoredListTop = tester.getTopLeft(drugListFinder).dy;
    expect(restoredListTop, closeTo(initialListTop, 2.0));
  });
}
