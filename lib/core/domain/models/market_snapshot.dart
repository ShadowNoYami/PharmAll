import '../../constants/app_constants.dart';
import '../../utils/geo.dart';
import 'drug.dart';
import 'pharmacy.dart';
import 'pharmacy_offer.dart';

/// Срез рынка: каталог, аптеки, матрица цен/остатков и время последней синхронизации.
class MarketSnapshot {
  MarketSnapshot({
    required this.drugs,
    required this.pharmacies,
    required this.offers,
    required this.lastSyncAt,
    required this.userLocation,
  })  : _drugById = {for (final d in drugs) d.id: d},
        _pharmacyById = {for (final p in pharmacies) p.id: p},
        _offerIndex = {for (final o in offers) '${o.drugId}|${o.pharmacyId}': o},
        _offersByDrug = _groupByDrug(offers);

  final List<Drug> drugs;
  final List<Pharmacy> pharmacies;
  final List<PharmacyOffer> offers;
  final Map<String, DateTime> lastSyncAt;
  final GeoPoint userLocation;

  final Map<String, Drug> _drugById;
  final Map<String, Pharmacy> _pharmacyById;
  final Map<String, PharmacyOffer> _offerIndex;
  final Map<String, List<PharmacyOffer>> _offersByDrug;

  static Map<String, List<PharmacyOffer>> _groupByDrug(List<PharmacyOffer> offers) {
    final map = <String, List<PharmacyOffer>>{};
    for (final o in offers) {
      map.putIfAbsent(o.drugId, () => []).add(o);
    }
    return map;
  }

  Drug? drugById(String id) => _drugById[id];
  Pharmacy? pharmacyById(String id) => _pharmacyById[id];

  PharmacyOffer? offer(String drugId, String pharmacyId) => _offerIndex['$drugId|$pharmacyId'];

  List<PharmacyOffer> offersFor(String drugId, {bool inStockOnly = true}) =>
      (_offersByDrug[drugId] ?? const [])
          .where((o) => !inStockOnly || o.inStock)
          .toList()
        ..sort((a, b) => a.price.compareTo(b.price));

  /// Минимальная цена среди аптек с наличием.
  int? minPrice(String drugId) {
    final list = offersFor(drugId);
    return list.isEmpty ? null : list.first.price;
  }

  int? maxPrice(String drugId) {
    final list = offersFor(drugId);
    return list.isEmpty ? null : list.last.price;
  }

  /// Средняя цена по городу (база для расчёта экономии агрегатора).
  int? averagePrice(String drugId) {
    final list = offersFor(drugId, inStockOnly: false);
    if (list.isEmpty) return null;
    return (list.fold<int>(0, (s, o) => s + o.price) / list.length).round();
  }

  int pharmaciesWithStock(String drugId) => offersFor(drugId).length;

  double distanceKm(Pharmacy p) => userLocation.distanceTo(p.location);

  Duration stockAge(String pharmacyId, DateTime now) =>
      now.difference(lastSyncAt[pharmacyId] ?? DateTime.fromMillisecondsSinceEpoch(0));

  /// Остатки считаются актуальными, если обновлены не позже SLA (10 минут).
  bool isStockFresh(String pharmacyId, DateTime now) =>
      stockAge(pharmacyId, now) <= AppConstants.stockFreshnessSla;

  MarketSnapshot copyWith({List<PharmacyOffer>? offers, Map<String, DateTime>? lastSyncAt}) =>
      MarketSnapshot(
        drugs: drugs,
        pharmacies: pharmacies,
        offers: offers ?? this.offers,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        userLocation: userLocation,
      );
}
