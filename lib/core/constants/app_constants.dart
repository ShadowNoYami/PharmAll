/// Бизнес-константы платформы (юнит-экономика, SLA, геолокация по умолчанию).
abstract final class AppConstants {
  static const String appName = 'Pharmall';

  /// Сервисный сбор платформы с покупателя, ₸.
  static const int serviceFee = 150;

  /// Стоимость подписки «Забота Плюс», ₸/мес.
  static const int carePlusMonthlyPrice = 1500;

  /// Комиссия платформы с аптеки-партнёра (B2B take rate). В чек покупателя не входит.
  static const double partnerTakeRate = 0.07;

  /// Максимально допустимый «возраст» остатков для сценария «Быстрее всего».
  static const Duration stockFreshnessSla = Duration(minutes: 10);

  /// Минимальное время доставки, которое мы обещаем (мин).
  static const int minDeliveryMinutes = 25;

  /// Максимальное число аптек, на которое алгоритм разбивает заказ.
  static const int maxPharmaciesPerOrder = 2;

  /// Аптеки в разбиении должны быть «соседними» — не дальше этого расстояния друг от друга.
  static const double maxSplitDistanceKm = 3.0;

  /// Срок брони рецептурного препарата по фиксированной цене.
  static const Duration rxReservationHold = Duration(hours: 48);

  /// Как часто (в реальном времени) симулятор опрашивает аптеки.
  /// В демо ускорено: 1 «тик» = 1 минута модельного времени.
  static const Duration stockSyncTick = Duration(seconds: 20);

  /// Схема deep link для передачи корзины опекуну.
  static const String deepLinkScheme = 'pharmall';
  static const String deepLinkHost = 'pharmall.kz';
}
