import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

void main() {
  testWidgets('el título grande se encoge al hacer scroll', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: OmniLargeTitleScaffold(
          title: 'Clientes',
          body: ListView(
            children: [
              for (var i = 0; i < 40; i++) ListTile(title: Text('Cliente $i')),
            ],
          ),
        ),
      ),
    );

    // La lista empieza justo debajo de la cabecera.
    double headerBottom() => tester.getTopLeft(find.byType(ListView)).dy;
    final expanded = headerBottom();

    await tester.drag(find.text('Cliente 3'), const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(headerBottom(), lessThan(expanded));
    // El título sigue visible en la barra compacta.
    expect(find.text('Clientes'), findsWidgets);
  });

  testWidgets('el título expandido mide 34 pt, como en iOS', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: const OmniLargeTitleScaffold(
          title: 'Clientes',
          body: SizedBox.shrink(),
        ),
      ),
    );
    final sizes = tester
        .widgetList<RichText>(
          find.descendant(
            of: find.byType(SliverAppBar),
            matching: find.byType(RichText),
          ),
        )
        .where((t) => t.text.toPlainText() == 'Clientes')
        .map((t) => t.text.style?.fontSize)
        .toList();
    expect(sizes, contains(OmniTypography.displayLg.fontSize));
  });
}
