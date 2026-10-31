import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmall/core/data/market_repository.dart';
import 'package:pharmall/core/providers/app_providers.dart';
import 'package:pharmall/core/router/app_router.dart';
import 'package:pharmall/core/services/tts_service.dart';
import 'package:pharmall/core/utils/iin_validator.dart';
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

    // Проверка подробных человеческих описаний лекарств (для чего, что делает, когда принимать)
    final concor = market.drugById('d05')!;
    expect(concor.humanPurpose, isNotEmpty);
    expect(concor.humanWhatItDoes, isNotEmpty);
    expect(concor.indications, isNotEmpty);
    expect(concor.humanWhenToTake, isNotEmpty);
    expect(concor.warnings, isNotEmpty);

    // Проверка подбора сертифицированного дженерика по МНН (Конкор -> Бисопролол)
    final genericMatch = GenericMatcher.findCheaperGeneric(
      concor,
      market,
    );
    expect(genericMatch, isNotNull);
    expect(genericMatch!.generic.inn, equals('Бисопролол'));
    expect(genericMatch.unitSaving, greaterThan(0));

    // Проверка валидатора ИИН РК
    expect(IinValidator.isValid('450312400124'), isTrue);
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

  test('VoiceIntentParser understands symptoms, multi-drug cart orders, and voice commands', () {
    final now = DateTime(2026, 10, 21, 12, 0);
    final market = MarketRepository.buildSnapshot(now);

    // 1. Голосовой заказ нескольких препаратов в корзину
    final cartIntent = VoiceIntentParser.parse(
      'Добавь в корзину две упаковки Конкор и Кардиомагнил',
      market,
    );
    expect(cartIntent.intentType, equals(VoiceIntentType.addToCart));
    expect(cartIntent.matchedDrugs.length, greaterThanOrEqualTo(2));
    expect(cartIntent.matchedDrugs.first.quantity, equals(2));

    // 2. Поиск по симптому
    final symptomIntent = VoiceIntentParser.parse(
      'Что выпить от изжоги и боли в желудке',
      market,
    );
    expect(symptomIntent.detectedCategory, equals('Желудок и пищеварение'));
    expect(symptomIntent.matchedDrugs, isNotEmpty);

    // 3. Голосовая команда переключения в простой режим
    final cmdIntent = VoiceIntentParser.parse(
      'Включи простой режим три кнопки',
      market,
    );
    expect(cmdIntent.intentType, equals(VoiceIntentType.voiceCommand));
    expect(cmdIntent.commandAction, equals(VoiceCommandAction.enableThreeButtons));
  });

  testWidgets(
      'PharmallApp renders friendly interface, drug detail guide, page voiceover, and 3 Buttons mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();

    // В стандартном режиме отображается каталог, кнопка озвучки страницы и понятные кнопки поиска
    expect(find.textContaining('Pharmall'), findsWidgets);
    expect(find.text('Вслух'), findsOneWidget);
    expect(find.text('Голосовой поиск'), findsOneWidget);
    expect(find.text('Сканер рецепта'), findsOneWidget);

    // Проверяем запуск озвучки текущей страницы
    await tester.tap(find.text('Вслух'));
    await tester.pump();
    expect(find.text('Стоп'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PharmallApp)),
    );
    expect(container.read(ttsProvider).isActive, isTrue);

    // Останавливаем озвучку
    await tester.tap(find.text('Стоп'));
    await tester.pump();
    expect(find.text('Вслух'), findsOneWidget);
    expect(container.read(ttsProvider).isActive, isFalse);

    // Переходим на страницу лекарства и проверяем блоки «Для чего», «Что делает», «Когда принимать»
    container.read(appRouterProvider).go('/drug/d05');
    await tester.pumpAndSettle();

    expect(find.textContaining('Для чего применяется'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Что делает лекарство'),
      250,
    );
    expect(find.textContaining('Что делает лекарство'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Когда и как правильно принимать'),
      250,
    );
    expect(find.textContaining('Когда и как правильно принимать'), findsOneWidget);

    // Возвращаемся и переключаемся в упрощённый режим «3 Кнопки»
    container.read(appRouterProvider).go('/');
    container.read(accessibilityProvider.notifier).setMode(InterfaceMode.threeButtons);
    await tester.pumpAndSettle();

    expect(find.textContaining('Найти лекарство'), findsOneWidget);
    expect(find.textContaining('Повторить прошлый заказ'), findsOneWidget);
  });
}
