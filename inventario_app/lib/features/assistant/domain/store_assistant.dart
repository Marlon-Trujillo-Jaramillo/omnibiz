import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/inventory/domain/suggested_order.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

/// Qué quiere saber el tendero.
enum TipoPregunta {
  ventasHoy,
  ventasAyer,
  ventasSemana,
  ventasMes,
  stockBajo,
  pedido,
  deudores,
  masVendidos,
  producto,
  ayuda,
  noEntendida,
}

/// Una pregunta ya interpretada. [producto] solo en [TipoPregunta.producto].
class Pregunta {
  const Pregunta(this.tipo, {this.producto});

  final TipoPregunta tipo;
  final String? producto;

  /// Cuántos días de ventas hacen falta para responder (0 = ninguna). Así
  /// solo se cargan las ventas necesarias: "¿quién me debe?" no lee ventas y
  /// "¿cuánto vendí hoy?" lee un día, no un mes.
  int get diasDeVentas => switch (tipo) {
    TipoPregunta.ventasHoy => 1,
    TipoPregunta.ventasAyer => 2,
    TipoPregunta.ventasSemana => 7,
    TipoPregunta.ventasMes || TipoPregunta.masVendidos => 30,
    TipoPregunta.pedido => SuggestedOrder.windowDays,
    _ => 0,
  };

  bool get necesitaProductos =>
      tipo == TipoPregunta.stockBajo ||
      tipo == TipoPregunta.pedido ||
      tipo == TipoPregunta.producto;

  bool get necesitaClientes => tipo == TipoPregunta.deudores;
}

/// El asistente de la tienda: entiende preguntas en español sobre ventas,
/// inventario y fiado, y responde con los datos que YA están en el celular.
///
/// Sin internet y sin IA a propósito: OmniBiz no pide permiso de red y los
/// datos de la tienda no salen del teléfono. Todo aquí es Dart puro (sin
/// Flutter ni base de datos): fácil de probar y barato de correr en
/// cualquier celular.
abstract final class StoreAssistant {
  static const maxLineas = 8;

  static const ejemplos = [
    '¿Cuánto vendí hoy?',
    '¿Qué se me está acabando?',
    '¿Quién me debe?',
    '¿Qué le pido al proveedor?',
    '¿Qué es lo que más se vende?',
  ];

  // ── Entender ──────────────────────────────────────────────────────────────

  /// Interpreta [texto]. [nombresProductos] permite reconocer preguntas por
  /// un producto ("¿cuánto vale el arroz?").
  static Pregunta entender(String texto, Iterable<String> nombresProductos) {
    final t = normalizar(texto);
    if (t.isEmpty) return const Pregunta(TipoPregunta.noEntendida);

    if (_alguna(t, ['ayuda', 'que puedes', 'que sabes', 'como funciona'])) {
      return const Pregunta(TipoPregunta.ayuda);
    }
    if (_alguna(t, ['debe', 'deben', 'fiado', 'deuda', 'deudor', 'cobrar'])) {
      return const Pregunta(TipoPregunta.deudores);
    }
    if (_alguna(t, ['pedir', 'pedido', 'proveedor', 'surtir'])) {
      return const Pregunta(TipoPregunta.pedido);
    }

    final producto = mejorProducto(t, nombresProductos);
    final preguntaPorUno = _alguna(t, [
      'vale',
      'cuesta',
      'precio',
      'queda',
      'quedan',
      'tengo',
      'hay',
      'stock de',
      'existencia',
    ]);
    if (producto != null && preguntaPorUno) {
      return Pregunta(TipoPregunta.producto, producto: producto);
    }

    if (_alguna(t, ['acaba', 'agot', 'bajo', 'poco', 'reponer', 'falta'])) {
      return const Pregunta(TipoPregunta.stockBajo);
    }
    if (_alguna(t, [
      'mas vend',
      'mas se vende',
      'top',
      'estrella',
      'mas sale',
    ])) {
      return const Pregunta(TipoPregunta.masVendidos);
    }
    if (_alguna(t, ['vend', 'venta', 'ingres', 'hice', 'caja', 'gane'])) {
      if (t.contains('ayer')) return const Pregunta(TipoPregunta.ventasAyer);
      if (t.contains('semana')) {
        return const Pregunta(TipoPregunta.ventasSemana);
      }
      if (t.contains('mes')) return const Pregunta(TipoPregunta.ventasMes);
      return const Pregunta(TipoPregunta.ventasHoy);
    }
    if (producto != null) {
      return Pregunta(TipoPregunta.producto, producto: producto);
    }
    return const Pregunta(TipoPregunta.noEntendida);
  }

  /// El producto cuyo nombre más palabras comparte con [textoNormalizado]
  /// (solo palabras de 3+ letras). Null si ninguno coincide.
  static String? mejorProducto(
    String textoNormalizado,
    Iterable<String> nombres,
  ) {
    final palabras = textoNormalizado.split(RegExp(r'[^a-z0-9]+')).toSet();
    String? mejor;
    var puntaje = 0;
    for (final nombre in nombres) {
      var p = 0;
      for (final w in normalizar(nombre).split(RegExp(r'[^a-z0-9]+'))) {
        if (w.length >= 3 && palabras.contains(w)) p++;
      }
      if (p > puntaje) {
        puntaje = p;
        mejor = nombre;
      }
    }
    return mejor;
  }

  // ── Responder ─────────────────────────────────────────────────────────────

  /// Respuesta en texto plano. [dinero] formatea centavos con la moneda de la
  /// tienda; [ahora] fija "hoy" (pruebas).
  static String responder(
    Pregunta pregunta, {
    required String Function(int cents) dinero,
    List<ProductEntity> productos = const [],
    List<CustomerEntity> clientes = const [],
    List<SaleEntity> ventas = const [],
    DateTime? ahora,
  }) {
    final hoy = _dia(ahora ?? DateTime.now());
    return switch (pregunta.tipo) {
      TipoPregunta.ventasHoy => _ventas(
        ventas.where((v) => _dia(v.createdAt) == hoy),
        'Hoy',
        dinero,
      ),
      TipoPregunta.ventasAyer => _ventas(
        ventas.where(
          (v) => _dia(v.createdAt) == hoy.subtract(const Duration(days: 1)),
        ),
        'Ayer',
        dinero,
      ),
      TipoPregunta.ventasSemana => _ventas(
        ventas,
        'En los últimos 7 días',
        dinero,
      ),
      TipoPregunta.ventasMes => _ventas(
        ventas,
        'En los últimos 30 días',
        dinero,
      ),
      TipoPregunta.stockBajo => _stockBajo(productos),
      TipoPregunta.pedido => _pedido(productos, ventas, dinero),
      TipoPregunta.deudores => _deudores(clientes, dinero),
      TipoPregunta.masVendidos => _masVendidos(ventas, dinero),
      TipoPregunta.producto => _producto(productos, pregunta.producto, dinero),
      TipoPregunta.ayuda => _ayuda(),
      TipoPregunta.noEntendida => 'No te entendí. ${_ayuda()}',
    };
  }

  static String _ventas(
    Iterable<SaleEntity> ventas,
    String cuando,
    String Function(int) dinero,
  ) {
    final lista = ventas.toList();
    if (lista.isEmpty) {
      return '$cuando no hay ventas registradas.';
    }
    final total = lista.fold<int>(0, (s, v) => s + v.totalAmount);
    final fiado = lista
        .where((v) => v.paymentMethod == PaymentMethods.credit)
        .fold<int>(0, (s, v) => s + v.totalAmount);
    final ticket = total ~/ lista.length;
    final buffer = StringBuffer(
      '$cuando llevas ${dinero(total)} en ${lista.length} '
      '${lista.length == 1 ? 'venta' : 'ventas'} '
      '(ticket promedio ${dinero(ticket)}).',
    );
    if (fiado > 0) buffer.write('\nDe eso, ${dinero(fiado)} fue fiado.');
    return buffer.toString();
  }

  static String _stockBajo(List<ProductEntity> productos) {
    final bajos =
        productos
            .where((p) => p.stock <= AppConstants.lowStockThreshold)
            .toList()
          ..sort((a, b) => a.stock.compareTo(b.stock));
    if (bajos.isEmpty) {
      return 'Todo está bien surtido: ningún producto tiene '
          '${AppConstants.lowStockThreshold} unidades o menos.';
    }
    final lineas = bajos
        .take(maxLineas)
        .map(
          (p) => p.stock <= 0
              ? '• ${p.name}: agotado'
              : '• ${p.name}: quedan ${p.stock}',
        );
    return 'Se te ${bajos.length == 1 ? 'está' : 'están'} acabando '
        '${bajos.length} ${bajos.length == 1 ? 'producto' : 'productos'}:\n'
        '${lineas.join('\n')}${_resto(bajos.length)}';
  }

  static String _pedido(
    List<ProductEntity> productos,
    List<SaleEntity> ventas,
    String Function(int) dinero,
  ) {
    final lineas = SuggestedOrder.compute(products: productos, sales: ventas);
    if (lineas.isEmpty) {
      return 'Con lo que vendes, por ahora no necesitas pedir nada.';
    }
    final costo = lineas.fold<int>(0, (s, l) => s + l.estimatedCost);
    final texto = lineas
        .take(maxLineas)
        .map((l) => '• ${l.product.name}: ${l.quantity} unidades');
    return 'Para las próximas ${SuggestedOrder.coverDays ~/ 7} semanas te '
        'sugiero pedir:\n${texto.join('\n')}${_resto(lineas.length)}\n'
        'Costo estimado: ${dinero(costo)}.';
  }

  static String _deudores(
    List<CustomerEntity> clientes,
    String Function(int) dinero,
  ) {
    final deben = clientes.where((c) => c.totalDebt > 0).toList()
      ..sort((a, b) => b.totalDebt.compareTo(a.totalDebt));
    if (deben.isEmpty) return 'Nadie te debe. ¡Todo al día!';
    final total = deben.fold<int>(0, (s, c) => s + c.totalDebt);
    final lineas = deben
        .take(maxLineas)
        .map((c) => '• ${c.name}: ${dinero(c.totalDebt)}');
    return '${deben.length} ${deben.length == 1 ? 'cliente te debe' : 'clientes te deben'} '
        '${dinero(total)} en total:\n${lineas.join('\n')}${_resto(deben.length)}';
  }

  static String _masVendidos(
    List<SaleEntity> ventas,
    String Function(int) dinero,
  ) {
    final unidades = <String, int>{};
    final plata = <String, int>{};
    for (final v in ventas) {
      for (final i in v.items) {
        unidades.update(
          i.productName,
          (q) => q + i.quantity,
          ifAbsent: () => i.quantity,
        );
        plata.update(
          i.productName,
          (q) => q + i.totalPrice,
          ifAbsent: () => i.totalPrice,
        );
      }
    }
    if (unidades.isEmpty) return 'Aún no hay ventas en los últimos 30 días.';
    final top = unidades.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final lineas = top
        .take(5)
        .map(
          (e) => '• ${e.key}: ${e.value} unidades (${dinero(plata[e.key]!)})',
        );
    return 'Lo que más se vendió en los últimos 30 días:\n${lineas.join('\n')}';
  }

  static String _producto(
    List<ProductEntity> productos,
    String? nombre,
    String Function(int) dinero,
  ) {
    final p = productos.where((p) => p.name == nombre).firstOrNull;
    if (p == null) return 'No encontré ese producto en tu inventario.';
    final stock = p.stock <= 0
        ? 'está agotado'
        : 'quedan ${p.stock} ${p.stock == 1 ? 'unidad' : 'unidades'}';
    final aviso = p.stock > 0 && p.stock <= AppConstants.lowStockThreshold
        ? ' Ojo: se está acabando.'
        : '';
    return '${p.name}: precio ${dinero(p.price)}, $stock.$aviso';
  }

  static String _ayuda() =>
      'Puedo responder sobre tu tienda con los datos de este celular, sin '
      'internet. Prueba con:\n${ejemplos.map((e) => '• $e').join('\n')}\n'
      '• ¿Cuánto vale el arroz?';

  static String _resto(int total) =>
      total > maxLineas ? '\n…y ${total - maxLineas} más.' : '';

  static DateTime _dia(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _alguna(String texto, List<String> fragmentos) =>
      fragmentos.any(texto.contains);

  /// Minúsculas y sin tildes: "Cuánto" y "cuanto" son lo mismo.
  static String normalizar(String texto) {
    const conTilde = 'áéíóúüñ';
    const sinTilde = 'aeiouun';
    final buffer = StringBuffer();
    for (final ch in texto.toLowerCase().trim().split('')) {
      final i = conTilde.indexOf(ch);
      buffer.write(i >= 0 ? sinTilde[i] : ch);
    }
    return buffer.toString();
  }
}
