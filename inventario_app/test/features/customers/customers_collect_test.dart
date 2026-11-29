import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/customers/presentation/providers/customers_notifier.dart';
import 'package:inventario_app/features/customers/presentation/screens/customers_screen.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

CustomerEntity _customer(int id, String name, int debt) => CustomerEntity(
  id: id,
  name: name,
  totalDebt: debt,
  createdAt: DateTime(2026),
  storeId: 1,
  phone: '3001234567',
);

class _FakeCustomers extends CustomersNotifier {
  _FakeCustomers(this.items);
  final List<CustomerEntity> items;

  @override
  Future<List<CustomerEntity>> build() async => items;
}

class _FakeStore extends CurrentStoreNotifier {
  @override
  int? build() => 1;
}

Future<void> _pump(WidgetTester tester) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customersProvider.overrideWith(
          () => _FakeCustomers([
            _customer(1, 'Ana Deudora', 1500000),
            _customer(2, 'Beto Al Día', 0),
          ]),
        ),
        currentStoreProvider.overrideWith(_FakeStore.new),
      ],
      child: MaterialApp(
        theme: OmniTheme.light(),
        home: const CustomersScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"Cobrar" aparece solo en clientes con deuda', (tester) async {
    await _pump(tester);
    expect(find.widgetWithText(OmniButton, 'Cobrar'), findsOneWidget);
    expect(find.text('Al día'), findsOneWidget);
  });

  testWidgets('el botón Cobrar tiene un área táctil de al menos 44 pt', (
    tester,
  ) async {
    await _pump(tester);
    final size = tester.getSize(find.widgetWithText(OmniButton, 'Cobrar'));
    expect(size.height, greaterThanOrEqualTo(OmniSizes.minTouch));
    expect(size.width, greaterThanOrEqualTo(OmniSizes.minTouch));
  });

  testWidgets('Cobrar abre la hoja con las tres acciones', (tester) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(OmniButton, 'Cobrar'));
    await tester.pumpAndSettle();

    expect(find.text('Cobrar a Ana Deudora'), findsOneWidget);
    expect(find.text('Registrar abono'), findsOneWidget);
    expect(find.text('Recordar por WhatsApp'), findsOneWidget);
    expect(find.text('Enviar estado de cuenta (PDF)'), findsOneWidget);
  });

  testWidgets('Registrar abono cierra la hoja y abre el diálogo de pago', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.widgetWithText(OmniButton, 'Cobrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar abono'));
    await tester.pumpAndSettle();

    expect(find.text('Cobrar a Ana Deudora'), findsNothing);
    expect(find.text('Registrar pago'), findsOneWidget);
    expect(find.text('Monto pagado'), findsOneWidget);
  });

  testWidgets('el menú ⋮ solo ofrece Eliminar', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Opciones').first);
    await tester.pumpAndSettle();

    expect(find.text('Eliminar'), findsOneWidget);
    expect(find.text('Registrar pago'), findsNothing);
    expect(find.text('Recordar por WhatsApp'), findsNothing);
    expect(find.text('Estado de cuenta (PDF)'), findsNothing);
  });
}
