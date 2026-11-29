import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    bool reduceMotion = false,
    VoidCallback? onAction,
  }) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduceMotion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: Scaffold(
          body: OmniEmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Aún no tienes productos',
            subtitle: 'Agrega el primero para empezar a vender.',
            actionLabel: 'Agregar producto',
            onAction: onAction ?? () {},
          ),
        ),
      ),
    );
  }

  double opacityOf(WidgetTester tester, String text) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  testWidgets('entra escalonado y termina visible y quieto', (tester) async {
    await pump(tester);
    // Al principio el título todavía no se ve.
    expect(opacityOf(tester, 'Aún no tienes productos'), lessThan(0.1));

    await tester.pump(OmniMotion.entrance);
    await tester.pump();
    expect(opacityOf(tester, 'Aún no tienes productos'), 1);
    expect(opacityOf(tester, 'Agregar producto'), 1);

    // Nada en bucle: todo se asienta enseguida (un bucle nunca terminaría).
    final frames = await tester.pumpAndSettle();
    expect(frames, lessThan(10));
  });

  testWidgets('con reducir movimiento aparece completo desde el inicio', (
    tester,
  ) async {
    await pump(tester, reduceMotion: true);
    expect(opacityOf(tester, 'Aún no tienes productos'), 1);
    expect(opacityOf(tester, 'Agregar producto'), 1);
  });

  testWidgets('la acción funciona', (tester) async {
    var taps = 0;
    await pump(tester, onAction: () => taps++);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar producto'));
    expect(taps, 1);
  });
}
