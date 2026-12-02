class CustomerEntity {
  const CustomerEntity({
    required this.id,
    required this.name,
    required this.totalDebt,
    required this.createdAt,
    required this.storeId,
    this.phone,
    this.email,
    this.lastTransaction,
    this.creditLimit,
  });

  final int id;
  final String name;

  /// Centavos (ver `Money`).
  final int totalDebt;
  final DateTime createdAt;
  final int storeId;
  final String? phone;
  final String? email;
  final DateTime? lastTransaction;

  /// Cupo máximo de fiado en centavos; null = sin límite.
  final int? creditLimit;

  bool get hasDebt => totalDebt > 0;

  /// Lo que aún se le puede fiar; null si no tiene cupo.
  int? get creditAvailable => creditLimit == null
      ? null
      : (creditLimit! - totalDebt).clamp(0, creditLimit!);

  /// Si fiarle [amount] más lo pasaría de su cupo.
  bool exceedsCredit(int amount) =>
      creditLimit != null && totalDebt + amount > creditLimit!;

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  CustomerEntity copyWith({
    int? id,
    String? name,
    int? totalDebt,
    DateTime? createdAt,
    int? storeId,
    String? phone,
    String? email,
    DateTime? lastTransaction,
  }) {
    return CustomerEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      totalDebt: totalDebt ?? this.totalDebt,
      createdAt: createdAt ?? this.createdAt,
      storeId: storeId ?? this.storeId,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      lastTransaction: lastTransaction ?? this.lastTransaction,
      creditLimit: creditLimit,
    );
  }
}
