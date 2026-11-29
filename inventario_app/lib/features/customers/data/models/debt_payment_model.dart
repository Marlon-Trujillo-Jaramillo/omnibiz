class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.customerId,
    required this.storeId,
    required this.amount,
    required this.createdAt,
  });

  final int id;
  final int customerId;
  final int storeId;

  /// Centavos.
  final int amount;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
    'customerId': customerId,
    'storeId': storeId,
    'amount': amount,
    'createdAt': createdAt.toIso8601String(),
  };

  static DebtPayment fromMap(int id, Map<String, dynamic> map) => DebtPayment(
    id: id,
    customerId: map['customerId'] as int,
    storeId: map['storeId'] as int,
    amount: map['amount'] as int,
    createdAt: DateTime.parse(map['createdAt'] as String),
  );
}
