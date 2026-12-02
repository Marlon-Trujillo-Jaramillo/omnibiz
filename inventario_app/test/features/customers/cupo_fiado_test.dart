import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/features/customers/data/repositories/sembast_customer_repository.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/sales/data/repositories/sembast_sale_repository.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/features/sales/domain/repositories/sale_repository.dart';
import 'package:sembast/sembast_memory.dart';

int _n = 0;

SaleEntity _fiado(int total, {int customerId = 1}) => SaleEntity(
  id: 0,
  items: [
    SaleItemEntity(
      productId: 1,
      productName: 'Arroz',
      quantity: 1,
      unitPrice: total,
      totalPrice: total,
      selectedVariants: const [],
    ),
  ],
  totalAmount: total,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.credit,
  businessContext: 'generic',
  createdAt: DateTime(2026, 12, 2),
  storeId: 1,
  currencyCode: 'COP',
  customerId: customerId,
);

void main() {
  late Database db;
  late SembastSaleRepository ventas;
  late SembastCustomerRepository clientes;

  setUp(() async {
    db = await databaseFactoryMemory.openDatabase('cupo_${_n++}.db');
    addTearDown(db.close);
    ventas = SembastSaleRepository(db);
    clientes = SembastCustomerRepository(db);
    await intMapStoreFactory.store('products').record(1).put(db, {
      'name': 'Arroz',
      'stock': 100,
      'storeId': 1,
    });
    await intMapStoreFactory.store('customers').record(1).put(db, {
      'name': 'Doña Marta',
      'totalDebt': 30000,
      'createdAt': DateTime(2026).toIso8601String(),
      'storeId': 1,
      'creditLimit': 50000,
    });
  });

  Future<CustomerEntity> marta() async => (await clientes.getById(1))!;

  group('entidad', () {
    final c = CustomerEntity(
      id: 1,
      name: 'Marta',
      totalDebt: 30000,
      createdAt: DateTime(2026),
      storeId: 1,
      creditLimit: 50000,
    );

    test('disponible = cupo − deuda, nunca negativo', () {
      expect(c.creditAvailable, 20000);
      expect(c.copyWith(totalDebt: 70000).creditAvailable, 0);
    });

    test('exceder: justo en el cupo vale, un peso más no', () {
      expect(c.exceedsCredit(20000), isFalse);
      expect(c.exceedsCredit(20001), isTrue);
    });

    test('sin cupo no hay límite', () {
      final libre = CustomerEntity(
        id: 2,
        name: 'Juan',
        totalDebt: 999999,
        createdAt: DateTime(2026),
        storeId: 1,
      );
      expect(libre.creditAvailable, isNull);
      expect(libre.exceedsCredit(1 << 30), isFalse);
    });
  });

  test('fiar hasta el cupo se permite y suma la deuda', () async {
    await ventas.commitSale(_fiado(20000));
    expect((await marta()).totalDebt, 50000);
  });

  test('pasarse del cupo se rechaza y no escribe nada', () async {
    await expectLater(
      ventas.commitSale(_fiado(20001)),
      throwsA(isA<CreditLimitRejection>()),
    );
    expect((await marta()).totalDebt, 30000);
    final stock = await intMapStoreFactory.store('products').record(1).get(db);
    expect(stock!['stock'], 100, reason: 'la transacción se revierte');
    expect(await intMapStoreFactory.store('sales').count(db), 0);
  });

  test('dos ventas fiadas seguidas no pasan el cupo entre las dos', () async {
    await ventas.commitSale(_fiado(15000));
    await expectLater(
      ventas.commitSale(_fiado(15000)),
      throwsA(isA<CreditLimitRejection>()),
    );
    expect((await marta()).totalDebt, 45000);
  });

  test('setCreditLimit cambia solo el cupo y null lo quita', () async {
    await clientes.setCreditLimit(1, 80000);
    expect((await marta()).creditLimit, 80000);
    expect((await marta()).totalDebt, 30000);
    await clientes.setCreditLimit(1, null);
    expect((await marta()).creditLimit, isNull);
    await ventas.commitSale(_fiado(500000));
    expect((await marta()).totalDebt, 530000);
  });

  test('un cupo negativo se rechaza', () {
    expect(() => clientes.setCreditLimit(1, -1), throwsA(anything));
  });
}
