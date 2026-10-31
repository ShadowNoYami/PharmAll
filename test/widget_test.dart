import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmall/core/data/market_repository.dart';
import 'package:pharmall/core/providers/app_providers.dart';
import 'package:pharmall/core/router/app_router.dart';
import 'package:pharmall/core/utils/iin_validator.dart';
import 'package:pharmall/features/profile_accessibility/domain/accessibility_settings.dart';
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

  testWidgets('PharmallApp renders friendly interface, drug detail guide, and 3 Buttons mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: PharmallApp(),
      ),
    );
    await tester.pumpAndSettle();

    // В стандартном режиме отображается каталог и понятные кнопки поиска
    expect(find.textContaining('Pharmall'), findsWidgets);
    expect(find.text('Голосовой поиск'), findsOneWidget);
    expect(find.text('Сканер рецепта'), findsOneWidget);

    // Переходим на страницу лекарства и проверяем блоки «Для чего», «Что делает», «Когда принимать»
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PharmallApp)),
    );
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
