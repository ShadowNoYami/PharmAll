import 'package:flutter/material.dart';

import '../../smart_cart/domain/order_pricing.dart';
import '../../smart_cart/domain/smart_cart_scenario.dart';

/// Специальные инструкции инклюзивной доставки «В руки».
class InclusiveDeliveryOptions {
  const InclusiveDeliveryOptions({
    this.hearingImpaired = false,
    this.mobilityImpaired = false,
    this.visuallyImpaired = false,
    this.leaveAtDoorForbidden = true,
    this.customCourierNote = '',
  });

  /// 🔇 «Слабослышащий клиент — не звонить, только писать в чат / стучать в дверь».
  final bool hearingImpaired;

  /// ♿ «Маломобильный клиент — увеличенное время ожидания у двери (до 10 мин), обязательный подъем на этаж».
  final bool mobilityImpaired;

  /// 👁️ «Незрячий клиент — озвучить список препаратов и сроки годности при передаче».
  final bool visuallyImpaired;

  /// Лекарства передаются строго в руки (не оставлять у двери).
  final bool leaveAtDoorForbidden;
  final String customCourierNote;

  bool get hasAnyInstruction =>
      hearingImpaired || mobilityImpaired || visuallyImpaired || customCourierNote.isNotEmpty;

  List<String> get activeInstructions => [
        if (hearingImpaired)
          'Слабослышащий клиент — не звонить, писать в чат / громко постучать в дверь',
        if (mobilityImpaired)
          'Маломобильный клиент — ожидание у двери до 10 мин, обязательный подъём на этаж',
        if (visuallyImpaired)
          'Незрячий клиент — вслух зачитать названия препаратов и сроки годности при передаче',
        if (customCourierNote.trim().isNotEmpty) customCourierNote.trim(),
      ];

  InclusiveDeliveryOptions copyWith({
    bool? hearingImpaired,
    bool? mobilityImpaired,
    bool? visuallyImpaired,
    bool? leaveAtDoorForbidden,
    String? customCourierNote,
  }) =>
      InclusiveDeliveryOptions(
        hearingImpaired: hearingImpaired ?? this.hearingImpaired,
        mobilityImpaired: mobilityImpaired ?? this.mobilityImpaired,
        visuallyImpaired: visuallyImpaired ?? this.visuallyImpaired,
        leaveAtDoorForbidden: leaveAtDoorForbidden ?? this.leaveAtDoorForbidden,
        customCourierNote: customCourierNote ?? this.customCourierNote,
      );
}

/// Способы оплаты (для снятия барьера недоверия у пожилых).
enum PaymentMethodType {
  caregiverLink(
    'Оплата Опекуном (удалённая ссылка)',
    'Отправим собранную корзину взрослому ребёнку или родственнику на проверку и оплату',
    Icons.family_restroom_rounded,
  ),
  kaspiOrCardOnline(
    'Kaspi Pay / Банковская карта онлайн',
    'Мгновенная оплата через Kaspi.kz или карту любого банка РК',
    Icons.qr_code_2_rounded,
  ),
  uponReceipt(
    'Оплата при получении (после проверки упаковок)',
    'Наличными или Kaspi QR курьеру только после проверки сроков годности',
    Icons.payments_outlined,
  );

  const PaymentMethodType(this.title, this.subtitle, this.icon);

  final String title;
  final String subtitle;
  final IconData icon;
}

/// Оформленный заказ.
class CompletedOrder {
  const CompletedOrder({
    required this.orderNumber,
    required this.createdAt,
    required this.scenario,
    required this.pricing,
    required this.deliveryOptions,
    required this.paymentMethod,
    required this.recipientAddress,
    this.reservationCode,
    this.sentToCaregiverName,
  });

  final String orderNumber;
  final DateTime createdAt;
  final SmartCartScenario scenario;
  final OrderPricing pricing;
  final InclusiveDeliveryOptions deliveryOptions;
  final PaymentMethodType paymentMethod;
  final String recipientAddress;

  /// Код брони в аптеке, если в заказе есть рецептурная позиция со статусом «Бронь».
  final String? reservationCode;

  /// Имя опекуна, если выбран способ «Оплата Опекуном».
  final String? sentToCaregiverName;
}
