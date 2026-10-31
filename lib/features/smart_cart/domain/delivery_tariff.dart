import 'dart:math';

import '../../../core/constants/app_constants.dart';
import '../../../core/domain/models/pharmacy.dart';

/// Тариф курьерской службы-партнёра.
class DeliveryTariff {
  const DeliveryTariff({
    this.baseFee = 390,
    this.perKm = 90,
    this.courierPickupMinutes = 10,
    this.minutesPerKm = 3.5,
  });

  /// Посадка, ₸.
  final int baseFee;

  /// Стоимость километра, ₸.
  final int perKm;

  /// Время на подачу курьера в аптеку, мин.
  final int courierPickupMinutes;

  /// Средняя скорость в городе, мин/км.
  final double minutesPerKm;

  /// Стоимость доставки из одной аптеки (округляем вверх до 10 ₸).
  int feeFor(double distanceKm, {required bool free}) {
    if (free) return 0;
    final raw = baseFee + perKm * distanceKm;
    return ((raw / 10).ceil()) * 10;
  }

  /// Время доставки: сборка + подача курьера + дорога, но не меньше 25 минут.
  int etaMinutes(Pharmacy pharmacy, double distanceKm) => max(
        AppConstants.minDeliveryMinutes,
        (pharmacy.prepMinutes + courierPickupMinutes + distanceKm * minutesPerKm).ceil(),
      );
}
