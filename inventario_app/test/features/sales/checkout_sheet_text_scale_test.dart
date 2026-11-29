import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/customers/domain/entities/customer_entity.dart';
import 'package:inventario_app/features/customers/presentation/providers/customers_notifier.dart';
import 'package:inventario_app/features/sales/presentation/screens/pos/widgets/checkout_sheet.dart';
import 'package:inventario_app/shared/providers/current_store_provider.dart';

class _FakeCustomers extends CustomersNotifier {
  @override
  Future<List<CustomerEntity>> build() async => const [];
}

class _FakeStore extends CurrentStoreNotifier {
  @override
  int? build() => 1;
}

/// Hoja de cobro con la misma política de escala que `MaterialApp.builder`
/// (tope en [OmniTypography.maxTextScale]) y un teléfono de 390×844.
Future<void> _pump(WidgetTester tester, {required double textScale}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customersProvider.overrideWith(_FakeCustomers.new),
        currentStoreProvider.overrideWith(_FakeStore.new),
      ],
      child: MaterialApp(
        theme: OmniTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: OmniTypography.maxTextScale,
            child: child!,
          ),
        ),
        home: const Scaffold(body: CheckoutSheet(businessContext: 'generic')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('con texto normal usa el selector segmentado en una fila', (
    tester,
  ) async {
    await _pump(tester, textScale: 1);
    expect(find.byType(SegmentedButton<String>), findsOneWidget);
    expect(find.byKey(const Key('payment-grid')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.4, 2.0, 3.0]) {
    testWidgets('con texto al ${(scale * 100).round()} % no hay overflow y '
        'los métodos van en cuadrícula 2×2', (tester) async {
      await _pump(tester, textScale: scale);

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('payment-grid')), findsOneWidget);
      expect(find.byType(SegmentedButton<String>), findsNothing);
      // Los cuatro métodos siguen visibles y completos (sin recortes).
      for (final m in ['Efectivo', 'Tarjeta', 'Bre-B', 'Fiado']) {
        expect(find.text(m), findsOneWidget, reason: m);
      }
      // 2×2: dos filas con dos opciones cada una.
      final efectivo = tester.getTopLeft(find.text('Efectivo'));
      final tarjeta = tester.getTopLeft(find.text('Tarjeta'));
      final breb = tester.getTopLeft(find.text('Bre-B'));
      expect(efectivo.dy, tarjeta.dy);
      expect(breb.dy, greaterThan(efectivo.dy));
    });
  }

  testWidgets('en la cuadrícula se puede elegir un método', (tester) async {
    await _pump(tester, textScale: 2.0);
    await tester.tap(find.text('Tarjeta'));
    await tester.pumpAndSettle();
    final sem = tester.getSemantics(
      find
          .ancestor(of: find.text('Tarjeta'), matching: find.byType(Semantics))
          .first,
    );
    expect(sem.flagsCollection.isSelected == Tristate.isTrue, isTrue);
    expect(tester.takeException(), isNull);
  });
}
