import 'package:flutter/material.dart';

import '../../../core/domain/models/pharmacy.dart';
import '../../../core/domain/models/pharmacy_offer.dart';
import 'cart_item.dart';

/// Три сценария умной корзины.
enum ScenarioType {
  cheapest(
    'Самая низкая цена',
    'Минимальная сумма с учётом доставки, даже если заказ разбит на 2 соседние аптеки',
    Icons.savings_outlined,
  ),
  singlePharmacy(
    'Всё в одной аптеке',
    'Лучшая цена в одной точке, где есть всё — без двойной доставки',
    Icons.storefront_outlined,
  ),
  fastest(
    'Быстрее всего',
    'Ближайшая аптека с актуальным наличием (обновлено менее 10 минут назад)',
    Icons.bolt_outlined,
  );

  const ScenarioType(this.title, this.description, this.icon);

  final String title;
  final String description;
  final IconData icon;

  static ScenarioType fromName(String name) =>
      ScenarioType.values.firstWhere((e) => e.name == name, orElse: () => ScenarioType.cheapest);
}

/// Позиция корзины, назначенная конкретной аптеке.
class ScenarioLine {
  const ScenarioLine({required this.item, required this.offer});

  final CartItem item;
  final PharmacyOffer offer;

  int get total => offer.price * item.quantity;
}

/// Часть заказа, собираемая в одной аптеке.
class PharmacyAllocation {
  const PharmacyAllocation({
    required this.pharmacy,
    required this.lines,
    required this.distanceKm,
    required this.deliveryFee,
    required this.etaMinutes,
    required this.stockAge,
    required this.stockFresh,
  });

  final Pharmacy pharmacy;
  final List<ScenarioLine> lines;
  final double distanceKm;

  /// 0, если в этой аптеке только бронь с самовывозом или активна подписка.
  final int deliveryFee;
  final int etaMinutes;
  final Duration stockAge;
  final bool stockFresh;

  int get drugsTotal => lines.fold(0, (s, l) => s + l.total);
  bool get hasDeliverable => lines.any((l) => l.item.isDeliverable);
  List<ScenarioLine> get reservedLines => lines.where((l) => !l.item.isDeliverable).toList();
}

/// Готовый сценарий умной корзины.
class SmartCartScenario {
  const SmartCartScenario({
    required this.type,
    required this.allocations,
    required this.marketAverageTotal,
    required this.missingItems,
    this.unavailableReason,
  });

  const SmartCartScenario.unavailable(this.type, String reason, {this.missingItems = const []})
      : allocations = const [],
        marketAverageTotal = 0,
        unavailableReason = reason;

  final ScenarioType type;
  final List<PharmacyAllocation> allocations;

  /// Сумма по средним ценам города — база для расчёта экономии агрегатора.
  final int marketAverageTotal;

  /// Позиции, которых нет в нужном количестве ни в одной аптеке.
  final List<CartItem> missingItems;
  final String? unavailableReason;

  bool get isAvailable => unavailableReason == null && allocations.isNotEmpty;

  int get drugsTotal => allocations.fold(0, (s, a) => s + a.drugsTotal);
  int get deliveryTotal => allocations.fold(0, (s, a) => s + a.deliveryFee);
  int get total => drugsTotal + deliveryTotal;
  int get pharmacyCount => allocations.length;

  int get reservedTotal => allocations.fold(
        0,
        (s, a) => s + a.reservedLines.fold<int>(0, (x, l) => x + l.total),
      );

  /// Время доставки — по самой долгой из параллельных доставок.
  int get etaMinutes => allocations
      .where((a) => a.hasDeliverable)
      .fold(0, (m, a) => a.etaMinutes > m ? a.etaMinutes : m);

  int get aggregatorSavings {
    final s = marketAverageTotal - drugsTotal;
    return s > 0 ? s : 0;
  }

  bool get allStockFresh => allocations.every((a) => a.stockFresh);

  /// Человеко-понятное описание для диктора.
  String get pharmaciesSummary => allocations
      .map((a) => '${a.pharmacy.name}, ${a.pharmacy.address}')
      .join(' и ');
}

/// Результат работы алгоритма: все три сценария + рекомендованный.
class SmartCartResult {
  const SmartCartResult({required this.scenarios, required this.computedAt});

  final Map<ScenarioType, SmartCartScenario> scenarios;
  final DateTime computedAt;

  SmartCartScenario operator [](ScenarioType type) => scenarios[type]!;

  bool get isEmpty => scenarios.values.every((s) => !s.isAvailable);
}
