import '../../utils/geo.dart';

/// Профиль пациента (основного пользователя).
class PatientProfile {
  const PatientProfile({
    required this.name,
    required this.phone,
    required this.iin,
    required this.address,
    required this.floor,
    required this.hasElevator,
    required this.location,
  });

  final String name;
  final String phone;
  final String iin;
  final String address;
  final int floor;
  final bool hasElevator;
  final GeoPoint location;

  factory PatientProfile.fromJson(Map<String, dynamic> j) => PatientProfile(
        name: j['name'] as String,
        phone: j['phone'] as String,
        iin: j['iin'] as String,
        address: j['address'] as String,
        floor: j['floor'] as int,
        hasElevator: j['hasElevator'] as bool,
        location: GeoPoint((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
      );
}

/// Связанный аккаунт опекуна (взрослый ребёнок, родственник, соцработник).
class CaregiverContact {
  const CaregiverContact({required this.name, required this.relation, required this.phone});

  final String name;
  final String relation;
  final String phone;

  String get title => '$name ($relation)';

  factory CaregiverContact.fromJson(Map<String, dynamic> j) => CaregiverContact(
        name: j['name'] as String,
        relation: j['relation'] as String,
        phone: j['phone'] as String,
      );
}

class UserProfile {
  const UserProfile({required this.patient, required this.caregiver});

  final PatientProfile patient;
  final CaregiverContact caregiver;
}

/// Позиция прошлого заказа.
class PastOrderLine {
  const PastOrderLine({required this.drugId, required this.quantity});
  final String drugId;
  final int quantity;
}

/// Заказ из истории (для «Повторить прошлый заказ»).
class PastOrder {
  const PastOrder({
    required this.id,
    required this.date,
    required this.lines,
    required this.total,
    required this.pharmacyTitle,
  });

  final String id;
  final DateTime date;
  final List<PastOrderLine> lines;
  final int total;
  final String pharmacyTitle;

  factory PastOrder.fromJson(Map<String, dynamic> j) => PastOrder(
        id: j['id'] as String,
        date: DateTime.parse(j['date'] as String),
        lines: (j['items'] as List<dynamic>)
            .map((e) => PastOrderLine(
                  drugId: (e as Map<String, dynamic>)['drugId'] as String,
                  quantity: e['qty'] as int,
                ))
            .toList(),
        total: j['total'] as int,
        pharmacyTitle: j['pharmacy'] as String,
      );
}
