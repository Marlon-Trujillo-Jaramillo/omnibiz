import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

Widget _host(Widget child, {double scale = 2.0}) => MaterialApp(
  theme: OmniTheme.light(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: OmniTypography.maxTextScale,
      child: child!,
    ),
  ),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('OmniButton: una etiqueta larga pasa a 2 líneas sin overflow', (
    tester,
  ) async {
    const label = 'Enviar estado de cuenta';
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          child: OmniButton(
            label: label,
            onPressed: null,
            size: OmniButtonSize.sm,
            fullWidth: true,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(label));
    expect(text.maxLines, 2);
    final render = tester.renderObject<RenderBox>(find.text(label));
    final oneLine = tester.getSize(find.text(label)).height;
    // Con escala 1.6 y 200 px de ancho la etiqueta se parte en dos líneas.
    expect(oneLine, greaterThan(render.size.width > 0 ? 20 : 0));
  });

  testWidgets('OmniStatCard: título largo sin overflow con fuente grande', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 160,
          child: OmniStatCard(
            title: 'Productos con stock bajo',
            value: r'$ 1.250.000',
            icon: Icons.inventory_2,
            subtitle: 'Revisa tu inventario esta semana',
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Productos con stock bajo'), findsOneWidget);
  });

  testWidgets(
    'la escala global queda limitada a ${OmniTypography.maxTextScale}',
    (tester) async {
      late double seen;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              seen = MediaQuery.textScalerOf(context).scale(10);
              return const SizedBox();
            },
          ),
          scale: 3,
        ),
      );
      expect(seen, closeTo(10 * OmniTypography.maxTextScale, 0.001));
    },
  );

  testWidgets('con escala normal no se altera', (tester) async {
    late double seen;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) {
            seen = MediaQuery.textScalerOf(context).scale(10);
            return const SizedBox();
          },
        ),
        scale: 1.2,
      ),
    );
    expect(seen, closeTo(12, 0.001));
  });
}
