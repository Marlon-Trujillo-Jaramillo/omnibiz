import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/features/assistant/domain/store_assistant.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';

final _ahora = DateTime(2026, 12, 2, 15);

String _dinero(int cents) => '\$${cents ~/ 100}';

ProductEntity _producto(
  int id,
  String nombre, {
  int stock = 50,
  int precio = 280000,
}) => ProductEntity(
  id: id,
  name: nombre,
  category: 'General',
  price: precio,
  costPrice: precio ~/ 2,
  stock: stock,
  sku: 'SKU$id',
  variants: const [],
  createdAt: _ahora,
  updatedAt: _ahora,
  storeId: 1,
);

SaleEntity _venta(
  DateTime cuando,
  int total, {
  String metodo = PaymentMethods.cash,
  String producto = 'Arroz Diana 500 g',
  int cantidad = 1,
}) => SaleEntity(
  id: cuando.millisecondsSinceEpoch,
  items: [
    SaleItemEntity(
      productId: 1,
      productName: producto,
      quantity: cantidad,
      unitPrice: total ~/ cantidad,
      totalPrice: total,
      selectedVariants: const [],
    ),
  ],
  totalAmount: total,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: metodo,
  businessContext: 'generic',
  createdAt: cuando,
  storeId: 1,
  currencyCode: 'COP',
);

CustomerEntity _cliente(String nombre, int deuda) => CustomerEntity(
  id: nombre.hashCode,
  name: nombre,
  totalDebt: deuda,
  createdAt: _ahora,
  storeId: 1,
);

void main() {
  const nombres = [
    'Arroz Diana 500 g',
    'Leche entera 1 L',
    'Huevo AA (unidad)',
  ];

  group('entender', () {
    test('reconoce las preguntas más comunes con o sin tildes', () {
      Pregunta p(String t) => StoreAssistant.entender(t, nombres);
      expect(p('¿Cuánto vendí hoy?').tipo, TipoPregunta.ventasHoy);
      expect(p('cuanto vendi ayer').tipo, TipoPregunta.ventasAyer);
      expect(p('ventas de la semana').tipo, TipoPregunta.ventasSemana);
      expect(p('¿Qué se me está acabando?').tipo, TipoPregunta.stockBajo);
      expect(p('¿Quién me debe?').tipo, TipoPregunta.deudores);
      expect(p('¿Qué le pido al proveedor?').tipo, TipoPregunta.pedido);
      expect(p('¿Qué es lo que más se vende?').tipo, TipoPregunta.masVendidos);
      expect(p('ayuda').tipo, TipoPregunta.ayuda);
      expect(p('jajaja').tipo, TipoPregunta.noEntendida);
    });

    test('una pregunta por un producto trae su nombre exacto', () {
      final p = StoreAssistant.entender('¿Cuánto vale la leche?', nombres);
      expect(p.tipo, TipoPregunta.producto);
      expect(p.producto, 'Leche entera 1 L');
    });

    test('solo carga las ventas que necesita cada pregunta', () {
      expect(const Pregunta(TipoPregunta.deudores).diasDeVentas, 0);
      expect(const Pregunta(TipoPregunta.ventasHoy).diasDeVentas, 1);
      expect(const Pregunta(TipoPregunta.pedido).diasDeVentas, 28);
    });
  });

  group('responder', () {
    test('ventas de hoy: total, cantidad, ticket y fiado', () {
      final texto = StoreAssistant.responder(
        const Pregunta(TipoPregunta.ventasHoy),
        dinero: _dinero,
        ahora: _ahora,
        ventas: [
          _venta(_ahora.subtract(const Duration(hours: 2)), 1000000),
          _venta(
            _ahora.subtract(const Duration(hours: 1)),
            500000,
            metodo: PaymentMethods.credit,
          ),
          _venta(_ahora.subtract(const Duration(days: 1)), 9900000),
        ],
      );
      expect(texto, contains('Hoy llevas \$15000 en 2 ventas'));
      expect(texto, contains('ticket promedio \$7500'));
      expect(texto, contains('\$5000 fue fiado'));
    });

    test('stock bajo: del más escaso al menos y marca los agotados', () {
      final texto = StoreAssistant.responder(
        const Pregunta(TipoPregunta.stockBajo),
        dinero: _dinero,
        productos: [
          _producto(1, 'Arroz Diana 500 g', stock: 3),
          _producto(2, 'Leche entera 1 L', stock: 0),
          _producto(3, 'Huevo AA (unidad)', stock: 40),
        ],
      );
      expect(texto, startsWith('Se te están acabando 2 productos'));
      expect(texto.indexOf('Leche'), lessThan(texto.indexOf('Arroz')));
      expect(texto, contains('Leche entera 1 L: agotado'));
      expect(texto, isNot(contains('Huevo')));
    });

    test('deudores: el que más debe primero y el total', () {
      final texto = StoreAssistant.responder(
        const Pregunta(TipoPregunta.deudores),
        dinero: _dinero,
        clientes: [
          _cliente('Ana', 2000000),
          _cliente('Beto', 0),
          _cliente('Carla', 4500000),
        ],
      );
      expect(texto, startsWith('2 clientes te deben \$65000'));
      expect(texto.indexOf('Carla'), lessThan(texto.indexOf('Ana')));
      expect(texto, isNot(contains('Beto')));
    });

    test('producto: precio, unidades y aviso si se está acabando', () {
      final texto = StoreAssistant.responder(
        const Pregunta(TipoPregunta.producto, producto: 'Arroz Diana 500 g'),
        dinero: _dinero,
        productos: [_producto(1, 'Arroz Diana 500 g', stock: 2)],
      );
      expect(
        texto,
        'Arroz Diana 500 g: precio \$2800, quedan 2 unidades. '
        'Ojo: se está acabando.',
      );
    });

    test('más vendidos: ordena por unidades', () {
      final texto = StoreAssistant.responder(
        const Pregunta(TipoPregunta.masVendidos),
        dinero: _dinero,
        ventas: [
          _venta(_ahora, 70000, producto: 'Huevo AA (unidad)', cantidad: 10),
          _venta(_ahora, 280000, producto: 'Arroz Diana 500 g', cantidad: 1),
        ],
      );
      expect(texto.indexOf('Huevo'), lessThan(texto.indexOf('Arroz')));
      expect(texto, contains('Huevo AA (unidad): 10 unidades'));
    });

    test('nada que pedir ni deber se dice en positivo', () {
      expect(
        StoreAssistant.responder(
          const Pregunta(TipoPregunta.deudores),
          dinero: _dinero,
        ),
        'Nadie te debe. ¡Todo al día!',
      );
      expect(
        StoreAssistant.responder(
          const Pregunta(TipoPregunta.pedido),
          dinero: _dinero,
        ),
        contains('no necesitas pedir nada'),
      );
    });
  });
}
