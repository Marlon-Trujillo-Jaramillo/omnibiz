import '../entities/customer_entity.dart';
import '../entities/debt_payment_entity.dart';

abstract interface class CustomerRepository {
  Future<List<CustomerEntity>> getAll({required int storeId});
  Future<CustomerEntity?> getById(int id);
  Future<void> save(CustomerEntity customer);

  /// Elimina el cliente y sus abonos. Lanza [CustomerHasDebtException] si aún
  /// debe dinero: borrarlo haría desaparecer la cuenta por cobrar sin rastro.
  /// Fija el cupo de fiado (centavos, ≥ 0) o lo quita con null. Solo toca
  /// ese campo: no pisa la deuda aunque cambie al mismo tiempo.
  Future<void> setCreditLimit(int id, int? limit);

  Future<void> delete(int id);

  /// Abono a la deuda ([amount] en centavos), validado dentro de la
  /// transacción contra la deuda actual. Lanza [InvalidPaymentException] si
  /// es <= 0 o mayor que la deuda. En la misma transacción guarda el abono
  /// como movimiento (ver [getPayments]).
  Future<void> registerPayment(int id, int amount);

  /// Abonos del cliente, del más reciente al más antiguo. Los abonos hechos
  /// antes de que existiera este registro no aparecen (solo bajaron el saldo).
  Future<List<DebtPaymentEntity>> getPayments(int customerId, {int? limit});
}

class InvalidPaymentException implements Exception {
  const InvalidPaymentException(this.message);
  final String message;

  @override
  String toString() => 'InvalidPaymentException: $message';
}

class CustomerHasDebtException implements Exception {
  const CustomerHasDebtException(this.debt);

  /// Deuda pendiente en centavos.
  final int debt;

  @override
  String toString() => 'CustomerHasDebtException: debe $debt centavos';
}
