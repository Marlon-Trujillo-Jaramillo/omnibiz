import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/inventory/domain/suggested_order.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

ProductEntity _product(int id, {required int stock, int costPrice = 1000}) =>
    ProductEntity(
      id: id,
      name: 'Producto $id',
      category: 'General',
      price: 3000,
      costPrice: costPrice,
      stock: stock,
      sku: 'SKU-$id',
      variants: const [],
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      storeId: 1,
    );

SaleEntity _sale(Map<int, int> qtyByProduct) => SaleEntity(
  id: 0,
  items: [
    for (final e in qtyByProduct.entries)
      SaleItemEntity(
        productId: e.key,
        productName: 'Producto ${e.key}',
        quantity: e.value,
        unitPrice: 3000,
        totalPrice: 3000 * e.value,
        selectedVariants: const [],
      ),
  ],
  totalAmount: 0,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.cash,
  businessContext: 'generic',
  createdAt: DateTime(2026, 11, 20),
  storeId: 1,
  currencyCode: 'COP',
);

void main() {
  test('pide lo que falta para cubrir 14 días al ritmo de 28', () {
    // 56 vendidas en 28 días = 2/día → meta 28; hay 10 → pedir 18.
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: 10)],
      sales: [
        _sale({1: 30}),
        _sale({1: 26}),
      ],
    );
    expect(lines.single.quantity, 18);
    expect(lines.single.soldInWindow, 56);
    expect(lines.single.estimatedCost, 18 * 1000);
  });

  test('con poca venta, la meta es al menos el umbral de stock bajo', () {
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: 0)],
      sales: [
        _sale({1: 1}),
      ],
    );
    expect(lines.single.quantity, AppConstants.lowStockThreshold);
  });

  test('stock negativo cuenta como cero', () {
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: -3)],
      sales: [
        _sale({1: 1}),
      ],
    );
    expect(lines.single.quantity, AppConstants.lowStockThreshold);
  });

  test('no sugiere lo que no se vendió ni lo que ya alcanza', () {
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: 0), _product(2, stock: 100)],
      sales: [
        _sale({2: 28}),
      ],
    );
    expect(lines, isEmpty);
  });

  test('lo que se agota antes va primero', () {
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: 4), _product(2, stock: 1)],
      sales: [
        _sale({1: 56, 2: 28}),
      ],
    );
    // Producto 2: 1 unidad a 1/día = 1 día; producto 1: 4 a 2/día = 2 días.
    expect(lines.map((l) => l.product.id), [2, 1]);
  });

  test('el mensaje para el proveedor lista cantidades y nombres', () {
    final lines = SuggestedOrder.compute(
      products: [_product(1, stock: 0)],
      sales: [
        _sale({1: 1}),
      ],
    );
    final msg = SuggestedOrder.message(lines, storeName: 'Tienda Lupe');
    expect(msg, contains('para Tienda Lupe'));
    expect(msg, contains('• 5 × Producto 1'));
  });
}
