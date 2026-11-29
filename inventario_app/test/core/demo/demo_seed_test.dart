import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:inventario_app/core/database/store_migration.dart';
import 'package:inventario_app/core/demo/demo_banner.dart';
import 'package:inventario_app/core/demo/demo_seed.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/core/utils/app_constants.dart';
import 'package:inventario_app/features/customers/data/mappers/customer_mapper.dart';
import 'package:inventario_app/features/customers/data/models/customer_model.dart';
import 'package:inventario_app/features/inventory/data/mappers/product_mapper.dart';
import 'package:inventario_app/features/inventory/data/models/product_model.dart';
import 'package:inventario_app/features/sales/data/mappers/sale_mapper.dart';
import 'package:inventario_app/features/sales/data/models/sale_model.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/features/settings/presentation/widgets/demo_section.dart';
import 'package:inventario_app/shared/providers/breb_key_provider.dart';
import 'package:inventario_app/shared/providers/business_type_provider.dart';
import 'package:inventario_app/shared/providers/database_provider.dart';

int _n = 0;

Future<Database> _openDb() async {
  final db = await databaseFactoryMemory.openDatabase('demo_${_n++}.db');
  addTearDown(db.close);
  // Igual que main: siempre existe la sucursal por defecto.
  await ensureStoresMigrated(db);
  return db;
}

Future<int> _count(Database db, String store) =>
    intMapStoreFactory.store(store).count(db);

Future<List<SaleEntity>> _sales(Database db) async {
  final snaps = await intMapStoreFactory.store('sales').find(db);
  return [for (final s in snaps) Sale.fromMap(s.key, s.value).toEntity()];
}

void main() {
  // Un "ahora" fijo a media tarde para que hoy tenga ventas.
  final now = DateTime(2026, 11, 28, 15, 30);

  test('el flag DEMO_MODE está apagado por defecto', () {
    expect(AppConstants.demoMode, isFalse);
  });

  test('sin DEMO_MODE no se siembra nada', () async {
    final db = await _openDb();
    expect(await DemoSeed.seedIfEmpty(db, now: now), isFalse);
    for (final s in [
      'products',
      'categories',
      'sales',
      'customers',
      'debt_payments',
    ]) {
      expect(await _count(db, s), 0, reason: s);
    }
    final stores = await intMapStoreFactory.store('stores').find(db);
    expect(stores.single.value['name'], 'Sucursal Principal');
  });

  group('con DEMO_MODE', () {
    late Database db;
    late bool seeded;

    setUp(() async {
      db = await _openDb();
      seeded = await DemoSeed.seedIfEmpty(db, enabled: true, now: now);
    });

    test('crea tienda, productos, clientes y ~250 ventas', () async {
      expect(seeded, isTrue);
      final stores = await intMapStoreFactory.store('stores').find(db);
      expect(stores, hasLength(1));
      expect(stores.single.value['name'], DemoSeed.storeName);

      final products = [
        for (final s in await intMapStoreFactory.store('products').find(db))
          Product.fromMap(s.key, s.value).toEntity(),
      ];
      expect(products.length, inInclusiveRange(38, 48));
      expect(products.every((p) => p.costPrice < p.price), isTrue);
      expect(products.every((p) => p.storeId == stores.single.key), isTrue);
      expect(products.map((p) => p.sku).toSet(), hasLength(products.length));
      expect(products.where((p) => p.barcode != null), isNotEmpty);
      expect(products.map((p) => p.category).toSet().length, greaterThan(6));
      // Stock bajo y exactamente un agotado.
      expect(
        products.where((p) => p.isLowStock && !p.isOutOfStock),
        isNotEmpty,
      );
      expect(products.where((p) => p.isOutOfStock), hasLength(1));
      // Cada categoría usada existe.
      final cats = {
        for (final s in await intMapStoreFactory.store('categories').find(db))
          s.value['name'],
      };
      expect(products.map((p) => p.category).toSet().difference(cats), isEmpty);

      expect(await _count(db, 'customers'), 12);
      final sales = await _sales(db);
      expect(sales.length, inInclusiveRange(240, 260));
      expect(
        sales.map((s) => s.paymentMethod).toSet(),
        containsAll(PaymentMethods.all),
      );
      // ~4 semanas, repartidas en todos los días y varias horas.
      final days = sales
          .map(
            (s) =>
                DateTime(s.createdAt.year, s.createdAt.month, s.createdAt.day),
          )
          .toSet();
      expect(days.length, greaterThanOrEqualTo(26));
      expect(sales.map((s) => s.createdAt.hour).toSet().length, greaterThan(8));
      expect(
        sales.map((s) => s.createdAt).reduce((a, b) => a.isBefore(b) ? a : b),
        predicate<DateTime>(
          (d) => d.isBefore(now.subtract(const Duration(days: 25))),
        ),
      );
    });

    test('clientes con celulares ficticios y 5 con fiado', () async {
      final customers = [
        for (final s in await intMapStoreFactory.store('customers').find(db))
          Customer.fromMap(s.key, s.value).toEntity(),
      ];
      for (final c in customers) {
        expect(c.phone, matches(RegExp(r'^3000000\d{3}$')));
      }
      expect(customers.where((c) => c.hasDebt), hasLength(5));
      final creditCustomers = (await _sales(db))
          .where((s) => s.paymentMethod == PaymentMethods.credit)
          .map((s) => s.customerId)
          .toSet();
      expect(creditCustomers, hasLength(5));
      expect(await _count(db, 'debt_payments'), greaterThanOrEqualTo(5));
    });

    test(
      'invariantes: stock >= 0, deuda = fiados - abonos, sin futuro',
      () async {
        final products = await intMapStoreFactory.store('products').find(db);
        expect(products.every((p) => (p.value['stock'] as int) >= 0), isTrue);

        // El stock final coincide con el objetivo: inicial menos lo vendido es
        // >= 0 en todo momento (lo valida commitSale) y nunca negativo al final.
        final sales = await _sales(db);
        expect(sales.every((s) => !s.createdAt.isAfter(now)), isTrue);
        expect(
          sales.every((s) => s.storeId > 0 && s.currencyCode == 'COP'),
          isTrue,
        );
        expect(
          sales.every(
            (s) => s.totalAmount == s.items.fold(0, (a, i) => a + i.totalPrice),
          ),
          isTrue,
        );

        final payments = await intMapStoreFactory
            .store('debt_payments')
            .find(db);
        expect(
          payments.every(
            (p) => !DateTime.parse(p.value['createdAt'] as String).isAfter(now),
          ),
          isTrue,
        );

        for (final c in await intMapStoreFactory.store('customers').find(db)) {
          final credit = sales
              .where(
                (s) =>
                    s.customerId == c.key &&
                    s.paymentMethod == PaymentMethods.credit,
              )
              .fold(0, (a, s) => a + s.totalAmount);
          final paid = payments
              .where((p) => p.value['customerId'] == c.key)
              .fold(0, (a, p) => a + (p.value['amount'] as int));
          expect(
            c.value['totalDebt'],
            credit - paid,
            reason: c.value['name'] as String,
          );
          expect(credit - paid, greaterThanOrEqualTo(0));
        }
      },
    );

    test('es idempotente: sembrar otra vez no duplica nada', () async {
      final before = [
        for (final s in [
          'products',
          'categories',
          'sales',
          'customers',
          'debt_payments',
        ])
          await _count(db, s),
      ];
      expect(await DemoSeed.seedIfEmpty(db, enabled: true, now: now), isFalse);
      final after = [
        for (final s in [
          'products',
          'categories',
          'sales',
          'customers',
          'debt_payments',
        ])
          await _count(db, s),
      ];
      expect(after, before);
    });

    test('reset borra y vuelve a sembrar sin duplicar', () async {
      final before = await _count(db, 'sales');
      await DemoSeed.reset(db, now: now);
      expect(await _count(db, 'sales'), before);
      expect(await _count(db, 'products'), greaterThan(38));
      expect(await _count(db, 'customers'), 12);
      expect(await intMapStoreFactory.store('stores').count(db), 1);
    });
  });

  test('seedSettings guarda la llave Bre-B y el tipo de negocio', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await DemoSeed.seedSettings();
    const storage = FlutterSecureStorage();
    expect(await storage.read(key: BrebKeyNotifier.storageKey), '@tiendademo');
    expect(await storage.read(key: BusinessTypeNotifier.storageKey), 'generic');
    expect(BrebKey.validate(DemoSeed.brebKey), isNull);
  });

  test('de madrugada tampoco hay ventas futuras', () async {
    final early = DateTime(2026, 11, 28, 6, 10);
    final db = await _openDb();
    await DemoSeed.seedIfEmpty(db, enabled: true, now: early);
    expect(
      (await _sales(db)).every((s) => !s.createdAt.isAfter(early)),
      isTrue,
    );
    final products = await intMapStoreFactory.store('products').find(db);
    expect(products.every((p) => (p.value['stock'] as int) >= 0), isTrue);
  });

  group('UI', () {
    Future<void> pump(WidgetTester tester, Widget child, {Database? db}) =>
        tester.pumpWidget(
          ProviderScope(
            overrides: [if (db != null) databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: OmniTheme.light(),
              home: Scaffold(body: child),
            ),
          ),
        );

    testWidgets('sin DEMO_MODE no hay banner ni botón de restablecer', (
      tester,
    ) async {
      await pump(tester, const Column(children: [DemoBanner(), DemoSection()]));
      expect(find.text('Demo con datos de ejemplo'), findsNothing);
      expect(find.text('Restablecer datos de ejemplo'), findsNothing);
    });

    testWidgets('en demo muestra el banner y el botón con confirmación', (
      tester,
    ) async {
      await pump(
        tester,
        const SingleChildScrollView(
          child: Column(
            children: [DemoBanner(enabled: true), DemoSection(enabled: true)],
          ),
        ),
      );
      expect(find.text('Demo con datos de ejemplo'), findsOneWidget);
      await tester.tap(find.text('Restablecer datos de ejemplo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Se borrarán'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Se borrarán'), findsNothing);
    });
  });
}
