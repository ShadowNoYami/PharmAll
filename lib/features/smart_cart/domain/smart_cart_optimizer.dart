import '../../../core/constants/app_constants.dart';
import '../../../core/domain/models/market_snapshot.dart';
import '../../../core/domain/models/pharmacy.dart';
import 'cart_item.dart';
import 'delivery_tariff.dart';
import 'smart_cart_scenario.dart';

/// Алгоритм «Умная корзина».
///
/// 1. Строит матрицу «позиция × аптека» (цена, остаток ≥ нужного количества).
/// 2. Перебирает все наборы из 1..[maxPharmacies] аптек (для разбиения —
///    только «соседние», не дальше [maxSplitDistanceKm] друг от друга).
/// 3. Внутри набора каждая позиция назначается в аптеку с минимальной ценой;
///    стоимость набора = Σ(цена × кол-во) + Σ доставка по аптекам с доставляемыми позициями.
/// 4. Из оценённых наборов выбирает три сценария:
///    * cheapest — минимальная полная стоимость (допускается разбиение);
///    * singlePharmacy — минимальная стоимость среди одиночных аптек;
///    * fastest — минимальное время доставки среди аптек со свежими остатками (SLA ≤ 10 мин).
///
/// Аптек в городе десятки, а набор ограничен 2 точками, поэтому полный перебор
/// (C(n,1) + C(n,2)) работает за миллисекунды и гарантирует оптимум.
class SmartCartOptimizer {
  const SmartCartOptimizer({
    this.tariff = const DeliveryTariff(),
    this.maxPharmacies = AppConstants.maxPharmaciesPerOrder,
    this.maxSplitDistanceKm = AppConstants.maxSplitDistanceKm,
  });

  final DeliveryTariff tariff;
  final int maxPharmacies;
  final double maxSplitDistanceKm;

  SmartCartResult optimize({
    required List<CartItem> items,
    required MarketSnapshot market,
    required DateTime now,
    required bool freeDelivery,
  }) {
    if (items.isEmpty) {
      return SmartCartResult(
        computedAt: now,
        scenarios: {
          for (final t in ScenarioType.values) t: SmartCartScenario.unavailable(t, 'Корзина пуста'),
        },
      );
    }

    // Позиции, которых нет в нужном количестве ни в одной аптеке города.
    final missing = items.where((item) {
      return !market.pharmacies.any((p) => _canServe(market, item, p));
    }).toList();
    final serviceable = items.where((i) => !missing.contains(i)).toList();

    if (serviceable.isEmpty) {
      return SmartCartResult(
        computedAt: now,
        scenarios: {
          for (final t in ScenarioType.values)
            t: SmartCartScenario.unavailable(
              t,
              'Этих препаратов сейчас нет в наличии. Посмотрите аналоги.',
              missingItems: missing,
            ),
        },
      );
    }

    final average = serviceable.fold<int>(
      0,
      (s, i) => s + (market.averagePrice(i.drug.id) ?? 0) * i.quantity,
    );

    final candidates = <_Candidate>[];
    for (var size = 1; size <= maxPharmacies; size++) {
      for (final set in _combinations(market.pharmacies, size)) {
        if (size > 1 && !_areNeighbours(set)) continue;
        final candidate = _evaluate(set, serviceable, market, now, freeDelivery);
        if (candidate != null) candidates.add(candidate);
      }
    }

    SmartCartScenario build(ScenarioType type, _Candidate? c, String reasonIfNone) {
      if (c == null) {
        return SmartCartScenario.unavailable(type, reasonIfNone, missingItems: missing);
      }
      return SmartCartScenario(
        type: type,
        allocations: c.allocations,
        marketAverageTotal: average,
        missingItems: missing,
      );
    }

    // 1. Самая низкая цена.
    final cheapest = _minBy(candidates, (a, b) {
      final byCost = a.cost.compareTo(b.cost);
      if (byCost != 0) return byCost;
      final bySize = a.allocations.length.compareTo(b.allocations.length);
      if (bySize != 0) return bySize;
      return a.eta.compareTo(b.eta);
    });

    // 2. Всё в одной аптеке.
    final singles = candidates.where((c) => c.allocations.length == 1).toList();
    final single = _minBy(singles, (a, b) {
      final byCost = a.cost.compareTo(b.cost);
      return byCost != 0 ? byCost : a.distance.compareTo(b.distance);
    });

    // 3. Быстрее всего: только аптеки с актуальными остатками (SLA < 10 минут).
    int fastestOrder(_Candidate a, _Candidate b) {
      final byEta = a.eta.compareTo(b.eta);
      if (byEta != 0) return byEta;
      final byDistance = a.distance.compareTo(b.distance);
      return byDistance != 0 ? byDistance : a.cost.compareTo(b.cost);
    }

    final freshSingles = singles.where((c) => c.allFresh).toList();
    var fastest = _minBy(freshSingles, fastestOrder);
    fastest ??= _minBy(candidates.where((c) => c.allFresh).toList(), fastestOrder);

    return SmartCartResult(
      computedAt: now,
      scenarios: {
        ScenarioType.cheapest: build(
          ScenarioType.cheapest,
          cheapest,
          'Не удалось собрать заказ даже из двух соседних аптек.',
        ),
        ScenarioType.singlePharmacy: build(
          ScenarioType.singlePharmacy,
          single,
          'Нет аптеки, где есть все позиции сразу. Выберите «Самая низкая цена» — '
              'мы соберём заказ из двух соседних аптек.',
        ),
        ScenarioType.fastest: build(
          ScenarioType.fastest,
          fastest,
          'Нет аптеки с подтверждённым наличием за последние 10 минут. '
              'Ждём обновления остатков.',
        ),
      },
    );
  }

  bool _canServe(MarketSnapshot market, CartItem item, Pharmacy p) {
    final offer = market.offer(item.drug.id, p.id);
    return offer != null && offer.stock >= item.quantity;
  }

  bool _areNeighbours(List<Pharmacy> set) {
    for (var i = 0; i < set.length; i++) {
      for (var j = i + 1; j < set.length; j++) {
        if (set[i].location.distanceTo(set[j].location) > maxSplitDistanceKm) return false;
      }
    }
    return true;
  }

  _Candidate? _evaluate(
    List<Pharmacy> set,
    List<CartItem> items,
    MarketSnapshot market,
    DateTime now,
    bool freeDelivery,
  ) {
    final linesByPharmacy = <Pharmacy, List<ScenarioLine>>{};
    for (final item in items) {
      ScenarioLine? best;
      Pharmacy? bestPharmacy;
      for (final p in set) {
        final offer = market.offer(item.drug.id, p.id);
        if (offer == null || offer.stock < item.quantity) continue;
        if (best == null || offer.price < best.offer.price) {
          best = ScenarioLine(item: item, offer: offer);
          bestPharmacy = p;
        }
      }
      if (best == null) return null; // набор не покрывает позицию
      linesByPharmacy.putIfAbsent(bestPharmacy!, () => []).add(best);
    }
    // Если какая-то аптека из набора не получила позиций — это не минимальный набор,
    // он будет оценён отдельно в меньшем размере.
    if (linesByPharmacy.length != set.length) return null;

    final allocations = linesByPharmacy.entries.map((e) {
      final pharmacy = e.key;
      final distance = market.distanceKm(pharmacy);
      final deliverable = e.value.any((l) => l.item.isDeliverable);
      return PharmacyAllocation(
        pharmacy: pharmacy,
        lines: e.value,
        distanceKm: distance,
        deliveryFee: deliverable ? tariff.feeFor(distance, free: freeDelivery) : 0,
        etaMinutes: tariff.etaMinutes(pharmacy, distance),
        stockAge: market.stockAge(pharmacy.id, now),
        stockFresh: market.isStockFresh(pharmacy.id, now),
      );
    }).toList()
      ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

    return _Candidate(allocations);
  }

  static Iterable<List<T>> _combinations<T>(List<T> source, int k) sync* {
    if (k == 0) {
      yield <T>[];
      return;
    }
    for (var i = 0; i <= source.length - k; i++) {
      for (final tail in _combinations(source.sublist(i + 1), k - 1)) {
        yield [source[i], ...tail];
      }
    }
  }

  static _Candidate? _minBy(List<_Candidate> list, int Function(_Candidate, _Candidate) compare) {
    if (list.isEmpty) return null;
    var best = list.first;
    for (final c in list.skip(1)) {
      if (compare(c, best) < 0) best = c;
    }
    return best;
  }
}

class _Candidate {
  _Candidate(this.allocations)
      : cost = allocations.fold(0, (s, a) => s + a.drugsTotal + a.deliveryFee),
        eta = allocations
            .where((a) => a.hasDeliverable)
            .fold(0, (m, a) => a.etaMinutes > m ? a.etaMinutes : m),
        distance = allocations.fold(0.0, (m, a) => a.distanceKm > m ? a.distanceKm : m),
        allFresh = allocations.every((a) => a.stockFresh);

  final List<PharmacyAllocation> allocations;
  final int cost;
  final int eta;
  final double distance;
  final bool allFresh;
}
