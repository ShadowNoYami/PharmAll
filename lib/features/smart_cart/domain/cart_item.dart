import '../../../core/domain/models/drug.dart';

/// Статус рецептурной позиции.
enum RxStatus {
  /// Безрецептурный препарат.
  notRequired,

  /// Рецептурный, решение ещё не выбрано.
  pending,

  /// Электронный рецепт найден и проверен (Damumed / eGov) — можно доставить.
  verified,

  /// Бронь по фиксированной цене с выкупом в аптеке (лично или доверенным лицом).
  reserved,
}

/// Позиция корзины.
class CartItem {
  const CartItem({
    required this.drug,
    required this.quantity,
    required this.rxStatus,
    this.ePrescriptionNumber,
  });

  factory CartItem.create(Drug drug, {int quantity = 1}) => CartItem(
        drug: drug,
        quantity: quantity,
        rxStatus: drug.isRx ? RxStatus.pending : RxStatus.notRequired,
      );

  final Drug drug;
  final int quantity;
  final RxStatus rxStatus;

  /// Номер электронного рецепта, если позиция подтверждена.
  final String? ePrescriptionNumber;

  /// Позицию можно доставить курьером (бронь выкупается в аптеке).
  bool get isDeliverable => rxStatus != RxStatus.reserved;

  bool get needsRxDecision => rxStatus == RxStatus.pending;

  CartItem copyWith({
    Drug? drug,
    int? quantity,
    RxStatus? rxStatus,
    String? ePrescriptionNumber,
    bool clearPrescription = false,
  }) =>
      CartItem(
        drug: drug ?? this.drug,
        quantity: quantity ?? this.quantity,
        rxStatus: rxStatus ?? this.rxStatus,
        ePrescriptionNumber:
            clearPrescription ? null : (ePrescriptionNumber ?? this.ePrescriptionNumber),
      );
}
