import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/features/profit/data/sembast_gastos_repository.dart';
import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:inventario_app/features/profit/domain/resumen_ganancia.dart';
import 'package:inventario_app/features/sales/data/repositories/sembast_sale_repository.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:sembast/sembast_memory.dart';

int _n = 0;

SaleItemEntity _item(
  int id,
  String nombre,
  int qty,
  int precio, {
  int? costo,
}) => SaleItemEntity(
  productId: id,
  productName: nombre,
  quantity: qty,
  unitPrice: precio,
  totalPrice: precio * qty,
  selectedVariants: const [],
  unitCost: costo,
);

SaleEntity _venta(List<SaleItemEntity> items) => SaleEntity(
  id: 0,
  items: items,
  totalAmount: items.fold(0, (s, i) => s + i.totalPrice),
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.cash,
  businessContext: 'generic',
  createdAt: DateTime(2026, 12, 2),
  storeId: 1,
  currencyCode: 'COP',
);

Gasto _gasto(CategoriaGasto c, int monto, DateTime fecha) =>
    Gasto(id: 0, storeId: 1, categoria: c, monto: monto, fecha: fecha);

void main() {
  group('ResumenGanancia', () {
    test('ventas − costo vendido − gastos', () {
      final r = ResumenGanancia.calcular(
        ventas: [
          _venta([_item(1, 'Arroz', 2, 4800, costo: 3600)]),
          _venta([_item(2, 'Gaseosa', 1, 3000, costo: 2000)]),
        ],
        gastos: [_gasto(CategoriaGasto.arriendo, 3000, DateTime(2026, 12))],
        costoActual: const {},
      );
      expect(r.ventas, 12600);
      expect(r.costoVendido, 9200);
      expect(r.utilidadBruta, 3400);
      expect(r.gananciaReal, 400);
      expect(r.gastosPorCategoria[CategoriaGasto.arriendo], 3000);
      expect(r.numeroVentas, 2);
    });

    test('el costo de la venta manda sobre el costo actual', () {
      final r = ResumenGanancia.calcular(
        ventas: [
          _venta([_item(1, 'Arroz', 1, 4800, costo: 3600)]),
        ],
        gastos: const [],
        costoActual: const {1: 4500},
      );
      expect(r.costoVendido, 3600);
    });

    test('ventas viejas sin costo usan el costo actual', () {
      final r = ResumenGanancia.calcular(
        ventas: [
          _venta([_item(1, 'Arroz', 1, 4800)]),
        ],
        gastos: const [],
        costoActual: const {1: 4000},
      );
      expect(r.costoVendido, 4000);
      expect(r.lineasSinCosto, 0);
    });

    test('sin costo conocido se cuenta y se marca el producto', () {
      final r = ResumenGanancia.calcular(
        ventas: [
          _venta([
            _item(1, 'Arroz', 1, 4800),
            _item(2, 'Pan', 1, 1500, costo: 0),
          ]),
        ],
        gastos: const [],
        costoActual: const {},
      );
      expect(r.lineasSinCosto, 2);
      expect(r.productos.every((p) => p.sinCosto), isTrue);
    });

    test('margen por producto, ordenado por ganancia', () {
      final r = ResumenGanancia.calcular(
        ventas: [
          _venta([
            _item(1, 'Arroz', 3, 4800, costo: 4500),
            _item(2, 'Queso', 1, 12500, costo: 9000),
          ]),
          _venta([_item(1, 'Arroz', 1, 4800, costo: 4500)]),
        ],
        gastos: const [],
        costoActual: const {},
      );
      expect(r.productos.map((p) => p.nombre), ['Queso', 'Arroz']);
      final arroz = r.productos.last;
      expect(arroz.unidades, 4);
      expect(arroz.ganancia, 1200);
      expect(arroz.margen, closeTo(0.0625, 1e-9));
    });

    test('sin ventas: todo en cero y margen 0', () {
      final r = ResumenGanancia.calcular(
        ventas: const [],
        gastos: const [],
        costoActual: const {},
      );
      expect(r.gananciaReal, 0);
      expect(r.margenBruto, 0);
    });

    test('rangoDelMes cruza el año', () {
      final r = rangoDelMes(DateTime(2026, 12, 15));
      expect(r.from, DateTime(2026, 12));
      expect(r.to, DateTime(2027));
    });
  });

  group('persistencia', () {
    late Database db;
    setUp(() async {
      db = await databaseFactoryMemory.openDatabase('g_${_n++}.db');
      addTearDown(db.close);
    });

    test('gastos por sucursal y rango [desde, hasta)', () async {
      final repo = SembastGastosRepository(db);
      await repo.agregar(
        _gasto(CategoriaGasto.arriendo, 100, DateTime(2026, 11, 30, 23)),
      );
      await repo.agregar(
        _gasto(CategoriaGasto.servicios, 200, DateTime(2026, 12, 1)),
      );
      await repo.agregar(
        _gasto(CategoriaGasto.nomina, 300, DateTime(2026, 12, 31, 23)),
      );
      await repo.agregar(
        _gasto(CategoriaGasto.otros, 400, DateTime(2027, 1, 1)),
      );
      final dic = await repo.enRango(
        storeId: 1,
        desde: DateTime(2026, 12),
        hasta: DateTime(2027),
      );
      expect(dic.map((g) => g.monto), [300, 200]);
      expect(
        await repo.enRango(
          storeId: 2,
          desde: DateTime(2026),
          hasta: DateTime(2028),
        ),
        isEmpty,
      );
    });

    test('monto ≤ 0 se rechaza', () {
      final repo = SembastGastosRepository(db);
      expect(
        () => repo.agregar(_gasto(CategoriaGasto.otros, 0, DateTime(2026))),
        throwsArgumentError,
      );
    });

    test('commitSale congela el costo del producto en cada línea', () async {
      await intMapStoreFactory.store('products').record(1).put(db, {
        'name': 'Arroz',
        'stock': 10,
        'storeId': 1,
        'costPrice': 3600,
      });
      final venta = await SembastSaleRepository(
        db,
      ).commitSale(_venta([_item(1, 'Arroz', 2, 4800)]));
      await intMapStoreFactory.store('products').record(1).update(db, {
        'costPrice': 9999,
      });
      final guardada = await intMapStoreFactory
          .store('sales')
          .record(venta.id)
          .get(db);
      final items = guardada!['items'] as List;
      expect((items.single as Map)['unitCost'], 3600);
    });
  });
}
