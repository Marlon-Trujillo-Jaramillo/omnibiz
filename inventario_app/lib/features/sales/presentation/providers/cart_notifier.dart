import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

// ── Session state ──────────────────────────────────────────────────────────────

/// Línea quitada del carrito que todavía se puede deshacer.
class RemovedCartItem {
  const RemovedCartItem(this.item, this.index);

  final CartItemEntity item;

  /// Posición que ocupaba, para devolverla al mismo lugar.
  final int index;
}

class PosSessionState {
  const PosSessionState({
    this.items = const [],
    this.selectedCustomerId,
    this.lastRemoved,
  });

  final List<CartItemEntity> items;
  final int? selectedCustomerId;

  /// Última línea quitada, mientras se ofrece "Deshacer". Se pierde al vaciar
  /// el carrito (venta registrada, cambio de sucursal).
  final RemovedCartItem? lastRemoved;

  PosSessionState copyWith({
    List<CartItemEntity>? items,
    int? selectedCustomerId,
    bool clearCustomer = false,
    RemovedCartItem? lastRemoved,
    bool clearLastRemoved = false,
  }) {
    return PosSessionState(
      items: items ?? this.items,
      selectedCustomerId: clearCustomer
          ? null
          : (selectedCustomerId ?? this.selectedCustomerId),
      lastRemoved: clearLastRemoved ? null : (lastRemoved ?? this.lastRemoved),
    );
  }

  /// Centavos.
  int get total => items.fold(0, (sum, i) => sum + i.totalPrice);
  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);
}

// ── Provider ───────────────────────────────────────────────────────────────────

final cartProvider = NotifierProvider<CartNotifier, PosSessionState>(
  CartNotifier.new,
);

// ── Notifier ───────────────────────────────────────────────────────────────────

class CartNotifier extends Notifier<PosSessionState> {
  /// El carrito pertenece a una sucursal: al cambiar de sucursal se vacía
  /// (sus productos/cliente no existen en la otra).
  @override
  PosSessionState build() {
    ref.watch(currentStoreProvider);
    return const PosSessionState();
  }

  void addProduct(ProductEntity product, {List<String> variants = const []}) {
    final idx = state.items.indexWhere((i) => i.productId == product.id);
    if (idx >= 0) {
      state = state.copyWith(
        items: [
          for (int i = 0; i < state.items.length; i++)
            if (i == idx)
              state.items[i].copyWith(quantity: state.items[i].quantity + 1)
            else
              state.items[i],
        ],
      );
    } else {
      state = state.copyWith(
        items: [
          ...state.items,
          CartItemEntity(
            productId: product.id,
            productName: product.name,
            quantity: 1,
            unitPrice: product.price,
            selectedVariants: variants,
          ),
        ],
      );
    }
  }

  void increase(int productId) {
    final idx = state.items.indexWhere((i) => i.productId == productId);
    if (idx < 0) return;
    state = state.copyWith(
      items: [
        for (int i = 0; i < state.items.length; i++)
          if (i == idx)
            state.items[i].copyWith(quantity: state.items[i].quantity + 1)
          else
            state.items[i],
      ],
    );
  }

  void decrease(int productId) {
    final idx = state.items.indexWhere((i) => i.productId == productId);
    if (idx < 0) return;
    if (state.items[idx].quantity <= 1) {
      remove(productId);
      return;
    }
    state = state.copyWith(
      items: [
        for (int i = 0; i < state.items.length; i++)
          if (i == idx)
            state.items[i].copyWith(quantity: state.items[i].quantity - 1)
          else
            state.items[i],
      ],
    );
  }

  void remove(int productId) {
    state = state.copyWith(
      items: state.items.where((i) => i.productId != productId).toList(),
    );
  }

  /// Quita la línea y la guarda para poder deshacerlo ([undoRemove]).
  void removeWithUndo(int productId) {
    final idx = state.items.indexWhere((i) => i.productId == productId);
    if (idx < 0) return;
    final item = state.items[idx];
    state = state.copyWith(
      items: [...state.items]..removeAt(idx),
      lastRemoved: RemovedCartItem(item, idx),
    );
  }

  /// Devuelve la última línea quitada a su posición. Si mientras tanto el
  /// producto se volvió a agregar, no la duplica.
  void undoRemove() {
    final removed = state.lastRemoved;
    if (removed == null) return;
    final alreadyBack = state.items.any(
      (i) => i.productId == removed.item.productId,
    );
    final items = [...state.items];
    if (!alreadyBack) {
      items.insert(removed.index.clamp(0, items.length), removed.item);
    }
    state = state.copyWith(items: items, clearLastRemoved: true);
  }

  /// Deja de ofrecer "Deshacer".
  void dismissUndo() {
    if (state.lastRemoved == null) return;
    state = state.copyWith(clearLastRemoved: true);
  }

  /// Sets the exact quantity for an item already in the cart.
  /// A quantity of 0 or less removes the item.
  void setQuantity(int productId, int quantity) {
    if (quantity <= 0) {
      remove(productId);
      return;
    }
    final idx = state.items.indexWhere((i) => i.productId == productId);
    if (idx < 0) return;
    state = state.copyWith(
      items: [
        for (int i = 0; i < state.items.length; i++)
          if (i == idx)
            state.items[i].copyWith(quantity: quantity)
          else
            state.items[i],
      ],
    );
  }

  /// Adds [quantity] units of [product] in one shot instead of tapping
  /// the product tile repeatedly.
  void addProductQuantity(
    ProductEntity product,
    int quantity, {
    List<String> variants = const [],
  }) {
    if (quantity <= 0) return;
    final idx = state.items.indexWhere((i) => i.productId == product.id);
    if (idx >= 0) {
      state = state.copyWith(
        items: [
          for (int i = 0; i < state.items.length; i++)
            if (i == idx)
              state.items[i].copyWith(
                quantity: state.items[i].quantity + quantity,
              )
            else
              state.items[i],
        ],
      );
    } else {
      state = state.copyWith(
        items: [
          ...state.items,
          CartItemEntity(
            productId: product.id,
            productName: product.name,
            quantity: quantity,
            unitPrice: product.price,
            selectedVariants: variants,
          ),
        ],
      );
    }
  }

  void selectCustomer(int? id) {
    state = id == null
        ? state.copyWith(clearCustomer: true)
        : state.copyWith(selectedCustomerId: id);
  }

  void clear() => state = const PosSessionState();
}
