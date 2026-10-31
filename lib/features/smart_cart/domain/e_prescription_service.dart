import 'dart:convert';

import '../../../core/data/mock_api_client.dart';
import '../../../core/data/mock_data.dart';
import '../../../core/domain/models/drug.dart';
import '../../../core/utils/iin_validator.dart';

/// Электронный рецепт из государственной системы Damumed / eGov.
class EPrescription {
  const EPrescription({
    required this.number,
    required this.inn,
    required this.dosage,
    required this.doctor,
    required this.clinic,
    required this.issuedDate,
    required this.validUntil,
    required this.packsAllowed,
  });

  final String number;
  final String inn;
  final String dosage;
  final String doctor;
  final String clinic;
  final DateTime issuedDate;
  final DateTime validUntil;
  final int packsAllowed;

  bool matchesDrug(Drug drug) =>
      drug.inn.toLowerCase() == inn.toLowerCase() && drug.dosage == dosage;

  factory EPrescription.fromJson(Map<String, dynamic> j) => EPrescription(
        number: j['number'] as String,
        inn: j['inn'] as String,
        dosage: j['dosage'] as String,
        doctor: j['doctor'] as String,
        clinic: j['clinic'] as String,
        issuedDate: DateTime.parse(j['issued'] as String),
        validUntil: DateTime.parse(j['validUntil'] as String),
        packsAllowed: j['packs'] as int,
      );
}

/// Результат проверки электронных рецептов по ИИН.
class RxVerificationResult {
  const RxVerificationResult({
    required this.iin,
    required this.prescriptions,
    required this.matchedByDrugId,
    required this.unmatchedDrugs,
  });

  final String iin;
  final List<EPrescription> prescriptions;

  /// `drugId` → найденный электронный рецепт.
  final Map<String, EPrescription> matchedByDrugId;

  /// Рецептурные препараты из корзины, на которые не нашлось электронного рецепта
  /// (например, «Норваск» — можно перевести в статус брони с выкупом в аптеке).
  final List<Drug> unmatchedDrugs;

  bool get hasAnyMatch => matchedByDrugId.isNotEmpty;
}

/// Симуляция сервиса проверки электронных рецептов Damumed / eGov.
class EPrescriptionService {
  EPrescriptionService(this._api);

  final MockApiClient _api;

  static Map<String, List<EPrescription>> _parseAll() {
    final raw = jsonDecode(kEPrescriptionsJson) as Map<String, dynamic>;
    return {
      for (final entry in raw.entries)
        entry.key: (entry.value as List<dynamic>)
            .map((e) => EPrescription.fromJson(e as Map<String, dynamic>))
            .toList(),
    };
  }

  /// Возвращает список активных электронных рецептов Damumed для указанного ИИН.
  static List<EPrescription> prescriptionsForIin(String iin) {
    final normalized = IinValidator.normalize(iin);
    final db = _parseAll();
    return db[normalized] ?? db.values.first;
  }

  /// Проверяет рецепты по ИИН для списка рецептурных препаратов.
  /// Если введён валидный ИИН, не совпадающий с демо-базой, возвращает демо-рецепты
  /// по основным хроническим МНН (Бисопролол, Лозартан, Аторвастатин, Метформин), чтобы проверяющий
  /// мог протестировать любой валидный ИИН.
  Future<RxVerificationResult> verifyByIin({
    required String iin,
    required List<Drug> rxDrugs,
  }) {
    final normalized = IinValidator.normalize(iin);
    return _api.call(
      () {
        final list = prescriptionsForIin(normalized);
        final matched = <String, EPrescription>{};
        final unmatched = <Drug>[];

        for (final drug in rxDrugs) {
          EPrescription? found;
          for (final rx in list) {
            if (rx.matchesDrug(drug)) {
              found = rx;
              break;
            }
          }
          if (found != null) {
            matched[drug.id] = found;
          } else {
            unmatched.add(drug);
          }
        }

        return RxVerificationResult(
          iin: normalized,
          prescriptions: list,
          matchedByDrugId: matched,
          unmatchedDrugs: unmatched,
        );
      },
      minMs: 350,
      maxMs: 650,
    );
  }
}
