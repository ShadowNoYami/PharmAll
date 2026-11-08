import '../../../core/constants/app_constants.dart';
import 'smart_cart_scenario.dart';

/// Прозрачная калькуляция чека (юнит-экономика заказа).
class OrderPricing {
  const OrderPricing({
    required this.drugsTotal,
    required this.marketAverageTotal,
    required this.genericSavings,
    required this.serviceFee,
    required this.deliveryFee,
    required this.reservedTotal,
    required this.carePlusActive,
    required this.pharmacyCount,
    this.takeRate = AppConstants.partnerTakeRate,
  });

  factory OrderPricing.fromScenario(
    SmartCartScenario scenario, {
    required int genericSavings,
    required bool carePlusActive,
  }) {
    final hasDrugs = scenario.isAvailable && scenario.drugsTotal > 0;
    return OrderPricing(
      drugsTotal: scenario.drugsTotal,
      marketAverageTotal: scenario.marketAverageTotal,
      genericSavings: genericSavings,
      serviceFee: (!hasDrugs || carePlusActive) ? 0 : AppConstants.serviceFee,
      deliveryFee: scenario.deliveryTotal,
      reservedTotal: scenario.reservedTotal,
      carePlusActive: carePlusActive,
      pharmacyCount: scenario.pharmacyCount,
    );
  }

  /// Стоимость лекарств по выбранному сценарию.
  final int drugsTotal;

  /// Те же позиции по средней цене города.
  final int marketAverageTotal;

  /// Экономия от замены брендов на сертифицированные дженерики.
  final int genericSavings;

  /// Сервисный сбор платформы: 150 ₸ или 0 ₸ по подписке «Забота Плюс».
  final int serviceFee;

  /// Доставка по тарифу курьерской службы (0 ₸ по подписке).
  final int deliveryFee;

  /// Сумма рецептурных позиций в брони — оплачивается при выкупе в аптеке.
  final int reservedTotal;
  final bool carePlusActive;
  final int pharmacyCount;

  /// B2B-комиссия платформы с аптеки-партнёра. В чек покупателя не входит.
  final double takeRate;

  /// Экономия за счёт сравнения цен агрегатором (15–30% разброса цен по городу).
  int get aggregatorSavings {
    final s = marketAverageTotal - drugsTotal;
    return s > 0 ? s : 0;
  }

  int get totalSavings => aggregatorSavings + genericSavings;

  /// Итого по заказу.
  int get total => drugsTotal + serviceFee + deliveryFee;

  /// К оплате сейчас (без брони, которая выкупается в аптеке).
  int get payableNow => total - reservedTotal;

  double get savingsPercent {
    final base = drugsTotal + totalSavings;
    return base == 0 ? 0 : totalSavings / base * 100;
  }

  // ---- B2B-логика (видна только во внутренней аналитике и в блоке «Как формируется цена») ----

  /// Комиссия, которую платформа получает с аптеки (7% от GMV лекарств).
  int get partnerCommission => (drugsTotal * takeRate).round();

  /// Выручка платформы с заказа: комиссия аптеки + сервисный сбор.
  int get platformRevenue => partnerCommission + serviceFee;
}
