import 'package:inventario_app/features/customers/data/models/debt_payment_model.dart';
import 'package:inventario_app/features/customers/domain/entities/debt_payment_entity.dart';

extension DebtPaymentModelMapper on DebtPayment {
  DebtPaymentEntity toEntity() => DebtPaymentEntity(
    id: id,
    customerId: customerId,
    storeId: storeId,
    amount: amount,
    createdAt: createdAt,
  );
}
