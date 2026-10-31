import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmall/core/data/market_repository.dart';
import 'package:pharmall/core/domain/models/user_profile.dart';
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

    expect(find.textContaining('Найти лекарство'), findsOneWidget);
    expect(find.textContaining('Повторить прошлый заказ'), findsOneWidget);
  });
}
