import '../../../core/domain/models/drug.dart';
import '../../../core/domain/models/market_snapshot.dart';

/// Сертифицированный аналог (дженерик) с тем же МНН и дозировкой по более низкой цене.
class GenericMatch {
  const GenericMatch({
    required this.original,
    required this.generic,
    required this.originalMinPrice,
    required this.genericMinPrice,
    required this.quantity,
  });

  final Drug original;
  final Drug generic;
  final int originalMinPrice;
  final int genericMinPrice;
  final int quantity;

  int get unitSaving => originalMinPrice - genericMinPrice;
  int get totalSaving => unitSaving * quantity;
  int get savingPercent =>
      originalMinPrice > 0 ? ((unitSaving * 100) / originalMinPrice).round() : 0;
}

/// Подбор сертифицированных аналогов по МНН (поле `inn`).
abstract final class GenericMatcher {
  /// Находит самый выгодный взаимозаменяемый препарат в наличии, если он дешевле текущего.
  static GenericMatch? findCheaperGeneric(
    Drug drug,
    MarketSnapshot market, {
    int quantity = 1,
  }) {
    final currentPrice = market.minPrice(drug.id);
    if (currentPrice == null) return null;

    Drug? bestDrug;
    int? bestPrice;

    for (final candidate in market.drugs) {
      if (!drug.isInterchangeableWith(candidate)) continue;
      final candidatePrice = market.minPrice(candidate.id);
      if (candidatePrice == null || candidatePrice >= currentPrice) continue;
      if (bestPrice == null || candidatePrice < bestPrice) {
        bestDrug = candidate;
        bestPrice = candidatePrice;
      }
    }

    if (bestDrug == null || bestPrice == null) return null;

    return GenericMatch(
      original: drug,
      generic: bestDrug,
      originalMinPrice: currentPrice,
      genericMinPrice: bestPrice,
      quantity: quantity,
    );
  }

  /// Все взаимозаменяемые препараты (оригиналы и дженерики) с тем же МНН и дозировкой.
  static List<Drug> findAllByInn(Drug drug, MarketSnapshot market) {
    return market.drugs
        .where((d) => d.id != drug.id && d.inn.toLowerCase() == drug.inn.toLowerCase())
        .toList();
  }
}
