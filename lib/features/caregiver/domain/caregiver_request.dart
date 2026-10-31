import 'dart:convert';

import '../../../core/data/mock_data.dart';
import '../../../core/domain/models/drug.dart';
import '../../../core/domain/models/market_snapshot.dart';
import '../../../core/utils/formatters.dart';
import '../../smart_cart/domain/cart_item.dart';
import '../../smart_cart/domain/generic_matcher.dart';
import '../../smart_cart/domain/smart_cart_scenario.dart';

/// Степень риска лекарственного взаимодействия.
enum InteractionSeverity {
  high('Высокий риск', 'Требует консультации врача'),
  medium('Средний риск', 'Контролируйте самочувствие'),
  low('Низкий риск', 'Разнесите приём по времени');

  const InteractionSeverity(this.title, this.advice);
  final String title;
  final String advice;

  static InteractionSeverity fromCode(String code) => switch (code) {
        'high' => InteractionSeverity.high,
        'medium' => InteractionSeverity.medium,
        _ => InteractionSeverity.low,
      };
}

/// Предупреждение о взаимодействии двух препаратов в корзине.
class DrugInteractionWarning {
  const DrugInteractionWarning({
    required this.drugA,
    required this.drugB,
    required this.severity,
    required this.description,
  });

  final Drug drugA;
  final Drug drugB;
  final InteractionSeverity severity;
  final String description;
}

/// Статус заявки опекуну.
enum CaregiverRequestStatus {
  pendingReview('Ожидает проверки и оплаты'),
  paid('Оплачено опекуном'),
  pharmacistRequested('Запрошена консультация фармацевта');

  const CaregiverRequestStatus(this.title);
  final String title;
}

/// Заявка от пожилого родственника («Пациента») взрослому ребёнку или соцработнику («Опекуну»).
class CaregiverRequest {
  const CaregiverRequest({
    required this.id,
    required this.patientName,
    required this.patientPhone,
    required this.patientAddress,
    required this.createdAt,
    required this.items,
    required this.selectedScenario,
    required this.status,
    this.noteFromPatient,
    this.hasPrescriptionPhoto = false,
    this.paidAt,
    this.paymentMethodTitle,
  });

  final String id;
  final String patientName;
  final String patientPhone;
  final String patientAddress;
  final DateTime createdAt;
  final List<CartItem> items;
  final ScenarioType selectedScenario;
  final CaregiverRequestStatus status;
  final String? noteFromPatient;
  final bool hasPrescriptionPhoto;
  final DateTime? paidAt;
  final String? paymentMethodTitle;

  bool get isPaid => status == CaregiverRequestStatus.paid;

  /// Кодирует корзину в компактный payload для Deep Link: `d05:1:v,d13:1:n,d09:1:p`
  String toPayloadParam() => items.map((i) {
        final rxCode = switch (i.rxStatus) {
          RxStatus.notRequired => 'n',
          RxStatus.pending => 'p',
          RxStatus.verified => 'v',
          RxStatus.reserved => 'r',
        };
        return '${i.drug.id}:${i.quantity}:$rxCode';
      }).join(',');

  /// Deep Link для отправки через WhatsApp / SMS / пуш.
  String get deepLinkUrl =>
      'pharmall://pharmall.kz/caregiver?req=$id&sc=${selectedScenario.name}&items=${Uri.encodeComponent(toPayloadParam())}';

  /// Готовый текст сообщения для отправки родственнику.
  String buildShareMessage({required int totalAmount}) {
    final list = items.map((i) => '• ${i.drug.displayName} (${i.quantity} уп.)').join('\n');
    return 'Привет! Мне нужно заказать лекарства в Pharmall:\n'
        '$list\n'
        'Итого по умной корзине: ${formatTenge(totalAmount)}.\n'
        'Проверь, пожалуйста, совместимость и оплати по ссылке:\n'
        '$deepLinkUrl';
  }

  CaregiverRequest copyWith({
    List<CartItem>? items,
    ScenarioType? selectedScenario,
    CaregiverRequestStatus? status,
    String? noteFromPatient,
    bool? hasPrescriptionPhoto,
    DateTime? paidAt,
    String? paymentMethodTitle,
  }) =>
      CaregiverRequest(
        id: id,
        patientName: patientName,
        patientPhone: patientPhone,
        patientAddress: patientAddress,
        createdAt: createdAt,
        items: items ?? this.items,
        selectedScenario: selectedScenario ?? this.selectedScenario,
        status: status ?? this.status,
        noteFromPatient: noteFromPatient ?? this.noteFromPatient,
        hasPrescriptionPhoto: hasPrescriptionPhoto ?? this.hasPrescriptionPhoto,
        paidAt: paidAt ?? this.paidAt,
        paymentMethodTitle: paymentMethodTitle ?? this.paymentMethodTitle,
      );
}

/// Напоминание о приёме лекарств в рамках подписки «Забота Плюс».
class PillScheduleEntry {
  const PillScheduleEntry({
    required this.id,
    required this.timeLabel,
    required this.drugName,
    required this.dosageInstruction,
    required this.takenToday,
  });

  final String id;
  final String timeLabel;
  final String drugName;
  final String dosageInstruction;
  final bool takenToday;

  PillScheduleEntry copyWith({bool? takenToday}) => PillScheduleEntry(
        id: id,
        timeLabel: timeLabel,
        drugName: drugName,
        dosageInstruction: dosageInstruction,
        takenToday: takenToday ?? this.takenToday,
      );
}

/// Состояние подписки «Забота Плюс» (1 500 ₸/мес).
class CarePlusSubscription {
  const CarePlusSubscription({
    required this.isActive,
    required this.autoReorderEnabled,
    required this.nextDeliveryDate,
    required this.monthlySavedAmount,
    required this.pillSchedule,
  });

  final bool isActive;
  final bool autoReorderEnabled;
  final DateTime nextDeliveryDate;
  final int monthlySavedAmount;
  final List<PillScheduleEntry> pillSchedule;

  CarePlusSubscription copyWith({
    bool? isActive,
    bool? autoReorderEnabled,
    DateTime? nextDeliveryDate,
    int? monthlySavedAmount,
    List<PillScheduleEntry>? pillSchedule,
  }) =>
      CarePlusSubscription(
        isActive: isActive ?? this.isActive,
        autoReorderEnabled: autoReorderEnabled ?? this.autoReorderEnabled,
        nextDeliveryDate: nextDeliveryDate ?? this.nextDeliveryDate,
        monthlySavedAmount: monthlySavedAmount ?? this.monthlySavedAmount,
        pillSchedule: pillSchedule ?? this.pillSchedule,
      );
}

/// Проверка лекарственной совместимости и доступных дженериков для дашборда опекуна.
abstract final class CaregiverSafetyAnalyzer {
  static List<DrugInteractionWarning> analyzeInteractions(List<CartItem> items) {
    final raw = jsonDecode(kInteractionsJson) as List<dynamic>;
    final warnings = <DrugInteractionWarning>[];

    for (var i = 0; i < items.length; i++) {
      for (var j = i + 1; j < items.length; j++) {
        final drugA = items[i].drug;
        final drugB = items[j].drug;
        for (final entry in raw) {
          final map = entry as Map<String, dynamic>;
          final a = (map['a'] as String).toLowerCase();
          final b = (map['b'] as String).toLowerCase();
          final innA = drugA.inn.toLowerCase();
          final innB = drugB.inn.toLowerCase();
          final match = (innA == a && innB == b) || (innA == b && innB == a);
          if (match) {
            warnings.add(DrugInteractionWarning(
              drugA: drugA,
              drugB: drugB,
              severity: InteractionSeverity.fromCode(map['severity'] as String),
              description: map['text'] as String,
            ));
          }
        }
      }
    }
    return warnings;
  }

  static List<GenericMatch> findAvailableGenerics(
    List<CartItem> items,
    MarketSnapshot market,
  ) {
    final matches = <GenericMatch>[];
    for (final item in items) {
      final m = GenericMatcher.findCheaperGeneric(
        item.drug,
        market,
        quantity: item.quantity,
      );
      if (m != null) matches.add(m);
    }
    return matches;
  }
}
