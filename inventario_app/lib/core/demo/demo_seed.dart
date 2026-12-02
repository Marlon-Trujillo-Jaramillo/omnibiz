import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sembast/sembast.dart';
import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/core/utils/app_logger.dart';
import 'package:inventario_app/features/profit/data/sembast_gastos_repository.dart';
import 'package:inventario_app/features/profit/domain/gasto.dart';
import 'package:inventario_app/features/customers/data/repositories/sembast_customer_repository.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/inventory/data/repositories/sembast_product_repository.dart';
import 'package:inventario_app/features/inventory/domain/entities/product_entity.dart';
import 'package:inventario_app/features/sales/data/repositories/sembast_sale_repository.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';
import 'package:inventario_app/shared/providers/business_type_provider.dart';

const _tag = 'DemoSeed';

/// Datos de ejemplo del demo web (`--dart-define=DEMO_MODE=true`): una tienda
/// de barrio colombiana con productos, clientes, fiados y ~4 semanas de ventas.
///
/// Las ventas y los abonos pasan por los mismos caminos de dominio que la app
/// (`SembastSaleRepository.commitSale` y `SembastCustomerRepository.
/// registerPayment`), sólo con fecha pasada; así stock, deuda y movimientos de
/// abono cumplen las invariantes reales. Todo es inventado: nombres, celulares
/// (3000000001…) y la llave Bre-B `@tiendademo`.
abstract final class DemoSeed {
  static const storeName = 'Tienda Doña Rosa';
  static const brebKey = '@tiendademo';
  static const businessType = 'generic';
  static const salesCount = 250;

  static final _stores = intMapStoreFactory.store('stores');

  /// Tienda pequeña atendida por sus dueños (sin nómina): con ~\$3,3 M de
  /// ventas al mes deja una ganancia real modesta, como en la vida real.
  static const _gastosDelMes = [
    (1, CategoriaGasto.arriendo, 350000, 'Local'),
    (5, CategoriaGasto.servicios, 95000, 'Luz'),
    (8, CategoriaGasto.servicios, 40000, 'Agua'),
    (10, CategoriaGasto.servicios, 55000, 'Internet y celular'),
    (20, CategoriaGasto.transporte, 40000, 'Domicilios'),
  ];

  static const _dataStores = [
    'products',
    'categories',
    'sales',
    'customers',
    'debt_payments',
    'pos_documents',
    'connectivity_outages',
    'expenses',
  ];

  /// Siembra sólo si [enabled] (por defecto `AppConstants.demoMode`) y la base
  /// no tiene datos. Devuelve `true` si sembró. Idempotente.
  static Future<bool> seedIfEmpty(
    Database db, {
    bool enabled = AppConstants.demoMode,
    DateTime? now,
  }) async {
    if (!enabled) return false;
    for (final name in _dataStores) {
      if (await intMapStoreFactory.store(name).count(db) > 0) return false;
    }
    await _seed(db, now ?? DateTime.now());
    return true;
  }

  /// Borra productos, categorías, ventas, clientes y abonos (en una sola
  /// transacción) y vuelve a sembrar. Conserva las sucursales.
  static Future<void> reset(Database db, {DateTime? now}) async {
    await db.transaction((txn) async {
      for (final name in _dataStores) {
        await intMapStoreFactory.store(name).delete(txn);
      }
    });
    await _seed(db, now ?? DateTime.now());
  }

  /// Llave Bre-B y tipo de negocio de ejemplo (almacenamiento seguro).
  static Future<void> seedSettings([
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  ]) async {
    await storage.write(key: BrebKeyNotifier.storageKey, value: brebKey);
    await storage.write(
      key: BusinessTypeNotifier.storageKey,
      value: businessType,
    );
  }

  // ── Siembra ────────────────────────────────────────────────────────────────

  static Future<void> _seed(Database db, DateTime now) async {
    final stopwatch = Stopwatch()..start();
    final storeId = await _ensureStore(db, now);
    final products = SembastProductRepository(db);
    final customers = SembastCustomerRepository(db);
    final sales = SembastSaleRepository(db);
    final rng = Random(2026);
    final created = now.subtract(const Duration(days: 40));

    // Categorías.
    for (final c in _categories) {
      await products.saveCategory(
        CategoryEntity(id: 0, name: c.$1, icon: c.$2, storeId: storeId),
      );
    }

    // Plan de ventas primero: el stock inicial de cada producto es su stock
    // final + lo vendido, así nunca queda negativo en ningún momento.
    final plan = _planEvents(rng, now);
    final sold = List<int>.filled(_catalog.length, 0);
    for (final e in plan.whereType<_SaleEvent>()) {
      for (final (p, q) in e.lines) {
        sold[p] += q;
      }
    }

    // Productos (precios en pesos → centavos).
    for (final (i, p) in _catalog.indexed) {
      await products.save(
        ProductEntity(
          id: 0,
          name: p.name,
          category: p.category,
          price: p.price * 100,
          costPrice: p.cost * 100,
          stock: p.finalStock + sold[i],
          sku: '${AppConstants.skuPrefix}${(i + 1).toString().padLeft(4, '0')}',
          variants: const [],
          createdAt: created,
          updatedAt: created,
          storeId: storeId,
          barcode: p.barcode ? _ean13(i) : null,
        ),
      );
    }
    final productList = await products.getAll(storeId: storeId);
    final bySku = {for (final p in productList) p.sku: p};
    final productAt = [
      for (final i in List.generate(_catalog.length, (i) => i))
        bySku['${AppConstants.skuPrefix}${(i + 1).toString().padLeft(4, '0')}']!,
    ];

    // Clientes.
    for (final (i, name) in _customerNames.indexed) {
      await customers.save(
        CustomerEntity(
          id: 0,
          name: name,
          totalDebt: 0,
          createdAt: created,
          storeId: storeId,
          phone: '300000${(i + 1).toString().padLeft(4, '0')}',
        ),
      );
    }
    final customerList = await customers.getAll(storeId: storeId);
    final customerByPhone = {for (final c in customerList) c.phone: c};
    CustomerEntity customerAt(int i) =>
        customerByPhone['300000${(i + 1).toString().padLeft(4, '0')}']!;

    // Ventas y abonos en orden cronológico.
    plan.sort((a, b) => a.at.compareTo(b.at));
    var salesDone = 0;
    var paymentsDone = 0;
    for (final e in plan) {
      switch (e) {
        case _SaleEvent():
          final items = [
            for (final (p, q) in e.lines)
              SaleItemEntity(
                productId: productAt[p].id,
                productName: productAt[p].name,
                quantity: q,
                unitPrice: productAt[p].price,
                totalPrice: productAt[p].price * q,
                selectedVariants: const [],
              ),
          ];
          await sales.commitSale(
            SaleEntity(
              id: 0,
              items: items,
              totalAmount: items.fold(0, (s, i) => s + i.totalPrice),
              taxAmount: 0,
              discountAmount: 0,
              paymentMethod: e.method,
              businessContext: businessType,
              createdAt: e.at,
              storeId: storeId,
              currencyCode: 'COP',
              customerId: e.customer == null
                  ? null
                  : customerAt(e.customer!).id,
            ),
            now: e.at,
          );
          salesDone++;
        case _PaymentEvent():
          final c = await customers.getById(customerAt(e.customer).id);
          final debt = c!.totalDebt;
          if (debt <= 0) continue;
          // Redondea a miles de pesos; nunca más que la deuda.
          var amount = (debt * e.fraction / 100000).round() * 100000;
          if (amount <= 0 || amount > debt) amount = debt;
          await customers.registerPayment(c.id, amount, at: e.at);
          paymentsDone++;
      }
    }
    // Gastos del negocio: este mes (lo corrido) y el anterior completo.
    final gastos = SembastGastosRepository(db);
    for (final mes in [
      DateTime(now.year, now.month - 1),
      DateTime(now.year, now.month),
    ]) {
      for (final (dia, cat, pesos, nota) in _gastosDelMes) {
        final fecha = DateTime(mes.year, mes.month, dia, 9);
        // Día 30 en febrero se correría a marzo: se omite.
        if (fecha.isAfter(now) || fecha.month != mes.month) continue;
        await gastos.agregar(
          Gasto(
            id: 0,
            storeId: storeId,
            categoria: cat,
            monto: pesos * 100,
            fecha: fecha,
            nota: nota,
          ),
        );
      }
    }

    // Cupos de fiado (después de las ventas, para no frenarlas): uno lleno
    // y otro con $50.000 libres, así el demo muestra los dos casos.
    for (final (i, libre) in [(0, 0), (1, 5000000)]) {
      final c = (await customers.getById(customerAt(i).id))!;
      await customers.setCreditLimit(c.id, c.totalDebt + libre);
    }
    AppLogger.i(
      _tag,
      'Demo sembrado: ${_catalog.length} productos, ${_customerNames.length} '
      'clientes, $salesDone ventas, $paymentsDone abonos '
      '(${stopwatch.elapsedMilliseconds} ms)',
    );
  }

  /// Usa la sucursal existente (la crea `ensureStoresMigrated`) o crea una.
  static Future<int> _ensureStore(Database db, DateTime now) async {
    final existing = await _stores.find(db);
    if (existing.isEmpty) {
      return _stores.add(db, {
        'name': storeName,
        'icon': 'store',
        'address': 'Barrio La Esperanza',
        'createdAt': now.toIso8601String(),
      });
    }
    existing.sort((a, b) => a.key.compareTo(b.key));
    final first = existing.first;
    await _stores.record(first.key).update(db, {
      'name': storeName,
      'address': 'Barrio La Esperanza',
    });
    return first.key;
  }

  // ── Plan de eventos ────────────────────────────────────────────────────────

  static List<_Event> _planEvents(Random rng, DateTime now) {
    final events = <_Event>[];
    final today = DateTime(now.year, now.month, now.day);

    // Fecha dentro del día `daysAgo`, a la hora dada; nunca en el futuro.
    DateTime at(int daysAgo, int hour, int minute) {
      var t = DateTime(
        today.year,
        today.month,
        today.day - daysAgo,
        hour,
        minute,
        rng.nextInt(60),
      );
      if (t.isAfter(now)) {
        t = now.subtract(Duration(minutes: 5 + rng.nextInt(120)));
      }
      return t;
    }

    int pickWeighted(List<num> weights) {
      final total = weights.fold<num>(0, (a, b) => a + b);
      var r = rng.nextDouble() * total;
      for (final (i, w) in weights.indexed) {
        r -= w;
        if (r < 0) return i;
      }
      return weights.length - 1;
    }

    final productWeights = [for (final p in _catalog) p.popularity];

    List<(int, int)> lines({int minLines = 1}) {
      final k = max(minLines, 1 + pickWeighted([30, 30, 20, 12, 8]));
      final chosen = <int>{};
      while (chosen.length < k) {
        chosen.add(pickWeighted(productWeights));
      }
      return [
        for (final p in chosen)
          (
            p,
            _catalog[p].bulk
                ? 1 + rng.nextInt(6)
                : 1 + pickWeighted([70, 22, 8]),
          ),
      ];
    }

    // Fiados: ventas a crédito y abonos de 5 clientes (índices 0..4).
    for (final (customer, schedule) in _creditSchedules.indexed) {
      for (final (day, hour) in schedule.sales) {
        events.add(
          _SaleEvent(
            at: at(day, hour, rng.nextInt(60)),
            method: PaymentMethods.credit,
            customer: customer,
            lines: lines(minLines: 2),
          ),
        );
      }
      for (final (day, fraction) in schedule.payments) {
        events.add(
          _PaymentEvent(
            at: at(day, 17, rng.nextInt(60)),
            customer: customer,
            fraction: fraction,
          ),
        );
      }
    }

    // Ventas de contado: más movimiento viernes y sábado, y picos de hora.
    const hourWeights = <int, num>{
      7: 6, 8: 9, 9: 6, 10: 4, 11: 5, 12: 9, 13: 8, 14: 4, //
      15: 3, 16: 5, 17: 8, 18: 10, 19: 8, 20: 4,
    };
    final hours = hourWeights.keys.toList();
    final hourW = hourWeights.values.toList();
    final dayWeights = [
      for (var d = 0; d < 28; d++)
        switch (DateTime(today.year, today.month, today.day - d).weekday) {
          DateTime.friday => 1.4,
          DateTime.saturday => 1.7,
          DateTime.sunday => 1.1,
          _ => 1.0,
        },
    ];
    final credit = events.whereType<_SaleEvent>().length;
    for (var n = 0; n < salesCount - credit; n++) {
      final day = pickWeighted(dayWeights);
      final hour = hours[pickWeighted(hourW)];
      final method = switch (pickWeighted([55, 15, 30])) {
        0 => PaymentMethods.cash,
        1 => PaymentMethods.card,
        _ => PaymentMethods.breb,
      };
      events.add(
        _SaleEvent(
          at: at(day, hour, rng.nextInt(60)),
          method: method,
          lines: lines(),
        ),
      );
    }
    return events;
  }

  // ── Datos ──────────────────────────────────────────────────────────────────

  /// EAN-13 ficticio con prefijo 770999 (dígito verificador válido).
  static String _ean13(int i) {
    final body = '770999${(i + 1).toString().padLeft(6, '0')}';
    var sum = 0;
    for (var k = 0; k < 12; k++) {
      sum += int.parse(body[k]) * (k.isEven ? 1 : 3);
    }
    return '$body${(10 - sum % 10) % 10}';
  }

  /// (nombre, ícono).
  static const _categories = <(String, String)>[
    ('Lácteos', 'coffee'),
    ('Panadería', 'gift'),
    ('Granos', 'package'),
    ('Despensa', 'home'),
    ('Aseo', 'wrench'),
    ('Bebidas', 'coffee'),
    ('Snacks', 'star'),
    ('Frutas y verduras', 'leaf'),
    ('Huevos', 'heart'),
  ];

  /// Precios y costos en pesos (COP). Stock final < 5 = stock bajo; 0 = agotado.
  static const _catalog = <_DemoProduct>[
    _DemoProduct('Leche entera 1 L', 'Lácteos', 4300, 3500, 3, 10),
    _DemoProduct('Leche deslactosada 1 L', 'Lácteos', 4900, 4000, 24, 3),
    _DemoProduct('Yogur en vaso 200 g', 'Lácteos', 2800, 2200, 18, 4),
    _DemoProduct('Queso campesino 500 g', 'Lácteos', 12500, 9800, 9, 3),
    _DemoProduct('Mantequilla 125 g', 'Lácteos', 4200, 3300, 11, 2),
    _DemoProduct('Pan tajado grande', 'Panadería', 6200, 4800, 4, 8),
    _DemoProduct('Pan de bono', 'Panadería', 1500, 1000, 30, 6, bulk: true),
    _DemoProduct('Almojábana', 'Panadería', 2000, 1300, 15, 5),
    _DemoProduct('Galletas saltinas', 'Panadería', 3600, 2800, 20, 4),
    _DemoProduct('Arroz 1 kg', 'Granos', 4800, 3900, 40, 8, barcode: true),
    _DemoProduct('Frijol cargamanto 500 g', 'Granos', 6900, 5400, 22, 3),
    _DemoProduct('Lentejas 500 g', 'Granos', 3900, 3000, 18, 2),
    _DemoProduct('Azúcar 1 kg', 'Granos', 4600, 3800, 35, 6, barcode: true),
    _DemoProduct('Pasta espagueti 250 g', 'Granos', 2600, 2000, 30, 4),
    _DemoProduct('Aceite de girasol 1 L', 'Despensa', 14500, 12000, 0, 5),
    _DemoProduct('Sal 500 g', 'Despensa', 1800, 1300, 25, 2),
    _DemoProduct('Panela 500 g', 'Despensa', 3500, 2700, 20, 3),
    _DemoProduct('Café molido 250 g', 'Despensa', 9800, 7800, 16, 4),
    _DemoProduct('Chocolate de mesa 250 g', 'Despensa', 6200, 4900, 14, 3),
    _DemoProduct('Atún en lata', 'Despensa', 6500, 5000, 20, 3),
    _DemoProduct('Jabón de loza en barra', 'Aseo', 3200, 2400, 22, 3),
    _DemoProduct('Detergente en polvo 1 kg', 'Aseo', 9800, 7800, 12, 2),
    _DemoProduct('Papel higiénico x4', 'Aseo', 7200, 5600, 17, 4),
    _DemoProduct('Cloro 1 L', 'Aseo', 3800, 2800, 15, 2),
    _DemoProduct('Jabón de baño', 'Aseo', 3000, 2200, 25, 3),
    _DemoProduct('Crema dental 90 g', 'Aseo', 5400, 4200, 2, 3),
    _DemoProduct('Gaseosa 1,5 L', 'Bebidas', 5800, 4600, 24, 7, barcode: true),
    _DemoProduct('Gaseosa personal 400 ml', 'Bebidas', 2500, 1900, 36, 6),
    _DemoProduct('Agua en botella 600 ml', 'Bebidas', 2000, 1400, 30, 6),
    _DemoProduct('Jugo en caja 1 L', 'Bebidas', 4500, 3500, 16, 3),
    _DemoProduct('Cerveza en lata', 'Bebidas', 3500, 2800, 48, 5),
    _DemoProduct('Malta 330 ml', 'Bebidas', 2800, 2100, 18, 3),
    _DemoProduct('Papas fritas de paquete', 'Snacks', 2500, 1900, 30, 7),
    _DemoProduct('Chocolatina', 'Snacks', 1800, 1300, 40, 5),
    _DemoProduct('Chicles', 'Snacks', 800, 500, 60, 4, bulk: true),
    _DemoProduct('Galletas de chocolate', 'Snacks', 1500, 1100, 28, 4),
    _DemoProduct('Tomate (kg)', 'Frutas y verduras', 4200, 3200, 15, 5),
    _DemoProduct(
      'Cebolla cabezona (kg)',
      'Frutas y verduras',
      3600,
      2800,
      18,
      4,
    ),
    _DemoProduct('Papa pastusa (kg)', 'Frutas y verduras', 3200, 2400, 25, 4),
    _DemoProduct('Plátano maduro', 'Frutas y verduras', 1500, 1000, 20, 3),
    _DemoProduct('Limón', 'Frutas y verduras', 1000, 700, 30, 3, bulk: true),
    _DemoProduct('Aguacate', 'Frutas y verduras', 3000, 2200, 8, 3),
    _DemoProduct('Huevo AA (unidad)', 'Huevos', 700, 520, 4, 9, bulk: true),
  ];

  /// Nombres inventados; el cliente `i` tiene el celular 300 000 000(i+1).
  /// Los 5 primeros compran fiado.
  static const _customerNames = <String>[
    'Marta Lucía Pardo',
    'Hernán Dario Castaño',
    'Luz Marina Quiroga',
    'Jairo Ernesto Bedoya',
    'Doris Elena Zapata',
    'Camilo Andrés Restrepo',
    'Yolanda Ríos',
    'Fabio Nelson Cárdenas',
    'Sandra Milena Gil',
    'Osvaldo Peña',
    'Patricia Londoño',
    'Wilson Alberto Mejía',
  ];

  /// Por cliente fiado: (días atrás, hora) de cada compra a crédito y
  /// (días atrás, fracción de la deuda) de cada abono. Todos terminan debiendo.
  static const _creditSchedules = <_CreditSchedule>[
    _CreditSchedule(
      sales: [(26, 10), (19, 18), (9, 12), (2, 18)],
      payments: [(22, 0.5), (6, 0.6)],
    ),
    _CreditSchedule(sales: [(24, 8), (15, 19), (4, 9)], payments: [(12, 1.0)]),
    _CreditSchedule(
      sales: [(21, 13), (11, 17), (7, 8), (1, 12)],
      payments: [(14, 0.4), (3, 0.5)],
    ),
    _CreditSchedule(sales: [(17, 18), (8, 10), (3, 19)], payments: [(5, 0.3)]),
    _CreditSchedule(sales: [(13, 9), (5, 18), (0, 8)], payments: [(9, 0.7)]),
  ];
}

class _DemoProduct {
  const _DemoProduct(
    this.name,
    this.category,
    this.price,
    this.cost,
    this.finalStock,
    this.popularity, {
    this.barcode = false,
    this.bulk = false,
  });

  final String name;
  final String category;
  final int price;
  final int cost;
  final int finalStock;

  /// Peso relativo al elegir qué se vende.
  final int popularity;
  final bool barcode;

  /// Se vende por varias unidades a la vez (huevos, chicles…).
  final bool bulk;
}

class _CreditSchedule {
  const _CreditSchedule({required this.sales, required this.payments});
  final List<(int, int)> sales;
  final List<(int, double)> payments;
}

sealed class _Event {
  const _Event(this.at);
  final DateTime at;
}

final class _SaleEvent extends _Event {
  const _SaleEvent({
    required DateTime at,
    required this.method,
    required this.lines,
    this.customer,
  }) : super(at);
  final String method;

  /// (índice de producto en el catálogo, cantidad).
  final List<(int, int)> lines;
  final int? customer;
}

final class _PaymentEvent extends _Event {
  const _PaymentEvent({
    required DateTime at,
    required this.customer,
    required this.fraction,
  }) : super(at);
  final int customer;
  final double fraction;
}
