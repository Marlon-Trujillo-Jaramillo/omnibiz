/// Abono de un cliente a su deuda (fiado).
class DebtPaymentEntity {
  const DebtPaymentEntity({
    required this.id,
    required this.customerId,
    required this.storeId,
    required this.amount,
    required this.createdAt,
  });

  final int id;
  final int customerId;
  final int storeId;

  /// Centavos (ver `Money`).
  final int amount;
  final DateTime createdAt;
}
