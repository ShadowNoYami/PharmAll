import 'dart:convert';
import 'dart:math';

import '../domain/models/drug.dart';
import '../domain/models/market_snapshot.dart';
import '../domain/models/pharmacy.dart';
import '../domain/models/pharmacy_offer.dart';
import '../domain/models/user_profile.dart';
import 'mock_api_client.dart';
import 'mock_data.dart';

/// Репозиторий рынка: каталог, аптеки, остатки, профиль и история заказов.
class MarketRepository {
  MarketRepository(this._api);

  final MockApiClient _api;

  // ---- Синхронный парсинг (используется и в тестах) ----

  static List<Drug> parseDrugs() => (jsonDecode(kDrugsJson) as List<dynamic>)
      .map((e) => Drug.fromJson(e as Map<String, dynamic>))
      .toList();

  static List<Pharmacy> parsePharmacies() => (jsonDecode(kPharmaciesJson) as List<dynamic>)
      .map((e) => Pharmacy.fromJson(e as Map<String, dynamic>))
      .toList();

  static List<PharmacyOffer> parseOffers() {
    final json = jsonDecode(kOffersJson) as Map<String, dynamic>;
    final pharmacyIds = (json['pharmacies'] as List<dynamic>).cast<String>();
    final rows = json['rows'] as Map<String, dynamic>;
    final offers = <PharmacyOffer>[];
    rows.forEach((drugId, row) {
      final cells = row as List<dynamic>;
      for (var i = 0; i < cells.length; i++) {
        final cell = (cells[i] as List<dynamic>).cast<int>();
        if (cell[0] <= 0) continue;
        offers.add(PharmacyOffer(
          drugId: drugId,
          pharmacyId: pharmacyIds[i],
          price: cell[0],
          stock: cell[1],
        ));
      }
    });
    return offers;
  }

  static UserProfile parseProfile() {
    final json = jsonDecode(kUserProfileJson) as Map<String, dynamic>;
    return UserProfile(
      patient: PatientProfile.fromJson(json['patient'] as Map<String, dynamic>),
      caregiver: CaregiverContact.fromJson(json['caregiver'] as Map<String, dynamic>),
    );
  }

  static MarketSnapshot buildSnapshot(DateTime now) {
    final pharmacies = parsePharmacies();
    return MarketSnapshot(
      drugs: parseDrugs(),
      pharmacies: pharmacies,
      offers: parseOffers(),
      lastSyncAt: {
        for (final p in pharmacies) p.id: now.subtract(Duration(minutes: p.initialSyncLagMinutes)),
      },
      userLocation: parseProfile().patient.location,
    );
  }

  // ---- «Сетевые» методы ----

  Future<MarketSnapshot> fetchMarket(DateTime now) =>
      _api.call(() => buildSnapshot(now), minMs: 600, maxMs: 1200);

  Future<UserProfile> fetchProfile() => _api.call(parseProfile, minMs: 200, maxMs: 400);

  Future<List<PastOrder>> fetchOrderHistory() => _api.call(
        () => (jsonDecode(kOrderHistoryJson) as List<dynamic>)
            .map((e) => PastOrder.fromJson(e as Map<String, dynamic>))
            .toList(),
        minMs: 200,
        maxMs: 500,
      );

  /// SLA-пинг остатков: аптеки, у которых подошёл интервал синхронизации,
  /// присылают свежие остатки (часть товара продана, часть — пополнена).
  /// [force] — принудительный опрос всех API-партнёров (pull-to-refresh).
  static MarketSnapshot syncStock(
    MarketSnapshot current,
    DateTime now,
    Random random, {
    bool force = false,
  }) {
    final due = current.pharmacies.where((p) {
      final age = current.stockAge(p.id, now);
      if (force && p.hasLiveStock) return true;
      return age >= Duration(minutes: p.syncIntervalMinutes);
    }).map((p) => p.id).toSet();
    if (due.isEmpty) return current;

    final offers = current.offers.map((o) {
      if (!due.contains(o.pharmacyId)) return o;
      var stock = o.stock;
      if (stock > 2 && random.nextDouble() < 0.35) stock -= 1; // продажа
      if (stock < 3 && random.nextDouble() < 0.25) stock += 5 + random.nextInt(10); // поставка
      return stock == o.stock ? o : o.copyWith(stock: stock);
    }).toList();

    return current.copyWith(
      offers: offers,
      lastSyncAt: {
        ...current.lastSyncAt,
        for (final id in due) id: now,
      },
    );
  }
}
