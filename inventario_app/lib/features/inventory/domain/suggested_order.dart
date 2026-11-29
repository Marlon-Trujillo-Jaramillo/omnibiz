import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

/// Una línea del pedido al proveedor.
class SuggestedOrderLine {
  const SuggestedOrderLine({
    required this.product,
    required this.soldInWindow,
    required this.quantity,
  });

  final ProductEntity product;

  /// Unidades vendidas en la ventana de análisis.
  final int soldInWindow;

  /// Unidades a pedir.
  final int quantity;

  /// Centavos, según el precio de costo registrado.
  int get estimatedCost => product.costPrice * quantity;
}

/// Calcula cuánto pedir de cada producto para cubrir las próximas semanas,
/// según lo que se vendió hace poco.
///
/// - Ritmo diario = unidades vendidas en [windowDays] / [windowDays].
/// - Meta = ritmo × [coverDays], y nunca menos que el umbral de stock bajo.
/// - Pedido = meta − stock actual (un stock negativo cuenta como cero).
///
/// Los productos sin ventas en la ventana no se sugieren aunque estén
/// agotados: pedir lo que no rota es plata quieta en la estantería.
abstract final class SuggestedOrder {
  static const windowDays = 28;
  static const coverDays = 14;

  static List<SuggestedOrderLine> compute({
    required List<ProductEntity> products,
    required List<SaleEntity> sales,
    int windowDays = SuggestedOrder.windowDays,
    int coverDays = SuggestedOrder.coverDays,
  }) {
    final sold = <int, int>{};
    for (final sale in sales) {
      for (final item in sale.items) {
        sold.update(
          item.productId,
          (q) => q + item.quantity,
          ifAbsent: () => item.quantity,
        );
      }
    }

    final lines = <SuggestedOrderLine>[];
    for (final p in products) {
      final units = sold[p.id] ?? 0;
      if (units <= 0) continue;
      final byPace = (units * coverDays / windowDays).ceil();
      final target = byPace < AppConstants.lowStockThreshold
          ? AppConstants.lowStockThreshold
          : byPace;
      final onHand = p.stock < 0 ? 0 : p.stock;
      final quantity = target - onHand;
      if (quantity > 0) {
        lines.add(
          SuggestedOrderLine(
            product: p,
            soldInWindow: units,
            quantity: quantity,
          ),
        );
      }
    }

    // Lo más urgente primero: el que se agota antes con su ritmo de venta.
    double daysLeft(SuggestedOrderLine l) {
      final onHand = l.product.stock < 0 ? 0 : l.product.stock;
      return onHand * windowDays / l.soldInWindow;
    }

    lines.sort((a, b) {
      final byDays = daysLeft(a).compareTo(daysLeft(b));
      return byDays != 0 ? byDays : a.product.name.compareTo(b.product.name);
    });
    return lines;
  }

  /// Texto para enviar al proveedor por WhatsApp.
  static String message(List<SuggestedOrderLine> lines, {String? storeName}) {
    final from = storeName == null || storeName.trim().isEmpty
        ? ''
        : ' para ${storeName.trim()}';
    final buffer = StringBuffer('Hola, quiero hacer este pedido$from:\n');
    for (final l in lines) {
      buffer.write('\n• ${l.quantity} × ${l.product.name}');
    }
    buffer.write('\n\n¡Gracias!');
    return buffer.toString();
  }
}
