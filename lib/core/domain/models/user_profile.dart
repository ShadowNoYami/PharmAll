import '../../utils/geo.dart';

/// Способ авторизации пациента в системе Pharmall.
enum AuthMethodType {
  damumed('Вход через Damumed ID', 'Медицинский профиль и эл. рецепты Damumed подключены'),
  iinEgov('Вход по ИИН (eGov)', 'Авторизация по 12-значному ИИН Республики Казахстан'),
  guest('Гостевой режим', 'Войдите через Damumed или ИИН для загрузки рецептов');

  const AuthMethodType(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Профиль пациента (основного пользователя) с данными прикрепления к поликлинике Damumed.
class PatientProfile {
  const PatientProfile({
    required this.name,
    required this.phone,
    required this.iin,
    required this.address,
    required this.floor,
    required this.hasElevator,
    required this.location,
    this.clinicName = 'Городская поликлиника №5, г. Алматы',
    this.doctorName = 'Ахметова Г. С., участковый терапевт',
    this.osmsStatus = 'Застрахован в ОСМС · Льготное обеспечение ГОБМП',
    this.damumedId = 'DM-KZ-450312',
  });

  final String name;
  final String phone;
  final String iin;
  final String address;
  final int floor;
  final bool hasElevator;
  final GeoPoint location;
  final String clinicName;
  final String doctorName;
  final String osmsStatus;
  final String damumedId;

  PatientProfile copyWith({
    String? name,
    String? phone,
    String? iin,
    String? address,
    int? floor,
    bool? hasElevator,
    GeoPoint? location,
    String? clinicName,
    String? doctorName,
    String? osmsStatus,
    String? damumedId,
  }) =>
      PatientProfile(
        name: name ?? this.name,
        phone: phone ?? this.phone,
        iin: iin ?? this.iin,
        address: address ?? this.address,
        floor: floor ?? this.floor,
        hasElevator: hasElevator ?? this.hasElevator,
        location: location ?? this.location,
        clinicName: clinicName ?? this.clinicName,
        doctorName: doctorName ?? this.doctorName,
        osmsStatus: osmsStatus ?? this.osmsStatus,
        damumedId: damumedId ?? this.damumedId,
      );

  factory PatientProfile.fromJson(Map<String, dynamic> j) => PatientProfile(
        name: j['name'] as String,
        phone: j['phone'] as String,
        iin: j['iin'] as String,
        address: j['address'] as String,
        floor: j['floor'] as int,
        hasElevator: j['hasElevator'] as bool,
        location: GeoPoint((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
        clinicName: (j['clinicName'] as String?) ?? 'Городская поликлиника №5, г. Алматы',
        doctorName: (j['doctorName'] as String?) ?? 'Ахметова Г. С., участковый терапевт',
        osmsStatus: (j['osmsStatus'] as String?) ??
            'Застрахован в ОСМС · Льготное обеспечение ГОБМП',
        damumedId: (j['damumedId'] as String?) ?? 'DM-KZ-450312',
      );
}

/// Связанный аккаунт опекуна (взрослый ребёнок, родственник, соцработник).
class CaregiverContact {
  const CaregiverContact({
    required this.name,
    required this.relation,
    required this.phone,
  });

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
  const UserProfile({
    required this.patient,
    required this.caregiver,
    this.isAuthenticated = true,
    this.authMethod = AuthMethodType.damumed,
  });

  final PatientProfile patient;
  final CaregiverContact caregiver;
  final bool isAuthenticated;
  final AuthMethodType authMethod;

  UserProfile copyWith({
    PatientProfile? patient,
    CaregiverContact? caregiver,
    bool? isAuthenticated,
    AuthMethodType? authMethod,
  }) =>
      UserProfile(
        patient: patient ?? this.patient,
        caregiver: caregiver ?? this.caregiver,
        isAuthenticated: isAuthenticated ?? this.isAuthenticated,
        authMethod: authMethod ?? this.authMethod,
      );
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
