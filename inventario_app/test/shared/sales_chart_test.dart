import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/sales/domain/entities/sale_entity.dart';
import 'package:inventario_app/features/sales/presentation/providers/sales_notifier.dart';
import 'package:inventario_app/shared/widgets/sales_chart.dart';

SaleEntity _sale(DateTime at, int cents) => SaleEntity(
  id: 0,
  items: const [],
  totalAmount: cents,
  taxAmount: 0,
  discountAmount: 0,
  paymentMethod: PaymentMethods.cash,
  businessContext: 'generic',
  createdAt: at,
  storeId: 1,
  currencyCode: 'COP',
);

/// Venta de hace [daysAgo] días al mediodía.
SaleEntity _on(int daysAgo, int cents) {
  final n = DateTime.now();
  return _sale(DateTime(n.year, n.month, n.day - daysAgo, 12), cents);
}

Future<void> _pump(WidgetTester tester, List<SaleEntity> sales) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        salesInRangeProvider.overrideWith((ref, range) async => sales),
      ],
      child: MaterialApp(
        theme: OmniTheme.light(),
        home: const Scaffold(body: SalesChart()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin ventas muestra el estado ligero en vez del gráfico', (
    tester,
  ) async {
    await _pump(tester, []);
    expect(find.byKey(const Key('sales-chart-empty')), findsOneWidget);
    expect(
      find.text('Tu gráfico se llena con las ventas de la semana'),
      findsOneWidget,
    );
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('con ventas en solo 2 días sigue sin dibujar la curva', (
    tester,
  ) async {
    await _pump(tester, [_on(0, 500000), _on(0, 100000), _on(1, 200000)]);
    expect(find.byKey(const Key('sales-chart-empty')), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
    // El resumen de la semana se conserva arriba.
    expect(find.text('3 ventas'), findsOneWidget);
  });

  testWidgets('con 3 días con ventas dibuja el gráfico y rotula el más alto', (
    tester,
  ) async {
    await _pump(tester, [_on(0, 100000), _on(1, 900000), _on(3, 300000)]);
    expect(find.byKey(const Key('sales-chart-empty')), findsNothing);
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    final indicators = chart.data.showingTooltipIndicators;
    expect(indicators, hasLength(1));
    final spot = indicators.single.showingSpots.single;
    // Hace 1 día = índice 5 de 7 (hoy = 6), con el mayor total (9.000).
    expect(spot.x, 5);
    expect(spot.y, 9000);
  });

  testWidgets('si dos días empatan en lo más alto rotula uno solo', (
    tester,
  ) async {
    await _pump(tester, [_on(0, 500000), _on(2, 500000), _on(4, 100000)]);
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.showingTooltipIndicators, hasLength(1));
  });
}
