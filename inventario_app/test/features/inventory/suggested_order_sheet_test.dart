import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/inventory/presentation/providers/products_notifier.dart';
import 'package:inventario_app/features/inventory/presentation/widgets/suggested_order_sheet.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';

class _FakeProducts extends ProductsNotifier {
  _FakeProducts(this.products);
  final List<ProductEntity> products;

  @override
  Future<List<ProductEntity>> build() async => products;
}

ProductEntity _product(int id, String name, int stock) => ProductEntity(
  id: id,
  name: name,
  category: 'General',
  price: 3000,
  costPrice: 2000,
  stock: stock,
  sku: 'SKU-$id',
  variants: const [],
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  storeId: 1,
);

SaleEntity _sale(int productId, int qty) => SaleEntity(
  id: 0,
  items: [
    SaleItemEntity(
      productId: productId,
      productName: 'x',
      quantity: qty,
      unitPrice: 3000,
      totalPrice: 3000 * qty,
      selectedVariants: const [],
    ),
  ],
  totalAmount: 3000 * qty,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.cash,
  businessContext: 'generic',
  createdAt: DateTime(2026, 11, 20),
  storeId: 1,
  currencyCode: 'COP',
);

Future<void> _pump(
  WidgetTester tester, {
  required List<ProductEntity> products,
  required List<SaleEntity> sales,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        productsProvider.overrideWith(() => _FakeProducts(products)),
        salesInRangeProvider.overrideWith((ref, range) async => sales),
      ],
      child: MaterialApp(
        theme: OmniTheme.light(),
        home: const Scaffold(body: SuggestedOrderSheet()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lista lo que hay que pedir con el costo estimado', (
    tester,
  ) async {
    await _pump(
      tester,
      products: [_product(1, 'Leche', 2), _product(2, 'Arroz', 100)],
      sales: [_sale(1, 28), _sale(2, 2)],
    );

    // Leche: 1/día → meta 14, hay 2 → pedir 12 a $20 = $240.
    expect(find.text('Leche'), findsOneWidget);
    expect(find.text('Pedir 12'), findsOneWidget);
    expect(find.text('Arroz'), findsNothing);
    expect(find.textContaining('240'), findsOneWidget);
    expect(find.text('Enviar al proveedor'), findsOneWidget);
  });

  testWidgets('sin nada que pedir muestra el estado vacío', (tester) async {
    await _pump(tester, products: [_product(1, 'Leche', 50)], sales: []);
    expect(find.text('No hace falta pedir nada'), findsOneWidget);
    expect(find.text('Enviar al proveedor'), findsNothing);
  });
}
