import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/sales/presentation/providers/cart_notifier.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

/// Sucursal en memoria (sin almacenamiento seguro).
class _FakeCurrentStore extends CurrentStoreNotifier {
  @override
  int? build() => 1;

  @override
  Future<void> set(int storeId) async => state = storeId;
}

ProductEntity _product({int id = 7, String name = 'Café'}) => ProductEntity(
  id: id,
  name: name,
  category: 'General',
  price: 3000,
  costPrice: 1000,
  stock: 10,
  sku: 'SKU-$id',
  variants: const [],
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  storeId: 1,
);

void main() {
  test(
    'cambiar de sucursal vacía el carrito y el cliente seleccionado',
    () async {
      final c = ProviderContainer(
        overrides: [currentStoreProvider.overrideWith(_FakeCurrentStore.new)],
      );
      addTearDown(c.dispose);

      c.read(cartProvider.notifier)
        ..addProduct(_product())
        ..selectCustomer(3);
      expect(c.read(cartProvider).items, hasLength(1));

      await c.read(currentStoreProvider.notifier).set(2);

      expect(c.read(cartProvider).items, isEmpty);
      expect(c.read(cartProvider).selectedCustomerId, isNull);
    },
  );

  test('re-seleccionar la misma sucursal conserva el carrito', () async {
    final c = ProviderContainer(
      overrides: [currentStoreProvider.overrideWith(_FakeCurrentStore.new)],
    );
    addTearDown(c.dispose);

    c.read(cartProvider.notifier).addProduct(_product());
    await c.read(currentStoreProvider.notifier).set(1);

    expect(c.read(cartProvider).items, hasLength(1));
  });

  group('quitar con deshacer', () {
    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [currentStoreProvider.overrideWith(_FakeCurrentStore.new)],
      );
      addTearDown(c.dispose);
      c.read(cartProvider.notifier)
        ..addProduct(_product(id: 1, name: 'Pan'))
        ..addProduct(_product(id: 2, name: 'Leche'))
        ..addProduct(_product(id: 3, name: 'Arroz'))
        ..increase(2);
      return c;
    }

    List<int> ids(ProviderContainer c) =>
        c.read(cartProvider).items.map((i) => i.productId).toList();

    test('deshacer devuelve la línea a su lugar con su cantidad', () {
      final c = container();
      c.read(cartProvider.notifier).removeWithUndo(2);
      expect(ids(c), [1, 3]);
      expect(c.read(cartProvider).lastRemoved?.item.productName, 'Leche');

      c.read(cartProvider.notifier).undoRemove();
      expect(ids(c), [1, 2, 3]);
      expect(c.read(cartProvider).items[1].quantity, 2);
      expect(c.read(cartProvider).lastRemoved, isNull);
    });

    test('si el producto se volvió a agregar, deshacer no lo duplica', () {
      final c = container();
      final cart = c.read(cartProvider.notifier)..removeWithUndo(2);
      cart.addProduct(_product(id: 2, name: 'Leche'));
      cart.undoRemove();
      expect(ids(c).where((id) => id == 2), hasLength(1));
    });

    test('vaciar el carrito (venta) descarta el deshacer', () {
      final c = container();
      c.read(cartProvider.notifier)
        ..removeWithUndo(1)
        ..clear();
      expect(c.read(cartProvider).lastRemoved, isNull);
    });

    test('descartar el aviso no toca las líneas', () {
      final c = container();
      c.read(cartProvider.notifier)
        ..removeWithUndo(3)
        ..dismissUndo();
      expect(ids(c), [1, 2]);
      expect(c.read(cartProvider).lastRemoved, isNull);
    });
  });
}
