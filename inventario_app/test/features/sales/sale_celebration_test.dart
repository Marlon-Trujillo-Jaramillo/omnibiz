import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';
import 'package:inventario_app/features/sales/presentation/screens/pos/widgets/sale_celebration.dart';

void main() {
  Future<BuildContext> pumpHost(
    WidgetTester tester, {
    bool reduceMotion = false,
    VoidCallback? onTapBehind,
  }) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Builder(
            builder: (context) {
              ctx = context;
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: onTapBehind,
                    child: const Text('Siguiente venta'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    return ctx;
  }

  testWidgets('muestra "¡Vendido!" con monto y número, y se quita sola', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);

    SaleCelebration.show(ctx, saleId: 42, amount: r'$ 12.500');
    await tester.pump();

    expect(find.text('¡Vendido!'), findsOneWidget);
    expect(find.text(r'$ 12.500'), findsOneWidget);
    expect(find.text('Venta #42'), findsOneWidget);

    await tester.pump(SaleCelebration.duration ~/ 2);
    expect(find.text('¡Vendido!'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sale-celebration')), findsNothing);
  });

  testWidgets('no bloquea: se puede tocar el POS mientras se ve', (
    tester,
  ) async {
    var taps = 0;
    final ctx = await pumpHost(tester, onTapBehind: () => taps++);

    SaleCelebration.show(ctx, saleId: 1, amount: r'$ 1');
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Siguiente venta'), warnIfMissed: false);
    expect(taps, 1);

    await tester.pumpAndSettle();
  });

  testWidgets('con reducir movimiento no escala ni dibuja el anillo', (
    tester,
  ) async {
    final ctx = await pumpHost(tester, reduceMotion: true);

    SaleCelebration.show(ctx, saleId: 7, amount: r'$ 7');
    await tester.pump(const Duration(milliseconds: 100));

    final scale = tester.widget<Transform>(
      find
          .ancestor(
            of: find.byKey(const Key('sale-celebration')),
            matching: find.byType(Transform),
          )
          .first,
    );
    expect(scale.transform.getMaxScaleOnAxis(), 1.0);

    await tester.pumpAndSettle();
  });

  testWidgets('el botón accent usa la menta de la paleta', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: Scaffold(
          body: OmniButton(
            label: 'Cobrar',
            variant: OmniButtonVariant.accent,
            onPressed: () {},
          ),
        ),
      ),
    );

    final button = tester.widget<TextButton>(find.byType(TextButton));
    final bg = button.style!.backgroundColor!.resolve(<WidgetState>{});
    expect(bg, OmniPalette.light.brandAccent);
  });
}
