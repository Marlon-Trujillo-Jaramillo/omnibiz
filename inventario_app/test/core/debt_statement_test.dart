import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/debt_statement_service.dart';
import 'package:inventario_app/core/utils/app_currency.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/customers/domain/entities/debt_payment_entity.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

/// PNG válido de 1×1.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

SaleEntity _sale(int id, int items) => SaleEntity(
  id: id,
  items: [
    for (var i = 1; i <= items; i++)
      SaleItemEntity(
        productId: i,
        productName: 'Producto $i',
        quantity: i,
        unitPrice: 1000,
        totalPrice: 1000 * i,
        selectedVariants: const [],
      ),
  ],
  totalAmount: 500000,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.credit,
  businessContext: 'generic',
  createdAt: DateTime(2026, 11, 20),
  storeId: 1,
  currencyCode: 'COP',
  customerId: 3,
);

DebtStatement _statement({
  List<SaleEntity> sales = const [],
  List<DebtPaymentEntity> payments = const [],
  String? brebKey,
  Uint8List? qr,
}) => DebtStatement(
  customer: CustomerEntity(
    id: 3,
    name: 'Doña Lupe Pérez',
    totalDebt: 1250000,
    createdAt: DateTime(2026),
    storeId: 1,
  ),
  creditSales: sales,
  payments: payments,
  currency: AppCurrency.fromCode('COP'),
  generatedAt: DateTime(2026, 11, 28),
  storeName: 'Tienda La 10',
  brebKey: brebKey,
  brebQrPng: qr,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('nombre de archivo con el cliente y la fecha', () {
    expect(_statement().fileName, 'estado_cuenta_doña_lupe_pérez_20261128.pdf');
  });

  test('resumen de productos corta después de dos', () {
    expect(DebtStatement.itemsSummary(_sale(1, 1)), '1x Producto 1');
    expect(
      DebtStatement.itemsSummary(_sale(1, 4)),
      '1x Producto 1, 2x Producto 2 y 2 más',
    );
  });

  test('genera un PDF sin compras ni Bre-B', () async {
    final bytes = await DebtStatementService.buildPdf(_statement());
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('genera un PDF con compras, llave y QR', () async {
    final bytes = await DebtStatementService.buildPdf(
      _statement(
        sales: [for (var i = 1; i <= 45; i++) _sale(i, 3)],
        brebKey: '@tiendala10',
        qr: _png,
      ),
    );
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('mezcla compras y abonos del más reciente al más antiguo', () {
    final s = _statement(
      sales: [_sale(7, 1)],
      payments: [
        DebtPaymentEntity(
          id: 1,
          customerId: 3,
          storeId: 1,
          amount: 20000,
          createdAt: DateTime(2026, 11, 25),
        ),
        DebtPaymentEntity(
          id: 2,
          customerId: 3,
          storeId: 1,
          amount: 10000,
          createdAt: DateTime(2026, 11, 10),
        ),
      ],
    );
    final m = s.movements;
    expect(m.map((e) => e.detail), [
      'Abono',
      'Compra #7 · 1x Producto 1',
      'Abono',
    ]);
    expect(m.first.payment, 20000);
    expect(m.first.charge, isNull);
    expect(m[1].charge, 500000);
  });

  test('genera un PDF con más movimientos de los que caben', () async {
    final bytes = await DebtStatementService.buildPdf(
      _statement(
        sales: [for (var i = 1; i <= 30; i++) _sale(i, 2)],
        payments: [
          for (var i = 1; i <= 20; i++)
            DebtPaymentEntity(
              id: i,
              customerId: 3,
              storeId: 1,
              amount: 1000,
              createdAt: DateTime(2026, 10, i),
            ),
        ],
      ),
    );
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });
}
