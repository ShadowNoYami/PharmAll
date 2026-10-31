/// Предложение аптеки: цена и остаток конкретного препарата в конкретной точке.
class PharmacyOffer {
  const PharmacyOffer({
    required this.drugId,
    required this.pharmacyId,
    required this.price,
    required this.stock,
  });

  final String drugId;
  final String pharmacyId;

  /// Цена за упаковку, ₸.
  final int price;

  /// Количество упаковок в наличии.
  final int stock;

  bool get inStock => stock > 0;

  PharmacyOffer copyWith({int? price, int? stock}) => PharmacyOffer(
        drugId: drugId,
        pharmacyId: pharmacyId,
        price: price ?? this.price,
        stock: stock ?? this.stock,
      );
}
