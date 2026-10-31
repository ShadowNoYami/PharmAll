import '../../utils/geo.dart';

enum PharmacyChain {
  biosfera('Биосфера'),
  zerdeFarma('Зерде-Фарма'),
  rauzaAde('Рауза-АДЕ'),
  independent('Независимая аптека');

  const PharmacyChain(this.title);
  final String title;

  static PharmacyChain fromCode(String code) => switch (code) {
        'biosfera' => PharmacyChain.biosfera,
        'zerde' => PharmacyChain.zerdeFarma,
        'rauza' => PharmacyChain.rauzaAde,
        _ => PharmacyChain.independent,
      };
}

/// Аптечная точка-партнёр.
class Pharmacy {
  const Pharmacy({
    required this.id,
    required this.name,
    required this.chain,
    required this.address,
    required this.district,
    required this.location,
    required this.phone,
    required this.workingHours,
    required this.is24h,
    required this.rating,
    required this.prepMinutes,
    required this.syncIntervalMinutes,
    required this.initialSyncLagMinutes,
    required this.integration,
  });

  final String id;
  final String name;
  final PharmacyChain chain;
  final String address;
  final String district;
  final GeoPoint location;
  final String phone;
  final String workingHours;
  final bool is24h;
  final double rating;

  /// Время на сборку заказа, мин.
  final int prepMinutes;

  /// Как часто аптека передаёт остатки (SLA-пинг), мин.
  final int syncIntervalMinutes;

  /// Насколько устарели остатки на момент запуска приложения, мин.
  final int initialSyncLagMinutes;

  /// Способ интеграции: `api` (онлайн-остатки) или `file` (ручная выгрузка).
  final String integration;

  bool get hasLiveStock => integration == 'api';

  String get fullTitle => '$name, $address';

  factory Pharmacy.fromJson(Map<String, dynamic> json) => Pharmacy(
        id: json['id'] as String,
        name: json['name'] as String,
        chain: PharmacyChain.fromCode(json['chain'] as String),
        address: json['address'] as String,
        district: json['district'] as String,
        location: GeoPoint((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble()),
        phone: json['phone'] as String,
        workingHours: json['hours'] as String,
        is24h: json['is24h'] as bool,
        rating: (json['rating'] as num).toDouble(),
        prepMinutes: json['prepMinutes'] as int,
        syncIntervalMinutes: json['syncIntervalMinutes'] as int,
        initialSyncLagMinutes: json['syncLagMinutes'] as int,
        integration: json['integration'] as String,
      );

  @override
  bool operator ==(Object other) => other is Pharmacy && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
